import WidgetKit
import AppIntents
import SwiftUI

/// The first three follow the shape, the day or the season. The rest are the eighteen styles, in their own order.
enum CraftChoice:String,AppEnum {
    case natural,daily,season,porcelain,lacquer,jade,cobalt,wood,bronze,crystal,neon,clay,paper,indigo,ink,sakura,cafe,ocean,sunset,mint,graphite
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Phong cách"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .natural:"Theo mẫu",.daily:"Mỗi ngày một kiểu",.season:"Đổi theo mùa",.porcelain:"Sứ ngà",.lacquer:"Sơn son",.jade:"Ngọc bích",.cobalt:"Men lam",
        .wood:"Gỗ khảm trai",.bronze:"Đồng Đông Sơn",.crystal:"Pha lê",.neon:"Đèn neon",.clay:"Đất nặn",.paper:"Giấy xếp",.indigo:"Trăng chàm",.ink:"Mực tàu",
        .sakura:"Anh đào",.cafe:"Cà phê",.ocean:"Biển xanh",.sunset:"Hoàng hôn",.mint:"Bạc hà",.graphite:"Than chì"
    ]
    func style(_ form:CraftForm,_ d:Day)->CraftStyle {
        switch self {
        case .natural:return form.natural
        case .daily:return .daily(d)
        case .season:return .season(d)
        default:return CraftStyle(rawValue:(Self.allCases.firstIndex(of:self) ?? 3)-3) ?? form.natural
        }
    }
}
enum CraftStripChoice:String,AppEnum {
    case week,bloc,cubes,ring,flip,count,month,stairs,hours,year,day,moon
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Mẫu"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .week:"Tuần phím nổi",.bloc:"Lịch bloc",.cubes:"Khối xếp",.ring:"Vòng trăng",.flip:"Lịch lật",.count:"Đếm ngày",
        .month:"Tháng thu nhỏ",.stairs:"Tuần bậc thang",.hours:"Giờ hoàng đạo",.year:"Mười hai tháng",.day:"Ngày còn lại",.moon:"Trăng đêm nay"
    ]
}
struct CraftOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Lịch 3D"
    @Parameter(title:"Phong cách",default:.natural) var style:CraftChoice
}
struct CraftCountOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Đếm ngày 3D"
    @Parameter(title:"Phong cách",default:.natural) var style:CraftChoice
    @Parameter(title:"Tên ngày (để trống: Tết)") var name:String?
    @Parameter(title:"Ngày cần đếm") var date:Date?
}
struct CraftStripOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Lịch khóa 3D"
    @Parameter(title:"Mẫu",default:.week) var face:CraftStripChoice
    @Parameter(title:"Tên ngày cần đếm") var name:String?
    @Parameter(title:"Ngày cần đếm") var date:Date?
}

