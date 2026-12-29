import CoreImage
import SceneKit
import UIKit

/// What the family chose for its card.
struct TetCard:Equatable {
    var scene=0
    var title=0
    var wish=""
    var to=""
    var from=""
    var pets:[Int]=[0,2,1]
    var photos=[UIImage]()
    var year=TetBook.season(.today)
    static let scenes=["Giao thừa","Đào đỏ","Mai vàng"]
    static let places=["Ngọ Môn, Huế","Tháp Rùa, Hà Nội","Chợ Bến Thành, Sài Gòn"]
    static let titles=["Chúc Mừng Năm Mới","An Khang Thịnh Vượng","Vạn Sự Như Ý","Cung Chúc Tân Xuân"]
    static let wishLimit=170
    var show:TetShow {TetShow(photos:photos.count)}
    static func == (a:TetCard,b:TetCard)->Bool {
        a.scene==b.scene && a.title==b.title && a.wish==b.wish && a.to==b.to && a.from==b.from && a.pets==b.pets && a.year==b.year
            && a.photos.count==b.photos.count && zip(a.photos,b.photos).allSatisfy{$0===$1}
    }
}

/// The card as one 3D scene. The phone's preview and the film are both pictures of it at a second of TetShow.
final class TetStage {
    let scene=SCNScene()
    let camera=SCNNode()
    private(set) var card:TetCard
    private(set) var show:TetShow
    /// Distance and lens show exactly 1080 by 1920 pixels at depth 0, with 160 pixels to a unit.
    private static let far=26.0,unit=160.0,eye=5.0
    private static let lens=2*atan(1920/unit/2/far)*180/Double.pi
    private let sky=SCNNode(),town=SCNNode(),ground=SCNNode(),branch=SCNNode(),lantern=SCNNode()
    private let title=SCNNode(),year=SCNNode(),wish=SCNNode()
    private let hook=SCNNode(),pane=SCNNode(),over=SCNNode()
    private let fire=SCNNode(),glitter=SCNNode(),petals=SCNNode()
    private var prints=[UIImage]()
    private var pets=[Pet]()
    private var clock = -1.0
    private struct Pet {
        let rig:CompanionRig
        let slot:SCNNode
        let kind:Int
        var motion:PawMotion
    }

    init(_ card:TetCard) {
        self.card=card
        show=card.show
        let lens=SCNCamera()
        lens.fieldOfView=CGFloat(Self.lens)
        lens.projectionDirection = .vertical
        lens.zNear=1;lens.zFar=60
        camera.camera=lens
        camera.position=SCNVector3(0,Float(Self.eye),Float(Self.far))
        let root=scene.rootNode
        root.addChildNode(camera)
        scene.background.contents=UIColor.black
        add(sky,-9,-50);add(fire,-8,-45);add(town,-6,-40);add(ground,-2.5,-30)
        add(year,1.2,20);add(title,1.2,21);add(wish,1.4,22);add(glitter,1.5,25)
        // Petals and blossoms pass behind the lettering, so that every word stays readable.
        add(lantern,1.8,26);add(branch,1.0,17);add(petals,1.1,18)
        root.addChildNode(hook)
        plane(pane,700,780);plane(over,700,780)
        let border=SCNNode()
        plane(border,880,1020,"TetFrame")
        for (i,n) in [pane,over,border].enumerated() {
            // The hook is at the top of the frame, at (440, 6) in its picture.
            n.position=SCNVector3(0,Float(-504/Self.unit),0)
            n.renderingOrder = -22+i
            hook.addChildNode(n)
        }
        hook.position.z = -1.2
        dress()
        cast()
        seek(0)
    }
    private func add(_ node:SCNNode,_ z:Double,_ order:Int) {
        node.position.z=Float(z)
        node.renderingOrder=order
        scene.rootNode.addChildNode(node)
    }
    private static func paper(_ image:Any?)->SCNMaterial {
        let m=SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents=image
        m.diffuse.mipFilter = .linear
        m.diffuse.wrapS = .clamp
        m.diffuse.wrapT = .clamp
        m.isDoubleSided=true
        m.writesToDepthBuffer=false
        m.readsFromDepthBuffer=false
        return m
    }
    private func plane(_ node:SCNNode,_ w:Double,_ h:Double,_ name:String?=nil) {
        let g=SCNPlane(width:CGFloat(w/Self.unit),height:CGFloat(h/Self.unit))
        g.materials=[Self.paper(name.flatMap{UIImage(named:$0)})]
        node.geometry=g
        node.castsShadow=false
    }
    /// Puts a node of any depth where the camera sees it at these pixels.
    private func put(_ node:SCNNode,_ p:TetShow.Pose) {
        let k=(Self.far-Double(node.position.z))/Self.far
        node.position.x=Float((p.x-540)/Self.unit*k)
        node.position.y=Float(Self.eye+(960-p.y)/Self.unit*k)
        node.scale=SCNVector3(Float(p.scale*k),Float(p.scale*k),1)
        node.eulerAngles.z=Float(p.turn*Double.pi/180)
        node.opacity=CGFloat(p.alpha)
        node.isHidden=p.alpha<0.004
    }

