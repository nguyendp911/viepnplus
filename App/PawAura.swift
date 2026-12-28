import SceneKit
import SwiftUI
import UIKit

extension AuraLook {
    static let names=["Tắt","Hỏa Long","Kim Phụng","Lục Bảo","Lôi Ưng"]
    static let key="pet.aura",trialKey="pet.auraTrial"
    static let initial=2
    static func rank(_ points:Int)->Int {points>=30 ? 3:points>=15 ? 2:points>=5 ? 1:0}
    static func current(_ kind:Int)->AuraLook {
        let store=UserDefaults.standard
        let chosen=(store.object(forKey:key) as? Int) ?? initial
        let level=store.bool(forKey:trialKey) ? 3:rank(PetHome.read(kind).points)
        return AuraLook(element:min(4,max(0,chosen)),level:level)
    }
    var base:UIColor {
        let tones:[UIColor]=[.clear,
         UIColor(red:1,green:0.27,blue:0.20,alpha:1),
         UIColor(red:1,green:0.64,blue:0.13,alpha:1),
         UIColor(red:0.17,green:0.88,blue:0.53,alpha:1),
         UIColor(red:0.25,green:0.62,blue:1,alpha:1)]
        return tones[element]
    }
    var core:UIColor {
        let tones:[UIColor]=[.clear,
         UIColor(red:1,green:0.86,blue:0.62,alpha:1),
         UIColor(red:1,green:0.96,blue:0.74,alpha:1),
         UIColor(red:0.90,green:1,blue:0.92,alpha:1),
         UIColor(red:0.92,green:0.97,blue:1,alpha:1)]
        return tones[element]
    }
}

/// Evolution aura. Every texture is drawn once at start-up, then a fixed pool of planes is moved.
/// Level 1 lights the ground, level 2 adds a halo and a tail flame, level 3 adds the lotus ring and flames.
final class PawAura {
    let node=SCNNode()
    private let look:AuraLook
    private var pool:SCNNode?,halo:SCNNode?,ring:SCNNode?,wave:SCNNode?,torch:SCNNode?
    private var sparks=[SCNNode](),flames=[SCNNode](),bolts=[SCNNode]()

    init(_ look:AuraLook) {
        self.look=look
        guard look.visible else{return}
        let base=look.base,core=look.core
        let glow=Self.glow(base)
        pool=flat(glow,4.0)
        wave=look.level>=2 ? flat(Self.circle(core),2.0):nil
        if look.level>=2 {halo=card(glow,4.1,4.1,1)}
        if look.level>=3 {ring=flat(Self.lotus(base,core),3.5)}
        let dot=Self.glow(core)
        for _ in 0..<[0,5,8,12][look.level] {sparks.append(card(dot,0.25,0.25,5))}
        if look.level>=3 {
            for _ in 0..<9 {flames.append(flameCard(1.10,1.65,3))}
        }
        if look.element==4 && look.level>=2 {
            for i in 0..<2 {bolts.append(card(Self.bolt(base,core,i),0.75,1.5,5))}
        }
    }
    /// The tail tip carries a small flame, like the lion mount.
    func light(tail:SCNNode) {
        guard look.visible,look.level>=2 else{return}
        let n=flameCard(0.60,0.90,4)
        n.removeFromParentNode()
        n.position=SCNVector3(0,0.36,-0.05)
        n.isHidden=false
        tail.addChildNode(n)
        torch=n
    }

