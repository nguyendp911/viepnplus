import SwiftUI
import WidgetKit

enum DeskStyle:String {
    case lunar,season,moon,animal,hours
    var title:String {
        switch self {
        case .lunar:return "Âm lịch chi tiết"
        case .season:return "Nhị thập tứ tiết khí"
        case .moon:return "Hẹn sóc vọng"
        case .animal:return "Con giáp mỗi ngày"
        case .hours:return "Sáu giờ hoàng đạo"
        }
    }
    var summary:String {
        switch self {
        case .lunar:return "Ngày âm, can chi ngày tháng năm và tiết khí."
        case .season:return "Tiến độ tiết hiện tại và giờ vào tiết kế tiếp, xấp xỉ theo giờ Việt Nam."
        case .moon:return "Đếm ngày đến mùng một hoặc rằm gần nhất."
        case .animal:return "Con giáp của ngày, năm âm và chi đối xung theo dân gian."
        case .hours:return "Sáu khung giờ tốt theo lịch dân gian Việt Nam."
        }
    }
}

struct LunarDeskWidget: AlmanacWidget { let style = DeskStyle.lunar }
struct SeasonDeskWidget: AlmanacWidget { let style = DeskStyle.season }
struct MoonDeskWidget: AlmanacWidget { let style = DeskStyle.moon }
struct AnimalDeskWidget: AlmanacWidget { let style = DeskStyle.animal }
struct HoursDeskWidget: AlmanacWidget { let style = DeskStyle.hours }
protocol AlmanacWidget: Widget { var style:DeskStyle { get } }
extension AlmanacWidget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"ViePN."+style.rawValue,provider:FestivalProvider(hourly:style == .hours)) { entry in
            DeskView(x:Day(entry.date),style:style,hour:vn.component(.hour,from:entry.date))
        }.contentMarginsDisabled().configurationDisplayName(Text(style.title)).description(Text(style.summary))
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryRectangular,.accessoryInline,.accessoryCircular])
    }
}

struct DeskView:View {
    let x:Day
    let style:DeskStyle
    var hour = 9
    @Environment(\.widgetFamily) var family
    @Environment(\.widgetRenderingMode) var rendering
    @Environment(\.showsWidgetContainerBackground) var showsBackground
    var kind:CardKind {CardKind(rawValue:style.rawValue) ?? .lunar}
    var body:some View {
        let theme = style == .hours ? 4 : kind.defaultTheme
        let tile = WidgetCard(kind:kind,x:x,family:family,theme:theme,hour:hour,today:x,mono:rendering != .fullColor || !showsBackground)
        Group {
            switch family {
            case .accessoryInline,.accessoryCircular,.accessoryRectangular:
                LockMini(x:x,kind:kind,family:family,hour:hour).containerBackground(.clear,for:.widget)
            default:
                tile.containerBackground(for:.widget) {tile.canvas}
            }
        }.widgetURL(URL(string:"viepn://date/\(style == .moon ? tile.moon.id : x.id)"))
    }
}
