import Foundation

/// A small book of its own for one page: one file, checked before it is written, merged by a restore.
protocol ShelfValue:Codable,Equatable {
    init()
    static var file:String {get}
    var valid:Bool {get}
    /// Used by a restore: only adds what is missing.
    func adding(_ other:Self)->Self
}

// MARK: The first guest of the year

/// How two lunar birth years go together in folk belief. Years only, nothing about the people.
enum YearMatch {
    struct Note:Hashable {
        let text:String
        /// 1 speaks for it, -1 against it.
        let side:Int
    }
    static let elementNames=["Mộc","Hỏa","Thổ","Kim","Thủy"]
    /// Nạp âm of the thirty pairs of the cycle, as places in `elementNames`.
    private static let sounds=[3,1,0,2,3,1,4,2,3,0,4,2,1,0,4,3,1,0,2,3,1,4,2,3,0,4,2,1,0,4]
    private static func wrap(_ n:Int,_ m:Int)->Int {(n%m+m)%m}
    static func element(_ year:Int)->Int {sounds[wrap(year-1984,60)/2]}
    static func branch(_ year:Int)->Int {wrap(year-4,12)}
    static func stem(_ year:Int)->Int {wrap(year-4,10)}

    enum Branch {case six,three,same,clash,harm,plain}
    static func branches(_ a:Int,_ b:Int)->Branch {
        let x=branch(a),y=branch(b),gap=wrap(x-y,12)
        if gap==0 {return .same}
        if gap==6 {return .clash}
        if gap==4 || gap==8 {return .three}
        if (x+y)%12==1 {return .six}
        if (x+y)%12==7 {return .harm}
        return .plain
    }
    /// What speaks for and against a guest born in `guest`, held against another year.
    static func compare(_ guest:Int,_ other:Int,_ name:String)->(score:Int,notes:[Note]) {
        var score=0,notes=[Note]()
        let mine=animals[branch(guest)],theirs=animals[branch(other)]
        switch branches(guest,other) {
        case .six:score+=4;notes.append(Note(text:"\(mine) lục hợp \(theirs) của \(name)",side:1))
        case .three:score+=4;notes.append(Note(text:"\(mine) tam hợp \(theirs) của \(name)",side:1))
        case .clash:score-=6;notes.append(Note(text:"\(mine) xung \(theirs) của \(name)",side:-1))
        case .harm:score-=2;notes.append(Note(text:"\(mine) lục hại \(theirs) của \(name)",side:-1))
        case .same:score+=1
        case .plain:break
        }
        let a=stem(guest),b=stem(other)
        if abs(a-b)==5 {score+=2;notes.append(Note(text:"Can \(stems[a]) hợp \(stems[b])",side:1))}
        // Giáp Canh, Ất Tân, Bính Nhâm and Đinh Quý stand against each other.
        if abs(a-b)==6 {score-=1;notes.append(Note(text:"Can \(stems[a]) phá \(stems[b])",side:-1))}
        let e=element(guest),f=element(other)
        if wrap(f-e,5)==1 || wrap(e-f,5)==1 {
            score+=2
            let (from,to)=wrap(f-e,5)==1 ? (e,f):(f,e)
            notes.append(Note(text:"Mệnh \(elementNames[from]) sinh \(elementNames[to])",side:1))
        } else if e==f {score+=1}
        else {
            score-=1
            let (from,to)=wrap(f-e,5)==2 ? (e,f):(f,e)
            notes.append(Note(text:"Mệnh \(elementNames[from]) khắc \(elementNames[to])",side:-1))
        }
        return (score,notes)
    }
}
struct FirstGuest {
    let born:Int
    let score:Int
    let notes:[YearMatch.Note]
    /// 0 very good, 1 good, 2 neither, 3 better not.
    let level:Int
    static let levels=["Rất hợp","Hợp","Bình thường","Nên tránh"]
    init(born:Int,host:Int,year:Int) {
        self.born=born
        let a=YearMatch.compare(born,host,"gia chủ"),b=YearMatch.compare(born,year,"năm mới")
        // The host counts more than the year.
        score=a.score*2+b.score
        var seen=Set<YearMatch.Note>()
        var all=[YearMatch.Note]()
        for note in a.notes+b.notes where seen.insert(note).inserted {all.append(note)}
        notes=all.filter{$0.side>0}+all.filter{$0.side<0}
        let clash=YearMatch.branches(born,host) == .clash || YearMatch.branches(born,year) == .clash
        if clash || score < -4 {level=3}
        else if score>=9 {level=0}
        else {level=score>=3 ? 1:2}
    }
    /// The best birth years among grown-ups, the youngest first when they are equal.
    static func best(host:Int,year:Int,count:Int=8)->[FirstGuest] {
        var list=[FirstGuest]()
        for born in (year-76)...(year-17) {
            let guest=FirstGuest(born:born,host:host,year:year)
            if guest.level<2 {list.append(guest)}
        }
        list.sort{a,b in
            if a.score==b.score {return a.born>b.born}
            return a.score>b.score
        }
        return Array(list.prefix(count))
    }
    /// Lucky hours of the morning a guest can really come, and the one right after midnight.
    static func hours(_ day:Day)->[Int] {day.hours.filter{$0==0 || (3...8).contains($0)}}
}

