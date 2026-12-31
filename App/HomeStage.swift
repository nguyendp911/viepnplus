import SceneKit
import SwiftUI

/// Where the visitor stands. The yard shows everything, the others walk up to one memory.
enum HomePlace:Int,CaseIterable,Identifiable {
    case yard,altar,photos,letters,tree,stories,chest
    var id:Int {rawValue}
    var title:String {["Sân nhà","Bàn thờ","Ảnh trên tường","Hòm thư","Cây gia phả","Chuyện ông bà","Rương thời gian"][rawValue]}
    var icon:String {["house.fill","flame.fill","photo.fill","envelope.fill","tree.fill","radio.fill","shippingbox.fill"][rawValue]}
    /// The eye, what it looks at, and how much width has to fit there.
    fileprivate var view:(eye:SIMD3<Float>,at:SIMD3<Float>,wide:Float) {
        switch self {
        case .yard:return (SIMD3(0,4.7,24),SIMD3(0,3.55,0),7.7)
        case .altar:return (SIMD3(0,1.6,1.7),SIMD3(0,1.42,-3.9),1.95)
        case .photos:return (SIMD3(-2.22,1.85,2.0),SIMD3(-2.1,1.38,-4.2),1.95)
        case .letters:return (SIMD3(3.1,2.1,7.6),SIMD3(2.5,0.72,3.3),1.9)
        case .tree:return (SIMD3(-4.35,2.5,10.4),SIMD3(-4.35,1.45,1.5),3.3)
        case .stories:return (SIMD3(1.55,2.0,0.4),SIMD3(1.52,1.18,-4.0),1.5)
        case .chest:return (SIMD3(1.75,2.1,1.5),SIMD3(2.02,0.40,-2.05),1.5)
        }
    }
}

/// What the family's own files put into the house.
struct HomeThings {
    struct Face:Identifiable {let id:UUID;let name:String;var image:UIImage?}
    var photos=[UIImage]()
    var faces=[Face]()
    /// People remembered today, in front on the altar.
    var remembered=[Face]()
    /// The worship picture the family chose, hung above the portraits.
    var icon:UIImage?
    var letters=0
}

@MainActor final class HomeStage:NSObject,ObservableObject,UIGestureRecognizerDelegate {
    @Published private(set) var ready=false
    @Published private(set) var failed=false
    @Published var place=HomePlace.yard
    let view=SCNView(frame:.zero)
    /// Height of the horizon on the screen and the turn of the head, read by the painted sky.
    private(set) var horizon:CGFloat=0.5
    private(set) var heading=0.0
    var opened:((HomePlace)->Void)?
    var arrived:((HomePlace)->Void)?
    /// Fireworks throw their colours on the roof.
    var flashing:((Date)->Tint)?
    private let scene=SCNScene(),camera=SCNNode(),sun=SCNNode()
    private let look=HomeLook()
    private var groups=[String:SCNNode]()
    private var model:HomeModel?
    private let crowd:PetCrowd
    private let keepsakes=SCNNode(),rite=SCNNode(),blossom=SCNNode(),leaf=SCNNode()
    private var flames=[SCNNode](),embers=[SCNNode]()
    private var smoke=SCNNode(),steam=SCNNode()
    private var link:CADisplayLink?
    private var saving=false
    private var last=0.0,clock=0.0
    private var still=false
    private var eye=HomePlace.yard.view.eye,at=HomePlace.yard.view.at
    private var turn:Float=0,lift:Float=0,zoom:Float=1,pinched:Float=1
    private var walking=false
    private var light=HomeLight.at(50),weather=HomeWeather(nil),lit=false,flash=Tint(repeating:0),glow:HomeLook.Glow?
    private var bloomed = -1.0,dated = -1
    private var runs=[Double](),dancing=false
    private static let scale:Float=0.36
    private static let yard=SIMD3<Float>(0.32,0,3.0)