    private func material(_ image:UIImage,_ shine:Bool)->SCNMaterial {
        let m=SCNMaterial()
        m.diffuse.contents=image
        m.diffuse.mipFilter = .linear
        m.lightingModel = .constant
        m.writesToDepthBuffer=false
        m.isDoubleSided=true
        // Light adds to what is behind it, so gold stays gold on a green stage.
        if shine {m.blendMode = .add}
        return m
    }
    private func card(_ image:UIImage,_ w:CGFloat,_ h:CGFloat,_ order:Int)->SCNNode {
        let plane=SCNPlane(width:w,height:h)
        plane.materials=[material(image,true)]
        let n=SCNNode(geometry:plane)
        n.constraints=[SCNBillboardConstraint()]
        n.renderingOrder=order
        n.isHidden=true
        node.addChildNode(n)
        return n
    }
    private func flameCard(_ w:CGFloat,_ h:CGFloat,_ order:Int)->SCNNode {
        let n=card(Fire.sheet(look.element) ?? Self.glow(look.base),w,h,order)
        turn(n,0)
        return n
    }
    /// Shows one frame of the flame sheet, sixteen frames a second.
    private func turn(_ n:SCNNode,_ clock:Double) {
        let count=Fire.grid*Fire.grid
        let frame=((Int(floor(clock*16))%count)+count)%count
        let share=1/Float(Fire.grid)
        var m=SCNMatrix4MakeScale(share,share,1)
        m.m41=Float(frame%Fire.grid)*share
        m.m42=Float(frame/Fire.grid)*share
        n.geometry?.firstMaterial?.diffuse.contentsTransform=m
    }
    private func flat(_ image:UIImage,_ side:CGFloat)->SCNNode {
        let plane=SCNPlane(width:side,height:side)
        plane.materials=[material(image,false)]
        let face=SCNNode(geometry:plane)
        face.eulerAngles=SCNVector3(-Float.pi/2,0,0)
        face.renderingOrder=1
        let n=SCNNode()
        n.addChildNode(face)
        n.isHidden=true
        node.addChildNode(n)
        return n
    }

