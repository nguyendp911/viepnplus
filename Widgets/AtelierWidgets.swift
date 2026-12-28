import WidgetKit
import AppIntents
import SwiftUI

private struct AtelierEntry:TimelineEntry {
    let date:Date
    let data:AtelierData
    var weather:Forecast.Current?
}
private struct AtelierProvider:TimelineProvider {
    let kind:AtelierKind
    func placeholder(in context:Context)->AtelierEntry {AtelierEntry(date:Date(),data:AtelierData())}
    func getSnapshot(in context:Context,completion:@escaping(AtelierEntry)->Void){
        completion(AtelierEntry(date:Date(),data:AtelierStore.read(widget:true)))
    }
    func getTimeline(in context:Context,completion:@escaping(Timeline<AtelierEntry>)->Void){
        Task {
            let data=AtelierStore.read(widget:true)
            var weather:Forecast.Current?
            if kind == .today {weather=await Forecast.reading(data.style.city)}
            let now=Date()
            let dates=data.dates(kind,now:now)
            let entries=dates.map{AtelierEntry(date:$0,data:data,weather:$0.timeIntervalSince(now)<7200 ? weather:nil)}
            let policy:TimelineReloadPolicy = kind == .today ? .after(now.addingTimeInterval(3600)):.atEnd
            completion(Timeline(entries:entries,policy:policy))
        }
    }
}

private struct AtelierFace:View {
    let kind:AtelierKind
    let entry:AtelierEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.showsWidgetContainerBackground) private var shows
    var body:some View {
        let card=AtelierCard(kind:kind,data:entry.data,date:entry.date,family:family,weather:entry.weather,mono:rendering != .fullColor || !shows)
        card.containerBackground(for:.widget){card.background}
            .privacySensitive([AtelierKind.family,.tree,.sand,.today,.studio].contains(kind))
            .widgetURL(URL(string:"viepn://atelier/"+kind.rawValue))
    }
}
@MainActor private func atelierWidget(_ kind:AtelierKind)->some WidgetConfiguration {
    StaticConfiguration(kind:kind.key,provider:AtelierProvider(kind:kind)){AtelierFace(kind:kind,entry:$0)}
        .configurationDisplayName(Text(kind.title+" 3D"))
        .description(Text(kind.hint))
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .contentMarginsDisabled()
}
private struct AtelierTodayWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.today)}
}
private struct AtelierTreeWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.tree)}
}
private struct AtelierFamilyWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.family)}
}
private struct AtelierPetWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.pet)}
}
private struct AtelierSandWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.sand)}
}
private struct AtelierFlipWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.flip)}
}
private struct AtelierSeasonWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.season)}
}
private struct AtelierRewardWidget:Widget {
    var body:some WidgetConfiguration {atelierWidget(.reward)}
}

enum AtelierChoice:String,AppEnum {
    case saved,spring,summer,autumn,winter,house,pet
    static var typeDisplayRepresentation:TypeDisplayRepresentation="Tiểu cảnh"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation]=[
        .saved:"Theo Widget Studio",.spring:"Đào xuân",.summer:"Sen hạ",.autumn:"Lúa thu",.winter:"Sương đông",.house:"Nhà Việt",.pet:"Nhà thú cưng"
    ]
}
struct AtelierOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Widget Studio"
    @Parameter(title:"Mẫu riêng",default:.saved) var choice:AtelierChoice
    @Parameter(title:"Dòng chữ riêng") var titleLine:String?
}
private struct StudioProvider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->AtelierEntry {AtelierEntry(date:Date(),data:AtelierData())}
    private func model(_ config:AtelierOptions)->AtelierData {
        var d=AtelierStore.read(widget:true)
        let choices:[AtelierChoice]=[.spring,.summer,.autumn,.winter,.house,.pet]
        if let i=choices.firstIndex(of:config.choice) {
            d.style.object=[0,1,2,3,4,5][i]
            d.style.tone=[2,0,3,1,3,4][i]
        }
        if let s=config.titleLine,!s.isEmpty {d.style.headline=String(s.prefix(28))}
        return d
    }
    func snapshot(for configuration:AtelierOptions,in context:Context) async ->AtelierEntry {
        AtelierEntry(date:Date(),data:model(configuration))
    }
    func timeline(for configuration:AtelierOptions,in context:Context) async ->Timeline<AtelierEntry> {
        let data=model(configuration)
        return Timeline(entries:data.dates(.studio,now:Date()).map{AtelierEntry(date:$0,data:data)},policy:.atEnd)
    }
}
private struct AtelierStudioWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:AtelierKind.studio.key,intent:AtelierOptions.self,provider:StudioProvider()){
            AtelierFace(kind:.studio,entry:$0)
        }.configurationDisplayName("Widget Studio 3D").description(Text(AtelierKind.studio.hint))
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge]).contentMarginsDisabled()
    }
}
struct AtelierWidgets:WidgetBundle {
    var body:some Widget {
        AtelierTodayWidget()
        AtelierTreeWidget()
        AtelierFamilyWidget()
        AtelierPetWidget()
        AtelierSandWidget()
        AtelierFlipWidget()
        AtelierSeasonWidget()
        AtelierRewardWidget()
        AtelierStudioWidget()
    }
}