    init(awake:Bool=false) {
        crowd=PetCrowd([0,1,2],awake:awake)
        super.init()
        let lens=SCNCamera()
        lens.fieldOfView=38
        lens.projectionDirection = .vertical
        lens.zNear=0.2;lens.zFar=70
        camera.camera=lens
        scene.rootNode.addChildNode(camera)
        let ray=SCNLight()
        ray.type = .directional
        ray.castsShadow=true
        ray.categoryBitMask=1
        #if targetEnvironment(simulator)
        ray.shadowMapSize=CGSize(width:1024,height:1024)
        ray.shadowSampleCount=4
        #else
        ray.shadowMapSize=CGSize(width:2048,height:2048)
        ray.shadowSampleCount=8
        #endif
        ray.shadowRadius=3
        ray.shadowBias=3
        ray.shadowColor=UIColor(white:0,alpha:1)
        ray.automaticallyAdjustsShadowProjection=false
        ray.orthographicScale=8.5
        ray.zNear=1;ray.zFar=44
        sun.light=ray
        scene.rootNode.addChildNode(sun)
        for n in [keepsakes,rite,blossom,leaf] {scene.rootNode.addChildNode(n)}
        PalLook.surround(scene,0.72)
        view.scene=scene
        view.pointOfView=camera
        view.backgroundColor = .clear
        view.isOpaque=false
        view.isJitteringEnabled=false
        #if targetEnvironment(simulator)
        view.antialiasingMode = .multisampling2X
        #else
        view.antialiasingMode = .multisampling4X
        #endif
        let pan=UIPanGestureRecognizer(target:self,action:#selector(pan(_:)))
        pan.maximumNumberOfTouches=1
        for g in [UITapGestureRecognizer(target:self,action:#selector(tap(_:))),pan,UIPinchGestureRecognizer(target:self,action:#selector(pinch(_:)))] {
            g.delegate=self
            view.addGestureRecognizer(g)
        }
        let stage=crowd.stage
        stage.simdPosition=Self.yard
        stage.simdScale=SIMD3<Float>(repeating:Self.scale)
        scene.rootNode.addChildNode(stage)
        for (i,m) in crowd.members.enumerated() {
            m.motion.radius=0.42
            // The ones that sleep lie on the porch, out of the rain.
            if m.asleep {
                let x:Float=[-1.35,0.55,1.3][i]
                m.spot=local(SIMD3(x,0.32,0.05))
                m.home.position=m.spot
            }
        }
    }
    private func local(_ p:SIMD3<Float>)->SCNVector3 {
        let q=(p-Self.yard)/Self.scale
        return SCNVector3(q.x,q.y,q.z)
    }

    // MARK: Building
    func build() async {
        guard model==nil else{return}
        guard let made=await Task.detached(priority:.userInitiated,operation:{HomeModel.load()}).value else{failed=true;return}
        model=made
        for part in made.parts {
            let group=groups[part.group] ?? SCNNode()
            if groups[part.group]==nil {groups[part.group]=group;scene.rootNode.addChildNode(group)}
            part.mesh.materials=[look.material(part.material)]
            let n=SCNNode(geometry:part.mesh)
            n.castsShadow = !["pane","grass","water","lantern"].contains(part.material)
            group.addChildNode(n)
        }
        if let a=made.anchors["flag"]?.first,let flag=groups["flag"] {
            flag.simdPosition=a.at
            flag.eulerAngles=SCNVector3(0,a.yaw,0)
        }
        lamps(made)
        glow=nil;bloomed = -1;dated = -1
        shine()
        // Every surface is made ready first, so the house and the companions appear together.
        _ = await view.prepare([scene])
        greet()
        ready=true
    }
    private static func puff(_ colours:[UIColor],_ stops:[CGFloat],drop:Bool)->UIImage {
        let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=false;f.preferredRange = .standard
        return UIGraphicsImageRenderer(size:CGSize(width:64,height:drop ? 128:64),format:f).image{r in
            guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colours.map(\.cgColor) as CFArray,locations:stops) else{return}
            let c=r.cgContext
            if drop {
                let p=UIBezierPath()
                p.move(to:CGPoint(x:32,y:4))
                p.addCurve(to:CGPoint(x:32,y:124),controlPoint1:CGPoint(x:36,y:48),controlPoint2:CGPoint(x:66,y:112))
                p.addCurve(to:CGPoint(x:32,y:4),controlPoint1:CGPoint(x:-2,y:112),controlPoint2:CGPoint(x:28,y:48))
                p.addClip()
                c.drawRadialGradient(g,startCenter:CGPoint(x:32,y:98),startRadius:0,endCenter:CGPoint(x:32,y:78),endRadius:76,options:[.drawsAfterEndLocation])
            } else {
                c.drawRadialGradient(g,startCenter:CGPoint(x:32,y:32),startRadius:0,endCenter:CGPoint(x:32,y:32),endRadius:32,options:[])
            }
        }
    }
    private static let flame=puff([UIColor(red:1,green:0.98,blue:0.82,alpha:1),UIColor(red:1,green:0.74,blue:0.26,alpha:1),UIColor(red:0.95,green:0.32,blue:0.08,alpha:0.75),UIColor(red:0.8,green:0.15,blue:0.02,alpha:0)],[0,0.35,0.72,1],drop:true)
    private static let halo=puff([UIColor(red:1,green:0.62,blue:0.22,alpha:0.55),UIColor(red:1,green:0.45,blue:0.12,alpha:0.16),UIColor(red:1,green:0.4,blue:0.1,alpha:0)],[0,0.4,1],drop:false)
    private static let cloud=puff([UIColor(white:1,alpha:0.55),UIColor(white:1,alpha:0.20),UIColor(white:1,alpha:0)],[0,0.5,1],drop:false)
    private func spark(_ image:UIImage,_ w:CGFloat,_ h:CGFloat,foot:Bool)->SCNNode {
        let g=SCNPlane(width:w,height:h),m=SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents=image
        m.blendMode = .add
        m.writesToDepthBuffer=false
        m.isDoubleSided=true
        g.materials=[m]
        let n=SCNNode(geometry:g)
        n.castsShadow=false
        // The foot of a flame stays on its wick when it stretches.
        if foot {n.pivot=SCNMatrix4MakeTranslation(0,Float(-h*0.42),0)}
        let face=SCNBillboardConstraint()
        face.freeAxes = .Y
        n.constraints=[face]
        return n
    }
    private func vapour(_ rate:CGFloat,_ size:CGFloat,_ rise:CGFloat,_ life:CGFloat,_ alpha:CGFloat)->SCNParticleSystem {
        let p=SCNParticleSystem()
        p.birthRate=rate
        p.particleLifeSpan=life
        p.particleLifeSpanVariation=life*0.2
        p.particleImage=Self.cloud
        p.particleSize=size
        p.particleVelocity=rise
        p.particleVelocityVariation=rise*0.25
        p.emittingDirection=SCNVector3(0,1,0)
        p.spreadingAngle=6
        p.particleColor=UIColor(white:0.92,alpha:alpha)
        p.isLightingEnabled=false
        p.blendMode = .alpha
        let grow=CAKeyframeAnimation()
        grow.values=[0.5,1.6,3.4] as [NSNumber]
        let fade=CAKeyframeAnimation()
        fade.values=[0,1,0.5,0] as [NSNumber]
        p.propertyControllers=[.size:SCNParticlePropertyController(animation:grow),.opacity:SCNParticlePropertyController(animation:fade)]
        return p
    }
    private func lamps(_ m:HomeModel) {
        for a in m.anchors["flame"] ?? [] {
            let hold=SCNNode(),fire=spark(Self.flame,0.055,0.13,foot:true),halo=spark(Self.halo,0.62,0.62,foot:false)
            hold.simdPosition=a.at
            fire.position.y=Float(-0.045)
            hold.addChildNode(halo);hold.addChildNode(fire)
            scene.rootNode.addChildNode(hold)
            flames.append(hold)
        }
        if let a=m.anchors["smoke"]?.first {
            smoke.simdPosition=a.at
            smoke.addParticleSystem(vapour(5,0.030,0.13,4.2,0.34))
            scene.rootNode.addChildNode(smoke)
        }
        if let a=m.anchors["steam"]?.first {
            steam.simdPosition=a.at
            steam.addParticleSystem(vapour(7,0.16,0.42,2.8,0.30))
            scene.rootNode.addChildNode(steam)
        }
        if let a=m.anchors["fire"]?.first {
            for (dx,dz,s) in [(-0.13,0.02,0.8),(0.0,0.08,1.1),(0.14,0.0,0.9),(0.05,-0.08,0.7)] {
                let n=spark(Self.flame,CGFloat(0.17*s),CGFloat(0.34*s),foot:true)
                n.simdPosition=a.at+SIMD3(Float(dx),-0.04,Float(dz))
                scene.rootNode.addChildNode(n)
                embers.append(n)
            }
            let h=spark(Self.halo,1.7,1.2,foot:false)
            h.simdPosition=a.at+SIMD3(0,0.05,0.2)
            scene.rootNode.addChildNode(h)
            embers.append(h)
        }
    }

    // MARK: The day and the family
    /// Everything that follows the calendar. Called again every minute.
    func live(_ moment:HomeMoment,_ weather:HomeWeather,rite people:Bool,letters:Int) {
        light=moment.light.under(weather)
        self.weather=weather
        lit=people || moment.worship || moment.fireworks
        let v=moment.sun
        sun.position=SCNVector3(Float(v.x)*18,Float(v.y)*18,Float(v.z)*18-1)
        sun.look(at:SCNVector3(0,1,-0.5))
        groups["tet"]?.isHidden = !moment.festive
        groups["pot"]?.isHidden = !moment.cooking
        steam.isHidden = !moment.cooking
        for n in embers {n.isHidden = !moment.cooking}
        for n in flames {n.isHidden = !lit}
        smoke.isHidden = !lit
        if let flag=groups["flag"] {flag.eulerAngles.x=letters>0 ? 0:Float.pi/2}
        if let model=model {
            if abs(moment.bloom-bloomed)>0.004 {
                bloomed=moment.bloom
                blossom.childNodes.forEach{$0.removeFromParentNode()}
                for (name,colour) in [("peach",0xF48FB0),("apricot",0xFFD23C)] {
                    guard let mesh=HomeModel.blossoms(model.flowers[name] ?? [],bloomed,colour) else{continue}
                    mesh.materials=[look.material("petal")]
                    blossom.addChildNode(SCNNode(geometry:mesh))
                }
                glow=nil
            }
            if dated != moment.day.id,let a=model.anchors["calendar"]?.first {
                dated=moment.day.id
                leaf.childNodes.forEach{$0.removeFromParentNode()}
                look.forget("leaf")
                let mesh=HomeModel.panel(a,SIMD4(0.10,0.75,0.05,0.05))
                mesh.materials=[look.picture(HomePrint.leaf(moment.day),owner:"leaf")]
                leaf.addChildNode(SCNNode(geometry:mesh))
                glow=nil
            }
        }
        shine()
        let party=moment.fireworks
        if party != dancing {
            dancing=party
            if party {crowd.command(6)}
        }
    }
    func fill(_ things:HomeThings) {
        guard let model=model else{return}
        keepsakes.childNodes.forEach{$0.removeFromParentNode()}
        rite.childNodes.forEach{$0.removeFromParentNode()}
        look.forget("things")
        func hang(_ image:UIImage,_ a:HomeModel.Anchor,_ light:SIMD4<Float>,on parent:SCNNode,cut:Bool,lift:Float=0.004) {
            let shape=Float(image.size.width/max(1,image.size.height))
            let mesh=HomeModel.panel(a,light,lift:lift,fit:cut ? shape:nil)
            mesh.materials=[look.picture(image,owner:"things")]
            let n=SCNNode(geometry:mesh)
            n.castsShadow=false
            parent.addChildNode(n)
        }
        for (image,a) in zip(things.photos,model.anchors["photo"] ?? []) {
            // A dark wooden frame and a pale edge around every photo.
            hang(HomePrint.wood,a.wider(0.07),SIMD4(0.14,0.85,0.05,0.06),on:keepsakes,cut:false,lift:0.004)
            hang(HomePrint.card,a.wider(0.035),SIMD4(0.14,0.85,0.05,0.06),on:keepsakes,cut:false,lift:0.008)
            hang(image,a,SIMD4(0.14,0.85,0.05,0.06),on:keepsakes,cut:true,lift:0.012)
        }
        for (face,a) in zip(things.faces,model.anchors["kin"] ?? []) {hang(HomePrint.medal(face),a,SIMD4(0.62,0.06,0.01,0.30),on:keepsakes,cut:false,lift:0.01)}
        let seats=model.anchors["portrait"] ?? []
        // One person stands in the middle, two stand at the sides.
        let order=things.remembered.count==2 ? [0,1]:[2,0,1],candle=SIMD4<Float>(0.10,0.55,0.75,0.05)
        if let icon=things.icon,let middle=seats.last {
            // The sacred picture takes the middle and hangs higher. The family stands at its sides, a little lower.
            let spot=HomeModel.Anchor(at:middle.at+SIMD3(0,0.04,0),yaw:middle.yaw,wide:0.464,high:0.58)
            hang(HomePrint.wood,spot.wider(0.05),candle,on:rite,cut:false,lift:0.03)
            hang(HomePrint.gilt,spot.wider(0.022),candle,on:rite,cut:false,lift:0.034)
            hang(icon,spot,candle,on:rite,cut:true,lift:0.038)
            let crowded=things.remembered.count>2
            let places:[Float]=crowded ? [-0.42,0.42,-0.70]:[-0.55,0.55]
            for (face,x) in zip(things.remembered,places) {
                let seat=HomeModel.Anchor(at:middle.at+SIMD3(x,-0.07,0),yaw:middle.yaw,wide:crowded ? 0.235:0.30,high:crowded ? 0.313:0.40)
                hang(HomePrint.portrait(face),seat,candle,on:rite,cut:false,lift:0.03)
            }
        } else {
            for (face,i) in zip(things.remembered,order) where seats.indices.contains(i) {
                hang(HomePrint.portrait(face),seats[i],candle,on:rite,cut:false,lift:0.03)
            }
        }
        glow=nil
        shine()
    }
    private func shine() {
        guard ready || model != nil else{return}
        let open=light.sky+flash*0.9,ground=light.low+flash*0.35
        let candle=lit ? 1.0:0.0
        let g=HomeLook.Glow(sky:open,low:ground,lamp:HomeLight.linear(0xFFC98A,light.lamp),candle:HomeLight.linear(0xFFA552,1.15*candle),
                            lantern:HomeLight.linear(0xFFB468,light.lantern),far:HomeLight.ray(light.field),shine:light.shine,wet:weather.rain)
        guard g != glow else{return}
        glow=g
        look.shine(g)
        let strong=max(0.001,light.sun.max())
        sun.light?.intensity=CGFloat(strong*1000)
        let c=light.sun/strong
        func back(_ v:Double)->CGFloat {CGFloat(v<=0.0031308 ? v*12.92:1.055*pow(v,1/2.4)-0.055)}
        sun.light?.color=UIColor(red:back(c.x),green:back(c.y),blue:back(c.z),alpha:1)
        // The companions have their own lamps, turned down with the day.
        let day=min(1,(open*Tint(0.3,0.5,0.2)).sum()/0.6)
        crowd.shine(CGFloat(0.34+0.66*day),light.lantern>0.9 ? 4300:(light.lantern>0.2 ? 4900:6200))
        scene.lightingEnvironment.intensity=CGFloat(0.34+0.38*day)
    }

    // MARK: Companions
    /// They wait inside and run out into the yard, one after the other.
    func greet() {
        guard !still else{return}
        runs=[]
        for (i,m) in crowd.members.enumerated() where !m.asleep {
            let door=local(SIMD3(Float(i-1)*0.45,0,-1.9-0.3*Float(i)))
            m.motion.x=Double(door.x-m.spot.x);m.motion.z=Double(door.z-m.spot.z)
            m.motion.trigger(4)
            m.motion.goal=m.motion.x;m.motion.depth=m.motion.z
            runs.append(0.5+0.45*Double(i))
        }
    }
    private func send(_ m:PetCrowd.Member,_ x:Double,_ z:Double) {
        m.motion.trigger(4)
        m.motion.goal=x;m.motion.depth=z
    }
    private static func floor(_ z:Float)->Float {
        if z<0.52 {return 0.32}
        return z<1.30 ? 0.32*(1.30-z)/0.78:0
    }
    private func pets(_ dt:Double) {
        var k=0
        for m in crowd.members where !m.asleep {
            if k<runs.count {
                if runs[k]>0 {
                    runs[k]-=dt
                    if runs[k]<=0 {send(m,0,0)}
                }
                k+=1
            }
            // A long way takes longer than the two seconds of one call.
            if m.motion.action==4 && hypot(m.motion.goal-m.motion.x,m.motion.depth-m.motion.z)>0.05 {m.motion.hold(1.0)}
            let z=Self.yard.z+Self.scale*(m.spot.z+Float(m.motion.z))
            m.spot.y=Self.floor(z)/Self.scale
            if dancing && m.motion.action==0 {m.motion.trigger(6)}
        }
        crowd.update(dt,watching:place == .yard || place == .letters ? camera.position:nil)
    }

    // MARK: Time
    func run(_ on:Bool,still:Bool) {
        self.still=still
        crowd.still=still
        if !on {link?.invalidate();link=nil;return}
        guard link==nil else{return}
        last=0
        let timer=CADisplayLink(target:self,selector:#selector(frame(_:)))
        timer.add(to:.main,forMode:.common)
        link=timer
        pace()
    }
    private func pace() {
        saving=PowerSense.shared.saving
        #if targetEnvironment(simulator)
        link?.preferredFramesPerSecond=12
        #else
        let rate=Float(PowerSense.shared.rate(30))
        link?.preferredFrameRateRange=CAFrameRateRange(minimum:rate/2,maximum:rate,preferred:rate)
        #endif
    }
    func close() {
        run(false,still:true)
        view.scene=nil
    }
    func go(_ next:HomePlace) {
        guard next != place else{return}
        place=next
        turn=0;lift=0;zoom=1
        walking=true
    }
    @objc private func frame(_ timer:CADisplayLink) {
        guard view.window != nil,view.bounds.height>0 else{last=0;return}
        if saving != PowerSense.shared.saving {pace()}
        let dt=last==0 ? 1/60.0:min(0.085,timer.timestamp-last)
        let first=last==0
        last=timer.timestamp
        clock+=dt
        SCNTransaction.begin()
        SCNTransaction.animationDuration=0
        walk(still || first ? 1:1-exp(-2.6*dt))
        flicker()
        flash=dancing ? (flashing?(Date()) ?? Tint(repeating:0)):Tint(repeating:0)
        shine()
        SCNTransaction.commit()
        pets(dt)
        view.setNeedsDisplay()
    }
    private func walk(_ k:Double) {
        let to=place.view,k=Float(k)
        let shape=Float(view.bounds.width/max(1,view.bounds.height))
        // The width has to fit on every phone, so a slim screen steps back.
        let reach=to.wide/2/tan(19*Float.pi/180)/max(0.3,shape)
        let way=to.eye-to.at,far=max(simd_length(way)*0.55,reach)/zoom
        let flat=atan2(way.x,way.z)+turn,rise=asin(way.y/simd_length(way))+lift
        let goal=to.at+SIMD3(sin(flat)*cos(rise),sin(rise),cos(flat)*cos(rise))*far
        eye+=(goal-eye)*k
        at+=(to.at-at)*k
        camera.simdPosition=eye
        camera.simdLook(at:at)
        let d=at-eye,pitch=asin(d.y/max(0.01,simd_length(d)))
        horizon=CGFloat(0.5+tan(pitch)/tan(19*Float.pi/180)/2)
        heading=Double(atan2(-d.x,-d.z))
        if walking && simd_length(goal-eye)<0.25 {
            walking=false
            arrived?(place)
        }
    }
    private func flicker() {
        let live = !still
        for (i,n) in flames.enumerated() where !n.isHidden {
            let t=clock*7+Double(i)*2.1
            let s=live ? 1+0.10*sin(t)+0.07*sin(t*2.7+1):1
            n.childNodes.last?.scale=SCNVector3(Float(2-s),Float(s),1)
            n.childNodes.first?.opacity=CGFloat(live ? 0.82+0.12*sin(t*1.3):0.85)
        }
        for (i,n) in embers.enumerated() where !n.isHidden {
            let t=clock*9+Double(i)*1.7
            let s=live ? 1+0.18*sin(t)+0.12*sin(t*2.3):1
            n.scale=SCNVector3(1,Float(s),1)
        }
        if live && !flames.isEmpty {
            for f in embers.suffix(1) {f.opacity=CGFloat(0.7+0.2*sin(clock*11))}
        }
        if live,let lanterns=groups["tet"],!lanterns.isHidden {lanterns.eulerAngles.z=Float(0.0025*sin(clock*0.9))}
    }

    // MARK: Fingers
    private func shows(_ a:HomeModel.Anchor,_ point:CGPoint)->CGFloat? {
        let across=SIMD3<Float>(cos(a.yaw),0,-sin(a.yaw))*(a.wide/2),up=SIMD3<Float>(0,a.high/2,0)
        func on(_ p:SIMD3<Float>)->CGPoint {
            let q=view.projectPoint(SCNVector3(p.x,p.y,p.z))
            return CGPoint(x:CGFloat(q.x),y:CGFloat(q.y))
        }
        let l=on(a.at-across),r=on(a.at+across),t=on(a.at+up),b=on(a.at-up)
        let w=max(44,abs(r.x-l.x)),h=max(44,abs(b.y-t.y)),m=CGPoint(x:(l.x+r.x)/2,y:(t.y+b.y)/2)
        let dx=abs(point.x-m.x)/(w/2),dy=abs(point.y-m.y)/(h/2)
        return max(dx,dy)<=1 ? hypot(dx,dy):nil
    }
    @objc private func tap(_ g:UITapGestureRecognizer) {
        let point=g.location(in:view)
        if place == .yard || place == .letters,let hit=crowd.touch(point,in:view) {
            Feel.pet(crowd.members[hit.index].rig.kind,crowd.feel(hit.index,hit.part))
            return
        }
        guard let model=model else{return}
        let doors:[(HomePlace,[String])]=[(.altar,["altar"]),(.photos,["photo"]),(.letters,["mail"]),(.tree,["kin","tree"]),(.stories,["radio","calendar"]),(.chest,["chest"])]
        var best:(HomePlace,CGFloat)?
        for (to,names) in doors where place == .yard || place==to {
            for a in names.flatMap({model.anchors[$0] ?? []}) {
                if let d=shows(a,point),d<(best?.1 ?? 9) {best=(to,d)}
            }
        }
        if let (to,_)=best {
            Feel.tick()
            if place==to {opened?(to)} else {go(to)}
            return
        }
        guard place == .yard,let spot=ground(point) else{return}
        // The companions follow the finger around the yard, but not into the pond.
        let x=max(-0.9,min(1.9,spot.x)),z=max(1.7,min(5.2,spot.y))
        for (i,m) in crowd.members.enumerated() where !m.asleep {
            let goal=local(SIMD3(Float(x)+Float(i-1)*0.5,0,Float(z)+(i==1 ? 0.25:0)))
            send(m,Double(goal.x-m.spot.x),Double(goal.z-m.spot.z))
        }
        Feel.tick()
    }
    private func ground(_ point:CGPoint)->CGPoint? {
        let a=view.unprojectPoint(SCNVector3(Float(point.x),Float(point.y),0)),b=view.unprojectPoint(SCNVector3(Float(point.x),Float(point.y),1))
        guard a.y-b.y>0.0001 else{return nil}
        let k=a.y/(a.y-b.y),z=a.z+(b.z-a.z)*k
        guard z>0.8,z<11 else{return nil}
        return CGPoint(x:CGFloat(a.x+(b.x-a.x)*k),y:CGFloat(z))
    }
    @objc private func pan(_ g:UIPanGestureRecognizer) {
        let d=g.translation(in:view)
        g.setTranslation(.zero,in:view)
        let wide:Float=place == .yard ? 0.62:0.30
        turn=max(-wide,min(wide,turn-Float(d.x)*0.0042))
        lift=max(-0.13,min(place == .yard ? 0.42:0.18,lift+Float(d.y)*0.0032))
    }
    @objc private func pinch(_ g:UIPinchGestureRecognizer) {
        if g.state == .began {pinched=zoom}
        zoom=max(0.82,min(2.1,pinched*Float(g.scale)))
    }
}

/// Small pictures drawn for the house.
enum HomePrint {
    private static func canvas(_ w:CGFloat,_ h:CGFloat,opaque:Bool=true,_ draw:(CGContext)->Void)->UIImage {
        let f=UIGraphicsImageRendererFormat()
        f.scale=1;f.opaque=opaque;f.preferredRange = .standard
        return UIGraphicsImageRenderer(size:CGSize(width:w,height:h),format:f).image{draw($0.cgContext)}
    }
    private static func write(_ text:String,_ box:CGRect,_ size:CGFloat,_ colour:UIColor,_ weight:UIFont.Weight = .bold) {
        let base=UIFont.systemFont(ofSize:size,weight:weight)
        let font=UIFont(descriptor:base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor,size:size)
        let p=NSMutableParagraphStyle()
        p.alignment = .center
        p.lineBreakMode = .byTruncatingTail
        (text as NSString).draw(in:box,withAttributes:[.font:font,.foregroundColor:colour,.paragraphStyle:p])
    }
    /// A black and white photo in a colour format, which every graphics chip accepts.
    static func plain(_ image:UIImage)->UIImage {
        canvas(max(1,image.size.width),max(1,image.size.height)){_ in image.draw(at:.zero)}
    }
    private static let ink=UIColor(red:0.20,green:0.14,blue:0.10,alpha:1),red=UIColor(red:0.76,green:0.17,blue:0.12,alpha:1),paper=UIColor(red:0.98,green:0.95,blue:0.88,alpha:1)
    /// Today's leaf of the calendar on the wall.
    static func leaf(_ d:Day)->UIImage {
        canvas(272,400){c in
            paper.setFill();c.fill(CGRect(x:0,y:0,width:272,height:400))
            let tone=d.week==6 || !d.holiday.isEmpty ? red:UIColor(red:0.08,green:0.36,blue:0.30,alpha:1)
            red.setFill();c.fill(CGRect(x:0,y:0,width:272,height:62))
            write("THÁNG \(d.m)",CGRect(x:6,y:13,width:260,height:40),29,.white)
            write(String(d.d),CGRect(x:0,y:62,width:272,height:180),146,tone)
            write(weekdays[d.week],CGRect(x:6,y:240,width:260,height:40),27,tone)
            UIColor(white:0.4,alpha:0.4).setFill();c.fill(CGRect(x:34,y:288,width:204,height:2))
            write("Âm lịch",CGRect(x:6,y:296,width:260,height:30),21,ink,.regular)
            write(d.lunar,CGRect(x:6,y:324,width:260,height:52),39,ink)
        }
    }
    private static func paint(_ face:HomeThings.Face,_ box:CGRect,_ c:CGContext) {
        if let image=face.image {
            let k=max(box.width/image.size.width,box.height/image.size.height)
            let w=image.size.width*k,h=image.size.height*k
            image.draw(in:CGRect(x:box.midX-w/2,y:box.minY+(box.height-h)*0.3,width:w,height:h))
        } else {
            UIColor(red:0.86,green:0.74,blue:0.55,alpha:1).setFill();c.fill(box)
            let first=face.name.split(separator:" ").last.map{String($0.prefix(1)).uppercased()} ?? "?"
            write(first,CGRect(x:box.minX,y:box.midY-box.height*0.33,width:box.width,height:box.height*0.7),box.height*0.52,ink)
        }
    }
    static let wood=canvas(16,16){c in UIColor(red:0.27,green:0.14,blue:0.08,alpha:1).setFill();c.fill(CGRect(x:0,y:0,width:16,height:16))}
    static let gilt=canvas(16,16){c in UIColor(red:0.86,green:0.65,blue:0.28,alpha:1).setFill();c.fill(CGRect(x:0,y:0,width:16,height:16))}
    static let card=canvas(16,16){c in paper.setFill();c.fill(CGRect(x:0,y:0,width:16,height:16))}
    /// A round picture with its name, hanging in the family tree.
    static func medal(_ face:HomeThings.Face)->UIImage {
        canvas(256,256,opaque:true){c in
            UIColor(red:0.42,green:0.24,blue:0.12,alpha:1).setFill();c.fill(CGRect(x:0,y:0,width:256,height:256))
            UIColor(red:0.88,green:0.68,blue:0.32,alpha:1).setFill();c.fill(CGRect(x:8,y:8,width:240,height:240))
            let box=CGRect(x:16,y:16,width:224,height:176)
            c.saveGState();c.clip(to:box);paint(face,box,c);c.restoreGState()
            paper.setFill();c.fill(CGRect(x:16,y:192,width:224,height:48))
            let short=face.name.split(separator:" ").suffix(2).joined(separator:" ")
            write(short,CGRect(x:18,y:197,width:220,height:40),short.count>11 ? 24:29,ink)
        }
    }
    /// The framed portrait on the altar.
    static func portrait(_ face:HomeThings.Face)->UIImage {
        canvas(384,512){c in
            UIColor(red:0.23,green:0.11,blue:0.06,alpha:1).setFill();c.fill(CGRect(x:0,y:0,width:384,height:512))
            UIColor(red:0.86,green:0.65,blue:0.28,alpha:1).setFill();c.fill(CGRect(x:16,y:16,width:352,height:480))
            paper.setFill();c.fill(CGRect(x:26,y:26,width:332,height:460))
            let box=CGRect(x:44,y:44,width:296,height:356)
            c.saveGState();c.clip(to:box);paint(face,box,c);c.restoreGState()
            write(face.name,CGRect(x:32,y:418,width:320,height:50),face.name.count>16 ? 25:32,ink)
        }
    }
}
