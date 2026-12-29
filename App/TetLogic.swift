import Foundation

/// One red envelope, given or received. Its line in the wallet carries the same id.
struct Lixi:Codable,Identifiable,Hashable {
    var id=UUID()
    /// Lunar year that this Tet opens.
    var year:Int
    var name=""
    var group=0
    var amount=0
    var received=false
    /// Which child the envelope was for, when it was received.
    var child:String?
    var done=false
    var day:Int?
    static let groups=["Các cháu","Ông bà, cha mẹ","Họ hàng","Hàng xóm, bạn bè","Đồng nghiệp"]
    static let icons=["figure.2.and.child.holdinghands","heart.fill","person.3.fill","house.and.flag.fill","briefcase.fill"]
}
/// Something to do or buy before New Year's Eve.
struct TetTask:Codable,Identifiable,Equatable {
    var id=UUID()
    var year:Int
    var title=""
    var group=1
    /// Days before the first of the first month. New Year's Eve is 1.
    var before=7
    var cost=0
    var done=false
    var day:Int?
    /// Whether it also stands in the plan with an alert.
    var remind=false
    static let groups=["Nhà cửa","Mua sắm","Cúng lễ","Quà và đi lại"]
    static let icons=["house.fill","bag.fill","flame.fill","gift.fill"]
    /// The matching group in the wallet.
    var spend:Int {[1,8,7,7][min(3,max(0,group))]}
}

struct TetBook:Codable,Equatable {
    var gifts=[Lixi]()
    var tasks=[TetTask]()
    /// Money the family wants to stay under, by year.
    var limits=[Int:Int]()
    /// Copy what was paid into "Thu chi theo lịch".
    var wallet=true
    static let most=1_000_000_000

