import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// Printed pages are described as a list of drawing steps, so the same page is measured in tests,
// shown on screen and written to PDF. Lengths are PDF points; the origin is the top left of the trimmed page.

func mm(_ n:CGFloat)->CGFloat {n*72/25.4}

struct Ink:Equatable {
    var hex:UInt32
    var alpha:CGFloat=1
    init(_ hex:UInt32,_ alpha:CGFloat=1){self.hex=hex;self.alpha=alpha}
    func faded(_ a:CGFloat)->Ink {Ink(hex,alpha*a)}
}
struct Lettering:Equatable {
    var size:CGFloat
    var weight=0
    var serif=true
    var italic=false
    var track:CGFloat=0
    /// Extra space between lines, in points.
    var lead:CGFloat=0
}
enum PrintAlign {case left,center,right}
enum PictureKey:Hashable {
    case album(UUID),event(UUID),letter(UUID),kin(UUID)
}
/// An outline made of straight and curved pieces.
struct Trace:Equatable {
    enum Step:Equatable {
        case move(CGPoint),line(CGPoint),curve(CGPoint,CGPoint,CGPoint),close
    }
    var steps=[Step]()
    static func rect(_ r:CGRect)->Trace {
        Trace(steps:[.move(CGPoint(x:r.minX,y:r.minY)),.line(CGPoint(x:r.maxX,y:r.minY)),.line(CGPoint(x:r.maxX,y:r.maxY)),.line(CGPoint(x:r.minX,y:r.maxY)),.close])
    }
    static func round(_ r:CGRect,_ radius:CGFloat)->Trace {
        let q=max(0,min(radius,min(r.width,r.height)/2)),k=q*0.4477
        func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y)}
        return Trace(steps:[.move(p(r.minX+q,r.minY)),.line(p(r.maxX-q,r.minY)),.curve(p(r.maxX-k,r.minY),p(r.maxX,r.minY+k),p(r.maxX,r.minY+q)),
            .line(p(r.maxX,r.maxY-q)),.curve(p(r.maxX,r.maxY-k),p(r.maxX-k,r.maxY),p(r.maxX-q,r.maxY)),
            .line(p(r.minX+q,r.maxY)),.curve(p(r.minX+k,r.maxY),p(r.minX,r.maxY-k),p(r.minX,r.maxY-q)),
            .line(p(r.minX,r.minY+q)),.curve(p(r.minX,r.minY+k),p(r.minX+k,r.minY),p(r.minX+q,r.minY)),.close])
    }
    static func circle(_ c:CGPoint,_ r:CGFloat)->Trace {round(CGRect(x:c.x-r,y:c.y-r,width:2*r,height:2*r),r)}
    static func lines(_ points:[CGPoint],closed:Bool=false)->Trace {
        guard let first=points.first else{return Trace()}
        return Trace(steps:[.move(first)]+points.dropFirst().map{.line($0)}+(closed ? [.close]:[]))
    }
    static func + (a:Trace,b:Trace)->Trace {Trace(steps:a.steps+b.steps)}
}
enum Wash:Equatable {
    case flat(Ink)
    /// Top to bottom across the outline.
    case fade(Ink,Ink)
}
enum PrintOp {
    case area(Trace,Wash)
    case stroke(Trace,Ink,CGFloat,[CGFloat])
    case text(String,Lettering,Ink,CGRect,PrintAlign)
    /// Fills the box and crops the rest, centred.
    case picture(PictureKey,CGRect,CGFloat)
    /// Artwork from the app, whole inside the box, or filling it.
    case art(String,CGRect,CGFloat,Bool)

    static func line(_ a:CGPoint,_ b:CGPoint,_ ink:Ink,_ width:CGFloat)->PrintOp {.stroke(.lines([a,b]),ink,width,[])}
}
struct PrintPage {
    var size:CGSize
    var ops=[PrintOp]()
    /// Printed at the foot of the page; covers have none.
    var folio:Int?
}
/// Height and width of wrapped text. The app measures with its real fonts, the tests with a table.
typealias PrintMeasure=(String,Lettering,CGFloat)->CGSize

enum PrintText {
    /// Cuts text into pieces that each fit the given heights; the last height is reused.
    static func split(_ text:String,_ style:Lettering,width:CGFloat,heights:[CGFloat],measure:PrintMeasure)->[String] {
        var rest=Substring(text.trimmingCharacters(in:.whitespacesAndNewlines))
        var parts=[String]()
        while !rest.isEmpty {
            let room=heights[min(parts.count,heights.count-1)]
            if measure(String(rest),style,width).height<=room {parts.append(String(rest));break}
            // Every place where the text may be cut, in order.
            var stops=rest.indices.filter{rest[$0].isWhitespace}
            if stops.isEmpty {stops=Array(rest.indices.dropFirst())}
            var low=0,high=stops.count-1
            while low<high {
                let mid=(low+high+1)/2
                if measure(String(rest[..<stops[mid]]),style,width).height<=room {low=mid} else {high=mid-1}
            }
            guard low<stops.count else{parts.append(String(rest));break}
            let piece=String(rest[..<stops[low]]).trimmingCharacters(in:.whitespacesAndNewlines)
            if !piece.isEmpty {parts.append(piece)}
            let next=rest[stops[low]...].drop{$0.isWhitespace}
            if next.count==rest.count {
                // A single word taller than the page cannot be cut any further.
                parts.append(String(rest));break
            }
            rest=next
        }
        return parts
    }
}

