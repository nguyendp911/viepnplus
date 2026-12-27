import SwiftUI
import SceneKit

struct PetPlayground:UIViewRepresentable {
    let kind:Int
    let sleep:Bool
    let active:Bool
    let still:Bool
    let serial:Int
    let command:Int
    let target:CGPoint

    @MainActor final class Driver:NSObject {
        let rig:CompanionRig
        weak var view:SCNView?
        var link:CADisplayLink?
        var motion=PawMotion()
        var last=0.0
        var serial=0
        var sleep=false
        var still=false
        init(kind:Int) {rig=CompanionRig(kind:kind)}
        @objc func frame(_ timer:CADisplayLink){
            guard let view=view else{timer.invalidate();return}
            let dt=last==0 ? 1/30.0:timer.timestamp-last
            last=timer.timestamp
            if view.bounds.height>0 {
                motion.radius=max(0.7,min(1.75,2.12*Double(view.bounds.width/view.bounds.height)-1.3))
            }
            motion.advance(dt,asleep:sleep,still:still,rabbit:rig.kind==2)
            SCNTransaction.begin()
            SCNTransaction.animationDuration=0
            rig.pose(motion,sleep:sleep,still:still)
            SCNTransaction.commit()
            view.setNeedsDisplay()
        }
    }
    func makeCoordinator()->Driver {Driver(kind:kind)}
    func makeUIView(context:Context)->SCNView {
        let d=context.coordinator
        let v=SCNView(frame:.zero)
        v.backgroundColor = .clear
        v.isOpaque=false
        v.scene=d.rig.scene
        v.pointOfView=d.rig.camera
        v.isUserInteractionEnabled=false
        v.antialiasingMode = .multisampling2X
        v.preferredFramesPerSecond=30
        d.view=v
        d.rig.pose(d.motion,sleep:sleep,still:still)
        let link=CADisplayLink(target:d,selector:#selector(Driver.frame(_:)))
        link.preferredFramesPerSecond=30
        link.add(to:.main,forMode:.common)
        d.link=link
        return v
    }
    func updateUIView(_ v:SCNView,context:Context) {
        let d=context.coordinator
        d.sleep=sleep;d.still=still
        d.link?.isPaused = !active
        if d.serial != serial {
            d.serial=serial
            d.motion.trigger(command,target:Double(target.x),back:Double(target.y))
        }
    }
    static func dismantleUIView(_ v:SCNView,coordinator:Driver){
        coordinator.link?.invalidate()
        coordinator.link=nil
        v.scene=nil
    }
}
