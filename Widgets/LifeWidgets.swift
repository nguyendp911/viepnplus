import WidgetKit
import AppIntents
import SwiftUI

struct LifeOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Widget 3D sống"
    @Parameter(title:"Phong cách",default:.natural) var style:CraftChoice
}
struct LifePlaceOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Widget 3D theo nơi"
    @Parameter(title:"Phong cách",default:.natural) var style:CraftChoice
    @Parameter(title:"Thành phố",default:.hanoi) var city:City
}
struct LifeHabitOptions:WidgetConfigurationIntent {
    static var title:LocalizedStringResource="Thói quen 3D"
    @Parameter(title:"Phong cách",default:.natural) var style:CraftChoice
    @Parameter(title:"Tên thói quen") var name:String?
}
extension CraftChoice {
    func style(_ form:LifeForm,_ d:Day)->CraftStyle {self == .natural ? form.natural:style(.plain,d)}
}
private struct LifeEntry:TimelineEntry {
    let date:Date
    let style:CraftStyle
    let facts:LifeFacts
}
private func lifeFacts(_ now:Date)->LifeFacts {
    LifeFacts(now:now,sky:nil,board:PlanStore.read(),counts:LockStore.counts,goal:LockStore.goal,moments:LockStore.moments)
}
private func lifeDays(_ now:Date)->[Date] {(0..<14).map{$0==0 ? now:Day(Day(now).id+$0).date}}

