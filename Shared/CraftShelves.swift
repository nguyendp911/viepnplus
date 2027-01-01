import SwiftUI

private func area(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {CGRect(x:x,y:y,width:w,height:h)}
private func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y)}

extension CraftFacts {
    /// A picture for the shelf: the feast of the day, or a flower of the season.
    var bloom:String {
        if let art=day.festival {return art}
        return ["Rose","WorldLotus","Tea","DeskBonsai"][day.quarter]
    }
}

/// The moon on a stand, the winding road, the open book, the ring of solar terms and the shelf.
extension CraftPen {
    /// Light around a shape, in a colour of its own.
    func halo(_ p:Path,_ t:Tone,_ blur:CGFloat) {
        if mono {return}
        var q=c
        q.addFilter(.blur(radius:blur))
        q.fill(p,with:.color(t.color))
    }

    // MARK: moon
    func globe(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ phase:Double) {
        let box=area(x-r,y-r,2*r,2*r),all=Path(ellipseIn:box),lit=MoonShape(phase:phase).path(in:box)
        let spots:[(CGFloat,CGFloat,CGFloat)]=[(-0.35,-0.3,0.2),(0.12,-0.5,0.12),(0.28,-0.08,0.24),(-0.18,0.2,0.15),(0.42,0.42,0.13),(-0.5,0.28,0.1),(0.02,0.56,0.18),(-0.1,-0.1,0.08)]
        if mono {
            clear(all)
            fill(all,Tone(0xFFFFFF,0.26))
            fill(lit,.white)
            inside(lit) {p in
                var q=p.c
                q.blendMode = .destinationOut
                for k in spots {q.fill(p.disc(x+k.0*r,y+k.1*r,k.2*r),with:.color(.black.opacity(0.24)))}
            }
            return
        }
        halo(all,Tone(0xFFE7A8,s.on.light<0.3 ? 0.6:0.4),r*0.3)
        fill(all,ball([Tone(0x6C6F8E),Tone(0x34375A),Tone(0x1C1E38)],pt(x-r*0.35,y-r*0.4),r*1.5))
        inside(lit) {p in
            p.fill(all,p.ball([Tone(0xFFFDF0),Tone(0xFBE9B4),Tone(0xDDB86A)],pt(x-r*0.3,y-r*0.35),r*1.6))
            for k in spots {
                let z=k.2*r,cx=x+k.0*r,cy=y+k.1*r
                p.fill(p.disc(cx,cy,z),Tone(0xB98F48,0.22))
                p.fill(p.disc(cx+z*0.06,cy+z*0.11,z*0.85),Tone(0xFFF4CF,0.31))
            }
        }
        line(disc(x,y,r-0.6),Tone(0xFFFFFF,0.33),1)
    }
    func globeStand(_ f:CraftFacts,_ b:CGRect) {
        let x=b.midX,r=min(b.width*0.36,b.height*0.34),base=b.maxY-r*0.3-2,h=b.height*0.15
        let big=min((base-h*1.3-b.minY)/1.86,b.width*0.42),y=base-h*1.3-big*0.86
        soft(oval(x-r*1.15,base-r*0.18,r*2.3,r*0.66),0.35,r*0.09,r*0.06)
        drum(x,r*1.08,base,h*0.3,s.face)
        drum(x,r*0.94,base-h*0.3,h,s.accent)
        text("ÂM "+f.lunarShort,x,base-h*0.76+r*0.254,h*0.56,.heavy,s.accentInk,fit:r*1.6)
        globe(x,y,big,f.day.phase)
    }

