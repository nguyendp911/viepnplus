import SwiftUI

private func area(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {CGRect(x:x,y:y,width:w,height:h)}
private func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y)}

/// The first eleven 3D calendars. CraftShelves.swift has the others. Each one fills the rectangle it is given, whatever the size.
extension CraftPen {
    // One type each: the compiler gets lost among the many forms of these.
    func wsin(_ x:CGFloat)->CGFloat {CGFloat(sin(Double(x)))}
    func wcos(_ x:CGFloat)->CGFloat {CGFloat(cos(Double(x)))}
    func rad(_ x:CGFloat)->CGFloat {x*CGFloat.pi/180}
    func form(_ k:CraftForm,_ f:CraftFacts,_ b:CGRect) {
        switch k {
        case .plain:plain(f,b)
        case .cubes:cubes(f,b)
        case .stairs:stairs(f,b)
        case .dial:dial(f,b)
        case .flip:flip(f,b)
        case .keys:keys(f,b)
        case .sign:sign(f,b)
        case .count:count(f,b)
        case .year:year(f,b)
        case .hours:hours(f,b)
        case .bloc:bloc(f,b)
        case .moon:globeStand(f,b)
        case .road:road(f,b)
        case .book:book(f,b)
        case .terms:terms(f,b)
        case .shelf:shelf(f,b)
        }
    }
    /// The board that blocks stand on.
    var board:[Tone] {
        if s.glass || !s.mix.isEmpty || mono {return s.face}
        return [s.face[1].mix(s.face[2],0.45),s.face[2],s.face[2].mix(.black,0.2)]
    }

    // MARK: month, every day a block
    private func plain(_ f:CraftFacts,_ b:CGRect) {
        let today=f.blanks+f.d-1,rows=(f.blanks+f.count+6)/7,small=b.width<200
        // A small widget has room for three weeks, with this one in the middle where it can be.
        let n=small ? 3:rows,skip=small ? max(0,min(rows-3,today/7-1)):0
        let degrees:CGFloat=small ? 32:b.width/b.height<1.35 ? 30:23
        let cs=wcos(rad(degrees)),sn=wsin(rad(degrees))
        let low:CGFloat=small ? 0.62:0.4,tall:CGFloat=low+(small ? 0.22:0.28),base:CGFloat=0.24
        let r=CGFloat(n),wide:CGFloat=(7.3+r)*cs,high:CGFloat=(7.2+r)*sn+base+low+0.1
        let k=min(b.width/wide,b.height/high)
        let i=Iso(b.midX-(7-r)/2*cs*k,b.maxY-((7.1+r)*sn+base)*k,k,degrees)
        block(i,-0.16,-0.16,-base,7.22,r+0.22,base,board,shade:0.3,r:0.14,lip:0.06)
        for v in 0..<n {
            for c in 0..<7 {
                let q=(v+skip)*7+c,d=q-f.blanks+1
                guard d>=1,d<=f.count else{continue}
                let on=d==f.d,h=on ? tall:low,x=CGFloat(c),y=CGFloat(v)
                block(i,x,y,0,0.9,0.9,h,on ? s.accent:s.tile(c+v),shade:on ? 0.28:0)
                let tone=on ? s.accentInk:c==6 ? s.red:d<f.d ? s.ink.fade(0.72):s.ink
                with(i.top(x+0.45,y+0.45,h)) {$0.text(String(d),0,0,k*(on ? 0.6:0.5),on ? .heavy:.bold,tone)}
            }
        }
    }

    // MARK: two cubes over the month
    private func cubes(_ f:CraftFacts,_ b:CGRect) {
        let degrees:CGFloat=22,cs=wcos(rad(degrees)),sn=wsin(rad(degrees))
        let a:CGFloat=1.5,d:CGFloat=1.2,w:CGFloat=2*a+0.06,foot:CGFloat=0.52
        let k=min(b.width/((w+d+0.5)*cs),b.height/((w+d+0.4)*sn+a+0.98))
        let i=Iso(b.midX-(w-d)/2*cs*k,b.maxY-((w+d+0.4)*sn+0.16)*k,k,degrees)
        block(i,-0.2,-0.16,-0.16,w+0.4,d+0.36,0.16,s.face,shade:0.3,r:0.08,lip:0.12)
        block(i,0,0,0,w,d,foot,s.tile(2),shade:0.16)
        if k*0.29>5.4 {with(i.left(w/2,d,foot/2)) {$0.text("THÁNG \(f.m)",0,0,k*0.29,.heavy,s.side)}}
        let digits=[f.d/10,f.d%10].map(String.init)
        for c in 0..<2 {
            let x=CGFloat(c)*(a+0.06)
            block(i,x,0,foot,a,d,a,c==1 ? s.accent:s.tile(1),shade:0)
            with(i.left(x+a/2,d,foot+a/2)) {$0.text(digits[c],0,0,k*1.2,.heavy,c==1 ? s.accentInk:s.side)}
        }
        with(i.top(a/2,d/2,foot+a)) {$0.text(CraftFacts.short[f.week],0,0,k*0.5,.bold,s.ink)}
        with(i.top(a*1.5+0.06,d/2,foot+a)) {$0.text(f.lunarShort,0,0,k*0.42,.bold,s.accentInk,fit:k*1.3)}
    }

