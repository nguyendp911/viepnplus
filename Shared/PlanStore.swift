import Foundation
import AppIntents
import WidgetKit

enum PlanStore {
    static let widget="ViePlan"
    static func refresh() {
        for kind in [widget,"ViePNLife.tasks",LockStore.widget] {WidgetCenter.shared.reloadTimelines(ofKind:kind)}
    }
    private static let boardKey="plan.board.v1"
    private static let tapKey="plan.taps.v1"
    /// Nil when the app and the widget were signed without a common group, or the app has not been opened yet.
    static func read()->PlanBoard? {
        guard let raw=PetHome.shared?.data(forKey:boardKey) else{return nil}
        return try? JSONDecoder().decode(PlanBoard.self,from:raw)
    }
    static func write(_ board:PlanBoard) {
        guard let raw=try? JSONEncoder().encode(board) else{return}
        PetHome.shared?.set(raw,forKey:boardKey)
    }
    static var taps:[String:Bool] {
        get {PetHome.shared?.dictionary(forKey:tapKey) as? [String:Bool] ?? [:]}
        set {
            if newValue.isEmpty {PetHome.shared?.removeObject(forKey:tapKey)}
            else {PetHome.shared?.set(newValue,forKey:tapKey)}
        }
    }
    static func publish(_ events:[Reminder],names:Bool) {
        let board=PlanBoard.make(events,from:.today,names:names)
        guard board != read() else{return}
        write(board)
        refresh()
    }
}
struct TickPlan:AppIntent {
    static var title:LocalizedStringResource="Đánh dấu việc trên widget"
    static var isDiscoverable=false
    @Parameter(title:"Mã việc") var key:String
    init() {}
    init(_ value:String) {key=value}
    func perform() async throws->some IntentResult {
        if var board=PlanStore.read(),let done=board.flip(key) {
            var taps=PlanStore.taps
            taps[key]=done
            PlanStore.taps=taps
            PlanStore.write(board)
        }
        PlanStore.refresh()
        return .result()
    }
}

/// Opens one page of the app from a lock screen or Control Center button.
struct OpenViePN:AppIntent {
    static var title:LocalizedStringResource="Mở ViePN Plus"
    static var isDiscoverable=false
    static var openAppWhenRun=true
    static let key="door.v1"
    static let knock=Notification.Name("vn.nguyendp911.viepnplus.door")
    @Parameter(title:"Trang") var page:String
    init() {}
    init(_ value:String) {page=value}
    @MainActor func perform() async throws->some IntentResult {
        PetHome.store.set(page,forKey:Self.key)
        NotificationCenter.default.post(name:Self.knock,object:nil)
        return .result()
    }
    @MainActor static func take()->URL? {
        guard let page=PetHome.store.string(forKey:key) else{return nil}
        PetHome.store.removeObject(forKey:key)
        return URL(string:"viepn://"+page)
    }
}
