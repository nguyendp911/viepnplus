import SwiftUI
import CoreMotion

struct LocalSky:Decodable {
    struct Reading:Decodable {let temperature_2m,relative_humidity_2m:Double;let weather_code:Int}
    struct Solar:Decodable {let sunrise,sunset:[String]}
    let current:Reading
    let daily:Solar
    var summary:String { String(format:"%.0f°C · Ẩm %.0f%%",current.temperature_2m,current.relative_humidity_2m) }
    var dawn:Int {minutes(daily.sunrise.first,360)}
    var dusk:Int {minutes(daily.sunset.first,1080)}
    private func minutes(_ s:String?,_ fallback:Int)->Int {
        let a = (s ?? "").suffix(5).split(separator:":").compactMap{Int($0)}
        return a.count==2 ? a[0]*60+a[1] : fallback
    }
    static func read(_ city:Int) async -> Self? {
        let coordinates = ["21.03&longitude=105.85","16.05&longitude=108.2","10.78&longitude=106.7"]
        guard coordinates.indices.contains(city),let url = URL(string:"https://api.open-meteo.com/v1/forecast?latitude="+coordinates[city]+"&current=temperature_2m,relative_humidity_2m,weather_code&daily=sunrise,sunset&forecast_days=1&timezone=Asia%2FHo_Chi_Minh") else {return nil}
        do {
            let (data,_) = try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:9))
            return try JSONDecoder().decode(Self.self,from:data)
        }catch{return nil}
    }
}
final class TiltModel:ObservableObject {
    private let manager = CMMotionManager()
    @Published var offset = CGSize.zero
    func update(_ active:Bool) {
        manager.stopDeviceMotionUpdates()
        offset = .zero
        guard active, manager.isDeviceMotionAvailable else{return}
        manager.deviceMotionUpdateInterval = 1.0/24
        manager.startDeviceMotionUpdates(to:.main){[weak self] motion,_ in
            guard let g = motion?.gravity else{return}
            self?.offset = CGSize(width:g.x*10,height:(g.y+0.5)*6)
        }
    }
    deinit {manager.stopDeviceMotionUpdates()}
}
struct Atmosphere:View {
    let day:Day
    let weather:Int?
    let play:Bool
    @StateObject private var tilt = TiltModel()
    @ObservedObject private var power=PowerSense.shared
    @AppStorage("tiltScene") private var useTilt = false
    var body:some View {
        TimelineView(.animation(minimumInterval:1/Double(power.rate(20)),paused:!play)){tick in
            Canvas { ctx,size in
                let t = play ? tick.date.timeIntervalSinceReferenceDate : 4
                let w = Double(size.width),h = Double(size.height)
                let code = weather ?? -1
                if code>=51 && !(71...77).contains(code) && !(85...86).contains(code) {
                    ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.color(.indigo.opacity(0.24)))
                    var rain = Path()
                    for i in 0..<60 {
                        let x = Double(i*73%109)/109*w
                        let y = (Double(i)*0.13+t*1.25).truncatingRemainder(dividingBy:1)*h
                        rain.move(to:CGPoint(x:x,y:y));rain.addLine(to:CGPoint(x:x-3,y:y+10))
                    }
                    ctx.stroke(rain,with:.color(.white.opacity(0.55)),lineWidth:0.8)
                } else if (0...1).contains(code) {
                    let alpha = 0.13+0.06*sin(t)
                    for i in 0..<4 {
                        var ray = Path()
                        let x = w*(0.32+Double(i)*0.17)
                        ray.move(to:CGPoint(x:0.72*w,y:0));ray.addLine(to:CGPoint(x:x,y:h))
                        ray.addLine(to:CGPoint(x:x+15,y:h));ray.closeSubpath()
                        ctx.fill(ray,with:.color(wheat.opacity(alpha)))
                    }
                } else if (2...48).contains(code) {
                    for i in 0...3 {
                        let x = (t*0.025+Double(i)*0.28).truncatingRemainder(dividingBy:1)
                        ctx.fill(Path(ellipseIn:CGRect(x:x*(w+140)-140,y:12+Double(i)*12,width:140,height:16)),with:.color(.white.opacity(0.24)))
                    }
                }
                ctx.translateBy(x:tilt.offset.width,y:tilt.offset.height)
                let snow = day.m==12 || day.m<=2 || (71...77).contains(code) || (85...86).contains(code)
                let color:Color = snow ? .white : (day.m<6 ? .pink : (day.m<9 ? .yellow : .orange))
                for i in 0..<15 {
                    let n = Double(i)
                    let f = (t*0.085+n*0.37).truncatingRemainder(dividingBy:1)
                    var leaf = ctx
                    leaf.translateBy(x:Double(i*47%97)/97*w+11*sin(t+n),y:f*h)
                    leaf.rotate(by:.radians(t+n))
                    leaf.fill(Path(ellipseIn:CGRect(x:0,y:0,width:snow ? 3 : 6,height:3)),with:.color(color.opacity(0.78)))
                }
                if day.lm==1 && day.ld<=3 || day.d==1 && day.m==1 {
                    for k in 0..<3 {
                        let u = (t*0.55+Double(k)*0.33).truncatingRemainder(dividingBy:1)
                        for j in 0..<22 {
                            let angle = Double(j)*Double.pi/11
                            let x = w*(0.2+0.3*Double(k))+cos(angle)*u*45
                            let y = h*0.32+sin(angle)*u*40+u*u*22
                            ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:3,height:3)),with:.color((k==1 ? Color.pink : wheat).opacity(1-u)))
                        }
                    }
                }
            }
        }.onChange(of:play && useTilt,initial:true){_,v in tilt.update(v)}.onDisappear{tilt.update(false)}
    }
}

