import Foundation

enum KinSex:String,Codable,CaseIterable {
    case unspecified="Chưa rõ",male="Nam",female="Nữ"
}
enum KinRole:String,Codable,CaseIterable {
    case father="Cha",mother="Mẹ",partner="Vợ / chồng",child="Con",sibling="Anh chị em"
    case adoptFather="Cha nuôi",adoptMother="Mẹ nuôi",adoptChild="Con nuôi"
    case stepFather="Cha dượng",stepMother="Mẹ kế",stepChild="Con riêng"
    case parent="Cha hoặc mẹ",adopter="Cha mẹ nuôi",step="Cha mẹ kế"
    var sex:KinSex {
        switch self {
        case .father,.adoptFather,.stepFather:return .male
        case .mother,.adoptMother,.stepMother:return .female
        default:return .unspecified
        }
    }
    var isParent:Bool {
        switch self {
        case .partner,.child,.adoptChild,.stepChild,.sibling:return false
        default:return true
        }
    }
    var family:Int {
        switch self {
        case .adoptFather,.adoptMother,.adopter,.adoptChild:return 1
        case .stepFather,.stepMother,.step,.stepChild:return 2
        default:return 0
        }
    }
    func parentTitle(_ sex:KinSex)->Self {
        if self.sex != .unspecified {return self}
        switch family {
        case 1:return sex == .male ? .adoptFather:(sex == .female ? .adoptMother:.adopter)
        case 2:return sex == .male ? .stepFather:(sex == .female ? .stepMother:.step)
        default:return sex == .male ? .father:(sex == .female ? .mother:.parent)
        }
    }
}
struct KinParent:Codable,Equatable {
    let id:UUID
    let role:KinRole
}
struct Kin:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    // Kept for the original single-parent JSON format.
    var parent:UUID?
    var birthday:Int?
    var memorial:Int?
    var firstRole:KinRole?
    var moreParents:[KinParent]?
    var spouse:UUID?
    var siblings:Set<UUID>?
    var sex:KinSex?
    var nickname:String?
    var origin:String?
    var notes:String?
    var portrait:Data?
    var emblem:Int?
    var gender:KinSex {sex ?? .unspecified}
    var parents:[KinParent] {
        get {
            var result=moreParents ?? []
            if let id=parent {result.insert(KinParent(id:id,role:firstRole ?? .parent),at:0)}
            return result
        }
        set {
            parent=newValue.first?.id
            firstRole=newValue.first?.role
            moreParents=newValue.count>1 ? Array(newValue.dropFirst()):nil
        }
    }
    var years:String {
        let begin=birthday.map{String(Day($0).y)}
        if let end=memorial {return (begin ?? "?")+" – "+String(Day(end).y)}
        return begin.map{"Sinh "+$0} ?? ""
    }
    func matches(_ query:String)->Bool {
        let key=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return key.isEmpty || [name,nickname ?? "",origin ?? ""].contains{
            $0.range(of:key,options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"vi_VN")) != nil
        }
    }
}
struct KinProblem:LocalizedError {
    let message:String
    init(_ text:String){message=text}
    var errorDescription:String? {message}
}

