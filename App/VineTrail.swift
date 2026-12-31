import SwiftUI

// Anchors are measured on the individual vine images, from top to bottom.
// The central branch leads to the day's photo. Extra buds are earned by care.
struct VineTrail:View {
    let rank:Int
    let seed:Int
    let left:Bool
    let flowers:Int
    let variety:Int
    let effect:Int
    @Environment(\.scenePhase) private var scene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible=false
    @State private var entered=Date.distantPast
    @State private var resting=false
    @EffectOn(.fireflies) private var lights
    @ObservedObject private var power=PowerSense.shared
    private static let bloom=2.2
    private var live:Bool {visible && !resting && scene == .active && effect != 0 && !reduceMotion}
    private var variant:Int {rank%4}
    private static let nodes:[[(Double,Double)]]=[
        [(0.54,0.49),(0.31,0.19),(0.66,0.68),(0.37,0.85),(0.62,0.32)],
        [(0.58,0.49),(0.37,0.20),(0.43,0.69),(0.57,0.86),(0.34,0.35)],
        [(0.47,0.48),(0.53,0.18),(0.46,0.67),(0.50,0.85),(0.49,0.35)],
        [(0.64,0.49),(0.54,0.17),(0.30,0.68),(0.62,0.84),(0.36,0.34)]
    ]
    var body:some View {
        GeometryReader {g in
            ZStack {
                Image("ClimbingVine"+String(variant))
                    .resizable().interpolation(.high)
                    .frame(width:g.size.width,height:g.size.height+4)
                    .offset(y:0)
                TimelineView(.animation(minimumInterval:1.0/20,paused:!live)){tick in
                    Canvas {context,size in
                        render(context,size,tick.date)
                    }
                }.frame(width:g.size.width,height:g.size.height)
                if lights && visible {
                    TimelineView(.animation(minimumInterval:1/Double(power.rate(12)),paused:scene != .active)) {tick in
                        Canvas {context,size in glimmer(context,size,tick.date.timeIntervalSinceReferenceDate)}
                    }.frame(width:g.size.width,height:g.size.height)
                }
            }.frame(width:g.size.width,height:g.size.height)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        .onAppear {entered=Date();visible=true}
        .onDisappear {visible=false}
        // The flowers open once, then nothing is drawn until the next visit.
        .task(id:entered) {
            resting=false
            do {try await Task.sleep(for:.seconds(Self.bloom))} catch {return}
            resting=true
        }
        .onChange(of:effect){_,_ in entered=Date()}
        .onChange(of:flowers){old,new in if new>old {entered=Date()}}
    }

    /// Two fireflies and one petal beside the vine.
    private func glimmer(_ canvas:GraphicsContext,_ size:CGSize,_ t:Double) {
        let w=Double(size.width),h=Double(size.height),phase=Double(abs(seed)%97)*0.723
        for i in 0..<2 {
            let f=Double(i)*2
            let u=(t/(5.6+f)+phase+f*0.25).truncatingRemainder(dividingBy:1)
            let cx=w*(0.5+0.35*cos(7*u+phase+f)),cy=h*(1-u)+sin(f+t*2)*6
            let light=max(0,sin(Double.pi*u)*(0.62+0.38*cos(t*3.7+phase+f*4)))
            let fade=Gradient(colors:[.yellow.opacity(light),.orange.opacity(0)])
            canvas.fill(Path(ellipseIn:CGRect(x:cx-7,y:cy-7,width:14,height:14)),with:.radialGradient(fade,center:CGPoint(x:cx,y:cy),startRadius:0,endRadius:7))
        }
        let u=(t/6.7+phase).truncatingRemainder(dividingBy:1)
        var petal=canvas
        petal.opacity=min(1,min(u,1-u)*5)
        petal.translateBy(x:w/2+sin(8*u+phase)*w*0.29,y:h*(0.08+0.86*u))
        petal.rotate(by:.degrees(u*365))
        petal.draw(Image("PinkPetal"),in:CGRect(x:-5,y:-5,width:10,height:10))
    }
    private func render(_ canvas:GraphicsContext,_ size:CGSize,_ now:Date) {
        let w=Double(size.width),h=Double(size.height)
        guard w>1,h>1 else{return}
        let animated=live
        let age=animated ? max(0,now.timeIntervalSince(entered)):20
        let t=animated ? now.timeIntervalSinceReferenceDate:0
        let k=abs(seed)%97
        let phase=Double(k)*0.723
        let breeze=animated ? (sin(t*1.95+phase)+0.32*sin(t*3.8+phase))*max(0,1-age/Self.bloom):0
        let direction=left ? -1.0:1.0
        let joints=Self.nodes[variant]
        let scale=min(1,w/58)
        func art(_ name:String,_ x:Double,_ y:Double,_ width:Double,_ angle:Double=0,_ opacity:Double=1,_ pivot:Double=0.5) {
            guard opacity>0,width>0 else{return}
            var image=canvas
            image.opacity=min(1,opacity)
            image.translateBy(x:x,y:y)
            image.rotate(by:.degrees(angle))
            let edge=width*scale
            image.draw(Image(name),in:CGRect(x:-edge/2,y:-edge*pivot,width:edge,height:edge))
        }
        func anchor(_ n:Int)->(Double,Double) {
            let p=joints[n]
            return (p.0*w,p.1*h)
        }
        // Leaf clusters turn around the cut end of their petiole.
        let (x,y)=anchor(0)
        art("TreeTip"+String(1+k%3),x,y,34,direction*(66+10*breeze),1,0.92)
        let (xa,ya)=anchor(1)
        art("TreeTip"+String(1+(k+1)%3),xa,ya,22,-direction*(47+12*breeze),1,0.92)
        let (xb,yb)=anchor(3)
        art("TreeTip"+String(1+(k+2)%3),xb,yb,23,direction*(51-10*breeze),1,0.92)
        // A small bud stays attached to unearned branches. Every day has
        // botanical foliage, independently of the user's number of visits.
        let count=min(5,max(0,flowers))
        if count==0 {
            art("PeachBud",x,y,17,-direction*24+breeze*6,1,0.88)
        }
        for n in 0..<count {
            let (px,py)=anchor(n)
            let delay=Double(n)*0.12
            let local=max(0,age-delay)
            let reveal=animated ? min(1,local/0.85):1
            let smooth=reveal*reveal*(3-2*reveal)
            let opening=smooth+0.12*sin(smooth * .pi)
            let kind=(k+n)%max(1,min(variety,TreeCare.flowers.count))
            let turn=Double((k*37+n*53)%360)+breeze*6-25*(1-smooth)
            if reveal<1 {art("PeachBud",px,py,16,8*breeze,1-smooth,0.83)}
            let diameter=n==0 ? 30.0:(n<3 ? 22.0:17.0)
            art(TreeCare.flowers[kind],px,py,diameter*opening,turn)
        }
    }
}

struct VineMonth:View {
    let month:Int
    var body:some View {
        HStack(spacing:-6) {
            Image("TreeTip2").resizable().scaledToFit().frame(width:30,height:30)
                .rotationEffect(.degrees(-62)).accessibilityHidden(true)
            Text("Tháng \(month%100) · "+String(month/100))
                .font(.headline).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal,18).padding(.vertical,8)
                .background(LinearGradient(colors:[pine,Color(red:0.07,green:0.36,blue:0.27)],startPoint:.leading,endPoint:.trailing),in:Capsule())
                .overlay(Capsule().stroke(wheat.opacity(0.56),lineWidth:1))
            Image("TreeTip3").resizable().scaledToFit().frame(width:30,height:30)
                .rotationEffect(.degrees(62)).accessibilityHidden(true)
        }.frame(maxWidth:.infinity).zIndex(1)
    }
}
