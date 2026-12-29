import Foundation

/// Any JSON value. What travels between the phones of a family is compared and merged field by field in this form.
enum GroupValue:Codable,Equatable,Sendable {
    case none,flag(Bool),number(Double),text(String),list([GroupValue]),map([String:GroupValue])
    init(from decoder:Decoder)throws {
        let c=try decoder.singleValueContainer()
        if c.decodeNil() {self = .none}
        else if let v=try? c.decode(Bool.self) {self = .flag(v)}
        else if let v=try? c.decode(Double.self) {self = .number(v)}
        else if let v=try? c.decode(String.self) {self = .text(v)}
        else if let v=try? c.decode([GroupValue].self) {self = .list(v)}
        else {self = .map(try c.decode([String:GroupValue].self))}
    }
    func encode(to encoder:Encoder)throws {
        var c=encoder.singleValueContainer()
        switch self {
        case .none:try c.encodeNil()
        case .flag(let v):try c.encode(v)
        case .number(let v):
            if v==v.rounded(),abs(v)<9e15 {try c.encode(Int64(v))} else {try c.encode(v)}
        case .text(let v):try c.encode(v)
        case .list(let v):try c.encode(v)
        case .map(let v):try c.encode(v)
        }
    }
    static func of<T:Encodable>(_ value:T)throws->GroupValue {try JSONDecoder().decode(Self.self,from:JSONEncoder().encode(value))}
    func to<T:Decodable>(_ type:T.Type)throws->T {try JSONDecoder().decode(type,from:JSONEncoder().encode(self))}
    subscript(_ key:String)->GroupValue? {
        get {if case .map(let m)=self {return m[key]};return nil}
        set {
            guard case .map(var m)=self else{return}
            m[key]=newValue
            self = .map(m)
        }
    }
    var string:String? {if case .text(let v)=self {return v};return nil}
    var fields:[String:GroupValue] {if case .map(let m)=self {return m};return [:]}

    /// Three-way merge. Whoever changed a field since the two last agreed wins; when both did, the family's copy stays.
    static func merge(_ base:GroupValue?,_ mine:GroupValue?,_ theirs:GroupValue?)->GroupValue? {
        if mine==theirs || mine==base {return theirs}
        if theirs==base {return mine}
        guard case .map(let a)?=mine,case .map(let b)?=theirs else{return theirs ?? mine}
        let old=base?.fields ?? [:]
        var out=[String:GroupValue]()
        for key in Set(a.keys).union(b.keys) {out[key]=merge(old[key],a[key],b[key])}
        return .map(out)
    }
}

/// A picture or a voice that belongs to an item. Names never change their content.
struct GroupFile:Codable,Equatable,Hashable,Sendable {
    var name:String
    var size:Int
}
struct GroupBody:Codable,Equatable,Sendable {
    var value:GroupValue
    var files=[GroupFile]()
}
enum GroupBytes:Sendable {
    case data(Data),file(URL)
}

/// What the QR code and the links hold. The part after # stays on the phones: no browser sends it to a server.
enum GroupLink:Equatable,Sendable {
    /// Given by the setup page to the owner of the hosting.
    case owner(server:String,code:String)
    case invite(server:String,code:String,key:Data)
    static let home="https://vie.info.vn/family/"

