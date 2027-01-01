import Foundation

// MARK: Papers that run out

struct HomePaper:Codable,Identifiable,Equatable {
    var id=UUID()
    var kind=0
    /// Whose it is, or which car.
    var owner=""
    var expires:Int?
    /// How many days before the end the family wants to hear of it.
    var lead=30
    var note=""
    var photos=[UUID]()
    /// Also stands in the plan with an alert.
    var remind=true
    static let photoLimit=6
    struct Kind {
        let name:String
        let icon:String
        /// Days before the end that leave enough time to renew.
        let lead:Int
        let advice:String
    }
    static let kinds:[Kind]=[
        Kind(name:"Hộ chiếu",icon:"airplane",lead:210,advice:"Nhiều nước đòi hộ chiếu còn hạn ít nhất 6 tháng."),
        Kind(name:"Căn cước",icon:"person.text.rectangle.fill",lead:60,advice:"Xem ngày hết hạn in trên thẻ."),
        Kind(name:"Đăng kiểm xe",icon:"car.fill",lead:21,advice:"Đặt lịch trước để khỏi chờ lâu."),
        Kind(name:"Bảo hiểm xe",icon:"car.side.fill",lead:14,advice:"Mua nối tiếp để không bị ngắt quãng."),
        Kind(name:"Bằng lái xe",icon:"steeringwheel",lead:60,advice:"Xem thời hạn ghi trên bằng."),
        Kind(name:"Bảo hiểm y tế",icon:"cross.case.fill",lead:30,advice:"Gia hạn sớm để không mất thời gian tham gia liên tục."),
        Kind(name:"Bảo hiểm khác",icon:"umbrella.fill",lead:30,advice:"Xem lại mức đóng trước khi gia hạn."),
        Kind(name:"Bảo hành",icon:"wrench.and.screwdriver.fill",lead:21,advice:"Kiểm tra máy trước khi hết bảo hành."),
        Kind(name:"Thị thực, cư trú",icon:"globe.asia.australia.fill",lead:60,advice:"Mỗi nước có thời gian nộp hồ sơ riêng."),
        Kind(name:"Hợp đồng",icon:"signature",lead:45,advice:"Xem điều khoản báo trước."),
        Kind(name:"Giấy tờ khác",icon:"doc.text.fill",lead:30,advice:"")
    ]
    var title:String {owner.isEmpty ? Self.kinds[kind].name:"\(Self.kinds[kind].name) · \(owner)"}
    /// 0 over, 1 inside the lead, 2 fine, 3 no end.
    func state(_ today:Int)->Int {
        guard let end=expires else{return 3}
        return end<today ? 0:end-lead<=today ? 1:2
    }
    func left(_ today:Int)->String {
        guard let end=expires else{return "Không có hạn"}
        let n=end-today
        if n<0 {return n == -1 ? "Hết hạn hôm qua":"Quá hạn \(-n) ngày"}
        if n==0 {return "Hết hạn hôm nay"}
        if n<60 {return "Còn \(n) ngày"}
        return n<730 ? "Còn \(n/30) tháng":"Còn \(n/365) năm"
    }
    /// Its line in the plan: on the day to begin, or today when that is already over.
    func event(old:Reminder?,today:Int)->Reminder? {
        guard remind,let end=expires,end>=today else{return nil}
        var r=old ?? Reminder(id:id,start:today,hour:8,alerts:[0],category:7)
        let begin=max(today,end-lead)
        // A line that already rang stays where it is.
        if old==nil || r.start>today || end-lead>today {r.start=begin}
        r.title="Gia hạn "+Self.kinds[kind].name.lowercased()
        if !owner.isEmpty {r.title+=" · "+owner}
        r.note="Hết hạn ngày "+Day(end).label
        r.family=false
        if r.alerts.isEmpty {r.alerts=[0]}
        return r
    }
    var valid:Bool {
        guard Self.kinds.indices.contains(kind) else{return false}
        guard owner.count<=80 else{return false}
        guard note.count<=2000 else{return false}
        guard Day.range.contains(expires ?? 0) else{return false}
        guard (0...400).contains(lead) else{return false}
        return photos.count<=Self.photoLimit
    }
}
struct PaperBook:ShelfValue {
    static let file="GiayTo.json"
    var papers=[HomePaper]()
    var valid:Bool {Set(papers.map(\.id)).count==papers.count && papers.allSatisfy(\.valid)}
    func adding(_ other:PaperBook)->PaperBook {
        var b=self
        let known=Set(papers.map(\.id))
        b.papers+=other.papers.filter{!known.contains($0.id)}
        return b
    }
    /// What runs out first stands first, without an end last.
    var sorted:[HomePaper] {
        papers.sorted{a,b in
            let x=a.expires ?? Int.max,y=b.expires ?? Int.max
            if x != y {return x<y}
            return a.kind==b.kind ? a.owner<b.owner:a.kind<b.kind
        }
    }
    /// The calendar after this paper changed or went away. Everything else stays as it is.
    func written(_ id:UUID,into events:[Reminder],today:Int)->[Reminder] {
        var list=events
        let at=list.firstIndex{$0.id==id}
        let next=papers.first{$0.id==id}?.event(old:at.map{list[$0]},today:today)
        if let at=at {
            if let next=next {list[at]=next} else {list.remove(at:at)}
        } else if let next=next {list.append(next)}
        return list
    }
}

