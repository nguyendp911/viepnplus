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
    var card:WidgetCard {
        let o = entry.options
        return WidgetCard(kind:kind,x:x,family:family,theme:o.appearance.index(o.painting),landscape:o.backdrop.art(x),serif:o.serif,
                          target:o.eventDate.map{Day($0)},event:o.eventName ?? "Sự kiện",location:cities[o.city.index],
                          forecast:entry.weather,navigation:kind == .month ? titleBar : nil,today:Day(entry.date),
                          mono:rendering != .fullColor || !showsBackground)
    }
    var body:some View {
        Group {
            switch family {
            case .accessoryInline,.accessoryCircular,.accessoryRectangular:
                LockMini(x:x,kind:kind,family:family,target:entry.options.eventDate.map{Day($0)},event:entry.options.eventName ?? "",weather:entry.weather)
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
        HStack(spacing:7) {
            VStack(spacing:0) {
                Image(systemName:"sparkles").font(.caption2.bold())
                Text(String(a.d)).font(.system(size:22,weight:.bold,design:.serif))
                Text("TH. \(a.m)").font(.system(size:9,weight:.heavy))
            }.frame(width:41,height:48).overlay(RoundedRectangle(cornerRadius:10).strokeBorder(lineWidth:1.2))
            VStack(alignment:.leading,spacing:1) {
                Text(x.term.uppercased()).font(.system(size:10,weight:.bold)).tracking(0.45)
                Text(a.holiday.components(separatedBy:" · ").first ?? a.holiday).font(.system(size:15,weight:.bold))
                Text(a.id==x.id ? "Hôm nay" : "Còn \(a.id-x.id) ngày").font(.caption)
            }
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
        TaskLauncher()
        AppointmentLauncher()
        LunarDeskWidget()
        SeasonDeskWidget()
        MoonDeskWidget()
        AnimalDeskWidget()
        ExtraCorners().body}
}
struct ExtraCorners:WidgetBundle {
    var body:some Widget {HoursDeskWidget();PersonalCorner();IslandClock();PetLiveWidget();PetDeskWidget();DeskCollection().body;AtelierWidgets().body}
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