    // MARK: winding road
    /// Where the board lies. The picture of the day needs the same numbers.
    /// Size of the animal on the road, in squares.
    static func roadPiece(_ b:CGRect)->CGFloat {b.width<200 ? 2.9:2.5}
    static func roadPlan(_ b:CGRect)->(i:Iso,low:CGFloat,high:CGFloat,base:CGFloat) {
        let shape=b.width/b.height,degrees:CGFloat=shape<1.25 ? 36:shape<1.5 ? 30:24
        let a=Double(degrees)*Double.pi/180,cs=CGFloat(cos(a)),sn=CGFloat(sin(a))
        let low:CGFloat=0.5,high:CGFloat=0.9,base:CGFloat=0.26
        // Room for the animal on the first square, the highest one.
        let animal:CGFloat=high+0.9*roadPiece(b)-0.92*sn
        let tall:CGFloat=14.2*sn+base+animal
        let k=min(b.width/(14.3*cs),b.height/tall)
        let spare=max(0,b.height-tall*k)*0.4
        let y=b.maxY-(14.1*sn+base)*k-spare
        return (Iso(b.midX,y,k,degrees),low,high,base)
    }
    func road(_ f:CraftFacts,_ b:CGRect) {
        let plan=Self.roadPlan(b),i=plan.i,k=i.k
        block(i,-0.16,-0.16,-plan.base,7.22,7.22,plan.base,board,shade:0.3,r:0.14,lip:0.06)
        // Walked tiles take some of the strong colour.
        var gone=s.face
        if mono {gone=[Tone(0xFFFFFF,0.7),Tone(0xFFFFFF,0.5),Tone(0xFFFFFF,0.36)]}
        else if s.glass {gone=[Tone(0xFFFFFF,0.44),Tone(0xFFFFFF,0.19),Tone(0xFFFFFF,0.13)]}
        else {for j in 0..<3 {gone[j]=s.face[j].mix(s.accent[j],0.34)}}
        var at=[Int:Int]()
        for d in 1...f.count {
            let p=CraftFacts.step(d)
            at[p.down*7+p.across]=d
        }
        for v in 0..<7 {
            for c in 0..<7 {
                guard let d=at[v*7+c] else{continue}
                let on=d==f.d,past=d<f.d
                let h:CGFloat=on ? plan.high:past ? plan.low*0.7:plan.low
                let x=CGFloat(c),y=CGFloat(v)
                block(i,x,y,0,0.92,0.92,h,on ? s.accent:past ? gone:s.tile(c+v),shade:on ? 0.28:0)
                if k>14 && !on {with(i.top(x+0.46,y+0.46,h)) {$0.text(String(d),0,0,k*0.5,.bold,s.ink)}}
            }
        }
    }

    // MARK: open book
    private func page(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ side:CGFloat,_ o:CGFloat)->Path {
        let edge=x+side*(w*0.47-o*0.4),top=y+h*0.035+o,low=y+h*0.885+o,sag=h*0.055
        let near=x+side*w*0.1,far=x+side*w*0.3
        var p=Path()
        p.move(to:pt(x,top+sag))
        p.addCurve(to:pt(edge,top+sag*0.3),control1:pt(near,top-sag*0.5),control2:pt(far,top-sag*0.2))
        p.addLine(to:pt(edge,low+sag*0.3))
        p.addCurve(to:pt(x,low+sag),control1:pt(far,low-sag*0.2),control2:pt(near,low-sag*0.5))
        p.closeSubpath()
        return p
    }
    func book(_ f:CraftFacts,_ b:CGRect) {
        let w=b.width,h=min(b.height,w*(w/b.height>1.35 ? 0.62:0.84)),y=b.midY-h/2,x=b.midX,d=h*0.045
        slab(b.minX,y+h*0.05,w,h*0.9-d,h*0.07,s.accent,d,shade:0.34)
        for side in [-1,1] as [CGFloat] {
            let sheet=page(x,y,w,h,side,0)
            if mono {
                clear(sheet)
                fill(sheet,s.face[1])
            } else if s.glass {
                fill(sheet,Tone(0xFFFFFF,0.72))
            } else {
                for o in [3,2,1] as [CGFloat] {fill(page(x,y,w,h,side,o*h*0.012),o==2 ? s.face[1]:s.face[2])}
                let fold=s.face[1].mix(s.face[2],0.6),lit=s.face[0]
                fill(sheet,blend([fold,lit,lit,lit.mix(s.face[1],0.5)],pt(x,0),pt(x+side*w*0.47,0)))
            }
            line(sheet,s.line ?? Tone(0xFFFFFF,0.44),0.8)
        }
        let l=x-w*0.245,r=x+w*0.245,head=min(h*0.085,w*0.06),small=min(h*0.085,w*0.062)
        // The label colour is made for the ground; on a page as bright as itself the ink reads better.
        let strong=mono ? Tone.white:s.on.light<0.3 || s.glass ? s.accent[1]:Tone.contrast(s.label,s.face[0])<3 ? s.ink:s.label
        let title=s.glass && !mono ? s.accentInk:strong
        text(f.weekday.uppercased(),l,y+h*0.17,head,.heavy,title,fit:w*0.4)
        text(String(f.d),l,y+h*0.47,min(h*0.44,w*0.3),.heavy,s.ink)
        text("Tháng \(f.m)",l,y+h*0.76,min(h*0.1,w*0.07),.bold,s.ink,fit:w*0.4)
        text("ÂM LỊCH",r,y+h*0.17,head,.heavy,title,fit:w*0.4)
        moon(f,r,y+h*0.34,h*0.09)
        text(f.lunarShort,r,y+h*0.555,min(h*0.17,w*0.12),.heavy,s.ink,fit:w*0.4)
        text(f.day.name,r,y+h*0.68,small,.bold,s.ink,fit:w*0.4)
        text(f.day.term,r,y+h*0.79,small,.semibold,s.ink.fade(0.84),fit:w*0.4)
        let q=w*0.018
        let ribbon=poly([pt(x-q,y+h*0.07),pt(x+q,y+h*0.07),pt(x+q,y+h),pt(x,y+h*0.955),pt(x-q,y+h)])
        if mono {clear(ribbon)}
        fill(ribbon,mono ? blend([.white,.white],pt(x-q,0),pt(x+q,0)):blend([s.trim.mix(.white,0.25),s.trim,s.trim.mix(.black,0.25)],pt(x-q,0),pt(x+q,0)))
    }