    // MARK: the week climbs to today
    private func stairs(_ f:CraftFacts,_ b:CGRect) {
        let wide=b.width/b.height>1.5
        let degrees:CGFloat=wide ? 13:17,cs=wcos(rad(degrees)),sn=wsin(rad(degrees))
        let d:CGFloat=1,top:CGFloat=wide ? 2.35:3.1,low:CGFloat=wide ? 1.18:1.35
        let k=min(b.width/((7.25+d)*cs),b.height/((7.2+d)*sn+top*0.8+0.2))
        let i=Iso(b.midX-(7-d)/2*cs*k,b.maxY-((7.24+d)*sn+0.2)*k,k,degrees)
        block(i,-0.16,-0.12,-0.2,7.24,d+0.28,0.2,s.face,shade:0.3,r:0.1,lip:0.12)
        let row=f.row
        for c in 0..<7 {
            let on=c==f.week,x=CGFloat(c)
            let away=CGFloat(abs(c-f.week)),step:CGFloat=max(0,0.5-away*0.12),h:CGFloat=on ? top:low+step
            block(i,x,0,0,0.92,d,h,on ? s.accent:s.tile(c),shade:0)
            let tone=on ? s.accentInk:c==6 && !s.glass ? s.red:s.side
            with(i.left(x+0.46,d,h-0.46)) {$0.text(String(row[c].day),0,0,k*(on ? 0.66:0.54),.heavy,tone)}
            with(i.left(x+0.46,d,h-0.95)) {$0.text(CraftFacts.short[c],0,0,k*0.3,.bold,on ? s.accentInk:s.side.fade(0.8))}
            if on {with(i.left(x+0.46,d,h-1.42)) {$0.text(f.lunarShort,0,0,k*0.27,.bold,s.accentInk.fade(0.88),fit:k*0.82)}}
        }
    }

    // MARK: thirty beads around the moon
    private func dial(_ f:CraftFacts,_ b:CGRect) {
        let r=min(b.width,b.height)/2-3,x=b.midX,y=b.midY-2,d=r*0.07
        soft(disc(x,y,r),0.32,r*0.09,r*0.1)
        plate(x,y,r,s.face,d)
        let q=r*0.64
        if s.glass {
            fill(disc(x,y,q),Tone(0,mono ? 0:0.15))
            fill(disc(x,y,q),Tone(0xFFFFFF,0.12))
        } else {
            fill(disc(x,y,q),blend([s.face[2].mix(.black,0.22),s.face[1]],pt(x,y-q),pt(x,y+q)))
            fill(oval(x-q,y-q+d*0.55,2*q,2*q-d*0.55),blend([s.face[1].mix(s.face[0],0.55),s.face[0]],pt(x,y-q),pt(x,y+q)))
        }
        let days=f.day.monthDays
        let gone=[Tone(0x8C7BEA),Tone(0x5B45C9)],ahead=[Tone(0xFFFFFF,0.69),Tone(0xFFFFFF,0.31)]
        for n in 1...days {
            let t=rad(CGFloat(n-1)*360/CGFloat(days)-90),on=n==f.ld
            let z=r*(on ? 0.105:n==1 || n==15 ? 0.066:0.05)
            let p=pt(x+wcos(t)*r*0.82,y+wsin(t)*r*0.82)
            if !mono {fill(disc(p.x,p.y+z*0.34,z),Tone(0,0.25))}
            let dark:[Tone]
            if on {dark=s.accent}
            else if n<f.ld {dark=s.glass && !mono ? gone:[s.trim,s.trim.mix(.black,0.25)]}
            else {dark=s.glass ? ahead:[s.face[1],s.face[2]]}
            let lit=s.glass && !on ? dark[0]:dark[0].mix(.white,0.5)
            fill(disc(p.x,p.y,z),ball([lit,dark[1]],pt(p.x-z*0.35,p.y-z*0.4),z*1.5))
        }
        moon(f,x,y-r*0.32,r*0.17)
        text(String(f.ld),x,y+r*0.1,r*0.52,.heavy,s.ink)
        text("THÁNG "+f.lunarMonth,x,y+r*0.43,r*0.115,.bold,s.ink.fade(0.82),fit:r*0.95)
    }
    func moon(_ f:CraftFacts,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        let box=area(x-r,y-r,2*r,2*r)
        let night=s.glass ? Tone(0x3B2F86,0.7):s.face[2].mix(.black,0.25)
        fill(Path(ellipseIn:box),mono ? Tone(0xFFFFFF,0.25):night)
        let lit:[Tone]=mono ? [.white,.white]:[Tone(0xFFFBEA),Tone(0xE9CF8E)]
        fill(MoonShape(phase:f.day.phase).path(in:box),ball(lit,pt(x-r*0.3,y-r*0.3),r*1.4))
    }

