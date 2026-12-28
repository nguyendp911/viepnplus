import SwiftUI

/// Small drawings shared by the lock screen widgets, the home screen cards and the wallpapers.
enum Sheen {
    static let gold=Color(red:1,green:0.867,blue:0.58)
    static let moon=Color(red:1,green:0.925,blue:0.75)
    static let night=Color(red:0.024,green:0.063,blue:0.12)
}
struct MoonShape:Shape {
    let phase:Double
    func path(in rect:CGRect)->Path {
        let r=min(rect.width,rect.height)/2
        let side:CGFloat=phase<=Double.pi ? 1:-1
        let bend=CGFloat(cos(phase))
        var points=[CGPoint]()
        for i in 0...40 {
            let a=CGFloat(i)/40*CGFloat.pi-CGFloat.pi/2
            points.append(CGPoint(x:rect.midX+side*r*cos(a),y:rect.midY+r*sin(a)))
        }
        for i in 0...40 {
            let a=CGFloat.pi/2-CGFloat(i)/40*CGFloat.pi
            points.append(CGPoint(x:rect.midX+side*r*bend*cos(a),y:rect.midY+r*sin(a)))
        }
        var p=Path()
        p.addLines(points)
        p.closeSubpath()
        return p
    }
}
/// The moon as seen on one lunar day. It takes the surrounding text colour, so it stays crisp on the lock screen.
struct MoonFace:View {
    let phase:Double
    let size:CGFloat
    var dim=0.2
    private var fresh:Bool {phase<0.12}
    var body:some View {
        ZStack {
            Circle().fill(.primary).opacity(dim)
            if fresh {Circle().strokeBorder(.primary,lineWidth:max(0.8,size*0.05)).opacity(0.65)}
            else {MoonShape(phase:phase).fill(.primary)}
        }.frame(width:size,height:size).accessibilityHidden(true)
    }
}
struct BlossomShape:Shape {
    func path(in rect:CGRect)->Path {
        let r=min(rect.width,rect.height)/2
        var p=Path()
        for i in 0..<5 {
            let a=CGFloat(i)*2*CGFloat.pi/5
            let c=CGPoint(x:rect.midX+r*0.54*sin(a),y:rect.midY-r*0.54*cos(a))
            p.addEllipse(in:CGRect(x:c.x-r*0.46,y:c.y-r*0.46,width:r*0.92,height:r*0.92))
        }
        p.addEllipse(in:CGRect(x:rect.midX-r*0.3,y:rect.midY-r*0.3,width:r*0.6,height:r*0.6))
        return p
    }
}
/// Twelve two-hour periods around a dial, with midnight at the top.
struct HourRing:View {
    let lucky:[Int]
    let now:Int
    let width:CGFloat
    var body:some View {
        ZStack {
            ForEach(0..<12,id:\.self) {i in
                let center=Double(i)/12
                Circle().inset(by:width*0.75)
                    .trim(from:0.012,to:1.0/12-0.012)
                    .stroke(.primary,style:StrokeStyle(lineWidth:i==now ? width*1.5:width,lineCap:.butt))
                    .rotationEffect(.degrees(center*360-105))
                    .opacity(lucky.contains(i) ? 1:(i==now ? 0.55:0.26))
            }
        }.accessibilityHidden(true)
    }
}
