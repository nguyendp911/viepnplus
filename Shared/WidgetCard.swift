import SwiftUI
import WidgetKit

enum CardKind:String,CaseIterable,Identifiable {
    case day,lunar,month,week,tet,season,moon,animal,hours,target,proverb,weather
    var id:String { rawValue }
    var title:String {
        switch self {
        case .day:return "Ngày âm dương"
        case .month:return "Lịch tháng"
        case .week:return "Lịch tuần"
        case .lunar:return "Âm lịch chi tiết"
        case .tet:return "Đếm ngược Tết"
        case .season:return "Nhị thập tứ tiết khí"
        case .moon:return "Hẹn sóc vọng"
        case .animal:return "Con giáp mỗi ngày"
        case .hours:return "Giờ hoàng đạo"
        case .target:return "Sự kiện riêng"
        case .proverb:return "Tục ngữ"
        case .weather:return "Thời tiết"
        }
    }
    var dedicated:Bool { [.lunar,.season,.animal,.moon].contains(self) }
    var defaultTheme:Int {
        switch self {
        case .lunar,.animal:return 1
        case .moon:return 3
        case .season:return 4
        default:return 0
        }
    }
}

struct WidgetCard:View {
    let kind:CardKind
    let x:Day
    let family:WidgetFamily
    var theme = 0
    var landscape = "TrangAn"
    var serif = true
    var target:Day?
    var event = "Sự kiện"
    var location = ""
    var forecast:String?
    var navigation:AnyView?
    var today:Day = .today
    var mono = false
    var small:Bool {family == .systemSmall}
    var large:Bool {family == .systemLarge}
    var light:Bool {theme == 1}
    var base:Color {mono ? .primary : (light ? Color(red:0.055,green:0.21,blue:0.19) : .white)}
    var gold:Color {mono ? .primary : (light ? Color(red:0.68,green:0.135,blue:0.065) : Color(red:1,green:0.865,blue:0.56))}
    var secondary:Color {base.opacity(light ? 0.83 : 0.86)}
    var ink:Color {Color(red:0.02,green:0.12,blue:0.14)}
    var paper:Color {Color(red:1,green:0.976,blue:0.90)}
    var design:Font.Design {serif ? .serif : .rounded}
    var moon:Day { (0...16).map{Day(x.id+$0)}.first{$0.ld==1 || $0.ld==15} ?? x }
    var festival:String { x.holiday.isEmpty ? x.term : x.holiday }
    var beginning:Int {x.first-Day(x.first).week}
    var rows:Int {(x.count+Day(x.first).week+6)/7}
    var art:String {
        switch kind {
        case .season:return ["Swallow","SolarDay","FullMoon","Tea"][((x.termID+3)%24)/6]
        case .moon:return moon.ld == 1 ? "Crescent" : "FullMoon"
        case .tet:return "Tet"
        case .target:return "Booking"
        case .weather:return "Weather"
        case .proverb:return "Swallow"
        case .lunar,.animal:return x.sign
        default:return x.festival ?? x.sign
        }
    }

    var canvas:some View {
        GeometryReader { p in
            let w = p.size.width
            let h = p.size.height
            ZStack(alignment:.bottom) {
                if light {
                    LinearGradient(colors:[paper,.white,paper],startPoint:.topLeading,endPoint:.bottomTrailing)
                    Image("WidgetVista").resizable().scaledToFit().opacity(kind == .month ? 0.10 : 0.26)
                } else if theme == 0 {
                    let tet = kind == .tet
                    Image(tet ? "TetNight" : landscape).resizable().scaledToFill()
                        .frame(width:w,height:h,alignment:tet ? .trailing : .center)
                        .offset(y:tet ? 0 : -w*0.18)
                    LinearGradient(colors:[.black.opacity(tet ? 0.64 : 0.74),.black.opacity(tet ? 0.04 : 0.18)],startPoint:.leading,endPoint:.trailing)
                    LinearGradient(colors:[.clear,.black.opacity(kind == .month || large ? 0.76 : 0.42)],startPoint:.top,endPoint:.bottom)
                    if tet && (small || large) { Color.black.opacity(0.37) }
                    if kind == .month || kind == .hours || kind == .week {ink.opacity(0.38)}
                } else {
                    let colors:[Color] = theme == 2 ? [Color(red:0.66,green:0.12,blue:0.075),Color(red:0.30,green:0.035,blue:0.055)] : (theme == 3 ? [Color(red:0.18,green:0.25,blue:0.49),Color(red:0.04,green:0.055,blue:0.17)] : [Color(red:0.02,green:0.38,blue:0.32),ink])
                    LinearGradient(colors:colors,startPoint:.topTrailing,endPoint:.bottomLeading)
                    Image("WidgetVista").resizable().scaledToFit().opacity(0.28)
                    if theme == 3 {
                        ForEach(0..<22,id:\.self) { i in
                            Circle().fill(.white.opacity(0.48)).frame(width:i%4 == 1 ? 2 : 1)
                                .position(x:w*CGFloat((i*37+9)%101)/101,y:h*CGFloat((i*23+4)%89)/100)
                        }
                    }
                }
            }.frame(width:w,height:h).clipped()
        }
    }

