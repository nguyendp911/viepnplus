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
    @State private var side=1.0
    @State private var hand=0.0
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
        side = -side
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
        default:return pet.message
        }
    }
    private func render(_ c:GraphicsContext,_ size:CGSize,_ date:Date) {
        let t=max(0,date.timeIntervalSince(reaction))
        let clock=moving ? date.timeIntervalSinceReferenceDate:1
        let cycle=clock.truncatingRemainder(dividingBy:7.5)
        let mid=Double(size.width)/2
        let travel=min(76,max(0,mid-70))
        let base="VieBuddy"+String(pet.kind*3)
        let blink="BuddyFace"+String(pet.kind*3)
        let wave="BuddyFace"+String(pet.kind*3+1)
        let jump="VieBuddy"+String(pet.kind*3+1)
        var frame=base
        var x=mid,y=97.0
        var ball:CGPoint?
        func icon(_ symbol:String,_ px:Double,_ py:Double,_ width:Double,_ color:Color,_ opacity:Double=1) {
            var layer=c
            layer.opacity=max(0,min(1,opacity))
            var mark=layer.resolve(Image(systemName:symbol))
            mark.shading = .color(color)
            layer.draw(mark,in:CGRect(x:px-width/2,y:py-width/2,width:width,height:width))
        }
        if pet.asleep {
            frame=pet.art
            for i in 0..<3 {
                let u=(clock/3+Double(i)/3).truncatingRemainder(dividingBy:1)
                icon("zzz",mid+33+u*35,66-52*u,16+u*7,.white,1-u)
            }
        } else if mode==2 && t<1.85 {
            let outbound=min(1,t/0.84)
            let returning=min(1,max(0,(t-0.84)/0.82))
            let bx=mid+side*travel*(outbound-returning)
            let by=130-54*outbound-248*outbound*(1-outbound)+returning*42
            let chase=max(0,min(1,(t-0.17)/0.67))
            let hop=(chase-returning)*0.5
            x+=side*travel*(chase-returning)
            y-=28*4*hop*(1-hop)
            frame=t<0.17 ? wave:(t<1.55 ? jump:blink)
            ball=CGPoint(x:bx,y:by)
        } else if mode==3 && t<2.05 {
            frame=t<1.65 ? "BuddyFace"+String(pet.kind*3+2):blink
            icon("sparkles",mid+61,45,19,wheat)
        } else if mode==1 && t<1.85 {
            frame=t<0.68 ? blink:(t<1.43 ? wave:base)
            x+=hand*max(0,1-t)
            if t>0.68 && t<1.43 {
                let u=(t-0.68)/0.75
                y-=12*4*u*(1-u)
            }
        } else if moving {
            if cycle<0.18 || (cycle>3.1 && cycle<3.28) {frame=blink}
            if cycle>5 && cycle<6.4 {
                frame=cycle<5.6 ? wave:jump
                let u=max(0,(cycle-5.6)/0.8)
                y-=22*4*u*(1-u)
            }
        }
        if !moving {x=mid;y=97}
        let shadow=CGRect(x:x-44,y:151,width:88,height:10)
        c.fill(Path(ellipseIn:shadow),with:.color(.black.opacity(0.2)))
        c.draw(Image(frame),in:CGRect(x:x-68,y:y-68,width:136,height:136))
        if let ball=ball {icon("tennisball.fill",moving ? ball.x:mid+58,moving ? ball.y:113,24,wheat)}
        if t<1.8 && (mode==1 || mode==3 || (mode==2 && t>0.84)) {
            for i in 0..<4 {
                let u=moving ? (t-Double(i)*0.14)/1.35 : 0.45
                if u>=0 && u<=1 {
                    let sign:Double=i%2==0 ? -1:1
                    icon("heart.fill",x+sign*(44+Double(i)*7),76-63*u,14+Double(i),.pink,1-u*u)
                }
            }
        }
    }
    var body:some View {
        VStack(spacing:4) {
            TimelineView(.animation(minimumInterval:1.0/30,paused:!moving)){ tick in
                VStack(spacing:4) {
                    Button {stroke()} label:{
                        Canvas { c,size in render(c,size,tick.date) }
                            .frame(height:166).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .simultaneousGesture(DragGesture(minimumDistance:12).onChanged{v in
                            let dx=v.translation.width
                            guard abs(dx)>abs(v.translation.height) else{return}
                            hand=min(42,max(-42,Double(dx)*0.4))
                            mode=1;reaction=Date()
                        }.onEnded{v in
                            if abs(v.translation.width)>abs(v.translation.height){stroke()}
                        })
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel("Vuốt ve "+pet.name)
                        .accessibilityIdentifier("pet.stroke")

                    Text(caption(tick.date.timeIntervalSince(reaction))).font(.headline).lineLimit(1).minimumScaleFactor(0.78)
                }
            }
            if !pet.asleep {
                HStack {
                    Text("Chạm hoặc vuốt ve").font(.caption)
                    Spacer()
                    Button {fetchBall()}label:{
                        Label(round==0 ? "Ném bóng":"Ném tiếp · \(round)",systemImage:"tennisball.fill")
                            .font(.subheadline.bold()).padding(.horizontal,10).frame(minHeight:36)
                            .background(.white.opacity(0.17),in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("pet.ball")
                }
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
            mode=0;hand=0
        }
    }
}
