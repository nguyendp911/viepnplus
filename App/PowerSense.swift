import SwiftUI

/// Tells the moving scenes when to calm down: Low Power Mode, a hot phone, or a battery under 20%.
@MainActor final class PowerSense:ObservableObject {
    static let shared=PowerSense()
    static let key="power.saver"
    @Published private(set) var strained=false
    private var watchers=[NSObjectProtocol]()
    private init() {
        UIDevice.current.isBatteryMonitoringEnabled=true
        let names:[Notification.Name]=[.NSProcessInfoPowerStateDidChange,ProcessInfo.thermalStateDidChangeNotification,
            UIDevice.batteryLevelDidChangeNotification,UIDevice.batteryStateDidChangeNotification]
        watchers=names.map{name in
            NotificationCenter.default.addObserver(forName:name,object:nil,queue:.main){[weak self] _ in
                Task {@MainActor in self?.check()}
            }
        }
        check()
    }
    func check() {
        let info=ProcessInfo.processInfo,phone=UIDevice.current
        let low=phone.batteryState == .unplugged && phone.batteryLevel>=0 && phone.batteryLevel<0.20
        let hot=info.thermalState != .nominal
        let value=info.isLowPowerModeEnabled || low || hot
        if value != strained {strained=value}
    }
    /// Nil or true means on: saving is the default.
    var saving:Bool {strained && (UserDefaults.standard.object(forKey:Self.key) as? Bool ?? true)}
    /// Never above 30 pictures a second: twice as many look hardly better and warm the phone.
    func rate(_ normal:Int)->Int {saving ? max(10,min(30,normal)*2/3):min(30,normal)}
}
struct PowerToggle:View {
    @AppStorage(PowerSense.key) private var on=true
    @ObservedObject private var power=PowerSense.shared
    var body:some View {
        Toggle(isOn:$on) {
            VStack(alignment:.leading,spacing:3) {
                Text("Giảm hiệu ứng khi pin yếu")
                Text(power.strained && on ? "Đang giảm: máy bật Nguồn điện thấp, pin dưới 20% hoặc đang ấm lên.":"Tự làm khi pin dưới 20%, máy ấm lên hoặc bật Nguồn điện thấp.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
        }
    }
}
