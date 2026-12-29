import Foundation

let zone = TimeZone(secondsFromGMT: 25200)!
let vn: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = zone
    return c
}()
let stems = "Giáp Ất Bính Đinh Mậu Kỷ Canh Tân Nhâm Quý".components(separatedBy: " ")
let animals = "Tý Sửu Dần Mão Thìn Tỵ Ngọ Mùi Thân Dậu Tuất Hợi".components(separatedBy: " ")
let weekdays = ["Thứ hai","Thứ ba","Thứ tư","Thứ năm","Thứ sáu","Thứ bảy","Chủ nhật"]
func cycle(_ n: Int) -> String { stems[n%10] + " " + animals[n%12] }
// 1984 begins a Giáp Tý cycle. Keep year input distinct from day-cycle indices.
func lunarYearName(_ year:Int)->String { cycle(((year-1984)%60+60)%60) }
struct Almanac: Decodable {
    let months, terms: [[Int]]
    static let shared: Almanac = {
        let path = Bundle.main.url(forResource:"Viet",withExtension:"json") ?? URL(fileURLWithPath:"Shared/Viet.json")
        return try! JSONDecoder().decode(Almanac.self,from:Data(contentsOf:path))
    }()
    static func index(_ rows:[[Int]], _ d:Int) -> Int {
        var a = 0, b = rows.count
        while b-a > 1 {
            let i = (a+b)/2
            if rows[i][0] <= d { a = i } else { b = i }
        }
        return a
    }
}
struct Day: Hashable, Identifiable {
    let id:Int
    static let range = -25567...47846
    static var today:Day { Day(Date()) }
    init(_ d:Int) { id = d }
    init(_ date:Date) { id = Int(floor((date.timeIntervalSince1970+25200)/86400)) }
    var date:Date { Date(timeIntervalSince1970:Double(id)*86400-25200) }
    var safe:Day { Day(min(Self.range.upperBound,max(Self.range.lowerBound,id))) }
    var y:Int { vn.component(.year,from:date) }
    var m:Int { vn.component(.month,from:date) }
    var d:Int { vn.component(.day,from:date) }
    var week:Int { (id+70003)%7 }
    var label:String { "\(d)/\(m)/\(y)" }
    var first:Int { id-d+1 }
    var count:Int { vn.range(of:.day,in:.month,for:date)!.count }
    func shift(_ n:Int) -> Day { Day(vn.date(byAdding:.month,value:n,to:date)!).safe }
    var row:Int { Almanac.index(Almanac.shared.months,id) }
    var month:[Int] { Almanac.shared.months[row] }
    var ld:Int { id-month[0]+1 }
    var lm:Int { month[2] }
    var ly:Int { month[1] }
    var leap:Bool { month[3]==1 }
    var lunar:String { "\(ld)/\(lm)" + (leap ? " nhuận" : "") }
    var name:String { cycle(id+2440637) }
    var yearName:String { lunarYearName(ly) }
    var monthName:String { stems[(ly*12+lm+3)%10]+" "+animals[(lm+1)%12] }
    var branch:Int { (id+2440589)%12 }
    var lucky:Bool { [0,1,4,5,7,10].contains((branch+24-2*((lm-1)%6))%12) }
    var hours:[Int] {
        let mask = ["110100101100","001101001011","110011010010","101100110100","001011001101","010010110011"][branch%6]
        return mask.enumerated().compactMap { $0.element == "1" ? $0.offset : nil }
    }
    var termID:Int { let t = Almanac.shared.terms; return t[Almanac.index(t,id)][1] }
    var term:String {
        "Xuân phân|Thanh minh|Cốc vũ|Lập hạ|Tiểu mãn|Mang chủng|Hạ chí|Tiểu thử|Đại thử|Lập thu|Xử thử|Bạch lộ|Thu phân|Hàn lộ|Sương giáng|Lập đông|Tiểu tuyết|Đại tuyết|Đông chí|Tiểu hàn|Đại hàn|Lập xuân|Vũ thủy|Kinh trập".components(separatedBy:"|")[termID]
    }
    var tet:Int { Almanac.shared.months[row...].first { $0[0] >= id && $0[2]==1 && $0[3]==0 }![0]-id }
    var holiday:String {
        let a = [101:"Tết Nguyên đán",102:"Mùng hai Tết",103:"Mùng ba Tết",115:"Rằm tháng Giêng",310:"Giỗ Tổ Hùng Vương",415:"Phật đản",505:"Tết Đoan ngọ",715:"Vu Lan",815:"Tết Trung thu",1223:"Ông Công Ông Táo"]
        let b = [101:"Tết Dương lịch",214:"Lễ tình nhân",308:"Quốc tế Phụ nữ",430:"Ngày Thống nhất",501:"Quốc tế Lao động",601:"Quốc tế Thiếu nhi",727:"Thương binh Liệt sĩ",902:"Quốc khánh",1020:"Phụ nữ Việt Nam",1120:"Nhà giáo Việt Nam",1124:"Ngày Văn hóa Việt Nam",1225:"Giáng sinh"]
        return [b[m*100+d], leap ? nil : a[lm*100+ld],ld==1 ? "Mùng một" : ld==15 ? "Ngày rằm" : nil].compactMap{$0}.joined(separator:" · ")
    }
    static func from(_ year:Int,_ month:Int,_ day:Int,_ leap:Bool) -> Day? {
        guard let r = Almanac.shared.months.first(where:{$0[1]==year && $0[2]==month && $0[3]==(leap ? 1 : 0)}) else { return nil }
        let value = Day(r[0]+day-1)
        return value.ld == day && range.contains(value.id) ? value : nil
    }
}
struct Reminder: Codable, Identifiable, Equatable {
    var id = UUID()
    var start:Int
    var title = "", note = ""
    var mode = 0, hour = 8, minute = 0, color = 0
    var alerts = [0]
    var leadMinutes:Int?
    var duration:Int?
    var member:String?
    var completed:[Int]?
    var priority:Bool?
    var countdown:Bool?
    var photo:Data?
    var category:Int?
    var money:Int?
    var shiftBatch:UUID?
    var leaveBefore:Int?
    var lifeArea:Int?
    var spend:Int?
    /// 1 rings a real alarm at the hour, 2 also rings the evening before.
    var alarm:Int?
    /// Shared with the family group. Nothing means the usual: days of remembrance and birthdays are.
    var family:Bool?
    static let modes = ["Một lần","Hằng ngày","Hằng tuần","Hằng tháng","Hằng năm","Tháng âm","Năm âm"]
    func occurs(_ x:Day) -> Bool {
        guard x.id >= start else { return false }
        let a = Day(start)
        switch mode {
        case 1:return true
        case 2:return x.week==a.week
        case 3,4:return (mode==3 || x.m==a.m) && x.d==min(x.count,a.d)
        case 5,6:
            if mode==6 {
                guard x.lm==a.lm else { return false }
                if !a.leap && x.leap { return false }
                if a.leap && !x.leap && Almanac.shared.months[x.row+1][3]==1 { return false }
            }
            return x.ld==min(a.ld,Almanac.shared.months[x.row+1][0]-x.month[0])
        default:return x.id==start
        }
    }
    func next(_ from:Int) -> Int? {
        let lower = max(start,from)
        guard Day.range.contains(lower) else{return nil}
        if mode==0 {return lower==start ? start:nil}
        return (lower...min(Day.range.upperBound,lower+390)).first { occurs(Day($0)) }
    }
}
extension Day {
    var seasonIndex:Int { Almanac.index(Almanac.shared.terms,id) }
    var termStart:Day { Day(Almanac.shared.terms[seasonIndex][0]) }
    var followingTerm:Day { Day(Almanac.shared.terms[seasonIndex+1][0]) }
    var crossing:String {
        let minute = Almanac.shared.terms[seasonIndex][2]
        return String(format:"%02d:%02d",minute/60,minute%60)
    }
    var seasonName:String { ["Xuân","Hạ","Thu","Đông"][((termID+3)%24)/6] }
    var hourNames:String { hours.map{animals[$0]}.joined(separator:" · ") }
}