/// Tasks, water and family days: what they show comes from the app.
private struct LifeProvider:AppIntentTimelineProvider {
    let form:LifeForm
    func placeholder(in context:Context)->LifeEntry {LifeEntry(date:Date(),style:form.natural,facts:.sample())}
    func snapshot(for configuration:LifeOptions,in context:Context) async->LifeEntry {
        let now=Date()
        return LifeEntry(date:now,style:configuration.style.style(form,Day(now).safe),facts:context.isPreview ? .sample(now):lifeFacts(now))
    }
    func timeline(for configuration:LifeOptions,in context:Context) async->Timeline<LifeEntry> {
        let now=Date(),base=lifeFacts(now)
        let dates:[Date]=form == .tasks ? (base.board?.ticks(now) ?? lifeDays(now)):lifeDays(now)
        var list=[LifeEntry]()
        for date in dates {
            var facts=base
            facts.now=date
            list.append(LifeEntry(date:date,style:configuration.style.style(form,Day(date).safe),facts:facts))
        }
        return Timeline(entries:list,policy:.atEnd)
    }
}
private struct LifeHabitProvider:AppIntentTimelineProvider {
    private func facts(_ o:LifeHabitOptions,_ now:Date)->LifeFacts {
        var f=lifeFacts(now)
        f.habit=LockCounts.key(o.name ?? "")
        return f
    }
    func placeholder(in context:Context)->LifeEntry {LifeEntry(date:Date(),style:LifeForm.habit.natural,facts:.sample())}
    func snapshot(for configuration:LifeHabitOptions,in context:Context) async->LifeEntry {
        let now=Date()
        return LifeEntry(date:now,style:configuration.style.style(.habit,Day(now).safe),facts:context.isPreview ? .sample(now):facts(configuration,now))
    }
    func timeline(for configuration:LifeHabitOptions,in context:Context) async->Timeline<LifeEntry> {
        let now=Date(),base=facts(configuration,now)
        var list=[LifeEntry]()
        for date in lifeDays(now) {
            var f=base
            f.now=date
            list.append(LifeEntry(date:date,style:configuration.style.style(.habit,Day(date).safe),facts:f))
        }
        return Timeline(entries:list,policy:.atEnd)
    }
}
/// Weather asks once an hour. The sun needs no network and moves every quarter of an hour.
private struct LifePlaceProvider:AppIntentTimelineProvider {
    let form:LifeForm
    func placeholder(in context:Context)->LifeEntry {LifeEntry(date:Date(),style:form.natural,facts:.sample())}
    func snapshot(for configuration:LifePlaceOptions,in context:Context) async->LifeEntry {
        let now=Date()
        var facts=LifeFacts.sample(now)
        facts.spot=configuration.city.index
        if form == .weather && !context.isPreview {facts.sky=await Forecast.sky(configuration.city.index)}
        return LifeEntry(date:now,style:configuration.style.style(form,Day(now).safe),facts:facts)
    }
    func timeline(for configuration:LifePlaceOptions,in context:Context) async->Timeline<LifeEntry> {
        let now=Date()
        var base=LifeFacts(now:now)
        base.spot=configuration.city.index
        if form == .weather {
            base.sky=await Forecast.sky(configuration.city.index)
            let entry=LifeEntry(date:now,style:configuration.style.style(form,Day(now).safe),facts:base)
            let later=now.addingTimeInterval(base.sky==nil ? 900:3600)
            return Timeline(entries:[entry],policy:.after(min(later,Day(Day(now).id+1).date)))
        }
        let quarter=Date(timeIntervalSince1970:(now.timeIntervalSince1970/900).rounded(.down)*900)
        var list=[LifeEntry]()
        for n in 0..<72 {
            let date=n==0 ? now:quarter.addingTimeInterval(Double(n)*900)
            var f=base
            f.now=date
            list.append(LifeEntry(date:date,style:configuration.style.style(form,Day(date).safe),facts:f))
        }
        return Timeline(entries:list,policy:.atEnd)
    }
}
private struct LifeFace:View {
    let form:LifeForm
    let entry:LifeEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.showsWidgetContainerBackground) private var shows
    private var door:URL? {
        switch form {
        case .water,.habit:return URL(string:"viepn://khoa")
        case .family:return URL(string:"viepn://date/\(entry.facts.coming.first?.day ?? entry.facts.day.id)")
        default:return URL(string:"viepn://date/\(entry.facts.day.id)")
        }
    }
    var body:some View {
        let size:CraftSize=family == .systemSmall ? .small:family == .systemMedium ? .medium:.large
        LifeView(form:form,style:entry.style,facts:entry.facts,size:size,mono:rendering != .fullColor,bare:!shows,active:true)
            .containerBackground(for:.widget) {CraftGround(style:entry.style,across:size.box.width)}
            .widgetURL(door)
    }
}
private let lifeHint=" Giữ tiện ích để chọn 18 phong cách."
@MainActor private func life(_ form:LifeForm,_ families:[WidgetFamily]=[.systemSmall,.systemMedium])->some WidgetConfiguration {
    AppIntentConfiguration(kind:form.kind,intent:LifeOptions.self,provider:LifeProvider(form:form)) {entry in LifeFace(form:form,entry:entry)}
        .configurationDisplayName(Text(form.title+" 3D")).description(Text(form.note+lifeHint))
        .supportedFamilies(families).contentMarginsDisabled()
}
@MainActor private func lifePlace(_ form:LifeForm)->some WidgetConfiguration {
    AppIntentConfiguration(kind:form.kind,intent:LifePlaceOptions.self,provider:LifePlaceProvider(form:form)) {entry in LifeFace(form:form,entry:entry)}
        .configurationDisplayName(Text(form.title+" 3D")).description(Text(form.note+lifeHint))
        .supportedFamilies([.systemSmall,.systemMedium]).contentMarginsDisabled()
}
private struct LifeWeatherWidget:Widget {var body:some WidgetConfiguration {lifePlace(.weather)}}
private struct LifeSunWidget:Widget {var body:some WidgetConfiguration {lifePlace(.sun)}}
private struct LifeTasksWidget:Widget {var body:some WidgetConfiguration {life(.tasks,[.systemSmall,.systemMedium,.systemLarge])}}
private struct LifeWaterWidget:Widget {var body:some WidgetConfiguration {life(.water)}}
private struct LifeFamilyWidget:Widget {var body:some WidgetConfiguration {life(.family)}}
private struct LifeHabitWidget:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:LifeForm.habit.kind,intent:LifeHabitOptions.self,provider:LifeHabitProvider()) {entry in LifeFace(form:.habit,entry:entry)}
            .configurationDisplayName(Text(LifeForm.habit.title+" 3D")).description(Text(LifeForm.habit.note+" Giữ tiện ích để đặt tên và chọn phong cách."))
            .supportedFamilies([.systemSmall,.systemMedium]).contentMarginsDisabled()
    }
}
struct LifeCollection:WidgetBundle {
    var body:some Widget {
        LifeWeatherWidget()
        LifeTasksWidget()
        LifeWaterWidget()
        LifeHabitWidget()
        LifeFamilyWidget()
        LifeSunWidget()
    }
}