    var body:some View {
        GeometryReader { geo in
            let side = min(geo.size.width,geo.size.height)
            let inset = side*(large ? 0.056 : 0.086)
            let w = geo.size.width-inset*2
            let h = geo.size.height-inset*2
            VStack(spacing:0) {
                switch kind {
                case .month: month(w,h)
                case .week: week(w,h)
                default:
                    feature(w,large ? h*0.35 : h)
                    if large {
                        Spacer(minLength:0)
                        Rectangle().fill(base.opacity(0.25)).frame(height:0.8)
                        Spacer(minLength:0)
                        grid(w,h*0.575,dual:true)
                    }
                }
            }.frame(width:w,height:h).padding(inset)
        }.font(.system(size:13,weight:.medium)).lineLimit(1)
        .minimumScaleFactor(0.65).foregroundStyle(base)
    }

    @ViewBuilder func feature(_ w:CGFloat,_ h:CGFloat)->some View {
        switch kind {
        case .day,.lunar: dateFace(w,h)
        case .hours: hourFace(w,h)
        case .proverb:
            VStack(alignment:.leading,spacing:4) {
                HStack {
                    Text("LỜI XƯA").font(.system(size:11,weight:.bold)).tracking(1.3).foregroundStyle(gold)
                    Spacer()
                    PrintMark("Swallow",h*0.24)
                }
                Text(proverbs[(x.id+70000)%proverbs.count])
                    .font(.system(size:h*(small ? 0.132 : 0.158),weight:.semibold,design:design)).italic()
                    .lineLimit(small ? 4 : 3).fixedSize(horizontal:false,vertical:false)
                Spacer(minLength:1)
                Text(x.label+"  ·  Âm "+x.lunar).font(.system(size:h*0.092,weight:.medium)).foregroundStyle(secondary)
            }.frame(width:w,height:h,alignment:.leading)
        default: emblem(w,h)
        }
    }
    func dateFace(_ w:CGFloat,_ h:CGFloat)->some View {
        let lunar = kind == .lunar
        let n = lunar ? x.ld : x.d
        return HStack(spacing:0) {
            VStack(alignment:.leading,spacing:0) {
                Text(lunar ? "ÂM LỊCH  •  T\(x.lm)"+(x.leap ? " NHUẬN" : "") : weekdays[x.week].uppercased()+"  •  T\(x.m)")
                    .font(.system(size:h*0.087,weight:.bold)).tracking(0.7).foregroundStyle(gold)
                Spacer(minLength:0)
                HStack(spacing:1) {
                    Text(String(n)).font(.system(size:h*(small ? 0.42 : 0.49),weight:.bold,design:design))
                        .tracking(-1.5).foregroundStyle(lunar ? gold : base).widgetAccentable()
                    Spacer(minLength:1)
                    if small { PrintMark(art,h*0.36) }
                }.frame(height:h*0.46)
                Spacer(minLength:1)
                Text(lunar ? x.name+" · "+x.yearName : "Âm "+x.lunar+" · "+x.name)
                    .font(.system(size:h*0.11,weight:.bold,design:.rounded))
                Text(lunar ? x.label+" · "+x.term : festival)
                    .font(.system(size:h*0.094,weight:.medium)).foregroundStyle(secondary).padding(.top,3)
            }.frame(width:small ? w : w*0.54,alignment:.leading)
            if !small {
                Spacer(minLength:0)
                VStack(spacing:3) {
                    PrintMark(art,h*0.66)
                    Text(lunar ? "Tháng "+x.monthName : x.yearName).font(.system(size:h*0.098,weight:.bold,design:design))
                        .foregroundStyle(light ? base : gold)
                    if lunar { Text(x.lucky ? "Hoàng đạo" : "Hắc đạo").font(.system(size:h*0.084)) }
                }.frame(width:w*0.42)
            }
        }.frame(width:w,height:h)
    }
    var copy:(String,String,String,String) {
        switch kind {
        case .season:
            let next = x.followingTerm
            return ("MÙA "+x.seasonName.uppercased(),x.term,"Tiếp theo · "+next.term,"\(next.d)/\(next.m)  ≈  "+next.crossing)
        case .animal:
            return (small ? "CON GIÁP" : "CON GIÁP  ·  "+x.label,animals[x.branch],x.name+"  ·  Âm "+x.lunar,"Xung "+animals[(x.branch+6)%12]+" · "+x.yearName)
        case .moon:
            return (moon.ld == 1 ? "MÙNG MỘT" : "NGÀY RẰM",distance(moon),moon.label,"Âm "+moon.lunar+"  ·  "+moon.name)
        case .tet:
            let d = Day(x.id+x.tet)
            return ("TẾT "+d.yearName.uppercased(),x.tet == 0 ? "Mừng xuân" : "\(x.tet) ngày","Mùng một Tết",d.label)
        case .weather:
            return (location.uppercased(),forecast ?? "Chưa có dữ liệu",x.label+" · "+x.term,"Open-Meteo")
        default:
            return ("ĐẾM NGƯỢC",target.map { distance($0) } ?? "Chọn ngày",event,target?.label ?? "Sửa widget để đặt ngày")
        }
    }
    func distance(_ d:Day)->String {
        let n = d.id-x.id
        return n == 0 ? "Hôm nay" : (n > 0 ? "Còn \(n) ngày" : "Qua \(-n) ngày")
    }
    func emblem(_ w:CGFloat,_ h:CGFloat)->some View {
        let (label,hero,line,foot) = copy
        let festivalArt = kind == .tet && theme == 0 && !mono
        return ZStack(alignment:.trailing) {
            if !small && !festivalArt { PrintMark(art,min(w*0.36,h*0.89)) }
            VStack(alignment:.leading,spacing:0) {
                HStack(spacing:2) {
                    Text(label).tracking(0.5).font(.system(size:h*0.087,weight:.bold)).foregroundStyle(gold).minimumScaleFactor(0.57)
                    Spacer(minLength:0)
                    if small && !festivalArt {PrintMark(art,h*0.31)}
                }
                Spacer(minLength:1)
                Text(hero).font(.system(size:h*(kind == .weather ? 0.16 : (small ? 0.21 : 0.235)),weight:.bold,design:design))
                    .lineLimit(kind == .weather ? 2 : 1).widgetAccentable()
                if kind == .season {
                    let fraction = CGFloat(x.id-x.termStart.id+1)/CGFloat(x.followingTerm.id-x.termStart.id)
                    Capsule().fill(base.opacity(0.22))
                        .overlay(alignment:.leading) {
                            Capsule().fill(gold).frame(width:(small ? w : w*0.61)*fraction)
                        }.frame(height:4).padding(.vertical,4)
                        .accessibilityLabel("Ngày \(x.id-x.termStart.id+1) của tiết "+x.term)
                }
                Spacer(minLength:1)
                Text(line).font(.system(size:h*0.105,weight:.semibold))
                Text(foot).font(.system(size:h*0.092)).foregroundStyle(secondary).padding(.top,2)
            }.frame(width:small ? w : w*0.61,height:h,alignment:.leading)
            .frame(width:w,alignment:.leading)
        }.frame(width:w,height:h)
    }
    func hourFace(_ w:CGFloat,_ h:CGFloat)->some View {
        VStack(spacing:0) {
            HStack {
                Text("GIỜ HOÀNG ĐẠO").tracking(0.6).foregroundStyle(gold)
                if !small {Spacer();Text(x.name+" · "+x.label)}
            }.font(.system(size:h*0.089,weight:.bold))
            Spacer(minLength:0)
            ForEach(0..<(small ? 2 : 1),id:\.self) { r in
                HStack(spacing:0) {
                    ForEach(0..<(small ? 3 : 6),id:\.self) { c in
                        let i = x.hours[r*3+c]
                        VStack(spacing:2) {
                            PrintMark(zodiacArt[i],small ? h*0.235 : min(w*0.145,h*0.40))
                            if !small {Text(animals[i]).font(.system(size:h*0.10,weight:.bold))}
                            Text("\((i*2+23)%24)–\(i*2+1)h").font(.system(size:h*(small ? 0.081 : 0.087),weight:.medium,design:.rounded))
                        }.frame(maxWidth:.infinity)
                    }
                }.frame(height:h*(small ? 0.41 : 0.76))
            }
        }.frame(width:w,height:h)
    }