    // MARK: twenty-four solar terms
    private func petal(_ x:CGFloat,_ y:CGFloat,_ i:Int,_ inner:CGFloat,_ outer:CGFloat)->Path {
        let mid=Double(i)*15-90,a=Angle.degrees(mid-6.6),z=Angle.degrees(mid+6.6)
        var p=Path()
        p.addArc(center:pt(x,y),radius:outer,startAngle:a,endAngle:z,clockwise:false)
        p.addArc(center:pt(x,y),radius:inner,startAngle:z,endAngle:a,clockwise:true)
        p.closeSubpath()
        return p
    }
    /// The four seasons differ a little, in the colours of the style.
    private func season(_ n:Int)->[Tone] {
        if !s.mix.isEmpty {return s.mix[n]}
        if mono {return n%2==0 ? s.face:[Tone(0xFFFFFF,0.52),Tone(0xFFFFFF,0.4),Tone(0xFFFFFF,0.28)]}
        if s.glass {return n%2==0 ? s.face:[Tone(0xFFFFFF,0.38),Tone(0xFFFFFF,0.19),Tone(0xFFFFFF,0.13)]}
        let share=[0,0.34,0.12,0.5][n]
        return s.face.map{$0.mix(s.trim,share)}
    }
    func terms(_ f:CraftFacts,_ b:CGRect) {
        let r=min(b.width,b.height)*0.465-2,x=b.midX,y=b.midY+r*0.03,d=r*0.075,now=f.day.termID
        soft(disc(x,y,r*0.95),0.3,r*0.08,r*0.1)
        for i in 1...24 {
            let on=i==24,t=on ? s.accent:season(((now+i+3)%24)/6)
            let lift=on ? d*0.9:0,outer=r*(on ? 1.02:0.95),inner=r*(on ? 0.6:0.64)
            if t[0].a==1 && !mono {
                for q in stride(from:d,to:0,by:-1) {fill(petal(x,y+q-lift,i,inner,outer),t[2])}
            }
            let top=petal(x,y-lift,i,inner,outer)
            if t[0].a<1 {fill(top,t[0])}
            else {fill(top,blend([t[0].mix(.white,0.25),t[0],t[1]],pt(x-r*0.5,y-r),pt(x+r*0.5,y+r)))}
            if !mono {line(top,s.line ?? Tone(0xFFFFFF,0.4),0.7)}
        }
        plate(x,y,r*0.55,s.face,d*0.5)
        let next=f.day.nextTerm,quiet=s.ink.fade(0.84)
        text("TIẾT KHÍ",x,y-r*0.28,r*0.1,.bold,quiet)
        text(f.day.term,x,y-r*0.04,r*0.21,.heavy,s.ink,fit:r*0.98)
        text("còn \(next.days) ngày",x,y+r*0.17,r*0.12,.bold,quiet,fit:r*0.9)
        text("tới "+next.name,x,y+r*0.315,r*0.11,.semibold,quiet,fit:r*0.84)
    }

