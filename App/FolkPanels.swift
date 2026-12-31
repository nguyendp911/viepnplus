import SwiftUI

extension Day {
    var monthWord:String {
        let names=["Giêng","Hai","Ba","Tư","Năm","Sáu","Bảy","Tám","Chín","Mười","Mười một","Chạp"]
        return "Tháng "+names[(lm-1)%12]+(leap ? " nhuận":"")
    }
    /// Stops on the way to Tết, soonest first, without those already behind.
    var springRoad:[(name:String,day:Day)] {
        let end=tetDay
        let last=Day(end.id-1)
        let opening=Day(last.month[0])
        return [("Tháng Chạp",opening),("Ông Táo",Day(opening.id+22)),("Tết",end)].filter{$0.1.id>id}.map{(name:$0.0,day:$0.1)}
    }
}

/// Lacquer panel with a double hairline, used by the wallpapers that sit in a frame.
struct Lacquer:ViewModifier {
    let top:Color
    let base:Color
    let shade:Double
    let radius:CGFloat
    func body(content:Content)->some View {
        content
            .background(LinearGradient(colors:[top.opacity(shade),base.opacity(min(1,shade+0.14))],startPoint:.topLeading,endPoint:.bottomTrailing),
                        in:RoundedRectangle(cornerRadius:radius,style:.continuous))
            .overlay {RoundedRectangle(cornerRadius:radius,style:.continuous).strokeBorder(Sheen.gold.opacity(0.58),lineWidth:1)}
            .overlay {RoundedRectangle(cornerRadius:radius-5,style:.continuous).strokeBorder(Sheen.gold.opacity(0.17),lineWidth:0.8).padding(5)}
            .shadow(color:.black.opacity(0.30),radius:16,y:9)
    }
}

/// Wallpaper calendars 4 to 7 and 9 to 14. Everything scales with the width and height chosen in the studio.
struct FolkPanel:View {
    let x:Day
    let mode:Int
    let w,h:CGFloat
    var shade=0.68
    var events:[Reminder]=[]
    var hidden=true
    private var u:CGFloat {min(w/386,h/298)}
    private let gold=Sheen.gold
    private var feast:String {x.holiday.isEmpty ? "Tiết "+x.term:x.holiday}

    var body:some View {
        Group {
            switch mode {
            case 10:wheel
            case 11:lettering
            default:
                VStack(spacing:0) {
                    switch mode {
                    case 4:zodiac
                    case 5:spring
                    case 6:pillars
                    case 7:compass
                    case 12:year
                    case 13:sayings
                    case 14:remembered
                    default:agenda
                    }
                }.padding(.horizontal,25*u).padding(.vertical,22*u).frame(width:w,height:h)
                    .modifier(Lacquer(top:tint.0,base:tint.1,shade:shade,radius:min(w,h)*0.105))
            }
        }.frame(width:w,height:h).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
    }
    private var tint:(Color,Color) {
        switch mode {
        case 4:return (Color(red:0.05,green:0.27,blue:0.25),Color(red:0.015,green:0.10,blue:0.11))
        case 5:return (Color(red:0.50,green:0.07,blue:0.05),Color(red:0.22,green:0.02,blue:0.03))
        case 6:return (Color(red:0.27,green:0.16,blue:0.09),Color(red:0.10,green:0.05,blue:0.03))
        case 7:return (Color(red:0.09,green:0.15,blue:0.32),Color(red:0.03,green:0.05,blue:0.13))
        case 12:return (Color(red:0.05,green:0.13,blue:0.20),Color(red:0.01,green:0.04,blue:0.08))
        case 13:return (Color(red:0.24,green:0.10,blue:0.22),Color(red:0.09,green:0.03,blue:0.10))
        case 14:return (Color(red:0.33,green:0.12,blue:0.07),Color(red:0.13,green:0.03,blue:0.03))
        default:return (Color(red:0.04,green:0.19,blue:0.21),Color(red:0.01,green:0.07,blue:0.09))
        }
    }
    private func text(_ s:String,_ size:CGFloat,_ weight:Font.Weight = .semibold)->some View {
        Text(s).font(.system(size:size*u,weight:weight))
    }
    private func serif(_ s:String,_ size:CGFloat,_ weight:Font.Weight = .bold)->some View {
        Text(s).font(.system(size:size*u,weight:weight,design:.serif))
    }
    private func top(_ a:String,_ b:String)->some View {
        HStack {
            text(a.uppercased(),13.5,.bold).tracking(1.6*u).foregroundStyle(gold)
            Spacer(minLength:8*u)
            text(b,13.5).opacity(0.92)
        }
    }
    private var rule:some View {Rectangle().fill(LinearGradient(colors:[gold.opacity(0.05),gold.opacity(0.6),gold.opacity(0.05)],startPoint:.leading,endPoint:.trailing)).frame(height:1)}
    private func art(_ name:String,_ size:CGFloat)->some View {
        Image(name).resizable().scaledToFit().frame(width:size*u,height:size*u).shadow(color:.black.opacity(0.42),radius:7*u,y:6*u)
    }

