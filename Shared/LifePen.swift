import SwiftUI

private func area(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {CGRect(x:x,y:y,width:w,height:h)}
private func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y)}

/// Where the sun and moon pictures lie around a cloud of width `w`.
private func lamp(_ look:SkyLook,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat)->LifePicture? {
    guard let art=look.art else{return nil}
    switch look {
    case .part,.moonPart:return LifePicture(name:art,frame:area(x-w*0.02,y-w*0.5,w*0.62,w*0.62),behind:true)
    case .moon:return LifePicture(name:art,frame:area(x-w*0.42,y-w*0.42,w*0.84,w*0.84),behind:false)
    default:return LifePicture(name:art,frame:area(x-w/2,y-w/2,w,w),behind:false)
    }
}
struct LifePicture {
    let name:String
    let frame:CGRect
    var behind=false
}
struct LifeTouch {
    enum Act {case drink,habit,plan(String)}
    let act:Act
    let frame:CGRect
    let words:String
}

extension CraftPen {
    private var pale:Bool {s.on.light<0.3}
    private var quiet:Tone {s.on.fade(0.84)}
    /// Cut-out ink takes away what lies under it.
    private func paint(_ p:Path,_ t:Tone) {
        if t.cut {clear(p)} else {fill(p,t)}
    }