    // MARK: station board
    private func flip(_ f:CraftFacts,_ b:CGRect) {
        let ratio=b.width/b.height,g=b.width*0.035
        if b.width>200 && ratio<1.6 {
            let w=(b.width-g)/2,h=(b.height-g)/2
            let all=[(f.d,"NGÀY"),(f.m,"THÁNG"),(f.ld,"NGÀY ÂM"),(f.lm,"THÁNG ÂM")]
            for (j,t) in all.enumerated() {
                leaf(area(b.minX+CGFloat(j%2)*(w+g),b.minY+CGFloat(j/2)*(h+g),w,h),t.0,t.1,j)
            }
        } else if b.width>200 {
            let w=(b.width-2*g)/3
            for (j,t) in [(f.d,"NGÀY"),(f.m,"THÁNG"),(f.ld,"ÂM LỊCH")].enumerated() {
                leaf(area(b.minX+CGFloat(j)*(w+g),b.minY,w,b.height),t.0,t.1,j)
            }
        } else {
            leaf(b,f.d,f.weekday.uppercased(),0)
        }
    }
    private func leaf(_ b:CGRect,_ n:Int,_ name:String,_ j:Int) {
        let d=b.height*0.045,h=b.height-d,r=min(b.width,b.height)*0.13,mid=b.minY+h/2
        let ink=j==0 ? s.accentInk:s.ink,face=j==0 ? s.accent:s.tile(j)
        slab(b.minX,b.minY,b.width,h,r,face,d)
        if !mono {
            inside(rr(b.minX,b.minY,b.width,h,r)) {p in
                p.fill(p.rr(b.minX,mid,b.width,h/2,0),p.blend([Tone(0,0.19),Tone(0,0.03)],pt(0,mid),pt(0,b.minY+h)))
                p.fill(p.rr(b.minX,b.minY,b.width,h/2,0),p.blend([Tone(0xFFFFFF,0.15),Tone(0xFFFFFF,0)],pt(0,b.minY),pt(0,mid)))
            }
        }
        text(String(format:"%02d",n),b.midX,mid,min(h*0.66,b.width*0.7),.heavy,ink,fit:b.width*0.84)
        let gap=rr(b.minX,mid-b.height*0.008,b.width,b.height*0.016,0)
        if mono {clear(gap)}
        else {
            fill(gap,Tone(0,0.35))
            fill(rr(b.minX,mid+b.height*0.008,b.width,b.height*0.006,0),Tone(0xFFFFFF,0.25))
            for x in [b.minX+b.width*0.035,b.minX+b.width*0.965] {
                let w=b.width*0.036
                fill(rr(x-w/2,mid-b.height*0.055,w,b.height*0.11,2),
                     blend([s.trim.mix(.white,0.5),s.trim,s.trim.mix(.black,0.4)],pt(x-w/2,0),pt(x+w/2,0)))
            }
        }
        text(name,b.midX,b.minY+h*0.895,min(b.height*0.08,b.width*0.12),.bold,ink.fade(ink.cut ? 1:0.86),fit:b.width*0.86)
    }

    // MARK: month as a keyboard
    private func keys(_ f:CraftFacts,_ b:CGRect) {
        let rows=(f.blanks+f.count+6)/7,g=b.width*0.014
        let w=(b.width-g*6)/7,head=b.height*0.085
        let h=(b.height-head-g*CGFloat(rows-1)-2)/CGFloat(rows),d=min(3.4,h*0.1)
        for (c,t) in CraftFacts.short.enumerated() {
            text(t,b.minX+CGFloat(c)*(w+g)+w/2,b.minY+head*0.42,min(head*0.62,w*0.34),.bold,s.on.fade(0.82))
        }
        for n in 1...f.count {
            let q=f.blanks+n-1,c=q%7,v=q/7,on=n==f.d
            let x=b.minX+CGFloat(c)*(w+g),y=b.minY+head+CGFloat(v)*(h+g),face=h-d
            slab(x,y,w,face,min(w,h)*0.24,on ? s.accent:s.tile(c+v),d,shade:on ? 0.3:0.16)
            let ink=on ? s.accentInk:s.ink
            text(String(n),x+w/2,y+face*(h>24 ? 0.4:0.5),min(w*0.46,h*0.5),.heavy,on ? ink:c==6 ? s.red:ink)
            if h>24 {text(String(f.lunar[n-1]),x+w/2,y+face*0.77,min(w*0.24,h*0.24),.semibold,ink.cut ? ink:ink.fade(0.72))}
        }
    }

