import SwiftUI

extension Tone {
    var color:Color {Color(.sRGB,red:r,green:g,blue:b,opacity:a)}
}

/// A corner view of solid blocks. x runs right and down, y left and down, z up. One unit is `k` points.
struct Iso {
    let o:CGPoint
    let k:CGFloat
    let c:CGFloat
    let s:CGFloat
    init(_ x:CGFloat,_ y:CGFloat,_ k:CGFloat,_ degrees:CGFloat) {
        o=CGPoint(x:x,y:y)
        self.k=k
        c=cos(degrees * .pi/180)
        s=sin(degrees * .pi/180)
    }
    func at(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat)->CGPoint {CGPoint(x:o.x+(x-y)*c*k,y:o.y+(x+y)*s*k-z*k)}
    /// Lays drawing flat on the top, or against one of the two upright sides.
    func top(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat)->CGAffineTransform {
        let p=at(x,y,z)
        return CGAffineTransform(a:c,b:s,c:-c,d:s,tx:p.x,ty:p.y)
    }
    func left(_ x:CGFloat,_ y:CGFloat,_ z:CGFloat)->CGAffineTransform {
        let p=at(x,y,z)
        return CGAffineTransform(a:c,b:s,c:0,d:1,tx:p.x,ty:p.y)
    }
}

/// Draws solid shapes with light from the upper left. Everything stands still: one picture for each day.
struct CraftPen {
    var c:GraphicsContext
    let s:CraftSkin
    let mono:Bool

