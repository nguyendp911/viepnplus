import WidgetKit
import SwiftUI
import AppIntents

enum LayoutChoice:String,AppEnum {
    case day, month, tet, hours, week
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Nội dung"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.day:"Ngày âm dương",.month:"Lịch tháng",.tet:"Đếm ngược Tết",.hours:"Giờ hoàng đạo",.week:"Lịch tuần"]
}
struct Options:WidgetConfigurationIntent {
    static var title:LocalizedStringResource = "Lịch Việt"
    @Parameter(title:"Hiển thị",default:.day) var mode:LayoutChoice
    @Parameter(title:"Tranh Tràng An",default:true) var painting:Bool
}
struct Entry:TimelineEntry {
    let date:Date
    let options:Options
}
struct Provider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->Entry { Entry(date:Date(),options:Options()) }
    func snapshot(for configuration:Options,in context:Context) async ->Entry {Entry(date:Date(),options:configuration)}
    func timeline(for configuration:Options,in context:Context) async ->Timeline<Entry> {
        let now = Date()
        let entries = (0..<14).map{Entry(date:$0==0 ? now : Day(Day(now).id+$0).date,options:configuration)}
        return Timeline(entries:entries,policy:.atEnd)
    }
}
struct Face:View {
    @Environment(\.widgetFamily) var family
    let entry:Entry
    var x:Day { Day(entry.date) }
    var small:Bool { family == .systemSmall }
    var photo:Bool { entry.options.painting && family != .accessoryCircular && family != .accessoryInline && family != .accessoryRectangular }
    var grid:some View {
        let first = x.first-Day(x.first).week
        let isWeek = entry.options.mode == .week
        return LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:0),count:7),spacing:2) {
            ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self){ Text($0).bold() }
            ForEach(0..<(isWeek ? 7 : 42),id:\.self){ i in
                let day = Day((isWeek ? x.id-x.week : first)+i)
                if day.m==x.m || isWeek {
                    Link(destination:URL(string:"viepn://date/\(day.id)")!) {
                        VStack(spacing:0) {
                            Text(String(day.d)).bold()
                            if family == .systemLarge || isWeek { Text(String(day.ld)).opacity(0.75) }
                        }.frame(maxWidth:.infinity).background(day==x ? Color.red : Color.clear,in:Capsule()).foregroundStyle(day==x ? Color.white : (photo ? Color.white : Color.primary))
                    }
                } else { Text(" ") }
            }
        }.font(.system(size:family == .systemLarge ? 14 : 10)).minimumScaleFactor(0.5)
    }
    var body:some View {
        Group {
            switch family {
            case .accessoryInline: Text("Âm "+x.lunar+" · "+x.name)
            case .accessoryCircular: VStack { Text("ÂM").font(.caption2);Text(x.lunar).bold() }
            case .accessoryRectangular: VStack(alignment:.leading){ Text("Âm "+x.lunar+" · "+x.name).bold();Text(x.term+" · "+x.yearName) }
            default:
                VStack(alignment:.leading,spacing:4) {
                    switch entry.options.mode {
                    case .month,.week:
                        Text("Tháng \(x.m) · "+String(x.y)).font(.caption.bold())
                        grid
                    case .tet:
                        Text("TẾT NGUYÊN ĐÁN").font(.caption.bold())
                        Text(x.tet==0 ? "Chúc mừng năm mới" : "\(x.tet) ngày").font(.title.bold())
                        Text(Day(x.id+x.tet).label)
                    case .hours:
                        Text("Giờ hoàng đạo").font(.headline)
                        ForEach(x.hours,id:\.self){ h in Text(animals[h]+"  \((h*2+23)%24)h – \(h*2+1)h").font(.caption2) }
                    case .day:
                        Text(weekdays[x.week]+" · Tháng \(x.m)").font(.caption.bold())
                        Text(String(x.d)).font(.system(size:small ? 42 : 54,weight:.bold,design:.serif))
                        Text("Âm "+x.lunar+" · "+x.name).font(.subheadline.bold())
                        Text(x.holiday.isEmpty ? x.term : x.holiday).font(.caption)
                        if family == .systemLarge { Divider();grid }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(photo ? Color.white : Color.primary).minimumScaleFactor(0.65)
            }
        }.widgetURL(URL(string:"viepn://date/\(x.id)"))
        .containerBackground(for:.widget) {
            if photo {
                Image("TrangAn").resizable().scaledToFill()
                    .overlay(LinearGradient(colors:[.black.opacity(0.75),.black.opacity(entry.options.mode == .day && family != .systemLarge ? 0.08 : 0.55)],startPoint:.leading,endPoint:.trailing))
            } else { Color(.systemBackground) }
        }
    }
}
@main struct VietWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"LichViet",intent:Options.self,provider:Provider()){ Face(entry:$0) }
            .configurationDisplayName("Lịch Việt").description("Ngày âm dương, lịch tuần, tháng và Tết.")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryCircular,.accessoryInline,.accessoryRectangular])
    }
}