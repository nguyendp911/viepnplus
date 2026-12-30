import Foundation
import CoreGraphics

/// What moves on the wallpaper when the screen wakes. Every picture depends only on the second,
/// so the page in the app and the film in the Live Photo show the same thing.
enum LockMotion:Int,CaseIterable,Identifiable {
    case season,peach,apricot,fireworks,fireflies,stars,rain,sunshine,drift
    var id:Int {rawValue}
    static let key="posterMotion"
    var title:String {
        ["Theo mùa","Hoa đào","Hoa mai","Pháo hoa","Đom đóm","Sao băng","Mưa","Nắng sớm","Trôi nhẹ"][rawValue]
    }
    /// The effect of one day: the seasons choose their own.
    func on(_ d:Day)->LockMotion {
        guard self == .season else{return self}
        let first=d.lm==1 && !d.leap
        if d.tet<=1 || (first && d.ld<=3) {return .fireworks}
        if d.tet<=30 {return .peach}
        if first && d.ld<=13 {return .apricot}
        if (14...16).contains(d.ld) {return .stars}
        switch d.m {
        case 5...8:return .fireflies
        case 3,4,9,10,11:return .sunshine
        default:return .stars
        }
    }

    // MARK: Time
    /// The film is two seconds long. The lock screen plays the last half second before the still, about three times slower,
    /// and stops there. So that half second holds a second and a half of falling, coming to rest at the still.
    static let length=2.0,still=1.5,rate=60,end=2.6
    static var frames:Int {Int(length*Double(rate))}
    static var stillFrame:Int {Int(still*Double(rate))}
    /// Second of the scene at a second of the film.
    static func scene(_ film:Double)->Double {
        guard film>1 else{return max(0,film)}
        let u=min(1,(film-1)/(still-1))
        return 1+(end-1)*(1-pow(1-u,2))
    }
    /// Second of the film, so many seconds after the screen woke.
    static func film(_ awake:Double)->Double {still-0.5+0.5*min(1,max(0,awake/1.5))}
    /// The background comes to rest exactly where the still has it. The shift is a share of the width.
    func pose(_ t:Double)->(scale:Double,shift:Double) {
        let left=max(0,1-t/Self.end)
        return self == .drift ? (1+0.17*left,0.045*left):(1+0.06*left,0)
    }