    // MARK: paths
    func poly(_ p:[CGPoint],closed:Bool=true)->Path {
        var q=Path()
        q.addLines(p)
        if closed {q.closeSubpath()}
        return q
    }
    func rr(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->Path {
        Path(roundedRect:CGRect(x:x,y:y,width:max(0,w),height:max(0,h)),cornerRadius:max(0,min(r,w/2,h/2)),style:.continuous)
    }
    func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->Path {Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))}
    func disc(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat)->Path {oval(x-r,y-r,2*r,2*r)}

    // MARK: paint
    func blend(_ t:[Tone],_ a:CGPoint,_ b:CGPoint)->GraphicsContext.Shading {
        .linearGradient(Gradient(colors:t.map(\.color)),startPoint:a,endPoint:b)
    }
    func ball(_ t:[Tone],_ p:CGPoint,_ r:CGFloat)->GraphicsContext.Shading {
        .radialGradient(Gradient(colors:t.map(\.color)),center:p,startRadius:0,endRadius:r)
    }
    func fill(_ p:Path,_ t:Tone) {c.fill(p,with:.color(t.color))}
    func fill(_ p:Path,_ g:GraphicsContext.Shading) {c.fill(p,with:g)}
    func line(_ p:Path,_ t:Tone,_ w:CGFloat) {c.stroke(p,with:.color(t.color),style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))}
    func line(_ p:Path,_ g:GraphicsContext.Shading,_ w:CGFloat) {c.stroke(p,with:g,style:StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round))}
    /// Shadow of a shape on what it stands on.
    func soft(_ p:Path,_ dark:Double,_ blur:CGFloat,_ down:CGFloat) {
        if mono || dark<=0 {return}
        var q=c
        q.translateBy(x:0,y:down)
        q.addFilter(.blur(radius:blur))
        q.fill(p,with:.color(.black.opacity(dark)))
    }
    /// Glass and one-colour widgets are see-through, so what a nearer block hides has to be taken away.
    func clear(_ p:Path) {
        var q=c
        q.blendMode = .destinationOut
        q.fill(p,with:.color(.black))
    }
    func with(_ m:CGAffineTransform,_ draw:(CraftPen)->Void) {
        var q=self
        q.c.concatenate(m)
        draw(q)
    }
    func inside(_ p:Path,_ draw:(CraftPen)->Void) {
        var q=self
        q.c.clip(to:p)
        draw(q)
    }

    // MARK: lettering
    private func font(_ size:CGFloat,_ weight:Font.Weight)->Font {
        .system(size:size,weight:weight,design:s.letters == .serif ? .serif:s.letters == .round ? .rounded:.default)
    }
    /// Text whose digits are centred on `y`. `an` is 0 for leading, 1 for trailing. Longer text shrinks to `fit`.
    func text(_ words:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ weight:Font.Weight,_ tone:Tone,_ an:CGFloat=0.5,fit:CGFloat = .infinity) {
        let room=CGSize(width:4000,height:4000)
        func make(_ z:CGFloat)->GraphicsContext.ResolvedText {c.resolve(Text(verbatim:words).font(font(z,weight)).foregroundColor(tone.color))}
        var size=size,line=make(size),box=line.measure(in:room)
        // Small letters are set wider, so one step is not always enough.
        for _ in 0..<3 where box.width>fit {
            size*=fit/box.width*0.995
            line=make(size)
            box=line.measure(in:room)
        }
        var q=c
        if tone.cut {q.blendMode = .destinationOut}
        q.draw(line,at:CGPoint(x:x-box.width*an,y:y-line.firstBaseline(in:box)+size*0.352),anchor:.topLeading)
    }

    /// One line that keeps its size and ends in dots when there is no room.
    func line(_ words:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ weight:Font.Weight,_ tone:Tone,_ an:CGFloat=0,fit:CGFloat) {
        var shown=words
        for _ in 0..<5 {
            let box=c.resolve(Text(verbatim:shown).font(font(size,weight))).measure(in:CGSize(width:4000,height:4000))
            if box.width<=fit*1.06 {break}
            let keep=Int(Double(shown.count)*Double(fit/box.width))-1
            shown=String(shown.prefix(max(1,keep))).trimmingCharacters(in:.whitespaces)+"…"
        }
        text(shown,x,y,size,weight,tone,an,fit:fit)
    }

    // MARK: solids
    /// A block with softened edges and light along its lip.
    func block(_ i:Iso,_ x:CGFloat,_ y:CGFloat,_ z:CGFloat,_ a:CGFloat,_ b:CGFloat,_ h:CGFloat,_ t:[Tone],shade:Double=0.2,r:CGFloat=0.09,lip:Double=0.32) {
        let glass=t[0].a<1
        let round=r*i.k,e=glass ? 0.01:r/2
        let x0=x+e,y0=y+e,x1=x+a-e,y1=y+b-e,z1=z+h
        let top=poly([i.at(x0,y0,z1),i.at(x1,y0,z1),i.at(x1,y1,z1),i.at(x0,y1,z1)])
        let front=poly([i.at(x0,y1,z1),i.at(x1,y1,z1),i.at(x1,y1,z),i.at(x0,y1,z)])
        let flank=poly([i.at(x1,y1,z1),i.at(x1,y0,z1),i.at(x1,y0,z),i.at(x1,y1,z)])
        if mono || glass {[top,front,flank].forEach(clear)}
        if shade>0 {
            soft(poly([i.at(x0,y0,z),i.at(x1,y0,z),i.at(x1+h*0.35,y1,z),i.at(x1,y1,z),i.at(x0,y1,z)]),shade,i.k*0.09,i.k*0.08)
        }
        let low=blend([t[1],glass ? t[1]:t[1].mix(.black,0.16)],i.at(x0,y1,z1),i.at(x0,y1,z))
        let dim=blend([t[2],glass ? t[2]:t[2].mix(.black,0.2)],i.at(x1,y1,z1),i.at(x1,y1,z))
        let lit=blend([glass ? t[0]:t[0].mix(.white,lip),t[0]],i.at(x0,y0,z1),i.at(x1,y1,z1))
        for (shape,paint) in [(front,low),(flank,dim),(top,lit)] {
            fill(shape,paint)
            if !glass && !mono {line(shape,paint,round)}
        }
        if mono {return}
        let rim=s.line ?? Tone(0xFFFFFF,glass ? 0.6:0.5),w=max(0.5,i.k*0.022)
        line(poly([i.at(x0,y1,z1),i.at(x1,y1,z1),i.at(x1,y0,z1)],closed:false),rim,w)
        if s.line != nil {
            line(top,rim,w)
            line(poly([i.at(x1,y1,z1),i.at(x1,y1,z)],closed:false),rim,w)
        }
    }
    /// A tile seen from the front, thick at its lower edge. `d` is that thickness.
    func slab(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ t:[Tone],_ d:CGFloat,shade:Double=0.24) {
        let glass=t[0].a<1
        if shade>0 {
            // Small keys in a grid get a plain shadow. A soft one for each would cost far more than it shows.
            if d>3.6 {soft(rr(x+1,y+d,w-2,h,r),shade,d*1.1+1.5,d*0.7)}
            else if !mono {fill(rr(x+0.5,y+d+1,w-1,h,r),Tone(0,shade*0.55))}
        }
        if mono {fill(rr(x,y+d,w,h,r),t[2])}
        else if !glass {fill(rr(x,y+d,w,h,r),blend([t[2],t[2].mix(.black,0.2)],CGPoint(x:x,y:y+h*0.5),CGPoint(x:x,y:y+h+d)))}
        let face=rr(x,y,w,h,r)
        if mono {
            clear(face)
            fill(face,t[0])
            return
        }
        if glass {fill(face,t[0])}
        else {fill(face,blend([t[0].mix(.white,0.22),t[0],t[0].mix(t[1],0.55)],CGPoint(x:x,y:y),CGPoint(x:x+w*0.25,y:y+h)))}
        line(rr(x+0.6,y+0.6,w-1.2,h-1.2,r-0.6),s.line ?? Tone(0xFFFFFF,glass ? 0.6:0.45),0.9)
    }
    /// A turned disc seen from the front, with a hollow for the lettering.
    func plate(_ cx:CGFloat,_ cy:CGFloat,_ r:CGFloat,_ t:[Tone],_ d:CGFloat) {
        let glass=t[0].a<1
        if !glass {fill(disc(cx,cy+d,r),t[2])}
        if glass {fill(disc(cx,cy,r),t[0])}
        else {fill(disc(cx,cy,r),blend([t[0].mix(.white,0.25),t[0],t[1]],CGPoint(x:cx-r*0.6,y:cy-r),CGPoint(x:cx+r*0.5,y:cy+r)))}
        line(disc(cx,cy,r-0.7),s.line ?? Tone(0xFFFFFF,0.5),1)
    }
}
