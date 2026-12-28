import SwiftUI

// Effects redrawn from the game for the calendar. Everything is painted in code on a small Canvas,
// stops when it is off screen, and falls back to one still frame when motion is turned off.

/// Brand green for text and icons on cards. It turns pale in dark mode, where pine would vanish.
var jadeText:Color {
    let day=UIColor(pine)
    return Color(uiColor:UIColor{$0.userInterfaceStyle == .dark ? UIColor(red:0.56,green:0.85,blue:0.74,alpha:1):day})
}

private let ember=Color(red:1,green:0.45,blue:0.12)
private let blaze=Color(red:1,green:0.78,blue:0.30)
private let gilt=Color(red:1,green:0.80,blue:0.36)
private let frost=Color(red:0.42,green:0.72,blue:1)
private let elfin=Color(red:0.50,green:0.90,blue:0.32)

private func wrap(_ v:Double)->Double {v-floor(v)}

struct EffectLayer:View {
    let draw:(GraphicsContext,CGSize,Double)->Void
    @AppStorage("motion") private var enabled=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var visible=false
    var body:some View {
        let moving=enabled && !reduce
        TimelineView(.animation(minimumInterval:1.0/24.0,paused:!(moving && visible && phase == .active))){tick in
            Canvas {context,size in
                let clock=tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:3600)
                draw(context,size,moving ? clock:1.7)
            }
        }
        .background {
            GeometryReader {g in
                let on=UIScreen.main.bounds.intersects(g.frame(in:.global))
                Color.clear.onChange(of:on,initial:true){_,value in visible=value}
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private extension GraphicsContext {
    func glow(_ color:Color,_ x:Double,_ y:Double,_ rx:Double,_ ry:Double,_ alpha:Double) {
        guard alpha>0.01,rx>0.2,ry>0.2 else{return}
        var c=self
        c.translateBy(x:x,y:y)
        c.scaleBy(x:1,y:ry/rx)
        let fade=Gradient(colors:[color.opacity(alpha),color.opacity(alpha*0.4),color.opacity(0)])
        c.fill(Path(ellipseIn:CGRect(x:-rx,y:-rx,width:2*rx,height:2*rx)),
               with:.radialGradient(fade,center:.zero,startRadius:0,endRadius:rx))
    }
    func star(_ color:Color,_ x:Double,_ y:Double,_ r:Double,_ alpha:Double) {
        guard alpha>0.01,r>0.2 else{return}
        glow(color,x,y,r*1.5,r*1.5,alpha*0.55)
        var p=Path()
        for i in 0..<8 {
            let a=Double(i)*Double.pi/4
            let k=i%2==0 ? r:r*0.2
            let point=CGPoint(x:x+k*sin(a),y:y-k*cos(a))
            if i==0 {p.move(to:point)} else {p.addLine(to:point)}
        }
        p.closeSubpath()
        fill(p,with:.color(.white.opacity(alpha)))
    }
}

/// Dragon-wing fire along the foot of the Tet card. It grows as the holiday comes closer.
struct TetBlaze:View {
    let left:Int
    private var heat:Double {left>90 ? 0.25:left>30 ? 0.50:left>7 ? 0.75:1}
    var body:some View {
        let power=heat
        EffectLayer {c,size,t in
            let w=Double(size.width),h=Double(size.height)
            let count=13
            for i in 0..<count {
                let u=Double(i)/Double(count-1)
                // Lower flames under the text on the left, taller ones by the artwork.
                let weight=0.42+0.58*u
                let slow:Double=0.18*sin(t*4.1+Double(i)*1.9)
                let fast:Double=0.08*sin(t*7.7+Double(i)*0.8)
                let beat:Double=0.74+slow+fast
                let tall=h*(0.42+0.62*power)*weight*beat
                let x=w*u
                for k in 0..<6 {
                    let v=Double(k)/5
                    let sway:Double=5*v*sin(t*3+Double(i)+v*2)
                    let width:Double=(w/Double(count))*(1.30-0.95*v)
                    let tone=k<3 ? blaze:ember
                    let foot:Double=h+2-tall*v*0.8
                    let reach:Double=tall*(0.46-0.18*v)+4
                    let alpha:Double=(0.92-0.50*v)*(0.60+0.40*power)
                    c.glow(tone,x+sway,foot,width,reach,alpha)
                }
            }
            for i in 0..<Int(6+16*power) {
                let u=wrap(t*(0.16+0.02*Double(i%5))+Double(i)*0.618)
                let lane:Double=0.30+0.68*wrap(Double(i)*0.381)
                let x:Double=w*lane+9*sin(6*u+Double(i))
                c.star(blaze,x,h*(1.02-1.05*u),1.8+3.2*(1-u),0.95*sin(Double.pi*u))
            }
            guard left<=7 else{return}
            for i in 0..<2 {
                let cycle=t/2.8+Double(i)*0.5
                let u=wrap(cycle),n=floor(cycle)
                let cx:Double=w*(0.56+0.36*wrap(n*0.618+Double(i)*0.4))
                let cy:Double=h*(0.24+0.18*wrap(n*0.37))
                for j in 0..<14 {
                    let a=Double(j)*2*Double.pi/14
                    let r=50*(1-pow(1-u,3))
                    let px:Double=cx+r*cos(a)
                    let py:Double=cy+r*sin(a)+12*u*u
                    c.star(j%2==0 ? gilt:ember,px,py,4.6*(1-u)+0.6,1-u)
                }
            }
        }
    }
}

/// Golden feathers of the heavenly wings. They keep to both margins so that the date stays readable.
struct FeatherFall:View {
    private static func feather(_ length:Double)->Path {
        var p=Path()
        p.move(to:CGPoint(x:0,y:-length/2))
        p.addCurve(to:CGPoint(x:0,y:length*0.38),control1:CGPoint(x:length*0.30,y:-length*0.26),control2:CGPoint(x:length*0.24,y:length*0.20))
        p.addCurve(to:CGPoint(x:0,y:-length/2),control1:CGPoint(x:-length*0.18,y:length*0.24),control2:CGPoint(x:-length*0.16,y:-length*0.24))
        p.closeSubpath()
        return p
    }
    var body:some View {
        EffectLayer {c,size,t in
            let w=Double(size.width),h=Double(size.height)
            c.glow(gilt,0,h*0.5,w*0.16,h*0.5,0.34)
            c.glow(gilt,w,h*0.5,w*0.16,h*0.5,0.34)
            for i in 0..<8 {
                let u=wrap(t*(0.075+0.008*Double(i%3))+Double(i)*0.382)
                let lane=0.02+0.10*wrap(Double(i)*0.618)
                let side=i%2==0 ? lane:1-lane
                let swing=sin(2*Double.pi*u*1.5+Double(i))
                let length=20+8*wrap(Double(i)*0.53)
                var layer=c
                layer.opacity=min(1,min(u,1-u)*6)*0.95
                layer.translateBy(x:w*side+12*swing,y:-18+(h+36)*u)
                layer.rotate(by:.degrees(48*swing+(i%2==0 ? 18:-18)))
                let shape=Self.feather(length)
                layer.fill(shape,with:.linearGradient(Gradient(colors:[.white,Color(red:1,green:0.90,blue:0.62),gilt]),startPoint:CGPoint(x:0,y:-length/2),endPoint:CGPoint(x:0,y:length/2)))
                layer.stroke(shape,with:.color(Color(red:0.80,green:0.56,blue:0.18).opacity(0.75)),lineWidth:0.7)
                var quill=Path()
                quill.move(to:CGPoint(x:0,y:-length*0.36))
                quill.addLine(to:CGPoint(x:0,y:length*0.56))
                layer.stroke(quill,with:.color(Color(red:0.80,green:0.56,blue:0.18)),lineWidth:0.8)
            }
            for i in 0..<12 {
                let u=wrap(t*0.33+Double(i)*0.618)
                let lane=0.02+0.18*wrap(Double(i)*0.445)
                let shine=sin(Double.pi*u)
                c.star(gilt,w*(i%2==0 ? lane:1-lane),h*wrap(Double(i)*0.271+0.08),4.6*shine,shine)
            }
        }
    }
}

/// The +11 weapon light, running along the edge of the current lucky hour.
struct EdgeLight:View {
    var radius:CGFloat=12
    static let margin:CGFloat=9
    var body:some View {
        EffectLayer {c,size,t in
            let frame=CGRect(origin:.zero,size:size).insetBy(dx:Self.margin,dy:Self.margin)
            guard frame.width>8,frame.height>8 else{return}
            let edge=RoundedRectangle(cornerRadius:radius).path(in:frame)
            let pulse=0.5+0.5*sin(t*2.2)
            var haze=c
            haze.addFilter(.blur(radius:4.5))
            haze.stroke(edge,with:.color(gilt.opacity(0.62+0.25*pulse)),lineWidth:4.5)
            c.stroke(edge,with:.color(gilt.opacity(0.9)),lineWidth:1.4)
            for tail in 0..<9 {
                let end=wrap(t*0.28-Double(tail)*0.026)
                let start=end-0.035
                let shade=GraphicsContext.Shading.color(.white.opacity(1-Double(tail)*0.105))
                let line=StrokeStyle(lineWidth:3.0-Double(tail)*0.22,lineCap:.round)
                if start>=0 {c.stroke(edge.trimmedPath(from:start,to:end),with:shade,style:line)}
                else {
                    c.stroke(edge.trimmedPath(from:0,to:end),with:shade,style:line)
                    c.stroke(edge.trimmedPath(from:1+start,to:1),with:shade,style:line)
                }
            }
            for i in 0..<4 {
                let u=wrap(t*0.42+Double(i)*0.25)
                let round=floor(t*0.42+Double(i)*0.25)
                let place:Double=max(0.01,wrap(Double(i)*0.29+round*0.37))
                let spot=edge.trimmedPath(from:0,to:place).currentPoint ?? .zero
                c.star(gilt,Double(spot.x),Double(spot.y)-4*u,5*sin(Double.pi*u),sin(Double.pi*u))
            }
        }
    }
}

/// Leaves of the elf wings circling the memory tree. The far half of each orbit is smaller and dimmer.
struct ElfLeaves:View {
    private static func leaf(_ n:Double)->Path {
        var p=Path()
        p.move(to:CGPoint(x:0,y:-n/2))
        p.addQuadCurve(to:CGPoint(x:0,y:n/2),control:CGPoint(x:n*0.46,y:0))
        p.addQuadCurve(to:CGPoint(x:0,y:-n/2),control:CGPoint(x:-n*0.46,y:0))
        p.closeSubpath()
        return p
    }
    var body:some View {
        EffectLayer {c,size,t in
            let w=Double(size.width),h=Double(size.height)
            for i in 0..<10 {
                let a=t*(0.42+0.03*Double(i%4))+Double(i)*2.39996
                let near=0.5+0.5*sin(a)
                let ring=0.38+0.10*wrap(Double(i)*0.618)
                let x=w*(0.5+ring*cos(a))
                let level:Double=0.18+0.60*wrap(Double(i)*0.382)+0.09*sin(a)
                let y:Double=h*level+4*sin(t*1.7+Double(i))
                let n=12+8*near
                c.glow(elfin,x,y,n*1.15,n*1.15,0.34+0.40*near)
                var layer=c
                layer.opacity=0.62+0.38*near
                layer.translateBy(x:x,y:y)
                layer.rotate(by:.radians(a+0.9*sin(t*1.3+Double(i))))
                layer.scaleBy(x:0.45+0.55*abs(cos(t*1.1+Double(i))),y:1)
                let shape=Self.leaf(n)
                layer.stroke(shape,with:.color(Color(red:0.10,green:0.45,blue:0.14).opacity(0.8)),lineWidth:1)
                layer.fill(shape,with:.linearGradient(Gradient(colors:[Color(red:0.97,green:1,blue:0.62),Color(red:0.36,green:0.86,blue:0.18)]),startPoint:CGPoint(x:0,y:-n/2),endPoint:CGPoint(x:0,y:n/2)))
            }
            for i in 0..<7 {
                let u=wrap(t*0.22+Double(i)*0.382)
                let x:Double=w*(0.10+0.80*wrap(Double(i)*0.618))
                c.star(elfin,x,h*(0.92-0.75*u),4.2,sin(Double.pi*u))
            }
        }
    }
}

/// Triple Shot, once: arrows of light fall and burst when a task is finished. One soft lightning, no strobe.
struct ArrowRain:View {
    let trigger:Int
    @AppStorage("motion") private var enabled=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var start:Date?
    private static let length=2.0
    private func paint(_ c:GraphicsContext,_ size:CGSize,_ t:Double) {
        let w=Double(size.width),h=Double(size.height)
        let reach=min(h*0.86,460)
        for i in 0..<16 {
            let local=t-0.055*Double(i%8)-(i>7 ? 0.26:0)
            guard local>0 else{continue}
            let tone=i%3==0 ? Color(red:1,green:0.62,blue:0.10):Color(red:0.12,green:0.48,blue:1)
            let landX=w*(0.05+0.90*wrap(Double(i)*0.618))
            let landY=reach*(0.52+0.48*wrap(Double(i)*0.382))
            let lean=(wrap(Double(i)*0.271)-0.5)*0.55
            let u=local/0.46
            if u<1 {
                let tipY = -60+(landY+60)*u*u
                let tipX=landX-lean*(landY-tipY)
                let trail=min(110,54+70*u)
                var shaft=Path()
                shaft.move(to:CGPoint(x:tipX-lean*trail,y:tipY-trail))
                shaft.addLine(to:CGPoint(x:tipX,y:tipY))
                let fade=Gradient(colors:[tone.opacity(0),tone,.white])
                c.stroke(shaft,with:.linearGradient(fade,startPoint:CGPoint(x:tipX-lean*trail,y:tipY-trail),endPoint:CGPoint(x:tipX,y:tipY)),style:StrokeStyle(lineWidth:3,lineCap:.round))
                c.glow(tone,tipX,tipY,13,13,0.85)
                var layer=c
                layer.translateBy(x:tipX,y:tipY)
                layer.rotate(by:.radians(-atan(lean)))
                var head=Path()
                head.move(to:CGPoint(x:0,y:8))
                head.addLine(to:CGPoint(x:5,y:-5))
                head.addLine(to:CGPoint(x:0,y:-2))
                head.addLine(to:CGPoint(x:-5,y:-5))
                head.closeSubpath()
                layer.fill(head,with:.color(.white))
            } else {
                let v=(local-0.46)/0.72
                guard v<1 else{continue}
                let out=1-pow(1-v,3)
                c.glow(tone,landX,landY,12+28*out,9+18*out,0.75*(1-v))
                for j in 0..<7 {
                    let a=Double(j)*0.8976+Double(i)
                    let px:Double=landX+34*out*cos(a)
                    let py:Double=landY+26*out*sin(a)+16*v*v
                    c.star(tone,px,py,4.4*(1-v)+0.4,1-v)
                }
            }
        }
        let spark=(t-0.52)/0.62
        if spark>0 && spark<1 {
            for k in 0..<2 {
                let x=w*(k==0 ? 0.24:0.77)
                var bolt=Path()
                bolt.move(to:CGPoint(x:x,y:0))
                for j in 1...8 {
                    let turn=(wrap(Double(j*7+k*3)*0.618)-0.5)*46
                    bolt.addLine(to:CGPoint(x:x+turn,y:reach*0.8*Double(j)/8))
                }
                let alpha=sin(Double.pi*spark)
                var haze=c
                haze.addFilter(.blur(radius:5))
                haze.stroke(bolt,with:.color(frost.opacity(0.85*alpha)),style:StrokeStyle(lineWidth:7,lineJoin:.round))
                c.stroke(bolt,with:.color(.white.opacity(0.9*alpha)),style:StrokeStyle(lineWidth:1.8,lineJoin:.round))
            }
        }
    }
    var body:some View {
        ZStack {
            Color.clear
            if let start {
                TimelineView(.animation(minimumInterval:1.0/30.0)){tick in
                    Canvas {c,size in paint(c,size,tick.date.timeIntervalSince(start))}
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        .onChange(of:trigger){old,new in
            if new>old && enabled && !reduce {start=Date()}
        }
        .task(id:start){
            guard start != nil else{return}
            do {try await Task.sleep(for:.seconds(Self.length))} catch{return}
            start=nil
        }
    }
}

#if targetEnvironment(simulator)
struct EffectProof:View {
    @State private var pulse=0
    private let eve=Day(Day.from(2027,1,1,false)!.id-5)
    private let full=Day.from(2026,11,15,false)!
    var body:some View {
        VStack(spacing:10) {
            TearSheet(day:full,theme:0,shade:0.68)
            LuckyClock(day:.today,previewHour:Day.today.hours[1])
            TetCountdown(day:Day(eve.id-35))
            TetCountdown(day:eve)
        }.padding(.horizontal,17).frame(maxHeight:.infinity,alignment:.top).paper()
        .overlay {ArrowRain(trigger:pulse)}
        .toolbar(.hidden,for:.navigationBar)
        .task {
            // Leave the first screenshots clear, then keep the arrows falling.
            try? await Task.sleep(for:.seconds(13))
            while !Task.isCancelled {
                pulse+=1
                try? await Task.sleep(for:.seconds(2.05))
            }
        }
    }
}
#endif
