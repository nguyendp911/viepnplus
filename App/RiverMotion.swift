import SwiftUI

enum RiverLight:Int, CaseIterable, Identifiable {
    case automatic, spring, noon, sunset, lantern, stars
    var id:Int {rawValue}
    var name:String {
        switch self {
        case .automatic:return "Theo giờ Việt Nam"
        case .spring:return "Ban mai hoa đào"
        case .noon:return "Nắng trên đồng"
        case .sunset:return "Chiều cánh diều"
        case .lantern:return "Đêm hoa đăng"
        case .stars:return "Trăng trên núi"
        }
    }
    func scene(_ hour:Int)->Self {
        guard self == .automatic else {return self}
        switch hour {
        case 5..<9:return .spring
        case 9..<16:return .noon
        case 16..<19:return .sunset
        case 19..<22:return .lantern
        default:return .stars
        }
    }
    var sky:[Color] {
        let palette:[Int]
        switch self {
        case .spring:palette = [0x997398,0xffaf97,0xffe7ba,0x633e62]
        case .noon:palette = [0x137e9a,0x83dad5,0xffe5a0,0x105c55]
        case .sunset:palette = [0x623867,0xf07354,0xffce71,0x542744]
        case .lantern:palette = [0x151f47,0x504583,0xe99074,0x161636]
        default:palette = [0x061533,0x175286,0x82c8da,0x071a36]
        }
        return palette.map{hex in Color(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255)}
    }
}

struct MotionControls:View {
    @AppStorage("riverScene") private var scene = 0
    @AppStorage("riverDensity") private var density = 1
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            RiverBanner()
            TiltToggle()
            Picker("Phong cảnh",selection:$scene) {
                ForEach(RiverLight.allCases){ s in Text(s.name).tag(s.rawValue) }
            }
            Picker("Mức chuyển động",selection:$density) {
                Text("Nhẹ").tag(0)
                Text("Vừa").tag(1)
                Text("Rực rỡ").tag(2)
            }.pickerStyle(.segmented)
            if reduce {Text("iPhone đang bật Giảm chuyển động. Cảnh sẽ hiển thị tĩnh.").font(.footnote)}
        }.padding(.vertical,5)
    }
}

struct RiverBanner:View {
    var day:Day = .today
    var sky:LocalSky? = nil
    @AppStorage("riverScene") private var choice = 0
    @AppStorage("riverDensity") private var density = 1
    @AppStorage("motion") private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var visible = false
    var body:some View {
        TimelineView(.everyMinute) { tick in
            let option = RiverLight(rawValue:choice) ?? .automatic
            let now = vn.component(.hour,from:tick.date)*60+vn.component(.minute,from:tick.date)
            let dawn = sky?.dawn ?? 360
            let dusk = sky?.dusk ?? 1080
            let style:RiverLight = option != .automatic ? option : (day.lm==8 && day.ld==15 ? .lantern : (now<dawn-30 || now>1320 ? .stars : (now<dawn+130 ? .spring : (now<dusk-75 ? .noon : (now<dusk+30 ? .sunset : .lantern)))))
            let play = enabled && !reduce && visible && phase == .active
            ZStack(alignment:.bottomLeading) {
                RiverPainting(style:style,density:min(2,max(0,density)),play:play)
                    .id(style).transition(.opacity).allowsHitTesting(false).accessibilityHidden(true)
                Atmosphere(day:day,weather:now>=dawn && now<dusk || (sky?.current.weather_code ?? 0)>1 ? sky?.current.weather_code : nil,play:play).allowsHitTesting(false)
                Menu {
                    Picker("Chọn cảnh",selection:$choice) {
                        ForEach(RiverLight.allCases){ scene in Text(scene.name).tag(scene.id) }
                    }
                } label:{
                    HStack(spacing:6) {
                        Image(systemName:option == .automatic ? "clock" : "photo")
                        Text(style.name)
                        Image(systemName:"chevron.down").font(.caption2)
                    }.font(.caption.bold()).foregroundStyle(.white)
                     .padding(.horizontal,11).padding(.vertical,6).background(.black.opacity(0.54),in:Capsule())
                     .frame(minHeight:44).contentShape(Rectangle())
                }.padding(.leading,10).accessibilityLabel("Đổi cảnh · "+style.name)
            }.frame(height:112).clipShape(RoundedRectangle(cornerRadius:18))
                .animation(play ? .easeInOut(duration:0.65) : nil,value:style)
        }.onAppear{visible = true}.onDisappear{visible = false}
    }
}

