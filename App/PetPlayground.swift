import SwiftUI
import SceneKit

/// The island and the playroom drive the exact same skeleton from one display clock per visible scene.
@MainActor final class PetAnimator:NSObject {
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
    var touch:((Bool,CGPoint,CGSize)->Void)?
    init(kind:Int,island:Bool=false,look:AuraLook?=nil) {
        self.island=island
        rig=CompanionRig(kind:kind,look:look)
        super.init()
    }
    func attach(_ view:SCNView) {
        self.view=view
        let timer=CADisplayLink(target:self,selector:#selector(frame(_:)))
        timer.preferredFramesPerSecond=30
        timer.isPaused=true
        timer.add(to:.main,forMode:.common)
        link=timer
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
    @objc func tap(_ recognizer:UITapGestureRecognizer) {
        guard let v=view else{return}
        let point=recognizer.location(in:v)
        let onPet=v.hitTest(point,options:[.searchMode:SCNHitTestSearchMode.all.rawValue]).contains{rig.contains($0.node)}
        touch?(onPet,point,v.bounds.size)
    }
    @objc private func frame(_ timer:CADisplayLink){
        guard let view=view else{timer.invalidate();return}
        guard view.window != nil,view.bounds.height>0 else{last=0;return}
        let dt=last==0 ? 1/30.0:timer.timestamp-last
        last=timer.timestamp
        step(dt)
    }
    private func step(_ dt:Double) {
        guard let v=view else{return}
        if island {motion.radius=1.62}
        else if v.bounds.height>0 {
            let available=2.57*Double(v.bounds.width/v.bounds.height)-1.22
            motion.radius=max(0.55,min(2.16,available))
        }
        motion.advance(dt,asleep:sleep,still:still,rabbit:rig.kind==2,dog:rig.kind==1)
        SCNTransaction.begin()
        SCNTransaction.animationDuration=0
        rig.pose(motion,sleep:sleep,still:still)
        SCNTransaction.commit()
        v.setNeedsDisplay()
        #if targetEnvironment(simulator)
        if !island {sample.record(v,kind:rig.kind,motion:motion)}
        #endif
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
    let touch:(Bool,CGPoint,CGSize)->Void
    func makeCoordinator()->PetAnimator {PetAnimator(kind:kind,look:look)}
    func makeUIView(context:Context)->SCNView {
        let d=context.coordinator
        let v=SCNView(frame:.zero)
        v.backgroundColor = .clear
        v.isOpaque=false
        v.scene=d.rig.scene
        v.pointOfView=d.rig.camera
        v.antialiasingMode = .multisampling2X
        v.preferredFramesPerSecond=30
        v.addGestureRecognizer(UITapGestureRecognizer(target:d,action:#selector(PetAnimator.tap(_:))))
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