    private static func canvas(_ w:CGFloat,_ h:CGFloat,_ draw:(CGContext)->Void)->UIImage {
        let format=UIGraphicsImageRendererFormat()
        format.scale=1
        format.opaque=false
        return UIGraphicsImageRenderer(size:CGSize(width:w,height:h),format:format).image{draw($0.cgContext)}
    }
    private static func blob(_ c:CGContext,_ color:UIColor,_ alpha:CGFloat,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        let colors=[color.withAlphaComponent(alpha).cgColor,color.withAlphaComponent(alpha*0.30).cgColor,color.withAlphaComponent(alpha*0.07).cgColor,color.withAlphaComponent(0).cgColor] as CFArray
        guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:[0,0.38,0.70,1]) else{return}
        let p=CGPoint(x:x,y:y)
        c.drawRadialGradient(g,startCenter:p,startRadius:0,endCenter:p,endRadius:r,options:[])
    }
    private static func glow(_ color:UIColor)->UIImage {
        canvas(128,128){blob($0,color,1,64,64,63)}
    }
    private static func circle(_ color:UIColor)->UIImage {
        canvas(256,256){c in
            c.setStrokeColor(color.cgColor)
            c.setShadow(offset:.zero,blur:16,color:color.cgColor)
            c.setLineWidth(8)
            c.strokeEllipse(in:CGRect(x:24,y:24,width:208,height:208))
        }
    }
    /// Twelve lotus petals, one for each con giáp, between two bands of light.
    private static func lotus(_ base:UIColor,_ core:UIColor)->UIImage {
        canvas(512,512){c in
            c.translateBy(x:256,y:256)
            c.setShadow(offset:.zero,blur:18,color:base.cgColor)
            c.setStrokeColor(base.cgColor)
            c.setLineWidth(11)
            c.strokeEllipse(in:CGRect(x:-228,y:-228,width:456,height:456))
            c.setLineWidth(8)
            c.strokeEllipse(in:CGRect(x:-150,y:-150,width:300,height:300))
            c.setStrokeColor(core.cgColor)
            c.setFillColor(base.withAlphaComponent(0.32).cgColor)
            c.setLineWidth(6)
            for _ in 0..<12 {
                c.move(to:CGPoint(x:0,y:-158))
                c.addQuadCurve(to:CGPoint(x:0,y:-220),control:CGPoint(x:-40,y:-186))
                c.addQuadCurve(to:CGPoint(x:0,y:-158),control:CGPoint(x:40,y:-186))
                c.drawPath(using:.fillStroke)
                c.rotate(by:.pi/6)
            }
        }
    }
    private static func bolt(_ base:UIColor,_ core:UIColor,_ shape:Int)->UIImage {
        let points:[(CGFloat,CGFloat)]=shape==0
            ? [(70,14),(46,68),(76,92),(40,150),(68,172),(50,240)]
            : [(52,14),(80,60),(48,104),(84,148),(58,186),(76,240)]
        return canvas(128,256){c in
            c.setLineJoin(.round)
            c.setLineCap(.round)
            func stroke(_ color:UIColor,_ width:CGFloat) {
                c.setStrokeColor(color.cgColor)
                c.setLineWidth(width)
                c.addLines(between:points.map{CGPoint(x:$0.0,y:$0.1)})
                c.strokePath()
            }
            c.setShadow(offset:.zero,blur:15,color:base.cgColor)
            stroke(base,10)
            stroke(core,5)
        }
    }

    private func put(_ n:SCNNode?,_ x:Double,_ y:Double,_ z:Double,_ alpha:Double,_ scale:Double=1) {
        guard let n=n else{return}
        n.isHidden=alpha<=0.004
        if n.isHidden {return}
        n.position=SCNVector3(Float(x),Float(y),Float(z))
        n.opacity=CGFloat(min(1,alpha))
        let s=Float(max(0.01,scale))
        n.scale=SCNVector3(s,s,s)
    }
    func update(_ p:PawMotion,asleep:Bool,still:Bool) {
        guard look.visible else{return}
        let t=still ? 0:p.elapsed
        let x=p.x,y=p.height,z=p.z
        let calm=asleep ? 0.45:1.0
        let breath=0.5+0.5*sin(t*1.7)
        let strong=Double(look.level)
        let lift=1-0.45*min(1,y)
        let light:Double=(0.42+0.10*strong+0.10*breath)*calm*lift
        put(pool,x,0.025,z,light,0.78+0.08*strong+0.04*breath)
        put(halo,x,1.25+y,z,(0.40+0.09*strong+0.10*breath)*calm)
        put(ring,x,0.045,z,asleep ? 0:(0.80+0.14*breath)*lift)
        ring?.eulerAngles.y=Float(t*0.24)
        if let torch=torch {
            torch.opacity=CGFloat(asleep ? 0.35:0.92)
            turn(torch,t)
        }
        let moving = !asleep && !still
        let u=p.landing/0.5
        put(wave,x,0.05,z,moving && u<1 ? 0.85*(1-u):0,0.5+1.25*u)
        for (i,n) in sparks.enumerated() {
            guard moving else{n.isHidden=true;continue}
            let u=(t*(0.30+0.03*Double(i%4))+Double(i)*0.618).truncatingRemainder(dividingBy:1)
            let a=Double(i)*2.39996
            let r=1.12+0.20*sin(a*3)
            let px:Double=x+r*cos(a)+0.14*sin(5*u+a)
            let pz:Double=z+r*0.7*sin(a)
            let fade:Double=0.95*sin(Double.pi*u)
            put(n,px,0.15+2.5*u,pz,fade,1.15-0.6*u)
        }
        // Flames stay beside and behind the companion so that the face is never covered.
        for (i,n) in flames.enumerated() {
            guard moving else{n.isHidden=true;continue}
            let u=(t*0.62+Double(i)*0.382).truncatingRemainder(dividingBy:1)
            let a:Double=Double.pi*(1+Double(i)/8)
            let swell:Double=sin(Double.pi*u)
            let px:Double=x+1.12*cos(a)+0.07*sin(t*3+a)
            let py:Double=0.52+0.90*u+0.6*y
            turn(n,t+Double(i)*0.37)
            put(n,px,py,z+0.75*sin(a),0.88*swell,0.72+0.42*swell)
        }
        for (i,n) in bolts.enumerated() {
            guard moving else{n.isHidden=true;continue}
            // One soft flash per side every 2.6 seconds, never a strobe.
            let clock=(t+Double(i)*1.3).truncatingRemainder(dividingBy:2.6)
            let side:Double=i==0 ? -1:1
            let flash:Double=clock<0.42 ? sin(Double.pi*clock/0.42):0
            put(n,x+side*1.18,1.15+y,z+0.1,flash,look.level>=3 ? 1.15:0.85)
        }
    }
}

