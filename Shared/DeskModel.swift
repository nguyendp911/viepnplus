import Foundation

enum DeskKind:String,CaseIterable,Identifiable {
    case karst, moon, coast, tet, korean, birthday, lanterns, sundial, bonsai
    var id:String { rawValue }
    var art:String { "Desk"+rawValue.capitalized }
    var title:String {
        switch self {
        case .karst:return "Tràng An"
        case .moon:return "Hẹn trăng rằm"
        case .coast:return "Hẹn cuối tuần"
        case .tet:return "Tết sum vầy"
        case .korean:return "Tiếng Hàn"
        case .birthday:return "Sinh nhật"
        case .lanterns:return "Lễ hội"
        case .sundial:return "Giờ hoàng đạo"
        case .bonsai:return "Tháng xanh"
        }
    }
    var guide:String {
        switch self {
        case .karst:return "Xem ngày dương, ngày âm, can chi và tiết khí giữa núi non Tràng An."
        case .moon:return "Đếm đến ngày 15 âm lịch, kể cả tháng nhuận."
        case .coast:return "Xem còn mấy ngày đến cuối tuần và lên kế hoạch cho thứ Bảy, Chủ nhật."
        case .tet:return "Đếm ngược đến mùng Một và xem lịch ba ngày Tết."
        case .korean:return "Mỗi ngày một câu kèm nghĩa tiếng Việt. Chạm để mở bài học và nghe phát âm."
        case .birthday:return "Nhấn giữ widget, chọn Sửa tiện ích để đặt tên và ngày sinh. Tự đếm lại mỗi năm."
        case .lanterns:return "Tìm ngày lễ gần nhất theo cả dương lịch và âm lịch Việt Nam."
        case .sundial:return "Theo dõi khung giờ hoàng đạo hiện tại hoặc sắp tới theo giờ Việt Nam, để tham khảo."
        case .bonsai:return "Theo dõi tiến độ tháng trên vòng đồng và xem lịch tháng ở cỡ lớn."
        }
    }
}

struct DeskModel {
    let kind:DeskKind
    let today:Day
    var hour:Int = 0
    var person:String = ""
    var birth:Day? = nil

    static func feast(_ day:Day)->String {
        day.holiday.components(separatedBy:" · ").filter {
            $0 != "Ngày rằm" && $0 != "Mùng một"
        }.joined(separator:" · ")
    }
    static func find(from day:Day,limit:Int,match:(Day)->Bool)->Day? {
        for id in day.id...min(Day.range.upperBound,day.id+limit) {
            let candidate=Day(id)
            if match(candidate) {return candidate}
        }
        return nil
    }
    static func nextBirthday(_ birth:Day,from day:Day)->Day? {
        guard Day.range.contains(birth.id) else {return nil}
        var rule=Reminder(start:birth.id)
        rule.mode=4
        return rule.next(day.id).map{Day($0)}
    }
    // Tý crosses midnight. Match each half to the civil day's own almanac.
    static func goodHour(_ day:Day,_ hour:Int)->(day:Day,branch:Int,active:Bool) {
        for offset in 0...24 {
            let h=(hour+offset)%24
            let d=Day(day.id+(hour+offset)/24).safe
            let branch=((h+1)/2)%12
            if d.hours.contains(branch) {return (d,branch,offset==0)}
        }
        return (day,day.hours[0],false)
    }
    static func span(_ index:Int)->String {
        "\((index*2+23)%24)–\(index*2+1)h"
    }
    static func dates(now:Date,hourly:Bool)->[Date] {
        let start=Day(now)
        let hours=hourly ? [0]+Array(stride(from:1,through:23,by:2)) : [0]
        var entries=[now]
        for i in 0..<(hourly ? 3 : 8) {
            for hour in hours {
                let instant=Day(start.id+i).date.addingTimeInterval(Double(hour*3600))
                if instant>now {entries.append(instant)}
            }
        }
        return entries
    }
    var focus:Day {
        switch kind {
        case .moon:return Self.find(from:today,limit:30){$0.ld==15} ?? today
        case .coast:return Day(today.id+max(0,5-today.week)).safe
        case .tet:return Self.find(from:today,limit:385){$0.lm==1 && $0.ld==1 && !$0.leap} ?? today
        case .birthday:return birth.flatMap{Self.nextBirthday($0,from:today)} ?? today
        case .lanterns:return Self.find(from:today,limit:100){!Self.feast($0).isEmpty} ?? today
        case .sundial:return Self.goodHour(today,hour).day
        default:return today
        }
    }
    func url(for day:Day)->URL? {
        URL(string:"viepn://"+(kind == .korean ? "korean" : "date")+"/\(day.id)")
    }
    struct Copy {
        let heading,main,detail,extra:String
        init(_ h:String,_ m:String,_ d:String,_ e:String) {heading=h;main=m;detail=d;extra=e}
    }
    func copy(for day:Day)->Copy {
        let diff=day.id-today.id
        let count=diff==0 ? "Hôm nay" : "\(diff) ngày"
        let date=weekdays[day.week]+" · "+day.label
        switch kind {
        case .karst:
            return Copy(weekdays[day.week],"\(day.d) tháng \(day.m)","Âm "+day.lunar+" · "+day.name,day.term+" · "+day.yearName)
        case .moon:
            return Copy("Rằm tháng \(day.lm)"+(day.leap ? " nhuận":""),count,date,"Hôm nay · Âm "+today.lunar)
        case .coast:
            let sat=Day(today.id+5-today.week)
            let sun=Day(sat.id+1)
            return Copy("Cuối tuần",today.week>=5 ? "Nghỉ vui!" : count,"\(sat.d)/\(sat.m) – \(sun.d)/\(sun.m)",today.week>=5 ? "Thứ hai · "+Day(sun.id+1).label : "Đến thứ Bảy")
        case .tet:
            return Copy("Tết "+day.yearName,diff==0 ? "Mừng xuân" : count,day.label,"Mùng một tháng Giêng")
        case .korean:
            let p=KoreanPhrase.forDay(today)
            return Copy("Tiếng Hàn · "+p.topic,p.hangul,p.translation,p.reading)
        case .birthday:
            let trimmed=person.trimmingCharacters(in:.whitespacesAndNewlines)
            guard birth != nil else{return Copy("Sinh nhật","Chọn ngày","Giữ để sửa tiện ích","Đặt tên và ngày sinh")}
            return Copy(trimmed.isEmpty ? "Sinh nhật" : trimmed,count,date,diff==0 ? "Chúc mừng sinh nhật!" : "Đến sinh nhật")
        case .lanterns:
            return Copy(diff==0 ? "Lễ hôm nay":"Còn \(diff) ngày",Self.feast(day),date,"Âm "+day.lunar+" · "+day.yearName)
        case .sundial:
            let slot=Self.goodHour(today,hour)
            return Copy(slot.active ? "Đang là giờ tốt" : "Giờ hoàng đạo","Giờ "+animals[slot.branch],Self.span(slot.branch)+(diff>0 ? " · Ngày mai" : " · Hôm nay"),"Giờ Việt Nam · Tham khảo")
        case .bonsai:
            let remaining=today.count-today.d
            return Copy("Tháng \(today.m) · "+String(today.y),"\(Int((Double(today.d)*100/Double(today.count)).rounded()))%",remaining==0 ? "Ngày cuối tháng" : "Còn \(remaining) ngày","Ngày \(today.d) / \(today.count)")
        }
    }
}
