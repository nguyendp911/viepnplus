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
        StaticConfiguration(kind:"ViePN."+style.rawValue,provider:FestivalProvider()) { entry in
            DeskView(x:Day(entry.date),style:style)
        }.configurationDisplayName(Text(style.title)).description(Text(style.summary))
        .supportedFamilies([.systemSmall,.systemMedium,.accessoryRectangular,.accessoryInline,.accessoryCircular])
    }
}

struct DeskView:View {
    let x:Day
    let style:DeskStyle
    @Environment(\.widgetFamily) var family
    var moon:Day { (0...16).map{Day(x.id+$0)}.first{$0.ld==1 || $0.ld==15} ?? x }
    var art:String {
        switch style {
        case .lunar:return "Scroll"
        case .season:return ["Swallow","SolarDay","FullMoon","Tea"][((x.termID+3)%24)/6]
        case .moon:return moon.ld == 1 ? "Crescent" : "FullMoon"
        case .animal:return x.sign
        case .hours:return "Watch"
        }
    }
    var mark:String {
        switch style {
        case .lunar:return x.lunar
        case .season:return x.term
        case .moon:return moon.ld == 1 ? "Mùng một" : "Ngày rằm"
        case .animal:return x.name
        case .hours:return "Giờ tốt"
        }
    }
    var lines:[String] {
        let b = x.followingTerm
        switch style {
        case .lunar:return ["Ngày "+x.name,"Tháng "+x.monthName,"Năm "+x.yearName,x.term]
        case .season:return ["Mùa "+x.seasonName,"Sắp tới · "+b.term,"\(b.d)/\(b.m) ≈ "+b.crossing,"Giờ Việt Nam"]
        case .moon:return [moon.id == x.id ? "Hôm nay" : "Còn \(moon.id-x.id) ngày",moon.label,"Âm "+moon.lunar,moon.name]
        case .animal:return ["Âm "+x.lunar,"Xung "+animals[(x.branch+6)%12],"Năm "+x.yearName,x.term]
        case .hours:return (0..<3).map { row in
            x.hours[(row*2)...(row*2+1)].map { i in
                animals[i]+" \((i*2+23)%24)–\(i*2+1)h"
            }.joined(separator:"   ")
        }
        }
    }
    var compact:String {
        switch style {
        case .moon:return moon.id == x.id ? "Nay" : "\(moon.id-x.id)n"
        case .animal:return animals[x.branch]
        case .lunar:return String(x.ld)
        case .season:return "\(x.followingTerm.id-x.id)n"
        case .hours:return "6"
        }
    }
    var accent:Color {
        switch style {
        case .lunar:return Color(red:0.48,green:0.09,blue:0.05)
        case .moon:return .indigo
        case .animal:return Color(red:0.38,green:0.19,blue:0.08)
        case .hours:return Color(red:0.13,green:0.21,blue:0.36)
        case .season:return Color(red:0.02,green:0.28,blue:0.24)
        }
    }
    var body:some View {
        content.lineLimit(1).minimumScaleFactor(0.62)
            .containerBackground(for:.widget) {
                if family == .systemMedium || family == .systemSmall {
                    LinearGradient(colors:[accent,accent.opacity(0.84),Color.black.opacity(0.92)],startPoint:.topLeading,endPoint:.bottomTrailing)
                } else { Color.clear }
            }.widgetURL(URL(string:"viepn://date/\(style == .moon ? moon.id : x.id)"))
    }
    @ViewBuilder var content:some View {
        let info = lines
        let wide = family == .systemMedium
        switch family {
        case .accessoryInline:
            Text(mark+" · "+(style == .hours ? x.hourNames : info[0]))
        case .accessoryCircular:
            VStack(spacing:0) {
                Text(style == .lunar ? "Âm" : mark).font(.caption2)
                Text(compact).font(.headline)
            }.widgetLabel { Text(info[0]) }
        case .accessoryRectangular:
            if style == .lunar { PocketCalendar(x:x,details:true) } else {
            VStack(alignment:.leading,spacing:1) {
                if style == .hours {
                    ForEach(info,id:\.self) { Text($0).font(.caption.bold()) }
                } else {
                    Text(style == .lunar ? mark+" · "+x.yearName : mark).font(.headline)
                    Text(style == .season ? info[1] : info[0]).font(.caption.bold())
                    Text(style == .season ? info[2] : info[1]).font(.caption)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
            }
        default:
            HStack(spacing:12) {
                if wide { PrintMark(art,85) }
                VStack(alignment:.leading,spacing:3) {
                    HStack {
                        Text(mark).font(.system(size:wide ? 24 : 19,weight:.bold,design:.serif))
                        Spacer(minLength:1)
                        if !wide { PrintMark(art,29) }
                    }
                    if style == .season {
                        ProgressView(value:Double(x.id-x.termStart.id),total:Double(x.followingTerm.id-x.termStart.id)).tint(.yellow)
                    }
                    ForEach(info.indices,id:\.self) { i in
                        Text(info[i]).font(i == 0 ? .subheadline.bold() : .caption)
                    }
                }
            }.foregroundStyle(.white)
        }
    }
}
struct PocketCalendar:View {
    let x:Day
    let details:Bool
    var body:some View {
        HStack(spacing:7) {
            VStack(spacing:1) {
                HStack(spacing:14) {
                    Capsule().frame(width:3,height:7)
                    Capsule().frame(width:3,height:7)
                }
                Rectangle().frame(height:1.2)
                Text(String(x.ld)).font(.system(size:24,weight:.bold,design:.serif))
                Text("T\(x.lm)"+(x.leap ? " N" : "")).font(.system(size:10,weight:.bold))
            }.padding(.bottom,3).frame(width:43)
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(lineWidth:1.3).padding(.top,3))
            VStack(alignment:.leading,spacing:1) {
                Text(details ? x.name : weekdays[x.week]).font(.headline)
                Text(details ? "Th. "+x.monthName : "Âm "+x.lunar).font(.caption)
                Text(x.yearName).font(.caption.bold())
            }
        }.lineLimit(1).minimumScaleFactor(0.65).frame(maxWidth:.infinity,alignment:.leading)
    }
}