    // MARK: animal of the day on a turned stand
    private func stand(_ b:CGRect)->(r:CGFloat,base:CGFloat,h:CGFloat) {
        let r=min(b.width*0.42,b.height*0.4)
        return (r,b.maxY-r*0.3-2,b.height*0.2)
    }
    func drum(_ x:CGFloat,_ r:CGFloat,_ y:CGFloat,_ h:CGFloat,_ t:[Tone]) {
        let e=r*0.3,glass=t[0].a<1
        var p=[pt(x-r,y-h)]
        for j in 0...24 {
            let a=CGFloat.pi*(1-CGFloat(j)/24)
            p.append(pt(x+wcos(a)*r,y+wsin(a)*e))
        }
        p.append(pt(x+r,y-h))
        let wall:[Tone]=glass ? [t[1],t[0],t[1]]:[t[2].mix(.black,0.12),t[1],t[0].mix(.white,0.2),t[1],t[2].mix(.black,0.2)]
        fill(poly(p),blend(wall,pt(x-r,0),pt(x+r,0)))
        let top=oval(x-r,y-h-e,2*r,2*e)
        if glass {fill(top,t[0])}
        else {fill(top,blend([t[0].mix(.white,0.4),t[0],t[1]],pt(x-r*0.5,y-h-e),pt(x+r*0.4,y-h+e)))}
        if !mono {line(oval(x-r+0.5,y-h-e+0.5,2*r-1,2*e-1),s.line ?? Tone(0xFFFFFF,0.56),0.9)}
    }
    private func sign(_ f:CraftFacts,_ b:CGRect) {
        let x=b.midX,q=stand(b)
        soft(oval(x-q.r*1.12,q.base-q.r*0.18,q.r*2.24,q.r*0.66),0.35,q.r*0.09,q.r*0.06)
        drum(x,q.r*1.08,q.base,q.h*0.26,s.face)
        drum(x,q.r*0.94,q.base-q.h*0.26,q.h,s.accent)
        let y=q.base-q.h*0.62+q.r*0.2425
        text(animals[f.day.branch].uppercased()+"  "+f.lunarShort,x,y,q.h*0.46,.heavy,s.accentInk,fit:q.r*1.5)
    }

    // MARK: countdown
    private func count(_ f:CraftFacts,_ b:CGRect) {
        let wide=b.width/b.height>1.35,n=f.tiles
        let h:CGFloat=wide ? b.height*0.6:b.height*0.5,d:CGFloat=h*0.07
        let room:CGFloat=wide ? b.width*0.5:b.width*0.96,many=CGFloat(n.count)
        // Three digits still have to leave room for the picture.
        let one=n.count==1 && n[0].count>1
        let share:CGFloat=room/(many+(many-1)*0.09)
        let w:CGFloat=one ? min(room,h*2.1):min(h*0.74,share),g:CGFloat=w*0.09
        let all:CGFloat=many*w+(many-1)*g
        let x0:CGFloat=wide ? b.minX+b.width*0.03:b.midX-all/2
        let y:CGFloat=b.minY+(wide ? b.height*0.12:b.height*0.39)
        for (j,t) in n.enumerated() {
            let x=x0+CGFloat(j)*(w+g),last=j==n.count-1
            slab(x,y,w,h-d,min(w,h)*0.18,last ? s.accent:s.tile(1),d)
            text(t,x+w/2,y+(h-d)/2,h*(one ? 0.36:0.7),.heavy,last ? s.accentInk:s.ink,fit:w*0.86)
        }
        if wide {text(f.caption,x0,b.minY+b.height*0.88,b.height*0.1,.bold,s.on,0,fit:b.width*0.6)}
        else {text(f.caption,b.midX,b.minY+b.height*0.955,b.height*0.088,.bold,s.on,fit:b.width*0.98)}
    }

    // MARK: twelve months fill up
    private func year(_ f:CraftFacts,_ b:CGRect) {
        let wide=b.width/b.height>1.35,cols=wide ? 6:4,rows=12/cols
        let degrees:CGFloat=wide ? 22:28,cs=wcos(rad(degrees)),sn=wsin(rad(degrees)),high:CGFloat=0.88
        let sum=CGFloat(cols+rows),k=min(b.width/(sum*cs),b.height/(sum*sn+high+0.24))
        let half=CGFloat(cols-rows)/2,i=Iso(b.midX-half*cs*k,b.maxY-(sum*sn+0.24)*k,k,degrees)
        block(i,-0.12,-0.12,-0.2,CGFloat(cols)+0.16,CGFloat(rows)+0.16,0.2,board,shade:0.28,r:0.1,lip:0.06)
        for v in 0..<rows {
            for c in 0..<cols {
                let m=v*cols+c+1,on=m==f.m,x=CGFloat(c),y=CGFloat(v)
                let h:CGFloat=on ? high:m<f.m ? 0.6:0.16
                block(i,x,y,0,0.9,0.9,h,on ? s.accent:s.tile(c+v),shade:0)
                with(i.top(x+0.45,y+0.45,h)) {$0.text(String(m),0,0,k*0.42,.heavy,on ? s.accentInk:m<f.m ? s.ink:s.ink.fade(0.7))}
            }
        }
    }

