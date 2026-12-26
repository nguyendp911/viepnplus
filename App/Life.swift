import SwiftUI

enum LifeStats {
    static func completed(_ events:[Reminder])->[Int:Int] {
        var result:[Int:Int] = [:]
        for e in events {
            for id in Set(e.completed ?? []) where Day.range.contains(id) && id<=Day.today.id && e.occurs(Day(id)) {
                result[id,default:0]+=1
            }
        }
        return result
    }
    static func span(_ day:Day,_ mode:Int)->ClosedRange<Int> {
        if mode==0 {return (day.id-day.week)...(day.id-day.week+6)}
        if mode==1 {return day.first...(day.first+day.count-1)}
        let first = Day(day.first).shift(1-day.m)
        let last = first.shift(11)
        return first.id...(last.id+last.count-1)
    }
}

struct VietHelper:View {
    @EnvironmentObject var b:Book
    @State private var text = ""
    private let questions = ["Tháng này tôi rảnh ngày nào?","Còn bao nhiêu ngày nữa đến Tết?","Tuần này đã hoàn thành bao nhiêu việc?","Tìm ngày về quê","Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ"]
    var key:String {text.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"vi_VN")).replacingOccurrences(of:"đ",with:"d")}
    var body:some View {
        let day = Day.today
        List {
            Section("Hỏi về lịch ViePN") {
                TextField("Hôm nay tôi có lịch gì?",text:$text,axis:.vertical)
                if let draft = VietDraft.parse(text,now:Date()) {
                    Button("Xem và lưu · "+draft.title+" · "+Day(draft.start).label+" "+planTime(draft.clock)){b.edit=draft}
                } else if key.contains("tet") {
                    Text("Còn \(day.tet) ngày đến Tết · "+Day(day.id+day.tet).label)
                } else if key.contains("xong") || key.contains("hoan thanh") {
                    let mode = key.contains("nam nay") ? 2 : (key.contains("thang") ? 1 : 0)
                    let counts = LifeStats.completed(b.events)
                    let count = LifeStats.span(day,mode).reduce(0){$0+(counts[$1] ?? 0)}
                    Text("Bạn đã hoàn thành \(count) việc trong "+["tuần","tháng","năm"][mode]+" này.")
                } else if key.contains("ranh") || key.contains("trong lich") {
                    let dates = (day.id..<(day.first+day.count)).filter{DayPlan(Day($0),b.events).free(0,1440)}
                    Text(dates.isEmpty ? "Các ngày còn lại trong tháng đều có lịch." : "Ngày trống trong tháng · "+dates.map{String(Day($0).d)}.joined(separator:", "))
                } else if key.contains("ve que") || key.contains("ngay tot") || key.contains("cuoi hoi") || key.contains("du lich") || key.contains("khai truong") {
                    let goal = key.contains("ve que") ? 3 : (key.contains("du lich") ? 2 : (key.contains("khai truong") ? 1 : 0))
                    NavigationLink("Tìm ngày theo lịch cá nhân"){DayFinder(start:day,initialGoal:goal)}
                } else if key.contains("lich") || key.contains("hom nay") || key.contains("ngay mai") {
                    Workday(day:Day(day.id+(key.contains("mai") ? 1 : 0))).buttonStyle(.borderless)
                } else if !text.isEmpty {Text("Mình chưa nhận ra câu này. Hãy thử một mẫu bên dưới.")}
            }
            Section("Gợi ý · xử lý theo mẫu trên máy") {
                ForEach(questions,id:\.self){ q in Button(q){text=q} }
            }
        }.navigationTitle("Trợ lý ViePN")
    }
}
