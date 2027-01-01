import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

enum LockChoice:String,AppEnum {
    case age,path,family,water,habit,sun,year,world,love,korean,note,tasks,focus,term
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Nội dung"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .age:"Giờ hợp tuổi",.path:"Hướng xuất hành",.family:"Ngày nhớ kế tiếp",.water:"Uống nước",.habit:"Thói quen",.sun:"Mặt trời",
        .year:"Tiến độ năm",.world:"Giờ hai nơi",.love:"Bên nhau",.korean:"Tiếng Hàn",.note:"Lời nhắn",
        .tasks:"Việc kế tiếp",.focus:"Tập trung 25 phút",.term:"Tiết khí"
    ]
}
enum LockCityChoice:String,AppEnum {
    case seoul,tokyo,taipei,sydney,berlin,paris,london,newyork,california
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Thành phố"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .seoul:"Seoul",.tokyo:"Tokyo",.taipei:"Đài Bắc",.sydney:"Sydney",.berlin:"Berlin",.paris:"Paris",.london:"London",.newyork:"New York",.california:"California"
    ]
}
enum LockMoveChoice:String,AppEnum {
    /// Widgets that were added before keep "season", so that name now means the light setting.
    case season,scene,petals,stars,rain,flies,off
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Chuyển động"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .season:"Nhẹ, chỉ hình nhỏ",.scene:"Cảnh theo mùa",.petals:"Hoa rơi",.stars:"Sao lấp lánh",.rain:"Mưa",.flies:"Đom đóm",.off:"Đứng yên"
    ]
    func film(_ d:Day)->LockFilm? {
        switch self {
        case .scene:return LockFilm.season(d)
        case .petals:return .petals
        case .stars:return .stars
        case .rain:return .rain
        case .flies:return .flies
        default:return nil
        }
    }
}
struct LockOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Khóa Premium"
    @Parameter(title:"Nội dung",default:.age) var choice:LockChoice
    @Parameter(title:"Chuyển động",default:.season) var move:LockMoveChoice
    @Parameter(title:"Chữ hiển thị") var words:String?
    @Parameter(title:"Năm sinh âm lịch") var birth:Int?
    @Parameter(title:"Ngày bắt đầu") var since:Date?
    @Parameter(title:"Nơi thứ hai",default:.seoul) var place:LockCityChoice
    @Parameter(title:"Mặt trời tại",default:.hanoi) var spot:City
}
private struct LockEntry:TimelineEntry {
    let date:Date
    let face:LockFace
    let facts:LockFacts
}
private struct LockProvider:AppIntentTimelineProvider {
    private func facts(_ o:LockOptions)->LockFacts {
        LockFacts(birth:o.birth ?? 0,text:o.words ?? "",since:o.since.map{Day($0)},city:LockCity(rawValue:o.place.rawValue) ?? .seoul,
                  spot:o.spot.index,goal:LockStore.goal,counts:LockStore.counts,moments:LockStore.moments,board:PlanStore.read(),lively:o.move != .off)
    }
    private func face(_ o:LockOptions)->LockFace {LockFace(rawValue:o.choice.rawValue) ?? .age}
    func placeholder(in context:Context)->LockEntry {LockEntry(date:Date(),face:.age,facts:.sample(.today,.age))}
    func snapshot(for configuration:LockOptions,in context:Context) async->LockEntry {
        let kind=face(configuration)
        var own=context.isPreview ? LockFacts.sample(.today,kind):facts(configuration)
        own.air=configuration.move.film(.today)
        return LockEntry(date:Date(),face:kind,facts:own)
    }
    func timeline(for configuration:LockOptions,in context:Context) async->Timeline<LockEntry> {
        let now=Date(),kind=face(configuration),known=facts(configuration)
        let dates:[Date]
        switch kind {
        case .world:
            let first=vn.dateInterval(of:.minute,for:now)?.start ?? now
            dates=(0..<180).map{first.addingTimeInterval(Double($0)*60)}
        case .sun:dates=(0..<48).map{now.addingTimeInterval(Double($0)*1800)}
        case .age:dates=hourTicks(now)
        case .tasks:dates=known.board?.ticks(now) ?? [now,Day(Day(now).id+1).date]
        default:dates=(0..<14).map{$0==0 ? now:Day(Day(now).id+$0).date}
        }
        return Timeline(entries:dates.map{date in
            var own=known
            own.air=configuration.move.film(Day(date).safe)
            return LockEntry(date:date,face:kind,facts:own)
        },policy:.atEnd)
    }
}
private struct LockTile:View {
    let entry:LockEntry
    @Environment(\.widgetFamily) private var family
    private var door:URL? {
        let today=Day(entry.date).id
        switch entry.face {
        case .korean:return URL(string:"viepn://korean/\(today)")
        case .family:
            let next=(entry.facts.moments ?? []).first(where:{$0.day>=today})?.day ?? today
            return URL(string:"viepn://date/\(next)")
        case .focus:return URL(string:"viepn://khoa/gio")
        case .water,.habit,.love,.note,.world,.year:return URL(string:"viepn://khoa")
        default:return URL(string:"viepn://date/\(today)")
        }
    }
    var body:some View {
        LockPro(face:entry.face,now:entry.date,family:family,facts:entry.facts).containerBackground(.clear,for:.widget).widgetURL(door)
    }
}
struct LockProWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:LockStore.widget,intent:LockOptions.self,provider:LockProvider()) {LockTile(entry:$0)}
            .configurationDisplayName("Khóa Premium")
            .description("Mười bốn mẫu có hình chuyển động. Giữ tiện ích để chọn nội dung và cảnh.")
            .supportedFamilies([.accessoryRectangular,.accessoryCircular,.accessoryInline])
    }
}

