import SwiftUI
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
        for live in Activity<PetWalk>.activities where live.attributes.end>Date() {
            let current=read(selected)
            let stale=nextRefresh(current,end:live.attributes.end)
            await live.update(ActivityContent(state:PetWalk.ContentState(pet:current),staleDate:stale))
        }
    }
    @MainActor static func apply(_ action:Int,kind:Int) async {
        guard selected==kind else{return}
        var p=read(kind)
        let changed=action==3 ? p.stroke(Date()):p.care(action,Date())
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
            PetPortrait(pet:pet,side:side).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(pet.asleep).accessibilityLabel("Vuốt ve "+pet.name)
    }
}
struct PetControls:View {
    let pet:ViePet
    let now:Date
    var live=false
    var body:some View {
        HStack(spacing:7) {
            ForEach(0..<3,id:\.self){i in
                Button(intent:PetCareIntent(i,pet.kind)){
                    Image(systemName:ViePet.icons[i]).font(.body.bold()).frame(width:32,height:32)
                        .background(.primary.opacity(0.12),in:Circle())
                }.buttonStyle(.plain).disabled(!live && !pet.allowed(i,now))
                .accessibilityLabel(ViePet.verbs[i])
            }
        }
    }
}


struct PetStrip:View {
    let pet:ViePet
    let now:Date
    let end:Date
    static let background=Color(red:0.03,green:0.21,blue:0.20)
    var body:some View {
        HStack(spacing:12){
            ZStack {
                Circle().fill(RadialGradient(colors:[.mint.opacity(0.42),.mint.opacity(0.03)],center:.center,startRadius:4,endRadius:49))
                Ellipse().fill(.black.opacity(0.25)).frame(width:53,height:9).offset(y:36)
                PetHello(pet:pet,side:94).offset(y:pet.lockAsset.hasSuffix("_5") ? -7:-2)
            }.frame(width:94,height:94)
            VStack(alignment:.leading,spacing:4){
                HStack {
                    Text(pet.name).font(.headline)
                    Spacer(minLength:0)
                    Text(timerInterval:now...max(now,end),countsDown:true).monospacedDigit().font(.caption.bold())
                        .frame(width:64).multilineTextAlignment(.trailing).foregroundStyle(.mint)
                }
                Text("Cấp \(pet.level) · "+pet.reply).font(.caption)
                PetControls(pet:pet,now:now,live:true).padding(.top,3)
            }.lineLimit(1).minimumScaleFactor(0.7)
        }.padding(12).foregroundStyle(.white)
    }
}