private struct RiverPainting:View {
    let style:RiverLight
    let density:Int
    let play:Bool
    var body:some View {
        TimelineView(.animation(minimumInterval:density == 0 ? 1.0/12 : 1.0/24,paused:!play)) { tick in
            let time = play ? tick.date.timeIntervalSinceReferenceDate : 18.0
            Canvas { context,size in
                paint(&context,size,time)
            }
        }
    }
    private func paint(_ ctx:inout GraphicsContext,_ size:CGSize,_ t:Double) {
        let w = Double(size.width), h = Double(size.height)
        guard w>0 && h>0 else {return}
        let palette = style.sky
        let dark = palette[3]
        let night = style == .lantern || style == .stars
        let light = night ? Color(red:0.94,green:0.99,blue:1) : Color(red:1,green:0.95,blue:0.70)
        let sun = CGPoint(x:w*0.72,y:h*(style == .sunset ? 0.47 : 0.31))
        let r = h*0.135
        let horizon = h*0.72
        let rect = CGRect(origin:.zero,size:size)
        ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:Array(palette.prefix(3))),startPoint:.zero,endPoint:CGPoint(x:0,y:horizon)))
        ctx.fill(Path(rect),with:.radialGradient(Gradient(colors:[light.opacity(0.67),light.opacity(0)]),center:sun,startRadius:2,endRadius:r*3.4))
        ctx.fill(Path(ellipseIn:CGRect(x:sun.x-r,y:sun.y-r,width:r*2,height:r*2)),with:.color(light))
        if night {
            for i in 0..<(18+15*density) {
                let x = w*Double(i*67%103)/103
                let y = h*Double((i*i*13+7)%67)/120
                let a = 0.51+0.39*sin(t*1.4+Double(i)*7)
                let s:Double = i%6==0 ? 2.2 : 1.2
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:s,height:s)),with:.color(.white.opacity(a)))
            }
        }
        for layer in 0..<3 {
            let f = Double(layer)
            var ridge = Path()
            ridge.move(to:CGPoint(x:0,y:horizon+1))
            for i in 0...120 {
                let x = Double(i)/120
                let height = 0.47+0.093*f
                let wave = 0.076*sin(x*14+f*4)+0.035*cos(x*36+f)
                let valley = 0.14*sin(x * .pi)
                let y = min(0.725,height+wave+valley-0.105)
                ridge.addLine(to:CGPoint(x:w*x,y:h*y))
            }
            ridge.addLine(to:CGPoint(x:w,y:horizon+1))
            ridge.closeSubpath()
            let ink = style == .noon && layer == 1 ? Color(red:0.51,green:0.62,blue:0.19) : dark
            ctx.fill(ridge,with:.color(ink.opacity(0.32+0.27*f)))
            if layer < 2 {
                let dx = sin(t*0.095+f)*w*0.14
                let fog = CGRect(x:w*0.18+dx,y:h*(0.48+f*0.10),width:w*0.56,height:5)
                ctx.fill(Path(ellipseIn:fog),with:.color(light.opacity(0.21)))
            }
        }
        let water = CGRect(x:0,y:horizon,width:w,height:h-horizon)
        ctx.fill(Path(water),with:.linearGradient(Gradient(colors:[palette[2],dark]),startPoint:CGPoint(x:0,y:horizon),endPoint:CGPoint(x:0,y:h)))
        for i in 0..<15 {
            let k = Double(i)
            let x = Double(sun.x)+sin(t*1.55+k*7)*k*0.75
            let length = 5+k*1.8+3*sin(t*1.7+k)
            let bar = CGRect(x:x-length/2,y:horizon+k*1.95,width:length,height:1.1)
            ctx.fill(Path(ellipseIn:bar),with:.color(light.opacity(0.84-k*0.04)))
        }
        if style == .lantern {
            lanterns(&ctx,w,h,t)
        } else if style == .sunset {
            kite(&ctx,w,h,t)
        } else if style == .spring {
            petals(&ctx,w,h,t)
        } else if style == .stars {
            let phase = t.truncatingRemainder(dividingBy:8)/1.65
            if phase < 1 {
                let p = CGPoint(x:w*(0.52-0.29*phase),y:h*(0.33*phase))
                var trail = Path()
                trail.move(to:p)
                trail.addLine(to:CGPoint(x:p.x+44,y:p.y-15))
                ctx.stroke(trail,with:.linearGradient(Gradient(colors:[.white,.clear]),startPoint:p,endPoint:CGPoint(x:p.x+44,y:p.y-15)),lineWidth:1.4)
            }
        }
        if !night {
            for i in 0..<(3+2*density) {
                let k = Double(i)
                let x = ((t*0.038+0.35).truncatingRemainder(dividingBy:1.0))*(w+110)-50-abs(k-3)*14
                let y = h*0.25+(k-3)*6+3*sin(t+k*0.9)
                let lift = 3.4*sin(t*4.8+k)
                var bird = Path()
                bird.move(to:CGPoint(x:x-6,y:y-lift))
                bird.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:x-2,y:y-2))
                bird.addQuadCurve(to:CGPoint(x:x+6,y:y-lift),control:CGPoint(x:x+2,y:y-2))
                ctx.stroke(bird,with:.color(dark),lineWidth:1.2)
            }
        }
    }
    private func lanterns(_ ctx:inout GraphicsContext,_ w:Double,_ h:Double,_ t:Double) {
        for i in 0..<(5+density*3) {
            let k = Double(i)
            let x = w*(0.06+0.88*Double(i*13%23)/23)+5*sin(t*0.6+k)
            let phase = (t*(0.023+0.004*Double(i%3))+k*0.37).truncatingRemainder(dividingBy:1)
            let y = h*(0.94-phase)
            let size = 4+Double(i%3)*1.9
            let glow = CGRect(x:x-3*size,y:y-3*size,width:6*size,height:6*size)
            ctx.fill(Path(ellipseIn:glow),with:.radialGradient(Gradient(colors:[.orange.opacity(0.8),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:3*size))
            let box = CGRect(x:x-size/2,y:y-size*0.7,width:size,height:1.4*size)
            ctx.fill(Path(roundedRect:box,cornerRadius:size*0.3),with:.linearGradient(Gradient(colors:[.red,.orange,wheat]),startPoint:CGPoint(x:x,y:box.minY),endPoint:CGPoint(x:x,y:box.maxY)))
        }
    }
    private func petals(_ ctx:inout GraphicsContext,_ w:Double,_ h:Double,_ t:Double) {
        for i in 0..<(9+8*density) {
            let n = Double(i)
            let f = (t*(0.07+0.012*Double(i%4))+n*0.638).truncatingRemainder(dividingBy:1)
            let x = (n*0.37+f*0.22).truncatingRemainder(dividingBy:1)*w+sin(t+n)*8
            var petal = ctx
            petal.translateBy(x:x,y:h*f)
            petal.rotate(by:.radians(t+n))
            petal.fill(Path(ellipseIn:CGRect(x:-3,y:-1.6,width:6,height:3.2)),with:.color(i%2==0 ? .white.opacity(0.8) : Color(red:1,green:0.63,blue:0.74)))
        }
    }
    private func kite(_ ctx:inout GraphicsContext,_ w:Double,_ h:Double,_ t:Double) {
        let x = 0.29*w+12*sin(t*0.6), y = 0.23*h+6*cos(t*1.3)
        var string = Path()
        string.move(to:CGPoint(x:x,y:y))
        string.addQuadCurve(to:CGPoint(x:0.03*w,y:h*0.65),control:CGPoint(x:x-18,y:h*0.58))
        ctx.stroke(string,with:.color(.white.opacity(0.72)),lineWidth:0.65)
        for side in [-1.0,1.0] {
            var wing = Path()
            wing.move(to:CGPoint(x:x,y:y-9))
            wing.addLine(to:CGPoint(x:x+side*12,y:y))
            wing.addLine(to:CGPoint(x:x,y:y+7))
            wing.closeSubpath()
            ctx.fill(wing,with:.color(side<0 ? vermilion : wheat))
        }
    }
}

private struct DayTurn:ViewModifier {
    let id:Int
    @AppStorage("motion") var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var angle = 0.0
    func body(content:Content)->some View {
        content.rotation3DEffect(.degrees(angle),axis:(x:1,y:0,z:0),anchor:.top,perspective:0.35)
            .onChange(of:id){ old,new in
                guard enabled && !reduce else {angle=0;return}
                angle = new>old ? -32 : 24
                withAnimation(.spring(response:0.48,dampingFraction:0.76)) { angle = 0 }
            }
    }
}

private struct RiseIn:ViewModifier {
    let delay:Double
    @AppStorage("motion") var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var ready = false
    func body(content:Content)->some View {
        let waiting = !ready && enabled && !reduce
        content.opacity(waiting ? 0.5 : 1).offset(y:waiting ? 12 : 0)
            .onAppear {
                withAnimation(.easeOut(duration:0.42).delay(delay)) { ready = true }
            }
    }
}
extension View {
    func turnCalendar(_ day:Int)->some View {modifier(DayTurn(id:day))}
    func riseIntoView(_ delay:Double)->some View {modifier(RiseIn(delay:delay))}
}
struct DoneMedallion:View {
    let done:Bool
    @AppStorage("motion") private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var spread = 1.0
    var body:some View {
        ZStack {
            Image(systemName:done ? "checkmark.circle.fill" : "circle")
                .font(.title2).foregroundStyle(done ? pine : vermilion)
                .scaleEffect(1+sin(.pi*spread)*0.26)
            if done && enabled && !reduce {
                ForEach(0..<10,id:\.self){ i in
                    Capsule().fill(i%2==0 ? wheat : vermilion).frame(width:2.5,height:6)
                        .offset(y:-12-spread*16)
                        .rotationEffect(.degrees(Double(i)*36))
                        .opacity(1-spread)
                }.allowsHitTesting(false)
            }
        }.frame(width:40,height:44).contentShape(Rectangle())
        .onChange(of:done) { _,value in
            if value && enabled && !reduce {
                spread = 0
                withAnimation(.easeOut(duration:0.6)){spread = 1}
            } else { spread = 1 }
        }
        .sensoryFeedback(.success,trigger:done){ _,newValue in newValue && enabled && !reduce }
    }
}
struct DayMeter:View {
    let fraction:Double
    @AppStorage("motion") private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var show = false
    var body:some View {
        let active = enabled && !reduce
        let fill = active && !show ? 0 : fraction
        GeometryReader { geo in
            let position = max(0,geo.size.width-12)*fill
            ZStack(alignment:.leading) {
                Capsule().fill(.white.opacity(0.16)).frame(height:4)
                Capsule().fill(LinearGradient(colors:[.mint,wheat],startPoint:.leading,endPoint:.trailing)).frame(width:position+6,height:4)
                Circle().fill(wheat).frame(width:12,height:12).shadow(color:wheat,radius:4).offset(x:position)
            }.frame(height:12)
        }.frame(height:12).onAppear {
            withAnimation(active ? .easeOut(duration:1.05) : nil){show = true}
        }.accessibilityLabel("Tiến độ ngày").accessibilityValue("\(Int(fraction*100)) phần trăm")
    }
}