// MARK: The tray of offerings and its market list

struct Need {
    let name:String
    /// For one tray of six people, or for the whole feast when it does not grow.
    let amount:Double
    let unit:String
    let aisle:Int
    var grows=true
    static let aisles=["Thịt, cá, trứng","Rau, củ, quả","Đồ khô, bánh","Hoa, đồ lễ","Nhà mình thêm"]
    static let icons=["fish.fill","carrot.fill","basket.fill","flame.fill","heart.fill"]
}
struct Dish:Identifiable {
    let id:String
    let name:String
    /// Picture of its own, plate included. Dishes without one show an older picture or their name on a drawn plate.
    let picture:String
    var older:String?
    let needs:[Need]
    /// Without meat or fish.
    var plain=false

    /// One statement each: as a single literal the compiler gives up on it.
    static let all:[Dish]={
        var list=[Dish]()
        list.append(Dish(id:"ga",name:"Gà luộc",picture:"DishGa",needs:[Need(name:"Gà ta",amount:1,unit:"con",aisle:0),Need(name:"Chanh, lá chanh",amount:1,unit:"phần",aisle:1,grows:false)]))
        list.append(Dish(id:"xoi",name:"Xôi gấc",picture:"DishXoi",needs:[Need(name:"Gạo nếp",amount:600,unit:"g",aisle:2),Need(name:"Gấc",amount:1,unit:"quả",aisle:1,grows:false),Need(name:"Đường",amount:100,unit:"g",aisle:2)],plain:true))
        list.append(Dish(id:"chung",name:"Bánh chưng",picture:"DishChung",older:"Tet",needs:[Need(name:"Bánh chưng",amount:1,unit:"cái",aisle:2)]))
        list.append(Dish(id:"tet",name:"Bánh tét",picture:"DishTet",older:"TetRoll",needs:[Need(name:"Bánh tét",amount:1,unit:"đòn",aisle:2)]))
        list.append(Dish(id:"gio",name:"Giò lụa",picture:"DishGio",needs:[Need(name:"Giò lụa",amount:500,unit:"g",aisle:0)]))
        list.append(Dish(id:"nem",name:"Nem rán",picture:"DishNem",needs:[Need(name:"Thịt nạc vai xay",amount:400,unit:"g",aisle:0),Need(name:"Trứng",amount:2,unit:"quả",aisle:0),Need(name:"Bánh đa nem",amount:30,unit:"cái",aisle:2),
                Need(name:"Miến",amount:50,unit:"g",aisle:2),Need(name:"Mộc nhĩ, nấm hương",amount:50,unit:"g",aisle:2),Need(name:"Cà rốt",amount:1,unit:"củ",aisle:1),Need(name:"Giá đỗ",amount:100,unit:"g",aisle:1)]))
        list.append(Dish(id:"mang",name:"Canh măng",picture:"DishMang",needs:[Need(name:"Măng khô",amount:200,unit:"g",aisle:2),Need(name:"Chân giò",amount:1000,unit:"g",aisle:0),Need(name:"Hành lá, mùi",amount:100,unit:"g",aisle:1)]))
        list.append(Dish(id:"qua",name:"Khổ qua nhồi",picture:"DishQua",needs:[Need(name:"Khổ qua",amount:6,unit:"quả",aisle:1),Need(name:"Thịt nạc vai xay",amount:300,unit:"g",aisle:0),Need(name:"Mộc nhĩ, nấm hương",amount:50,unit:"g",aisle:2)]))
        list.append(Dish(id:"mien",name:"Miến gà",picture:"DishMien",needs:[Need(name:"Miến",amount:200,unit:"g",aisle:2),Need(name:"Lòng gà",amount:300,unit:"g",aisle:0),Need(name:"Hành lá, mùi",amount:50,unit:"g",aisle:1)]))
        list.append(Dish(id:"kho",name:"Thịt kho trứng",picture:"DishKho",needs:[Need(name:"Thịt ba chỉ",amount:1000,unit:"g",aisle:0),Need(name:"Trứng vịt",amount:6,unit:"quả",aisle:0),Need(name:"Dừa xiêm",amount:2,unit:"quả",aisle:1)]))
        list.append(Dish(id:"dua",name:"Dưa hành",picture:"DishDua",needs:[Need(name:"Dưa hành hoặc củ kiệu",amount:300,unit:"g",aisle:1)],plain:true))
        list.append(Dish(id:"rau",name:"Rau củ xào",picture:"DishRau",needs:[Need(name:"Súp lơ",amount:1,unit:"cây",aisle:1),Need(name:"Cà rốt",amount:2,unit:"củ",aisle:1),Need(name:"Mộc nhĩ, nấm hương",amount:50,unit:"g",aisle:2)],plain:true))
        list.append(Dish(id:"nemchay",name:"Nem chay",picture:"DishNem",needs:[Need(name:"Bánh đa nem",amount:30,unit:"cái",aisle:2),Need(name:"Đậu phụ",amount:2,unit:"bìa",aisle:1),Need(name:"Khoai môn",amount:300,unit:"g",aisle:1),
                Need(name:"Cà rốt",amount:1,unit:"củ",aisle:1),Need(name:"Miến",amount:50,unit:"g",aisle:2),Need(name:"Mộc nhĩ, nấm hương",amount:50,unit:"g",aisle:2)],plain:true))
        list.append(Dish(id:"dau",name:"Đậu sốt cà",picture:"DishDau",needs:[Need(name:"Đậu phụ",amount:5,unit:"bìa",aisle:1),Need(name:"Cà chua",amount:3,unit:"quả",aisle:1)],plain:true))
        list.append(Dish(id:"nam",name:"Canh nấm",picture:"DishNam",needs:[Need(name:"Nấm tươi",amount:300,unit:"g",aisle:1),Need(name:"Cà rốt",amount:1,unit:"củ",aisle:1),Need(name:"Khoai tây",amount:2,unit:"củ",aisle:1)],plain:true))
        list.append(Dish(id:"che",name:"Chè đỗ xanh",picture:"DishChe",needs:[Need(name:"Đỗ xanh",amount:400,unit:"g",aisle:2),Need(name:"Đường",amount:250,unit:"g",aisle:2)],plain:true))
        list.append(Dish(id:"nguqua",name:"Mâm ngũ quả",picture:"DishNguQua",needs:[Need(name:"Trái cây năm loại",amount:1,unit:"mâm",aisle:1,grows:false)],plain:true))
        list.append(Dish(id:"keo",name:"Bánh kẹo, mứt",picture:"DishKeo",older:"Gift",needs:[Need(name:"Bánh kẹo, mứt",amount:1,unit:"hộp",aisle:2,grows:false)],plain:true))
        list.append(Dish(id:"hoa",name:"Hoa tươi",picture:"DishHoa",older:"Vesak",needs:[Need(name:"Hoa tươi",amount:1,unit:"bó",aisle:3,grows:false)],plain:true))
        list.append(Dish(id:"huong",name:"Hương, nến",picture:"DishHuong",older:"Ancestor",needs:[Need(name:"Hương",amount:1,unit:"bó",aisle:3,grows:false),Need(name:"Nến hoặc dầu đèn",amount:1,unit:"cặp",aisle:3,grows:false)],plain:true))
        list.append(Dish(id:"trau",name:"Trầu cau",picture:"DishTrau",needs:[Need(name:"Trầu cau",amount:1,unit:"phần",aisle:3,grows:false)],plain:true))
        list.append(Dish(id:"tra",name:"Trà, rượu",picture:"DishTra",older:"Tea",needs:[Need(name:"Trà",amount:1,unit:"gói",aisle:2,grows:false),Need(name:"Rượu cúng",amount:1,unit:"chai",aisle:3,grows:false)],plain:true))
        list.append(Dish(id:"ca",name:"Cá chép",picture:"DishCa",older:"Carp",needs:[Need(name:"Cá chép sống",amount:3,unit:"con",aisle:0,grows:false)]))
        list.append(Dish(id:"mu",name:"Mũ áo ông Táo",picture:"DishMu",needs:[Need(name:"Mũ áo ông Táo",amount:1,unit:"bộ",aisle:3,grows:false)],plain:true))
        list.append(Dish(id:"gaomuoi",name:"Gạo, muối",picture:"DishGao",needs:[Need(name:"Gạo, muối rắc lễ",amount:1,unit:"đĩa",aisle:3,grows:false),Need(name:"Vàng mã",amount:1,unit:"bộ",aisle:3,grows:false)],plain:true))
        return list
    }()
    static let byID=Dictionary(uniqueKeysWithValues:all.map{($0.id,$0)})
}
enum Feast:Int,CaseIterable,Identifiable {
    case kitchen,yearEnd,midnight,memorial,plain
    var id:Int {rawValue}
    var title:String {["Ông Công ông Táo","Tất niên","Giao thừa","Ngày giỗ","Mâm chay"][rawValue]}
    var art:String {["Carp","Tet","Fireworks","Ancestor","Vesak"][rawValue]}
    /// Prayer in Rite.all.
    var rite:Int {[6,5,5,3,1][rawValue]}
    /// Home dishes differ between the north and the south only where a family meal follows.
    var regional:Bool {self == .yearEnd || self == .memorial || self == .midnight}
    private static let south=["chung":"tet","mang":"qua","mien":"kho"]
    func start(south:Bool)->[String] {
        let list:[String]
        switch self {
        case .kitchen:list=["ga","xoi","gio","che","nguqua","ca","mu","hoa","huong","trau","tra"]
        case .yearEnd:list=["ga","chung","gio","nem","mang","mien","dua","nguqua","hoa","huong","tra"]
        case .midnight:list=["ga","xoi","chung","nguqua","keo","gaomuoi","hoa","huong","trau","tra"]
        case .memorial:list=["ga","xoi","gio","nem","mang","mien","rau","nguqua","hoa","huong","trau","tra"]
        case .plain:list=["xoi","nemchay","dau","nam","rau","che","nguqua","hoa","huong","tra"]
        }
        return south && regional ? list.map{Self.south[$0] ?? $0}:list
    }
    /// The next day of this feast, and its name when the calendar knows one.
    func next(_ from:Day,events:[Reminder])->(day:Day,title:String)? {
        for offer in Offering.upcoming(from,days:390,events:events) {
            let d=Day(offer.day)
            let fits:Bool
            switch self {
            case .kitchen:fits=d.lm==12 && d.ld==23 && offer.items != Offering.memorial
            case .yearEnd,.midnight:fits=d.tet==1 && offer.items != Offering.memorial
            case .memorial:fits=offer.items==Offering.memorial
            case .plain:fits=offer.items==Offering.monthly
            }
            if fits {return (d,self == .memorial || self == .plain ? offer.title:title)}
        }
        return nil
    }
}
/// What one family puts on the tray for one feast.
struct TrayPlan:Codable,Equatable {
    var people=6
    var south=false
    var dishes=[String]()
    /// Dishes or things the family adds itself.
    var extra=[String]()
    var bought=Set<String>()

