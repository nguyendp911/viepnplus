import SwiftUI
import UIKit
import ActivityKit
import WidgetKit
import AppIntents

struct PetWalk:ActivityAttributes {
    struct ContentState:Codable,Hashable {
        var pet:ViePet
    }
    let start:Date
    let end:Date
}

enum PetHome {
    static let group="group.vn.nguyendp911.viepnplus"
    static let widget="ViePetWidget"
    static let shared:UserDefaults? = {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) != nil else{return nil}
        return UserDefaults(suiteName:group)
    }()
    static func nextRefresh(_ p:ViePet,end:Date)->Date {
        let now=Date()
        let times=p.last.values.map{$0.addingTimeInterval(1800)}.filter{$0>now}
        return min(end,times.min() ?? end)
    }
    static var store:UserDefaults {shared ?? .standard}
    static var selected:Int {
        let n=store.integer(forKey:"pet.selected")
        return ViePet.species.indices.contains(n) ? n:0
    }
    static func read(_ kind:Int)->ViePet {
        guard ViePet.species.indices.contains(kind) else{return ViePet(kind:0)}
        if let bytes=store.data(forKey:"pet.v1.\(kind)"),let pet=try? JSONDecoder().decode(ViePet.self,from:bytes),pet.kind==kind {return pet}
        return ViePet(kind:kind)
    }
    @MainActor static func persist(_ pet:ViePet,select:Bool=false) {
        let db=store
        if select {db.set(pet.kind,forKey:"pet.selected")}
        if let data=try? JSONEncoder().encode(pet) {db.set(data,forKey:"pet.v1.\(pet.kind)")}
    }
    @MainActor static func save(_ pet:ViePet,select:Bool=false) async {
        persist(pet,select:select)
        WidgetCenter.shared.reloadTimelines(ofKind:widget)
        WidgetCenter.shared.reloadTimelines(ofKind:AtelierKind.pet.key)
        AtelierStore.edit([.reward]){data in
            let total=ViePet.species.indices.map{read($0).points}.reduce(0,+)
            data.rewards.points=max(data.rewards.points,total)
        }
        for live in Activity<PetWalk>.activities where live.attributes.end>Date() {
            let current=read(selected)
            let stale=nextRefresh(current,end:live.attributes.end)
            await live.update(ActivityContent(state:PetWalk.ContentState(pet:current),staleDate:stale))
        }
    }
    @MainActor static func apply(_ action:Int,kind:Int) async {
        guard selected==kind else{return}
        var p=read(kind)
        let changed=action==5 ? p.leap(Date()):(action==3 ? p.stroke(Date()):p.care(action,Date()))
        if changed {await save(p)}
    }
}

struct PetCareIntent:LiveActivityIntent {
    static var title:LocalizedStringResource="Chăm thú cưng ViePN"
    static var openAppWhenRun=false
    @Parameter(title:"Thao tác") var action:Int
    @Parameter(title:"Thú cưng") var kind:Int
    init(){}
    init(_ i:Int,_ pet:Int){action=i;kind=pet}
    func perform() async throws -> some IntentResult {
        await PetHome.apply(action,kind:kind)
        return .result()
    }
}

struct PetPortrait:View {
    let pet:ViePet
    let side:CGFloat
    var body:some View {
        Image(pet.lockAsset).renderingMode(.original).resizable().scaledToFit().frame(width:side,height:side)
            .id(pet.lockAsset+"-\(pet.points)")
            .transition(.scale(scale:0.65).combined(with:.opacity))
            .animation(.spring(duration:0.45),value:pet)
            .accessibilityLabel(pet.name)
    }
}

struct PetHello:View {
    let pet:ViePet
    let side:CGFloat
    var body:some View {
        Button(intent:PetCareIntent(3,pet.kind)) {
            PawSeconds(pet:pet,side:side,now:pet.touched,end:pet.touched.addingTimeInterval(21600)).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(pet.asleep).accessibilityLabel("Vuốt ve "+pet.name)
    }
}
struct PetControls:View {
    let pet:ViePet
    let now:Date
    var body:some View {
        HStack(spacing:6) {
            ForEach(0..<3,id:\.self){i in
                Button(intent:PetCareIntent(i,pet.kind)){
                    Image(systemName:ViePet.icons[i]).font(.body.bold()).frame(width:32,height:32)
                        .background(.primary.opacity(0.12),in:Circle())
                }.buttonStyle(.plain).disabled(!pet.allowed(i,now))
                .accessibilityLabel(ViePet.verbs[i])
            }
        }
    }
}


/// A clock face for the last seconds digit. The system supplies the timer
/// text, so no app timer, background loop, push or repeated activity writes.
struct PawSeconds:View {
    let pet:ViePet
    let side:CGFloat
    let now:Date
    let end:Date
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isLuminanceReduced) private var dim
    var body:some View {
        let face="ViePaw"+String(pet.kind)
        let stamp=pet.last.values.max()?.timeIntervalSinceReferenceDate ?? 0
        let pose="\(pet.kind)-\(pet.asleep)-\(stamp)"
        Group {
            if !dim && !reduced && !pet.asleep && end>now && UIFont(name:face,size:side) != nil {
                Text(timerInterval:now...max(now,end),countsDown:true,showsHours:false)
                    .font(.custom(face,fixedSize:side))
                    .environment(\.locale,Locale(identifier:"en_US_POSIX"))
                    .environment(\.layoutDirection,.leftToRight)
                    .lineLimit(1).multilineTextAlignment(.trailing)
                    .frame(width:side*9,height:side,alignment:.trailing)
                    .frame(width:side,height:side,alignment:.trailing)
                    .clipped()
            } else {
                PetPortrait(pet:pet,side:side)
            }
        }
        .id(pose)
        .transition(.asymmetric(insertion:.scale(scale:0.54,anchor:.bottom).combined(with:.opacity),removal:.opacity))
        .animation(dim || reduced ? nil:.spring(duration:0.65,bounce:0.42),value:pose)
        .accessibilityElement(children:.ignore).accessibilityLabel(pet.name)
    }
}

struct PetStrip:View {
    let pet:ViePet
    let now:Date
    let end:Date
    static let background=Color(red:0.03,green:0.21,blue:0.20)
    var body:some View {
        HStack(spacing:10){
            PawSeconds(pet:pet,side:62,now:now,end:end)
                .background(Circle().fill(.mint.opacity(0.12))).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:3){
                Text(pet.name).font(.headline)
                Text(pet.reply).font(.subheadline).foregroundStyle(.white.opacity(0.83))
            }.lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength:0)
            Text(timerInterval:now...max(now,end),countsDown:true)
                .font(.subheadline.monospacedDigit().weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.75).frame(width:68)
                .multilineTextAlignment(.trailing).foregroundStyle(.mint)
        }.padding(.vertical,6).padding(.leading,9).padding(.trailing,16)
            .foregroundStyle(.white).accessibilityElement(children:.combine)
    }
}