    // MARK: Framed

    @ViewBuilder private var zodiac:some View {
        top(weekdays[x.week],x.label)
        Spacer(minLength:0)
        HStack(spacing:20*u) {
            art(x.sign,132).background {Circle().fill(RadialGradient(colors:[gold.opacity(0.34),.clear],center:.center,startRadius:0,endRadius:88*u)).frame(width:176*u,height:176*u)}
            VStack(alignment:.leading,spacing:4*u) {
                text("Ngày con giáp",14).opacity(0.86)
                serif(x.name,38).foregroundStyle(gold)
                text("Âm "+x.lunar+" · "+x.yearName,15)
                text("Hợp \(animals[(x.branch+4)%12]), \(animals[(x.branch+8)%12])  ·  Xung \(animals[(x.branch+6)%12])",14,.medium).opacity(0.88)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
        Spacer(minLength:0)
        rule
        HStack(spacing:0) {
            ForEach(0..<12,id:\.self) {i in
                text(animals[i],i==x.branch ? 11.5:11,i==x.branch ? .heavy:.semibold).fixedSize().foregroundStyle(i==x.branch ? Color(red:0.02,green:0.12,blue:0.12):.white.opacity(0.62))
                    .frame(maxWidth:.infinity).frame(height:23*u)
                    .background {if i==x.branch {Capsule().fill(gold)}}
            }
        }.padding(.top,12*u)
    }
    @ViewBuilder private var spring:some View {
        let end=x.tetDay
        top("Tết "+end.yearName,"Mùng một · "+end.label)
        Spacer(minLength:0)
        HStack(alignment:.center,spacing:13*u) {
            if x.tet==0 {
                VStack(alignment:.leading,spacing:4*u) {
                    serif("Mừng xuân mới",38).foregroundStyle(gold)
                    text("An khang thịnh vượng",17)
                }
            } else {
                serif(String(x.tet),98).tracking(-2*u).fixedSize()
                VStack(alignment:.leading,spacing:3*u) {
                    serif("ngày nữa",24,.semibold)
                    text("để đón xuân sang",14,.medium).opacity(0.88)
                }.fixedSize()
            }
            Spacer(minLength:0)
            art(end.yearSign,88)
        }
        Spacer(minLength:0)
        if x.tet>0 {road} else {rule;serif("Âm \(x.lunar) · \(x.name)",16,.semibold).padding(.top,12*u)}
    }
    private var road:some View {
        let stops=[(name:"Hôm nay",day:x)]+x.springRoad
        return HStack(alignment:.top,spacing:0) {
            ForEach(Array(stops.enumerated()),id:\.offset) {i,stop in
                let last=i==stops.count-1
                VStack(spacing:3*u) {
                    ZStack {
                        HStack(spacing:0) {
                            Rectangle().fill(i==0 ? .clear:gold.opacity(0.45)).frame(height:1.5*u)
                            Rectangle().fill(last ? .clear:gold.opacity(0.45)).frame(height:1.5*u)
                        }
                        BlossomShape().fill(last ? Color(red:1,green:0.56,blue:0.48):(i==0 ? gold:Color(red:0.80,green:0.62,blue:0.40)))
                            .frame(width:(last ? 27:17)*u,height:(last ? 27:17)*u)
                    }.frame(height:28*u)
                    text(stop.name,12.5,.bold)
                    text(i==0 ? "Âm "+x.lunar:"\(stop.day.d)/\(stop.day.m)",12,.medium).opacity(0.76)
                }.frame(maxWidth:.infinity)
            }
        }
    }
    @ViewBuilder private var pillars:some View {
        top("Âm lịch "+x.lunar,weekdays[x.week]+" · "+x.label)
        Spacer(minLength:8*u)
        HStack(spacing:11*u) {
            pillar("NGÀY",x.name,x.sign,true)
            pillar("THÁNG",x.monthName,zodiacArt[(x.lm+1)%12],false)
            pillar("NĂM",x.yearName,x.yearSign,false)
        }
        Spacer(minLength:8*u)
        serif(feast,17,.semibold).foregroundStyle(gold)
    }
    private func pillar(_ caption:String,_ name:String,_ sign:String,_ main:Bool)->some View {
        let words=name.components(separatedBy:" ")
        return VStack(spacing:1*u) {
            text(caption,11.5,.heavy).tracking(1.4*u).opacity(0.75)
            serif(words.first ?? "",25)
            serif(words.last ?? "",25).foregroundStyle(gold)
            art(sign,54).padding(.top,3*u)
        }.padding(.vertical,11*u).frame(maxWidth:.infinity)
            .background(.white.opacity(main ? 0.13:0.06),in:RoundedRectangle(cornerRadius:15*u,style:.continuous))
            .overlay {RoundedRectangle(cornerRadius:15*u,style:.continuous).strokeBorder(gold.opacity(main ? 0.75:0.25),lineWidth:1)}
    }
    @ViewBuilder private var compass:some View {
        top("Ngày "+x.name,"Âm "+x.lunar+" · "+x.label)
        Spacer(minLength:0)
        HStack(spacing:22*u) {
            ZStack {
                HourRing(lucky:x.hours,now:-1,width:9*u).foregroundStyle(gold).padding(20*u)
                ForEach(0..<12,id:\.self) {i in
                    let good=x.hours.contains(i),a=Double(i)*Double.pi/6
                    text(animals[i],11.5,good ? .heavy:.medium).foregroundStyle(good ? gold:.white.opacity(0.6))
                        .offset(x:84*u*CGFloat(sin(a)),y:-84*u*CGFloat(cos(a)))
                }
                VStack(spacing:0) {
                    serif(x.lucky ? "Hoàng đạo":"Hắc đạo",19).foregroundStyle(gold)
                    text("Trực "+x.duty,13).opacity(0.88)
                }.frame(width:96*u)
            }.frame(width:182*u,height:182*u)
            VStack(alignment:.leading,spacing:5*u) {
                text("Giờ tốt",14,.bold).foregroundStyle(gold)
                ForEach(x.hours,id:\.self) {i in
                    HStack(spacing:0) {
                        text(animals[i],15,.bold).frame(width:50*u,alignment:.leading)
                        text(Day.span(i),15,.medium).monospacedDigit().opacity(0.92)
                    }
                }
            }.fixedSize().frame(maxWidth:.infinity,alignment:.leading)
        }
        Spacer(minLength:0)
        serif(feast,16,.semibold)
    }
    /// Every day of the year as a dot, one row for each month. New and full moons stand out in gold.
    @ViewBuilder private var year:some View {
        let span=x.yearSpan
        let start=x.id-span.day+1
        top("Năm "+String(x.y),span.day==span.total ? "Ngày cuối năm":"Còn \(span.total-span.day) ngày")
        Spacer(minLength:7*u)
        VStack(spacing:0) {
            ForEach(0..<12,id:\.self) {i in
                let month=Day(start).shift(i)
                HStack(spacing:0) {
                    text(String(i+1),10.5,.bold).foregroundStyle(month.m==x.m ? gold:.white.opacity(0.6)).frame(width:20*u,alignment:.leading)
                    ForEach(0..<31,id:\.self) {n in dot(Day(month.id+n),n<month.count).frame(maxWidth:.infinity)}
                }.frame(maxHeight:.infinity)
            }
        }
        Spacer(minLength:7*u)
        HStack(spacing:0) {
            serif("Âm \(x.lunar) · \(x.name)",15,.semibold)
            Spacer(minLength:8*u)
            serif("\(span.day*100/span.total)%",15).foregroundStyle(gold)
        }
    }
    @ViewBuilder private func dot(_ d:Day,_ real:Bool)->some View {
        if real {
            let today=d.id==x.id,past=d.id<x.id,moon=d.ld==1 || d.ld==15
            Circle().fill(today ? Color(red:1,green:0.45,blue:0.32):moon ? gold:.white).opacity(today ? 1:past ? 0.88:0.26)
                .frame(width:(today ? 10:6.4)*u,height:(today ? 10:6.4)*u)
        } else {Color.clear.frame(width:1,height:1)}
    }
    @ViewBuilder private var sayings:some View {
        let phrase=KoreanPhrase.forDay(x)
        top(weekdays[x.week],"Âm "+x.lunar+" · "+x.label)
        Spacer(minLength:0)
        Text(proverbs[(x.id+70000)%proverbs.count]).font(.system(size:26*u,weight:.semibold,design:.serif)).italic()
            .multilineTextAlignment(.center).lineLimit(3).foregroundStyle(gold)
        Spacer(minLength:0)
        rule
        VStack(spacing:3*u) {
            text(phrase.hangul,20,.bold)
            text(phrase.translation,14,.medium).opacity(0.86)
        }.padding(.top,12*u)
    }
    private var memories:[LockMoment] {
        LockMoment.make(events,from:x,names:!hidden,limit:3){[4,6].contains($0.mode) ? $0.badge:9}
    }
    @ViewBuilder private var remembered:some View {
        let list=memories
        top("Ngày nhớ","Âm "+x.lunar+" · "+x.label)
        rule.padding(.top,13*u)
        if list.isEmpty {
            Spacer(minLength:0)
            art("Ancestor",74)
            serif("Chưa có ngày nhớ",21,.semibold).padding(.top,8*u)
            Spacer(minLength:0)
        } else {
            ForEach(Array(list.enumerated()),id:\.offset) {i,m in
                let date=Day(m.day)
                HStack(spacing:13*u) {
                    art(["Ancestor","Cake","Rings"][m.kind],46)
                    VStack(alignment:.leading,spacing:2*u) {
                        text(m.title,17,.bold)
                        text("\(weekdays[date.week]), \(date.d)/\(date.m) · Âm \(date.lunar)",13,.medium).opacity(0.8)
                    }
                    Spacer(minLength:0)
                    VStack(spacing:0) {
                        Text(m.day==x.id ? "Nay":String(m.day-x.id)).font(.system(size:27*u,weight:.bold,design:.rounded)).foregroundStyle(gold)
                        text(m.day==x.id ? "":"ngày",11.5).opacity(0.78)
                    }.fixedSize()
                }.frame(maxHeight:.infinity).opacity(i==0 ? 1:0.9)
            }
        }
    }
    private var rows:[(time:Date,item:Reminder)] {
        let now=x.id==Day.today.id ? Date():x.date
        var list:[(time:Date,item:Reminder)]=[]
        for event in events {
            var start=x.id
            for _ in 0..<4 {
                guard Day.range.contains(start),let id=event.nextOpen(Day(start)),Day.range.contains(id) else{break}
                let time=Day(id).date.addingTimeInterval(Double(event.clock*60))
                if time>=now {list.append((time,event))}
                if event.mode==0 {break}
                start=id+1
            }
        }
        return Array(list.sorted{$0.time<$1.time}.prefix(3))
    }
    @ViewBuilder private var agenda:some View {
        let items=rows
        top("Sắp tới","Âm "+x.lunar+" · "+x.label)
        rule.padding(.top,13*u)
        if items.isEmpty {
            Spacer(minLength:0)
            art("Bell",74)
            serif("Chưa có lịch sắp tới",21,.semibold).padding(.top,8*u)
            Spacer(minLength:0)
        } else {
            ForEach(Array(items.enumerated()),id:\.offset) {i,entry in
                let date=Day(entry.time),task=entry.item.category==7
                HStack(spacing:14*u) {
                    VStack(spacing:0) {
                        text(date.id==x.id ? "Hôm nay":"\(weekdays[date.week])",11.5).opacity(0.78)
                        Text(planTime(entry.item.clock)).font(.system(size:23*u,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(gold)
                    }.frame(width:76*u)
                    RoundedRectangle(cornerRadius:2*u).fill(i==0 ? gold:gold.opacity(0.35)).frame(width:3*u,height:38*u)
                    VStack(alignment:.leading,spacing:2*u) {
                        text(hidden ? (task ? "Nhắc việc":"Lịch hẹn"):entry.item.title,17,.bold)
                        text("\(date.d)/\(date.m) · Âm \(date.lunar)",13,.medium).opacity(0.78)
                    }
                    Spacer(minLength:0)
                }.frame(maxHeight:.infinity)
            }
        }
    }

    // MARK: Without a frame

    private var wheel:some View {
        let side=min(w,h)
        let k=side/386
        let count=x.monthDays
        return ZStack {
            Circle().fill(RadialGradient(stops:[.init(color:Sheen.night.opacity(min(0.94,shade+0.14)),location:0),.init(color:Sheen.night.opacity(min(0.9,shade+0.08)),location:0.62),.init(color:Sheen.night.opacity(0),location:1)],
                                         center:.center,startRadius:0,endRadius:side*0.62)).frame(width:side*1.24,height:side*1.24)
            Circle().stroke(gold.opacity(0.42),lineWidth:1).frame(width:276*k,height:276*k)
            ForEach(1...count,id:\.self) {i in
                let today=i==x.ld
                let a=Double(i-1)*2*Double.pi/Double(count)
                ZStack {
                    if today {
                        Circle().fill(Sheen.night).overlay {Circle().strokeBorder(gold,lineWidth:1.8*k)}.frame(width:43*k,height:43*k)
                            .shadow(color:gold.opacity(0.55),radius:8*k)
                    }
                    MoonFace(phase:Day.phase(i,of:count),size:(today ? 30:19.5)*k,dim:0.17).foregroundStyle(Sheen.moon)
                }.offset(x:168*k*CGFloat(sin(a)),y:-168*k*CGFloat(cos(a)))
            }
            VStack(spacing:0) {
                Text(x.monthWord.uppercased()).font(.system(size:14*k,weight:.bold)).tracking(2.2*k).foregroundStyle(gold)
                Text(String(x.ld)).font(.system(size:112*k,weight:.bold,design:.serif)).tracking(-3*k).fixedSize().frame(height:108*k)
                Text("Ngày "+x.name).font(.system(size:21*k,weight:.semibold,design:.serif))
                Text(x.holiday.isEmpty ? "Năm \(x.yearName) · \(x.term)":x.holiday).font(.system(size:14*k,weight:.medium)).opacity(0.9).padding(.top,5*k)
            }.frame(width:226*k)
        }.frame(width:w,height:h)
    }
    private var lettering:some View {
        HStack(alignment:.center,spacing:18*u) {
            Text(String(x.ld)).font(.system(size:196*u,weight:.bold,design:.serif)).tracking(-8*u)
                .foregroundStyle(LinearGradient(colors:[.white,gold],startPoint:.top,endPoint:.bottom)).fixedSize()
            VStack(alignment:.leading,spacing:5*u) {
                serif(x.monthWord,25).lineLimit(1).minimumScaleFactor(0.6)
                text(weekdays[x.week]+", \(x.d)/\(x.m)",16).opacity(0.94)
                Rectangle().fill(gold).frame(width:44*u,height:2).padding(.vertical,6*u)
                text("Ngày "+x.name,15)
                text("Năm "+x.yearName,15).opacity(0.9)
                text(x.holiday.isEmpty ? "Tiết "+x.term:x.holiday,15,.bold).foregroundStyle(gold)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,12*u)
        }.frame(width:w,height:h).shadow(color:.black.opacity(0.45),radius:9*u,y:3*u)
            .background {
                Ellipse().fill(RadialGradient(colors:[Sheen.night.opacity(shade),Sheen.night.opacity(shade*0.7),.clear],center:.center,startRadius:0,endRadius:w*0.66))
                    .frame(width:w*1.32,height:w*1.32).scaleEffect(x:1,y:min(1.2,h/w*1.35))
            }
    }
}