    // MARK: Drawing
    /// Lights are added to the picture instead of covering it.
    var glows:Bool {[.fireworks,.fireflies,.stars,.sunshine].contains(self)}
    /// Lights need a night: the picture is multiplied by these two colours, from top to bottom. A picture that is dark already keeps more of its own light.
    func night(_ bright:Double)->[(r:Double,g:Double,b:Double)]? {
        let deep:Double
        switch self {
        case .fireworks,.stars:deep=0.96
        case .fireflies:deep=0.88
        case .rain:deep=0.62
        // By day only the sky gets a shade, for the white clock and widgets. Dark pictures and photos stay as they are.
        default:return bright<1 ? nil:[(0.44,0.47,0.62),(1,1,1)]
        }
        let k=deep*min(1,max(0,bright))
        return [(0.10,0.17,0.46),(0.30,0.37,0.66)].map{(1-k*(1-$0.0),1-k*(1-$0.1),1-k*(1-$0.2))}
    }
    func darken(_ g:CGContext,_ size:CGSize,_ bright:Double) {
        guard let two=night(bright),let shade=Self.ramp(two.map{Self.tone($0.r,$0.g,$0.b)},[0,1]) else{return}
        g.saveGState()
        g.setBlendMode(.multiply)
        g.drawLinearGradient(shade,start:.zero,end:CGPoint(x:0,y:size.height),options:[])
        g.restoreGState()
    }
    private static let space=CGColorSpace(name:CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private static func tone(_ r:Double,_ g:Double,_ b:Double,_ a:Double=1)->CGColor {
        CGColor(colorSpace:space,components:[CGFloat(r),CGFloat(g),CGFloat(b),CGFloat(a)]) ?? CGColor(gray:1,alpha:CGFloat(a))
    }
    private static func ramp(_ colours:[CGColor],_ stops:[CGFloat])->CGGradient? {CGGradient(colorsSpace:space,colors:colours as CFArray,locations:stops)}
    private static func glow(_ g:CGContext,_ x:Double,_ y:Double,_ r:Double,_ c:(Double,Double,Double),_ alpha:Double) {
        guard alpha>0.01,let light=ramp([tone(c.0,c.1,c.2,alpha),tone(c.0,c.1,c.2,alpha*0.28),tone(c.0,c.1,c.2,0)],[0,0.35,1]) else{return}
        let at=CGPoint(x:x,y:y)
        g.drawRadialGradient(light,startCenter:at,startRadius:0,endCenter:at,endRadius:CGFloat(r),options:[])
    }
    /// Between the picture and the calendar. The origin is the upper left corner.
    func behind(_ g:CGContext,_ size:CGSize,_ t:Double) {
        layer(g,size){tall in
            switch self {
            case .peach:petals(g,tall,t,front:false,gold:false)
            case .apricot:petals(g,tall,t,front:false,gold:true)
            case .fireworks:fire(g,t)
            case .fireflies:flies(g,tall,t,front:false)
            case .stars:sky(g,tall,t)
            case .rain:drops(g,tall,t)
            case .sunshine:beams(g,tall,t)
            case .season,.drift:break
            }
        }
    }
    /// Whether anything passes in front of the calendar.
    var nears:Bool {[.peach,.apricot,.fireflies].contains(self)}
    /// In front of the calendar: only a few, so that it stays easy to read.
    func front(_ g:CGContext,_ size:CGSize,_ t:Double) {
        layer(g,size){tall in
            switch self {
            case .peach:petals(g,tall,t,front:true,gold:false)
            case .apricot:petals(g,tall,t,front:true,gold:true)
            case .fireflies:flies(g,tall,t,front:true)
            default:break
            }
        }
    }
    /// All sizes below are for a screen 430 wide.
    private func layer(_ g:CGContext,_ size:CGSize,_ draw:(Double)->Void) {
        guard size.width>0 else{return}
        let k=size.width/430
        g.saveGState()
        g.scaleBy(x:k,y:k)
        draw(Double(size.height/k))
        g.restoreGState()
    }
    private func petals(_ g:CGContext,_ tall:Double,_ t:Double,front:Bool,gold:Bool) {
        let colours=gold ? [Self.tone(1,0.93,0.50),Self.tone(1,0.80,0.20),Self.tone(0.93,0.60,0.08)]:[Self.tone(1,0.91,0.94),Self.tone(1,0.70,0.80),Self.tone(0.90,0.38,0.55)]
        guard let skin=Self.ramp(colours,[0,0.55,1]) else{return}
        for i in 0..<(front ? 4:34) {
            let n=front ? i+100:i
            let near=front ? 1.5+0.6*TetShow.noise(n,3):0.5+0.75*TetShow.noise(n,3)
            let fall=TetShow.noise(n,2)+t*(0.09+0.06*TetShow.noise(n,1))*near
            let u=fall-floor(fall),lane=TetShow.noise(n,10+Int(floor(fall)))
            let x=460*lane+26*sin(1.7*t+Double(n))-46*u,y = -30+(tall+60)*u
            let turn:Double=Double(n)+t*(0.7+1.1*TetShow.noise(n,5)),tip:Double=Double(n)*1.7+t*(1.2+1.5*TetShow.noise(n,6))
            let r=9*near,flat:Double=max(0.3,abs(cos(tip)))
            g.saveGState()
            g.setAlpha(CGFloat(min(1,min((1-u)*7,u*10))*(front ? 0.9:0.96)))
            g.translateBy(x:x,y:y)
            g.rotate(by:turn)
            g.scaleBy(x:1,y:flat)
            let p=CGMutablePath()
            p.move(to:CGPoint(x:0,y:r))
            p.addCurve(to:CGPoint(x:-0.24*r,y:-r),control1:CGPoint(x:-1.15*r,y:0.45*r),control2:CGPoint(x:-0.95*r,y:-0.9*r))
            p.addLine(to:CGPoint(x:0,y:-0.76*r))
            p.addLine(to:CGPoint(x:0.24*r,y:-r))
            p.addCurve(to:CGPoint(x:0,y:r),control1:CGPoint(x:0.95*r,y:-0.9*r),control2:CGPoint(x:1.15*r,y:0.45*r))
            g.addPath(p)
            g.clip()
            g.drawLinearGradient(skin,start:CGPoint(x:-0.3*r,y:-r),end:CGPoint(x:0.2*r,y:r),options:[])
            g.restoreGState()
        }
    }
    /// Below the clock and the widgets.
    private static let volley:[TetShow.Burst]={
        let list:[(Double,Double,Double,Double,Int,Int)]=[(-0.3,790,870,300,0,4),(0.35,260,1010,320,1,0),(0.9,820,1190,300,0,2),(1.35,430,900,340,2,0),
                                                          (1.75,880,960,300,1,1),(2.05,200,1210,300,0,3),(2.2,640,1090,330,0,5)]
        return list.enumerated().map{TetShow.Burst(time:$1.0,x:$1.1,y:$1.2,reach:$1.3,kind:$1.4,tone:$1.5,seed:$0+1)}
    }()
    private func fire(_ g:CGContext,_ t:Double) {
        let k=430/TetShow.wide
        g.setBlendMode(.plusLighter)
        g.setLineCap(.round)
        for b in Self.volley {
            let u=t-b.time,c=TetShow.tones[b.tone]
            guard u>0,u<1.7 else{continue}
            Self.glow(g,b.x*k,(b.y+40*u)*k,b.reach*1.7*k,(c.0*c.0,c.1*c.1,c.2*c.2),0.42*pow(1-u/1.7,1.4))
        }
        for s in TetShow.sparks(Self.volley,t) {
            let peak=max(s.r,max(s.g,s.b))
            guard peak>0.03 else{continue}
            let c=(pow(s.r/peak,0.8),pow(s.g/peak,0.8),pow(s.b/peak,0.8))
            if s.dx==0 && s.dy==0 {
                Self.glow(g,s.x*k,s.y*k,s.wide*k,c,min(1,peak)*0.8)
                continue
            }
            g.setStrokeColor(Self.tone(c.0,c.1,c.2,min(1,peak)))
            g.setLineWidth(CGFloat(max(0.7,s.wide*k*0.62)))
            g.move(to:CGPoint(x:(s.x-s.dx)*k,y:(s.y-s.dy)*k))
            g.addLine(to:CGPoint(x:(s.x+s.dx)*k,y:(s.y+s.dy)*k))
            g.strokePath()
        }
    }
    private func flies(_ g:CGContext,_ tall:Double,_ t:Double,front:Bool) {
        g.setBlendMode(.plusLighter)
        for i in 0..<(front ? 5:34) {
            let n=front ? i+200:i,a=Double(n)*2.4
            let x=430*TetShow.noise(n,1)+30*sin(0.9*t+a)+12*sin(2.3*t+a*1.7)
            let y=tall*(0.30+0.66*TetShow.noise(n,2))+24*cos(0.8*t+a*1.3)-10*t
            let beat=0.5+0.5*sin((1.6+1.2*TetShow.noise(n,3))*t+a),light=0.22+0.78*beat*beat
            let r=(front ? 3.4:1.5)+2.2*TetShow.noise(n,4)
            Self.glow(g,x,y,r*7,(1,0.86,0.36),0.62*light)
            Self.glow(g,x,y,r*1.7,(1,0.98,0.80),light)
        }
    }
    private func sky(_ g:CGContext,_ tall:Double,_ t:Double) {
        g.setBlendMode(.plusLighter)
        for i in 0..<150 {
            let y=tall*0.66*pow(TetShow.noise(i,42),1.15),big=pow(TetShow.noise(i,43),3)
            let blink=0.55+0.45*sin(t*(2+3*TetShow.noise(i,44))+Double(i))
            let r=0.5+1.3*big,x=430*TetShow.noise(i,41)
            g.setFillColor(Self.tone(0.92,0.95,1,(0.35+0.65*big)*blink))
            g.fillEllipse(in:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
            if big>0.55 {Self.glow(g,x,y,r*6,(0.75,0.86,1),0.4*blink)}
        }
        // The last one is still on its way in the still.
        for (start,x,y,far) in [(-0.2,300.0,0.13,190.0),(0.7,40.0,0.24,250.0),(1.55,70.0,0.36,300.0)] {
            let u=(t-start)/1.35
            guard u>0,u<1 else{continue}
            let go=1-pow(1-u,2.2),trail=95*sin(Double.pi*min(1,u*1.05)),light=min(1,u*8)*min(1,(1-u)*3.2)
            let hx=x+far*go,hy=tall*y+far*0.42*go
            let c=0.922,s=0.387
            guard let tail=Self.ramp([Self.tone(1,1,1,light),Self.tone(0.70,0.85,1,0)],[0,1]) else{continue}
            g.saveGState()
            g.move(to:CGPoint(x:hx-s*1.5,y:hy+c*1.5))
            g.addLine(to:CGPoint(x:hx+s*1.5,y:hy-c*1.5))
            g.addLine(to:CGPoint(x:hx-c*trail,y:hy-s*trail))
            g.closePath()
            g.clip()
            g.drawLinearGradient(tail,start:CGPoint(x:hx,y:hy),end:CGPoint(x:hx-c*trail,y:hy-s*trail),options:[])
            g.restoreGState()
            Self.glow(g,hx,hy,13,(0.85,0.93,1),light)
        }
    }
    private func drops(_ g:CGContext,_ tall:Double,_ t:Double) {
        g.setLineCap(.round)
        for depth in 0..<3 {
            let near=Double(depth)/2,long=18+30*near
            for i in 0..<64 {
                let n=i*3+depth
                let fall=t*(0.75+0.5*near)*(0.9+0.2*TetShow.noise(n,61))+TetShow.noise(n,62)
                let y=(fall-floor(fall))*(tall+110)-70,x=TetShow.noise(n,63+Int(floor(fall))%7)*490-y*0.06
                g.move(to:CGPoint(x:x,y:y))
                g.addLine(to:CGPoint(x:x-long*0.06,y:y+long))
            }
            g.setStrokeColor(Self.tone(0.84,0.91,1,0.20+0.20*near))
            g.setLineWidth(CGFloat(0.7+0.9*near))
            g.strokePath()
        }
    }
    private func beams(_ g:CGContext,_ tall:Double,_ t:Double) {
        g.setBlendMode(.plusLighter)
        let from=CGPoint(x:445,y:-60)
        guard let light=Self.ramp([Self.tone(1,0.90,0.62,0.22),Self.tone(1,0.86,0.55,0.09),Self.tone(1,0.84,0.50,0)],[0,0.5,1]) else{return}
        for i in 0..<6 {
            let a=1.72+0.17*Double(i)+0.05*sin(1.1*t+Double(i)*1.9)+0.035*t,half=0.022+0.030*TetShow.noise(i,7)
            let far=tall*1.3
            // Five beams inside one another have no hard edge.
            for k in 1...5 {
                let wide=half*Double(k)/5*1.5
                g.saveGState()
                g.setAlpha(CGFloat(0.20+0.13*sin(1.5*t+Double(i)*2.3)))
                g.move(to:from)
                g.addLine(to:CGPoint(x:from.x+cos(a-wide)*far,y:from.y+sin(a-wide)*far))
                g.addLine(to:CGPoint(x:from.x+cos(a+wide)*far,y:from.y+sin(a+wide)*far))
                g.closePath()
                g.clip()
                g.drawRadialGradient(light,startCenter:from,startRadius:0,endCenter:from,endRadius:CGFloat(tall*0.95),options:[])
                g.restoreGState()
            }
        }
        Self.glow(g,430,-10,210,(1,0.90,0.62),0.45)
        for i in 0..<26 {
            let up=TetShow.noise(i,12)+t*(0.025+0.035*TetShow.noise(i,11)),u=up-floor(up)
            let x=430*TetShow.noise(i,13)+18*sin(0.8*t+Double(i)),y=tall*(1-u)
            Self.glow(g,x,y,4+13*pow(TetShow.noise(i,14),3),(1,0.92,0.70),0.75*sin(Double.pi*u)*(0.6+0.4*sin(2*t+Double(i)*1.3)))
        }
    }
}