struct TearSheet:View {
    let day:Day
    let theme:Int
    let shade:Double
    @EnvironmentObject var book:Book
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("motion") var enabled = true
    @State private var offset:CGFloat = 0
    @State private var finishing = false
    private var festive:Bool {day.ld==1 || day.ld==15 || !day.holiday.isEmpty}
    func page(_ d:Day)->some View {
        GeometryReader { g in LunarPaper(x:d,w:g.size.width,h:g.size.height,theme:theme,shade:shade) }
            .frame(height:305).allowsHitTesting(false)
    }
    var body:some View {
        ZStack {
            if offset != 0 {page(Day(day.id+(offset<0 ? 1 : -1)).safe)}
            page(day).rotation3DEffect(.degrees(Double(offset)*0.16),axis:(x:0,y:1,z:0),anchor:offset<0 ? .leading : .trailing)
                .overlay {if festive {FeatherFall()}}
                .offset(x:offset).turnCalendar(day.id)
                .overlay(alignment:.topLeading){
                    Image(systemName:"arrow.left.arrow.right").font(.caption.bold()).padding(7).background(.thinMaterial,in:Capsule()).padding(.top,58).padding(.leading,14).allowsHitTesting(false)
                }
        }.clipShape(Rectangle().inset(by:-16)).contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance:12).onChanged{v in
            if !finishing && enabled && !reduced && abs(v.translation.width)>abs(v.translation.height)*1.5 {offset = v.translation.width}
        }.onEnded{v in
            guard !finishing else{return}
            let dx = v.translation.width
            guard abs(dx)>60,abs(dx)>abs(v.translation.height)*1.5 else {withAnimation(.easeOut(duration:0.2)){offset=0};return}
            let target = Day(day.id+(dx<0 ? 1 : -1)).safe
            if reduced || !enabled {offset=0;book.day=target;return}
            finishing = true
            withAnimation(.easeIn(duration:0.19)){offset = dx<0 ? -460 : 460} completion:{
                book.day=target;offset=0;finishing=false
            }
        })
        .sensoryFeedback(.impact(weight:.light),trigger:day.id){_,_ in enabled && !reduced}
    }
}

struct TiltToggle:View {
    @AppStorage("tiltScene") var on = false
    var body:some View { Toggle("Nghiêng máy để đổi chiều sâu",isOn:$on) }
}