    // MARK: twelve periods of the day
    private func hours(_ f:CraftFacts,_ b:CGRect) {
        let r=min(b.width,b.height)/2-3,x=b.midX,y=b.midY-2,d=r*0.075,now=f.period
        soft(disc(x,y,r*0.95),0.3,r*0.08,r*0.1)
        func piece(_ i:Int,_ inner:CGFloat,_ outer:CGFloat,_ dy:CGFloat)->Path {
            let a=Angle.degrees(Double(i*30)-103),z=Angle.degrees(Double(i*30)-77),o=pt(x,y+dy)
            var p=Path()
            p.addArc(center:o,radius:outer,startAngle:a,endAngle:z,clockwise:false)
            p.addArc(center:o,radius:inner,startAngle:z,endAngle:a,clockwise:true)
            p.closeSubpath()
            return p
        }
        let good=Set(f.day.hours)
        for i in 0..<12 {
            let lucky=good.contains(i),t=lucky ? s.accent:s.face,lift=i==now ? d*0.9:0
            let outer=r*(i==now ? 1.02:0.96),inner=r*0.56,top=piece(i,inner,outer,-lift)
            if t[0].a==1 && !mono {
                for q in stride(from:d,to:0,by:-1) {fill(piece(i,inner,outer,q-lift),t[2])}
            }
            if t[0].a<1 {fill(top,t[0])}
            else {fill(top,blend([t[0].mix(.white,0.25),t[0],t[1]],pt(x-r*0.5,y-r),pt(x+r*0.5,y+r)))}
            if !mono {line(top,s.line ?? Tone(0xFFFFFF,0.4),0.7)}
            let a=rad(CGFloat(i)*30-90)
            text(animals[i],x+wcos(a)*r*0.77,y+wsin(a)*r*0.77-lift,r*0.135,.heavy,lucky ? s.accentInk:s.ink.fade(0.75))
        }
        plate(x,y,r*0.47,s.face,d*0.5)
        let clock=now>=0
        text(clock ? animals[now]:String(f.d),x,y-r*0.09,r*(clock ? 0.33:0.42),.heavy,s.ink)
        text(clock ? CraftFacts.span(now):"\(good.count) giờ tốt",x,y+r*0.2,r*0.125,.bold,s.ink.fade(0.82),fit:r*0.82)
    }

    // MARK: tear-off pad on its foot
    private func bloc(_ f:CraftFacts,_ b:CGRect) {
        let degrees:CGFloat=11,cs=wcos(rad(degrees)),sn=wsin(rad(degrees))
        let w:CGFloat=1,d:CGFloat=0.3,h:CGFloat=1.12
        let k=min(b.width/((w+d+0.24)*cs),b.height/((w+d+0.24)*sn+h+0.2))
        let i=Iso(b.midX-(w-d)/2*cs*k,b.maxY-((w+d+0.22)*sn+0.12)*k,k,degrees)
        block(i,-0.1,-0.08,-0.12,w+0.2,d+0.2,0.12,s.glass ? s.face:s.accent,shade:0.34,r:0.05)
        block(i,0,0,0,w,d,h,s.face,shade:0.12,r:0.05)
        if !mono {
            for j in 1..<8 {
                let y=d*CGFloat(j)/8
                line(poly([i.at(w-0.02,y,0.03),i.at(w-0.02,y,h-0.03)],closed:false),s.glass ? Tone(0xFFFFFF,0.25):Tone(0,0.14),0.6)
            }
        }
        with(i.left(0,d,h)) {p in
            p.fill(p.rr(0.035*k,0.035*k,(w-0.07)*k,0.2*k,0.03*k),s.accent[1])
            p.text(f.weekday.uppercased(),k*0.5,0.135*k,0.094*k,.heavy,s.accentInk,fit:0.84*k)
            p.text(String(f.d),k*0.5,0.56*k,0.6*k,.heavy,s.letters == .sans ? s.red:s.side)
            p.fill(p.rr(0.14*k,0.86*k,(w-0.28)*k,0.008*k,0),s.trim)
            p.text("Tháng \(f.m) · \(String(f.y))",k*0.5,0.94*k,0.082*k,.bold,s.side,fit:0.86*k)
            p.text("Âm \(f.lunarShort) · \(f.day.name)",k*0.5,1.04*k,0.072*k,.semibold,s.side.fade(0.84),fit:0.9*k)
        }
        for a in [0.27,0.73] as [CGFloat] {
            let o=i.at(a,d*0.5,h),ring=Path(ellipseIn:area(-0.03*k,-0.075*k,0.06*k,0.15*k))
                .applying(CGAffineTransform(translationX:o.x,y:o.y).rotated(by:0.2))
            line(ring,blend([s.trim.mix(.white,0.6),s.trim.mix(.black,0.25)],pt(o.x-0.03*k,0),pt(o.x+0.03*k,0)),0.022*k)
        }
    }

