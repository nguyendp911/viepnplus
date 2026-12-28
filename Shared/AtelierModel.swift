import Foundation

enum AtelierKind:String,CaseIterable,Identifiable {
    case today,tree,family,pet,sand,flip,season,reward,studio
    var id:String {rawValue}
    var key:String {"Atelier."+rawValue}
    var title:String {
        switch self {
        case .today:return "Một ngày của bạn"
        case .tree:return "Cây kỷ niệm"
        case .family:return "Nhà gia đình"
        case .pet:return "Nhà thú cưng"
        case .sand:return "Đồng hồ cát"
        case .flip:return "Lịch lật"
        case .season:return "Bốn mùa Việt Nam"
        case .reward:return "Quà và huy chương"
        case .studio:return "Widget Studio"
        }
    }
    var hint:String {
        switch self {
        case .today:return "Thời tiết và lịch sắp tới. Sau 20 giờ, xem trước ngày mai."
        case .tree:return "Cây lớn dần theo số ngày ghé thăm. Mở album để xoay cây và chăm hoa."
        case .family:return "Xem sinh nhật, ngày giỗ và việc của người thân trong Gia phả và Kế hoạch."
        case .pet:return "Nhà của bạn nhỏ đổi ánh sáng và tư thế theo giờ. Chạm để vào phòng chơi."
        case .sand:return "Đếm tới sự kiện bạn chọn. Nếu chưa đặt mốc riêng, dùng lịch hẹn kế tiếp."
        case .flip:return "Lịch âm dương dạng bảng lật. Mở trong ứng dụng để lật từng ngày."
        case .season:return "Bốn tiểu cảnh thay đổi theo 24 tiết khí. Chạm để khám phá từng mùa."
        case .reward:return "Nhận quà mỗi ngày và xem các mốc thành tựu đã đạt."
        case .studio:return "Chọn vật thể, nền, màu chữ và bố cục trong Widget Studio rồi lưu."
        }
    }
}

struct AtelierStyle:Codable,Equatable {
    static let art=["AtSpring","AtSummer","AtAutumn","AtWinter","AtHouse","AtPet","DeskKarst","DeskMoon","DeskCoast","DeskTet","DeskKorean","DeskBirthday","DeskLanterns","DeskSundial","DeskBonsai","AtMedal"]
    static let objects=["Đào xuân","Sen hạ","Lúa thu","Sương đông","Nhà Việt","Nhà pet","Tràng An","Trăng ngọc","Bờ biển","Bánh chưng","Nhà Hàn","Bánh kem","Hội An","Đồng hồ","Bonsai","Huy chương"]
    static let tones=["Ngọc bích","Chàm","Rượu vang","Hổ phách","Tùng xanh","Tím mận"]
    static let inks=["Ngà","Vàng nhạt","Bạc hà","Hồng phấn"]
    static let finishes=["Gỗ","Kim loại","Kính"]
    var object=0
    var tone=0
    var ink=0
    var reversed=false
    var headline=""
    var finish=0
    var city=0
    var outfit=0
    var destination:Date?
    var started:Date?
    var occasion=""
    var valid:Bool {
        Self.art.indices.contains(object) && Self.tones.indices.contains(tone) && Self.inks.indices.contains(ink)
        && Self.finishes.indices.contains(finish) && (0..<3).contains(city) && (0...3).contains(outfit)
    }
}