    struct Line:Identifiable,Equatable {
        let name:String
        let amount:String
        let aisle:Int
        var id:String {name}
    }
    static let most=60
    /// What has to be bought, the same thing of several dishes added up.
    var shopping:[Line] {
        var order=[String](),sums=[String:(Double,Need)]()
        for dish in dishes.compactMap({Dish.byID[$0]}) {
            for need in dish.needs {
                let more=need.grows ? need.amount*Double(people)/6:need.amount
                let key=need.name+"|"+need.unit
                if let old=sums[key] {sums[key]=(need.grows ? old.0+more:max(old.0,more),need)}
                else {sums[key]=(more,need);order.append(key)}
            }
        }
        var lines=[Line]()
        for key in order {
            guard let (amount,need)=sums[key] else{continue}
            lines.append(Line(name:need.name,amount:Self.written(amount,need.unit),aisle:need.aisle))
        }
        for name in extra {lines.append(Line(name:name,amount:"",aisle:4))}
        return Need.aisles.indices.flatMap{aisle in lines.filter{$0.aisle==aisle}}
    }
    /// Amounts people can ask for at a market: whole pieces, and grams in fifties.
    static func written(_ raw:Double,_ unit:String)->String {
        guard unit=="g" else{return "\(max(1,Int((raw-0.34).rounded(.up)))) \(unit)"}
        let step=raw>=1000 ? 100.0:50.0
        let grams=Int(max(1,(raw/step-0.34).rounded(.up))*step)
        guard grams>=1000 else{return "\(grams) g"}
        return grams%1000==0 ? "\(grams/1000) kg":"\(grams/1000),\(grams%1000/100) kg"
    }
    var left:Int {shopping.filter{!bought.contains($0.name)}.count}
    /// The list as a message.
    func message(_ title:String)->String {
        var rows=["Đi chợ: \(title), \(people) người"]
        for aisle in Need.aisles.indices {
            let list=shopping.filter{$0.aisle==aisle}
            if list.isEmpty {continue}
            rows.append("")
            rows.append(Need.aisles[aisle])
            for line in list {
                var text="• "+line.name
                if !line.amount.isEmpty {text+=": "+line.amount}
                if bought.contains(line.name) {text+=" (đã mua)"}
                rows.append(text)
            }
        }
        return rows.joined(separator:"\n")
    }
    var valid:Bool {(1...Self.most).contains(people) && dishes.count<=Dish.all.count && extra.count<=40 && extra.allSatisfy{$0.count<=60}}
}
struct TrayBook:ShelfValue {
    static let file="MamCung.json"
    /// By feast.
    var plans=[Int:TrayPlan]()
    func plan(_ f:Feast)->TrayPlan {plans[f.rawValue] ?? TrayPlan(dishes:f.start(south:false))}
    var valid:Bool {plans.allSatisfy{Feast(rawValue:$0.key) != nil && $0.value.valid}}
    func adding(_ other:TrayBook)->TrayBook {
        var b=self
        b.plans.merge(other.plans){mine,_ in mine}
        return b
    }
}