    /// Pictures are laid over or under the drawing, so that tinted home screens can keep their colours.
    static func picture(_ k:CraftForm,_ f:CraftFacts,_ b:CGRect)->(name:String,frame:CGRect,behind:Bool)? {
        switch k {
        case .sign:
            let side=min(b.height*0.66,b.width*0.78),r=min(b.width*0.42,b.height*0.4)
            let floor=b.maxY-r*0.3-2-b.height*0.252
            return (f.day.sign,area(b.midX-side/2,floor-side*0.93,side,side),false)
        case .count:
            let wide=b.width/b.height>1.35,side:CGFloat=wide ? min(b.height*0.92,b.width*0.46):b.height*0.56
            let x:CGFloat=wide ? b.maxX-side*1.03:b.midX-side/2
            let y:CGFloat=wide ? b.minY+max(b.height*0.04,b.height*0.42-side/2):b.minY-b.height*0.03
            return (f.event=="Tết" ? "DeskTet":Reminder(start:0,title:f.event).art,area(x,y,side,side),true)
        case .road:
            let plan=roadPlan(b),at=CraftFacts.step(f.d)
            let p=plan.i.at(CGFloat(at.across)+0.46,CGFloat(at.down)+0.46,plan.high),side=plan.i.k*(b.width<200 ? 2.9:2.5)
            return (f.day.sign,area(p.x-side/2,p.y-side*0.9,side,side),false)
        case .shelf:
            return (f.bloom,shelfPicture(b),false)
        default:return nil
        }
    }
}

enum CraftSize {
    case small,medium,large,panel
    /// Every size is drawn in these points, then scaled to the space there is.
    var box:CGSize {
        switch self {
        case .small:return CGSize(width:158,height:158)
        case .medium:return CGSize(width:338,height:158)
        case .large:return CGSize(width:338,height:354)
        case .panel:return CGSize(width:386,height:390)
        }
    }
    func frame(_ k:CraftForm)->CGRect {
        switch self {
        case .small:
            switch k {
            case .plain:return area(7,22,144,116)
            case .stairs:return area(7,20,144,124)
            case .year:return area(7,22,144,114)
            case .keys:return area(10,27,138,121)
            case .flip:return area(17,14,124,112)
            case .cubes,.bloc:return area(12,10,134,138)
            case .count:return area(10,12,138,132)
            case .road:return area(5,20,148,126)
            case .book:return area(9,14,140,130)
            case .shelf:return area(13,14,132,130)
            default:return area(9,9,140,140)
            }
        case .medium:
            switch k {
            case .plain,.stairs,.year:return area(118,10,212,138)
            case .keys:return area(112,11,214,136)
            case .flip:return area(16,16,306,102)
            case .count:return area(14,12,310,134)
            case .road,.book,.shelf:return area(118,12,206,134)
            default:return area(172,9,158,140)
            }
        case .large,.panel:
            if k == .keys {return area(16,62,box.width-32,box.height-76)}
            let side:CGFloat=k == .flip ? 18:14
            return area(side,66,box.width-2*side,box.height-130)
        }
    }
}
extension CraftPen {
    /// A shape with the words around it.
    func sheet(_ k:CraftForm,_ f:CraftFacts,_ size:CraftSize) {
        let b=size.frame(k),quiet=s.on.fade(0.84)
        form(k,f,b)
        switch size {
        case .small:
            switch k {
            case .keys:
                text("Tháng \(f.m)",12,17,13,.heavy,s.on,0)
                text("Âm "+f.lunarShort,146,17,10,.semibold,quiet,1)
            case .plain,.stairs:
                text(f.weekday,13,18,14,.heavy,s.on,0)
                text("Âm "+f.lunarShort,146,k == .stairs ? 18:145,10.5,.bold,quiet,1)
            case .year:
                text(String(f.y),13,18,17,.heavy,s.on,0)
                text("Ngày \(f.elapsed)",146,145,10.5,.bold,quiet,1)
            case .flip:text("Âm \(f.lunarShort) · \(f.day.name)",79,143,11.5,.bold,s.on,fit:136)
            case .road:
                text("\(f.d) tháng \(f.m)",13,18,13.5,.heavy,s.on,0)
                text("Âm "+f.lunarShort,146,146,10.5,.bold,quiet,1)
            default:break
            }
        case .medium:
            switch k {
            case .keys:
                text("Tháng \(f.m)",16,34,21,.heavy,s.on,0,fit:90)
                text(String(f.y),16,54,13,.bold,quiet,0)
                text(f.weekday,16,108,13,.heavy,s.on,0)
                text("Âm "+f.lunarShort,16,126,12,.semibold,quiet,0)
                text(f.day.name,16,142,12,.semibold,quiet,0,fit:90)
            case .flip:text("\(f.weekday) · \(f.day.name) · \(tet(f))",169,139,12.5,.bold,s.on,fit:300)
            case .count:break
            default:
                let wide=[.plain,.stairs,.year,.road,.book,.shelf].contains(k)
                text(f.weekday,17,30,14,.heavy,s.label,0)
                text("\(f.d) tháng \(f.m)",17,55,wide ? 17:21,.heavy,s.on,0,fit:wide ? 104:148)
                text("Âm "+f.lunarShort,17,wide ? 110:92,14,.bold,s.on,0)
                text(f.day.name,17,wide ? 128:112,12.5,.semibold,quiet,0)
                let more=k == .moon ? f.moonNote:k == .terms ? "Mùa "+f.day.seasonName.lowercased():f.day.term+" · "+tet(f)
                if !wide {text(more,17,132,11,.semibold,quiet,0,fit:150)}
            }
        case .large,.panel:
            let w=size.box.width,h=size.box.height
            text("\(f.weekday), \(f.d) tháng \(f.m)",w/2,26,19,.heavy,s.on)
            text("Âm \(f.lunarShort) · \(f.day.name) · năm \(f.day.yearName)",w/2,48,12.5,.semibold,quiet,fit:w-32)
            if k == .keys {return}
            let c=(w-48)/3
            var last=("Tới Tết",f.day.tet==0 ? "Hôm nay":"\(f.day.tet) ngày")
            if [.count,.road,.book,.terms,.shelf].contains(k) {last=("Trăng",f.day.moonName)}
            if k == .moon {last=("Kỳ trăng",f.moonNote)}
            for (j,a) in [("Tiết khí",f.day.term),("Giờ tốt",f.soon),last].enumerated() {
                let x=16+CGFloat(j)*(c+8),y=h-50
                slab(x,y,c,35,10,s.tile(j),3,shade:0.14)
                text(a.0,x+c/2,y+10.5,9.5,.semibold,s.ink.fade(0.8))
                text(a.1,x+c/2,y+24,12.5,.heavy,s.ink,fit:c-10)
            }
        }
    }
    private func tet(_ f:CraftFacts)->String {f.day.tet==0 ? "Mùng một Tết":"Tết còn \(f.day.tet) ngày"}