    // MARK: Pictures
    func apply(_ next:TetCard) {
        guard next != card else{return}
        let old=card
        card=next
        show=next.show
        if old.pets != next.pets {cast()}
        dress(old)
        let t=clock
        // The companions only have to start over when the running order changed.
        if old.pets != next.pets || old.photos.count != next.photos.count {clock = -1}
        seek(t)
    }
    private func dress(_ old:TetCard?=nil) {
        if old?.scene != card.scene {
            plane(sky,1240,1920,"TetSky\(card.scene)")
            plane(town,1240,1920,"TetTown\(card.scene)")
            plane(ground,1240,1920,"TetGround\(card.scene)")
            plane(branch,832,675,card.scene==2 ? "TetApricot":"TetPeach")
            // Both hang from a point outside the picture and sway around it.
            branch.pivot=SCNMatrix4MakeTranslation(Float(400/Self.unit),Float(290/Self.unit),0)
            plane(lantern,250,452,"TetLantern")
            lantern.pivot=SCNMatrix4MakeTranslation(0,Float(226/Self.unit),0)
        }
        if old?.title != card.title {plane(title,1040,500,"TetTitle\(card.title)")}
        if old?.year != card.year {
            let image=Self.line("XUÂN "+lunarYearName(card.year).uppercased()+"  ·  "+String(card.year))
            plane(year,900,90)
            year.geometry?.firstMaterial?.diffuse.contents=image
        }
        if old?.wish != card.wish || old?.to != card.to || old?.from != card.from {
            let image=Self.board(card)
            plane(wish,Double(image.size.width),Double(image.size.height))
            wish.geometry?.firstMaterial?.diffuse.contents=image
        }
        if old==nil || old!.photos.count != card.photos.count || !zip(old!.photos,card.photos).allSatisfy({$0===$1}) {
            prints=card.photos.map(Self.mounted)
        }
    }
    private static func canvas(_ w:Double,_ h:Double,opaque:Bool=false,_ draw:(CGContext)->Void)->UIImage {
        let format=UIGraphicsImageRendererFormat()
        format.scale=1;format.opaque=opaque;format.preferredRange = .standard
        return UIGraphicsImageRenderer(size:CGSize(width:w,height:h),format:format).image{draw($0.cgContext)}
    }
    private static func serif(_ size:Double,_ weight:UIFont.Weight,italic:Bool=false)->UIFont {
        let plain=UIFont.systemFont(ofSize:size,weight:weight)
        var d=plain.fontDescriptor.withDesign(.serif) ?? plain.fontDescriptor
        if italic {d=d.withSymbolicTraits([.traitItalic]) ?? d}
        return UIFont(descriptor:d,size:size)
    }
    private static let gold=UIColor(red:1,green:0.87,blue:0.56,alpha:1)
    private static func style(_ font:UIFont,_ color:UIColor,spacing:Double=0,line:Double=0)->[NSAttributedString.Key:Any] {
        let p=NSMutableParagraphStyle()
        p.alignment = .center
        p.lineSpacing=line
        let shadow=NSShadow()
        shadow.shadowColor=UIColor.black.withAlphaComponent(0.55)
        shadow.shadowBlurRadius=7
        shadow.shadowOffset=CGSize(width:0,height:2)
        return [.font:font,.foregroundColor:color,.paragraphStyle:p,.kern:spacing,.shadow:shadow]
    }
    private static func line(_ text:String)->UIImage {
        canvas(900,90){_ in
            (text as NSString).draw(in:CGRect(x:0,y:20,width:900,height:60),withAttributes:style(serif(38,.semibold),gold,spacing:5))
        }
    }
    /// The wish on a dark lacquer board. The lettering shrinks until long wishes fit.
    static func board(_ card:TetCard)->UIImage {
        let to=card.to.trimmingCharacters(in:.whitespacesAndNewlines),from=card.from.trimmingCharacters(in:.whitespacesAndNewlines)
        let text=card.wish.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !(to+from+text).isEmpty else{return canvas(8,8){_ in}}
        let wide=900.0,inner=764.0
        var size=54.0
        func measure(_ s:String,_ a:[NSAttributedString.Key:Any])->Double {
            s.isEmpty ? 0:Double((s as NSString).boundingRect(with:CGSize(width:inner,height:2000),options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:a,context:nil).height.rounded(.up))
        }
        func body()->[NSAttributedString.Key:Any] {style(serif(size,.semibold),.white,line:size*0.16)}
        while size>30 && measure(text,body())>330 {size-=2}
        let head=style(serif(38,.semibold),gold),foot=style(serif(40,.medium,italic:true),gold)
        let greeting=to.isEmpty ? "":"Thân gửi "+to
        let a=min(110,measure(greeting,head)),b=measure(text,body()),c=min(110,measure(from,foot))
        let parts=[a,b,c].filter{$0>0}
        let high=parts.reduce(0,+)+Double(max(0,parts.count-1))*24+116
        return canvas(wide+40,high+40){ctx in
            let box=CGRect(x:20,y:20,width:wide,height:high)
            ctx.saveGState()
            ctx.setShadow(offset:CGSize(width:0,height:8),blur:18,color:UIColor.black.withAlphaComponent(0.5).cgColor)
            UIColor(red:0.24,green:0.02,blue:0.035,alpha:0.88).setFill()
            UIBezierPath(roundedRect:box,cornerRadius:34).fill()
            ctx.restoreGState()
            gold.setStroke()
            let outer=UIBezierPath(roundedRect:box.insetBy(dx:3,dy:3),cornerRadius:31)
            outer.lineWidth=5;outer.stroke()
            let thin=UIBezierPath(roundedRect:box.insetBy(dx:16,dy:16),cornerRadius:20)
            thin.lineWidth=1.6;thin.stroke()
            var y=20+58.0
            for (s,h,look) in [(greeting,a,head),(text,b,body()),(from,c,foot)] where h>0 {
                (s as NSString).draw(with:CGRect(x:20+(wide-inner)/2,y:y,width:inner,height:h+4),options:[.usesLineFragmentOrigin,.usesFontLeading,.truncatesLastVisibleLine],attributes:look,context:nil)
                y+=h+24
            }
        }
    }
    private static func soft(_ image:UIImage)->UIImage {
        guard let picture=CIImage(image:image) else{return image}
        let blurred=picture.clampedToExtent().applyingGaussianBlur(sigma:7).cropped(to:picture.extent)
        guard let out=CIContext().createCGImage(blurred,from:picture.extent) else{return image}
        return UIImage(cgImage:out)
    }
    /// Portraits fill the window. A wide photo is shown whole over a blurred copy, so that nobody is cut off.
    static func mounted(_ photo:UIImage)->UIImage {
        let w=840.0,h=936.0
        guard photo.size.width>0,photo.size.height>0 else{return canvas(w,h,opaque:true){_ in}}
        func rect(_ k:Double)->CGRect {
            let a=Double(photo.size.width)*k,b=Double(photo.size.height)*k
            return CGRect(x:(w-a)/2,y:(h-b)/2,width:a,height:b)
        }
        let fill=max(w/Double(photo.size.width),h/Double(photo.size.height)),fit=min(w/Double(photo.size.width),h/Double(photo.size.height))
        return canvas(w,h,opaque:true){ctx in
            ctx.interpolationQuality = .high
            guard fill/fit>1.22 else{photo.draw(in:rect(fill));return}
            let small=canvas(w/8,h/8,opaque:true){_ in
                let r=rect(fill)
                photo.draw(in:CGRect(x:r.minX/8,y:r.minY/8,width:r.width/8,height:r.height/8))
            }
            soft(small).draw(in:CGRect(x:0,y:0,width:w,height:h))
            UIColor.black.withAlphaComponent(0.34).setFill()
            ctx.fill(CGRect(x:0,y:0,width:w,height:h))
            // A cream edge and a shadow make it a print lying on the blurred copy.
            let whole=rect(fit)
            ctx.saveGState()
            ctx.setShadow(offset:CGSize(width:0,height:6),blur:26,color:UIColor.black.withAlphaComponent(0.6).cgColor)
            UIColor(red:1,green:0.96,blue:0.87,alpha:1).setFill()
            ctx.fill(whole.insetBy(dx:-7,dy:-7))
            ctx.restoreGState()
            photo.draw(in:whole)
        }
    }