// MARK: Picking a lucky wish

struct LuckyWish:Identifiable {
    let id:Int
    let word:String
    let lines:[String]
    /// Better for someone who still learns.
    var young=false
    private static let raw:[(String,String,String)]=[
        ("Phúc","Nhà đông con cháu sum vầy","Phúc như nước suối đong đầy quanh năm"),
        ("Lộc","Cành mai nở cánh vàng tươi","Lộc về trước cửa, tiếng cười trong sân"),
        ("Thọ","Ông bà như gốc tùng xanh","Trăm mùa lá thắm, vững cành chở che"),
        ("An","Đi đâu chân cứng đá mềm","Về nhà đèn sáng, êm đềm bữa cơm"),
        ("Khang","Sáng ra một ấm trà xuân","Người vui, lòng nhẹ, ân cần với nhau"),
        ("Tâm","Chữ tài đi với chữ tâm","Việc lành gieo xuống, âm thầm nở hoa"),
        ("Duyên","Gặp nhau là bởi chữ duyên","Nắm tay qua hết mọi miền nắng mưa"),
        ("Học","Mỗi ngày một chữ thêm vào","Tháng năm góp lại, bước cao hơn người"),
        ("Vui","Chuyện buồn gửi gió bay đi","Giữ trong túi áo những gì vui thôi"),
        ("Hòa","Một câu nhịn, chín câu lành","Cơm thơm canh ngọt, để dành cho nhau"),
        ("Thuận","Thuyền ra gặp nước xuôi dòng","Buồm căng gió thuận, thong dong tới bờ"),
        ("Vượng","Nhà bên bếp lửa hồng tươi","Của vào như nước, người người khỏe vui"),
        ("Đức","Cây cao nhờ gốc rễ sâu","Nhà bền nhờ nếp trước sau thảo hiền"),
        ("Tín","Hứa rồi thì giữ cho tròn","Bạn bè thêm quý, tiếng còn thơm lâu"),
        ("May","Ra đường gặp cánh én bay","Việc chưa kịp nghĩ đã may tới nhà"),
        ("Nhàn","Việc nào rồi cũng sẽ xong","Ngồi bên ấm nước, nghe lòng thảnh thơi"),
        ("Hiếu","Xa nhà nhớ gọi về quê","Một câu hỏi nhỏ, mẹ nghe ấm lòng"),
        ("Bền","Đường dài chẳng ngại bước chân","Mỗi ngày đi một, dần dần tới nơi"),
        ("Sáng","Qua đêm trời lại rạng ngời","Điều hay đang đợi ở nơi cuối đường"),
        ("Ấm","Mưa phùn gió bấc mặc trời","Trong nhà đủ mặt, tiếng cười ấm ran"),
        ("Mới","Áo thơm, ngõ sạch, hoa cười","Tháng năm khép lại, người tươi như hoa"),
        ("Xuân","Én về chở nắng qua sông","Mang theo hạt giống đầy đồng tốt tươi"),
        ("Thương","Thương nhau từ chén nước đầy","Nhường nhau tấm áo những ngày gió đông"),
        ("Đủ","Cầu chi cho lắm bạc vàng","Cầu nhà đủ mặt, họ hàng đủ vui")
    ]
    static let all:[LuckyWish]={
        let learning:Set<String>=["Học","Bền","Sáng"]
        var list=[LuckyWish]()
        for (i,w) in raw.enumerated() {
            list.append(LuckyWish(id:i,word:w.0,lines:[w.1,w.2],young:learning.contains(w.0)))
        }
        return list
    }()
}
struct LuckyPick:Codable,Identifiable,Equatable {
    var id=UUID()
    /// Lunar year that begins with this Tet.
    var year:Int
    var name:String
    var wish:Int
    var day:Int
}
struct LuckBook:ShelfValue {
    static let file="HaiLoc.json"
    var picks=[LuckyPick]()
    private static func plain(_ s:String)->String {s.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()}
    func of(_ year:Int)->[LuckyPick] {picks.filter{$0.year==year}}
    func pick(_ name:String,_ year:Int)->LuckyPick? {of(year).first{Self.plain($0.name)==Self.plain(name)}}
    /// Wishes nobody of the house has yet; all of them again once everything was given away.
    func open(_ year:Int)->[LuckyWish] {
        let used=Set(of(year).map(\.wish))
        let free=LuckyWish.all.filter{!used.contains($0.id)}
        return free.isEmpty ? LuckyWish.all:free
    }
    var valid:Bool {
        guard Set(picks.map(\.id)).count==picks.count else{return false}
        for p in picks {
            guard LuckyWish.all.indices.contains(p.wish),!p.name.isEmpty,p.name.count<=60 else{return false}
            guard Day.range.contains(p.day),(1901...2100).contains(p.year) else{return false}
        }
        return true
    }
    func adding(_ other:LuckBook)->LuckBook {
        var b=self
        b.picks+=other.picks.filter{p in !b.picks.contains{$0.id==p.id} && b.pick(p.name,p.year)==nil}
        return b
    }
}