    /// Backdrop and pattern. `u` is the size of one point of the pattern.
    func ground(_ z:CGSize,_ u:CGFloat) {
        let w=z.width,h=z.height,all=Path(CGRect(origin:.zero,size:z)),big=max(w,h)
        fill(all,blend(s.ground,pt(w*0.15,0),pt(w*0.85,h)))
        fill(all,ball([s.glow.fade(0.4),s.glow.fade(0)],pt(w*0.72,h*0.16),big*0.62))
        switch s.pattern {
        case .wave:
            let r=17*u
            var y=h,j=0
            while y>h*0.45 {
                var p=Path(),x=CGFloat(j%2)*r-r
                while x<w+r*2 {
                    for q in 1..<4 {
                        let t=r*CGFloat(q)/3.1
                        p.move(to:pt(x-t,y+r*0.2))
                        p.addArc(center:pt(x,y+r*0.2),radius:t,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
                    }
                    x+=r*2
                }
                line(p,s.on.fade(Double((y/h-0.45)*0.34)),0.7*u)
                y-=r*0.5
                j+=1
            }
        case .fret:
            let r=20*u,q=r*0.5
            var big=Path(),small=Path(),x = -r
            while x<w+r {
                var y = -r
                while y<h+r {
                    let m=pt(x+q,y+q)
                    big.addPath(poly([pt(m.x,m.y-q),pt(m.x+q,m.y),pt(m.x,m.y+q),pt(m.x-q,m.y)]))
                    small.addPath(poly([pt(m.x,m.y-q/2),pt(m.x+q/2,m.y),pt(m.x,m.y+q/2),pt(m.x-q/2,m.y)]))
                    y+=r
                }
                x+=r
            }
            line(big,s.trim.fade(0.12),0.8*u)
            line(small,s.trim.fade(0.1),0.7*u)
        case .ring,.sun:
            let x=w*0.5,y=h*0.42,sun=s.pattern == .sun
            for i in 1..<9 {line(disc(x,y,CGFloat(i)*22*u),s.trim.fade(sun ? 0.18:0.11),(i%3==0 ? 1.6:0.7)*u)}
            if sun {
                var p=Path()
                for i in 0..<36 {
                    let t=rad(CGFloat(i)*10)
                    p.move(to:pt(x+wcos(t)*112*u,y+wsin(t)*112*u))
                    p.addLine(to:pt(x+wcos(t)*130*u,y+wsin(t)*130*u))
                }
                line(p,s.trim.fade(0.2),1.1*u)
            }
        case .grain:
            for i in 0..<Int((h/(7*u)).rounded(.up)) {
                let y=CGFloat(i)*7*u,n=CGFloat(i)
                var p=Path()
                p.move(to:pt(0,y))
                let end=wsin(n*0.8)*7*u,rise=wsin(n*1.7)*9*u,dip=wcos(n*1.1)*10*u
                p.addCurve(to:pt(w,y+end),control1:pt(w*0.3,y+rise),control2:pt(w*0.6,y-dip))
                line(p,Tone(0xFFD2A3,0.08),(i%4==0 ? 2.2:0.9)*u)
            }
        case .orb:
            for (x,y,r,t) in [(0.16,0.2,0.42,0xFF9BD2),(0.9,0.55,0.5,0x7CF5D0),(0.3,0.92,0.5,0x7FA8FF)] as [(CGFloat,CGFloat,CGFloat,Int)] {
                fill(all,ball([Tone(t,0.5),Tone(t,0)],pt(w*x,h*y),big*r))
            }
        case .grid:
            let y0=h*0.62
            var p=Path()
            for i in 0..<9 {
                let y=y0+(h-y0)*pow(CGFloat(i)/8,1.7)
                p.move(to:pt(0,y))
                p.addLine(to:pt(w,y))
            }
            for i in -9...9 {
                p.move(to:pt(w/2+CGFloat(i)*w*0.06,y0))
                p.addLine(to:pt(w/2+CGFloat(i)*w*0.28,h))
            }
            line(p,Tone(0xB026FF,0.3),0.8*u)
        case .dot:
            var p=Path()
            for i in 0...Int(w/(19*u))+1 {
                for j in 0...Int(h/(19*u))+1 {p.addEllipse(in:area(CGFloat(i)*19*u+CGFloat(j%2)*9.5*u,CGFloat(j)*19*u,3.2*u,3.2*u))}
            }
            fill(p,Tone(0xFFFFFF,0.55))
        case .hill:
            for i in 0..<4 {
                let n=CGFloat(i),y=h*(0.6+n*0.115)
                var p=Path()
                p.move(to:pt(0,y+wsin(n*2)*12*u))
                p.addCurve(to:pt(w*0.7,y-8*u),control1:pt(w*0.25,y-(34-n*4)*u),control2:pt(w*0.45,y+30*u))
                p.addCurve(to:pt(w,y+(i%2==1 ? -14:10)*u),control1:pt(w*0.85,y-28*u),control2:pt(w*0.95,y-4*u))
                p.addLine(to:pt(w,h+20*u))
                p.addLine(to:pt(0,h+20*u))
                p.closeSubpath()
                soft(p,0.13,4*u,-2*u)
                fill(p,Tone(0xF8C88A).mix(Tone(0xE07B4B),Double(i)/3.4))
            }
        case .star:
            var far=Path(),near=Path()
            for i in 0..<46 {
                let x=CGFloat((i*37+9)%101)/101*w,y=CGFloat((i*23+4)%89)/89*h*0.94
                if i%5==1 {near.addPath(disc(x,y,1.5*u))} else {far.addPath(disc(x,y,0.8*u))}
            }
            fill(far,Tone(0xFFFFFF,0.4))
            fill(near,Tone(0xFFFFFF,0.7))
        case .plain:break
        case .bloom,.stripe,.bubble,.dune,.cross,.weave:cloth(z,u)
        }
    }
}

struct CraftGround:View {
    let style:CraftStyle
    /// Points across for which the pattern was drawn.
    var across:CGFloat=338
    var body:some View {
        Canvas {c,size in
            CraftPen(c:c,s:style.skin,mono:false).ground(size,size.width/across)
        }.accessibilityHidden(true)
    }
}
struct CraftView:View {
    let form:CraftForm
    let style:CraftStyle
    let facts:CraftFacts
    let size:CraftSize
    var mono=false
    var bare=false
    /// Lettering beside the blocks takes the colour of the ground it stands on.
    var over:CraftStyle?
    private var skin:CraftSkin {
        if mono {return .mono}
        if bare {return style.skin.bare}
        var s=style.skin
        if let over,over != style {
            s.on=over.skin.on
            s.label=over.skin.label
        }
        return s
    }
    private func print(_ p:(name:String,frame:CGRect,behind:Bool),_ k:CGFloat,_ o:CGPoint)->some View {
        PrintMark(p.name,p.frame.width*k).offset(x:o.x+p.frame.minX*k,y:o.y+p.frame.minY*k)
    }
    var body:some View {
        GeometryReader {g in
            let box=size.box,k=min(g.size.width/box.width,g.size.height/box.height)
            let o=pt((g.size.width-box.width*k)/2,(g.size.height-box.height*k)/2)
            let art=CraftPen.picture(form,facts,size.frame(form))
            ZStack(alignment:.topLeading) {
                if let art,art.behind {print(art,k,o)}
                Canvas {c,_ in
                    var q=c
                    q.translateBy(x:o.x,y:o.y)
                    q.scaleBy(x:k,y:k)
                    CraftPen(c:q,s:skin,mono:mono).sheet(form,facts,size)
                }.compositingGroup()
                if let art,!art.behind {print(art,k,o)}
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel(facts.spoken(form))
    }
}
/// A whole widget with its ground, for galleries.
struct CraftTile:View {
    let form:CraftForm
    let style:CraftStyle
    let facts:CraftFacts
    var size=CraftSize.small
    var corner:CGFloat=23
    var body:some View {
        CraftView(form:form,style:style,facts:facts,size:size)
            .background {CraftGround(style:style,across:size.box.width)}
            .clipShape(RoundedRectangle(cornerRadius:corner,style:.continuous))
            .aspectRatio(size.box.width/size.box.height,contentMode:.fit)
            .allowsHitTesting(false)
    }
}