private struct CraftEntry:TimelineEntry {
    let date:Date
    let facts:CraftFacts
    var style=CraftStyle.porcelain
    var face=CraftStrip.week
    init(_ date:Date,style:CraftStyle = .porcelain,face:CraftStrip = .week,hourly:Bool=false,name:String?=nil,target:Date?=nil) {
        self.date=date
        self.style=style
        self.face=face
        facts=CraftFacts(Day(date).safe,hour:hourly ? vn.component(.hour,from:date):nil,event:name ?? "",target:target.map{Day($0).safe})
    }
}
private func craftDates(_ hourly:Bool)->[Date] {
    let now=Date()
    return hourly ? hourTicks(now):(0..<14).map{$0==0 ? now:Day(Day(now).id+$0).date}
}
private func everyHour()->[Date] {
    let now=Date(),start=(now.timeIntervalSince1970/3600).rounded(.down)*3600
    return (0..<48).map{$0==0 ? now:Date(timeIntervalSince1970:start+Double($0)*3600)}
}
private struct CraftProvider:AppIntentTimelineProvider {
    let form:CraftForm
    private func entry(_ date:Date,_ o:CraftOptions)->CraftEntry {CraftEntry(date,style:o.style.style(form,Day(date).safe),hourly:form.hourly)}
    func placeholder(in context:Context)->CraftEntry {CraftEntry(Date(),style:form.natural,hourly:form.hourly)}
    func snapshot(for configuration:CraftOptions,in context:Context) async->CraftEntry {entry(Date(),configuration)}
    func timeline(for configuration:CraftOptions,in context:Context) async->Timeline<CraftEntry> {
        Timeline(entries:craftDates(form.hourly).map{entry($0,configuration)},policy:.atEnd)
    }
}
private struct CraftCountProvider:AppIntentTimelineProvider {
    private func entry(_ date:Date,_ o:CraftCountOptions)->CraftEntry {CraftEntry(date,style:o.style.style(.count,Day(date).safe),name:o.name,target:o.date)}
    func placeholder(in context:Context)->CraftEntry {CraftEntry(Date(),style:CraftForm.count.natural)}
    func snapshot(for configuration:CraftCountOptions,in context:Context) async->CraftEntry {entry(Date(),configuration)}
    func timeline(for configuration:CraftCountOptions,in context:Context) async->Timeline<CraftEntry> {
        Timeline(entries:craftDates(false).map{entry($0,configuration)},policy:.atEnd)
    }
}
private struct CraftStripProvider:AppIntentTimelineProvider {
    private func entry(_ date:Date,_ o:CraftStripOptions)->CraftEntry {let face=CraftStrip(rawValue:o.face.rawValue) ?? .week
        return CraftEntry(date,face:face,hourly:face.hourly,name:o.name,target:o.date)
    }
    func placeholder(in context:Context)->CraftEntry {CraftEntry(Date())}
    func snapshot(for configuration:CraftStripOptions,in context:Context) async->CraftEntry {entry(Date(),configuration)}
    func timeline(for configuration:CraftStripOptions,in context:Context) async->Timeline<CraftEntry> {
        let hourly=CraftStrip(rawValue:configuration.face.rawValue)?.hourly ?? false
        return Timeline(entries:(hourly ? everyHour():craftDates(false)).map{entry($0,configuration)},policy:.atEnd)
    }
}
private struct CraftFace:View {
    let form:CraftForm
    let entry:CraftEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.showsWidgetContainerBackground) private var shows
    var body:some View {
        let size:CraftSize=family == .systemSmall ? .small:family == .systemMedium ? .medium:.large
        CraftView(form:form,style:entry.style,facts:entry.facts,size:size,mono:rendering != .fullColor,bare:!shows)
            .containerBackground(for:.widget) {CraftGround(style:entry.style,across:size.box.width)}
            .widgetURL(URL(string:"viepn://date/\(entry.facts.day.id)"))
    }
}
private struct CraftStripFace:View {
    let entry:CraftEntry
    @Environment(\.widgetFamily) private var family
    var body:some View {
        Group {
            if family == .accessoryInline {Text("\(CraftFacts.short[entry.facts.week]) \(entry.facts.d)/\(entry.facts.m) · Âm \(entry.facts.lunarShort)")}
            else {CraftStripView(face:entry.face,facts:entry.facts,round:family == .accessoryCircular)}
        }.containerBackground(.clear,for:.widget).widgetURL(URL(string:"viepn://date/\(entry.facts.day.id)"))
    }
}
@MainActor private func craft(_ form:CraftForm)->some WidgetConfiguration {
    AppIntentConfiguration(kind:"ViePNCraft."+form.rawValue,intent:CraftOptions.self,provider:CraftProvider(form:form)) {entry in
        CraftFace(form:form,entry:entry)
    }
    .configurationDisplayName(Text(form.title+" 3D"))
    .description(Text(form.note+" Giữ tiện ích để chọn 18 phong cách."))
    .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
    .contentMarginsDisabled()
}
private struct CraftPlainWidget:Widget {var body:some WidgetConfiguration {craft(.plain)}}
private struct CraftCubesWidget:Widget {var body:some WidgetConfiguration {craft(.cubes)}}
private struct CraftStairsWidget:Widget {var body:some WidgetConfiguration {craft(.stairs)}}
private struct CraftDialWidget:Widget {var body:some WidgetConfiguration {craft(.dial)}}
private struct CraftFlipWidget:Widget {var body:some WidgetConfiguration {craft(.flip)}}
private struct CraftKeysWidget:Widget {var body:some WidgetConfiguration {craft(.keys)}}
private struct CraftSignWidget:Widget {var body:some WidgetConfiguration {craft(.sign)}}
private struct CraftYearWidget:Widget {var body:some WidgetConfiguration {craft(.year)}}
private struct CraftHoursWidget:Widget {var body:some WidgetConfiguration {craft(.hours)}}
private struct CraftBlocWidget:Widget {var body:some WidgetConfiguration {craft(.bloc)}}
private struct CraftMoonWidget:Widget {var body:some WidgetConfiguration {craft(.moon)}}
private struct CraftRoadWidget:Widget {var body:some WidgetConfiguration {craft(.road)}}
private struct CraftBookWidget:Widget {var body:some WidgetConfiguration {craft(.book)}}
private struct CraftTermsWidget:Widget {var body:some WidgetConfiguration {craft(.terms)}}
private struct CraftShelfWidget:Widget {var body:some WidgetConfiguration {craft(.shelf)}}
private struct CraftCountWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"ViePNCraft.count",intent:CraftCountOptions.self,provider:CraftCountProvider()) {entry in
            CraftFace(form:.count,entry:entry)
        }
        .configurationDisplayName("Đếm ngày 3D")
        .description("Đếm ngược tới Tết, hoặc giữ tiện ích để đặt tên và ngày của bạn.")
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .contentMarginsDisabled()
    }
}
private struct CraftStripWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"ViePNCraft.lock",intent:CraftStripOptions.self,provider:CraftStripProvider()) {entry in
            CraftStripFace(entry:entry)
        }
        .configurationDisplayName("Lịch khóa 3D")
        .description("Mười hai mẫu khối nổi dưới đồng hồ. Giữ tiện ích để chọn mẫu.")
        .supportedFamilies([.accessoryRectangular,.accessoryCircular,.accessoryInline])
    }
}
struct CraftCollection:WidgetBundle {
    var body:some Widget {
        LifeCollection().body
        CraftPlainWidget()
        CraftCubesWidget()
        CraftBlocWidget()
        CraftStairsWidget()
        CraftDialWidget()
        CraftFlipWidget()
        CraftKeysWidget()
        CraftMore().body
    }
}
struct CraftMore:WidgetBundle {
    var body:some Widget {
        CraftSignWidget()
        CraftCountWidget()
        CraftYearWidget()
        CraftHoursWidget()
        CraftStripWidget()
        CraftNew().body
    }
}
struct CraftNew:WidgetBundle {
    var body:some Widget {
        CraftMoonWidget()
        CraftRoadWidget()
        CraftBookWidget()
        CraftTermsWidget()
        CraftShelfWidget()
    }
}
