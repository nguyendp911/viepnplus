import SwiftUI

struct LunarPaper:View {
    let x:Day
    let w,h:CGFloat
    let theme:Int
    let shade:Double
    var mode = 8
    var isMonth:Bool { mode == 1 }
    var isBloc:Bool { mode == 3 }
    var u:CGFloat { min(w,h) }
    var accent:Color {
        switch theme {
        case 1:return Color(red:0.58,green:0.085,blue:0.075)
        case 2:return Color(red:0.12,green:0.20,blue:0.39)
        default:return Color(red:0.025,green:0.29,blue:0.26)
        }
    }
    let ink = Color(red:0.08,green:0.17,blue:0.18)
    let red = Color(red:0.74,green:0.135,blue:0.075)
    let gold = Color(red:0.77,green:0.56,blue:0.26)
    let cream = Color(red:1,green:0.984,blue:0.938)
    var radius:CGFloat { u*0.045 }
    private var monthLine:String {
        let tail="  ·  "+x.yearName
        if isBloc {return "Âm "+x.lunar+tail}
        let name=x.leap ? "Tháng \(x.lm) nhuận":"Tháng \(x.lm)"
        return name+tail
    }
    var body:some View {
        ZStack {
            ForEach(1...3,id:\.self) { i in
                RoundedRectangle(cornerRadius:radius)
                    .fill(cream.opacity(0.98))
                    .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(gold.opacity(0.45),lineWidth:0.65))
                    .frame(width:w*(0.945+CGFloat(i)*0.012),height:h*0.915)
                    .offset(y:h*(0.039-CGFloat(i)*0.008))
                    .shadow(color:.black.opacity(0.22),radius:1,y:1)
            }
            VStack(spacing:0) {
                mast
                if isMonth { monthGrid }
                else {
                    dateArt
                    if mode == 2 { simple }
                    else { facts; hours }
                }
            }
            .frame(width:w*0.985,height:h*0.93)
            .background(LinearGradient(colors:[cream,Color(red:0.977,green:0.945,blue:0.865)],startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.white.opacity(0.47),lineWidth:0.8))
            .shadow(color:.black.opacity(0.21),radius:1,y:1)
            HStack(spacing:w*0.088) {
                ForEach(0..<2,id:\.self) { _ in
                    HStack(spacing:u*0.012) { loop; loop }
                }
            }.offset(y:-h*0.445)
        }.frame(width:w,height:h)
        .shadow(color:.black.opacity(0.20),radius:u*0.026,y:u*0.018)
        .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.55)
    }
    var loop:some View {
        ZStack(alignment:.bottom) {
            Circle().fill(.black.opacity(0.68)).frame(width:u*0.033,height:u*0.033)
            Capsule().fill(LinearGradient(colors:[gold,.white,gold,Color.brown],startPoint:.leading,endPoint:.trailing))
                .frame(width:u*0.018,height:h*0.078)
                .padding(.bottom,u*0.008)
        }.shadow(color:.black.opacity(0.35),radius:1,y:1)
    }
    var mast:some View {
        HStack {
            Text(isMonth ? "THÁNG "+String(x.m) : weekdays[x.week].uppercased()).tracking(u*0.004).frame(width:w*0.36,alignment:.leading)
            Spacer(minLength:0)
            Text(isMonth ? String(x.y)+"  ·  "+x.yearName : String(format:"%02d · %02d · %04d",x.d,x.m,x.y)).monospacedDigit()
                .frame(width:w*0.38,alignment:.trailing)
        }.font(.system(size:min(w*0.044,h*0.063),weight:.bold,design:.rounded))
        .foregroundStyle(cream).padding(.horizontal,w*0.048).padding(.top,h*0.017)
        .frame(height:h*0.145)
        .background(LinearGradient(colors:[accent,accent.opacity(0.86),accent],startPoint:.leading,endPoint:.trailing))
        .overlay(alignment:.bottom) { Rectangle().fill(gold).frame(height:1.5) }
    }
    var dateArt:some View {
        ZStack {
            Image("LunarVista").resizable().scaledToFit()
                .frame(width:w*0.985,height:h*0.475,alignment:.bottom)
                .clipped().opacity(0.28+shade*0.4)
                .mask(LinearGradient(colors:[.clear,.black.opacity(0.75),.black],startPoint:.top,endPoint:.bottom))
            VStack(spacing:0) {
                HStack(spacing:w*0.018) {
                    Rectangle().fill(gold).frame(width:w*0.065,height:1)
                    Text(isBloc ? "DƯƠNG LỊCH" : "ÂM LỊCH").tracking(u*0.009)
                    Rectangle().fill(gold).frame(width:w*0.065,height:1)
                }.font(.system(size:u*0.043,weight:.bold)).foregroundStyle(accent)
                Text(String(isBloc ? x.d : x.ld)).font(.system(size:min(h*0.315,w*0.295),weight:.bold,design:.serif))
                    .tracking(-u*0.009).foregroundStyle(red)
                    .frame(width:w*0.47,height:h*0.294)
                    .shadow(color:cream,radius:3)
                Text(monthLine)
                    .font(titleFace(min(w*0.052,h*0.067))).foregroundStyle(ink)
                    .frame(width:w*0.64)
            }.padding(.top,h*0.008)
            .background(RadialGradient(colors:[cream,cream.opacity(0.97),cream.opacity(0)],center:.center,startRadius:0,endRadius:w*0.35))
            Image(x.sign).resizable().scaledToFit()
                .frame(width:u*0.265,height:u*0.265)
                .shadow(color:ink.opacity(0.27),radius:3,y:3).offset(x:w*0.342,y:-h*0.014)
        }.frame(width:w*0.985,height:h*0.475).clipped()
    }
    var facts:some View {
        VStack(spacing:h*0.012) {
            HStack(spacing:0) {
                value("NGÀY",x.name)
                bar
                value("THÁNG",x.monthName)
                bar
                value("TIẾT KHÍ",x.term)
            }
            HStack(spacing:w*0.015) {
                if !x.holiday.isEmpty {
                    Text(x.holiday).foregroundStyle(red).bold().minimumScaleFactor(0.5)
                    Text("•").foregroundStyle(gold)
                }
                Text("Trực "+x.duty+"  ·  "+(x.lucky ? "Hoàng đạo" : "Hắc đạo"))
                    .foregroundStyle(accent)
            }.font(.system(size:min(h*0.047,w*0.039),weight:.medium))
            .frame(width:w*0.90)
        }.frame(width:w*0.94,height:h*0.205)
        .overlay(alignment:.top) { Rectangle().fill(gold.opacity(0.58)).frame(height:0.8) }
    }
    var bar:some View {
        Rectangle().fill(gold.opacity(0.55)).frame(width:0.7,height:h*0.079)
    }
    func value(_ name:String,_ content:String)->some View {
        VStack(spacing:h*0.004) {
            Text(name).font(.system(size:min(w*0.029,h*0.038),weight:.bold))
                .tracking(u*0.003).foregroundStyle(accent)
            Text(content).font(titleFace(min(w*0.045,h*0.055)))
        }.frame(width:w*0.30)
    }
    var hours:some View {
        HStack(spacing:w*0.019) {
            Text("GIỜ TỐT").font(.system(size:min(h*0.041,w*0.032),weight:.heavy)).foregroundStyle(wheat)
            Text(x.hourNames).font(.system(size:min(h*0.05,w*0.042),weight:.semibold))
                .foregroundStyle(cream)
        }.frame(width:w*0.985,height:h*0.105).background(accent)
    }
    var simple:some View {
        VStack(spacing:0) {
            Text(x.name+"   •   "+x.term).font(titleFace(min(w*0.062,h*0.09)))
                .frame(height:h*0.18)
            Text(x.holiday.isEmpty ? "Tháng "+x.monthName : x.holiday)
                .font(.system(size:min(w*0.047,h*0.062),weight:.semibold))
                .foregroundStyle(cream).frame(width:w*0.985,height:h*0.13).background(accent)
        }
    }
    var monthGrid:some View {
        let start = x.first-Day(x.first).week
        let rows = (x.count+Day(x.first).week+6)/7
        let cell = h*0.66/CGFloat(rows)
        let fs = min(cell*0.48,w*0.047)
        return VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self){s in
                    Text(s).font(.system(size:fs*0.71,weight:.bold)).foregroundStyle(s == "CN" ? red : accent).frame(maxWidth:.infinity)
                }
            }.frame(height:h*0.092)
            ForEach(0..<rows,id:\.self) { r in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { c in
                        let a = Day(start+r*7+c)
                        VStack(spacing:0) {
                            Text(String(a.d)).font(.system(size:fs,weight:.semibold)).foregroundStyle(a.id == x.id ? cream : (c == 6 ? red : ink))
                            Text(a.ld==1 ? a.lunar : String(a.ld)).font(.system(size:fs*0.67))
                                .foregroundStyle(a.id == x.id ? cream : (a.festival != nil ? red : accent))
                        }.frame(maxWidth:.infinity).frame(height:cell)
                        .background(a.id == x.id ? red : a.festival != nil ? gold.opacity(0.16) : Color.clear,in:RoundedRectangle(cornerRadius:cell*0.23))
                        .opacity(a.m==x.m ? 1 : 0)
                    }
                }
            }
        }.frame(width:w*0.92,height:h*0.785).background(alignment:.bottom) {
            Image("LunarVista").resizable().scaledToFit().opacity(shade*0.18)
        }
    }
}