    // MARK: Companions
    private static let places:[[Double]]=[[],[0],[-1.35,1.35],[-2.12,0,2.12]]
    private func cast() {
        for p in pets {p.slot.removeFromParentNode()}
        pets=[]
        for (i,kind) in card.pets.prefix(3).enumerated() {
            let rig=CompanionRig(kind:kind,look:AuraLook(element:0,level:AuraLook.rank(PetHome.read(kind).points)))
            let slot=SCNNode()
            slot.position=SCNVector3(Float(Self.places[min(3,card.pets.count)][i]),0,0)
            slot.scale=SCNVector3(0.88,0.88,0.88)
            scene.rootNode.addChildNode(slot)
            rig.place(on:slot,in:scene,night:false)
            // Each companion brings its own lamps. One set lights them all.
            if i>0 {
                for n in slot.childNodes where n.childNodes.contains(where:{$0.light?.type == .directional}) {n.removeFromParentNode()}
            }
            pets.append(Pet(rig:rig,slot:slot,kind:kind,motion:PawMotion()))
        }
    }
    private func rest() {
        for i in pets.indices {
            var m=PawMotion()
            // Room for the little hops of the free sequence, without running into each other.
            m.radius=0.16
            let x=pets[i].slot.position.x
            if x<0 {m.x = -5.5} else if x>0 {m.x=5.5} else {m.height=11}
            m.trigger(4)
            m.advance(0,asleep:false,still:false,rabbit:pets[i].kind==2,dog:pets[i].kind==1)
            pets[i].motion=m
        }
    }
    private func walk(from a:Double,to b:Double) {
        let cues=show.cues(pets.count)
        var t=a
        while t<b-0.0001 {
            let step=min(1/30.0,b-t)
            for i in pets.indices {
                for c in cues where c.slot==i && c.time>t && c.time<=t+step {pets[i].motion.trigger(c.action)}
                pets[i].motion.advance(step,asleep:false,still:false,rabbit:pets[i].kind==2,dog:pets[i].kind==1)
                pets[i].rig.update(pets[i].motion,step,sleep:false,still:false)
            }
            t+=step
        }
    }