struct KinGraph {
    let people:[Kin]
    let byID:[UUID:Kin]
    let children:[UUID:[UUID]]
    let levels:[UUID:Int]
    var generations:Int {levels.values.max() ?? 0}
    static let empty=KinGraph()
    private init(){people=[];byID=[:];children=[:];levels=[:]}
    init(_ rows:[Kin])throws {
        guard rows.count<=1500 else{throw KinProblem("Gia phả hỗ trợ tối đa 1.500 người.")}
        var map=[UUID:Kin]()
        var links=[UUID:[UUID]]()
        var waiting=[UUID:Int]()
        var queue=[UUID]()
        var depth=[UUID:Int]()
        for p in rows {
            guard map[p.id]==nil,!p.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                  [p.birthday,p.memorial].compactMap({$0}).allSatisfy({Day.range.contains($0)}),
                  (p.emblem.map{(0..<12).contains($0)} ?? true),
                  (p.portrait?.count ?? 0)<=256*1024 else{throw KinProblem("Hồ sơ trùng mã hoặc thiếu thông tin hợp lệ.")}
            if let b=p.birthday,let d=p.memorial,b>d {throw KinProblem("Ngày mất của "+p.name+" phải từ ngày sinh trở đi.")}
            let parents=p.parents
            guard parents.count<=6,Set(parents.map(\.id)).count==parents.count else{throw KinProblem("Không thể lặp lại cùng một người trong danh sách cha mẹ.")}
            for link in parents {
                guard link.role.isParent else{throw KinProblem("Vai trò cha mẹ không hợp lệ.")}
                links[link.id,default:[]].append(p.id)
            }
            if parents.isEmpty {queue.append(p.id)}
            waiting[p.id]=parents.count
            map[p.id]=p
        }
        for p in rows {
            var assigned=Set<String>()
            for link in p.parents {
                guard let parent=map[link.id] else {throw KinProblem("Thiếu hồ sơ cha hoặc mẹ của "+p.name+".")}
                let role=link.role.parentTitle(parent.gender)
                guard role.sex == .unspecified || parent.gender == .unspecified || role.sex==parent.gender else{
                    throw KinProblem("Vai trò của "+parent.name+" không khớp với giới tính trong hồ sơ.")
                }
                if role.sex != .unspecified && !assigned.insert(role.rawValue).inserted {
                    throw KinProblem(p.name+" đã có liên kết "+role.rawValue.lowercased()+". Hãy gỡ liên kết cũ trước.")
                }
                if p.parents.filter({$0.role.family==role.family}).count>2 {throw KinProblem("Đã có hai người cùng nhóm vai trò cha mẹ.")}
            }
            if let mate=p.spouse {
                guard mate != p.id,map[mate]?.spouse==p.id else{throw KinProblem("Liên kết vợ chồng chưa khớp ở hai hồ sơ.")}
                if let other=map[mate],!Set(p.parents.map(\.id)).isDisjoint(with:other.parents.map(\.id)){
                    throw KinProblem("Hai người có chung cha hoặc mẹ không thể đặt là vợ chồng.")
                }
            }
            for s in p.siblings ?? [] {
                guard s != p.id,s != p.spouse,map[s]?.siblings?.contains(p.id)==true else{throw KinProblem("Liên kết anh chị em không hợp lệ.")}
            }
        }
        // Topological traversal checks both branches without recursion.
        var index=0
        while index<queue.count {
            let id=queue[index];index+=1
            let level=depth[id] ?? 1
            depth[id]=level
            for child in links[id] ?? [] {
                depth[child]=max(depth[child] ?? 1,level+1)
                waiting[child,default:0]-=1
                if waiting[child]==0 {queue.append(child)}
            }
        }
        guard queue.count==rows.count else{throw KinProblem("Không thể chọn chính mình hoặc con cháu làm cha mẹ.")}
        for p in rows {
            var peers=p.siblings ?? []
            if let mate=p.spouse {peers.insert(mate)}
            if peers.isEmpty {continue}
            var visited=Set<UUID>()
            var path=p.parents.map(\.id)
            while let id=path.popLast() {
                guard visited.insert(id).inserted else{continue}
                guard !peers.contains(id) else{throw KinProblem("Tổ tiên không thể đồng thời là vợ chồng hoặc anh chị em của "+p.name+".")}
                path.append(contentsOf:map[id]?.parents.map(\.id) ?? [])
            }
        }
        // Align a partner or sibling with no recorded parents to their known branch.
        for id in queue {
            guard let p=map[id],p.parents.isEmpty else{continue}
            var peers=p.siblings ?? []
            if let spouse=p.spouse {peers.insert(spouse)}
            depth[id]=peers.compactMap{depth[$0]}.max() ?? 1
        }
        for id in queue {
            for child in links[id] ?? [] {depth[child]=max(depth[child] ?? 1,(depth[id] ?? 1)+1)}
        }
        people=rows;byID=map;children=links;levels=depth
    }
    func sorted(_ ids:[UUID])->[Kin] {
        ids.compactMap{byID[$0]}.sorted {a,b in
            if a.birthday != b.birthday {return (a.birthday ?? Int.max)<(b.birthday ?? Int.max)}
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }
    func siblings(of p:Kin)->[Kin] {
        var ids=p.siblings ?? []
        for edge in p.parents {ids.formUnion(children[edge.id] ?? [])}
        ids.remove(p.id)
        return sorted(Array(ids))
    }
    func direct(_ p:Kin)->[Kin] {
        var ids=p.parents.map(\.id)
        if let spouse=p.spouse {ids.append(spouse)}
        ids+=children[p.id] ?? []
        ids+=siblings(of:p).map(\.id)
        return ids.compactMap{byID[$0]}
    }
    func relation(from p:Kin,to q:Kin)->String {
        if p.id==q.id {return "Đang xem"}
        if let edge=p.parents.first(where:{$0.id==q.id}) {return edge.role.parentTitle(q.gender).rawValue}
        if let edge=q.parents.first(where:{$0.id==p.id}) {
            if edge.role.family==1 {return "Con nuôi"}
            if edge.role.family==2 {return "Con riêng"}
            return q.gender == .male ? "Con trai":(q.gender == .female ? "Con gái":"Con")
        }
        if p.spouse==q.id {return q.gender == .male ? "Chồng":(q.gender == .female ? "Vợ":"Bạn đời")}
        if let first=p.birthday,let next=q.birthday,first != next {
            if next>first {return q.gender == .male ? "Em trai":(q.gender == .female ? "Em gái":"Em")}
            return q.gender == .male ? "Anh":(q.gender == .female ? "Chị":"Anh / chị")
        }
        return "Anh chị em"
    }
    func route(_ start:Kin,_ end:Kin)->[Kin] {
        var steps=[start],previous=[start.id:start.id],offset=0
        while offset<steps.count {
            let here=steps[offset];offset+=1
            if here.id==end.id {
                var answer=[end]
                while let id=answer.last?.id,id != start.id,let prev=previous[id],let row=byID[prev] {answer.append(row)}
                return Array(answer.reversed())
            }
            for row in direct(here) where previous[row.id]==nil {
                previous[row.id]=here.id;steps.append(row)
            }
        }
        return []
    }
    func summary(_ path:[Kin])->String {
        guard let first=path.first,let last=path.last else{return "Hai nhánh chưa được liên kết"}
        if path.count<3 {return relation(from:first,to:last)}
        let middle=path[1]
        if path.count==3 {
            let up=first.parents.first{$0.id==middle.id}
            if let up=up,let ancestor=middle.parents.first(where:{$0.id==last.id}) {
                let side=up.role.parentTitle(middle.gender).sex
                let title=ancestor.role.parentTitle(last.gender).sex
                return (title == .male ? "Ông":(title == .female ? "Bà":"Ông / bà"))+(side == .male ? " nội":(side == .female ? " ngoại":""))
            }
            if middle.parents.contains(where:{$0.id==first.id}) && last.parents.contains(where:{$0.id==middle.id}) {
                return middle.gender == .male ? "Cháu nội":(middle.gender == .female ? "Cháu ngoại":"Cháu")
            }
            if middle.spouse==last.id && middle.parents.contains(where:{$0.id==first.id}) {return last.gender == .male ? "Con rể":(last.gender == .female ? "Con dâu":"Bạn đời của con")}
            if first.spouse==middle.id && middle.parents.contains(where:{$0.id==last.id}) {return "Cha mẹ của bạn đời"}
        }
        if path.count==4,first.parents.contains(where:{$0.id==middle.id}),last.parents.contains(where:{$0.id==path[2].id}),siblings(of:middle).contains(where:{$0.id==path[2].id}) {return "Anh chị em họ"}
        return "\(path.count-1) liên kết"
    }
}

extension KinGraph {
    func changing(_ record:Kin)->[Kin] {
        var result=people
        if let i=result.firstIndex(where:{$0.id==record.id}) {result[i]=record}
        else {result.append(record)}
        return result
    }
    func removing(_ id:UUID)->[Kin] {
        people.filter{$0.id != id}.map {row in
            var p=row
            if p.spouse==id {p.spouse=nil}
            p.siblings?.remove(id)
            p.parents.removeAll{$0.id==id}
            return p
        }
    }
    func joining(_ source:Kin,_ relative:Kin,_ role:KinRole)throws->[Kin] {
        guard source.id != relative.id,var a=byID[source.id] else{throw KinProblem("Hãy chọn người khác.")}
        var b=byID[relative.id] ?? relative
        switch role {
        case .partner:
            guard a.spouse==nil,b.spouse==nil else{throw KinProblem("Đã có liên kết vợ chồng. Hãy gỡ liên kết cũ trước.")}
            a.spouse=b.id;b.spouse=a.id
        case .sibling:
            guard !siblings(of:a).contains(where:{$0.id==b.id}) else{throw KinProblem("Hai người đã là anh chị em.")}
            a.siblings=(a.siblings ?? []).union([b.id])
            b.siblings=(b.siblings ?? []).union([a.id])
        case .child,.adoptChild,.stepChild:
            b.parents.append(KinParent(id:a.id,role:role.parentTitle(a.gender)))
        default:
            if role.sex != .unspecified && b.gender == .unspecified {b.sex=role.sex}
            a.parents.append(KinParent(id:b.id,role:role))
        }
        var result=changing(a)
        if let i=result.firstIndex(where:{$0.id==b.id}) {result[i]=b}
        else {result.append(b)}
        return result
    }
    func unlink(_ source:Kin,_ other:Kin)throws->[Kin] {
        if !source.parents.contains(where:{$0.id==other.id}) && !other.parents.contains(where:{$0.id==source.id}) &&
            source.spouse != other.id && source.siblings?.contains(other.id) != true {
            throw KinProblem("Quan hệ này được suy ra từ cha mẹ chung. Hãy sửa liên kết cha mẹ nếu thông tin chưa đúng.")
        }
        return people.map { row in
            guard row.id==source.id || row.id==other.id else{return row}
            let key=row.id==source.id ? other.id:source.id
            var p=row
            if p.spouse==key {p.spouse=nil}
            p.siblings?.remove(key)
            p.parents.removeAll{$0.id==key}
            return p
        }
    }
    func merging(_ incoming:[Kin])throws->Self {
        let keys=Set(incoming.map(\.id))
        guard !keys.isEmpty,keys.count==incoming.count else{throw KinProblem("Tệp trống hoặc trùng mã thành viên.")}
        var rows=people.filter{!keys.contains($0.id)}
        for i in rows.indices {
            if let id=rows[i].spouse,keys.contains(id){rows[i].spouse=nil}
            rows[i].siblings?.subtract(keys)
        }
        let lookup=Dictionary(uniqueKeysWithValues:rows.enumerated().map{($0.element.id,$0.offset)})
        for var p in incoming {
            if let old=byID[p.id],p.portrait==nil && p.emblem==nil {p.portrait=old.portrait}
            if let mate=p.spouse,let i=lookup[mate],!keys.contains(mate) {
                guard rows[i].spouse==nil else{throw KinProblem("Liên kết vợ chồng xung đột với hồ sơ đang có.")}
                rows[i].spouse=p.id
            }
            for s in p.siblings ?? [] where !keys.contains(s) {
                if let i=lookup[s] {rows[i].siblings=(rows[i].siblings ?? []).union([p.id])}
            }
            rows.append(p)
        }
        return try Self(rows)
    }
}