    // MARK: weather
    func cloud(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ dark:Bool) {
        let puffs:[(CGFloat,CGFloat,CGFloat)]=[(-0.29,0.06,0.19),(-0.1,-0.1,0.24),(0.15,-0.04,0.21),(0.33,0.08,0.16),(0,0.1,0.17)]
        func shape(_ down:CGFloat)->Path {
            var p=rr(x-0.46*w,y+0.06*w+down,0.95*w,0.19*w,0.095*w)
            for k in puffs {p.addPath(disc(x+k.0*w,y+k.1*w+down,k.2*w))}
            return p
        }
        let body=shape(0)
        if mono {
            clear(body)
            fill(body,.white)
            return
        }
        let t:[Tone]=dark ? [Tone(0xDDE5EF),Tone(0xA9B7C9),Tone(0x77879D)]:[Tone(0xFFFFFF),Tone(0xEEF3F8),Tone(0xC3D0DE)]
        soft(body,0.3,w*0.05,w*0.08)
        fill(shape(w*0.03),t[2])
        fill(body,blend(t,pt(x,y-w*0.34),pt(x,y+w*0.34)))
        for k in puffs {
            let cx=x+k.0*w,cy=y+k.1*w,r=k.2*w
            fill(disc(cx,cy,r),ball([t[0],t[0].fade(0)],pt(cx-r*0.3,cy-r*0.45),r*1.1))
        }
    }
    private func drop(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        var p=Path()
        p.move(to:pt(x+r*0.5,y-r*2.6))
        p.addCurve(to:pt(x,y+r),control1:pt(x+r*1.5,y-r),control2:pt(x+r*1.2,y+r))
        p.addCurve(to:pt(x+r*0.5,y-r*2.6),control1:pt(x-r*1.3,y+r),control2:pt(x-r*1.2,y-r*0.8))
        p.closeSubpath()
        if mono {fill(p,.white)}
        else {fill(p,ball([Tone(0xD9F3FF),Tone(0x5BB4EA),Tone(0x2C7FC0)],pt(x-r*0.3,y-r*0.3),r*2.4))}
    }
    /// Everything of the sky but the pictures.
    func sky(_ look:SkyLook,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat) {
        switch look {
        case .sun,.moon:return
        case .part,.moonPart:cloud(x-w*0.06,y+w*0.1,w*0.86,false)
        case .cloud:cloud(x,y,w*0.94,false)
        case .fog:
            cloud(x,y-w*0.12,w*0.9,false)
            for j in 0..<3 {
                let n=CGFloat(j)
                let bar=rr(x-w*(0.42-n*0.05),y+w*(0.2+n*0.11),w*(0.84-n*0.1),w*0.06,w*0.03)
                if mono {fill(bar,.white)} else {fill(bar,blend([Tone(0xFFFFFF),Tone(0xC9D5E1)],pt(x,y+w*(0.2+n*0.11)),pt(x,y+w*(0.26+n*0.11))))}
            }
        case .rain,.storm,.snow:
            cloud(x,y-w*0.1,w*0.94,true)
            let falls:[(CGFloat,CGFloat)]=[(-0.28,0.26),(-0.1,0.33),(0.1,0.25),(0.28,0.32)]
            for (j,k) in falls.enumerated() {
                if look == .storm && (j==1 || j==2) {continue}
                let cx=x+k.0*w,cy=y+k.1*w
                if look == .snow {fill(disc(cx,cy,w*0.04),.white)} else {drop(cx,cy,w*0.042)}
            }
            if look == .storm {
                let bolt=poly([pt(x+w*0.04,y+w*0.1),pt(x-w*0.13,y+w*0.3),pt(x-w*0.01,y+w*0.3),pt(x-w*0.08,y+w*0.47),pt(x+w*0.14,y+w*0.23),pt(x+w*0.02,y+w*0.23),pt(x+w*0.1,y+w*0.1)])
                if mono {fill(bolt,.white)}
                else {fill(bolt,blend([Tone(0xFFF0A8),Tone(0xFFC233),Tone(0xE58E12)],pt(x,y+w*0.1),pt(x,y+w*0.47)))}
            }
        }
    }
    private func weather(_ f:LifeFacts,_ small:Bool) {
        guard let now=f.sky else{
            cloud(small ? 79:70,small ? 56:66,small ? 92:96,false)
            text("Chưa có thời tiết",small ? 79:140,small ? 112:64,small ? 13.5:19,.heavy,s.on,small ? 0.5:0,fit:small ? 138:184)
            text(small ? "Sẽ tự thử lại":"Cần có mạng, sẽ tự thử lại",small ? 79:140,small ? 132:90,12,.semibold,quiet,small ? 0.5:0,fit:small ? 138:184)
            return
        }
        let look=SkyLook(now.code,f.hour)
        if small {
            sky(look,105,58,84)
            text(now.place,14,20,13.5,.heavy,s.on,0,fit:70)
            text("\(now.temp)°",13,103,44,.heavy,s.on,0)
            text(now.words,14,131,12.5,.bold,s.on,0,fit:130)
            text("\(now.low)° – \(now.high)°",14,147,11,.semibold,quiet,0)
            return
        }
        sky(look,123,46,62)
        text(now.place,17,24,14,.heavy,s.label,0,fit:72)
        text("\(now.temp)°",15,74,46,.heavy,s.on,0)
        text(now.words,17,112,13.5,.bold,s.on,0,fit:138)
        text("\(now.low)° – \(now.high)° · Ẩm \(now.humidity)%",17,133,11,.semibold,quiet,0,fit:140)
        let temps=now.hours.map(\.temp),least=temps.min() ?? 0,most=temps.max() ?? 1
        for (j,h) in now.hours.prefix(5).enumerated() {
            let x=170+CGFloat(j)*31.5,w:CGFloat=27
            let high=40+34*CGFloat(h.temp-least)/CGFloat(max(1,most-least)),y=128-high
            slab(x,y,w,high,7,j==0 ? s.accent:s.tile(j),4)
            text("\(h.temp)°",x+w/2+1,y+high/2,13,.heavy,j==0 ? s.accentInk:s.ink,fit:w-3)
            sky(SkyLook(h.code,h.hour),x+w/2,y-17,25)
            text("\(h.hour)h",x+w/2,146,10.5,.bold,quiet)
        }
    }