// MARK: A child grows

struct ChildMeasure:Codable,Identifiable,Equatable {
    var id=UUID()
    var day:Int
    /// Centimetres and kilograms.
    var height:Double?
    var weight:Double?
}
struct ChildMark:Codable,Identifiable,Equatable {
    var id=UUID()
    var day:Int
    var title:String
    var note=""
    var photo:UUID?
    static let ideas=["Nụ cười đầu tiên","Biết lẫy","Biết ngồi","Chiếc răng đầu","Biết bò","Gọi ba, gọi mẹ","Bước đi đầu tiên","Thôi nôi","Ngày đầu đi học","Tự đạp xe"]
}
struct ChildPhoto:Codable,Identifiable,Equatable {
    /// Also the name of the file.
    var id:UUID
    var day:Int
}
struct HomeChild:Codable,Identifiable,Equatable {
    var id=UUID()
    var name=""
    var birthday:Int
    var girl=false
    var kin:UUID?
    var measures=[ChildMeasure]()
    var marks=[ChildMark]()
    var photos=[ChildPhoto]()

    /// Whole months lived on a day.
    func months(_ day:Int)->Int {
        let a=Day(birthday),b=Day(day)
        let n=(b.y-a.y)*12+b.m-a.m
        // Born on the 31st, a shorter month is full on its last day.
        return max(0,b.d<min(a.d,b.count) ? n-1:n)
    }
    func age(_ day:Int)->String {
        if day<birthday {return "Chưa chào đời"}
        let n=months(day)
        if n==0 {return "\(day-birthday) ngày tuổi"}
        if n<24 {return "\(n) tháng tuổi"}
        return n%12==0 ? "\(n/12) tuổi":"\(n/12) tuổi \(n%12) tháng"
    }
    func latest(_ key:KeyPath<ChildMeasure,Double?>)->(value:Double,day:Int)? {
        var found:(value:Double,day:Int)?
        for m in measures {
            guard let v=m[keyPath:key] else{continue}
            if let f=found,f.day>m.day {continue}
            found=(v,m.day)
        }
        return found
    }
    /// Since the measure before the last one.
    func gain(_ key:KeyPath<ChildMeasure,Double?>)->Double? {
        let list=measures.filter{$0[keyPath:key] != nil}.sorted{$0.day<$1.day}.compactMap{$0[keyPath:key]}
        return list.count<2 ? nil:list[list.count-1]-list[list.count-2]
    }
    var valid:Bool {
        guard name.count<=60,Day.range.contains(birthday),measures.count<=2000,marks.count<=1000,photos.count<=1000 else{return false}
        for m in measures {
            let tall:Double=m.height ?? 50,heavy:Double=m.weight ?? 5
            guard Day.range.contains(m.day),tall>=20,tall<=230,heavy>=0.5,heavy<=250 else{return false}
        }
        for m in marks {
            guard Day.range.contains(m.day),m.title.count<=120,m.note.count<=2000 else{return false}
        }
        return photos.allSatisfy{Day.range.contains($0.day)}
    }
    /// Every picture this child points to.
    var files:[UUID] {photos.map(\.id)+marks.compactMap(\.photo)}
}
struct ChildBook:ShelfValue {
    static let file="ConLon.json"
    var children=[HomeChild]()
    var valid:Bool {Set(children.map(\.id)).count==children.count && children.allSatisfy(\.valid)}
    func adding(_ other:ChildBook)->ChildBook {
        var b=self
        for c in other.children {
            guard let i=b.children.firstIndex(where:{$0.id==c.id}) else{b.children.append(c);continue}
            func missing<T:Identifiable>(_ mine:[T],_ theirs:[T])->[T] {let known=Set(mine.map(\.id));return theirs.filter{!known.contains($0.id)}}
            b.children[i].measures+=missing(b.children[i].measures,c.measures)
            b.children[i].marks+=missing(b.children[i].marks,c.marks)
            b.children[i].photos+=missing(b.children[i].photos,c.photos)
        }
        return b
    }
}
/// WHO Child Growth Standards, birth to five years: median and two standard deviations to each side.
/// Worked out from the LMS tables the WHO publishes with its own software (WorldHealthOrganization/anthro).
enum GrowthChart {
    static let months=[0,1,2,3,4,5,6,7,8,9,10,11,12,15,18,21,24,30,36,42,48,54,60]
    private static let boyHeight:[[Double]]=[
        [46.1,50.8,54.4,57.3,59.7,61.7,63.4,64.8,66.2,67.5,68.7,69.9,71.0,74.1,76.9,79.4,81.7,85.1,88.7,91.9,94.9,97.8,100.7],
        [49.9,54.7,58.4,61.4,63.9,65.9,67.6,69.2,70.6,72.0,73.3,74.5,75.7,79.2,82.3,85.1,87.8,91.9,96.1,99.8,103.3,106.7,110.0],
        [53.7,58.6,62.4,65.5,68.1,70.1,71.9,73.5,75.0,76.5,77.8,79.2,80.5,84.2,87.7,90.9,93.9,98.7,103.5,107.8,111.7,115.5,119.2]]
    private static let girlHeight:[[Double]]=[
        [45.4,49.7,53.0,55.6,57.8,59.6,61.2,62.7,64.0,65.3,66.5,67.7,68.9,72.0,74.9,77.5,80.0,83.6,87.4,90.9,94.1,97.1,99.9],
        [49.1,53.6,57.1,59.8,62.1,64.0,65.8,67.3,68.8,70.1,71.5,72.8,74.0,77.5,80.7,83.7,86.4,90.7,95.1,99.0,102.7,106.2,109.4],
        [52.9,57.5,61.2,64.0,66.4,68.5,70.3,71.9,73.5,75.0,76.4,77.8,79.2,83.0,86.5,89.8,92.9,97.7,102.7,107.2,111.3,115.3,118.9]]
    private static let boyWeight:[[Double]]=[
        [2.5,3.4,4.3,5.0,5.6,6.0,6.4,6.7,6.9,7.1,7.4,7.6,7.7,8.3,8.8,9.2,9.7,10.5,11.3,12.0,12.7,13.4,14.1],
        [3.3,4.5,5.6,6.4,7.0,7.5,7.9,8.3,8.6,8.9,9.2,9.4,9.6,10.3,10.9,11.5,12.1,13.3,14.3,15.3,16.3,17.3,18.3],
        [4.4,5.8,7.1,8.0,8.8,9.3,9.9,10.3,10.7,11.0,11.4,11.7,12.0,12.8,13.7,14.5,15.3,16.9,18.3,19.7,21.2,22.7,24.2]]
    private static let girlWeight:[[Double]]=[
        [2.4,3.1,3.9,4.5,5.0,5.4,5.7,6.0,6.3,6.5,6.7,6.9,7.0,7.6,8.1,8.5,9.0,10.0,10.8,11.6,12.3,13.0,13.7],
        [3.2,4.2,5.1,5.8,6.4,6.9,7.3,7.6,8.0,8.2,8.5,8.7,8.9,9.6,10.2,10.9,11.5,12.7,13.9,15.0,16.1,17.2,18.2],
        [4.2,5.5,6.6,7.5,8.2,8.8,9.3,9.8,10.2,10.5,10.9,11.2,11.5,12.4,13.2,14.0,14.8,16.5,18.1,19.8,21.5,23.2,24.9]]
    struct Point:Identifiable {
        let month:Int
        let low:Double,middle:Double,high:Double
        var id:Int {month}
    }
    static func line(girl:Bool,height:Bool)->[Point] {
        let t=height ? (girl ? girlHeight:boyHeight):(girl ? girlWeight:boyWeight)
        return months.indices.map{Point(month:months[$0],low:t[0][$0],middle:t[1][$0],high:t[2][$0])}
    }
    /// Between two columns of the table the line is straight.
    static func at(_ month:Double,girl:Bool,height:Bool)->Point? {
        let list=line(girl:girl,height:height)
        guard month>=0,let next=list.firstIndex(where:{Double($0.month)>=month}) else{return nil}
        guard next>0 else{return list[0]}
        let a=list[next-1],b=list[next],u=(month-Double(a.month))/Double(b.month-a.month)
        func mix(_ x:Double,_ y:Double)->Double {x+(y-x)*u}
        return Point(month:Int(month),low:mix(a.low,b.low),middle:mix(a.middle,b.middle),high:mix(a.high,b.high))
    }
    /// A plain sentence, never a diagnosis.
    static func words(_ value:Double,month:Double,girl:Bool,height:Bool)->String? {
        guard let p=at(month,girl:girl,height:height) else{return nil}
        if value<p.low || value>p.high {return "Ngoài khoảng thường gặp, nên hỏi bác sĩ"}
        return "Trong khoảng thường gặp"
    }
}

