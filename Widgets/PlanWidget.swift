import SwiftUI
import WidgetKit
import AppIntents

private struct PlanMoment:TimelineEntry {
    let date:Date
    let board:PlanBoard?
}
private struct PlanProvider:TimelineProvider {
    private var sample:PlanMoment {PlanMoment(date:Date(),board:PlanBoard.sample(Date()))}
    func placeholder(in context:Context)->PlanMoment {sample}
    func getSnapshot(in context:Context,completion:@escaping(PlanMoment)->Void) {
        completion(context.isPreview ? sample:PlanMoment(date:Date(),board:PlanStore.read()))
    }
    func getTimeline(in context:Context,completion:@escaping(Timeline<PlanMoment>)->Void) {
        let now=Date(),board=PlanStore.read()
        let dates=board?.ticks(now) ?? [now,Day(Day(now).id+1).date]
        completion(Timeline(entries:dates.map{PlanMoment(date:$0,board:board)},policy:.atEnd))
    }
}
private struct PlanFace:View {
    let entry:PlanMoment
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.showsWidgetContainerBackground) private var shows
    var body:some View {
        Group {
            switch family {
            case .accessoryInline,.accessoryCircular,.accessoryRectangular:
                PlanMini(board:entry.board,now:entry.date,family:family).containerBackground(.clear,for:.widget)
            default:
                let card=PlanCard(board:entry.board,now:entry.date,family:family,mono:rendering != .fullColor || !shows)
                card.containerBackground(for:.widget) {card.canvas}
            }
        }.widgetURL(URL(string:"viepn://agenda/list"))
    }
}
struct PlanWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:PlanStore.widget,provider:PlanProvider()) {PlanFace(entry:$0)}
            .configurationDisplayName("Lịch & việc")
            .description("Lịch hẹn và việc của bạn. Chạm vòng tròn để đánh dấu xong.")
            .supportedFamilies([.systemSmall,.systemMedium,.systemLarge,.accessoryRectangular,.accessoryCircular,.accessoryInline])
            .contentMarginsDisabled()
    }
}

// MARK: Buttons for Control Center, the lock screen corners and the Action button

struct QuickControls:WidgetBundle {
    @WidgetBundleBuilder var body:some Widget {
        if #available(iOS 18.0,*) {TaskControl()}
        if #available(iOS 18.0,*) {EventControl()}
        if #available(iOS 18.0,*) {LunarControl()}
        if #available(iOS 18.0,*) {PetControl()}
        if #available(iOS 18.0,*) {FocusControl()}
        if #available(iOS 18.0,*) {IncenseControl()}
        if #available(iOS 18.0,*) {WaterControl()}
        if #available(iOS 18.0,*) {HouseControl()}
    }
}
@available(iOS 18.0,*) struct TaskControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.task") {
            ControlWidgetButton(action:OpenViePN("agenda/task")) {Label("Thêm việc",systemImage:"checklist")}
        }.displayName("Thêm việc").description("Mở ViePN Plus ở phần thêm việc.")
    }
}
@available(iOS 18.0,*) struct EventControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.event") {
            ControlWidgetButton(action:OpenViePN("agenda/event")) {Label("Thêm lịch hẹn",systemImage:"calendar.badge.plus")}
        }.displayName("Thêm lịch hẹn").description("Mở ViePN Plus ở phần thêm lịch hẹn.")
    }
}
@available(iOS 18.0,*) struct LunarControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.lunar") {
            ControlWidgetButton(action:OpenViePN("today")) {Label("Âm lịch hôm nay",systemImage:"moon.stars.fill")}
        }.displayName("Âm lịch hôm nay").description("Xem ngày âm, giờ tốt và tiết khí.")
    }
}
@available(iOS 18.0,*) struct PetControl:ControlWidget {
    var body:some ControlWidgetConfiguration {
        StaticControlConfiguration(kind:"ViePN.control.pet") {
            ControlWidgetButton(action:OpenViePN("pet")) {Label("Thăm thú cưng",systemImage:"pawprint.fill")}
        }.displayName("Thăm thú cưng").description("Vào phòng chơi của bé.")
    }
}
