import SwiftUI
import ActivityKit
import AppIntents
import UserNotifications

struct LockTimerAttributes:ActivityAttributes {
    struct ContentState:Codable,Hashable {var clock:TimerClock}
    let preset:Int
    var plan:TimerPreset {TimerPreset.all.indices.contains(preset) ? TimerPreset.all[preset]:TimerPreset.all[0]}
}
/// Timers that live on the lock screen. iOS moves the numbers, so nothing runs in the background.
enum LockTimer {
    struct Off:LocalizedError {
        var errorDescription:String? {"Hãy bật Hoạt động trực tiếp cho ViePN Plus trong Cài đặt iOS."}
    }
    private static func note(_ id:String)->String {"timer-"+id}
    static func start(_ preset:Int) async throws {
        guard TimerPreset.all.indices.contains(preset) else{return}
        guard ActivityAuthorizationInfo().areActivitiesEnabled else{throw Off()}
        for old in Activity<LockTimerAttributes>.activities where old.attributes.preset==preset {await stop(old.id)}
        let now=Date()
        let clock=TimerClock(begin:now,end:now.addingTimeInterval(Double(TimerPreset.all[preset].minutes)*60))
        let live=try Activity.request(attributes:LockTimerAttributes(preset:preset),
                                      content:ActivityContent(state:LockTimerAttributes.ContentState(clock:clock),staleDate:clock.end),pushType:nil)
        await ring(live.id,live.attributes.plan,clock)
    }
    static func change(_ id:String,_ edit:(inout TimerClock)->Void) async {
        guard let live=Activity<LockTimerAttributes>.activities.first(where:{$0.id==id}) else{return}
        var clock=live.content.state.clock
        edit(&clock)
        await live.update(ActivityContent(state:LockTimerAttributes.ContentState(clock:clock),staleDate:clock.paused ? nil:clock.end))
        await ring(id,live.attributes.plan,clock)
    }
    static func stop(_ id:String) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:[note(id)])
        for live in Activity<LockTimerAttributes>.activities where live.id==id {await live.end(nil,dismissalPolicy:.immediate)}
    }
    /// Clears timers that ran out a while ago and were never dismissed.
    static func sweep() async {
        let limit=Date().addingTimeInterval(-900)
        for live in Activity<LockTimerAttributes>.activities where live.content.state.clock.over(limit) {await stop(live.id)}
    }
    private static func ring(_ id:String,_ plan:TimerPreset,_ clock:TimerClock) async {
        let center=UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers:[note(id)])
        let rest=clock.end.timeIntervalSinceNow
        guard !clock.paused,rest>1 else{return}
        let content=UNMutableNotificationContent()
        content.title=plan.title+" đã hết giờ"
        content.body=plan.finish
        content.sound = .default
        try? await center.add(UNNotificationRequest(identifier:note(id),content:content,trigger:UNTimeIntervalNotificationTrigger(timeInterval:rest,repeats:false)))
    }
}
struct StartLockTimer:LiveActivityIntent {
    static var title:LocalizedStringResource="Bắt đầu hẹn giờ ViePN"
    static var isDiscoverable=false
    @Parameter(title:"Mẫu") var preset:Int
    init() {}
    init(_ value:Int) {preset=value}
    func perform() async throws->some IntentResult {
        try await LockTimer.start(preset)
        return .result()
    }
}
struct SteerLockTimer:LiveActivityIntent {
    static var title:LocalizedStringResource="Chỉnh hẹn giờ ViePN"
    static var isDiscoverable=false
    @Parameter(title:"Mã") var key:String
    /// 0 pauses or goes on, 1 adds five minutes, 2 ends.
    @Parameter(title:"Thao tác") var action:Int
    init() {}
    init(_ id:String,_ value:Int) {key=id;action=value}
    func perform() async throws->some IntentResult {
        let now=Date()
        switch action {
        case 0:await LockTimer.change(key) {if $0.paused {$0.resume(now)} else {$0.pause(now)}}
        case 1:await LockTimer.change(key) {$0.add(5,now)}
        default:await LockTimer.stop(key)
        }
        return .result()
    }
}

/// The numbers of a timer: moving by themselves, standing still while paused, or a word at the end.
struct TimerDigits:View {
    let clock:TimerClock
    let over:Bool
    var align:TextAlignment = .trailing
    var body:some View {
        if over {Text("Xong")}
        else if clock.paused {Text(clock.leftText).monospacedDigit().opacity(0.75)}
        else {Text(timerInterval:clock.begin...max(clock.begin,clock.end),countsDown:true).monospacedDigit().multilineTextAlignment(align)}
    }
}
struct TimerButtons:View {
    let id:String
    let clock:TimerClock
    let over:Bool
    private func button(_ action:Int,_ title:String,_ icon:String,_ strong:Bool=false)->some View {
        Button(intent:SteerLockTimer(id,action)) {
            Label(title,systemImage:icon).font(.system(size:14,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth:.infinity).frame(height:36)
                .foregroundStyle(strong ? Color(red:0.03,green:0.15,blue:0.14):.white)
                .background(strong ? Sheen.gold:Color.white.opacity(0.16),in:Capsule())
        }.buttonStyle(.plain)
    }
    var body:some View {
        HStack(spacing:8) {
            if !over {button(0,clock.paused ? "Tiếp tục":"Tạm dừng",clock.paused ? "play.fill":"pause.fill",true)}
            button(1,"5 phút","plus")
            button(2,over ? "Đóng":"Dừng",over ? "xmark":"stop.fill",over)
        }
    }
}
struct LockTimerCard:View {
    let plan:TimerPreset
    let clock:TimerClock
    let id:String
    let over:Bool
    private var line:String {
        if over {return plan.finish}
        if clock.paused {return "Đang tạm dừng"}
        return "Xong lúc "+String(format:"%d:%02d",vn.component(.hour,from:clock.end),vn.component(.minute,from:clock.end))
    }
    var body:some View {
        VStack(spacing:12) {
            HStack(spacing:12) {
                Image(systemName:over ? "bell.badge.fill":plan.icon).font(.system(size:20,weight:.semibold)).foregroundStyle(Sheen.gold)
                    .frame(width:44,height:44).background(.white.opacity(0.13),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                VStack(alignment:.leading,spacing:2) {
                    Text(plan.title).font(.system(size:17,weight:.bold)).lineLimit(1)
                    Text(line).font(.system(size:13,weight:.medium)).opacity(0.8).lineLimit(2)
                }.frame(maxWidth:.infinity,alignment:.leading)
                TimerDigits(clock:clock,over:over).font(.system(size:29,weight:.bold,design:.rounded)).foregroundStyle(Sheen.gold)
                    .lineLimit(1).minimumScaleFactor(0.7).frame(width:over ? 74:clock.total<3600 ? 88:118,alignment:.trailing)
            }
            Group {
                if clock.paused {ProgressView(value:clock.share).progressViewStyle(.linear).tint(Sheen.gold.opacity(0.6))}
                else {LiveBar(begin:clock.begin,end:clock.end,over:over)}
            }.frame(height:7)
            TimerButtons(id:id,clock:clock,over:over)
        }.foregroundStyle(.white).padding(.horizontal,16).padding(.vertical,14)
    }
}
