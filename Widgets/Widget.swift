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
enum PaperTheme:String,AppEnum {
    case original,ivory,scarlet,midnight,emerald
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Phong cách"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.original:"Theo tranh",.ivory:"Giấy ngà",.scarlet:"Sơn son",.midnight:"Trăng chàm",.emerald:"Ngọc bích"]
    func index(_ paint:Bool)->Int {
        switch self {
        case .original:return paint ? 0 : 1
        case .ivory:return 1
        case .scarlet:return 2
        case .midnight:return 3
        case .emerald:return 4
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
    @Parameter(title:"Phong cách",default:.original) var appearance:PaperTheme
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
    var sky:SkyNow? = nil
}
/// Now, then every change of the two-hour period and every midnight for the next two days.
func hourTicks(_ now:Date)->[Date] {
    let first = Day(now).id
    var list = [now]
    for d in 0...2 {
        for h in [0]+Array(stride(from:1,through:23,by:2)) {
            let time = Day(first+d).date.addingTimeInterval(Double(h)*3600)
            if time > now {list.append(time)}
        }
    }
    return Array(list.prefix(28))
}
struct Provider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->Entry { Entry(date:Date(),options:Options()) }
    func snapshot(for configuration:Options,in context:Context) async ->Entry {
        let now = Date()
        return Entry(date:now,options:configuration,sky:configuration.mode == .weather ? (context.isPreview ? .sample(now) : await Forecast.sky(configuration.city.index)) : nil)
    }
    func timeline(for configuration:Options,in context:Context) async ->Timeline<Entry> {
        let now = Date()
        if configuration.mode == .weather {
            let sky = await Forecast.sky(configuration.city.index)
            let entry = Entry(date:now,options:configuration,sky:sky)
            return Timeline(entries:[entry],policy:.after(min(now.addingTimeInterval(sky == nil ? 900 : 3600),Day(Day(now).id+1).date)))
        }
        if configuration.mode == .hours {
            return Timeline(entries:hourTicks(now).map{Entry(date:$0,options:configuration)},policy:.atEnd)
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
    @Environment(\.widgetRenderingMode) var rendering
    @Environment(\.showsWidgetContainerBackground) var showsBackground
    var kind:CardKind {CardKind(rawValue:entry.options.mode.rawValue) ?? .day}
    var titleBar:AnyView {
        AnyView(HStack {
            Button(intent:FlipMonth(-1)){Image(systemName:"chevron.left").frame(width:34,height:28)}
            Spacer()
            Button(intent:FlipMonth(0)){Text("Tháng \(x.m) · "+String(x.y))}
            Spacer()
            Button(intent:FlipMonth(1)){Image(systemName:"chevron.right").frame(width:34,height:28)}
        }.buttonStyle(.plain).font(.system(size:family == .systemLarge ? 19 : 15,weight:.bold,design:.rounded)))
    }
    var hour:Int {vn.component(.hour,from:entry.date)}
    var card:WidgetCard {
        let o = entry.options
        return WidgetCard(kind:kind,x:x,family:family,theme:o.appearance.index(o.painting),landscape:o.backdrop.art(x),serif:o.serif,
                          target:o.eventDate.map{Day($0)},event:o.eventName ?? "Sự kiện",location:cities[o.city.index],
                          sky:entry.sky,hour:hour,navigation:kind == .month ? titleBar : nil,today:Day(entry.date),
                          mono:rendering != .fullColor || !showsBackground)
    }
    var body:some View {
        Group {
            switch family {
            case .accessoryInline,.accessoryCircular,.accessoryRectangular:
                LockMini(x:x,kind:kind,family:family,target:entry.options.eventDate.map{Day($0)},event:entry.options.eventName ?? "",sky:entry.sky,hour:hour)
                    .containerBackground(.clear,for:.widget)
            default:
                let tile = card
                tile.containerBackground(for:.widget) {tile.canvas}
            }
        }.widgetURL(URL(string:"viepn://date/\(x.id)"))
    }
}
struct VietWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"LichViet",intent:Options.self,provider:Provider()){ Face(entry:$0) }
            .contentMarginsDisabled()
            .configurationDisplayName("Lịch Việt").description("Ngày âm dương, lịch tuần, tháng và Tết.")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryCircular,.accessoryInline,.accessoryRectangular])
    }
}
struct FestivalEntry:TimelineEntry {let date:Date}
struct FestivalProvider:TimelineProvider {
    var hourly = false
    func placeholder(in context:Context)->FestivalEntry { FestivalEntry(date:Date()) }
    func getSnapshot(in context:Context,completion:@escaping(FestivalEntry)->Void){completion(FestivalEntry(date:Date()))}
    func getTimeline(in context:Context,completion:@escaping(Timeline<FestivalEntry>)->Void){
        let now = Date()
        let entries = hourly ? hourTicks(now).map{FestivalEntry(date:$0)} : (0..<14).map{FestivalEntry(date:$0==0 ? now : Day(Day(now).id+$0).date)}
        completion(Timeline(entries:entries,policy:.atEnd))
    }
}
struct NextFestival:View {
    let x:Day
    var body:some View {
        let strip = FestivalStrip(x:x)
        strip.containerBackground(.clear,for:.widget)
            .widgetURL(URL(string:"viepn://date/\(strip.rows.first?.day.id ?? x.id)"))
    }
}
struct FestivalWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"VietFestival",provider:FestivalProvider()){ NextFestival(x:Day($0.date)) }
            .configurationDisplayName("Tiết khí & ngày lễ")
            .description("Ba ngày lễ hoặc tiết khí sắp tới, đặt dưới đồng hồ.")
            .supportedFamilies([.accessoryRectangular])
    }
}
@main struct VieWidgets:WidgetBundle {
    var body:some Widget {VietWidget()
        PlanWidget()
        FestivalWidget()
        CraftCollection().body
        Launchers().body
        LunarDeskWidget()
        SeasonDeskWidget()
        MoonDeskWidget()
        AnimalDeskWidget()
        ExtraCorners().body}
}
/// A bundle holds ten entries at most, so small families share one.
struct Launchers:WidgetBundle {
    var body:some Widget {
        TaskLauncher()
        AppointmentLauncher()
    }
}
struct ExtraCorners:WidgetBundle {
    var body:some Widget {HoursDeskWidget();PersonalCorner();IslandClock();LockProWidget();LockTimerLive();PetLiveWidget();PetDeskWidget();DeskCollection().body;AtelierWidgets().body;QuickControls().body}
}