    // MARK: Time
    func seek(_ time:Double) {
        let t=min(show.length,max(0,time))
        SCNTransaction.begin()
        SCNTransaction.disableActions=true
        defer{SCNTransaction.commit()}
        if clock<0 || t<clock {
            rest()
            walk(from:0,to:t)
        } else {walk(from:clock,to:t)}
        clock=t
        // The camera drifts around the companions, so the paper layers slide past each other.
        let aside=0.9*sin(t*0.42),back=Self.far-0.55*TetShow.smooth(t/show.length)
        camera.position.x=Float(aside)
        camera.position.z=Float(back)
        camera.eulerAngles.y=Float(atan(aside/back))
        put(sky,TetShow.Pose(y:960));put(town,TetShow.Pose(y:960));put(ground,TetShow.Pose(y:960))
        put(title,show.title(t));put(year,show.year(t));put(wish,show.wish(t));put(hook,show.frame(t))
        var b=show.branch(t)
        b.x+=1080+40
        put(branch,b)
        put(lantern,show.lantern(t))
        if !prints.isEmpty {
            let p=show.photo(t)
            let u=max(0,t-TetShow.opening)/TetShow.each
            for (node,i) in [(pane,p.now),(over,p.next)] where prints.indices.contains(i) {
                let m=node.geometry?.firstMaterial
                if (m?.diffuse.contents as? UIImage) !== prints[i] {m?.diffuse.contents=prints[i]}
                // A slow push in, never beyond the edges of the photo.
                let zoom=Float(1-0.055*min(1.2,max(0,u-Double(i)+0.2)))
                m?.diffuse.contentsTransform=SCNMatrix4Translate(SCNMatrix4MakeScale(zoom,zoom,1),(1-zoom)/2,(1-zoom)/2,0)
            }
            over.opacity=CGFloat(p.mix)
            over.isHidden=p.mix<0.004
        }
        streaks(show.fireworks(t),on:fire)
        streaks(show.glitter(t),on:glitter)
        scatter(t)
    }

