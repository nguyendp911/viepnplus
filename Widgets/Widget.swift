import WidgetKit
import SwiftUI
import AppIntents

enum LayoutChoice:String,AppEnum {
    case day, month, tet, hours, week, target, proverb, weather
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Nội dung"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.day:"Ngày âm dương",.month:"Lịch tháng",.tet:"Đếm ngược Tết",.hours:"Giờ hoàng đạo",.week:"Lịch tuần",.target:"Sự kiện riêng",.proverb:"Tục ngữ",.weather:"Thời tiết"]
}
enum Backdrop:String,AppEnum {
    case auto,river,rice,lantern
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Tranh"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.auto:"Theo ngày",.river:"Tràng An",.rice:"Mù Cang Chải",.lantern:"Hội An"]
    func art(_ day:Day)->String {
        switch self {
        case .auto:return landscapes[day.scene]
        case .river:return "TrangAn"
        case .rice:return "Rice"
        case .lantern:return "HoiAn"
        }
    }
}
struct Options:WidgetConfigurationIntent {
    static var title:LocalizedStringResource = "Lịch Việt"
    @Parameter(title:"Hiển thị",default:.day) var mode:LayoutChoice
    @Parameter(title:"Tên sự kiện") var eventName:String?
    @Parameter(title:"Ngày đếm ngược") var eventDate:Date?
    @Parameter(title:"Thành phố",default:.hanoi) var city:City
    @Parameter(title:"Chữ có chân",default:true) var serif:Bool
    @Parameter(title:"Phong cảnh",default:.auto) var backdrop:Backdrop
    @Parameter(title:"Hiện tranh",default:true) var painting:Bool
}
enum City:String,AppEnum {
    case hanoi,danang,hcm
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Thành phố"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.hanoi:"Hà Nội",.danang:"Đà Nẵng",.hcm:"TP.HCM"]
    var index:Int { self == .hanoi ? 0 : self == .danang ? 1 : 2 }
}
struct FlipMonth: AppIntent {
    static var title:LocalizedStringResource = "Chuyển tháng"
    @Parameter(title:"Số tháng") var step:Int
    init() {}
    init(_ n:Int) { step = n }
    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults.standard
        let offset = step == 0 ? 0 : min(120,max(-120,defaults.integer(forKey:"monthOffset")+step))
        defaults.set(offset,forKey:"monthOffset")
        defaults.set(Date().timeIntervalSince1970,forKey:"monthChanged")
        WidgetCenter.shared.reloadTimelines(ofKind:"LichViet")
        return .result()
    }
}
struct Entry:TimelineEntry {
    let date:Date
    let options:Options
    var weather:String? = nil
}
struct Provider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->Entry { Entry(date:Date(),options:Options()) }
    func snapshot(for configuration:Options,in context:Context) async ->Entry {Entry(date:Date(),options:configuration)}
    func timeline(for configuration:Options,in context:Context) async ->Timeline<Entry> {
        let now = Date()
        if configuration.mode == .weather {
            let summary = await Forecast.summary(configuration.city.index)
            let entry = Entry(date:now,options:configuration,weather:summary)
            return Timeline(entries:[entry],policy:.after(min(now.addingTimeInterval(3600),Day(Day(now).id+1).date)))
        }
        let entries = (0..<14).map{Entry(date:$0==0 ? now : Day(Day(now).id+$0).date,options:configuration)}
        return Timeline(entries:entries,policy:.atEnd)
    }
}
struct Face:View {
    @Environment(\.widgetFamily) var family
    let entry:Entry
    var x:Day {
        let day = Day(entry.date)
        let defaults = UserDefaults.standard
        if (family == .systemSmall || family == .systemMedium || family == .systemLarge) && entry.options.mode == .month && abs(entry.date.timeIntervalSince1970-defaults.double(forKey:"monthChanged")) < 86400 {
            return day.shift(defaults.integer(forKey:"monthOffset"))
        }
        return day
    }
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
                        }.frame(maxWidth:.infinity).background(day==Day(entry.date) ? Color.red : Color.clear,in:Capsule()).foregroundStyle(day==Day(entry.date) ? Color.white : (photo ? Color.white : Color.primary))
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
            case .accessoryRectangular:
                VStack(alignment:.leading,spacing:1) {
                    Text("ÂM LỊCH").font(.caption2.bold()).tracking(1)
                    Text(x.lunar+" · "+x.name).font(.headline).lineLimit(1).minimumScaleFactor(0.65)
                    Text("Năm "+x.yearName).font(.caption)
                }.frame(maxWidth:.infinity,alignment:.leading)
            default:
                VStack(alignment:.leading,spacing:4) {
                    switch entry.options.mode {
                    case .month,.week:
                        HStack {
                            if entry.options.mode == .month && !small {
                                Button(intent:FlipMonth(-1)){ Image(systemName:"chevron.left") }
                                Spacer()
                                Button(intent:FlipMonth(0)){Text("Tháng \(x.m) · "+String(x.y))}
                                Spacer()
                                Button(intent:FlipMonth(1)){ Image(systemName:"chevron.right") }
                            } else {Text("Tháng \(x.m) · "+String(x.y))}
                        }.buttonStyle(.plain).font(.caption.bold())
                        grid
                    case .tet:
                        if !small {PrintMark("Tet",43)}
                        Text("TẾT NGUYÊN ĐÁN").font(.caption.bold())
                        Text(x.tet==0 ? "Chúc mừng năm mới" : "\(x.tet) ngày").font(.title.bold())
                        Text(Day(x.id+x.tet).label)
                    case .hours:
                        Text("Giờ hoàng đạo").font(.headline)
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:5) {
                            ForEach(x.hours,id:\.self){h in
                                VStack(spacing:1){
                                    PrintMark(zodiacArt[h],small ? 23 : 31)
                                    Text("\((h*2+23)%24)–\(h*2+1)h").font(.caption2)
                                }
                            }
                        }
                    case .target:
                        if !small {PrintMark("Booking",37)}
                        Text(entry.options.eventName ?? "Sự kiện").font(.headline)
                        if let date = entry.options.eventDate {
                            let diff = Day(date).id-x.id
                            Text(diff==0 ? "Hôm nay" : diff>0 ? "Còn \(diff) ngày" : "Đã qua \(-diff) ngày").font(.title2.bold())
                            Text(Day(date).label)
                        } else { Text("Sửa widget để chọn ngày") }
                    case .proverb:
                        Text(x.label+" · Âm "+x.lunar).font(.caption.bold())
                        Text(proverbs[(x.id+70000)%proverbs.count]).italic()
                    case .weather:
                        Text(x.label+" · Âm "+x.lunar).font(.caption)
                        HStack { PrintMark("Weather",30);Text(cities[entry.options.city.index]).bold() }
                        Text(entry.weather ?? "Chưa có dữ liệu").font(.headline)
                        Text("Open-Meteo").font(.caption2)
                    case .day:
                        Text(weekdays[x.week]+" · Tháng \(x.m)").font(.caption.bold())
                        HStack { Text(String(x.d)).font(.system(size:small ? 42 : 54,weight:.bold,design:entry.options.serif ? .serif : .rounded)); if !small {Spacer();PrintMark(x.festival ?? x.sign,47)} }
                        Text("Âm "+x.lunar+" · "+x.name).font(.subheadline.bold())
                        Text(x.holiday.isEmpty ? x.term : x.holiday).font(.caption)
                        if family == .systemLarge { Divider();grid }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(photo ? Color.white : Color.primary).minimumScaleFactor(0.65)
            }
        }.widgetURL(URL(string:"viepn://date/\(x.id)"))
        .containerBackground(for:.widget) {
            if photo {
                GeometryReader { proxy in Image(entry.options.backdrop.art(x)).resizable().scaledToFill().frame(width:proxy.size.width,height:proxy.size.height,alignment:Alignment(horizontal:.center,vertical:.center)).clipped() }
                    .overlay(LinearGradient(colors:[.black.opacity(0.75),.black.opacity(entry.options.mode == .day && family != .systemLarge ? 0.08 : 0.55)],startPoint:.leading,endPoint:.trailing))
            } else { Color(.systemBackground) }
        }
    }
}
struct VietWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"LichViet",intent:Options.self,provider:Provider()){ Face(entry:$0) }
            .configurationDisplayName("Lịch Việt").description("Ngày âm dương, lịch tuần, tháng và Tết.")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryCircular,.accessoryInline,.accessoryRectangular])
    }
}
struct FestivalEntry:TimelineEntry {let date:Date}
struct FestivalProvider:TimelineProvider {
    func placeholder(in context:Context)->FestivalEntry { FestivalEntry(date:Date()) }
    func getSnapshot(in context:Context,completion:@escaping(FestivalEntry)->Void){completion(FestivalEntry(date:Date()))}
    func getTimeline(in context:Context,completion:@escaping(Timeline<FestivalEntry>)->Void){
        let now = Date()
        let entries = (0..<14).map{FestivalEntry(date:$0==0 ? now : Day(Day(now).id+$0).date)}
        completion(Timeline(entries:entries,policy:.atEnd))
    }
}
struct NextFestival:View {
    let x:Day
    var next:Day { (x.id...x.id+35).map{Day($0)}.first{$0.festival != nil} ?? x }
    var body:some View {
        let a = next
        VStack(alignment:.leading,spacing:1){
            Label(x.term,systemImage:"sun.horizon").font(.caption.bold())
            Text(a.holiday.components(separatedBy:" · ").first ?? a.holiday).font(.headline).minimumScaleFactor(0.6)
            Text(a.id==x.id ? "Hôm nay" : "Còn \(a.id-x.id) ngày · \(a.d)/\(a.m)").font(.caption)
        }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
        .containerBackground(.clear,for:.widget)
        .widgetURL(URL(string:"viepn://date/\(a.id)"))
    }
}
struct FestivalWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"VietFestival",provider:FestivalProvider()){ NextFestival(x:Day($0.date)) }
            .configurationDisplayName("Tiết khí & ngày lễ")
            .description("Đặt bên cạnh Lịch Việt dưới đồng hồ để xem ngày lễ tiếp theo.")
            .supportedFamilies([.accessoryRectangular])
    }
}
@main struct VieWidgets:WidgetBundle {
    var body:some Widget {VietWidget()
        FestivalWidget()
        AlmanacWidget(style:.lunar)
        AlmanacWidget(style:.season)
        AlmanacWidget(style:.moon)
        AlmanacWidget(style:.animal)
        AlmanacWidget(style:.hours)}
}