struct AuraPanel:View {
    let pet:ViePet
    @AppStorage(AuraLook.key) private var element=AuraLook.initial
    @AppStorage(AuraLook.trialKey) private var trial=false
    private var level:Int {AuraLook.rank(pet.points)}
    private var note:String {
        if trial {return "Đang xem thử mức Ngôi sao. Hào quang trở về mức của bé sau 15 giây."}
        return ["Bé cần 5 tim để có hào quang đầu tiên. Bấm Xem thử để ngắm trước.",
                "Đã có vầng sáng và dấu chân màu. Đạt 15 tim để mở quầng sáng và lửa đuôi.",
                "Đã có quầng sáng và lửa đuôi. Đạt 30 tim để mở vòng sen và ngọn lửa.",
                "Bé đã có đủ vòng sen, ngọn lửa, quầng sáng và lửa đuôi."][level]
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("Hào quang tiến hóa").font(titleFace(20))
                Spacer()
                if level<3 {
                    Button(trial ? "Dừng":"Xem thử"){
                        if !trial && element==0 {element=AuraLook.initial}
                        trial.toggle()
                    }.buttonStyle(.bordered).tint(jadeText).font(.subheadline.bold()).disabled(pet.asleep)
                        .accessibilityIdentifier("pet.aura.trial")
                }
            }
            HStack(spacing:4) {
                ForEach(AuraLook.names.indices,id:\.self){i in
                    Button {element=i} label:{
                        VStack(spacing:5) {
                            swatch(i).frame(width:36,height:36).padding(3)
                                .overlay(Circle().stroke(element==i ? vermilion:Color.clear,lineWidth:2))
                            Text(AuraLook.names[i]).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(maxWidth:.infinity,minHeight:62).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("pet.aura.\(i)")
                        .accessibilityAddTraits(element==i ? .isSelected:[])
                }
            }
            Text(note).font(.footnote).foregroundStyle(.secondary)
        }.tile()
        .onAppear{trial=false}
        .onDisappear{trial=false}
        .task(id:trial){
            guard trial else{return}
            do {try await Task.sleep(for:.seconds(15))} catch{return}
            trial=false
        }
    }
    @ViewBuilder private func swatch(_ i:Int)->some View {
        if i==0 {
            Image(systemName:"nosign").font(.title2).foregroundStyle(.secondary)
        } else {
            let look=AuraLook(element:i,level:3)
            Circle().fill(RadialGradient(colors:[Color(uiColor:look.core),Color(uiColor:look.base)],center:.center,startRadius:1,endRadius:19))
        }
    }
}

#if targetEnvironment(simulator)
struct AuraShowcase:View {
    private let samples=[AuraLook(element:2,level:1),AuraLook(element:2,level:2),AuraLook(element:2,level:3),
                         AuraLook(element:1,level:3),AuraLook(element:3,level:3),AuraLook(element:4,level:3)]
    var body:some View {
        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
            ForEach(samples.indices,id:\.self){i in
                let look=samples[i]
                ZStack(alignment:.topLeading) {
                    PetPlayground(kind:i%3,look:look,sleep:false,active:true,still:false,serial:0,command:0,target:.zero,touch:{_,_,_ in})
                    Text(AuraLook.names[look.element]+" · mức \(look.level)").font(.caption.bold()).foregroundStyle(.white).padding(10)
                }.frame(height:216).background(pine).clipShape(RoundedRectangle(cornerRadius:18))
            }
        }.padding(10).navigationTitle("Hào quang").navigationBarTitleDisplayMode(.inline)
    }
}
#endif
