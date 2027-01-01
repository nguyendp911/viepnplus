import Foundation

func plainDong(_ n:Int)->String {
    var out="",digits=String(abs(n))
    while digits.count>3 {out="."+digits.suffix(3)+out;digits.removeLast(3)}
    return (n<0 ? "-":"")+digits+out+" đ"
}

// MARK: The purse of the clan

struct FundMember:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    /// The same person in the family tree.
    var kin:UUID?
    /// A household often stands for several shares.
    var shares=1
    var paid=0
    var paidOn:Int?
    var note:String?
}
struct FundCost:Codable,Identifiable,Equatable {
    var id=UUID()
    var title=""
    var amount=0
    var day:Int
}
struct ClanFund:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    var kind=0
    /// What one share gives.
    var share=500_000
    /// Until when.
    var due:Int?
    /// How to hand it over, in the family's own words.
    var how:String?
    var members=[FundMember]()
    var costs=[FundCost]()
    var made:Int
    static let kinds=["Giỗ họ","Góp Tết","Sửa mộ, nhà thờ","Khuyến học","Việc khác"]
    static let art=["Ancestor","Tet","House","Scroll","Pouch"]
    static let most=1_000_000_000

    func owed(_ m:FundMember)->Int {share*m.shares}
    func missing(_ m:FundMember)->Int {max(0,owed(m)-m.paid)}
    func done(_ m:FundMember)->Bool {m.paid>0 && m.paid>=owed(m)}
    var goal:Int {members.map(owed).reduce(0,+)}
    var collected:Int {members.map(\.paid).reduce(0,+)}
    var waiting:Int {members.map(missing).reduce(0,+)}
    var spent:Int {costs.map(\.amount).reduce(0,+)}
    var left:Int {collected-spent}
    var part:Double {goal>0 ? min(1,Double(goal-waiting)/Double(goal)):0}
    /// Who still has to give stands first, then by name.
    var sorted:[FundMember] {
        members.enumerated().sorted{a,b in
            let x=(done(a.element) ? 1:0,a.offset),y=(done(b.element) ? 1:0,b.offset)
            return x<y
        }.map(\.element)
    }
    /// The table as a message for the group of the clan.
    func message(names:Bool=true)->String {
        var rows=[name.uppercased()]
        var facts=["Mức góp: \(plainDong(share)) một suất"]
        if let d=due {facts.append("Góp trước ngày \(Day(d).label) (âm \(Day(d).lunar))")}
        rows+=facts
        rows.append("Đã thu \(plainDong(collected)) trên \(plainDong(goal))")
        if spent>0 {rows.append("Đã chi \(plainDong(spent)), còn \(plainDong(left))")}
        let paid=members.filter(done),open=members.filter{!done($0)}
        if names && !paid.isEmpty {
            rows+=["","ĐÃ GÓP (\(paid.count))"]
            rows+=paid.map{"• \($0.name): \(plainDong($0.paid))"}
        }
        if names && !open.isEmpty {
            rows+=["","CHƯA ĐỦ (\(open.count))"]
            rows+=open.map{"• \($0.name): còn \(plainDong(missing($0)))"}
        }
        if !costs.isEmpty {
            rows+=["","KHOẢN CHI"]
            rows+=costs.sorted{$0.day<$1.day}.map{"• \($0.title): \(plainDong($0.amount))"}
        }
        if let how=how,!how.isEmpty {rows+=["","Cách góp: "+how]}
        return rows.joined(separator:"\n")
    }
    /// A friendly line for one person.
    func nudge(_ m:FundMember)->String {
        var text="\(m.name) ơi, \(name) nhà mình còn phần góp \(plainDong(missing(m)))"
        if let d=due {text+=", góp giúp trước ngày \(Day(d).label)"}
        text+=" nhé."
        if let how=how,!how.isEmpty {text+=" Cách góp: "+how}
        return text
    }
    /// The same people and level for the next time, nothing paid yet.
    func again(_ today:Int)->ClanFund {
        var f=ClanFund(name:name,kind:kind,share:share,how:how,made:today)
        f.members=members.map{FundMember(name:$0.name,kin:$0.kin,shares:$0.shares)}
        return f
    }
    var valid:Bool {
        guard Self.kinds.indices.contains(kind) else{return false}
        guard (0...Self.most).contains(share) else{return false}
        guard name.count<=80 else{return false}
        guard Day.range.contains(due ?? 0) else{return false}
        guard Day.range.contains(made) else{return false}
        guard members.count<=400 else{return false}
        guard Set(members.map(\.id)).count==members.count else{return false}
        guard Set(costs.map(\.id)).count==costs.count else{return false}
        for m in members {
            guard (1...50).contains(m.shares),(0...Self.most).contains(m.paid),m.name.count<=80 else{return false}
        }
        guard costs.count<=400 else{return false}
        return costs.allSatisfy{(0...Self.most).contains($0.amount) && Day.range.contains($0.day)}
    }
}
struct ClanBook:ShelfValue {
    static let file="QuyHo.json"
    var funds=[ClanFund]()
    var valid:Bool {Set(funds.map(\.id)).count==funds.count && funds.allSatisfy(\.valid)}
    func adding(_ other:ClanBook)->ClanBook {
        var b=self
        let known=Set(funds.map(\.id))
        b.funds+=other.funds.filter{!known.contains($0.id)}
        return b
    }
}

