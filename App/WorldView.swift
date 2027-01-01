import SwiftUI
import SceneKit

struct Relic:Identifiable {
    let id:Int
    let art,name,rule:String
    let earned:Bool
    static func list(_ data:AtelierData,day:Day)->[Self] {
        let r=data.rewards
        return [
            Self(id:0,art:"WorldDragon",name:"Rồng ngọc",rule:"Hoàn thành 5 việc",earned:r.tasks>=5),
            Self(id:1,art:"WorldCarp",name:"Cá chép ánh trăng",rule:"Ghé dịp Trung thu hoặc mở 7 hộp",earned:(!day.leap && day.lm==8 && day.ld==15) || r.boxes>=7),
            Self(id:2,art:"WorldLotus",name:"Sen pha lê",rule:"Chăm cây đến 10 hoa",earned:data.flowers>=10),
            Self(id:3,art:"DeskTet",name:"Mai đón xuân",rule:"Ghé ba ngày đầu Tết",earned:!day.leap && day.lm==1 && day.ld<=3),
            Self(id:4,art:"DeskBirthday",name:"Bánh sinh nhật",rule:"Ghé đúng sinh nhật trong Dòng đời",earned:LifeWorld.isBirthday(day)),
            Self(id:5,art:"AtSummer",name:"Đầm sen",rule:"Ghé trong mùa hạ",earned:AtelierData.season(day)==1),
            Self(id:6,art:"AtWinter",name:"Mây ngàn",rule:"Ghé trong mùa đông",earned:AtelierData.season(day)==3),
            Self(id:7,art:"WorldIsland",name:"Đảo ngọc",rule:"Ghé 30 ngày liên tiếp",earned:r.longest>=30)
        ]
    }
}
enum LifeWorld {
    static func isBirthday(_ day:Day)->Bool {
        guard let d=UserDefaults.standard.object(forKey:"life.born") as? Int else{return false}
        return Day(d).m==day.m && Day(d).d==day.d
    }
    static func collect(_ data:AtelierData) {
        let db=UserDefaults.standard
        let items=Relic.list(data,day:.today)
        let old=db.integer(forKey:"world.collection")
        let bits=items.filter(\.earned).reduce(old){$0 | (1 << $1.id)}
        if bits != old {db.set(bits,forKey:"world.collection")}
    }
}
struct Treasury:View {
    @AppStorage("world.collection") var bits=0
    @AppStorage("world.display") var displayed = -1
    var body:some View {
        let data=AtelierStore.read()
        let list=Relic.list(data,day:.today)
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Đã sở hữu \(bits.nonzeroBitCount)/8").font(titleFace(24))
                Text("Chạm vật phẩm đã mở để trưng bày trên đảo.").font(.subheadline).foregroundStyle(Porcelain.quiet)
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())]){
                    ForEach(list){r in
                        let available=(bits & (1<<r.id)) != 0
                        Button {displayed=displayed==r.id ? -1:r.id} label:{
                            VStack(spacing:7){
                                PrintMark(r.art,102).saturation(available ? 1:0.35).opacity(available ? 1:0.72)
                                Text(r.name).font(.subheadline.bold())
                                Text(r.rule).font(.footnote).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)
                                    .frame(maxWidth:.infinity,minHeight:38,alignment:.top)
                                if available {
                                    Label(displayed==r.id ? "Đang trưng bày":"Trưng bày",systemImage:displayed==r.id ? "checkmark.seal.fill":"plus.circle")
                                        .font(.caption.bold()).padding(.horizontal,10).frame(minHeight:28)
                                        .foregroundStyle(displayed==r.id ? Color.white:jadeText).keyFace(displayed==r.id,radius:14)
                                } else {
                                    Label("Chưa mở",systemImage:"lock.fill").font(.caption.weight(.semibold)).foregroundStyle(Porcelain.quiet)
                                        .padding(.horizontal,10).frame(minHeight:28).background(Porcelain.quiet.opacity(0.12),in:Capsule())
                                }
                            }.frame(maxWidth:.infinity,minHeight:212).tile(10)
                            
                        }.disabled(!available).buttonStyle(PressDepth())
                    }
                }
            }.pageEdge()
        }.paper().pageTitle("Báu vật bốn mùa").onAppear{LifeWorld.collect(data)}
    }
}

