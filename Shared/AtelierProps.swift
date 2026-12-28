import SwiftUI
import WidgetKit

struct AtelierPrint:View {
    let name:String
    var body:some View {
        let image=Image(name).resizable()
        if #available(iOS 18.0,*) {image.widgetAccentedRenderingMode(.fullColor).scaledToFit()}
        else {image.scaledToFit()}
    }
}

private struct Vessel:Shape {
    func path(in rect:CGRect)->Path {
        var p=Path()
        let w=rect.width,h=rect.height
        p.move(to:CGPoint(x:0,y:0))
        p.addCurve(to:CGPoint(x:w*0.46,y:h),control1:CGPoint(x:0,y:h*0.61),control2:CGPoint(x:w*0.34,y:h*0.72))
        p.addLine(to:CGPoint(x:w*0.54,y:h))
        p.addCurve(to:CGPoint(x:w,y:0),control1:CGPoint(x:w*0.66,y:h*0.72),control2:CGPoint(x:w,y:h*0.61))
        p.closeSubpath()
        return p
    }
}
struct SandClock:View {
    let fraction:Double
    let side:CGFloat
    private var brass:LinearGradient {
        LinearGradient(colors:[.brown,.yellow,.white,.orange,.brown,.yellow,.brown],startPoint:.leading,endPoint:.trailing)
    }
    private func bulb(_ upper:Bool)->some View {
        let fill=CGFloat(upper ? sqrt(fraction):1-sqrt(fraction))
        return ZStack(alignment:upper ? .bottom:.top) {
            LinearGradient(colors:[.white.opacity(0.03),.white.opacity(0.52),.white.opacity(0.04),.white.opacity(0.13),.white.opacity(0.44)],startPoint:.leading,endPoint:.trailing)
            Rectangle().fill(LinearGradient(colors:[.orange,.yellow,.orange,.brown],startPoint:.leading,endPoint:.trailing))
                .frame(height:side*0.34*fill)
            if !upper && fraction>0 {
                Rectangle().fill(.yellow).frame(width:side*0.015)
            }
        }.frame(width:side*0.45,height:side*0.34).clipShape(Vessel())
            .overlay(Vessel().stroke(.white.opacity(0.68),lineWidth:1))
            .rotationEffect(.degrees(upper ? 0:180))
    }
    private var cap:some View {
        ZStack {
            Capsule().fill(brass).frame(width:side*0.71,height:side*0.095)
            Ellipse().fill(brass).frame(width:side*0.63,height:side*0.085).offset(y:-side*0.052)
            Ellipse().fill(Color.brown.gradient).frame(width:side*0.51,height:side*0.042).offset(y:-side*0.055)
        }
    }
    var body:some View {
        ZStack {
            ForEach([-1,1],id:\.self){index in
                Capsule().fill(brass).frame(width:side*0.046,height:side*0.81)
                    .overlay(Circle().fill(brass).frame(width:side*0.086)).offset(x:CGFloat(index)*side*0.30)
            }
            VStack(spacing:0) {
                cap
                bulb(true)
                bulb(false)
                cap.rotationEffect(.degrees(180))
            }
        }.frame(width:side,height:side).shadow(color:.black.opacity(0.25),radius:4,y:4)
    }
}

struct FlipBoard:View {
    let day:Day
    let finish:Int
    let side:CGFloat
    private var surface:[Color] {
        switch finish {
        case 1:return [.gray,.white,.gray,.black,.gray]
        case 2:return [.white.opacity(0.78),.cyan.opacity(0.30),.white.opacity(0.50)]
        default:return [Color(red:0.39,green:0.18,blue:0.07),.brown,.orange,.brown]
        }
    }
    var body:some View {
        let w=side*0.93,h=side*0.79
        ZStack {
            RoundedRectangle(cornerRadius:side*0.09).fill(LinearGradient(colors:surface,startPoint:.topLeading,endPoint:.bottomTrailing))
                .frame(width:w,height:h).shadow(color:.black.opacity(0.46),radius:4,y:5)
            HStack(spacing:side*0.018) {
                ForEach([0,1],id:\.self){i in
                    ZStack {
                        RoundedRectangle(cornerRadius:side*0.047).fill(Color(white:0.11).gradient)
                        Text(String(i==0 ? day.d/10:day.d%10)).monospacedDigit()
                            .font(.system(size:side*0.57,weight:.bold,design:.rounded)).foregroundStyle(.white)
                            .contentTransition(.numericText()).id(day.id)
                        Rectangle().fill(Color.black.opacity(0.85)).frame(height:side*0.022)
                            .shadow(color:.white.opacity(0.35),radius:0,y:1)
                    }.frame(width:side*0.398,height:side*0.655)
                }
            }
            HStack{
                ForEach(0..<2,id:\.self){i in
                    if i==1 {Spacer()}
                    Capsule().fill(.yellow.gradient).frame(width:side*0.041,height:side*0.14)
                }
            }.frame(width:side*0.86)
        }.frame(width:side,height:side)
    }
}

struct PhotoSprig:Shape {
    func path(in rect:CGRect)->Path {
        var p=Path()
        let w=rect.width,h=rect.height
        p.move(to:CGPoint(x:0,y:h))
        p.addCurve(to:CGPoint(x:w,y:0),control1:CGPoint(x:-w*0.04,y:h*0.19),control2:CGPoint(x:w*0.23,y:-h*0.03))
        p.addCurve(to:CGPoint(x:0,y:h),control1:CGPoint(x:w*1.03,y:h*0.78),control2:CGPoint(x:w*0.78,y:h*1.02))
        p.closeSubpath()
        return p
    }
}
struct AlbumMiniature:View {
    let data:AtelierData
    let side:CGFloat
    var body:some View {
        let width=side*(0.80+min(0.20,CGFloat(data.days)*0.013))
        ZStack {
            AtelierPrint(name:"DeskBonsai").frame(width:width,height:width)
            ForEach(0..<min(6,data.flowers),id:\.self){i in
                let a=Double(i)*1.05
                AtelierPrint(name:"AtBloom").frame(width:width*0.145)
                    .offset(x:width*0.32*CGFloat(cos(a)),y:width*(-0.23+0.17*CGFloat(sin(a))))
            }
            ForEach(Array(data.photos.prefix(4).indices),id:\.self){i in
                if let image=UIImage(data:data.photos[i]) {
                    Image(uiImage:image).resizable().scaledToFill()
                        .frame(width:width*0.29,height:width*0.29).clipShape(PhotoSprig())
                        .overlay(PhotoSprig().stroke(.yellow,lineWidth:1.4))
                        .rotationEffect(.degrees(i%2==0 ? -65:10))
                        .offset(x:width*[-0.22,0.24,0.0,0.11][i],y:width*[-0.16,-0.08,-0.35,0.05][i])
                }
            }
        }.frame(width:side,height:side)
    }
}
