import SwiftUI

/// The painted sky behind the 3D house: hills and rice fields, sun, stars, the moon of the lunar day, clouds and fireworks.
struct HomeSky:View {
    let stage:HomeStage
    let moment:HomeMoment
    let weather:HomeWeather
    let still:Bool
    let active:Bool
    /// Seconds after the new year at a moment of the screen.
    let festival:(Date)->Double
    private func colour(_ c:Tint,_ alpha:Double=1)->Color {Color(red:min(1,max(0,c.x)),green:min(1,max(0,c.y)),blue:min(1,max(0,c.z)),opacity:alpha)}
    /// Hills that join themselves after a full turn of the head.
    private func ridge(_ u:Double,_ seed:Double,_ rough:Double)->Double {
        let a=2*Double.pi*u
        let one:Double=sin(a*2+seed)*0.42,two:Double=sin(a*5+seed*2.3)*0.27,three:Double=sin(a*11+seed*4.1)*0.14*rough,four:Double=sin(a*23+seed*1.7)*0.06*rough
        return 0.5+0.5*(one+two+three+four)
    }
    private func paint(_ g:inout GraphicsContext,_ size:CGSize,_ time:Double,_ after:Double) {
        let w=Double(size.width),h=Double(size.height),l=moment.light.under(weather)
        let line=Double(stage.horizon)*h
        // One turn of the painting is four screens wide.
        let round=4*w,shift=stage.heading*w*1.5
        func across(_ u:Double)->Double {
            let x=(u*round+shift).truncatingRemainder(dividingBy:round)
            let y=x<0 ? x+round:x
            return y>round-w*0.6 ? y-round:y
        }
        let flash=after > -1 ? HomeFire.flash(after)*0.16:Tint(repeating:0)
        let dome=Gradient(stops:[.init(color:colour(l.top+flash),location:0),.init(color:colour(l.mid+flash),location:0.58),.init(color:colour(l.edge+flash),location:1)])
        g.fill(Path(CGRect(x:0,y:0,width:w,height:h)),with:.linearGradient(dome,startPoint:CGPoint(x:0,y:min(0,line-h*0.75)),endPoint:CGPoint(x:0,y:line)))
        if l.stars>0.02 {stars(&g,w,line,l.stars,time,across)}
        sun(&g,w,line,l)
        if let part=moment.moon {moon(&g,w,line,part,l)}
        clouds(&g,w,line,l,time,round,across)
        hills(&g,w,h,line,l,shift,round)
        if after > -1 {fire(&g,w,after)}
    }
    private func stars(_ g:inout GraphicsContext,_ w:Double,_ line:Double,_ power:Double,_ time:Double,_ across:(Double)->Double) {
        for i in 0..<260 {
            let x=across(TetShow.noise(i,41)),y=line*pow(TetShow.noise(i,42),1.25)*0.97
            guard x > -4,x<w+4 else{continue}
            let big=TetShow.noise(i,43),r=0.45+1.15*big*big*big
            let blink=still ? 1:0.78+0.22*sin(time*(0.8+2*TetShow.noise(i,44))+Double(i))
            let low=1-pow(max(0,y/max(1,line)),3)
            let warm=TetShow.noise(i,45)
            let c=Color(red:0.86+0.14*warm,green:0.90,blue:1-0.14*warm,opacity:power*blink*low*(0.35+0.65*big))
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(c))
        }
    }
    private func sun(_ g:inout GraphicsContext,_ w:Double,_ line:Double,_ l:HomeLight) {
        let up=moment.height
        guard up > -7 else{return}
        // The house looks south: the sun rises on the right of the picture and sets on the left, behind the roof.
        let v=moment.sun,x=w*(0.5+0.42*v.x)+stage.heading*w*1.5,y=line-min(up,90)/90*line*0.55
        let clear=1-0.92*weather.cover,low=max(0,1-abs(up)/16)
        let warm=Tint(1,0.93-0.26*low,0.78-0.42*low)
        let r=w*(0.62+0.5*low)
        g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[colour(warm,0.52*clear),colour(warm,0.16*clear),colour(warm,0)]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r))
        if up > -2 {
            let d=w*0.042
            g.fill(Path(ellipseIn:CGRect(x:x-d,y:y-d,width:2*d,height:2*d)),with:.radialGradient(Gradient(colors:[colour(Tint(1,0.99,0.93),clear),colour(warm,clear),colour(warm,0)]),center:CGPoint(x:x,y:y),startRadius:d*0.55,endRadius:d))
        }
    }
    private func moon(_ g:inout GraphicsContext,_ w:Double,_ line:Double,_ part:Double,_ l:HomeLight) {
        let x=w*(0.94-0.88*part)+stage.heading*w*1.5
        let y=line*(1-0.47*sin(Double.pi*part))
        let r=w*0.052
        let night=min(1,0.22+l.stars+l.lantern*0.6)*(1-0.86*weather.cover)
        guard night>0.03 else{return}
        let share=(1-cos(moment.day.phase))/2,c=CGPoint(x:x,y:y)
        let halo=r*(3+5*share)
        g.fill(Path(ellipseIn:CGRect(x:x-halo,y:y-halo,width:2*halo,height:2*halo)),with:.radialGradient(Gradient(colors:[Color(red:0.86,green:0.90,blue:1,opacity:0.34*night*share),.clear]),center:c,startRadius:r*0.8,endRadius:halo))
        if l.stars>0.3 {
            // The dark side still shows a little, as it does on a clear night.
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(Color(red:0.30,green:0.36,blue:0.52,opacity:0.45*night)))
        }
        let waxing=moment.day.phase<Double.pi,bulge=cos(moment.day.phase)
        var shape=Path()
        for i in 0...40 {
            let a = -Double.pi/2+Double.pi*Double(i)/40
            let p=CGPoint(x:x+(waxing ? 1:-1)*r*cos(a),y:y+r*sin(a))
            if i==0 {shape.move(to:p)} else {shape.addLine(to:p)}
        }
        for i in 0...40 {
            let a=Double.pi/2-Double.pi*Double(i)/40
            shape.addLine(to:CGPoint(x:x+(waxing ? 1:-1)*r*bulge*cos(a),y:y+r*sin(a)))
        }
        shape.closeSubpath()
        g.fill(shape,with:.radialGradient(Gradient(colors:[Color(red:1,green:0.99,blue:0.93,opacity:night),Color(red:0.93,green:0.91,blue:0.80,opacity:night)]),center:CGPoint(x:x-r*0.2,y:y-r*0.2),startRadius:0,endRadius:r*1.2))
        g.drawLayer{seas in
            seas.clip(to:shape)
            for (dx,dy,s) in [(-0.32,-0.22,0.30),(0.18,-0.36,0.20),(0.30,0.12,0.26),(-0.12,0.34,0.24),(-0.46,0.20,0.15)] {
                let q=r*s
                seas.fill(Path(ellipseIn:CGRect(x:x+dx*r-q,y:y+dy*r-q,width:2*q,height:2*q)),with:.color(Color(red:0.62,green:0.62,blue:0.60,opacity:0.22*night)))
            }
        }
    }
    private func clouds(_ g:inout GraphicsContext,_ w:Double,_ line:Double,_ l:HomeLight,_ time:Double,_ round:Double,_ across:(Double)->Double) {
        let count=Int(5+24*weather.cover)
        guard weather.cover>0.02 else{return}
        let bright=min(1,max(0.10,(l.mid.x+l.mid.y+l.mid.z)/2.35))
        let top=(l.edge*0.35+Tint(repeating:0.70*bright))*(1-0.22*weather.cover),foot=(l.mid*0.84+Tint(repeating:0.15*bright))*(1-0.20*weather.cover)
        for i in 0..<count {
            let speed=0.0006+0.0009*TetShow.noise(i,51)
            let u=(TetShow.noise(i,52)+(still ? 0:time*speed)).truncatingRemainder(dividingBy:1)
            let x=across(u),y=line*(0.10+0.66*TetShow.noise(i,53)),wide=w*(0.26+0.34*TetShow.noise(i,54))*(0.8+0.6*weather.cover)
            guard x > -wide,x<w+wide else{continue}
            let alpha=(0.34+0.40*weather.cover)*(0.6+0.4*TetShow.noise(i,55))
            for j in 0..<9 {
                let k=Double(j)/8,arch=sin(Double.pi*(0.10+0.80*k))
                let r=wide*(0.10+0.17*arch*(0.75+0.5*TetShow.noise(i*9+j,56)))
                let cx=x+(k-0.5)*wide*1.25,cy=y-r*0.34*arch
                g.fill(Path(ellipseIn:CGRect(x:cx-r,y:cy-r*0.72,width:2*r,height:1.44*r)),
                       with:.radialGradient(Gradient(colors:[colour(top,alpha),colour(foot,alpha*0.5),colour(foot,0)]),center:CGPoint(x:cx,y:cy-r*0.25),startRadius:0,endRadius:r))
            }
        }
    }
    private func hills(_ g:inout GraphicsContext,_ w:Double,_ h:Double,_ line:Double,_ l:HomeLight,_ shift:Double,_ round:Double) {
        let near=l.field,fog=0.55*weather.fog+0.25*weather.rain
        for (k,layer) in [(0.115,1.3,0.74),(0.078,3.9,0.54),(0.040,6.2,0.30)].enumerated() {
            var p=Path()
            p.move(to:CGPoint(x:0,y:line+4))
            for i in 0...80 {
                let x=w*Double(i)/80,u=(x-shift*(0.55+0.15*Double(k)))/round
                p.addLine(to:CGPoint(x:x,y:line-w*2.1*layer.0*ridge(u,layer.1,k==0 ? 1.4:0.8)))
            }
            p.addLine(to:CGPoint(x:w,y:line+4))
            p.closeSubpath()
            let haze=min(0.96,layer.2+fog*0.5)
            let tone=near*Tint(0.62,0.74,0.86)
            g.fill(p,with:.linearGradient(Gradient(colors:[colour(tone+(l.edge-tone)*haze),colour(tone+(l.edge-tone)*min(1,haze+0.14))]),startPoint:CGPoint(x:0,y:line-w*0.26),endPoint:CGPoint(x:0,y:line)))
        }
        let ground=Gradient(stops:[.init(color:colour(near+(l.edge-near)*(0.42+0.4*fog)),location:0),.init(color:colour(near),location:0.10),.init(color:colour(near),location:1)])
        g.fill(Path(CGRect(x:0,y:line,width:w,height:max(1,h-line))),with:.linearGradient(ground,startPoint:CGPoint(x:0,y:line),endPoint:CGPoint(x:0,y:h)))
        // Low banks between the fields.
        for i in 1..<7 {
            let y=line+pow(Double(i)/7,2.1)*w*0.30
            var p=Path()
            p.move(to:CGPoint(x:0,y:y+2*sin(Double(i))))
            p.addQuadCurve(to:CGPoint(x:w,y:y+3*cos(Double(i)*2)),control:CGPoint(x:w*0.5,y:y+5*sin(Double(i)*3)))
            g.stroke(p,with:.color(colour(near*0.82,0.35)),lineWidth:0.8+0.35*Double(i))
        }
    }
    private func fire(_ g:inout GraphicsContext,_ w:Double,_ after:Double) {
        let k=w/1080,bursts=HomeFire.bursts(after)
        g.blendMode = .plusLighter
        for b in bursts {
            let u=after-b.time
            guard u>=0,u<1.4 else{continue}
            let t=TetShow.tones[b.tone],r=b.reach*1.5*k,c=CGPoint(x:b.x*k,y:b.y*k+34)
            g.fill(Path(ellipseIn:CGRect(x:c.x-r,y:c.y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[Color(red:t.0,green:t.1,blue:t.2,opacity:0.55*exp(-3*u)),.clear]),center:c,startRadius:0,endRadius:r))
        }
        for s in TetShow.sparks(bursts,after) {
            let peak=max(s.r,max(s.g,s.b))
            guard peak>0.03 else{continue}
            let alpha=min(1,peak)
            var p=Path()
            p.move(to:CGPoint(x:(s.x-s.dx)*k,y:(s.y-s.dy)*k+34))
            p.addLine(to:CGPoint(x:(s.x+s.dx)*k,y:(s.y+s.dy)*k+34))
            g.stroke(p,with:.color(Color(red:sqrt(s.r/peak),green:sqrt(s.g/peak),blue:sqrt(s.b/peak),opacity:alpha)),style:StrokeStyle(lineWidth:max(0.8,s.wide*k*0.62),lineCap:.round))
        }
        g.blendMode = .normal
    }
    var body:some View {
        let busy=moment.newYear > -4 && moment.newYear<HomeMoment.showLength+4
        TimelineView(.animation(minimumInterval:busy ? 1/30:1/12,paused:still || !active)){now in
            Canvas(opaque:true,rendersAsynchronously:false){g,size in
                paint(&g,size,now.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:86_400),festival(now.date))
            }
        }.accessibilityHidden(true)
    }
}

