import Foundation

/// Sums behind the lock screen extras. Nothing here draws, so the logic tests can run it on their own.
extension Day {
    var direct:Int { (branch+24-((termID+3)%24)/2-2)%12 }
    var duty:String { "Kiến Trừ Mãn Bình Định Chấp Phá Nguy Thành Thu Khai Bế".components(separatedBy:" ")[direct] }
    /// Tài thần of the day.
    var direction:String {
        let dirs = ["Đông Nam","Đông Nam","Đông","Đông","Bắc","Bắc","Đông","Đông","Nam","Nam"]
        return dirs[(id+2440637)%10]
    }
    /// Hỷ thần of the day.
    var joy:String {["Đông Bắc","Tây Bắc","Tây Nam","Nam","Đông Nam"][(id+2440637)%5]}
    /// Minutes after midnight in Vietnam when the sun rises and sets.
    func sun(_ lat:Double,_ lon:Double)->(rise:Double,set:Double) {
        let a = 2*Double.pi*Double((vn.ordinality(of:.day,in:.year,for:date) ?? 1)-1)/365
        let delta = 0.006918-0.399912*cos(a)+0.070257*sin(a)-0.006758*cos(2*a)+0.000907*sin(2*a)-0.002697*cos(3*a)+0.00148*sin(3*a)
        let eq = 229.18*(0.000075+0.001868*cos(a)-0.032077*sin(a)-0.014615*cos(2*a)-0.040849*sin(2*a))
        let p = lat*Double.pi/180
        let half = 720*acos(cos(90.833*Double.pi/180)/(cos(p)*cos(delta))-tan(p)*tan(delta))/Double.pi
        let noon = 1140-4*lon-eq
        return (noon-half,noon+half)
    }
    /// How far the calendar year has gone, today included.
    var yearSpan:(day:Int,total:Int) {
        let start=Day(first).shift(1-m)
        let last=start.shift(11)
        return (id-start.id+1,last.id+last.count-start.id)
    }
}
/// The lucky hours that do not clash with the year of birth.
func personalHours(_ d:Day,_ year:Int)->[Int] {d.hours.filter{($0+6)%12 != (year-4)%12}}

enum LockSpot {
    static let points=[(21.03,105.85),(16.05,108.2),(10.78,106.7)]
    static func clock(_ minutes:Double)->String {let n=Int(minutes.rounded());return String(format:"%02d:%02d",n/60,n%60)}
    /// Degrees clockwise from north.
    static func angle(_ name:String)->Double {
        Double(["Bắc","Đông Bắc","Đông","Đông Nam","Nam","Tây Nam","Tây","Tây Bắc"].firstIndex(of:name) ?? 0)*45
    }
    /// The next hour that suits this birth year, today or tomorrow.
    static func next(_ day:Day,_ hour:Int,_ birth:Int)->(chi:Int,tomorrow:Bool)? {
        let now=Day.chi(hour)
        if hour<23,let i=personalHours(day,birth).first(where:{$0>now}) {return (i,false)}
        return personalHours(Day(day.id+1).safe,birth).first.map{($0,true)}
    }
}