struct TaskLauncher:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"VieTask",provider:FestivalProvider()) { entry in
            AgendaButton(task:true,day:Day(entry.date))
        }
        .configurationDisplayName("Thêm việc")
        .description("Mở ViePN Plus để đặt giờ và lưu lời nhắc.")
        .supportedFamilies([.accessoryCircular,.accessoryInline,.accessoryRectangular])
    }
}
struct AppointmentLauncher:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"VieAppointment",provider:FestivalProvider()) { entry in
            AgendaButton(task:false,day:Day(entry.date))
        }
        .configurationDisplayName("Thêm lịch hẹn")
        .description("Mở ViePN Plus để đặt giờ và lưu lời nhắc.")
        .supportedFamilies([.accessoryCircular,.accessoryInline,.accessoryRectangular])
    }
}
private struct AgendaButton:View {
    @Environment(\.widgetFamily) private var family
    let task:Bool
    let day:Day
    var body:some View {
        let icon = task ? "checklist" : "calendar.badge.plus"
        let name = task ? "Thêm việc" : "Thêm lịch hẹn"
        Group {
            switch family {
            case .accessoryCircular:
                ZStack { AccessoryWidgetBackground(); Image(systemName:icon).font(.title2) }.accessibilityLabel(name)
            case .accessoryInline: Label(name,systemImage:icon)
            default:
                VStack(alignment:.leading) {
                    Label(name,systemImage:icon).font(.headline)
                    Text(weekdays[day.week]+" · "+day.label).font(.caption)
                }.lineLimit(1).minimumScaleFactor(0.65)
            }
        }.containerBackground(.clear,for:.widget)
        .widgetURL(URL(string:task ? "viepn://agenda/task" : "viepn://agenda/event"))
    }
}