    // MARK: shelf
    /// A box seen from the front, with a strip of its top.
    func box(_ b:CGRect,_ t:[Tone],_ words:String,_ size:CGFloat,_ ink:Tone) {
        if s.glass || mono {
            slab(b.minX,b.minY,b.width,b.height,b.height*0.1,t,0,shade:0)
        } else {
            let d=b.height*0.13,w=b.width
            fill(poly([pt(b.minX+w*0.04,b.minY-d),pt(b.minX+w*0.96,b.minY-d),pt(b.maxX,b.minY+1),pt(b.minX,b.minY+1)]),t[0].mix(.white,0.5))
            fill(rr(b.minX,b.minY,w,b.height,min(w,b.height)*0.07),blend([t[0],t[1]],pt(b.minX,b.minY),pt(b.minX+w*0.2,b.maxY)))
            line(poly([pt(b.minX+1,b.minY+0.5),pt(b.maxX-1,b.minY+0.5)],closed:false),Tone(0xFFFFFF,0.56),0.8)
        }
        text(words,b.midX,b.midY,size,.heavy,ink,fit:b.width*0.88)
    }
    static func shelfPicture(_ b:CGRect)->CGRect {
        let w=b.width,h=b.height,box=min(h*0.32,w*0.27),rest=w-2*box-w*0.1,side=min(h*0.5,rest)
        let floor=b.minY+h*0.57
        return area(b.minX+w*0.965-side-(rest-side)*0.35,floor-side*0.97,side,side)
    }
    func shelf(_ f:CraftFacts,_ b:CGRect) {
        let x=b.minX,y=b.minY,w=b.width,h=b.height,thick=h*0.06,ledge=h*0.05
        soft(rr(x,y+4,w,h-4,h*0.06),0.28,h*0.05,h*0.03)
        let back=rr(x,y,w,h-thick*0.4,h*0.06)
        if s.glass {fill(back,Tone(0xFFFFFF,mono ? 0.12:0.16))}
        else {fill(back,blend([s.face[2].mix(.black,0.1),s.face[2].mix(.black,0.28)],pt(0,y),pt(0,y+h)))}
        let plank:[Tone]=s.glass || !s.mix.isEmpty ? s.face:[s.face[0].mix(s.face[1],0.6),s.face[1],s.face[2]]
        let upper=y+h*0.585,lower=y+h-thick
        for e in [upper,lower] {
            let top=poly([pt(x+w*0.02,e-ledge),pt(x+w*0.98,e-ledge),pt(x+w,e),pt(x,e)]),edge=rr(x-1,e,w+2,thick,thick*0.25)
            if s.glass {
                fill(top,Tone(0xFFFFFF,0.24))
                fill(edge,Tone(0xFFFFFF,0.56))
            } else {
                fill(top,plank[1].mix(.black,0.06))
                fill(edge,blend([plank[0].mix(.white,0.3),plank[1],plank[2]],pt(0,e),pt(0,e+thick)))
            }
        }
        let tall=h*0.4,wide=min(tall*0.8,w*0.27),floor=upper-ledge*0.3
        box(area(x+w*0.055,floor-tall,wide,tall),s.tile(1),String(f.d/10),tall*0.74,s.ink)
        box(area(x+w*0.073+wide,floor-tall,wide,tall),s.accent,String(f.d%10),tall*0.74,s.accentInk)
        let low=lower-ledge*0.3,q=h*0.2,month=w*0.4
        box(area(x+w*0.055,low-q,month,q),s.tile(2),"THÁNG \(f.m)",min(q*0.46,month*0.17),s.ink)
        let first=x+w*0.485,spine=w*0.042
        for j in 0..<4 {
            let high=q*1.3*(1-0.11*CGFloat((j*2)%3)),t=j%2==1 ? s.accent:s.tile(j),left=first+CGFloat(j)*spine
            let cover=rr(left,low-high,spine-1,high,1.5)
            if t[0].a<1 {fill(cover,t[0])} else {fill(cover,blend([t[0],t[1],t[2]],pt(left,0),pt(left+spine,0)))}
            fill(rr(left+1,low-high*0.82,spine-3,high*0.05,0),mono ? Tone(0xFFFFFF,0.9):s.trim)
        }
        let start=first+spine*4+w*0.025,rest=x+w*0.945-start
        box(area(start,low-q,rest,q),s.accent,f.lunarShort,min(q*0.5,rest*0.27),s.accentInk)
    }

