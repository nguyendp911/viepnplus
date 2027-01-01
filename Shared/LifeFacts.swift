import SwiftUI

/// 3D widgets that follow the day: weather, tasks, water, habits, family days and the sun.
enum LifeForm:String,CaseIterable,Identifiable {
    case weather,tasks,water,habit,family,sun
    var id:String {rawValue}
    var index:Int {Self.allCases.firstIndex(of:self) ?? 0}
    var kind:String {"ViePNLife."+rawValue}
    var title:String {["Thời tiết","Việc hôm nay","Uống nước","Thói quen","Ngày nhớ","Mặt trời"][index]}
    var note:String {
        ["Nhiệt độ bây giờ và năm mốc giờ tới, mây mưa là khối nổi.","Lịch và việc trong Kế hoạch, chạm vòng tròn để đánh dấu xong.","Ly nước đầy dần theo ngày, chạm dấu cộng để thêm một ly.",
         "Bảy ngày gần nhất là bảy cột, chạm để đánh dấu hôm nay.","Giỗ, sinh nhật và kỷ niệm gần nhất đặt trên bệ.","Mặt trời đi trên vòng cung, kèm giờ mọc và lặn."][index]
    }
    var natural:CraftStyle {[.ocean,.porcelain,.mint,.graphite,.sakura,.sunset][index]}
    /// Only the tasks have enough to say for the large size.
    var sizes:[CraftSize] {self == .tasks ? [.small,.medium,.large]:[.small,.medium]}
}
enum SkyLook {
    case sun,part,cloud,rain,storm,fog,snow,moon,moonPart
    init(_ code:Int,_ hour:Int) {
        let night=SkyWords.night(hour)
        switch code {
        case 0:self=night ? .moon:.sun
        case 1,2:self=night ? .moonPart:.part
        case 45...48:self = .fog
        case 51...67,80...82:self = .rain
        case 71...77,85,86:self = .snow
        case 95...99:self = .storm
        default:self = .cloud
        }
    }
    var wet:Bool {self == .rain || self == .storm || self == .snow}
    /// The sun and the moon are pictures of the app.
    var art:String? {
        switch self {
        case .sun,.part:return "SolarDay"
        case .moon,.moonPart:return "Crescent"
        default:return nil
        }
    }
}
struct LifeFacts {
    var now:Date
    var sky:SkyNow?
    /// Nil when the app has not been opened yet, or shares no group with the widget.
    var board:PlanBoard?
    var counts=LockCounts()
    var goal=8
    var moments:[LockMoment]?
    var habit="Thói quen"
    var spot=0
    var day:Day {Day(now).safe}
    var hour:Int {vn.component(.hour,from:now)}
    var minute:Int {hour*60+vn.component(.minute,from:now)}
    var cups:Int {counts.cups[day.id] ?? 0}
    var known:Bool {board.map{$0.until>=day.id} ?? false}
    var rows:[PlanRow] {board?.on(day) ?? []}
    var open:Int {rows.filter{!$0.done}.count}
    var coming:[LockMoment] {(moments ?? []).filter{$0.day>=day.id}}
    var done:Bool {counts.done(habit,on:day.id)}
    var streak:Int {counts.streak(habit,on:day.id)}
    var light:(rise:Double,set:Double) {
        let p=LockSpot.points[min(2,max(0,spot))]
        return day.sun(p.0,p.1)
    }
    /// 0 at sunrise, 1 at sunset. Nil at night.
    var sunShare:Double? {
        let l=light,m=Double(minute)
        guard m>=l.rise,m<l.set else{return nil}
        return (m-l.rise)/(l.set-l.rise)
    }
    func wait(_ m:LockMoment)->String {m.day==day.id ? "Hôm nay":"\(m.day-day.id) ngày"}
    static func picture(_ m:LockMoment)->String {["Ancestor","Cake","Rings"][min(2,max(0,m.kind))]}
    static func long(_ minutes:Int)->String {
        let h=minutes/60,m=minutes%60
        if h==0 {return "\(m) phút"}
        return m==0 ? "\(h) giờ":"\(h)g \(m)p"
    }
    func spoken(_ k:LifeForm)->String {
        switch k {
        case .weather:
            guard let s=sky else{return "Chưa tải được thời tiết"}
            return "\(s.place) \(s.temp) độ, \(s.words). Thấp \(s.low), cao \(s.high) độ"
        case .tasks:
            if !known {return "Mở ViePN Plus một lần để hiện lịch và việc"}
            return rows.isEmpty ? "Hôm nay không có việc":"Còn \(open) việc hôm nay"
        case .water:return "Uống nước, \(cups) trên \(goal) ly"
        case .habit:return habit+", \(streak) ngày liền, hôm nay "+(done ? "đã xong":"chưa xong")
        case .family:
            guard let m=coming.first else{return "Chưa có ngày nhớ"}
            return m.title+", "+wait(m).lowercased()
        case .sun:return "Mặt trời mọc \(LockSpot.clock(light.rise)), lặn \(LockSpot.clock(light.set))"
        }
    }
    static func sample(_ now:Date=Date())->LifeFacts {
        let day=Day(now).safe
        var counts=LockCounts()
        counts.cups=[day.id:5]
        counts.habits=["Đi bộ":[6,5,3,2,1].map{day.id-$0}]
        return LifeFacts(now:now,sky:.sample(now),board:.sample(now),counts:counts,goal:8,
                         moments:[LockMoment(day:day.id+12,title:"Sinh nhật mẹ",kind:1),LockMoment(day:day.id+29,title:"Giỗ ông nội",kind:0),LockMoment(day:day.id+54,title:"Kỷ niệm ngày cưới",kind:2)],habit:"Đi bộ")
    }
}
