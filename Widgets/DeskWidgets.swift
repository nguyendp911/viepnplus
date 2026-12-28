import SwiftUI
import WidgetKit
import AppIntents

struct DeskCollection:WidgetBundle {
    var body:some Widget {
        DeskKarstWidget()
        DeskMoonWidget()
        DeskCoastWidget()
        DeskTetWidget()
        DeskKoreanWidget()
        DeskBirthdayWidget()
        DeskLanternsWidget()
        DeskSundialWidget()
        DeskBonsaiWidget()
    }
}

private struct DeskEntry:TimelineEntry {
    let date:Date
    var name:String=""
    var birthday:Day?
}
private struct DeskProvider:TimelineProvider {
    let hourly:Bool
    func placeholder(in context:Context)->DeskEntry {DeskEntry(date:Date())}
    func getSnapshot(in context:Context,completion:@escaping(DeskEntry)->Void){
        completion(placeholder(in:context))
    }
    func getTimeline(in context:Context,completion:@escaping(Timeline<DeskEntry>)->Void){
        let list=DeskModel.dates(now:Date(),hourly:hourly).map{DeskEntry(date:$0)}
        completion(Timeline(entries:list,policy:.atEnd))
    }
}
private struct DeskFace:View {
    let kind:DeskKind
    let entry:DeskEntry
    @Environment(\.widgetFamily) var family
    @Environment(\.widgetRenderingMode) var rendering
    @Environment(\.showsWidgetContainerBackground) var shows
    var body:some View {
        let model=DeskModel(kind:kind,today:Day(entry.date).safe,hour:vn.component(.hour,from:entry.date),
                            person:entry.name,birth:entry.birthday)
        let tile=DeskScene(model:model,family:family,mono:rendering != .fullColor || !shows)
        tile.containerBackground(for:.widget){tile.background}
            .widgetURL(model.url(for:model.focus))
            .privacySensitive(kind == .birthday)
    }
}
@MainActor private func deskConfiguration(_ kind:DeskKind)->some WidgetConfiguration {
        StaticConfiguration(kind:"ViePN3D."+kind.rawValue,provider:DeskProvider(hourly:kind == .sundial)){entry in
            DeskFace(kind:kind,entry:entry)
        }
        .configurationDisplayName(Text(kind.title+" 3D"))
        .description(Text(kind.guide))
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .contentMarginsDisabled()
}

private struct DeskKarstWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.karst)}
}
private struct DeskMoonWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.moon)}
}
private struct DeskCoastWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.coast)}
}
private struct DeskTetWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.tet)}
}
private struct DeskKoreanWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.korean)}
}
private struct DeskLanternsWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.lanterns)}
}
private struct DeskSundialWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.sundial)}
}
private struct DeskBonsaiWidget:Widget {
    var body:some WidgetConfiguration {deskConfiguration(.bonsai)}
}

struct DeskBirthdayIntent:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Sinh nhật 3D"
    @Parameter(title:"Tên người thân") var name:String?
    @Parameter(title:"Ngày sinh") var birth:Date?
}
private struct BirthdayProvider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->DeskEntry {
        DeskEntry(date:Date(),name:"Sinh nhật mẹ",birthday:Day(Day.today.id+12).shift(-480))
    }
    func snapshot(for configuration:DeskBirthdayIntent,in context:Context) async ->DeskEntry {
        if context.isPreview && configuration.birth == nil {return placeholder(in:context)}
        return entry(Date(),configuration)
    }
    private func entry(_ date:Date,_ intent:DeskBirthdayIntent)->DeskEntry {
        let birthday=intent.birth.map{Day($0)}.flatMap{Day.range.contains($0.id) && $0.id<=Day(date).id ? $0:nil}
        return DeskEntry(date:date,name:intent.name ?? "",birthday:birthday)
    }
    func timeline(for configuration:DeskBirthdayIntent,in context:Context) async ->Timeline<DeskEntry> {
        let list=DeskModel.dates(now:Date(),hourly:false).map{entry($0,configuration)}
        return Timeline(entries:list,policy:.atEnd)
    }
}
private struct DeskBirthdayWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"ViePN3D.birthday",intent:DeskBirthdayIntent.self,provider:BirthdayProvider()){entry in
            DeskFace(kind:.birthday,entry:entry)
        }
        .configurationDisplayName("Sinh nhật 3D")
        .description(Text(DeskKind.birthday.guide))
        .supportedFamilies([.systemSmall,.systemMedium,.systemLarge])
        .contentMarginsDisabled()
    }
}