    // MARK: tasks
    private func mark(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ on:Bool) {
        if !on {
            if s.glass || mono {fill(disc(x,y,r),Tone(0xFFFFFF,0.19))}
            else {fill(disc(x,y,r),blend([s.face[2].mix(.black,0.14),s.face[1]],pt(x,y-r),pt(x,y+r)))}
            line(disc(x,y,r-0.6),s.ink.cut ? .white:s.ink.fade(0.5),1.1)
            return
        }
        if !mono {fill(disc(x,y+r*0.18,r),s.accent[2])}
        fill(disc(x,y,r),mono ? blend([.white,.white],pt(x,y-r),pt(x,y+r)):blend([s.accent[0],s.accent[1]],pt(x,y-r),pt(x,y+r)))
        let v=poly([pt(x-r*0.42,y+r*0.02),pt(x-r*0.1,y+r*0.36),pt(x+r*0.45,y-r*0.32)],closed:false)
        paint(v.strokedPath(StrokeStyle(lineWidth:r*0.24,lineCap:.round,lineJoin:.round)),s.accentInk)
    }
    static func taskRows(_ f:LifeFacts,_ size:CraftSize)->[(row:PlanRow,frame:CGRect)] {
        let count=size == .large ? 5:3
        guard f.known,let list=f.board?.today(f.now,count) else{return []}
        var all=[(row:PlanRow,frame:CGRect)]()
        for (j,r) in list.enumerated() {
            let n=CGFloat(j)
            let b:CGRect=size == .small ? area(11,35+n*39,136,35):size == .medium ? area(110,14+n*45,214,40):area(16,72+n*54,306,48)
            all.append((r,b))
        }
        return all
    }
    private func tasks(_ f:LifeFacts,_ size:CraftSize) {
        let d=f.day,list=Self.taskRows(f,size),left=f.open
        let state=left==0 ? "Xong hết rồi":"Còn \(left) việc"
        switch size {
        case .small:
            text(!f.known || f.rows.isEmpty ? "Hôm nay":left==0 ? "Xong hết":"\(left) việc",14,20,16,.heavy,s.on,0,fit:84)
            text("\(d.d)/\(d.m)",144,20,11,.bold,quiet,1)
        case .medium:
            box(area(18,32,76,70),s.accent,String(d.d),46,s.accentInk)
            text(weekdays[d.week],56,121,13,.heavy,s.on,fit:88)
            text(f.known && !f.rows.isEmpty ? state:"Tháng \(d.m)",56,139,11.5,.semibold,quiet,fit:88)
        default:
            text("Hôm nay",18,30,24,.heavy,s.on,0)
            text("\(weekdays[d.week]), \(d.d) tháng \(d.m)",18,54,12.5,.semibold,quiet,0,fit:200)
            if !f.rows.isEmpty {
                text("\(f.rows.count-left)/\(f.rows.count)",320,31,24,.heavy,s.label,1)
                text("đã xong",320,54,11.5,.semibold,quiet,1)
            }
        }
        for item in list {
            let r=item.row,b=item.frame,h=b.height
            slab(b.minX,b.minY,b.width,h-3,9,s.face,3)
            mark(b.minX+h*0.46,b.minY+h*0.45,h*0.27,r.done)
            let x=b.minX+h*0.9,room=b.maxX-x-9
            let strong:CGFloat=min(13.5,h*0.37),less:CGFloat=min(11,h*0.29)
            line(r.title,x,b.minY+h*0.32,strong,.bold,r.done ? s.ink.fade(0.66):s.ink,fit:room)
            text(r.clock,x,b.minY+h*0.67,less,.semibold,s.ink.fade(0.78),0)
        }
        if !list.isEmpty {return}
        let free=f.known,x:CGFloat=size == .medium ? 217:size == .small ? 79:169
        let y:CGFloat=size == .large ? 246:118,wide:CGFloat=size == .small ? 138:200
        text(free ? "Ngày thảnh thơi":"Chưa có dữ liệu",x,y,size == .large ? 19:14,.heavy,s.on,fit:wide)
        text(free ? "Không có việc nào":"Mở ViePN Plus một lần",x,y+(size == .large ? 24:18),size == .large ? 13:11.5,.semibold,quiet,fit:wide)
    }