    init(){}
    private enum Keys:String,CodingKey {case gifts,tasks,limits,wallet}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:Keys.self)
        gifts=try c.decodeIfPresent([Lixi].self,forKey:.gifts) ?? []
        tasks=try c.decodeIfPresent([TetTask].self,forKey:.tasks) ?? []
        limits=try c.decodeIfPresent([Int:Int].self,forKey:.limits) ?? [:]
        wallet=try c.decodeIfPresent(Bool.self,forKey:.wallet) ?? true
        guard valid else{throw CocoaError(.coderInvalidValue)}
    }
    func encode(to encoder:Encoder)throws {
        var c=encoder.container(keyedBy:Keys.self)
        try c.encode(gifts,forKey:.gifts)
        try c.encode(tasks,forKey:.tasks)
        try c.encode(limits,forKey:.limits)
        try c.encode(wallet,forKey:.wallet)
    }
    var valid:Bool {
        Set(gifts.map(\.id)+tasks.map(\.id)).count==gifts.count+tasks.count
            && gifts.allSatisfy{Lixi.groups.indices.contains($0.group) && (0...Self.most).contains($0.amount) && Self.first($0.year) != nil && Day.range.contains($0.day ?? 0)}
            && tasks.allSatisfy{TetTask.groups.indices.contains($0.group) && (0...Self.most).contains($0.cost) && (0...120).contains($0.before) && Self.first($0.year) != nil && Day.range.contains($0.day ?? 0)}
    }

    // MARK: Seasons
    static func first(_ year:Int)->Day? {
        guard (1901...2100).contains(year) else{return nil}
        return Day.from(year,1,1,false)
    }
    /// Through the first month people still give envelopes, after it the next Tet is prepared.
    static func season(_ d:Day)->Int {min(2100,max(1901,d.lm==1 && !d.leap ? d.ly:d.ly+1))}
    var years:[Int] {Set(gifts.map(\.year)+tasks.map(\.year)).sorted(by:>)}

    // MARK: Sums
    func gifts(_ year:Int,received:Bool)->[Lixi] {
        gifts.filter{$0.year==year && $0.received==received}.sorted{a,b in
            (a.done ? 1:0,a.group,a.name)<(b.done ? 1:0,b.group,b.name)
        }
    }
    func tasks(_ year:Int)->[TetTask] {
        tasks.filter{$0.year==year}.sorted{a,b in a.before==b.before ? a.title<b.title:a.before>b.before}
    }
    func given(_ year:Int)->Int {gifts.filter{$0.year==year && !$0.received && $0.done}.map(\.amount).reduce(0,+)}
    func waiting(_ year:Int)->Int {gifts.filter{$0.year==year && !$0.received && !$0.done}.map(\.amount).reduce(0,+)}
    func received(_ year:Int)->Int {gifts.filter{$0.year==year && $0.received}.map(\.amount).reduce(0,+)}
    func shopping(_ year:Int,done:Bool)->Int {tasks.filter{$0.year==year && $0.done==done}.map(\.cost).reduce(0,+)}

    /// The new notes to fetch from the bank, each envelope filled with as few notes as possible.
    static let notes=[500_000,200_000,100_000,50_000,20_000,10_000,5_000,2_000,1_000]
    static func change(_ amounts:[Int])->(notes:[(note:Int,count:Int)],rest:Int) {
        var count=[Int](repeating:0,count:notes.count),rest=0
        for amount in amounts {
            var left=max(0,amount)
            for (i,note) in notes.enumerated() {
                count[i]+=left/note
                left%=note
            }
            rest+=left
        }
        return (notes.indices.filter{count[$0]>0}.map{(notes[$0],count[$0])},rest)
    }
    private static func plain(_ s:String)->String {
        s.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
    }
    /// What the same person got, or gave, at the most recent earlier Tet.
    func before(_ name:String,_ year:Int,received:Bool)->Lixi? {
        let key=Self.plain(name)
        guard !key.isEmpty else{return nil}
        return gifts.filter{$0.year<year && $0.received==received && Self.plain($0.name)==key && $0.amount>0}.max{$0.year<$1.year}
    }
    /// Last Tet's names, with their amounts, for everyone not on this year's list yet.
    func carried(to year:Int)->[Lixi] {
        guard let last=gifts.filter({$0.year<year && !$0.received}).map(\.year).max() else{return []}
        let known=Set(gifts.filter{$0.year==year && !$0.received}.map{Self.plain($0.name)})
        return gifts.filter{$0.year==last && !$0.received && !known.contains(Self.plain($0.name))}
            .map{Lixi(year:year,name:$0.name,group:$0.group,amount:$0.amount)}
    }
    /// Started late, the early chores move to today instead of being overdue from the first minute.
    static func starter(_ year:Int,today:Int=Int.min/2)->[TetTask] {
        guard let first=first(year) else{return []}
        let kitchen=Day.from(year-1,12,23,false).map{first.id-$0.id} ?? 7
        let list:[(Int,Int,String)]=[
            (28,3,"Đặt vé xe, vé tàu về quê"),(24,3,"Lên danh sách quà biếu nội ngoại"),(20,3,"Đổi tiền mới để lì xì"),(16,1,"Mua bao lì xì"),
            (15,0,"Sửa đồ hỏng, thay bóng đèn"),(12,1,"Mua quần áo mới cho cả nhà"),(10,1,"Đặt bánh chưng, giò chả"),
            (kitchen,2,"Cúng ông Công, ông Táo"),(6,0,"Dọn nhà, giặt chăn màn"),(6,2,"Tảo mộ, mời ông bà về ăn Tết"),(5,1,"Mua đào, mai hoặc quất"),
            (4,2,"Lau dọn bàn thờ"),(4,1,"Mua bánh kẹo, mứt, hạt dưa, nước uống"),(3,1,"Đi chợ Tết: thịt, rau, đồ khô"),(2,2,"Bày mâm ngũ quả"),
            (1,2,"Nấu mâm cơm tất niên"),(1,2,"Sắp mâm cúng giao thừa"),(1,0,"Đổ rác, xem lại điện nước trước giao thừa")]
        return list.map{TetTask(year:year,title:$0.2,group:$0.1,before:min($0.0,max(1,first.id-today)))}
    }

    // MARK: Calendar and wallet
    func event(_ g:Lixi,old:Reminder?)->Reminder? {
        guard wallet,g.done,g.amount>0,let day=g.day else{return nil}
        var r=old ?? Reminder(id:g.id,start:day,hour:9,alerts:[],category:6)
        r.start=day
        r.title=(g.received ? "Nhận lì xì · ":"Lì xì · ")+g.name
        r.money=g.received ? g.amount:-g.amount
        r.spend=g.received ? nil:7
        return r
    }
    func event(_ t:TetTask,old:Reminder?,today:Int)->Reminder? {
        let paid=wallet && t.done && t.cost>0
        guard paid || t.remind,let first=Self.first(t.year) else{return nil}
        var r=old ?? Reminder(id:t.id,start:today,hour:8,category:7)
        r.title=t.title
        if t.done {
            r.start=t.day ?? today
            r.completed=[r.start]
            r.alerts=[]
        } else {
            let due=first.id-t.before
            if r.start != due && (old==nil || old?.completed?.isEmpty == false) {r.start=max(due,today)}
            r.completed=nil
            if r.alerts.isEmpty {r.alerts=[0]}
        }
        r.money=paid ? -t.cost:nil
        r.spend=paid ? t.spend:nil
        return r
    }
    /// The calendar after the entries with these ids changed. Everything else stays as it is.
    func written(_ ids:Set<UUID>,into events:[Reminder],today:Int)->[Reminder] {
        var list=events
        for id in ids {
            let at=list.firstIndex{$0.id==id}
            let old=at.map{list[$0]}
            var next:Reminder?
            if let g=gifts.first(where:{$0.id==id}) {next=event(g,old:old)}
            else if let t=tasks.first(where:{$0.id==id}) {next=event(t,old:old,today:today)}
            if let at=at {
                if let next=next {list[at]=next} else {list.remove(at:at)}
            } else if let next=next {list.append(next)}
        }
        return list
    }
    /// Takes over what was changed in the wallet or ticked in the plan.
    func following(_ events:[Reminder])->TetBook {
        let mine=Set(gifts.map(\.id)+tasks.map(\.id))
        let rows=Dictionary(events.filter{mine.contains($0.id)}.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        var book=self
        for i in book.gifts.indices {
            guard let r=rows[book.gifts[i].id],let money=r.money,money != 0,abs(money)<=Self.most else{continue}
            book.gifts[i].amount=abs(money)
            book.gifts[i].received=money>0
            book.gifts[i].day=r.start
        }
        for i in book.tasks.indices {
            guard let r=rows[book.tasks[i].id] else{book.tasks[i].remind=false;continue}
            let done=r.completed?.contains(r.start) == true
            if done && !book.tasks[i].done {book.tasks[i].day=r.start}
            if !done {book.tasks[i].day=nil}
            book.tasks[i].done=done
            if let money=r.money,money<0,-money<=Self.most {book.tasks[i].cost = -money}
        }
        return book
    }
    /// Used by a restore: only adds what is missing.
    func adding(_ other:TetBook)->TetBook {
        var book=self
        let known=Set(gifts.map(\.id)+tasks.map(\.id))
        book.gifts+=other.gifts.filter{!known.contains($0.id)}
        book.tasks+=other.tasks.filter{!known.contains($0.id)}
        book.limits.merge(other.limits){mine,_ in mine}
        return book
    }
}
