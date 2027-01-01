import Foundation
import AppIntents
import WidgetKit

/// Counts and family days shown on the lock screen. Without a common App Group the widget keeps its own copy.
enum LockStore {
    static let widget="VieLockPro"
    private static func refresh() {
        for kind in [widget,"ViePNLife.water","ViePNLife.habit","ViePNLife.family"] {WidgetCenter.shared.reloadTimelines(ofKind:kind)}
    }
    static let countsKey="lock.counts.v1"
    static let goalKey="lock.water.goal"
    private static let momentsKey="lock.moments.v1"
    static var counts:LockCounts {
        guard let raw=PetHome.store.data(forKey:countsKey) else{return LockCounts()}
        return (try? JSONDecoder().decode(LockCounts.self,from:raw)) ?? LockCounts()
    }
    static func edit(_ change:(inout LockCounts)->Void) {
        var value=counts
        change(&value)
        if let raw=try? JSONEncoder().encode(value) {PetHome.store.set(raw,forKey:countsKey)}
        refresh()
    }
    static var goal:Int {
        let n=PetHome.store.integer(forKey:goalKey)
        return (4...16).contains(n) ? n:8
    }
    static func setGoal(_ n:Int) {
        PetHome.store.set(n,forKey:goalKey)
        refresh()
    }
    /// Nil until the app has written once into a group both sides can read.
    static var moments:[LockMoment]? {
        guard let raw=PetHome.shared?.data(forKey:momentsKey) else{return nil}
        return try? JSONDecoder().decode([LockMoment].self,from:raw)
    }
    static func publish(_ events:[Reminder],names:Bool) {
        let list=LockMoment.make(events,from:.today,names:names){[4,6].contains($0.mode) ? $0.badge:9}
        guard list != moments,let raw=try? JSONEncoder().encode(list) else{return}
        PetHome.shared?.set(raw,forKey:momentsKey)
        refresh()
    }
}
struct DrinkWater:AppIntent {
    static var title:LocalizedStringResource="Uống một ly nước"
    static var description=IntentDescription("Thêm một ly vào bộ đếm nước hôm nay.")
    init() {}
    func perform() async throws->some IntentResult {
        LockStore.edit{$0.drink(1,on:Day.today.id)}
        return .result()
    }
}
struct TickHabit:AppIntent {
    static var title:LocalizedStringResource="Đánh dấu thói quen"
    static var isDiscoverable=false
    @Parameter(title:"Tên thói quen") var name:String
    init() {}
    init(_ value:String) {name=value}
    func perform() async throws->some IntentResult {
        LockStore.edit{$0.tick(name,on:Day.today.id)}
        return .result()
    }
}
