import SceneKit
#if os(macOS)
import AppKit
private typealias UIColor=NSColor
private typealias UIFont=NSFont
#else
import UIKit
#endif

private func xyz(_ x:Double,_ y:Double,_ z:Double)->SCNVector3 {
    #if os(macOS)
    return SCNVector3(CGFloat(x),CGFloat(y),CGFloat(z))
    #else
    return SCNVector3(Float(x),Float(y),Float(z))
    #endif
}

/// Which evolution aura a companion wears. Element 0 is off, level follows the evolution stage.
struct AuraLook:Hashable {
    var element:Int
    var level:Int
    var visible:Bool {element>0 && level>0}
}

final class CompanionRig {
    let scene=SCNScene()
    let camera=SCNNode()
    private let root=SCNNode(),body=SCNNode(),head=SCNNode(),shadow=SCNNode()
    private var eyes=[SCNNode](),ears=[SCNNode](),legs=[SCNNode](),tail=[SCNNode]()
    private let ball=SCNNode(),dish=SCNNode()
    #if !os(macOS)
    private let flair:PawFlair
    private let aura:PawAura
    func place(on parent:SCNNode) {
        for n in [root,shadow,ball,dish,flair.node,aura.node] {
            n.removeFromParentNode()
            parent.addChildNode(n)
        }
    }
    func contains(_ node:SCNNode)->Bool {
        var current:SCNNode?=node
        while let n=current {
            if n === root {return true}
            current=n.parent
        }
        return false
    }
    #endif
    let kind:Int
    private var growth=0
    private var trick=0
    private let milk=0xfff0d4,coffee=0x361c21,pink=0xfd948f
    private var materials=[Int:SCNMaterial]()
    private func surface(_ rgb:Int)->SCNMaterial {
        if let m=materials[rgb] {return m}
        let m=SCNMaterial()
        m.name=String(rgb)
        m.diffuse.contents=UIColor(red:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
        m.lightingModel = .blinn
        m.specular.contents=UIColor(white:rgb==coffee ? 0.52:0.055,alpha:1)
        m.shininess=0.35
        materials[rgb]=m
        return m
    }
    @discardableResult private func oval(_ parent:SCNNode,_ color:Int,_ x:Double,_ y:Double,_ z:Double,_ a:Double,_ b:Double,_ d:Double)->SCNNode {
        let mesh=SCNSphere(radius:1)
        mesh.segmentCount=max(a,b,d)>0.3 ? 32:16
        mesh.firstMaterial=surface(color)
        let node=SCNNode(geometry:mesh)
        node.position=xyz(x,y,z)
        node.scale=xyz(a,b,d)
        parent.addChildNode(node)
        return node
    }
    private func earTip(_ ear:SCNNode,_ color:Int,_ size:Double,_ z:Double){
        #if os(macOS)
        // Rounded ear cross-sections for the offline orthographic renderer.
        for i in 0..<9 {
            let u=Double(i)/8
            oval(ear,color,0,0.53*u*size,z,0.33*size*(1-0.78*u),0.105*size,0.104*size)
        }
        #else
        let shape=UIBezierPath()
        shape.move(to:CGPoint(x:-0.34,y:0))
        shape.addQuadCurve(to:CGPoint(x:-0.07,y:0.52),controlPoint:CGPoint(x:-0.30,y:0.35))
        shape.addQuadCurve(to:CGPoint(x:0.08,y:0.52),controlPoint:CGPoint(x:0,y:0.63))
        shape.addQuadCurve(to:CGPoint(x:0.34,y:0),controlPoint:CGPoint(x:0.30,y:0.35))
        shape.close()
        let mesh=SCNShape(path:shape,extrusionDepth:0.13)
        mesh.chamferRadius=0.05
        mesh.firstMaterial=surface(color)
        let node=SCNNode(geometry:mesh)
        node.scale=xyz(size,size,size)
        node.position=xyz(0,0,z)
        ear.addChildNode(node)
        #endif
    }
    init(kind:Int,look:AuraLook?=nil) {
        self.kind=kind
        #if !os(macOS)
        let worn=look ?? AuraLook.current(kind)
        flair=PawFlair(kind:kind,print:worn.visible ? worn.base:nil)
        aura=PawAura(worn)
        #endif
        let fur=[0xf49940,0xd98034,0xfff9f1][kind]
        let dark=[0xa74b1e,0xa35521,0xe9dcd1][kind]
        let baseScarf=[0x15a48b,0xe23937,0xfbb133][kind]
        #if os(macOS)
        let costume=0
        #else
        let heartCount=PetHome.read(kind).points
        growth=look?.level ?? AuraLook.rank(heartCount)
        trick=min(growth,UserDefaults.standard.integer(forKey:"pet.trick"))
        let scale=0.82+Double(growth)*0.062
        root.scale=xyz(scale,scale,scale)
        let costume=min(3,max(0,UserDefaults.standard.integer(forKey:"atelier.costume")))
        #endif
        let scarf=[baseScarf,0xc62038,0x237de0,0x904abf][costume]
        let stage=scene.rootNode
        stage.addChildNode(root)
        root.addChildNode(body)
        body.addChildNode(head)
        stage.addChildNode(shadow)
        oval(shadow,0x091f1e,0,0.005,0,0.71,0.018,0.81).opacity=0.23
        oval(body,fur,0,0.86,-0.16,0.62,0.59,0.91)
        oval(body,milk,0,0.83,0.41,0.48,0.47,0.35)
        head.position=xyz(0,1.63,0.43)
        oval(head,fur,0,0,0,0.87,0.77,0.72)
        oval(body,scarf,0,1.13,0.33,0.65,0.16,0.57)
        #if !os(macOS)
        if growth>0 {
            for side in [-1.0,1.0] {oval(head,0xffa994,side*0.48,0.01,0.57,0.12,0.066,0.05)}
        }
        if growth>=2 {
            oval(head,0xffc647,0.29,0.71,0.25,0.19,0.065,0.14)
            for i in 0..<growth {oval(head,0xffce52,0.19+Double(i)*0.10,0.78,0.25,0.048,0.12,0.05)}
        }
        if costume>0 {
            for sign in [-1.0,1.0] {
                let knot=oval(body,scarf,sign*0.16,1.02,0.89,0.18,0.135,0.086)
                knot.eulerAngles.z=xyz(0,0,sign*0.36).z
            }
        }
        #endif
        oval(body,0xffc647,0,1.02,0.96,0.102,0.104,0.06)
        if kind==1 {oval(head,milk,0,0.24,0.588,0.125,0.39,0.107)}
        if kind==0 {
            for i in -1...1 {
                oval(head,dark,Double(i)*0.18,0.49,0.515-abs(Double(i))*0.03,0.06,0.19,0.047).eulerAngles.x = -0.65
            }
        }
        for sign in [-1.0,1.0] {
            let ear=SCNNode()
            ear.position=xyz(sign*0.49,0.39,-0.07)
            head.addChildNode(ear);ears.append(ear)
            if kind==2 {
                oval(ear,fur,0,0.42,0,0.214,0.62,0.16)
                oval(ear,pink,0,0.47,0.099,0.126,0.47,0.073)
                if sign>0 {
                    for k in 0..<5 {
                        let a=Double(k)*1.25664
                        oval(ear,0xffce47,0.125*cos(a),0.14+0.125*sin(a),0.32,0.088,0.09,0.065)
                    }
                    oval(ear,0xff961c,0,0.14,0.37,0.08,0.08,0.07)
                }
            } else {
                earTip(ear,fur,kind==1 ? 1.22:1.06,0)
                earTip(ear,pink,kind==1 ? 0.85:0.71,0.095)
            }
            oval(head,milk,sign*0.17,-0.225,0.587,0.318,0.235,0.20)
            oval(head,pink,sign*0.535,-0.146,0.55,0.113,0.056,0.034)
            let eye=SCNNode()
            eye.position=xyz(sign*0.342,0.052,0.641)
            eye.simdEulerAngles.y=Float(sign*0.28)
            head.addChildNode(eye);eyes.append(eye)
            oval(eye,coffee,0,0,0,0.138,0.163,0.07)
            oval(eye,0x100e17,0,0.019,0.028,0.12,0.127,0.058)
            oval(eye,0xffffff,-0.035,0.062,0.085,0.046,0.046,0.016)
            oval(eye,0xffebbe,0.045,-0.055,0.078,0.018,0.018,0.01)
            oval(head,dark,sign*0.365,0.305,0.586,0.088,0.028,0.027).simdEulerAngles.z=Float(-sign*0.25)
            for front in [true,false] {
                let joint=SCNNode()
                joint.position=xyz(sign*0.365,0.72,front ? 0.36:-0.63)
                body.addChildNode(joint);legs.append(joint)
                oval(joint,fur,0,-0.24,0,0.18,0.325,0.19)
                oval(joint,milk,0,-0.56,0.073,0.198,0.16,0.245)
            }
        }
        oval(head,coffee,0,-0.294,0.758,0.114,0.092,0.035)
        oval(head,pink,0,-0.339,0.783,0.074,0.066,0.029)
        oval(head,kind==1 ? coffee:0xc75c58,0,-0.136,0.798,0.113,0.078,0.058)
        var parent=body
        for i in 0..<(kind==2 ? 1:5) {
            let joint=SCNNode()
            joint.position=i==0 ? xyz(0,0.92,-0.97):xyz(0,0.155,-0.085)
            parent.addChildNode(joint);tail.append(joint);parent=joint
            let r=kind==2 ? 0.247:0.126
            oval(joint,kind==2 || i==4 ? milk:(i%2==0 ? fur:dark),0,0.07,-0.04,r,r+0.035,r)
        }
        stage.addChildNode(ball)
        oval(ball,0xffb018,0,0,0,0.193,0.193,0.193)
        oval(ball,milk,0,0,0,0.198,0.047,0.198)
        stage.addChildNode(dish)
        oval(dish,scarf,0,0.116,0,0.39,0.155,0.34)
        for n in 0..<8 {
            let a=Double(n)*0.7854
            oval(dish,0xb16a34,0.2*cos(a),0.25,0.16*sin(a),0.075,0.07,0.075)
        }
        #if !os(macOS)
        stage.addChildNode(flair.node)
        stage.addChildNode(aura.node)
        if let tip=tail.last {aura.light(tail:tip)}
        #endif
        let lens=SCNCamera()
        lens.usesOrthographicProjection=true
        lens.orthographicScale=2.57
        camera.camera=lens
        camera.position=xyz(0,4.5,10)
        camera.look(at:xyz(0,1.64,0))
        stage.addChildNode(camera)
        for (power,point) in [(740,xyz(-4,7,6)),(410,xyz(4,3,-4)),(450,xyz(0,0,0))] {
            let light=SCNLight()
            light.type=power==450 ? .ambient:.directional
            light.intensity=CGFloat(power)
            let node=SCNNode()
            node.light=light;node.position=point;stage.addChildNode(node)
            if power != 450 {node.look(at:xyz(0,0,0))}
        }
    }
    #if os(macOS)
    var portraitNodes:[SCNNode] {[root,ball,dish].filter{!$0.isHidden}}
    #endif
    func pose(_ p:PawMotion,sleep:Bool,still:Bool) {
        let t=p.elapsed
        let eating=p.action==3 && !sleep
        let cuddle=p.action==1 && !sleep
        let wave = !still && !sleep && ((cuddle && p.age>0.27 && p.age<1.6) || p.waving)
        let dancing=p.dancing && !sleep && !still
        let sniff=p.sniffing && !sleep && !still
        let landing:Double = !still && !sleep && p.landing<0.23 ? sin(Double.pi*p.landing/0.23):0
        let turn=min(1,max(0,(p.danceTime-0.36)/0.85))
        let twist=turn*turn*(3-2*turn)*2*Double.pi
        let bounce=abs(sin(p.stridePhase))*p.speed*0.085
        let breath=still ? 0:(sleep ? 0.055:0.035)*sin(t*(sleep ? 2.4:3.6))
        let sway=still ? 0:sin(t*1.35)
        let low:Double=sleep ? -0.38:0
        root.position=xyz(p.x,p.height,p.z)
        let spin=trick==2 && !still && !sleep ? min(1.0,max(0.0,p.height))*Double.pi:0
        root.eulerAngles=xyz(0,p.yaw+spin+(dancing && kind==0 ? twist:0),0)
        shadow.position=xyz(p.x,0,p.z)
        shadow.opacity=CGFloat(1-0.58*p.height)
        let press=0.15*landing
        body.scale=xyz(1+press*0.53,1-press,1+press*0.5)
        let swayDance=dancing ? 0.19*sin(p.danceTime*12):0
        body.eulerAngles=xyz(sniff ? 0.23:0,0,swayDance)
        body.position=xyz(0,low+bounce+breath,0)
        let nod=eating ? 0.36+0.065*sin(t*13):(sniff ? 0.28+0.085*sin(t*11):0)
        head.position=xyz(0,sleep ? 1.2:1.63-nod,eating ? 0.79:0.43)
        let tilt:Double=cuddle ? (trick==1 ? 0.52:0.27):(wave ? 0.29:0.08*sway)
        let pitch:Double=sleep ? 0.32:(eating ? 0.72:(sniff ? 0.38:-0.085+breath))
        head.eulerAngles=xyz(pitch,0.27*sway-p.yaw*0.19,tilt-swayDance)
        let blink=t.truncatingRemainder(dividingBy:4.1)
        let shut=sleep || (cuddle && !wave) || (!still && blink>3.9)
        for eye in eyes {eye.scale=xyz(1,shut ? 0.085:1,1)}
        for (i,ear) in ears.enumerated() {
            let sign:Double=i==0 ? -1:1
            let tilt=kind==2 ? 0.24:0.41
            let flick=still ? 0:sin(t*(trick==3 || dancing ? 14:7)+sign)*(trick==3 || dancing ? 0.26:0.105)
            ear.eulerAngles=xyz(sleep ? 0.5:-0.09-p.speed*0.28,0,-sign*(tilt+flick+(sleep ? 0.4:0)))
        }
        for (i,leg) in legs.enumerated(){
            let phase=p.stridePhase+((i==0 || i==3) ? 0:Double.pi)
            let front=i%2==0
            var angle=0.78*sin(phase)*p.speed
            if sleep {angle=front ? -1.15:1.17}
            else if p.height>0.22 {angle=front ? -0.92:0.81}
            else if (wave || (dancing && kind==1)) && i==2 {angle = -2.22+0.51*sin(t*14)}
            else if dancing && kind==1 && i==0 {angle = -1.44+0.45*cos(t*14)}
            leg.eulerAngles=xyz(angle,0,0)
            leg.simdPosition.y=Float(0.72+(sleep ? 0:0.13*max(0,cos(phase))*p.speed))
        }
        for (i,part) in tail.enumerated(){
            let wag=still || sleep ? 0:sin(t*(cuddle || dancing || kind==1 ? 11:6)-Double(i)*0.37)
            part.eulerAngles=xyz(i==0 ? -0.55:0.19,0,wag*(i==0 ? 0.85:0.23))
        }
        ball.isHidden=p.action != 2 || sleep
        ball.position=xyz(still ? 0.75:p.ballX,still ? 0.24:p.ballY,p.z+1.25)
        ball.eulerAngles=xyz(0,0,still ? 0:p.age*14)
        dish.isHidden = !eating
        dish.position=xyz(p.x,0,p.z+1.34)
        #if !os(macOS)
        flair.update(p,asleep:sleep,still:still)
        aura.update(p,asleep:sleep,still:still)
        #endif
    }
}
