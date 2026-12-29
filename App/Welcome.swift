import SceneKit
import SwiftUI

/// Shows the welcome once. The personal page can bring it back.
struct WelcomeGate:View {
    static let key="welcome.v1"
    @AppStorage(WelcomeGate.key) private var seen=false
    @AppStorage("motion") private var motion=true
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var wanted:Bool {
        #if targetEnvironment(simulator)
        // The automatic pictures and taps open one page each and must not meet the welcome.
        if ProcessInfo.processInfo.environment["PREVIEW_TAB"] != nil && ProcessInfo.processInfo.environment["WELCOME"]==nil {return false}
        #endif
        return !seen
    }
    var body:some View {
        ZStack {
            if wanted {Welcome{seen=true}.transition(.opacity.combined(with:.scale(scale:1.06)))}
        }.animation(motion && !reduced ? .easeInOut(duration:0.55):nil,value:seen)
    }
}

/// Drives the three companions and the camera of the welcome.
@MainActor final class WelcomeDriver:NSObject,UIGestureRecognizerDelegate {
    let crowd=PetCrowd([0,1,2],awake:true)
    let view=SCNView(frame:.zero)
    var choose:((Int)->Void)?
    var page=0,chosen=0
    private let camera=SCNNode()
    private var link:CADisplayLink?
    private var last=0.0
    private var spread=3.4,target=SCNVector3(0,1.3,0),pace=0.0
    override init() {
        super.init()
        let scene=SCNScene()
        scene.rootNode.addChildNode(crowd.stage)
        PalLook.surround(scene,0.72)
        camera.camera=SCNCamera()
        camera.camera?.fieldOfView=26
        camera.camera?.projectionDirection = .vertical
        camera.camera?.zNear=1;camera.camera?.zFar=60
        scene.rootNode.addChildNode(camera)
        view.scene=scene
        view.pointOfView=camera
        view.backgroundColor = .clear
        view.isOpaque=false
        #if targetEnvironment(simulator)
        view.antialiasingMode = .multisampling2X
        #else
        view.antialiasingMode = .multisampling4X
        #endif
        view.addGestureRecognizer(UITapGestureRecognizer(target:self,action:#selector(tap(_:))))
        aim(1)
    }
    func run(_ on:Bool,still:Bool) {
        crowd.still=still
        if !on {link?.invalidate();link=nil;return}
        guard link==nil else{return}
        last=0
        let timer=CADisplayLink(target:self,selector:#selector(frame(_:)))
        #if targetEnvironment(simulator)
        timer.preferredFramesPerSecond=15
        #else
        let rate=Float(PowerSense.shared.rate(60))
        timer.preferredFrameRateRange=CAFrameRateRange(minimum:rate/2,maximum:rate,preferred:rate)
        #endif
        timer.add(to:.main,forMode:.common)
        link=timer
    }
    /// The companion that is picked steps up to the glass, the others wait behind it.
    func show(_ page:Int,_ chosen:Int) {
        let changed=page != self.page || chosen != self.chosen
        self.page=page;self.chosen=chosen
        for (i,m) in crowd.members.enumerated() {
            let x=(Double(i)-1)*PetCrowd.gap
            switch page {
            case 2:
                // One friend on each side, whoever is picked.
                let others=[0,1,2].filter{$0 != chosen}
                let side:Float=others.first==i ? -1.95:1.95
                m.spot=i==chosen ? SCNVector3(0,0,1.6):SCNVector3(side,0,-1.5)
            case 3:
                let side:Float=i<chosen ? -6.5:6.5
                m.spot=i==chosen ? SCNVector3(0,0,1.0):SCNVector3(side,0,-2)
            default:m.spot=SCNVector3(Float(x),0,i==1 ? 0.45:0)
            }
            m.motion.radius=page==3 && i==chosen ? 0.9:0.40
        }
        if changed && page>=2 {crowd.command(page==2 ? 5:6,chosen)}
    }
    private func aim(_ k:Double) {
        let widths:[Double]=[6.5,6.5,5.6,3.6],heights:[Float]=[1.35,1.35,1.45,1.6]
        let n=min(3,max(0,page)),wide=widths[n]
        let middle=SCNVector3(0,heights[n],page==2 ? 0.8:0.3)
        spread+=(wide-spread)*k
        target=PetCrowd.between(target,middle,Float(k))
        let shape=view.bounds.height>0 ? Double(view.bounds.width/view.bounds.height):1
        // The width has to hold everybody, the height has to hold the ears.
        let half:Double=max(spread/2/shape,1.95)
        let far:Double=half/tan(13*Double.pi/180)
        let sway:Double=crowd.still ? 0:0.05*sin(pace*0.42)
        let flat:Double=far*cos(0.12),rise:Double=far*sin(0.12)
        camera.position=SCNVector3(target.x+Float(flat*sin(sway)),target.y+Float(rise),target.z+Float(flat*cos(sway)))
        camera.look(at:target)
    }
    @objc private func frame(_ timer:CADisplayLink) {
        guard view.window != nil,view.bounds.height>0 else{last=0;return}
        let dt=last==0 ? 1/60.0:min(0.085,timer.timestamp-last)
        let first=last==0
        last=timer.timestamp
        pace+=dt
        SCNTransaction.begin()
        SCNTransaction.animationDuration=0
        aim(crowd.still || first ? 1:1-exp(-3.2*dt))
        SCNTransaction.commit()
        crowd.update(dt,watching:camera.position)
        view.setNeedsDisplay()
    }
    @objc private func tap(_ g:UITapGestureRecognizer) {
        guard let hit=crowd.touch(g.location(in:view),in:view) else{return}
        let kind=crowd.members[hit.index].rig.kind
        if page==2 && kind != chosen {choose?(kind);return}
        Feel.pet(kind,crowd.feel(hit.index,hit.part))
    }
}
private struct WelcomeScene:UIViewRepresentable {
    let page:Int
    let chosen:Int
    let active:Bool
    let still:Bool
    let choose:(Int)->Void
    func makeCoordinator()->WelcomeDriver {WelcomeDriver()}
    func makeUIView(context:Context)->SCNView {context.coordinator.view}
    func updateUIView(_ v:SCNView,context:Context) {
        let d=context.coordinator
        d.choose=choose
        d.show(page,chosen)
        d.run(active,still:still)
    }
    static func dismantleUIView(_ v:SCNView,coordinator:WelcomeDriver) {
        coordinator.run(false,still:true)
        v.scene=nil
    }
}

struct Welcome:View {
    var start=0
    let finish:()->Void
    @State private var page=0
    @State private var kind=PetHome.selected
    @State private var names=(0..<3).map{PetHome.read($0).name}
    @AppStorage("ink") private var ink=0
    @AppStorage("motion") private var motion=true
    @AppStorage(Feel.soundKey) private var sound=true
    @AppStorage(Feel.touchKey) private var touch=true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @FocusState private var naming:Bool
    init(start:Int=0,finish:@escaping ()->Void) {
        self.start=start
        self.finish=finish
        _page=State(initialValue:start)
    }
    private var moving:Bool {motion && !reduced}
    private var tone:Color {inks[inks.indices.contains(ink) ? ink:0]}

    private func pick(_ i:Int) {
        guard i != kind else{return}
        kind=i
        Feel.pet(i,4)
    }
    private func next() {
        naming=false
        if page<3 {
            withAnimation(moving ? .smooth(duration:0.6):nil){page+=1}
            Feel.page()
        } else {close(true)}
    }
    /// Leaving early changes nothing about the companions.
    private func close(_ chosen:Bool) {
        naming=false
        if chosen {
            var pet=PetHome.read(kind)
            let name=String(names[kind].trimmingCharacters(in:.whitespacesAndNewlines).prefix(14))
            if !name.isEmpty && name != pet.name {pet.nickname=name}
            Task {await PetHome.save(pet,select:true)}
            Feel.done()
        }
        finish()
    }
    private var heading:(String,String) {
        switch page {
        case 0:return ("Chào bạn!","\(names[0]), \(names[1]) và \(names[2]) mời bạn vào cuốn lịch của người Việt.")
        case 1:return ("Cả nhà trong một cuốn lịch","Ngày âm, ngày giỗ, ảnh cũ và một hòn đảo lớn lên cùng bạn.")
        case 2:return ("Ai sẽ đi cùng bạn?","Chạm vào một bé. Lúc nào cũng đổi được trong phòng Thú cưng.")
        default:return ("Chọn màu của bạn","Màu này đi theo bạn trên mọi trang.")
        }
    }
    private var today:some View {
        let day=Day.today
        return HStack(spacing:13) {
            DateBadge(day:day)
            VStack(alignment:.leading,spacing:3) {
                Text("Hôm nay, âm lịch "+day.lunar).font(.headline)
                Text("Ngày "+day.name+" · Năm "+day.yearName).font(.subheadline).foregroundStyle(wheat)
            }
            Spacer(minLength:0)
        }.padding(13).background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:20,style:.continuous)).accessibilityElement(children:.combine)
    }
    private var tour:some View {
        LazyVGrid(columns:[GridItem(.flexible(),spacing:10),GridItem(.flexible())],spacing:10) {
            ForEach([("Tiles","Lịch âm và ngày tốt"),("Ancestor","Nhắc giỗ, rằm, việc nhà"),("MemoryTree","Album và gia phả"),("WorldIsland","Đảo 3D và thú cưng")],id:\.0){item in
                HStack(spacing:9) {
                    PrintMark(item.0,42)
                    Text(item.1).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength:0)
                }.padding(9).frame(maxWidth:.infinity,minHeight:60).background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:17,style:.continuous))
            }
        }
    }
    private var friends:some View {
        VStack(spacing:12) {
            HStack(spacing:8) {
                ForEach(0..<3,id:\.self){i in
                    Button {pick(i)} label:{
                        VStack(spacing:2) {
                            Text(names[i].isEmpty ? ViePet.defaults[i]:names[i]).font(.headline).lineLimit(1)
                            Text(ViePet.species[i]).font(.caption)
                        }.frame(maxWidth:.infinity,minHeight:52).foregroundStyle(kind==i ? Color(red:0.10,green:0.15,blue:0.14):.white)
                            .background(kind==i ? wheat:.white.opacity(0.11),in:RoundedRectangle(cornerRadius:16,style:.continuous)).contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityAddTraits(kind==i ? .isSelected:[]).accessibilityIdentifier("welcome.pet.\(i)")
                }
            }
            HStack(spacing:10) {
                Image(systemName:"pencil").foregroundStyle(wheat)
                TextField("",text:$names[kind],prompt:Text("Đặt tên cho bé").foregroundStyle(.white.opacity(0.55))).focused($naming).submitLabel(.done).accessibilityLabel("Tên của bé").accessibilityIdentifier("welcome.name")
                    .onChange(of:names[kind]){_,v in if v.count>14 {names[kind]=String(v.prefix(14))}}
            }.padding(.horizontal,14).frame(minHeight:48).background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:16,style:.continuous))
        }
    }
    private var colours:some View {
        VStack(spacing:14) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:5),spacing:10) {
                ForEach(inks.indices,id:\.self){i in
                    Button {ink=i;Feel.tick()} label:{
                        Circle().fill(inks[i]).frame(width:40,height:40)
                            .overlay(Circle().stroke(.white,lineWidth:ink==i ? 3:0).padding(-5))
                            .overlay {if ink==i {Image(systemName:"checkmark").font(.headline).foregroundStyle(.white)}}
                            .frame(width:52,height:52).contentShape(Circle())
                    }.buttonStyle(PressDepth()).accessibilityLabel(themes[i]).accessibilityAddTraits(ink==i ? .isSelected:[]).accessibilityIdentifier("welcome.ink.\(i)")
                }
            }
            Text(themes[inks.indices.contains(ink) ? ink:0]).font(titleFace(19)).foregroundStyle(wheat)
            HStack(spacing:10) {
                Toggle("Âm thanh",isOn:$sound).onChange(of:sound){_,on in if on {Feel.page()}}
                Divider().frame(height:26).overlay(.white.opacity(0.3))
                Toggle("Rung",isOn:$touch).onChange(of:touch){_,on in if on {Feel.tick()}}
            }.font(.subheadline.weight(.semibold)).tint(tone).padding(.horizontal,14).frame(minHeight:52)
                .background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:16,style:.continuous))
        }
    }
    private var scenery:some View {
        ZStack {
            Color(red:0.03,green:0.13,blue:0.14)
            ForEach(0..<4,id:\.self){i in
                if i==page {
                    Color.clear.overlay {Image(["TrangAn","Rice","HoiAn","Harbor"][i]).resizable().scaledToFill()}.clipped().transition(.opacity)
                }
            }
            if page==3 {tone.opacity(0.42).transition(.opacity)}
            LinearGradient(stops:[.init(color:pine.opacity(0.55),location:0),.init(color:pine.opacity(0.10),location:0.20),.init(color:pine.opacity(0.35),location:0.42),.init(color:pine.opacity(0.97),location:0.60),.init(color:Color(red:0.02,green:0.10,blue:0.11),location:1)],startPoint:.top,endPoint:.bottom)
        }.ignoresSafeArea().accessibilityHidden(true)
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("VIEPN PLUS").font(.caption.bold()).tracking(2.4).foregroundStyle(wheat)
                Spacer()
                Button("Bỏ qua"){close(false)}.font(.subheadline.bold()).padding(.horizontal,14).frame(minHeight:44).contentShape(Rectangle()).accessibilityIdentifier("welcome.skip")
            }.padding(.leading,20).padding(.trailing,6)
            ZStack {
                WelcomeScene(page:page,chosen:kind,active:phase == .active && page != 1,still:reduced,choose:pick).opacity(page==1 ? 0:1)
                    .accessibilityLabel("Ba thú cưng 3D")
                if page==1 {
                    VillageScene(house:false,people:[],night:false,wet:false,festival:true,score:40,flowers:12,pet:kind,art:nil,running:phase == .active && moving,walk:true,choose:{_ in})
                        .transition(.opacity).accessibilityLabel("Đảo 3D")
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).frame(minHeight:120)
            VStack(alignment:.leading,spacing:16) {
                VStack(alignment:.leading,spacing:6) {
                    Text(heading.0).font(titleFace(31)).fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader).accessibilityIdentifier("welcome.title")
                    Text(heading.1).font(.body).foregroundStyle(.white.opacity(0.86)).fixedSize(horizontal:false,vertical:true)
                }
                switch page {
                case 0:today
                case 1:tour
                case 2:friends
                default:colours
                }
                HStack(spacing:16) {
                    HStack(spacing:6) {
                        ForEach(0..<4,id:\.self){i in Capsule().fill(i==page ? wheat:.white.opacity(0.28)).frame(width:i==page ? 22:7,height:7)}
                    }.accessibilityElement(children:.ignore).accessibilityLabel("Trang \(page+1) trên 4")
                    Button(action:next) {
                        Text(["Đi một vòng","Tiếp tục","Chọn \(names[kind].isEmpty ? ViePet.defaults[kind]:names[kind])","Vào lịch"][page]).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                            .foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:54)
                            .background(tone,in:RoundedRectangle(cornerRadius:18,style:.continuous))
                            .overlay(RoundedRectangle(cornerRadius:18,style:.continuous).stroke(.white.opacity(0.28),lineWidth:1)).contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityIdentifier("welcome.next")
                }
            }.padding(.horizontal,20).padding(.top,4).padding(.bottom,12)
        }
        .foregroundStyle(.white).background(scenery).environment(\.colorScheme,.dark)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .contentShape(Rectangle()).accessibilityElement(children:.contain).accessibilityAddTraits(.isModal)
        .onAppear {if start==0 {Feel.welcome()}}
    }
}

#if targetEnvironment(simulator)
struct WelcomeProof:View {
    let page:Int
    var body:some View {Welcome(start:page){}.toolbar(.hidden,for:.navigationBar)}
}
#endif
