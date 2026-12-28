import SceneKit
import UIKit

/// A bounded pool shared by the playroom and the island. No per-frame textures.
final class PawFlair {
    let node=SCNNode()
    private var trail=[SCNNode]()
    private var glints=[SCNNode]()
    private var snores=[SCNNode]()
    private var love=[SCNNode]()
    private var snacks=[SCNNode]()
    private var trailTimes=Array(repeating:-10.0,count:7)
    private var cursor=0
    private var lastPrint = -1.0
    private let lure:SCNNode
    private let kind:Int
    private var warmth=0.0,since=0.0
    private static func sprite(_ icon:String,_ color:UIColor,_ size:CGFloat)->SCNNode {
        let face=SCNPlane(width:size,height:size)
        let mat=SCNMaterial()
        let symbol=UIImage(systemName:icon,withConfiguration:UIImage.SymbolConfiguration(pointSize:50,weight:.bold))
        let image=symbol?.withTintColor(color,renderingMode:.alwaysOriginal)
        let format=UIGraphicsImageRendererFormat()
        format.scale=1
        mat.diffuse.contents=UIGraphicsImageRenderer(size:CGSize(width:96,height:96),format:format).image{_ in
            guard let image=image else{return}
            let scale=88/max(image.size.width,image.size.height)
            let w=image.size.width*scale,h=image.size.height*scale
            image.draw(in:CGRect(x:(96-w)/2,y:(96-h)/2,width:w,height:h))
        }
        mat.lightingModel = .constant
        mat.writesToDepthBuffer=false
        mat.isDoubleSided=true
        face.materials=[mat]
        let item=SCNNode(geometry:face)
        item.renderingOrder=6
        item.constraints=[SCNBillboardConstraint()]
        item.isHidden=true
        return item
    }
    init(kind:Int,print tint:UIColor?=nil) {
        self.kind=kind
        lure=Self.sprite(["sparkles","tennisball.fill","carrot.fill"][kind],[UIColor.systemYellow,UIColor.systemGreen,UIColor.systemOrange][kind],0.61)
        node.addChildNode(lure)
        func set(_ name:String,_ color:UIColor,_ size:CGFloat,_ count:Int)->[SCNNode] {
            let source=Self.sprite(name,color,size)
            return (0..<count).map{_ in
                let part=source.clone()
                node.addChildNode(part)
                return part
            }
        }
        trail=set("pawprint.fill",tint ?? .white,tint==nil ? 0.29:0.36,7)
        snores=set("z.square.fill",.systemTeal,0.36,3)
        love=set("heart.fill",.systemPink,0.43,5)
        snacks=set("sparkle",.white,0.27,5)
        let warm=UIColor(red:1,green:0.84,blue:0.29,alpha:1)
        glints=set("sparkle",warm,0.43,6)+set(kind==2 ? "leaf.fill":"sparkle",kind==2 ? .systemMint:.white,0.27,6)
    }
    private func draw(_ n:SCNNode,_ x:Double,_ y:Double,_ z:Double,_ alpha:Double,_ scale:Double=1) {
        n.isHidden=alpha<=0
        if n.isHidden {return}
        n.position=SCNVector3(Float(x),Float(y),Float(z))
        n.opacity=CGFloat(min(1,alpha))
        let s=Float(max(0.01,scale))
        n.scale=SCNVector3(s,s,s)
    }
    func update(_ p:PawMotion,asleep:Bool,still:Bool) {
        let t=p.elapsed,x=p.x,y=p.height,z=p.z
        if asleep || still {
            for i in trailTimes.indices {trailTimes[i] = -10}
        }
        if !still && !asleep && p.speed>0.34 && t-lastPrint>=0.115 {
            lastPrint=t
            let part=trail[cursor]
            part.position=SCNVector3(Float(x-0.40*sin(p.yaw)),0.07,Float(z+(cursor%2==0 ? 0.23:-0.20)))
            trailTimes[cursor]=t
            cursor=(cursor+1)%trail.count
        }
        for (i,part) in trail.enumerated() {
            let k=(t-trailTimes[i])/0.73
            part.isHidden=k>=1
            if k<1 {part.opacity=CGFloat(0.80*(1-k))}
        }
        for (i,n) in snores.enumerated() {
            let u=still ? Double(i)/3:(t*0.48+Double(i)/3).truncatingRemainder(dividingBy:1)
            draw(n,0.74+0.54*u,1.37+u*1.47,0.2,asleep ? sin(.pi*u):0,0.74+u)
        }
        // Hearts have their own clock, so a long caress keeps them coming.
        let fond=(p.action==1 || p.action==7) && !asleep
        if !fond || p.age<0.05 {warmth=0} else {warmth+=max(0,t-since)}
        since=t
        for (i,n) in love.enumerated() {
            let late=warmth-Double(i)*0.29
            let u=still ? 0.47:late.truncatingRemainder(dividingBy:1.46)/1.46
            let on=fond && (still || late>=0)
            let side:Double=i%2==0 ? -1:1
            let drift=side*(0.72+0.16*Double(i%3)+0.18*sin(6*u))
            draw(n,x+drift,1.36+1.95*u+y,z+0.43,on ? 1-u*u:0,0.86+0.29*sin(.pi*u))
        }
        for (i,n) in snacks.enumerated() {
            let u=still ? 0.5:(t*1.45+Double(i)/5).truncatingRemainder(dividingBy:1)
            let side:Double=i%2==0 ? -1:1
            draw(n,x+side*(0.21+0.55*u),0.34+0.8*u,z+1.42,p.action==3 && !asleep ? sin(.pi*u):0)
        }
        let lureTime=p.beatTime/1.45
        let show=p.chasing && !asleep && !still
        let lx=p.direction*p.radius*0.83*(1-2*min(1,lureTime*1.45))
        draw(lure,lx,1.04+1.70*abs(sin(.pi*lureTime)),z+0.93,show ? min(1,5*(1-lureTime)):0,1.10)
        for (i,n) in glints.enumerated() {
            let a=Double(i)*2.39996
            if asleep || still {n.isHidden=true;continue}
            if p.dancing {
                let u=min(1,p.danceTime/1.60)
                let theta=a+u*5.2
                let h=1.0+0.94*sin(theta*1.7)+1.0*u
                draw(n,x+1.33*cos(theta),h+y,z+0.97*sin(theta),sin(.pi*u),0.8+0.3*sin(theta*2))
            } else if p.landing<0.39 {
                let u=p.landing/0.39
                draw(n,x+cos(a)*(0.43+u),0.16+0.49*sin(.pi*u),z+sin(a)*(0.44+u),1-u,0.68+0.25*u)
            } else if y>0.08 && i<6 {
                draw(n,x+cos(a+t*2)*1.05,y+0.48+sin(a+t*2)*0.50,z+0.46,min(1,y*2))
            } else {n.isHidden=true}
        }
    }
}
