import SwiftUI

struct BuddyStage:View {
    let pet:ViePet
    let play:()->Void
    let greet:()->Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scene
    @State private var visible=false
    @State private var reaction=Date.distantPast
    @State private var mode=0
    @State private var target=CGPoint.zero
    @State private var round=0
    @State private var feedback=0
    @AppStorage("pet.trick") private var trick=0
    @AppStorage("atelier.costume") private var outfit=0
    @AppStorage(AuraLook.key) private var aura=AuraLook.initial
    @AppStorage(AuraLook.trialKey) private var trial=false
    private var rank:Int {AuraLook.rank(pet.points)}
    private func respond(_ action:Int) {
        reaction=Date()
        mode=action
        feedback+=1
        if pet.asleep {Feel.tick()} else {Feel.pet(pet.kind,action)}
    }
    private func stroke() {
        respond(1)
        if !pet.asleep {greet()}
    }
    private func fetchBall() {
        guard !pet.asleep else{return}
        round+=1
        respond(2)
        play()
    }
    private func caption(_ t:Double)->String {
        if pet.asleep {return "Đang ngủ ngon"}
        guard t<max(2.1,PawMotion.length(mode)) else{return pet.message}
        switch mode {
        case 7:return ["Nhột quá đi!","Gãi nữa đi, gâu!","Bụng mình mềm lắm!"][pet.kind]
        case 8:return "Hắt xì!"
        case 9:return "Ơ, ai chạm đuôi mình đó?"
        case 10:return "Bắt tay nào!"
        case 1:return ["Meo meo, thích quá!","Gâu gâu, vuốt nữa đi!","Êm quá, cảm ơn bạn!"][pet.kind]
        case 2:return t<0.84 ? "Để mình bắt bóng!" : "Bắt được rồi!"
        case 3:return "Măm măm, ngon quá!"
        case 4:return "Mình tới đây!"
        case 5:return "Nhảy cao nào!"
        case 6:return ["Xoay một vòng nào!","Vẫy chân chào bạn!","Bật nhảy hai lần!"][pet.kind]
        default:return pet.message
        }
    }
    /// Every part of the body answers in its own way. Parts are numbered as in PawPose.touch.
    private func feel(_ part:Int,_ spot:CGPoint) {
        guard !pet.asleep else{return}
        switch part {
        case 0:target=spot;respond(4)
        case 2:respond(7);greet()
        case 3:respond(8)
        case 6:respond(9)
        case 8,9:respond(10)
        default:stroke()
        }
    }
    var body:some View {
        VStack(spacing:6) {
            ZStack(alignment:.topTrailing) {
                PetPlayground(kind:pet.kind,sleep:pet.asleep,active:visible && scene == .active,still:reduced,serial:feedback,command:mode,target:target){part,spot,_ in feel(part,spot)}
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .id("\(outfit)-\(trick)-\(rank)-\(aura)-\(trial)")
                if !pet.asleep && !reduced {
                    Button {respond(6)}label:{
                        Label("Biểu diễn",systemImage:"sparkles").font(.caption.bold()).foregroundStyle(wheat)
                            .padding(.horizontal,11).padding(.vertical,7)
                            .surface(.black.opacity(0.29),glass:nil,in:Capsule()).frame(minHeight:44)
                    }.buttonStyle(.plain).accessibilityIdentifier("pet.perform")
                }
            }.frame(height:300).clipShape(RoundedRectangle(cornerRadius:17))
            TimelineView(.periodic(from:.now,by:0.5)){tick in
                Text(caption(tick.date.timeIntervalSince(reaction))).font(.headline).lineLimit(1).minimumScaleFactor(0.78)
            }
            if !pet.asleep {
                HStack(spacing:6) {
                    Button("Vuốt ve"){stroke()}.accessibilityIdentifier("pet.stroke")
                    Button("Nhảy"){respond(5)}.accessibilityIdentifier("pet.jump")
                    Button(round==0 ? "Ném bóng":"Ném tiếp · \(round)"){fetchBall()}.accessibilityIdentifier("pet.ball")
                }.buttonStyle(StagePill()).font(.subheadline.bold())
                Text(reduced ? "Đang bật Giảm chuyển động":"Vuốt đầu, gãi bụng, chạm mũi, đuôi, bàn chân · Kéo nền để xoay").font(.caption).lineLimit(1).minimumScaleFactor(0.75)
            }
        }
        .onAppear{visible=true}
        .onDisappear{visible=false}
        .onChange(of:pet.last[3]){_,v in if v != nil && ![1,7].contains(mode) {respond(1)}}
        .onChange(of:pet.last[0]){_,v in if v != nil {respond(3)}}
        .onChange(of:pet.last[1]){_,v in if v != nil && mode != 2 {respond(2)}}
        .task(id:feedback){
            guard feedback>0 else{return}
            do {try await Task.sleep(for:.seconds(PawMotion.length(mode)+0.15))} catch{return}
            mode=0
        }
    }
}

struct TodayCompanion:View {
    let animated:Bool
    @Environment(\.scenePhase) private var phase
    @State private var pet=PetHome.read(PetHome.selected)
    @State private var visible=false
    private var run:Bool {animated && phase == .active && visible}
    var body:some View {
        TimelineView(.animation(minimumInterval:0.10,paused:!run || pet.asleep)){tick in
            let index=Int(tick.date.timeIntervalSinceReferenceDate*10)%24
            let frame=index<20 ? index%10:0
            let name=run && !pet.asleep ? "PawStep\(pet.kind)_\(frame)":pet.lockAsset
            Image(name).renderingMode(.original).resizable().scaledToFit()
                .frame(width:40,height:40).accessibilityHidden(true)
        }
        .onAppear {visible=true;refresh()}
        .onDisappear{visible=false}
        .onChange(of:phase){_,state in if state == .active {refresh()}}
        .onReceive(NotificationCenter.default.publisher(for:UserDefaults.didChangeNotification)){_ in
            if visible {
                let fresh=PetHome.read(PetHome.selected)
                if fresh.kind != pet.kind || fresh.nap != pet.nap {refresh()}
            }
        }
        .task(id:pet.nap){
            guard let end=pet.nap else{return}
            do{try await Task.sleep(for:.seconds(max(0,end.timeIntervalSinceNow)))}catch{return}
            refresh()
        }
    }
    private func refresh(){pet=PetHome.read(PetHome.selected).at(Date())}
}


private struct StagePill:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(pine)
            .padding(.horizontal,14).frame(minHeight:40)
            .background(wheat.opacity(configuration.isPressed ? 0.75:1),in:Capsule())
            .frame(minHeight:44).contentShape(Rectangle())
    }
}