/// What falls in front of the house: rain, fog, lightning and the petals of Tết.
struct HomeAir:View {
    @EffectOn(.air) private var lively
    let moment:HomeMoment
    let weather:HomeWeather
    let still:Bool
    let active:Bool
    private var petals:Bool {moment.bloom>0.45 && weather.rain==0}
    private func rain(_ g:inout GraphicsContext,_ size:CGSize,_ t:Double) {
        let n=Int(260*weather.rain),w=Double(size.width),h=Double(size.height)
        for layer in 0..<3 {
            var p=Path()
            let near=Double(layer)/2,long=16+26*near,speed=1.0+0.55*near
            for i in 0..<n/3 {
                let k=i*3+layer
                let fall=t*speed*(0.9+0.2*TetShow.noise(k,61))+TetShow.noise(k,62)
                let y=(fall-floor(fall))*(h+90)-60,lane=TetShow.noise(k,63+Int(floor(fall))%7)
                let x=lane*(w+60)-y*0.055
                p.move(to:CGPoint(x:x,y:y))
                p.addLine(to:CGPoint(x:x-long*0.055,y:y+long))
            }
            g.stroke(p,with:.color(Color(red:0.84,green:0.90,blue:0.98,opacity:0.16+0.17*near)),style:StrokeStyle(lineWidth:0.7+0.8*near,lineCap:.round))
        }
    }
    private func snow(_ g:inout GraphicsContext,_ size:CGSize,_ t:Double) {
        for i in 0..<Int(130*weather.snow) {
            let fall=t*(0.07+0.07*TetShow.noise(i,71))+TetShow.noise(i,72)
            let y=(fall-floor(fall))*(size.height+20)-10,x=TetShow.noise(i,73)*size.width+14*sin(t*0.8+Double(i)),r=1+2*TetShow.noise(i,74)
            g.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r)),with:.color(.white.opacity(0.75)))
        }
    }
    private func fall(_ g:inout GraphicsContext,_ size:CGSize,_ t:Double) {
        let show=TetShow(photos:0),k=size.width/1080
        for i in 0..<13 {
            let p=show.petal(i,t*0.75)
            guard p.alpha>0.02 else{continue}
            let r=p.size*k*0.42,flat=max(0.25,abs(cos(p.tip)))
            g.drawLayer{q in
                q.translateBy(x:p.x*k,y:p.y/1920*size.height)
                q.rotate(by:.radians(p.turn))
                q.scaleBy(x:1,y:flat)
                var leaf=Path()
                leaf.move(to:CGPoint(x:-r,y:0))
                leaf.addQuadCurve(to:CGPoint(x:r,y:0),control:CGPoint(x:0,y:-r*1.35))
                leaf.addQuadCurve(to:CGPoint(x:-r,y:0),control:CGPoint(x:0,y:r*1.35))
                q.fill(leaf,with:.linearGradient(Gradient(colors:i%3==0 ? [Color(red:1,green:0.86,blue:0.36),Color(red:0.98,green:0.72,blue:0.16)]:[Color(red:1,green:0.80,blue:0.87),Color(red:0.94,green:0.52,blue:0.66)]),startPoint:CGPoint(x:-r,y:0),endPoint:CGPoint(x:r,y:0)))
            }
        }
    }
    private func bolt(_ t:Double)->Double {
        let n=Int(t/7),at=Double(n)*7+5*TetShow.noise(n%997,81),u=t-at
        guard TetShow.noise(n%997,82)>0.35,u>=0,u<0.6 else{return 0}
        return exp(-9*u)+(u>0.16 ? 0.7*exp(-11*(u-0.16)):0)
    }
    var body:some View {
        ZStack {
            if weather.fog>0 || weather.rain>0.6 {
                LinearGradient(stops:[.init(color:.white.opacity(0),location:0.20),.init(color:Color(red:0.86,green:0.89,blue:0.91).opacity(0.40*weather.fog+0.12*weather.rain),location:0.46),.init(color:.white.opacity(0.06*weather.fog),location:1)],startPoint:.top,endPoint:.bottom)
            }
            if (weather.rain>0 || weather.snow>0 || petals) && !still && lively {
                TimelineView(.animation(minimumInterval:1/20,paused:!active)){now in
                    Canvas{g,size in
                        let t=now.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:86_400)
                        if weather.rain>0 {rain(&g,size,t)}
                        if weather.snow>0 {snow(&g,size,t)}
                        if petals {fall(&g,size,t)}
                        if weather.storm {
                            let b=bolt(t)
                            if b>0.01 {g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(red:0.86,green:0.90,blue:1,opacity:0.34*b)))}
                        }
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
