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
    private var moving:Bool {visible && !reduced && scene == .active}
    private func respond(_ action:Int) {
        reaction=Date()
        mode=action
        feedback+=1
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
        guard t<2.1 else{return pet.message}
        switch mode {
        case 1:return ["Meo meo, thích quá!","Gâu gâu, vuốt nữa đi!","Êm quá, cảm ơn bạn!"][pet.kind]
        case 2:return t<0.84 ? "Để mình bắt bóng!" : "Bắt được rồi!"
        case 3:return "Măm măm, ngon quá!"
        case 4:return "Mình tới đây!"
        case 5:return "Nhảy cao nào!"
        default:return pet.message
        }
    }
    private func run(_ point:CGPoint,_ size:CGSize) {
        guard !pet.asleep else{return}
        target=CGPoint(x:(2*point.x/max(size.width,1)-1)*1.5,y:(point.y/max(size.height,1)-0.72)*2)
        respond(4)
    }
    var body:some View {
        VStack(spacing:6) {
            GeometryReader { g in
                PetPlayground(kind:pet.kind,sleep:pet.asleep,active:visible && scene == .active,still:reduced,serial:feedback,command:mode,target:target)
                    .allowsHitTesting(false)
                    .overlay {
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { position in
                                if abs(position.x-g.size.width/2)<52 && position.y<g.size.height*0.75 {stroke()}
                                else {run(position,g.size)}
                            }
                            .simultaneousGesture(DragGesture(minimumDistance:14).onEnded{v in
                                if abs(v.translation.width)>abs(v.translation.height) {stroke()}
                            })
                    }
            }.frame(height:222).clipShape(RoundedRectangle(cornerRadius:17))
            TimelineView(.periodic(from:.now,by:0.5)){tick in
                Text(caption(tick.date.timeIntervalSince(reaction))).font(.headline).lineLimit(1).minimumScaleFactor(0.78)
            }
            if !pet.asleep {
                HStack(spacing:6) {
                    Button("Vuốt ve"){stroke()}.accessibilityIdentifier("pet.stroke")
                    Button("Nhảy"){respond(5)}.accessibilityIdentifier("pet.jump")
                    Button(round==0 ? "Ném bóng":"Ném tiếp · \(round)"){fetchBall()}.accessibilityIdentifier("pet.ball")
                }.buttonStyle(.bordered).tint(.white).font(.subheadline.bold())
                Text(reduced ? "Đang bật Giảm chuyển động":"Chạm hai bên sân để gọi bé chạy tới").font(.caption)
            }
        }
        .sensoryFeedback(.selection,trigger:feedback)
        .onAppear{visible=true}
        .onDisappear{visible=false}
        .onChange(of:pet.last[3]){_,v in if v != nil && mode != 1 {respond(1)}}
        .onChange(of:pet.last[0]){_,v in if v != nil {respond(3)}}
        .onChange(of:pet.last[1]){_,v in if v != nil && mode != 2 {respond(2)}}
        .task(id:feedback){
            guard feedback>0 else{return}
            do {try await Task.sleep(for:.seconds(2.15))} catch{return}
            mode=0
        }
    }
}
