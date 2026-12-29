import SceneKit
import UIKit

/// Which evolution aura a companion wears. Element 0 is off, level follows the evolution stage.
struct AuraLook:Hashable {
    var element:Int
    var level:Int
    var visible:Bool {element>0 && level>0}
}

/// The Blender model on its skeleton, with its toys, its light and its effects.
/// PawMotion decides where the companion goes, PawPose how the body carries it.
final class CompanionRig {
    let scene=SCNScene()
    let camera=SCNNode()
    let kind:Int
    let pose:PawPose
    private let orbit=SCNNode(),lamps=SCNNode()
    private let root=SCNNode(),shadow=SCNNode(),ball=SCNNode(),dish=SCNNode()
    private var bones=[SCNNode]()
    private let flair:PawFlair
    private let aura:PawAura
    private let size:Double
    private let trick:Int
    /// Half of the height the camera sees at the companion's place, and the lens it does that with.
    static let reach=2.02
    static let lens=26.0
    private static let middle=1.60
    /// The companion has its own lamps, and the island's sun does not reach it.
    private static let lit=4

    init(kind:Int,look:AuraLook?=nil) {
        self.kind=kind
        let model=PalModel.named(PalModel.names[kind])
        pose=PawPose(kind,model.rest,model.parents,model.eyeYaw)
        let worn=look ?? AuraLook.current(kind)
        flair=PawFlair(kind:kind,print:worn.visible ? worn.base:nil)
        aura=PawAura(worn)
        let growth=look?.level ?? AuraLook.rank(PetHome.read(kind).points)
        trick=min(growth,UserDefaults.standard.integer(forKey:"pet.trick"))
        pose.trick=trick
        size=0.90+Double(growth)*0.033
        let costume=min(3,max(0,UserDefaults.standard.integer(forKey:"atelier.costume")))
        let cloth=PalLook.colour([[0x0f9b86,0xd8322f,0xf2a01e][kind],0xc62038,0x237de0,0x904abf][costume])

        let stage=scene.rootNode
        for n in [root,shadow,ball,dish,flair.node,aura.node,lamps] {stage.addChildNode(n)}
        build(model,cloth,bow:costume>0,crown:growth>=2)
        props(cloth)
        if bones.count>26 {aura.light(tail:bones[26])}

        let ground=SCNPlane(width:2.5,height:2.5)
        let m=SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents=PalLook.shade
        m.writesToDepthBuffer=false
        ground.materials=[m]
        let flat=SCNNode(geometry:ground)
        flat.eulerAngles.x = -.pi/2
        flat.castsShadow=false
        shadow.addChildNode(flat)

        lamp(800,0xfff0dd,SCNVector3(-4.5,7.5,6),casts:true)
        lamp(600,0xffd9b0,SCNVector3(4,5,-6),casts:false)
        PalLook.surround(scene,0.72)

        let lens=SCNCamera()
        lens.fieldOfView=CGFloat(Self.lens)
        lens.projectionDirection = .vertical
        lens.zNear=1;lens.zFar=40
        camera.camera=lens
        let far=Self.reach/tan(Self.lens*Double.pi/360)
        camera.position=SCNVector3(0,Float(far*sin(0.17)),Float(far*cos(0.17)))
        camera.eulerAngles=SCNVector3(-0.17,0,0)
        orbit.position=SCNVector3(0,Float(Self.middle),0)
        orbit.addChildNode(camera)
        stage.addChildNode(orbit)
    }
    private func build(_ model:PalModel,_ cloth:UIColor,bow:Bool,crown:Bool) {
        bones=model.rest.map{_ in SCNNode()}
        for (i,bone) in bones.enumerated() {
            (model.parents[i]<0 ? root:bones[model.parents[i]]).addChildNode(bone)
        }
        place()
        let inverse=model.rest.map{NSValue(scnMatrix4:SCNMatrix4MakeTranslation(Float(-$0.x),Float(-$0.y),Float(-$0.z)))}
        var materials=[String:SCNMaterial]()
        for part in model.parts {
            if part.name=="bow" && !bow {continue}
            if (part.name=="crown" || part.name=="gems") && !crown {continue}
            let material=materials[part.material] ?? PalLook.material(part.material,kind:kind,cloth:cloth)
            materials[part.material]=material
            let mesh=SCNGeometry(sources:part.sources,elements:[part.element])
            mesh.materials=[material]
            let node=SCNNode(geometry:mesh)
            let skin=SCNSkinner(baseGeometry:mesh,bones:bones,boneInverseBindTransforms:inverse,boneWeights:part.weights,boneIndices:part.joints)
            skin.skeleton=bones[0]
            node.skinner=skin
            // The limbs leave the resting box, and a culled ear would blink.
            node.boundingBox=(SCNVector3(-3,-1,-3),SCNVector3(3,5,3))
            node.categoryBitMask=Self.lit
            root.addChildNode(node)
        }
    }
    private func props(_ cloth:UIColor) {
        for part in PalModel.named("Props").parts {
            let mesh=SCNGeometry(sources:part.sources,elements:[part.element])
            mesh.materials=[PalLook.material(part.material,kind:kind,cloth:cloth)]
            let node=SCNNode(geometry:mesh)
            node.categoryBitMask=Self.lit
            (part.name=="ball" ? ball:dish).addChildNode(node)
        }
        ball.isHidden=true;dish.isHidden=true
    }
    private func lamp(_ power:CGFloat,_ tint:Int,_ from:SCNVector3,casts:Bool) {
        let light=SCNLight()
        light.type = .directional
        light.intensity=power
        light.color=PalLook.colour(tint)
        light.categoryBitMask=Self.lit
        if casts {
            light.castsShadow=true
            light.shadowMapSize=CGSize(width:1024,height:1024)
            light.shadowRadius=5
            light.shadowSampleCount=12
            light.shadowColor=UIColor(white:0,alpha:0.55)
        }
        let node=SCNNode()
        node.light=light
        node.position=from
        lamps.addChildNode(node)
        node.look(at:SCNVector3(0,0,0))
    }
    /// Moves the companion into another scene, with its own light.
    func place(on parent:SCNNode,in world:SCNScene,night:Bool) {
        for n in [root,shadow,ball,dish,flair.node,aura.node,lamps] {
            n.removeFromParentNode()
            parent.addChildNode(n)
        }
        let power:CGFloat=night ? 0.62:1
        for n in lamps.childNodes {
            n.light?.castsShadow=false
            n.light?.intensity*=power
        }
        PalLook.surround(world,0.72*power)
    }
    /// Stands among other companions. One of them brings the lamps for all, the others leave theirs behind.
    func stand(on home:SCNNode,lamps stage:SCNNode?) {
        for n in [root,shadow,ball,dish,flair.node,aura.node] {
            n.removeFromParentNode()
            home.addChildNode(n)
        }
        lamps.removeFromParentNode()
        stage?.addChildNode(lamps)
    }
    /// Follows the light of the real room: 1 is a bright living room, 6500 is daylight.
    func shine(_ power:CGFloat,_ kelvin:CGFloat) {
        for (n,full) in zip(lamps.childNodes,[CGFloat(800),600]) {
            n.light?.intensity=full*power
            n.light?.temperature=kelvin
        }
    }
    /// Eyes, head and ears turn to a place of the scene, such as the phone that is filming.
    func watch(_ place:SCNVector3?,_ care:Double) {
        guard let place=place else{pose.reach=0;return}
        let p=root.convertPosition(place,from:nil)
        pose.finger=PawVec(Double(p.x),Double(p.y),Double(p.z))
        pose.reach=care
    }
    /// Turns the camera around the companion. A zoom of 1 shows the whole playground.
    func look(_ turn:Double,_ zoom:Double) {
        orbit.eulerAngles.y=Float(turn)
        camera.camera?.fieldOfView=CGFloat(Self.lens/zoom)
    }
    /// The part of the body under a point of the view, numbered as in PawPose.touch.
    func zone(_ point:CGPoint,in view:SCNView)->Int {
        let line=ray(point,in:view)
        let from=root.convertPosition(line.0,from:nil),to=root.convertPosition(line.1,from:nil)
        let start=PawVec(Double(from.x),Double(from.y),Double(from.z))
        let way=pawUnit(pawSub(PawVec(Double(to.x),Double(to.y),Double(to.z)),start))
        return pose.touch(start,way)
    }
    /// Where the finger floats, in the companion's own space: a little in front of its face.
    func finger(_ point:CGPoint,in view:SCNView)->PawVec {
        let line=ray(point,in:view)
        let from=root.convertPosition(line.0,from:nil),to=root.convertPosition(line.1,from:nil)
        let start=PawVec(Double(from.x),Double(from.y),Double(from.z))
        let way=pawUnit(pawSub(PawVec(Double(to.x),Double(to.y),Double(to.z)),start))
        let face=PawVec(0,pose.rest[2].y+0.2,pose.rest[2].z+0.3)
        let near=max(0.5,pawDot(pawSub(face,start),way)-1.7)
        return pawAdd(start,pawMul(way,near))
    }
    /// The spot on the ground under a point of the view, or nothing above the horizon.
    func ground(_ point:CGPoint,in view:SCNView)->CGPoint? {
        let (a,b)=ray(point,in:view)
        guard a.y-b.y>0.0001 else{return nil}
        let k=a.y/(a.y-b.y)
        return CGPoint(x:CGFloat(a.x+(b.x-a.x)*k),y:CGFloat(a.z+(b.z-a.z)*k))
    }
    private func ray(_ point:CGPoint,in view:SCNView)->(SCNVector3,SCNVector3) {
        let x=Float(point.x),y=Float(point.y)
        return (view.unprojectPoint(SCNVector3(x,y,0)),view.unprojectPoint(SCNVector3(x,y,1)))
    }
    private func place() {
        for (bone,joint) in zip(bones,pose.joints) {
            bone.simdPosition=simd_float3(Float(joint.at.x),Float(joint.at.y),Float(joint.at.z))
            bone.simdOrientation=simd_quatf(ix:Float(joint.turn.x),iy:Float(joint.turn.y),iz:Float(joint.turn.z),r:Float(joint.turn.w))
            bone.simdScale=simd_float3(Float(joint.size.x),Float(joint.size.y),Float(joint.size.z))
        }
    }
    func update(_ p:PawMotion,_ dt:Double,sleep:Bool,still:Bool) {
        // With reduced motion there is no clock, so the pose settles at once.
        for _ in 0..<(still ? 24:1) {pose.update(p,still ? 0.05:dt,sleep,still)}
        place()
        let live = !still && !sleep
        let turn=pawSmooth((p.danceTime-0.36)/0.85)
        let twist=live && p.dancing && kind==0 ? turn*2*Double.pi:0
        let spin=live && trick==2 && p.action==5 ? pawSmooth((p.age-0.16)/0.52)*2*Double.pi:0
        let yaw=p.yaw+twist+spin
        root.position=SCNVector3(Float(p.x),Float(p.height),Float(p.z))
        root.eulerAngles=SCNVector3(0,Float(yaw),0)
        let wide=Float(size*(1+0.5*pose.squash)),tall=Float(size*(1-pose.squash))
        root.scale=SCNVector3(wide,tall,wide)
        shadow.position=SCNVector3(Float(p.x+0.10),0.012,Float(p.z-0.14))
        shadow.eulerAngles.y=Float(yaw)
        let spread=Float(size*(1+0.25*p.height))
        shadow.scale=SCNVector3(spread*0.76,1,spread*0.98)
        shadow.opacity=CGFloat(max(0.2,1-0.75*p.height))

        ball.isHidden=p.action != 2 || sleep
        if !ball.isHidden {
            // Thrown first, then carried back between the teeth.
            let lips=pose.mouth()
            let held=root.convertPosition(SCNVector3(Float(lips.x),Float(lips.y),Float(lips.z)),to:root.parent)
            let k=Float(still ? 0:pawSmooth((p.age-0.62)/0.18))
            let x=Float(still ? 0.95:p.ballX),y=Float(still ? 0.20:p.ballY),z=Float(p.z)+0.75
            ball.position=SCNVector3(x+(held.x-x)*k,y+(held.y-y)*k,z+(held.z-z)*k)
            ball.eulerAngles=SCNVector3(0.4,0,Float(still ? 0:min(0.8,p.age)*14))
        }
        let eating=p.action==3 && !sleep
        dish.isHidden = !eating
        if eating {
            let pop=still ? 1:pawSmooth(p.age/0.22)*(1-pawSmooth((p.age-1.86)/0.14))
            let s=Float(max(0.01,1.22*pop))
            dish.scale=SCNVector3(s,s,s)
            dish.position=SCNVector3(Float(p.x),0,Float(p.z+[1.50,1.74,1.34][kind]*size))
        }
        flair.update(p,asleep:sleep,still:still)
        aura.update(p,asleep:sleep,still:still)
    }
}