/// What the Premium lock screen widget can show.
enum LockFace:String,CaseIterable,Identifiable {
    case age,path,family,water,habit,sun,year,world,love,korean,note,tasks,focus,term
    var id:String {rawValue}
    var title:String {
        switch self {
        case .age:return "Giờ hợp tuổi"
        case .path:return "Hướng xuất hành"
        case .family:return "Ngày nhớ kế tiếp"
        case .water:return "Uống nước"
        case .habit:return "Thói quen"
        case .sun:return "Mặt trời"
        case .year:return "Tiến độ năm"
        case .world:return "Giờ hai nơi"
        case .love:return "Bên nhau"
        case .korean:return "Tiếng Hàn"
        case .note:return "Lời nhắn"
        case .tasks:return "Việc kế tiếp"
        case .focus:return "Tập trung"
        case .term:return "Tiết khí"
        }
    }
    var guide:String {
        switch self {
        case .age:return "Giờ tốt trong ngày, đã bỏ giờ kỵ tuổi. Nhập Năm sinh âm lịch khi sửa tiện ích."
        case .path:return "Hướng Hỷ thần, Tài thần và trực của ngày."
        case .family:return "Ngày giỗ, sinh nhật và kỷ niệm gần nhất trong Kế hoạch."
        case .water:return "Chạm vào tiện ích để thêm một ly."
        case .habit:return "Chạm để đánh dấu hôm nay. Ghi tên thói quen ở ô Chữ hiển thị."
        case .sun:return "Giờ mặt trời mọc, lặn và độ dài ban ngày."
        case .year:return "Mười hai tháng và số ngày còn lại của năm."
        case .world:return "Giờ Việt Nam cạnh giờ nơi người thân đang ở."
        case .love:return "Đếm số ngày đã bên nhau. Chọn Ngày bắt đầu khi sửa tiện ích."
        case .korean:return "Câu tiếng Hàn của ngày. Chạm để mở phần luyện."
        case .note:return "Một câu bạn tự viết ở ô Chữ hiển thị."
        case .tasks:return "Lịch và việc sắp tới trong Kế hoạch. Chạm để đánh dấu xong."
        case .focus:return "Chạm để bắt đầu đếm ngược 25 phút ngay trên màn hình khóa."
        case .term:return "Tiết khí hiện tại và số ngày tới tiết sau."
        }
    }
    var tappable:Bool {[.water,.habit,.tasks,.focus].contains(self)}
}
/// Places where many Vietnamese families live.
enum LockCity:String,CaseIterable {
    case seoul,tokyo,taipei,sydney,berlin,paris,london,newyork,california
    var title:String {["Seoul","Tokyo","Đài Bắc","Sydney","Berlin","Paris","London","New York","California"][Self.allCases.firstIndex(of:self)!]}
    private var zoneName:String {["Asia/Seoul","Asia/Tokyo","Asia/Taipei","Australia/Sydney","Europe/Berlin","Europe/Paris","Europe/London","America/New_York","America/Los_Angeles"][Self.allCases.firstIndex(of:self)!]}
    private var calendar:Calendar {
        var c=Calendar(identifier:.gregorian)
        c.timeZone=TimeZone(identifier:zoneName) ?? zone
        return c
    }
    func clock(_ now:Date)->String {
        let c=calendar
        return String(format:"%02d:%02d",c.component(.hour,from:now),c.component(.minute,from:now))
    }
    /// Their day against the day in Vietnam: -1, 0 or 1.
    func dayGap(_ now:Date)->Int {
        let c=calendar
        let there=vn.date(from:DateComponents(year:c.component(.year,from:now),month:c.component(.month,from:now),day:c.component(.day,from:now)))!
        return Day(there).id-Day(now).id
    }
}

/// A day of remembrance, birthday or anniversary, copied out of the app for the lock screen.
struct LockMoment:Codable,Equatable {
    let day:Int
    let title:String
    /// 0 remembrance, 1 birthday, 2 anniversary.
    let kind:Int
    static let names=["Ngày giỗ","Sinh nhật","Kỷ niệm"]
    static func make(_ events:[Reminder],from today:Day,names shown:Bool,limit:Int=6,badge:(Reminder)->Int)->[LockMoment] {
        var list=[LockMoment]()
        for e in events {
            let kind=badge(e)
            guard (0...2).contains(kind),let day=e.next(today.id),Day.range.contains(day) else{continue}
            list.append(LockMoment(day:day,title:shown && !e.title.isEmpty ? String(e.title.prefix(40)):names[kind],kind:kind))
        }
        return Array(list.sorted{($0.day,$0.kind,$0.title)<($1.day,$1.kind,$1.title)}.prefix(limit))
    }
}
/// Glasses of water and habits. Days are the numbers used by Day.
struct LockCounts:Codable,Equatable {
    var cups=[Int:Int]()
    var habits=[String:[Int]]()
    static let most=30
    static func key(_ name:String)->String {
        let s=name.trimmingCharacters(in:.whitespacesAndNewlines)
        return s.isEmpty ? "Thói quen":String(s.prefix(40))
    }
    mutating func drink(_ n:Int,on day:Int) {
        cups[day]=min(Self.most,max(0,(cups[day] ?? 0)+n))
        cups=cups.filter{$0.key>day-60}
    }
    mutating func tick(_ name:String,on day:Int) {
        var days=Set(habits[Self.key(name)] ?? [])
        if days.remove(day)==nil {days.insert(day)}
        habits[Self.key(name)]=days.isEmpty ? nil:days.filter{$0>day-400}.sorted()
    }
    func done(_ name:String,on day:Int)->Bool {habits[Self.key(name)]?.contains(day) == true}
    /// Days in a row. An unticked today does not break it before the day is over.
    func streak(_ name:String,on day:Int)->Int {
        let days=Set(habits[Self.key(name)] ?? [])
        var n=days.contains(day) ? day:day-1,count=0
        while days.contains(n) {count+=1;n-=1}
        return count
    }
}

