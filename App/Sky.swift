import SwiftUI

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
struct Atmosphere:View {
    let day:Day
    let weather:Int?
    let play:Bool
    @ObservedObject private var power=PowerSense.shared
    var body:some View {
        TimelineView(.animation(minimumInterval:1/Double(power.rate(15)),paused:!play)) {tick in
            Canvas { ctx,size in paint(ctx,size,play ? tick.date.timeIntervalSinceReferenceDate : 4) }
        }
    }
    private func paint(_ ctx:GraphicsContext,_ size:CGSize,_ t:Double) {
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
                // Left of the sun and the birds. A still picture shows three bursts at their best, a moving one lets them open and fade.
                let u = play ? (t*0.55+Double(k)*0.33).truncatingRemainder(dividingBy:1) : [0.5,0.72,0.42][k]
                let tone = k==1 ? Color(red:1,green:0.72,blue:0.78) : wheat
                let middle = CGPoint(x:w*(0.14+0.2*Double(k)),y:h*(k==1 ? 0.3 : 0.24))
                for j in 0..<20 {
                    let angle = Double(j)*Double.pi/10, reach = u*(j%2==0 ? 40 : 25), drop = u*u*10
                    let tip = CGPoint(x:Double(middle.x)+cos(angle)*reach,y:Double(middle.y)+sin(angle)*reach+drop)
                    let root = CGPoint(x:Double(middle.x)+cos(angle)*reach*0.3,y:Double(middle.y)+sin(angle)*reach*0.3+drop*0.2)
                    let bright = play ? 1-u : 0.9
                    var ray = Path()
                    ray.move(to:root);ray.addLine(to:tip)
                    ctx.stroke(ray,with:.linearGradient(Gradient(colors:[tone.opacity(0),tone.opacity(bright)]),startPoint:root,endPoint:tip),style:StrokeStyle(lineWidth:1.3,lineCap:.round))
                    ctx.fill(Path(ellipseIn:CGRect(x:tip.x-0.8,y:tip.y-0.8,width:1.6,height:1.6)),with:.color(.white.opacity(bright)))
                }
            }
        }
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
                .overlay {
                    // The sheet turns under a sideways swipe.
                    HStack {Image(systemName:"chevron.compact.left");Spacer();Image(systemName:"chevron.compact.right")}
                        .font(.title2).foregroundStyle(pine.opacity(0.35)).padding(.horizontal,7).allowsHitTesting(false).accessibilityHidden(true)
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
    }
}
