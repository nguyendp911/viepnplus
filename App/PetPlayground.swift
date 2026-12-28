import SwiftUI
import SceneKit

/// The island and the playroom drive the exact same skeleton from one display clock per visible scene.
@MainActor final class PetAnimator:NSObject,UIGestureRecognizerDelegate {
    let rig:CompanionRig
    private weak var view:SCNView?
    private var link:CADisplayLink?
    private var last=0.0
    private var sleep=false
    private var still=false
    private let island:Bool
    private(set) var motion=PawMotion()
    #if targetEnvironment(simulator)
    private let sample=PetFrameProbe()
    #endif
    var serial=0
    var current=0
    /// A touched part of the body, or 0 with the spot on the ground to run to.
    var touch:((Int,CGPoint,Bool)->Void)?
    private var stroking=false,saving=false
    private var turn=0.0,turnPace=0.0,zoom=1.0,pinched=1.0,quiet=0.0
    init(kind:Int,island:Bool=false,look:AuraLook?=nil) {
        self.island=island
        rig=CompanionRig(kind:kind,look:look)
        super.init()
    }
    func attach(_ view:SCNView) {
        self.view=view
        let timer=CADisplayLink(target:self,selector:#selector(frame(_:)))
        timer.isPaused=true
        timer.add(to:.main,forMode:.common)
        link=timer
        pace()
    }
    /// As smooth as the screen allows, and half of that when the phone is hot or low on power.
    private func pace() {
        saving=PowerSense.shared.saving
        #if targetEnvironment(simulator)
        // The simulator draws on the processor. A phone has the graphics chip to go much faster.
        link?.preferredFramesPerSecond=15
        #else
        let rate=Float(PowerSense.shared.rate(island ? 30:60))
        link?.preferredFrameRateRange=CAFrameRateRange(minimum:rate/2,maximum:rate,preferred:rate)
        #endif
    }
    func detach() {
        link?.invalidate();link=nil
        touch=nil;view=nil
    }
    func configure(active:Bool,asleep:Bool,reduced:Bool) {
        if sleep != asleep || still != reduced || !active {last=0}
        sleep=asleep;still=reduced
        link?.isPaused = !active || reduced
        if reduced || asleep || last==0 {step(0)}
    }
    func command(_ action:Int,target:CGPoint = .zero) {
        guard !sleep else{return}
        motion.trigger(action,target:Double(target.x),back:Double(target.y))
        step(0)
    }

    // MARK: Fingers
    func listen(_ v:SCNView) {
        let tap=UITapGestureRecognizer(target:self,action:#selector(PetAnimator.tap(_:)))
        let pan=UIPanGestureRecognizer(target:self,action:#selector(PetAnimator.pan(_:)))
        pan.maximumNumberOfTouches=1
        let pinch=UIPinchGestureRecognizer(target:self,action:#selector(PetAnimator.pinch(_:)))
        let follow=UILongPressGestureRecognizer(target:self,action:#selector(PetAnimator.follow(_:)))
        follow.minimumPressDuration=0.04
        follow.allowableMovement = .greatestFiniteMagnitude
        follow.cancelsTouchesInView=false
        follow.name="follow"
        for g in [tap,pan,pinch,follow] {
            g.delegate=self
            v.addGestureRecognizer(g)
        }
    }
    func zone(at point:CGPoint)->Int {
        guard let v=view else{return 0}
        return rig.zone(point,in:v)
    }
    private func report(_ zone:Int,_ point:CGPoint) {
        guard let v=view else{return}
        switch zone {
        case 4,5:rig.pose.poke(zone-4)
        case 8:rig.pose.palm = -1
        case 9:rig.pose.palm=1
        default:break
        }
        var goal=CGPoint.zero
        if zone==0 {
            guard let spot=rig.ground(point,in:v) else{return}
            goal=CGPoint(x:spot.x/CGFloat(motion.radius),y:spot.y)
        }
        touch?(zone,goal,stroking)
    }
    @objc private func tap(_ g:UITapGestureRecognizer) {
        let point=g.location(in:view)
        report(zone(at:point),point)
    }
    /// Eyes, head and ears turn to the finger for as long as it stays on the glass.
    @objc private func follow(_ g:UILongPressGestureRecognizer) {
        guard let v=view else{return}
        switch g.state {
        case .began,.changed:
            rig.pose.finger=rig.finger(g.location(in:v),in:v)
            rig.pose.reach=1
        default:rig.pose.reach=0
        }
    }
    @objc private func pan(_ g:UIPanGestureRecognizer) {
        guard let v=view else{return}
        let point=g.location(in:v)
        quiet=0
        switch g.state {
        case .began:
            let start=CGPoint(x:point.x-g.translation(in:v).x,y:point.y-g.translation(in:v).y)
            let part=zone(at:start)
            stroking=part != 0 && !sleep
            if stroking {report(part==2 ? 2:1,point)}
        case .changed:
            if stroking {
                let part=zone(at:point)
                let wanted=part==2 ? 7:1
                if part != 0 && motion.age>0.5 && motion.action != wanted {report(part==2 ? 2:1,point)}
            } else {
                turn-=Double(g.translation(in:v).x)/Double(max(1,v.bounds.width))*4.2
                turnPace = -Double(g.velocity(in:v).x)/Double(max(1,v.bounds.width))*4.2
                g.setTranslation(.zero,in:v)
                if still {rig.look(turn,zoom);v.setNeedsDisplay()}
            }
        default:
            if stroking {turnPace=0}
            stroking=false
        }
    }
    @objc private func pinch(_ g:UIPinchGestureRecognizer) {
        guard let v=view else{return}
        quiet=0
        if g.state == .began {pinched=zoom}
        zoom=min(2.1,max(0.9,pinched*Double(g.scale)))
        if still {rig.look(turn,zoom);v.setNeedsDisplay()}
    }
    /// Up and down still scrolls the page. Sideways strokes the companion or walks around it.
    func gestureRecognizerShouldBegin(_ g:UIGestureRecognizer)->Bool {
        guard let pan=g as? UIPanGestureRecognizer else{return true}
        let v=pan.velocity(in:view)
        return abs(v.x)>abs(v.y)
    }
    func gestureRecognizer(_ g:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer)->Bool {
        g.name=="follow" || other.name=="follow"
    }

    @objc private func frame(_ timer:CADisplayLink){
        guard let view=view else{timer.invalidate();return}
        guard view.window != nil,view.bounds.height>0 else{last=0;return}
        if saving != PowerSense.shared.saving {pace()}
        let dt=last==0 ? 1/60.0:timer.timestamp-last
        last=timer.timestamp
        step(dt)
    }
    private func step(_ dt:Double) {
        guard let v=view else{return}
        if island {motion.radius=1.62}
        else if v.bounds.height>0 {
            let available=CompanionRig.reach*Double(v.bounds.width/v.bounds.height)-1.10
            motion.radius=max(0.55,min(2.16,available))
        }
        motion.advance(dt,asleep:sleep,still:still,rabbit:rig.kind==2,dog:rig.kind==1)
        // A caress lasts as long as the hand does.
        if stroking {motion.hold(motion.action==7 ? 1.5:1.1)}
        SCNTransaction.begin()
        SCNTransaction.animationDuration=0
        rig.update(motion,dt,sleep:sleep,still:still)
        if !island {drift(min(0.085,dt))}
        SCNTransaction.commit()
        v.setNeedsDisplay()
        #if targetEnvironment(simulator)
        if !island {sample.record(v,kind:rig.kind,motion:motion)}
        #endif
    }
    /// The camera glides to a stop, and comes back to the front once nobody is looking around.
    private func drift(_ dt:Double) {
        guard dt>0,!still else{return}
        quiet+=dt
        if quiet>dt*1.5 {
            turn+=turnPace*dt
            turnPace*=exp(-4.5*dt)
        }
        if quiet>5 {
            let home=(turn/(2*Double.pi)).rounded()*2*Double.pi
            let k=1-exp(-2.2*dt)
            turn+=(home-turn)*k
            zoom+=(1-zoom)*k
        }
        rig.look(turn,zoom)
    }
}

struct PetPlayground:UIViewRepresentable {
    let kind:Int
    var look:AuraLook?=nil
    let sleep:Bool
    let active:Bool
    let still:Bool
    let serial:Int
    let command:Int
    let target:CGPoint
    let touch:(Int,CGPoint,Bool)->Void
    func makeCoordinator()->PetAnimator {PetAnimator(kind:kind,look:look)}
    func makeUIView(context:Context)->SCNView {
        let d=context.coordinator
        let v=SCNView(frame:.zero)
        v.backgroundColor = .clear
        v.isOpaque=false
        v.scene=d.rig.scene
        v.pointOfView=d.rig.camera
        #if targetEnvironment(simulator)
        v.antialiasingMode = .multisampling2X
        v.preferredFramesPerSecond=15
        #else
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond=60
        #endif
        d.listen(v)
        d.attach(v)
        return v
    }
    func updateUIView(_ v:SCNView,context:Context) {
        let d=context.coordinator
        d.touch=touch
        d.configure(active:active,asleep:sleep,reduced:still)
        if d.serial != serial {
            d.serial=serial
            if command>0 {d.command(command,target:target)}
        } else if still && command==0 && d.current != 0 {d.command(0)}
        d.current=command
    }
    static func dismantleUIView(_ v:SCNView,coordinator:PetAnimator){
        coordinator.detach()
        v.scene=nil
    }
}