    // MARK: Light and petals
    private static let glow:SCNMaterial={
        let image=canvas(64,64,opaque:true){ctx in
            UIColor.black.setFill();ctx.fill(CGRect(x:0,y:0,width:64,height:64))
            let shades:[(CGFloat,CGFloat)]=[(0,1),(0.12,0.86),(0.3,0.5),(0.55,0.2),(0.8,0.05),(1,0)]
            guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:shades.map{UIColor(white:$0.1,alpha:1).cgColor} as CFArray,locations:shades.map(\.0)) else{return}
            ctx.drawRadialGradient(g,startCenter:CGPoint(x:32,y:32),startRadius:0,endCenter:CGPoint(x:32,y:32),endRadius:32,options:[])
        }
        let m=paper(image)
        m.blendMode = .add
        return m
    }()
    private static func mesh(_ corners:[Float],_ colours:[Float],_ uv:[Float],_ material:SCNMaterial)->SCNGeometry? {
        let n=corners.count/3
        guard n>0 else{return nil}
        func source(_ list:[Float],_ semantic:SCNGeometrySource.Semantic,_ k:Int)->SCNGeometrySource {
            SCNGeometrySource(data:list.withUnsafeBytes{Data($0)},semantic:semantic,vectorCount:n,usesFloatComponents:true,componentsPerVector:k,bytesPerComponent:4,dataOffset:0,dataStride:4*k)
        }
        var index=[Int32]()
        index.reserveCapacity(n/4*6)
        for q in 0..<n/4 {
            let a=Int32(q*4)
            index+=[a,a+1,a+2,a,a+2,a+3]
        }
        let g=SCNGeometry(sources:[source(corners,.vertex,3),source(colours,.color,4),source(uv,.texcoord,2)],elements:[SCNGeometryElement(indices:index,primitiveType:.triangles)])
        g.materials=[material]
        return g
    }
    private func streaks(_ list:[TetShow.Spark],on node:SCNNode) {
        var p=[Float](),c=[Float](),uv=[Float]()
        p.reserveCapacity(list.count*12);c.reserveCapacity(list.count*16);uv.reserveCapacity(list.count*8)
        for s in list {
            let length=(s.dx*s.dx+s.dy*s.dy).squareRoot()
            let ux=length>0.01 ? s.dx/length:0,uy=length>0.01 ? s.dy/length:1
            let a=length+s.wide,b=s.wide
            for (i,j) in [(-1.0,-1.0),(1,-1),(1,1),(-1,1)] {
                let along:Double=a*i,across:Double=b*j
                let x:Double=s.x+ux*along-uy*across
                let y:Double=s.y+uy*along+ux*across
                p.append(Float((x-540)/Self.unit));p.append(Float((960-y)/Self.unit));p.append(0)
                c.append(Float(min(1,s.r)));c.append(Float(min(1,s.g)));c.append(Float(min(1,s.b)));c.append(1)
                uv.append(Float((i+1)/2));uv.append(Float((j+1)/2))
            }
        }
        node.geometry=Self.mesh(p,c,uv,Self.glow)
        put(node,TetShow.Pose(y:960))
    }
    private static let leaves:[SCNMaterial]=["PinkPetal","SunPetal"].map{paper(UIImage(named:$0))}
    private func scatter(_ t:Double) {
        var p=[Float](),c=[Float](),uv=[Float]()
        for i in 0..<TetShow.petals {
            let q=show.petal(i,t)
            let co=cos(q.turn),si=sin(q.turn),tip=cos(q.tip)
            let shade=Float(0.72+0.28*abs(tip))
            for (u,v) in [(-1.0,-1.0),(1,-1),(1,1),(-1,1)] {
                let a:Double=u*q.size/2
                let b:Double=v*q.size/2*tip
                let x:Double=q.x+a*co-b*si-540
                let y:Double=960-q.y+a*si+b*co
                p.append(Float(x/Self.unit));p.append(Float(y/Self.unit));p.append(0)
                c.append(shade);c.append(shade);c.append(shade);c.append(Float(q.alpha))
                uv.append(Float((u+1)/2));uv.append(Float((1-v)/2))
            }
        }
        petals.geometry=Self.mesh(p,c,uv,Self.leaves[card.scene==2 ? 1:0])
        put(petals,TetShow.Pose(y:960))
    }
}