    static func server(_ raw:String)->String? {
        var text=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        if !text.contains("://") {text="https://"+text}
        guard var parts=URLComponents(string:text),let host=parts.host,!host.isEmpty,parts.user==nil,parts.password==nil,
              parts.scheme=="https" || (parts.scheme=="http" && host=="127.0.0.1") else{return nil}
        parts.query=nil;parts.fragment=nil
        for page in ["index.php","cai-dat.php"] where parts.path.hasSuffix("/"+page) {parts.path=String(parts.path.dropLast(page.count))}
        if !parts.path.hasSuffix("/") {parts.path+="/"}
        return parts.string
    }
    static func host(_ server:String)->String {URLComponents(string:server)?.host ?? server}
    static func pack(_ key:Data)->String {
        key.base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
    static func unpack(_ text:String)->Data? {
        let plain=text.replacingOccurrences(of:"-",with:"+").replacingOccurrences(of:"_",with:"/")
        return Data(base64Encoded:plain+String(repeating:"=",count:(4-plain.count%4)%4))
    }
    private static func hex(_ s:String,_ n:Int)->Bool {s.count==n && s.allSatisfy{"0123456789abcdef".contains($0)}}
    private static func secret(_ server:String,_ text:String)->GroupLink? {
        let bits=text.split(separator:".",omittingEmptySubsequences:false).map(String.init)
        guard bits.count==2,hex(bits[0],40),let key=unpack(bits[1]),key.count==32 else{return nil}
        return .invite(server:server,code:bits[0],key:key)
    }
    /// Reads a scanned code, an opened link, or a whole chat message with the link somewhere in it.
    static func read(_ raw:String)->GroupLink? {
        for word in raw.split(whereSeparator:{$0.isWhitespace || "\"<>()“”".contains($0)}) {
            guard let parts=URLComponents(string:String(word)),let tail=parts.fragment else{continue}
            if parts.scheme=="viepn" {
                guard parts.host=="nhom",let server=server(parts.queryItems?.first{$0.name=="u"}?.value ?? home) else{continue}
                if parts.path=="/chu",hex(tail,32) {return .owner(server:server,code:tail)}
                if parts.path=="/moi",let link=secret(server,tail) {return link}
            } else if let server=server(String(word)),let link=secret(server,tail) {return link}
        }
        return nil
    }
    var web:String {
        switch self {
        case .owner(let server,let code):
            var parts=URLComponents();parts.scheme="viepn";parts.host="nhom";parts.path="/chu"
            parts.queryItems=[URLQueryItem(name:"u",value:server)];parts.fragment=code
            return parts.string ?? ""
        case .invite(let server,let code,let key):return server+"#"+code+"."+Self.pack(key)
        }
    }
}

/// The family tree travels as one item, so that both sides of a marriage always arrive together.
enum GroupTree {
    /// Portraits are sent apart, under the name of their content.
    static func pack(_ people:[Kin],name:(Data)->String)throws->GroupValue {
        var rows=[String:GroupValue]()
        for p in people {
            var bare=p
            bare.portrait=nil;bare.parents=[];bare.siblings=nil
            var row=try GroupValue.of(bare)
            row["id"]=nil
            if let photo=p.portrait {row["portrait"] = .text(name(photo))}
            if !p.parents.isEmpty {row["parents"] = .map(Dictionary(p.parents.map{($0.id.uuidString,.text($0.role.rawValue))},uniquingKeysWith:{a,_ in a}))}
            if let s=p.siblings,!s.isEmpty {row["siblings"] = .map(Dictionary(uniqueKeysWithValues:s.map{($0.uuidString,.flag(true))}))}
            rows[p.id.uuidString]=row
        }
        return .map(["people":.map(rows)])
    }
    static func open(_ value:GroupValue,photo:(String)->Data?)throws->[Kin] {
        try (value["people"]?.fields ?? [:]).sorted{$0.key<$1.key}.map{key,raw in
            guard UUID(uuidString:key) != nil else{throw KinProblem("Gia phả của nhóm có hồ sơ hỏng.")}
            var row=raw
            let portrait=raw["portrait"]?.string,parents=raw["parents"]?.fields ?? [:],siblings=raw["siblings"]?.fields ?? [:]
            row["portrait"]=nil;row["parents"]=nil;row["siblings"]=nil
            row["id"] = .text(key)
            var p=try row.to(Kin.self)
            p.portrait=portrait.flatMap(photo)
            // Fathers first, as the pages show them.
            p.parents=parents.compactMap{id,role in
                guard let id=UUID(uuidString:id),let role=role.string.flatMap({KinRole(rawValue:$0)}) else{return nil}
                return KinParent(id:id,role:role)
            }.sorted{a,b in
                func rank(_ x:KinParent)->String {String(x.role.family)+(x.role.sex == .male ? "0":x.role.sex == .female ? "1":"2")+x.id.uuidString}
                return rank(a)<rank(b)
            }
            let list=Set(siblings.keys.compactMap{UUID(uuidString:$0)})
            p.siblings=list.isEmpty ? nil:list
            return p
        }
    }
    static func photos(_ value:GroupValue)->[String] {(value["people"]?.fields ?? [:]).values.compactMap{$0["portrait"]?.string}}
    /// Two people may have changed both ends of one bond. Bonds that no longer match on both sides are dropped, people never are.
    static func mend(_ people:[Kin])->[Kin] {
        let map=Dictionary(people.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        return people.map{p in
            var p=p
            if let mate=p.spouse,map[mate]?.spouse != p.id {p.spouse=nil}
            if let s=p.siblings {
                let good=s.filter{map[$0]?.siblings?.contains(p.id)==true && $0 != p.id}
                p.siblings=good.isEmpty ? nil:good
            }
            p.parents.removeAll{map[$0.id]==nil}
            return p
        }
    }
    private static func plain(_ s:String)->String {
        s.lowercased().split{$0.isWhitespace}.joined(separator:" ")
    }
    /// Two phones that each wrote down the family have different codes for the same person. Finds those who are surely the same:
    /// the same name once on each side, and the same birthday or a close relative with the same name.
    static func same(_ mine:[Kin],_ theirs:[Kin])->[UUID:UUID] {
        let shared=Set(mine.map(\.id)).intersection(theirs.map(\.id))
        func single(_ rows:[Kin])->[String:Kin] {
            Dictionary(grouping:rows.filter{!shared.contains($0.id)},by:{plain($0.name)}).compactMapValues{$0.count==1 ? $0[0]:nil}
        }
        func near(_ rows:[Kin])->(Kin)->Set<String> {
            let names=Dictionary(rows.map{($0.id,plain($0.name))},uniquingKeysWith:{a,_ in a})
            var links=[UUID:Set<UUID>]()
            for p in rows {
                for q in p.parents.map(\.id)+[p.spouse].compactMap({$0})+(p.siblings ?? []) {links[p.id,default:[]].insert(q);links[q,default:[]].insert(p.id)}
            }
            return {p in Set((links[p.id] ?? []).compactMap{names[$0]})}
        }
        let left=single(mine),right=single(theirs),here=near(mine),there=near(theirs)
        var out=[UUID:UUID]()
        for (name,p) in left {
            guard let q=right[name] else{continue}
            if let a=p.birthday,let b=q.birthday {
                if a==b {out[p.id]=q.id}
                continue
            }
            if let a=p.memorial,let b=q.memorial,a != b {continue}
            if p.gender != .unspecified,q.gender != .unspecified,p.gender != q.gender {continue}
            if !here(p).isDisjoint(with:there(q)) {out[p.id]=q.id}
        }
        return out
    }
    static func rename(_ people:[Kin],_ names:[UUID:UUID])->[Kin] {
        func new(_ id:UUID)->UUID {names[id] ?? id}
        return people.map{p in
            var p=p
            p.id=new(p.id)
            p.spouse=p.spouse.map(new)
            p.siblings=p.siblings.map{Set($0.map(new))}
            p.parents=p.parents.map{KinParent(id:new($0.id),role:$0.role)}
            return p
        }
    }
    /// The first meeting of two trees: everybody stays, what the family already wrote wins, gaps are filled from this phone.
    static func join(_ mine:[Kin],_ theirs:[Kin])->[Kin] {
        let known=Dictionary(mine.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        var out=theirs.map{t->Kin in
            guard let m=known[t.id] else{return t}
            var p=t
            p.birthday=t.birthday ?? m.birthday;p.memorial=t.memorial ?? m.memorial
            p.sex=t.gender == .unspecified ? m.sex:t.sex
            p.nickname=t.nickname ?? m.nickname;p.origin=t.origin ?? m.origin;p.notes=t.notes ?? m.notes
            if t.portrait==nil && t.emblem==nil {p.portrait=m.portrait;p.emblem=m.emblem}
            p.spouse=t.spouse ?? m.spouse
            let s=(t.siblings ?? []).union(m.siblings ?? [])
            p.siblings=s.isEmpty ? nil:s
            for link in m.parents where !p.parents.contains(where:{$0.id==link.id || ($0.role.family==link.role.family && $0.role.sex==link.role.sex && link.role.sex != .unspecified)}) {p.parents.append(link)}
            return p
        }
        let there=Set(theirs.map(\.id))
        out+=mine.filter{!there.contains($0.id)}
        return mend(out)
    }
    /// Voices carry the code of their teller in the file name.
    static func rename(_ file:String,_ names:[UUID:UUID])->String? {
        guard let owner=StoryTake.owner(file),let new=names[owner] else{return nil}
        return new.uuidString+file.dropFirst(36)
    }
    static func rename(_ book:StoryBook,_ names:[UUID:UUID])->StoryBook {
        func new(_ id:UUID)->UUID {names[id] ?? id}
        var b=book
        b.takes=book.takes.map{t in
            var t=t
            t.file=rename(t.file,names) ?? t.file
            t.person=new(t.person)
            return t
        }
        b.own=book.own.map{var o=$0;o.person=new(o.person);return o}
        b.passes=book.passes.map{var o=$0;o.person=new(o.person);return o}
        b.calls=book.calls.map{var o=$0;o.person=new(o.person);return o}
        b.tellers=book.tellers.map{$0.map(new)}
        return b
    }
}

/// Days that the family shares. Bells, alarms, money and what is ticked off stay on each phone.
enum GroupDay {
    /// Days of remembrance and birthdays go to the family unless somebody says no; everything else only when somebody says yes.
    static func usual(_ r:Reminder)->Bool {(r.category==0 || r.category==1) && (4...6).contains(r.mode)}
    static func shared(_ r:Reminder)->Bool {r.family ?? usual(r)}
    private static let kept=["start","title","note","mode","hour","minute","color","duration","member","category"]
    static func pack(_ r:Reminder,photo:String?)throws->GroupValue {
        let all=try GroupValue.of(r).fields
        var out=[String:GroupValue]()
        for key in kept {out[key]=all[key]}
        if let photo=photo {out["photo"] = .text(photo)}
        return .map(out)
    }
    /// Puts what came in over what this phone has, keeping its own bells.
    static func open(_ value:GroupValue,id:UUID,over old:Reminder?,photo:Data?)throws->Reminder {
        var r=old ?? Reminder(id:id,start:0)
        guard case .number(let start)?=value["start"] else{throw CocoaError(.coderInvalidValue)}
        if old==nil {
            r.start=Int(start)
            // A day of the family is worth a few days of notice.
            var kind=r
            if case .number(let n)?=value["category"] {kind.category=Int(n)}
            if case .number(let n)?=value["mode"] {kind.mode=Int(n)}
            r.alerts=usual(kind) ? [0,1,3]:[0]
        }
        var row=try GroupValue.of(r)
        for key in kept {row[key]=value[key]}
        row["photo"]=nil;row["id"] = .text(id.uuidString)
        r=try row.to(Reminder.self)
        r.photo=photo
        if !usual(r) {r.family=true} else if r.family==false {r.family=nil}
        return r
    }
    static func photo(_ value:GroupValue)->String? {value["photo"]?.string}
    /// The same day written down on two phones before they were linked.
    static func same(_ a:Reminder,_ b:Reminder)->Bool {
        func plain(_ s:String)->String {s.lowercased().split{$0.isWhitespace}.joined(separator:" ")}
        guard a.mode==b.mode,a.category==b.category,plain(a.title)==plain(b.title) else{return false}
        let x=Day(a.start),y=Day(b.start)
        switch a.mode {
        case 6:return x.lm==y.lm && x.ld==y.ld
        case 4:return x.m==y.m && x.d==y.d
        default:return a.start==b.start
        }
    }
}

/// One line of "Mới từ gia đình".
struct GroupNews:Codable,Identifiable,Equatable,Sendable {
    var id=UUID()
    var kind:String
    var author:String
    var count=1
    var at=Date()
    static func add(_ fresh:[GroupNews],to old:[GroupNews])->[GroupNews] {
        var out=old
        for n in fresh {
            // Ten pictures sent in one go are one line.
            if let i=out.firstIndex(where:{$0.kind==n.kind && $0.author==n.author}),abs(n.at.timeIntervalSince(out[i].at))<1800 {
                var line=out.remove(at:i)
                line.count=n.kind=="gp" ? 1:line.count+n.count
                line.at=n.at
                out.insert(line,at:0)
            } else {out.insert(n,at:0)}
        }
        return Array(out.prefix(30))
    }
    var words:String {
        switch kind {
        case "gp":return "đã sửa gia phả"
        case "lich":return count==1 ? "đã thêm một ngày nhớ":"đã thêm \(count) ngày nhớ"
        case "hop":return count==1 ? "đã bỏ một phần vào Hộp thời gian":"đã bỏ \(count) phần vào Hộp thời gian"
        case "ke":return count==1 ? "đã gửi một lời kể":"đã gửi \(count) lời kể"
        case "anh":return count==1 ? "đã chia sẻ một ảnh":"đã chia sẻ \(count) ảnh và video"
        default:return "đã vào nhóm"
        }
    }
}