// MARK: The year of the family

/// What the film and the page of a year are made of.
struct YearStory {
    struct Shot:Equatable {
        let id:UUID
        let day:Int
        let liked:Bool
        var captioned=false
    }
    let year:Int
    let photos:Int
    /// By month, January first.
    let counts:[Int]
    /// Chosen for the film, in order of time.
    let chosen:[Shot]
    /// Giỗ, birthdays and other days of the family that fell in this year.
    let days:[(day:Int,title:String)]
    let done:Int

    static func bounds(_ year:Int)->ClosedRange<Int> {
        func first(_ y:Int)->Int {Day(vn.date(from:DateComponents(year:y,month:1,day:1))!).id}
        return first(year)...(first(year+1)-1)
    }
    init(year:Int,shots:[Shot],events:[Reminder],limit:Int=24) {
        self.year=year
        let span=Self.bounds(year)
        let mine=shots.filter{span.contains($0.day)}.sorted{($0.day,$0.id.uuidString)<($1.day,$1.id.uuidString)}
        photos=mine.count
        let months=Dictionary(grouping:mine){Day($0.day).m}
        counts=(1...12).map{months[$0]?.count ?? 0}
        chosen=Self.spread(months,limit:limit)
        var list=[(day:Int,title:String)]()
        for e in events where e.money==nil && ((0...2).contains(e.category ?? -1) || e.countdown==true) && !e.title.isEmpty {
            // Daily lines would fill the year.
            guard ![1,2,3,5].contains(e.mode) else{continue}
            if let day=e.next(span.lowerBound),span.contains(day) {list.append((day,e.title))}
        }
        days=list.sorted{($0.day,$0.title)<($1.day,$1.title)}
        var ticked=0
        for e in events {for day in e.completed ?? [] where span.contains(day) {ticked+=1}}
        done=ticked
    }
    /// Every month gets its turn: first the one liked best of each, then the next of each, until the film is full.
    static func spread(_ months:[Int:[Shot]],limit:Int)->[Shot] {
        var piles=(1...12).compactMap{m->[Shot]? in
            guard let all=months[m],!all.isEmpty else{return nil}
            let best=all.filter(\.liked)+all.filter{!$0.liked && $0.captioned}
            let rest=all.filter{!$0.liked && !$0.captioned}
            // From the rest not the first three of one morning, but some from all over the month.
            let step=max(1,rest.count/3)
            let even=stride(from:0,to:rest.count,by:step).map{rest[$0]}
            return best+even+rest.filter{!even.contains($0)}
        }
        var out=[Shot]()
        while out.count<limit,piles.contains(where:{!$0.isEmpty}) {
            for i in piles.indices where !piles[i].isEmpty && out.count<limit {out.append(piles[i].removeFirst())}
        }
        return out.sorted{($0.day,$0.id.uuidString)<($1.day,$1.id.uuidString)}
    }
    var busiest:Int? {
        guard let top=counts.max(),top>0 else{return nil}
        return counts.firstIndex(of:top).map{$0+1}
    }
}