struct LivingWorld:View {
    var house=false
    @StateObject private var family=KinStore()
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @AppStorage("city") private var city=0
    @AppStorage("world.display") private var display = -1
    @State private var data=AtelierStore.read()
    @State private var weather:Forecast.Current?
    @State private var now=Date()
    @State private var selected:AtelierPerson?
    @State private var motion=true
    @State private var page=0
    @State private var reset=UUID()
    @State private var walk=false
    private var people:[AtelierPerson] {AtelierSync.people(family.graph)}
    private var current:[AtelierPerson] {Array(people.dropFirst(page*4).prefix(4))}
    private var cityID:Int {cities.indices.contains(city) ? city:0}
    private var day:Day {Day(now)}
    private var night:Bool {let h=vn.component(.hour,from:now);return h>=18 || h<6}
    private var festive:Bool {day.lm==1 && day.ld<=7 && !day.leap}
    private var gift:String? {Relic.list(data,day:day).first(where:{$0.id==display})?.art}
    private var scene:some View {
        ZStack(alignment:.bottom){
            VillageScene(house:house,people:current,night:night,wet:(weather?.weather_code ?? 0)>=51,
                         festival:festive,score:data.rewards.tasks,flowers:data.flowers,pet:PetHome.selected,art:gift,
                         running:motion && !reduce && phase == .active && selected==nil,walk:walk,choose:{selected=$0})
                .id(reset)
            HStack {
                Button {reset=UUID()} label:{Image(systemName:"viewfinder").frame(width:44,height:44)}.accessibilityLabel("Đặt lại")
                Spacer()
                if !reduce {Button {motion.toggle()} label:{Image(systemName:motion ? "pause.circle.fill":"play.circle.fill").font(.title).frame(width:44,height:44)}}
            }.foregroundStyle(.white).padding(8)
        }.frame(height:390)
            .background(LinearGradient(colors:night ? [.indigo,.black]:[.cyan.opacity(0.56),pine],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:24))
            .clipShape(RoundedRectangle(cornerRadius:24))
    }
    private func tally(_ icon:String,_ count:Int,_ label:String)->some View {
        VStack(spacing:3) {
            Label(String(count),systemImage:icon).font(.headline.monospacedDigit()).foregroundStyle(jadeText)
            Text(label).font(.caption).foregroundStyle(Porcelain.quiet).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth:.infinity).tile(10).accessibilityElement(children:.combine)
    }
    private func door(_ art:String,_ title:String,_ note:String)->some View {
        HStack {
            ArtRow(art:art,title:title,subtitle:note)
            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
        }.tile(11)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text(house ? "Nhà của \(people.count) người":(festive ? "Đón Tết trên đảo":"Đảo của bạn")).font(titleFace(25))
                scene
                Text(house ? "Kéo để xoay · Chụm để thu phóng":"Chạm bé để biểu diễn · Kéo để xoay · Chụm để thu phóng").font(.caption).foregroundStyle(Porcelain.quiet)
                if house {
                    if !current.isEmpty {
                        Button(walk ? "Về phòng riêng":"Quây quần bên bàn"){walk.toggle()}.buttonStyle(SolidAction())
                        ForEach(current){p in
                            Button {selected=p} label:{
                                HStack {PrintMark("Folk\(p.face)",46);Text(p.name);Spacer();Image(systemName:"chevron.right")}.tile(9)
                            }.buttonStyle(PressDepth())
                        }
                        if people.count>4 {
                            HStack {
                                Button("Tầng trước"){page-=1}.disabled(page==0)
                                Spacer();Text("Tầng \(page+1)");Spacer()
                                Button("Tầng sau"){page+=1}.disabled((page+1)*4>=people.count)
                            }.buttonStyle(SoftAction())
                        }
                    }
                    NavigationLink("Quản lý gia đình và nhân vật"){AtelierHouse()}.buttonStyle(SoftAction(wide:true))
                } else {
                    HStack{
                        Text(cities[cityID])
                        Spacer()
                        Text(weather.map{"\(Int($0.temperature_2m.rounded()))°C"} ?? "Chưa có thời tiết")
                        Text(night ? "· Đêm":"· Ngày")
                    }.font(.subheadline.bold())
                    HStack(spacing:8) {
                        tally("camera.macro",data.flowers,"hoa")
                        tally("checkmark.circle.fill",data.rewards.tasks,"việc xong")
                        tally("medal.fill",data.rewards.earned.count,"huy chương")
                    }
                    Text("Mỗi việc đã xong trồng thêm một cây đến khi đủ 12 cây. Hoa đến từ Album Timeline.").font(.footnote)
                    NavigationLink {Treasury()} label:{door("WorldDragon","Báu vật bốn mùa","Chọn vật phẩm trưng bày trên đảo")}.buttonStyle(PressDepth())
                    NavigationLink {LivingWorld(house:true)} label:{door("AtHouse","Nhà gia đình","Vào thăm các phòng 3D")}.buttonStyle(PressDepth())
                    Link("Thời tiết từ Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption)
                }
            }.pageEdge()
        }.paper().pageTitle(house ? "Nhà gia đình 3D":"Thế giới thu nhỏ").navigationBarTitleDisplayMode(.inline)
            .task {
                now=Date();data=AtelierStore.read()
                if house {await family.load();if page*4>=people.count {page=0}}
                else {weather=await Forecast.reading(cityID)}
            }
            .onReceive(Timer.publish(every:60,on:.main,in:.common).autoconnect()){_ in now=Date()}
            .sheet(item:$selected){p in
                NavigationStack {
                    VStack(spacing:12){
                        PrintMark("Folk\(p.face)",124)
                        Text(p.name).font(titleFace(23))
                        if let moment=p.next(day) {Text(moment.label+" · "+moment.day.label)}
                        NavigationLink("Xem tiểu sử và nghe kể chuyện"){FamilyVoices(member:p.id)}.buttonStyle(SoftAction(wide:true))
                        Button("Đóng"){selected=nil}.buttonStyle(SoftAction(wide:true))
                    }.padding().frame(maxWidth:.infinity,maxHeight:.infinity).paper()
                }.presentationDetents([.medium,.large])
            }
    }
}