    // MARK: water
    /// Side of a glass from `a` to `b` down its height, with a round foot. `dip` follows the near rim.
    private func vessel(_ x:CGFloat,_ y0:CGFloat,_ r0:CGFloat,_ e0:CGFloat,_ y1:CGFloat,_ r1:CGFloat,_ e1:CGFloat)->Path {
        var list=[pt(x-r0,y0)]
        for j in 0...20 {
            let a=CGFloat.pi*(1-CGFloat(j)/20)
            list.append(pt(x+wcos(a)*r1,y1+wsin(a)*e1))
        }
        for j in 0...20 {
            let a=CGFloat.pi*CGFloat(j)/20
            list.append(pt(x+wcos(a)*r0,y0+wsin(a)*e0))
        }
        return poly(list)
    }
    func glass(_ x:CGFloat,_ top:CGFloat,_ w:CGFloat,_ h:CGFloat,_ level:CGFloat) {
        let rim=w/2,foot=w*0.39,dip=w*0.13,low=foot*0.26,end=top+h
        soft(oval(x-foot*1.1,end-low,foot*2.2,low*2.4),0.32,w*0.05,w*0.04)
        let side=vessel(x,top,rim,dip,end,foot,low)
        if mono {fill(side,Tone(0xFFFFFF,0.2))}
        else {
            let t:[Tone]=pale ? [Tone(0xFFFFFF,0.69),Tone(0xDCE9F0,0.38),Tone(0xFFFFFF,0.63)]:[Tone(0xFFFFFF,0.31),Tone(0xFFFFFF,0.11),Tone(0xFFFFFF,0.28)]
            fill(side,blend(t,pt(x-rim,0),pt(x+rim,0)))
        }
        if level>0 {
            let t=1-0.86*min(1,level),r=rim+(foot-rim)*t,y=top+h*t,e=dip*r/rim
            let water=vessel(x,y,r,e,end,foot,low)
            if mono {
                fill(water,Tone(0xFFFFFF,0.72))
                fill(oval(x-r,y-e,2*r,2*e),.white)
            } else {
                fill(water,blend([Tone(0x3E9FE0),Tone(0x7CCBF5),Tone(0x56B2EA),Tone(0x2F8BD0)],pt(x-r,0),pt(x+r,0)))
                fill(oval(x-r,y-e,2*r,2*e),blend([Tone(0xC6ECFF),Tone(0x7CCBF5)],pt(x-r,y),pt(x+r,y)))
            }
        }
        let edge=pale ? Tone(0x6F9AB0):Tone(0xFFFFFF,0.75)
        line(oval(x-rim,top-dip,w,2*dip),edge,max(0.7,w*0.016))
        line(side,edge.fade(0.6),max(0.6,w*0.012))
        if !mono {line(poly([pt(x-w*0.36,top+h*0.18),pt(x-w*0.3,top+h*0.78)],closed:false),Tone(0xFFFFFF,0.69),w*0.045)}
    }
    private func plus(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat) {
        slab(x-r,y-r,2*r,2*r,r,s.accent,r*0.22)
        paint(rr(x-r*0.48,y-r*0.09,r*0.96,r*0.18,r*0.09),s.accentInk)
        paint(rr(x-r*0.09,y-r*0.48,r*0.18,r*0.96,r*0.09),s.accentInk)
    }
    private func water(_ f:LifeFacts,_ small:Bool) {
        let goal=max(1,f.goal),n=f.cups,level=CGFloat(n)/CGFloat(goal)
        if small {
            glass(52,32,66,100,level)
            text(String(n),120,46,40,.heavy,s.on,fit:58)
            text("/\(goal) ly",120,76,13,.bold,quiet)
            plus(120,117,20)
            return
        }
        glass(62,30,72,104,level)
        text("Uống nước",124,30,14,.heavy,s.label,0)
        text("\(n)/\(goal) ly",124,62,30,.heavy,s.on,0,fit:140)
        let gap:CGFloat=4.5,w=min(20,(196-gap*CGFloat(goal-1))/CGFloat(goal))
        for j in 0..<goal {glass(124+w/2+CGFloat(j)*(w+gap),96,w,w*1.25,j<n ? 1:0)}
        text(n>=goal ? "Đủ nước hôm nay rồi":"Còn \(goal-n) ly nữa là đủ",124,143,11.5,.semibold,quiet,0,fit:196)
        plus(300,48,23)
    }

    // MARK: habit
    private func bars(_ f:LifeFacts,_ b:CGRect) {
        let degrees:CGFloat=15,cs=wcos(rad(degrees)),sn=wsin(rad(degrees))
        let wide=b.width/(8.25*cs),high=b.height/(8.2*sn+2.2),k=min(wide,high)
        let i=Iso(b.midX-3*cs*k,b.maxY-(8.2*sn+0.2)*k,k,degrees)
        block(i,-0.16,-0.12,-0.2,7.24,1.28,0.2,s.face,shade:0.3,r:0.1)
        for c in 0..<7 {
            let d=Day(f.day.id-6+c).safe,on=f.counts.done(f.habit,on:d.id),x=CGFloat(c),h:CGFloat=on ? 1.9:0.55
            block(i,x,0,0,0.9,1,h,on ? s.accent:s.tile(c),shade:0)
            with(i.left(x+0.45,1,0.28)) {$0.text(CraftFacts.short[d.week],0,0,k*0.32,.heavy,on ? s.accentInk:s.side)}
            if on {
                let v=poly([pt(-k*0.2,0),pt(-k*0.05,k*0.16),pt(k*0.24,-k*0.16)],closed:false)
                with(i.top(x+0.45,0.5,h)) {$0.paint(v.strokedPath(StrokeStyle(lineWidth:k*0.11,lineCap:.round,lineJoin:.round)),s.accentInk)}
            }
        }
    }
    private func habit(_ f:LifeFacts,_ small:Bool) {
        if small {
            line(f.habit,14,20,14.5,.heavy,s.on,fit:96)
            text(String(f.streak),14,51,32,.heavy,s.on,0)
            let digits=CGFloat(String(f.streak).count)
            text("ngày liền",18+digits*20,58,11,.bold,quiet,0)
            mark(132,32,15,f.done)
            bars(f,area(7,64,144,88))
            return
        }
        text("Thói quen",17,28,13.5,.heavy,s.label,0)
        line(f.habit,17,51,19,.heavy,s.on,fit:112)
        text("\(f.streak) ngày liền",17,77,13,.bold,s.on,0,fit:112)
        slab(17,102,98,32,16,f.done ? s.face:s.accent,4)
        text(f.done ? "Đã xong":"Đánh dấu",66,118,13,.heavy,f.done ? s.ink:s.accentInk)
        bars(f,area(124,18,206,124))
    }