struct LockTimerLive:Widget {
    private let door=URL(string:"viepn://khoa/gio")
    var body:some WidgetConfiguration {
        ActivityConfiguration(for:LockTimerAttributes.self) {c in
            let clock=c.state.clock
            LockTimerCard(plan:c.attributes.plan,clock:clock,id:c.activityID,over:!clock.paused && (c.isStale || clock.over(Date())))
                .activityBackgroundTint(LiveCountdown.base).activitySystemActionForegroundColor(.white).widgetURL(door)
        } dynamicIsland:{c in
            let clock=c.state.clock,plan=c.attributes.plan
            let over = !clock.paused && (c.isStale || clock.over(Date()))
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName:over ? "bell.badge.fill":plan.icon).font(.title2).foregroundStyle(Sheen.gold).padding(.leading,4)
                }
                DynamicIslandExpandedRegion(.center) {Text(plan.title).font(.headline).lineLimit(1)}
                DynamicIslandExpandedRegion(.trailing) {
                    TimerDigits(clock:clock,over:over).font(.title3.bold()).foregroundStyle(Sheen.gold).frame(width:78,alignment:.trailing).lineLimit(1).minimumScaleFactor(0.7)
                }
                DynamicIslandExpandedRegion(.bottom) {TimerButtons(id:c.activityID,clock:clock,over:over).padding(.top,4)}
            } compactLeading:{
                Image(systemName:plan.icon).foregroundStyle(Sheen.gold)
            } compactTrailing:{
                TimerDigits(clock:clock,over:over).font(.caption.bold()).foregroundStyle(Sheen.gold).frame(width:clock.total<3600 ? 46:62).lineLimit(1).minimumScaleFactor(0.7)
            } minimal:{
                Image(systemName:over ? "bell.badge.fill":clock.paused ? "pause.fill":plan.icon).foregroundStyle(Sheen.gold)
            }.keylineTint(Sheen.gold).widgetURL(door)
        }
    }
}

// MARK: Buttons for the two corners of the lock screen

@available(iOS 18.0,*) struct FocusControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.focus") {
            ControlWidgetButton(action:StartLockTimer(0)) {Label("Tập trung 25 phút",systemImage:"target")}
        }.displayName("Tập trung").description("Đếm ngược 25 phút ngay trên màn hình khóa.")
    }
}
@available(iOS 18.0,*) struct IncenseControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.incense") {
            ControlWidgetButton(action:StartLockTimer(2)) {Label("Tuần hương",systemImage:"flame.fill")}
        }.displayName("Tuần hương").description("Đếm 45 phút từ lúc thắp hương.")
    }
}
@available(iOS 18.0,*) struct WaterControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.water") {
            ControlWidgetButton(action:DrinkWater()) {Label("Uống một ly",systemImage:"drop.fill")}
        }.displayName("Uống nước").description("Thêm một ly vào bộ đếm hôm nay.")
    }
}
@available(iOS 18.0,*) struct HouseControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.house") {
            ControlWidgetButton(action:OpenViePN("house")) {Label("Ngôi nhà ký ức",systemImage:"house.fill")}
        }.displayName("Ngôi nhà ký ức").description("Vào thẳng ngôi nhà và bàn thờ của gia đình.")
    }
}
