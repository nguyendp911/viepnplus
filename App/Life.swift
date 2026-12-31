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
        SlabForm {
            ToolHero("DeskSundial","Hỏi ViePN","Hỏi về ngày rảnh, ngày Tết, việc đã xong hoặc nhờ đặt lịch.").bareRow()
            Section {
                HStack(spacing:10) {
                    Image(systemName:"text.bubble.fill").foregroundStyle(jadeText)
                    TextField("Hôm nay tôi có lịch gì?",text:$text,axis:.vertical).font(.title3)
                    if !text.isEmpty {Button("Xóa câu hỏi",systemImage:"xmark"){text=""}.buttonStyle(RoundAction(tone:Porcelain.quiet))}
                }
            }
            if !text.isEmpty {
                Section {answer(day)} header:{PartTitle("Trả lời")}
            }
            Section {
                ForEach(Array(questions.enumerated()),id:\.offset){i,q in
                    Button {text=q} label:{
                        HStack(spacing:12) {
                            PrintMark(["Booking","Tet","Medal","Bridge","Bell"][i],38)
                            Text(q).multilineTextAlignment(.leading).foregroundStyle(.primary)
                            Spacer(minLength:0)
                            Image(systemName:"arrow.up.left").font(.footnote.bold()).foregroundStyle(Porcelain.quiet)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            } header:{PartTitle("Thử hỏi")} footer:{Text("Xử lý theo mẫu câu ngay trên máy.")}
        }.paper().navigationTitle("Trợ lý ViePN")
    }
    private func reply(_ art:String,_ big:String,_ small:String)->some View {
        HStack(spacing:14) {
            PrintMark(art,60)
            VStack(alignment:.leading,spacing:4) {
                Text(big).font(titleFace(23))
                Text(small).font(.subheadline).foregroundStyle(Porcelain.quiet)
            }
            Spacer(minLength:0)
        }.padding(.vertical,4).accessibilityElement(children:.combine)
    }
    @ViewBuilder private func answer(_ day:Day)->some View {
        if let draft = VietDraft.parse(text,now:Date()) {
            DateLine(day:Day(draft.start),title:draft.title,detail:weekdays[Day(draft.start).week]+" · "+planTime(draft.clock)+" · "+Reminder.modes[draft.mode])
            Button("Xem và lưu"){b.edit=draft}.buttonStyle(SolidAction()).bareRow(10)
        } else if key.contains("tet") {
            reply("Tet","Còn \(day.tet) ngày","Mùng một Tết là "+Day(day.id+day.tet).label+".")
        } else if key.contains("xong") || key.contains("hoan thanh") {
            let mode = key.contains("nam nay") ? 2 : (key.contains("thang") ? 1 : 0)
            let counts = LifeStats.completed(b.events)
            let count = LifeStats.span(day,mode).reduce(0){$0+(counts[$1] ?? 0)}
            reply("Medal","\(count) việc đã xong","Tính trong "+["tuần","tháng","năm"][mode]+" này.")
        } else if key.contains("ranh") || key.contains("trong lich") {
            let dates = (day.id..<(day.first+day.count)).filter{DayPlan(Day($0),b.events).free(0,1440)}
            reply("Booking",dates.isEmpty ? "Đã kín lịch":"\(dates.count) ngày trống",dates.isEmpty ? "Các ngày còn lại trong tháng đều có lịch.":"Từ hôm nay đến hết tháng \(day.m).")
            if !dates.isEmpty {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:6),spacing:8) {
                    ForEach(dates,id:\.self){id in DateBadge(day:Day(id))}
                }.padding(.vertical,4)
            }
        } else if key.contains("ve que") || key.contains("ngay tot") || key.contains("cuoi hoi") || key.contains("du lich") || key.contains("khai truong") {
            let goal = key.contains("ve que") ? 3 : (key.contains("du lich") ? 2 : (key.contains("khai truong") ? 1 : 0))
            NavigationLink {DayFinder(start:day,initialGoal:goal)} label:{ArtRow(art:"Compass",title:"Tìm ngày theo lịch cá nhân",subtitle:"Gợi ý trong 90 ngày tới")}
        } else if key.contains("lich") || key.contains("hom nay") || key.contains("ngay mai") {
            Workday(day:Day(day.id+(key.contains("mai") ? 1 : 0))).buttonStyle(.borderless)
        } else {
            Text("Mình chưa nhận ra câu này. Hãy thử một câu mẫu bên dưới.").foregroundStyle(Porcelain.quiet)
        }
    }
}