    func month(_ w:CGFloat,_ h:CGFloat)->some View {
        VStack(spacing:0) {
            if let navigation, !small {
                navigation.frame(height:large ? h*0.115 : h*0.20)
            } else {
                HStack {
                    Text("Tháng "+String(x.m)).font(.system(size:min(20,h*0.123),weight:.bold,design:design))
                    Spacer()
                    Text(String(x.y)).font(.system(size:min(16,h*0.096),weight:.bold)).foregroundStyle(gold)
                }.frame(height:h*0.16)
            }
            Spacer(minLength:1)
            grid(w,h*(large ? 0.85 : (small ? 0.81 : 0.785)),dual:large)
        }.frame(width:w,height:h)
    }
    func grid(_ w:CGFloat,_ h:CGFloat,dual:Bool)->some View {
        let cell = h/(CGFloat(rows)+0.83)
        let fs = min(w*0.079,cell*(dual ? 0.48 : 0.76),dual ? 16 : 14)
        return VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self) { s in
                    Text(s).font(.system(size:fs*0.83,weight:.bold,design:.rounded))
                        .foregroundStyle(gold).frame(width:w/7)
                }
            }.frame(height:cell*0.83)
            ForEach(0..<rows,id:\.self) { r in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { c in
                        let d = Day(beginning+r*7+c)
                        if d.m == x.m {
                            dayLink(d,width:w/7,height:cell,fs:fs,dual:dual)
                        } else {
                            Color.clear.frame(width:w/7,height:cell)
                        }
                    }
                }
            }
        }.frame(width:w,height:h)
    }
    @ViewBuilder func dayLink(_ d:Day,width:CGFloat,height:CGFloat,fs:CGFloat,dual:Bool)->some View {
        let current = today.id == d.id
        let active = current ? (mono ? Color.primary : .white) : (d.week == 6 ? gold : base)
        let label = VStack(spacing:0) {
            Text(String(d.d)).font(.system(size:fs,weight:current ? .heavy : .semibold,design:.rounded))
                .foregroundStyle(active)
            if dual {
                Text(d.ld == 1 ? d.lunar : String(d.ld))
                    .font(.system(size:fs*0.69,weight:.medium))
                    .foregroundStyle(current ? active : (d.festival != nil ? gold : secondary))
            }
        }.frame(width:width,height:height)
        .background {
            if current {
                RoundedRectangle(cornerRadius:min(height,width)*0.33)
                    .fill(mono ? Color.primary.opacity(0.27) : Color(red:0.78,green:0.16,blue:0.08))
                    .frame(width:min(width*0.94,height*1.5),height:height*0.98)
            } else if d.festival != nil {
                RoundedRectangle(cornerRadius:6).fill(gold.opacity(0.16)).padding(1)
            }
        }.accessibilityLabel(d.label+" âm lịch "+d.lunar)
        if small {label}
        else {Link(destination:URL(string:"viepn://date/\(d.id)")!){label}}
    }
    func week(_ w:CGFloat,_ h:CGFloat)->some View {
        VStack(spacing:0) {
            HStack {
                Text("Tháng \(x.m)").font(.system(size:h*0.14,weight:.bold,design:design))
                Spacer()
                Text(small ? String(x.y) : x.term+"  ·  "+x.yearName).foregroundStyle(gold).font(.system(size:h*0.098,weight:.bold))
            }
            Spacer(minLength:1)
            HStack(spacing:0) {
                ForEach(0..<7,id:\.self) { i in
                    VStack(spacing:3) {
                        Text(i == 6 ? "CN" : "T\(i+2)").font(.system(size:small ? 9 : 12,weight:.bold)).foregroundStyle(gold)
                        dayLink(Day(x.id-x.week+i),width:w/7,height:h*0.34,fs:min(w*0.079,h*0.145),dual:true)
                    }
                }
            }
            Spacer(minLength:1)
            Text(festival).font(.system(size:h*0.10,weight:.semibold))
        }.frame(width:w,height:h)
    }
}