struct VillageScene:UIViewRepresentable {
    @ObservedObject var power=PowerSense.shared
    let house:Bool
    let people:[AtelierPerson]
    let night:Bool
    let wet:Bool
    let festival:Bool
    let score:Int
    let flowers:Int
    let pet:Int
    let art:String?
    let running:Bool
    let walk:Bool
    let choose:(AtelierPerson)->Void
    @MainActor final class Coordinator:NSObject {
        var companion:PetAnimator?
        var key=""
        var model:VillageScene
        var gathering=false
        init(_ model:VillageScene){self.model=model}
        @objc func touch(_ sender:UITapGestureRecognizer) {
            guard let view=sender.view as? SCNView else{return}
            let point=sender.location(in:view)
            var node=view.hitTest(point,options:nil).first?.node
            while let n=node {
                if let p=model.people.first(where:{$0.id.uuidString==n.name}) {model.choose(p);return}
                node=n.parent
            }
            // Skinned meshes are hit where they rest, so the companion checks its own pose.
            if model.running,let companion=companion,companion.zone(at:point) != 0 {companion.command(6)}
        }
    }
    func makeCoordinator()->Coordinator {Coordinator(self)}
    func makeUIView(context:Context)->SCNView {
        let v=SCNView()
        v.backgroundColor = .clear;v.isOpaque=false
        v.antialiasingMode = .multisampling2X
        v.allowsCameraControl=true;v.defaultCameraController.interactionMode = .orbitTurntable
        v.preferredFramesPerSecond=30
        v.addGestureRecognizer(UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.touch(_:))))
        return v
    }
    func updateUIView(_ v:SCNView,context:Context) {
        let c=context.coordinator
        c.model=self
        v.preferredFramesPerSecond=power.rate(30)
        let tag="\(night)-\(wet)-\(festival)-\(score)-\(flowers)-\(pet)-"+(art ?? "")+people.map{$0.id.uuidString+String($0.face)}.joined()
        let rebuild=c.key != tag
        if rebuild {
            c.key=tag
            let kit=VillageBuilder()
            c.companion?.detach()
            c.companion=nil
            kit.build(self)
            if !house,let anchor=kit.root.childNode(withName:"pal",recursively:false) {
                let driver=PetAnimator(kind:pet,island:true)
                driver.rig.place(on:anchor,in:kit.scene,night:night)
                driver.attach(v)
                c.companion=driver
            }
            v.scene=kit.scene;v.pointOfView=kit.camera
            v.defaultCameraController.target=SCNVector3(0,0.55,0)
        }
        if house && (rebuild || c.gathering != walk) {
            for (i,p) in people.enumerated() {
                guard let n=v.scene?.rootNode.childNode(withName:p.id.uuidString,recursively:true) else{continue}
                let dst=VillageBuilder.room(i,together:walk)
                n.removeAction(forKey:"walk")
                if running && !rebuild {
                    let step=SCNAction.move(to:dst,duration:1.25);step.timingMode = .easeInEaseOut
                    n.runAction(step,forKey:"walk")
                } else {n.position=dst}
            }
            c.gathering=walk
        }
        if let companion=c.companion {
            let asleep=PetHome.read(pet).at(Date()).asleep
            companion.configure(active:running,asleep:asleep,reduced:false)
        }
        v.scene?.isPaused = !running
        v.isPlaying=running
    }
    static func dismantleUIView(_ v:SCNView,coordinator:Coordinator){coordinator.companion?.detach();coordinator.companion=nil;v.isPlaying=false;v.scene=nil}
}
private final class VillageBuilder {
    let scene=SCNScene()
    let camera=SCNNode()
    var root:SCNNode {scene.rootNode}
    let dark=UIColor(red:0.07,green:0.28,blue:0.26,alpha:1)
    let roof=UIColor(red:0.75,green:0.18,blue:0.09,alpha:1)
    let jade=UIColor(red:0.17,green:0.56,blue:0.34,alpha:1)
    let wood=UIColor(red:0.45,green:0.22,blue:0.12,alpha:1)
    @discardableResult func shape(_ mesh:SCNGeometry,_ color:UIColor,_ x:Float,_ y:Float,_ z:Float,_ parent:SCNNode?=nil)->SCNNode {
        let m=SCNMaterial()
        m.diffuse.contents=color;m.lightingModel = .lambert
        mesh.materials=[m]
        let node=SCNNode(geometry:mesh)
        node.position=SCNVector3(x,y,z);(parent ?? root).addChildNode(node)
        return node
    }
    @discardableResult func box(_ color:UIColor,_ x:Float,_ y:Float,_ z:Float,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ p:SCNNode?=nil)->SCNNode {
        shape(SCNBox(width:w,height:h,length:d,chamferRadius:0.035),color,x,y,z,p)
    }
    @discardableResult func ball(_ color:UIColor,_ x:Float,_ y:Float,_ z:Float,_ r:CGFloat,_ p:SCNNode?=nil)->SCNNode {
        let b=SCNSphere(radius:r);b.segmentCount=14
        return shape(b,color,x,y,z,p)
    }
    func light(_ type:SCNLight.LightType,_ x:Float,_ y:Float,_ z:Float,_ power:CGFloat,_ tint:UIColor){
        let n=SCNNode(),l=SCNLight()
        l.type=type;l.intensity=power;l.color=tint;l.categoryBitMask=1;n.light=l;n.position=SCNVector3(x,y,z)
        root.addChildNode(n)
    }
    static func room(_ index:Int,together:Bool)->SCNVector3 {
        let x:Float=index%2==0 ? -1:1
        let z:Float=index<2 ? -1:1
        return SCNVector3(x*(together ? 0.68:1.66),0.13,z*(together ? 0.67:1.20))
    }
    func actor(_ person:AtelierPerson,_ i:Int) {
        let base=SCNNode();base.name=person.id.uuidString;root.addChildNode(base)
        let p=SCNNode();base.addChildNode(p)
        let hue=CGFloat(person.face)/9
        let coat=UIColor(hue:hue,saturation:0.56,brightness:0.78,alpha:1)
        let collar=UIColor(red:0.96,green:0.88,blue:0.70,alpha:1)
        let skin=UIColor(red:1,green:0.77,blue:0.55,alpha:1)
        let hair=person.face<2 ? UIColor.lightGray:UIColor(red:0.19,green:0.10,blue:0.07,alpha:1)
        shape(SCNCone(topRadius:0.16,bottomRadius:0.23,height:0.39),coat,0,0.35,0,p)
        let band=ball(collar,0,0.515,0,0.17,p);band.scale.y=0.32
        for k in 0..<3 {ball(collar,0,0.43-Float(k)*0.09,0.185+Float(k)*0.018,0.017,p)}
        ball(skin,0,0.74,0,0.297,p)
        ball(skin,0,0.685,0.29,0.024,p)
        let top=ball(hair,0,0.86,-0.04,0.30,p);top.scale.y=0.78
        if [0,2,4,6].contains(person.face){ball(hair,0.14,1.04,-0.12,0.13,p)}
        for sign:Float in [-1,1] {
            let eye=ball(.black,sign*0.098,0.724,0.273,0.032,p);eye.scale.y=1.25
            ball(.white,sign*0.098-0.009,0.739,0.302,0.010,p)
            let cheek=ball(UIColor(red:1,green:0.58,blue:0.49,alpha:1),sign*0.168,0.652,0.228,0.036,p);cheek.scale.y=0.7
            ball(skin,sign*0.288,0.72,0.01,0.058,p)
            ball(wood,sign*0.095,0.093,0.045,0.099,p)
            let arm=ball(coat,sign*0.223,0.388,0,0.074,p);arm.scale.y=1.95
            arm.eulerAngles.z=sign*0.31
            ball(skin,sign*0.015,-0.068,0,0.058,arm).scale.y=0.55
            arm.runAction(.repeatForever(.sequence([.rotateBy(x:-0.6,y:0,z:0,duration:0.65),.rotateBy(x:0.6,y:0,z:0,duration:0.65)])))
        }
        let lip=ball(.systemRed,0,0.62,0.269,0.034,p);lip.scale.y=0.49
        if person.face>=6 {base.scale=SCNVector3(0.78,0.78,0.78)}
        p.runAction(.repeatForever(.sequence([.moveBy(x:0,y:0.035,z:0,duration:0.9),.moveBy(x:0,y:-0.035,z:0,duration:0.9)])))
    }
    func house(_ members:[AtelierPerson]){
        func tone(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat)->UIColor {UIColor(red:r,green:g,blue:b,alpha:1)}
        let plaster=tone(0.94,0.84,0.66),trim=tone(0.36,0.19,0.11),gold=tone(0.88,0.66,0.28)
        let planks=[tone(0.70,0.44,0.25),tone(0.64,0.39,0.21),tone(0.74,0.48,0.28)]
        let sky=tone(0.62,0.83,0.88),linen=tone(0.96,0.93,0.86),leaf=tone(0.24,0.52,0.30)
        let clay=tone(0.70,0.27,0.16),clayDark=tone(0.60,0.21,0.13)
        box(trim,0,-0.05,0,5.6,0.27,4.3)
        for i in 0..<14 {box(planks[(i*2)%3],Float(i)*0.39-2.535,0.055,0,0.375,0.10,4.19)}
        box(plaster,0,0.89,-2.07,5.6,1.85,0.13)
        box(trim,0,0.20,-1.98,5.44,0.20,0.07)
        // Woven rug under the family table.
        shape(SCNCylinder(radius:1.02,height:0.03),clay,0,0.12,0)
        shape(SCNCylinder(radius:0.90,height:0.032),linen,0,0.124,0)
        shape(SCNCylinder(radius:0.80,height:0.034),clayDark,0,0.128,0)
        for sign:Float in [-1,1] {
            box(trim,sign*2.72,0.42,0,0.14,0.80,4.2)
            box(gold,sign*2.72,0.84,0,0.18,0.05,4.22)
            // Window with a lattice frame and a lit pane.
            let pane=box(sky,sign*1.53,1.05,-1.97,1.1,0.90,0.06)
            pane.geometry?.firstMaterial?.emission.contents=tone(0.16,0.22,0.22)
            for edge:Float in [-1,1] {
                box(trim,sign*1.53+edge*0.57,1.05,-1.92,0.08,1.02,0.12)
                box(trim,sign*1.53,1.05+edge*0.47,-1.92,1.22,0.08,0.12)
                box(trim,sign*1.53+edge*0.19,1.05,-1.91,0.035,0.90,0.07)
            }
            box(trim,sign*1.53,1.05,-1.91,1.08,0.035,0.07)
            // Red couplets beside the family picture.
            box(clay,sign*0.55,1.02,-1.98,0.20,0.98,0.04)
            for k in 0..<4 {box(gold,sign*0.55,1.34-Float(k)*0.21,-1.95,0.09,0.09,0.03)}
            // Bed with a folded blanket.
            box(trim,sign*2.27,0.21,1.18,0.70,0.20,1.46)
            box(linen,sign*2.27,0.36,1.18,0.62,0.16,1.38)
            box(sign<0 ? clay:jade,sign*2.27,0.41,1.42,0.66,0.13,0.88)
            box(gold,sign*2.27,0.415,0.99,0.67,0.135,0.06)
            let pillow=ball(.white,sign*2.27,0.49,0.70,1);pillow.scale=SCNVector3(0.25,0.085,0.15)
            // Low cabinet with a potted plant.
            box(trim,sign*2.28,0.36,-0.55,0.58,0.52,0.92)
            box(planks[2],sign*2.28,0.64,-0.55,0.64,0.05,0.98)
            for k:Float in [-1,1] {ball(gold,sign*1.98,0.40,-0.55+k*0.22,0.035)}
            shape(SCNCone(topRadius:0.15,bottomRadius:0.10,height:0.20),clay,sign*2.28,0.77,-0.55)
            for k in 0..<7 {
                let a=Float(k)*0.8976
                let frond=ball(k%2==0 ? leaf:jade,sign*2.28+0.12*cos(a),1.00,-0.55+0.12*sin(a),1)
                frond.scale=SCNVector3(0.055,0.19,0.055)
                frond.eulerAngles=SCNVector3(0.5*sin(a),0,-0.5*cos(a))
            }
            let lantern=ball(clay,sign*2.32,1.44,-1.60,0.20)
            lantern.scale.y=0.86
            lantern.geometry?.firstMaterial?.emission.contents=tone(0.40,0.08,0.02)
            for k:Float in [-1,1] {shape(SCNCylinder(radius:0.09,height:0.045),gold,sign*2.32,1.44+k*0.17,-1.60)}
            box(gold,sign*2.32,1.17,-1.60,0.028,0.16,0.028)
        }
        box(gold,0,1.12,-1.99,0.66,0.52,0.05)
        box(linen,0,1.12,-1.96,0.56,0.42,0.05)
        ball(clay,0.10,1.20,-1.93,0.065)
        let hill=ball(jade,-0.05,0.98,-1.93,1);hill.scale=SCNVector3(0.20,0.09,0.015)
        for i in -14...14 {
            box(i%2==0 ? clay:clayDark,Float(i)*0.208,1.91,-1.99,0.20,0.15,0.80).eulerAngles.x=0.35
            ball(i%2==0 ? clay:clayDark,Float(i)*0.208,1.785,-1.60,0.098)
        }
        box(trim,0,2.08,-2.32,5.95,0.13,0.15)
        for z:Float in [-1.55,1.55] {
            box(trim,0,0.33,z,0.09,0.42,0.86)
            box(gold,0,0.56,z,0.13,0.045,0.90)
        }
        shape(SCNCylinder(radius:0.20,height:0.34),trim,0,0.29,0)
        shape(SCNCylinder(radius:0.58,height:0.07),planks[2],0,0.49,0)
        shape(SCNCylinder(radius:0.50,height:0.072),planks[0],0,0.495,0)
        // Tea set.
        let pot=ball(linen,0,0.62,0,0.12);pot.scale.y=0.86
        ball(jade,0,0.735,0,0.034)
        box(linen,0.14,0.64,0,0.10,0.035,0.035).eulerAngles.z=0.5
        for i in 0..<4 {
            let a=Float(i)*1.5708+0.785
            shape(SCNCone(topRadius:0.055,bottomRadius:0.038,height:0.065),linen,0.33*cos(a),0.565,0.33*sin(a))
        }
        for (i,person) in members.enumerated() {actor(person,i)}
    }
    private func spring() {
        let turquoise=UIColor(red:0.08,green:0.66,blue:0.67,alpha:1)
        let foam=UIColor(red:0.70,green:0.98,blue:0.94,alpha:1)
        ball(turquoise,-1.31,0.04,0.45,1).scale=SCNVector3(0.68,0.068,0.8)
        ball(turquoise,-1.01,0.03,0.91,1).scale=SCNVector3(0.57,0.069,0.55)
        let flow=ball(turquoise,-0.93,0.034,1.69,1)
        flow.scale=SCNVector3(0.32,0.066,1.05)
        flow.eulerAngles.y=0.09
        for index in 0..<7 {
            let x:Float = -1.08+0.08*Float(index)
            let z:Float=2.53+Float(index)*0.04
            let height:Float=1.60+Float(index%3)*0.18
            let ribbon=ball(index%3==0 ? foam:turquoise,x,0.09-height/2,z,1)
            ribbon.scale=SCNVector3(0.068,height/2,0.115)
            ribbon.eulerAngles.x = -0.09
            ribbon.opacity=0.77
            let sparkle=ball(.white,x,0.075,z+0.052,0.034)
            sparkle.scale.y=2.7
            let fall=SCNAction.moveBy(x:0,y:-CGFloat(height),z:0.17,duration:0.93)
            fall.timingMode = .easeIn
            let start=SCNAction.move(to:SCNVector3(x,0.075,z+0.052),duration:0)
            sparkle.runAction(.sequence([.wait(duration:Double(index)*0.13),.repeatForever(.sequence([fall,start]))]))
            let mist=ball(foam,x,-height,z+0.16,0.12)
            mist.opacity=0.39
        }
    }
    func island(_ state:VillageScene){
        // Keep the walkable centre level, and let the shoreline follow the rocks.
        let ridge=UIColor(red:0.20,green:0.31,blue:0.28,alpha:1)
        let grass=UIColor(red:0.36,green:0.65,blue:0.29,alpha:1)
        ball(dark,0,-0.71,0,1).scale=SCNVector3(2.29,0.70,2.18)
        ball(jade,0,-0.20,0,1).scale=SCNVector3(2.53,0.28,2.55)
        for i in 0..<15 {
            let a=Float(i)*2.39996
            let x=cos(a)*2.14,z=sin(a)*2.14
            let depth:Float=0.44+Float((i*7)%5)*0.12
            let radius:Float=0.58+Float(i%4)*0.085
            let rock=ball(i%3==0 ? ridge:dark,x*0.87,-depth-0.07,z*0.87,1)
            (rock.geometry as? SCNSphere)?.segmentCount=6
            rock.scale=SCNVector3(radius,depth,0.79)
            rock.eulerAngles=SCNVector3(0.16,-a,0.23)
            let bank=ball(i%4==0 ? grass:jade,x,-0.23,z,1)
            bank.scale=SCNVector3(radius,0.31,0.83)
            bank.eulerAngles.y = -a
            let bud=ball(i%2==0 ? dark:grass,x*1.11,0.10,z*1.11,0.15)
            bud.scale.y=0.85
        }
        spring()
        let ochre=UIColor(red:0.93,green:0.71,blue:0.35,alpha:1)
        let tileRed=UIColor(red:0.86,green:0.31,blue:0.15,alpha:1)
        box(ochre,0,0.66,-0.76,1.86,1.2,1.28)
        box(wood,0,1.25,-0.76,2.19,0.095,1.85)
        box(roof,0,1.78,-0.76,2.50,0.11,0.14)
        box(wood,0,0.12,0.02,1.98,0.10,0.41)
        box(wood,0,0.53,-0.10,0.54,0.90,0.12)
        for sign:Float in [-1,1] {
            box(wood,sign*0.91,0.68,0.11,0.078,1.15,0.078)
            box(wood,sign*0.59,0.72,-0.103,0.44,0.55,0.063)
            box(wood,sign*0.60,0.72,-0.04,0.025,0.5,0.058)
            box(wood,sign*0.60,0.72,-0.04,0.40,0.025,0.058)
            let lantern=ball(roof,sign*1.055,1.01,0.107,0.117)
            lantern.scale.y=1.27
            lantern.geometry?.firstMaterial?.emission.contents=UIColor(red:0.32,green:0.03,blue:0,alpha:1)
            box(ochre,sign*1.055,0.81,0.107,0.023,0.14,0.023)
            let window=box(.orange,sign*0.60,0.72,-0.09,0.32,0.46,0.06)
            window.geometry?.firstMaterial?.emission.contents=UIColor.orange
            box(roof,0,1.47,-0.76+sign*0.46,2.34,0.16,1.15).eulerAngles.x=sign*0.45
            for j in 0..<11 {
                let tile=box(tileRed,Float(j-5)*0.207,1.55,-0.76+sign*0.46,0.075,0.067,1.15)
                tile.eulerAngles.x=sign*0.45
            }
        }
        for i in 0..<(3+min(12,state.score)) {
            // Distribute trees from both sides of the stream, leaving the waterfall clear.
            let a:Float=2.35+Float((i*7+1)%15)*0.35
            let x=cos(a)*2.25,z=sin(a)*2.25
            shape(SCNCylinder(radius:0.063,height:0.54),wood,x,0.31,z)
            let tone=state.festival ? UIColor.systemPink:(i%2==0 ? dark:jade)
            ball(tone,x,0.75,z,0.31).scale.y=1.31
            ball(state.festival ? .systemPink:grass,x-0.14,0.79,z+0.14,0.225)
            ball(tone,x+0.14,0.60,z-0.13,0.23)
            if state.festival {ball(.systemYellow,x,0.91,z+0.24,0.094)}
        }
        for i in 0..<min(36,state.flowers) {
            let a:Float=2.49+Float((i*17)%36)*0.14
            let x=cos(a)*1.70,z=sin(a)*1.70
            for j in 0..<5 {
                ball(i%2==0 ? .systemPink:.white,x+cos(Float(j)*1.257)*0.072,0.14,z+sin(Float(j)*1.257)*0.072,0.055)
            }
            ball(.systemYellow,x,0.18,z,0.052)
        }
        let pal=SCNNode()
        pal.name="pal"
        pal.position=SCNVector3(0.28,0.085,1.03)
        pal.scale=SCNVector3(0.39,0.39,0.39)
        root.addChildNode(pal)
        if let art=state.art {
            let piece=shape(SCNPlane(width:1.05,height:1.05),.white,1.42,0.62,0.4)
            piece.geometry?.firstMaterial?.diffuse.contents=UIImage(named:art)
            piece.geometry?.firstMaterial?.lightingModel = .constant
            piece.constraints=[SCNBillboardConstraint()]
        }
        if state.wet || state.festival {
            for i in 0..<46 {
                let a=Float(i)*2.40
                let drop=ball(state.wet ? .cyan:.systemPink,cos(a)*Float(i%10)*0.3,3.5,sin(a)*Float(i%10)*0.3,0.024)
                drop.scale.y=state.wet ? 3.1:1.5
                drop.runAction(.sequence([.wait(duration:Double(i)*0.03),.repeatForever(.sequence([.moveBy(x:0.15,y:-3.4,z:0,duration:state.wet ? 0.82:3),.moveBy(x:-0.15,y:3.4,z:0,duration:0)]))]))
            }
        }
    }
    func build(_ s:VillageScene){
        if s.house {house(s.people)} else {island(s)}
        camera.camera=SCNCamera()
        camera.camera?.usesOrthographicProjection=true;camera.camera?.orthographicScale=s.house ? 4.48:3.96
        camera.position=SCNVector3(s.house ? 2:4,6.8,10);camera.look(at:SCNVector3(0,s.house ? 0.64:0.12,0));root.addChildNode(camera)
        if s.house {
            light(.ambient,0,0,0,s.night ? 430:560,s.night ? UIColor(red:0.72,green:0.74,blue:1,alpha:1):UIColor(red:1,green:0.98,blue:0.94,alpha:1))
            light(.omni,-3,6,5,s.night ? 330:520,.white)
            light(.omni,0,2.4,0.6,s.night ? 420:170,UIColor(red:1,green:0.78,blue:0.48,alpha:1))
            return
        }
        light(.ambient,0,0,0,s.night ? 320:580,s.night ? UIColor.systemIndigo.withAlphaComponent(0.6):.white)
        light(.omni,-3,6,5,s.night ? 600:1030,.white)
        light(.omni,1,2,1,s.night ? 510:210,.orange)
    }
}