    // MARK: family
    private func family(_ f:LifeFacts,_ small:Bool) {
        let list=f.coming,x:CGFloat=small ? 79:72,base:CGFloat=small ? 126:124,r:CGFloat=small ? 50:52,high:CGFloat=small ? 25:26
        soft(oval(x-r,base-8,2*r,30),0.35,4,3)
        drum(x,r,base,7,s.face)
        drum(x,r-7,base-7,high,s.accent)
        guard let first=list.first else{
            let fresh=f.moments != nil
            text("Ngày nhớ",x,base-9,small ? 14:15,.heavy,s.accentInk,fit:78)
            if small {
                text(fresh ? "Chưa có ngày nhớ":"Mở app một lần",79,17,13,.heavy,s.on,fit:140)
            } else {
                text(fresh ? "Chưa có ngày nhớ":"Chưa có dữ liệu",144,62,18,.heavy,s.on,0,fit:180)
                text(fresh ? "Thêm giỗ, sinh nhật trong Kế hoạch":"Mở ViePN Plus một lần",144,88,12,.semibold,quiet,0,fit:180)
            }
            return
        }
        text(f.wait(first),x,base-9,small ? 16:17,.heavy,s.accentInk,fit:78)
        if small {
            line(first.title,79,17,13.5,.heavy,s.on,0.5,fit:138)
            return
        }
        text("Ngày nhớ",144,26,13.5,.heavy,s.label,0)
        for (j,m) in list.prefix(3).enumerated() {
            let y=40+CGFloat(j)*36,ink=j==0 ? s.accentInk:s.ink
            slab(144,y,178,30,9,j==0 ? s.accent:s.face,3)
            let when=m.day==f.day.id ? "nay":"\(m.day-f.day.id) ngày"
            line(m.title,154,y+15,12.5,.bold,ink,fit:104)
            text(when,312,y+15,12,.heavy,ink,1,fit:50)
        }
    }

    // MARK: sun
    /// Centre and radius of the path of the sun.
    static func sunPath(_ small:Bool)->(x:CGFloat,y:CGFloat,r:CGFloat) {
        let b=small ? area(14,26,130,98):area(136,10,186,120)
        return (b.midX,b.maxY-18,min(b.width/2-9,b.height-24))
    }
    private func sun(_ f:LifeFacts,_ small:Bool) {
        let p=Self.sunPath(small),share=f.sunShare,l=f.light
        let half=p.r+9
        slab(p.x-half,p.y+5,half*2,11,5,s.face,3)
        for j in 0..<17 {
            let t=Double(j)/16,a=CGFloat.pi*(1+CGFloat(t)),z=p.r*0.042+0.9
            let on=share.map{t<=$0} ?? false
            let x=p.x+wcos(a)*p.r,y=p.y+wsin(a)*p.r
            if mono {
                fill(disc(x,y,z),Tone(0xFFFFFF,on ? 1:0.42))
                continue
            }
            fill(disc(x,y+z*0.4,z),Tone(0,0.19))
            let t3:[Tone]=on ? [s.accent[0].mix(.white,0.5),s.accent[1]]:s.glass ? [Tone(0xFFFFFF,0.69),Tone(0xFFFFFF,0.31)]:[s.face[0],s.face[2]]
            fill(disc(x,y,z),ball(t3,pt(x-z*0.35,y-z*0.4),z*1.5))
        }
        let rise=LockSpot.clock(l.rise),set=LockSpot.clock(l.set),now=Double(f.minute)
        let up=share != nil
        let rest=up ? LifeFacts.long(Int((l.set-now).rounded())):rise
        text(up ? "Còn":now<l.rise ? "Mọc lúc":"Mai mọc",p.x,p.y-p.r*0.44,small ? 10.5:11.5,.bold,quiet)
        text(rest,p.x,p.y-p.r*0.17,small ? 15:19,.heavy,s.on,fit:p.r*1.5)
        if small {
            text("Mặt trời",14,18,13,.heavy,s.on,0)
            text(rise,14,146,12.5,.heavy,s.on,0)
            text(set,144,146,12.5,.heavy,s.on,1)
            return
        }
        let length=Int((l.set-l.rise).rounded())
        text(rise,138,147,12,.heavy,s.on,0)
        text(set,320,147,12,.heavy,s.on,1)
        text("Mặt trời",17,30,14,.heavy,s.label,0)
        text(up ? "Trời lặn":"Trời mọc",17,60,13,.bold,quiet,0)
        text(up ? set:rise,17,83,26,.heavy,s.on,0,fit:110)
        text("Ngày dài",17,116,11.5,.semibold,quiet,0)
        text("\(length/60) giờ \(length%60) phút",17,134,12.5,.bold,s.on,0,fit:110)
    }