struct LockMini:View {
    let x:Day
    let kind:CardKind
    let family:WidgetFamily
    var target:Day?
    var event = ""
    var weather:String?
    var moon:Day {(0...16).map{Day(x.id+$0)}.first{$0.ld==1 || $0.ld==15} ?? x}
    var info:(String,String,String,String,String) {
        switch kind {
        case .lunar:return (String(x.ld),"T\(x.lm)"+(x.leap ? " N" : ""),x.name,"Th. "+x.monthName,x.yearName)
        case .month,.week:return (String(x.d),"T\(x.m)",weekdays[x.week],"Âm "+x.lunar,x.term)
        case .season:return (String(x.followingTerm.id-x.id),"NGÀY",x.term,x.followingTerm.term,"≈ "+x.followingTerm.crossing+" · \(x.followingTerm.d)/\(x.followingTerm.m)")
        case .animal:return (animals[x.branch],"CHI",x.name,"Xung "+animals[(x.branch+6)%12],x.yearName)
        case .moon:return (String(moon.id-x.id),"NGÀY",moon.ld == 1 ? "Mùng một" : "Ngày rằm",moon.label,"Âm "+moon.lunar)
        case .tet:return (String(x.tet),"NGÀY","Tết "+Day(x.id+x.tet).yearName,Day(x.id+x.tet).label,x.tet == 0 ? "Chúc mừng năm mới" : "Đón xuân")
        case .target:return (target.map{String(abs($0.id-x.id))} ?? "–","NGÀY",event.isEmpty ? "Sự kiện" : event,target?.label ?? "Chọn ngày",target.map{$0.id < x.id ? "Đã qua" : ($0.id == x.id ? "Hôm nay" : "Sắp tới")} ?? "Sửa widget")
        case .weather:return (String(x.d),"T\(x.m)",weather ?? "Thời tiết",x.term,"Open-Meteo")
        case .hours:return ("6","GIỜ","Giờ tốt",x.name,x.lunar)
        case .proverb:return (String(x.d),"T\(x.m)","Lời xưa",proverbs[(x.id+70000)%proverbs.count],x.name)
        default:return (String(x.ld),"T\(x.lm)"+(x.leap ? " N" : ""),weekdays[x.week],x.name,x.yearName)
        }
    }
    var body:some View {
        let (value,unit,title,detail,tail) = info
        Group {
            switch family {
            case .accessoryInline:
                if kind == .hours { Text("Giờ tốt · "+x.hourNames) }
                else if kind == .day || kind == .lunar { Text("Âm "+x.lunar+"  ·  "+x.name) }
                else if kind == .season {Text(x.term+" → "+detail+" · "+value+" ngày")}
                else {Text(title+" · "+detail)}
            case .accessoryCircular:
                ZStack {
                    Circle().strokeBorder(.primary.opacity(0.25),lineWidth:2)
                    Circle().trim(from:0,to:progress).stroke(style:StrokeStyle(lineWidth:2.5,lineCap:.round))
                        .rotationEffect(.degrees(-90)).padding(1.5)
                    VStack(spacing:0) {
                        Text(value).font(.system(size:value.count > 2 ? 16 : 20,weight:.bold,design:.rounded))
                        Text(unit).font(.system(size:9,weight:.heavy))
                    }.padding(5)
                }.widgetLabel {Text(title)}
            default:
                HStack(spacing:7) {
                    VStack(spacing:0) {
                        HStack(spacing:16) {
                            Capsule().frame(width:3,height:7)
                            Capsule().frame(width:3,height:7)
                        }
                        Rectangle().frame(height:1)
                        Text(value).font(.system(size:value.count > 2 ? 17 : 22,weight:.bold,design:.serif)).frame(width:35)
                        Text(unit).font(.system(size:9,weight:.heavy)).tracking(0.4)
                    }.padding(.bottom,4).frame(width:43)
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(lineWidth:1.25).padding(.top,3))
                    VStack(alignment:.leading,spacing:1) {
                        if kind == .hours {
                            ForEach(0..<3,id:\.self) { row in
                                Text(x.hours[(row*2)...(row*2+1)].map{animals[$0]+" \(($0*2+23)%24)–\($0*2+1)"}.joined(separator:"  ")).font(.caption.bold())
                            }
                        } else {
                            Text(title).font(.system(size:15,weight:.bold,design:.rounded))
                            Text(detail).font(.system(size:12,weight:.semibold)).lineLimit(kind == .proverb ? 2 : 1)
                            if kind != .proverb {Text(tail).font(.system(size:11,weight:.medium)).opacity(0.84)}
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }.lineLimit(1).minimumScaleFactor(0.61)
    }
    var progress:Double {
        switch kind {
        case .season:return Double(x.id-x.termStart.id+1)/Double(x.followingTerm.id-x.termStart.id)
        case .moon:return 1-Double(moon.id-x.id)/16
        case .tet:return 1-Double(x.tet)/385
        case .animal:return Double(x.branch+1)/12
        case .month,.week:return Double(x.d)/Double(x.count)
        case .target:return target.map{ 1-min(1,Double(abs($0.id-x.id))/365) } ?? 0
        case .hours:return 1
        default:return Double(x.ld)/Double(Almanac.shared.months[x.row+1][0]-x.month[0])
        }
    }
}
