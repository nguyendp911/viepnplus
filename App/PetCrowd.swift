import SceneKit
import SwiftUI

/// One, two or three companions side by side in the same scene, used on a real table and in the welcome.
@MainActor final class PetCrowd {
    final class Member {
        let rig:CompanionRig
        let home=SCNNode()
        let asleep:Bool
        var motion=PawMotion()
        /// Moves smoothly to its place when the line-up changes.
        var spot:SCNVector3
        init(_ kind:Int,_ spot:SCNVector3,asleep:Bool) {
            rig=CompanionRig(kind:kind)
            self.spot=spot
            self.asleep=asleep
            home.position=spot
        }
    }
    static let gap=2.15
    /// Everything stands on this node, whose origin is the ground.
    let stage=SCNNode()
    let members:[Member]
    var still=false
    init(_ kinds:[Int],awake:Bool=false) {
        let middle=Double(kinds.count-1)/2
        let now=Date()
        members=kinds.enumerated().map{i,kind in
            // The one in the middle stands a little forward, like in a family picture.
            let x=(Double(i)-middle)*Self.gap,z=kinds.count==3 && i==1 ? 0.35:0
            return Member(kind,SCNVector3(Float(x),0,Float(z)),asleep:!awake && PetHome.read(kind).at(now).asleep)
        }
        for (i,m) in members.enumerated() {
            stage.addChildNode(m.home)
            m.rig.stand(on:m.home,lamps:i==0 ? stage:nil)
            m.motion.radius=kinds.count==1 ? 1.35:0.52
            // Nobody dances in step.
            for _ in 0..<(i*23) {m.motion.advance(0.08,asleep:m.asleep,still:false,rabbit:kind(m)==2,dog:kind(m)==1)}
        }
        update(0,watching:nil)
    }
    static func between(_ a:SCNVector3,_ b:SCNVector3,_ k:Float)->SCNVector3 {
        let x:Float=a.x+(b.x-a.x)*k,y:Float=a.y+(b.y-a.y)*k,z:Float=a.z+(b.z-a.z)*k
        return SCNVector3(x,y,z)
    }
    private func kind(_ m:Member)->Int {m.rig.kind}
    func update(_ dt:Double,watching place:SCNVector3?) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration=0
        for m in members {
            m.motion.advance(dt,asleep:m.asleep,still:still,rabbit:m.rig.kind==2,dog:m.rig.kind==1)
            let k=Float(still ? 1:1-exp(-6*dt))
            let at=m.home.position
            m.home.position=PetCrowd.between(at,m.spot,k)
            m.rig.watch(m.asleep ? nil:place,0.75)
            m.rig.update(m.motion,dt,sleep:m.asleep,still:still)
        }
        SCNTransaction.commit()
    }
    /// The companion and the part of its body under a point of the view, the nearest one first.
    func touch(_ point:CGPoint,in view:SCNView)->(index:Int,part:Int)? {
        let eye=view.pointOfView?.worldPosition ?? SCNVector3Zero
        var best:(index:Int,part:Int)?,near=Float.greatestFiniteMagnitude
        for (i,m) in members.enumerated() {
            let part=m.rig.zone(point,in:view)
            guard part != 0 else{continue}
            let p=m.home.worldPosition
            let d=simd_distance(p.simd,eye.simd)
            if d<near {near=d;best=(i,part)}
        }
        return best
    }
    /// One companion does something, or all of them when no index is given.
    func command(_ action:Int,_ index:Int?=nil) {
        for (i,m) in members.enumerated() where (index==nil || index==i) && !m.asleep {m.motion.trigger(action)}
    }
    /// The answer to a finger, each part of the body in its own way. Returns what the companion does.
    @discardableResult func feel(_ index:Int,_ part:Int)->Int {
        let m=members[index]
        guard !m.asleep else{return 0}
        switch part {
        case 4,5:m.rig.pose.poke(part-4)
        case 8:m.rig.pose.palm = -1
        case 9:m.rig.pose.palm=1
        default:break
        }
        let action=[2:7,3:8,6:9,8:10,9:10][part] ?? 1
        m.motion.trigger(action)
        return action
    }
    /// Everybody runs toward a spot, given in the space of the stage.
    func come(_ x:Float,_ z:Float) {
        for m in members where !m.asleep {
            let r=m.motion.radius
            m.motion.trigger(4,target:Double(x-m.spot.x)/r,back:Double(z-m.spot.z))
        }
    }
    func shine(_ power:CGFloat,_ kelvin:CGFloat) {members.first?.rig.shine(power,kelvin)}
}
private extension SCNVector3 {
    var simd:SIMD3<Float> {SIMD3<Float>(x,y,z)}
}