// MARK: Where the family rests

struct Grave:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    var kin:UUID?
    var latitude:Double?
    var longitude:Double?
    /// Cemetery or village.
    var place=""
    /// Lot, row and number.
    var plot=""
    /// How to find it: the gate, the big tree.
    var hint=""
    /// Pictures in the private folder.
    var photos=[UUID]()
    /// Last time somebody tended it.
    var visited:Int?
    static let photoLimit=6
    var pinned:Bool {latitude != nil && longitude != nil}
    var spot:String {[place,plot].filter{!$0.isEmpty}.joined(separator:" · ")}
    var valid:Bool {
        guard name.count<=80 else{return false}
        guard place.count<=160 else{return false}
        guard plot.count<=120 else{return false}
        guard hint.count<=600 else{return false}
        guard photos.count<=Self.photoLimit else{return false}
        guard Day.range.contains(visited ?? 0) else{return false}
        guard (latitude==nil)==(longitude==nil) else{return false}
        guard abs(latitude ?? 0)<=90 else{return false}
        return abs(longitude ?? 0)<=180
    }
    /// For a relative who has to find the way.
    var message:String {
        var rows=["Mộ phần: "+name]
        if !spot.isEmpty {rows.append(spot)}
        if !hint.isEmpty {rows.append(hint)}
        if let a=latitude,let b=longitude {rows.append(String(format:"https://maps.apple.com/?ll=%.6f,%.6f&q=Mo%%20phan",locale:Locale(identifier:"en_US_POSIX"),a,b))}
        return rows.joined(separator:"\n")
    }
}
struct GraveBook:ShelfValue {
    static let file="MoPhan.json"
    var graves=[Grave]()
    var valid:Bool {Set(graves.map(\.id)).count==graves.count && graves.allSatisfy(\.valid)}
    func adding(_ other:GraveBook)->GraveBook {
        var b=self
        let known=Set(graves.map(\.id)),people=Set(graves.compactMap(\.kin))
        b.graves+=other.graves.filter{g in !known.contains(g.id) && !(g.kin.map(people.contains) ?? false)}
        return b
    }
    /// Days on which families go: Thanh minh in spring and the last days before Tet.
    static func seasons(_ from:Day)->[(day:Day,title:String)] {
        var list=[(day:Day,title:String)]()
        for id in from.id..<(from.id+370) where Day.range.contains(id) {
            let d=Day(id)
            if d.termID != Day(id-1).termID && d.term=="Thanh minh" {list.append((d,"Tiết Thanh minh"))}
            if d.lm==12 && d.ld==20 && !d.leap {list.append((d,"Tảo mộ cuối năm"))}
        }
        return list
    }
}