    // MARK: patterns of the second six styles
    private func chance(_ i:Int,_ k:Double)->CGFloat {
        let v=sin(Double(i)*127.1+k*311.7)*43758.5453
        return CGFloat(v-v.rounded(.down))
    }
    func cloth(_ z:CGSize,_ u:CGFloat) {
        let w=z.width,h=z.height
        switch s.pattern {
        case .bloom:
            var leaves=Path(),hearts=Path()
            let many=Int(w*h/(u*u)/2300)
            for i in 0..<max(3,min(90,many)) {
                let x=w*chance(i,1),y=h*chance(i,2),r=(4+6*chance(i,3))*u,turn=Double(chance(i,4))*6.28
                for j in 0..<5 {
                    let t=turn+Double(j)*1.2566
                    leaves.addPath(disc(x+CGFloat(cos(t))*r*0.58,y+CGFloat(sin(t))*r*0.58,r*0.46))
                }
                hearts.addPath(disc(x,y,r*0.2))
            }
            fill(leaves,Tone(0xFFFFFF,0.5))
            fill(hearts,s.trim.fade(0.56))
        case .stripe:
            var p=Path(),x:CGFloat=0
            while x<w {
                p.addRect(area(x,0,13*u,h))
                x+=26*u
            }
            fill(p,Tone(0xFFFFFF,0.15))
        case .bubble:
            var rings=Path(),shine=Path()
            for i in 0..<22 {
                let x=w*chance(i,5),y=h*chance(i,6),grow=pow(Double(chance(i,7)),2.4),r=(2+11*CGFloat(grow))*u
                rings.addPath(disc(x,y,r))
                shine.addPath(oval(x-r*0.5,y-r*0.6,r*0.4,r*0.4))
            }
            line(rings,Tone(0xFFFFFF,0.22),0.9*u)
            fill(shine,Tone(0xFFFFFF,0.28))
        case .dune:
            let x=w*0.5,y=h*0.56,r=min(w,h)*0.42
            fill(disc(x,y,r),blend([Tone(0xFFB366,0.47),Tone(0xFF5E7A,0.22)],pt(0,y-r),pt(0,y+r)))
            var p=Path()
            for i in 0..<6 {
                let n=CGFloat(i)
                p.addRect(area(0,y+r*(0.02+n*0.17),w,r*(0.03+n*0.018)))
            }
            fill(p,s.ground[1].fade(0.44))
        case .cross:
            var p=Path()
            let a=22*u,t=2.4*u
            for i in 0...Int(w/a)+1 {
                for j in 0...Int(h/a)+1 {
                    let x=CGFloat(i)*a+CGFloat(j%2)*a/2,y=CGFloat(j)*a
                    p.move(to:pt(x-t,y))
                    p.addLine(to:pt(x+t,y))
                    p.move(to:pt(x,y-t))
                    p.addLine(to:pt(x,y+t))
                }
            }
            line(p,Tone(0xFFFFFF,0.75),1.3*u)
        case .weave:
            var p=Path(),x = -h
            while x<w {
                p.move(to:pt(x,h))
                p.addLine(to:pt(x+h,0))
                x+=6*u
            }
            line(p,Tone(0xFFFFFF,0.045),1.6*u)
        default:break
        }
    }
}