    func life(_ k:LifeForm,_ f:LifeFacts,_ size:CraftSize) {
        let small=size == .small
        switch k {
        case .weather:weather(f,small)
        case .tasks:tasks(f,size)
        case .water:water(f,small)
        case .habit:habit(f,small)
        case .family:family(f,small)
        case .sun:sun(f,small)
        }
    }
    static func pictures(_ k:LifeForm,_ f:LifeFacts,_ size:CraftSize)->[LifePicture] {
        let small=size == .small
        switch k {
        case .weather:
            guard let now=f.sky else{return []}
            let look=SkyLook(now.code,f.hour)
            var list=[LifePicture]()
            if let p=small ? lamp(look,105,58,84):lamp(look,123,46,62) {list.append(p)}
            if small {return list}
            let temps=now.hours.map(\.temp),least=temps.min() ?? 0,most=temps.max() ?? 1
            for (j,h) in now.hours.prefix(5).enumerated() {
                let high=40+34*CGFloat(h.temp-least)/CGFloat(max(1,most-least))
                if let p=lamp(SkyLook(h.code,h.hour),170+CGFloat(j)*31.5+13.5,128-high-17,25) {list.append(p)}
            }
            return list
        case .tasks:
            guard taskRows(f,size).isEmpty else{return []}
            let side:CGFloat=size == .large ? 130:66,x:CGFloat=size == .medium ? 217:size == .small ? 79:169
            return [LifePicture(name:"Tea",frame:area(x-side/2,size == .large ? 96:36,side,side))]
        case .family:
            let side:CGFloat=small ? 70:82,x:CGFloat=small ? 79:72,floor:CGFloat=small ? 94:90
            return [LifePicture(name:f.coming.first.map(LifeFacts.picture) ?? "Cake",frame:area(x-side/2,floor-side+8,side,side))]
        case .sun:
            let p=sunPath(small),side=p.r*0.52
            guard let share=f.sunShare else{
                return [LifePicture(name:"Crescent",frame:area(p.x-side/2,p.y-p.r-side/2,side,side))]
            }
            let a=Double.pi*(1+share),x=p.x+CGFloat(cos(a))*p.r,y=p.y+CGFloat(sin(a))*p.r
            return [LifePicture(name:"SolarDay",frame:area(x-side/2,y-side/2,side,side))]
        default:return []
        }
    }
    static func touches(_ k:LifeForm,_ f:LifeFacts,_ size:CraftSize)->[LifeTouch] {
        let small=size == .small
        switch k {
        case .water:return [LifeTouch(act:.drink,frame:small ? area(92,92,58,58):area(270,18,60,62),words:"Thêm một ly nước")]
        case .habit:return [LifeTouch(act:.habit,frame:small ? area(108,8,46,48):area(12,96,108,48),words:f.done ? "Bỏ đánh dấu hôm nay":"Đánh dấu hôm nay")]
        case .tasks:
            return taskRows(f,size).map {item in
                let b=item.frame
                return LifeTouch(act:.plan(item.row.id),frame:area(b.minX-4,b.minY-1,b.height+6,b.height+2),words:(item.row.done ? "Bỏ đánh dấu ":"Xong ")+item.row.title)
            }
        default:return []
        }
    }
}