/// A countdown that can be paused and made longer.
struct TimerClock:Codable,Hashable {
    /// A Live Activity lasts eight hours at most.
    static let longest:TimeInterval=8*3600
    var begin:Date
    var end:Date
    /// Seconds left while paused.
    var left:TimeInterval?
    var paused:Bool {left != nil}
    var total:TimeInterval {max(1,end.timeIntervalSince(begin))}
    func over(_ now:Date)->Bool {left==nil && end<=now}
    var share:Double {min(1,max(0,1-(left ?? 0)/total))}
    var leftText:String {
        let n=max(0,Int((left ?? 0).rounded(.up)))
        return n>=3600 ? String(format:"%d:%02d:%02d",n/3600,n/60%60,n%60):String(format:"%d:%02d",n/60,n%60)
    }
    mutating func pause(_ now:Date) {
        guard left==nil,end>now else{return}
        left=end.timeIntervalSince(now)
    }
    mutating func resume(_ now:Date) {
        guard let rest=left else{return}
        let whole=total
        end=now.addingTimeInterval(rest)
        begin=end.addingTimeInterval(-whole)
        left=nil
    }
    mutating func add(_ minutes:Int,_ now:Date) {
        let more=Double(minutes)*60
        if let rest=left {
            let next=min(Self.longest,rest+more)
            end=end.addingTimeInterval(next-rest)
            left=next
        } else if end<=now {begin=now;end=now.addingTimeInterval(more)}
        else {end=min(now.addingTimeInterval(Self.longest),end.addingTimeInterval(more))}
    }
}
struct TimerPreset:Identifiable {
    let id:Int
    let title:String
    let minutes:Int
    let icon:String
    let finish:String
    static let all:[TimerPreset]=[
        TimerPreset(id:0,title:"Tập trung",minutes:25,icon:"target",finish:"Xong một phiên. Nghỉ mắt một chút nhé."),
        TimerPreset(id:1,title:"Nghỉ ngắn",minutes:5,icon:"cup.and.saucer.fill",finish:"Hết giờ nghỉ."),
        TimerPreset(id:2,title:"Tuần hương",minutes:45,icon:"flame.fill",finish:"Hương đã tàn, có thể xin hạ lễ."),
        TimerPreset(id:3,title:"Pha trà",minutes:4,icon:"mug.fill",finish:"Trà đã ngấm."),
        TimerPreset(id:4,title:"Luộc trứng",minutes:9,icon:"timer",finish:"Trứng đã chín."),
        TimerPreset(id:5,title:"Kho thịt",minutes:60,icon:"frying.pan.fill",finish:"Xem lại nồi thịt kho."),
        TimerPreset(id:6,title:"Ngủ trưa",minutes:20,icon:"bed.double.fill",finish:"Dậy thôi nào."),
        TimerPreset(id:7,title:"Nồi bánh chưng",minutes:480,icon:"cooktop.fill",finish:"Bánh chưng đã đủ tám giờ.")
    ]
    var length:String {minutes<60 ? "\(minutes) phút":"\(minutes/60) giờ"+(minutes%60==0 ? "":" \(minutes%60) phút")}
}