enum Ornament {
    /// Sun and rings of a Đông Sơn drum, drawn as lines so it stays sharp at any size.
    static func drum(_ c:CGPoint,_ r:CGFloat,_ ink:Ink)->[PrintOp] {
        func at(_ radius:CGFloat,_ angle:CGFloat)->CGPoint {CGPoint(x:c.x+radius*cos(angle),y:c.y+radius*sin(angle))}
        let hair=max(0.25,r*0.006)
        var ops=[PrintOp]()
        let star=(0..<28).map{i in at(i%2==0 ? r*0.25:r*0.085,CGFloat(i)*CGFloat.pi/14-CGFloat.pi/2)}
        ops.append(.area(.lines(star,closed:true),.flat(ink)))
        for ring in [0.29,0.32,0.42,0.45,0.63,0.66,0.78,0.81,0.92,0.95,1.0] {ops.append(.stroke(.circle(c,r*CGFloat(ring)),ink,hair,[]))}
        var dots=Trace(),teeth=Trace(),combs=Trace(),birds=Trace()
        for i in 0..<36 {dots=dots+Trace.circle(at(r*0.37,CGFloat(i)*CGFloat.pi/18),r*0.013)}
        for i in 0..<72 {
            let a=CGFloat(i)*CGFloat.pi/36,h=CGFloat.pi/84
            teeth=teeth+Trace.lines([at(r*0.82,a-h),at(r*0.905,a),at(r*0.82,a+h)],closed:true)
        }
        for i in 0..<120 {
            let a=CGFloat(i)*CGFloat.pi/60
            combs=combs+Trace.lines([at(r*0.68,a),at(r*0.76,a)])
        }
        // Lạc birds flying round the drum: beak, crest, wing and long tail.
        for i in 0..<10 {
            let a=CGFloat(i)*CGFloat.pi/5
            func b(_ x:CGFloat,_ y:CGFloat)->CGPoint {at(r*(0.54+y*0.085),a+x*0.235)}
            birds=birds+Trace(steps:[.move(b(-1.12,0.05)),.line(b(-0.62,0.2)),.curve(b(-0.5,0.6),b(-0.3,0.72),b(-0.12,0.95)),
                .curve(b(-0.26,0.55),b(-0.24,0.4),b(-0.12,0.24)),.curve(b(0.02,0.6),b(0.24,0.8),b(0.5,0.85)),.curve(b(0.36,0.5),b(0.36,0.3),b(0.46,0.12)),
                .line(b(1.1,0.22)),.line(b(0.95,-0.06)),.line(b(1.05,-0.32)),.curve(b(0.6,-0.24),b(0.3,-0.3),b(0,-0.3)),
                .curve(b(-0.2,-0.3),b(-0.4,-0.12),b(-0.6,0)),.close])
        }
        ops.append(.area(dots,.flat(ink)))
        ops.append(.area(teeth,.flat(ink)))
        ops.append(.stroke(combs,ink,hair*0.8,[]))
        ops.append(.area(birds,.flat(ink)))
        return ops
    }
    /// Double border with a square fret in each corner.
    static func frame(_ box:CGRect,_ unit:CGFloat,_ ink:Ink)->[PrintOp] {
        let inner=box.insetBy(dx:unit*0.55,dy:unit*0.55)
        var frets=Trace()
        for (sx,sy) in [(CGFloat(1),CGFloat(1)),(-1,1),(1,-1),(-1,-1)] {
            let o=CGPoint(x:sx>0 ? inner.minX:inner.maxX,y:sy>0 ? inner.minY:inner.maxY)
            func p(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:o.x+sx*x*unit,y:o.y+sy*y*unit)}
            frets=frets+Trace.lines([p(0,3.6),p(0.6,3.6),p(0.6,0.6),p(3.6,0.6),p(3.6,0)])
            frets=frets+Trace.lines([p(1.2,3),p(1.2,1.2),p(3,1.2),p(3,2.4),p(1.8,2.4),p(1.8,1.8),p(2.4,1.8)])
            frets=frets+Trace.lines([p(1.2,3),p(2.4,3)])
        }
        return [.stroke(.rect(box),ink,unit*0.17,[]),.stroke(.rect(inner),ink,unit*0.06,[]),.stroke(frets,ink,unit*0.1,[])]
    }
    /// Small lozenge between two lines, used under headings.
    static func rule(_ c:CGPoint,_ width:CGFloat,_ ink:Ink,_ weight:CGFloat=0.7)->[PrintOp] {
        let d=weight*3.4,gap=d*2.6
        return [.line(CGPoint(x:c.x-width/2,y:c.y),CGPoint(x:c.x-gap,y:c.y),ink,weight),.line(CGPoint(x:c.x+gap,y:c.y),CGPoint(x:c.x+width/2,y:c.y),ink,weight),
            .area(.lines([CGPoint(x:c.x-d,y:c.y),CGPoint(x:c.x,y:c.y-d),CGPoint(x:c.x+d,y:c.y),CGPoint(x:c.x,y:c.y+d)],closed:true),.flat(ink))]
    }
}
