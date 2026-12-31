import SwiftUI

/// Every moving decoration of the app, each with its own switch. The ones that draw without a break
/// on the page of today warmed the phone, so they start switched off.
enum LiveEffect:String,CaseIterable,Identifiable {
    case leaves,bloom,arrows,air
    case scenery,petals,glow,companion,fireflies,spin
    var id:String {rawValue}
    var key:String {"fx."+rawValue}
    static let light:[LiveEffect]=[.leaves,.bloom,.arrows,.air]
    static let heavy:[LiveEffect]=[.scenery,.petals,.glow,.companion,.fireflies,.spin]
    var standard:Bool {
        // The album kept its own choice before this page existed.
        if self == .bloom {return UserDefaults.standard.object(forKey:"albumBranchEffect") as? Int != 0}
        return Self.light.contains(self)
    }
    var title:String {
        switch self {
        case .leaves:return "Lá rơi ở cây kỷ niệm"
        case .bloom:return "Hoa nở trong Album"
        case .arrows:return "Mưa ánh sáng khi xong việc"
        case .air:return "Mưa, tuyết, cánh hoa quanh nhà"
        case .scenery:return "Phong cảnh và thời tiết"
        case .petals:return "Cánh hoa bay trên tranh"
        case .glow:return "Lửa Tết và viền giờ tốt"
        case .companion:return "Thú cưng bước đi"
        case .fireflies:return "Đom đóm trên dây hoa"
        case .spin:return "Cây 3D tự xoay"
        }
    }
    var note:String {
        switch self {
        case .leaves:return "Vài chiếc lá rơi khi cây đang trên màn hình"
        case .bloom:return "Nở một lần khi cuộn tới, chạm cây để rung lá"
        case .arrows:return "Hai giây sau khi đánh dấu xong"
        case .air:return "Trong Ngôi nhà ký ức"
        case .scenery:return "Tranh trong thẻ Trời và trăng ở Hôm nay"
        case .petals:return "Khi tờ lịch Hôm nay đang hiện tranh"
        case .glow:return "Tờ lịch, thẻ Tết và thẻ Giờ tốt ở Hôm nay"
        case .companion:return "Hình nhỏ ở lối tắt Thú cưng"
        case .fireflies:return "Dọc theo dòng thời gian của Album"
        case .spin:return "Ngay khi mở cây kỷ niệm 3D"
        }
    }
}

/// True when the effect is on, motion is on for the whole app, and the iPhone does not ask for less motion.
@propertyWrapper struct EffectOn:DynamicProperty {
    @AppStorage private var on:Bool
    @AppStorage("motion") private var all=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    init(_ effect:LiveEffect) {_on=AppStorage(wrappedValue:effect.standard,effect.key)}
    var wrappedValue:Bool {on && all && !reduce}
}

struct EffectToggle:View {
    let effect:LiveEffect
    private let brief:Bool
    @AppStorage private var on:Bool
    init(_ effect:LiveEffect,brief:Bool=false) {
        self.effect=effect;self.brief=brief
        _on=AppStorage(wrappedValue:effect.standard,effect.key)
    }
    var body:some View {
        Toggle(isOn:$on) {
            if brief {Text(effect.title)}
            else {
                VStack(alignment:.leading,spacing:3) {
                    Text(effect.title)
                    Text(effect.note).font(.footnote).foregroundStyle(Porcelain.quiet)
                }
            }
        }.accessibilityIdentifier(effect.key)
    }
}

struct EffectSettings:View {
    @AppStorage("motion") private var motion=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    private func setAll(_ choose:(LiveEffect)->Bool?) {
        for effect in LiveEffect.allCases {
            if let value=choose(effect) {UserDefaults.standard.set(value,forKey:effect.key)}
            else {UserDefaults.standard.removeObject(forKey:effect.key)}
        }
    }
    var body:some View {
        SlabForm {
            Section {
                Toggle("Hiệu ứng chuyển động",isOn:$motion).accessibilityIdentifier("fx.all")
                PowerToggle()
            } footer:{Text(reduce ? "iPhone đang bật Giảm chuyển động, nên mọi hiệu ứng đứng yên.":"Tắt công tắc đầu thì mọi hiệu ứng bên dưới cũng dừng.")}
            Section {
                ForEach(LiveEffect.light){EffectToggle($0)}
            } header:{PartTitle("Nhẹ")}.disabled(!motion)
            Section {
                ForEach(LiveEffect.heavy){EffectToggle($0)}
            } header:{PartTitle("Tốn pin hơn")} footer:{Text("Các hiệu ứng này chạy suốt lúc mở trang và có thể làm máy ấm lên. Nên bật từng cái để thử.")}
            .disabled(!motion)
            Section {
                Button("Tắt hết"){setAll{_ in false}}.accessibilityIdentifier("fx.none")
                Button("Về mặc định"){setAll{_ in nil}}.accessibilityIdentifier("fx.reset")
            } footer:{Text("Chuyển động của widget khóa nằm trong phần sửa widget. Hào quang của thú cưng chọn ở trang Thú cưng.")}
        }.paper().navigationTitle("Hiệu ứng")
    }
}

extension View {
    /// Follows whether the view is on the screen, so that a scrolled away effect stops drawing.
    func seen(_ flag:Binding<Bool>)->some View {
        background {
            GeometryReader {g in
                let on=UIScreen.main.bounds.intersects(g.frame(in:.global))
                Color.clear.onChange(of:on,initial:true){_,value in flag.wrappedValue=value}
            }
        }
    }
}