struct AtelierRewards:Codable,Equatable {
    static let gifts=["Khăn đỏ","Sticker sen","Nền mùa xuân","Khăn xanh","Sticker lúa","Nền mùa hạ","Khăn tím","Sticker đào","Nền mùa thu","Sticker núi","Nền mùa đông","Sticker nhà Việt"]
    static let icons=["VieBuddy0","AtSummer","AtSpring","VieBuddy3","AtAutumn","AtSummer","VieBuddy6","AtSpring","AtAutumn","AtWinter","AtWinter","AtHouse"]
    static let badges=["Chào ngày mới","Ba ngày liên tiếp","Đủ một tuần","Giữ lời hẹn","Mười việc trọn vẹn","Người chăm cây","Bạn của pet","Bộ sưu tập"]
    static let goals=[1,3,7,1,10,7,10,12]
    var last:Int?
    var streak=0
    var longest=0
    var visits=0
    var claimDay:Int?
    var boxes=0
    var tasks=0
    var blooms=0
    var points=0
    var counts:[Int]{[visits,longest,longest,tasks,tasks,blooms,points,boxes]}
    var earned:[Int]{Self.goals.indices.filter{counts[$0]>=Self.goals[$0]}}
    var current:Int? {boxes>0 ? (boxes-1)%Self.gifts.count:nil}
    mutating func visit(_ today:Int,done:Int,flowers:Int,hearts:Int) {
        if today>(last ?? Int.min) {
            streak=(last==today-1 ? streak+1 : 1)
            longest=max(longest,streak)
            last=today
            visits+=1
        }
        tasks=max(tasks,done)
        blooms=max(blooms,flowers)
        points=max(points,hearts)
    }
    @discardableResult mutating func claim(_ day:Int)->Int? {
        guard day>(claimDay ?? Int.min) else{return nil}
        claimDay=day
        boxes+=1
        return current
    }
}
struct AtelierMoment:Codable,Equatable {
    var time:Date
    var label:String
    var member:String=""
    var day:Day {Day(time)}
    static func agenda(_ rows:[Reminder],on date:Date,privateNames:Bool)->[Self] {
        let first=Day(date).safe
        var result=[Self]()
        for item in rows {
            var start=first
            for _ in 0..<8 {
                guard let n=item.nextOpen(start),n<=first.id+370 else {break}
                let next=Day(n).date.addingTimeInterval(Double(item.clock*60))
                if next>=first.date {
                    let show=privateNames && !item.title.isEmpty
                    result.append(Self(time:next,label:show ? String(item.title.prefix(64)):"Lịch cá nhân",
                        member:privateNames ? String(item.familyName.prefix(30)):""))
                }
                if item.mode==0 || n>first.id+7 || n>=Day.range.upperBound {break}
                start=Day(n+1)
            }
        }
        return result.sorted{$0.time<$1.time}
    }
}
struct AtelierPerson:Codable,Equatable,Identifiable {
    var id:UUID
    var name:String
    var face:Int
    var birthday:Int?
    var memorial:Int?
    func next(_ day:Day)->AtelierMoment? {
        let memorialDate=memorial != nil
        guard let start=memorial ?? birthday else{return nil}
        let rule=Reminder(start:start,mode:memorialDate ? 6:4)
        guard let n=rule.next(day.id) else{return nil}
        return AtelierMoment(time:Day(n).date,label:memorialDate ? "Ngày giỗ":"Sinh nhật",member:name)
    }
}

struct AtelierData:Codable,Equatable {
    var style=AtelierStyle()
    var rewards=AtelierRewards()
    var agenda=[AtelierMoment]()
    var family=[AtelierPerson]()
    var photos=[Data]()
    var photoCount=0
    var days=0
    var flowers=0
    var personal=false
    var linked=true
    var pet=ViePet(kind:0)
    var savedAt=Date()
    func upcoming(_ date:Date)->AtelierMoment? {
        let first=vn.component(.hour,from:date)>=20 ? Day(Day(date).id+1).date : date
        return agenda.first{$0.time>=first}
    }
    func familyDates(_ date:Date)->[AtelierMoment] {
        let list=family.compactMap{$0.next(Day(date))}
        return (list+agenda.filter{!$0.member.isEmpty && $0.time>=date}).sorted{$0.time<$1.time}
    }
    func clock(_ now:Date)->(String,Date,Double) {
        let custom=style.destination
        let next=agenda.first{$0.time>=now}
        let end=custom ?? next?.time ?? Day(Day(now).id+1).date
        let title=custom != nil ? (style.occasion.isEmpty ? "Ngày hẹn":style.occasion) : (next?.label ?? "Hết ngày")
        let start=custom != nil ? (style.started ?? savedAt) : min(savedAt,Day(now).date)
        let left=end.timeIntervalSince(now)/max(1,end.timeIntervalSince(start))
        return (title,end,min(1,max(0,left)))
    }
    static func season(_ day:Day)->Int {((day.termID+3)%24)/6}
    static func phase(_ hour:Int)->Int {hour<5 ? 3:hour<11 ? 0:hour<17 ? 1:hour<20 ? 2:3}
    func dates(_ kind:AtelierKind,now:Date)->[Date] {
        var dates:Set<Date> = [now]
        let first=Day(now)
        let hours:[Int]
        switch kind {
        case .today,.pet:hours=[0,5,8,11,14,17,20,22]
        case .sand:hours=Array(0..<24)
        default:hours=[0]
        }
        for d in 0...2 {
            for h in hours {
                let time=Day(first.id+d).date.addingTimeInterval(Double(h*3600))
                if time>now {dates.insert(time)}
            }
        }
        if kind == .today || kind == .sand || kind == .family {
            for e in agenda where e.time>=now && e.time<Day(first.id+2).date {
                dates.insert(e.time.addingTimeInterval(1))
            }
        }
        if kind == .sand {
            let end=clock(now).1
            if end>now {
                dates.insert(end)
                let interval=end.timeIntervalSince(now)
                if interval<10800 {
                    for i in 1...min(10,max(1,Int(interval/300))) {
                        let tick=now.addingTimeInterval(Double(i)*300)
                        if tick<end {dates.insert(tick)}
                    }
                }
            }
        }
        if kind == .pet,let end=pet.nap,end>now {dates.insert(end)}
        return Array(dates.sorted().prefix(36))
    }
}
