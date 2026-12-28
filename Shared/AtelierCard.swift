import SwiftUI
import WidgetKit

struct AtelierCopy {
    let caption,title,line,note:String
    let rows:[String]
    init(_ a:String,_ b:String,_ c:String,_ d:String,_ values:[String]){
        caption=a;title=b;line=c;note=d;rows=values
    }
}
struct AtelierCard:View {
    let kind:AtelierKind
    let data:AtelierData
    let date:Date
    let family:WidgetFamily
    var weather:Forecast.Current?
    var mono=false
    private var day:Day {Day(date).safe}
    private var style:AtelierStyle {data.style}
    private var hour:Int {vn.component(.hour,from:date)}
    private var phase:Int {AtelierData.phase(hour)}
    private var season:Int {AtelierData.season(day)}
    private var pet:ViePet {data.pet.at(date)}
    private var small:Bool {family == .systemSmall}
    private var large:Bool {family == .systemLarge}
    private var rain:Bool {(weather?.weather_code ?? 0)>=51}
    private var theme:Int {
        switch kind {
        case .today:return rain ? 6:[0,4,3,1][phase]
        case .tree:return 4
        case .family:return 3
        case .pet:return [0,4,2,1][phase]
        case .sand:return 1
        case .flip:return [3,6,0][style.finish]
        case .season:return [2,0,3,6][season]
        case .reward:return 2
        case .studio:return style.tone
        }
    }
    static let tint:[Color]=[Color(red:0.06,green:0.48,blue:0.44),.indigo,Color(red:0.70,green:0.17,blue:0.29),
                             Color(red:0.74,green:0.37,blue:0.12),Color(red:0.24,green:0.46,blue:0.27),.purple,
                             Color(red:0.34,green:0.45,blue:0.58)]
    static let pens:[Color]=[.white,Color(red:1,green:0.89,blue:0.62),Color(red:0.68,green:1,blue:0.87),Color(red:1,green:0.83,blue:0.91)]
    private var ink:Color {mono ? .primary:Self.pens[kind == .studio ? style.ink:0]}
    private var accent:Color {mono ? .primary:Self.pens[1]}
    var background:some View {
        ZStack {
            Self.tint[theme]
            LinearGradient(colors:[.black.opacity(0.08),.black.opacity(0.64)],startPoint:.topTrailing,endPoint:.bottomLeading)
            RadialGradient(colors:[.white.opacity(0.23),.clear],center:UnitPoint(x:small ? 0.5:0.78,y:0.26),startRadius:0,endRadius:small ? 79:150)
            if kind == .today && rain {
                ForEach(0..<18,id:\.self){i in
                    Capsule().fill(.white.opacity(0.12)).frame(width:1,height:10)
                        .rotationEffect(.degrees(23)).offset(x:CGFloat((i*57)%298-149),y:CGFloat((i*37)%154-77))
                }
            }
        }
    }
    private func stamp(_ e:AtelierMoment)->String {
        let h=vn.component(.hour,from:e.time),m=vn.component(.minute,from:e.time)
        if e.day==day {return planTime(h*60+m)}
        return "\(e.day.d)/\(e.day.m) · "+planTime(h*60+m)
    }
    private var forecast:String {
        if let weather {
            let condition=rain ? "Mưa":(weather.weather_code ?? 0)>1 ? "Nhiều mây":"Trời quang"
            return cities[style.city]+" · \(Int(weather.temperature_2m.rounded()))°C · "+condition
        }
        return cities[style.city]+" · "+day.term
    }
    private var copy:AtelierCopy {
        let lunar="Âm "+day.lunar+" · "+day.name
        let dateLine=weekdays[day.week]+" · "+day.label
        let daily=[dateLine,lunar,"Tiết "+day.term+" · "+day.yearName]
        let r=data.rewards
        switch kind {
        case .today:
            let start=hour>=20 ? Day(day.id+1).date:date
            let next=data.agenda.filter{$0.time>=start}
            let rows=next.prefix(3).map{stamp($0)+"   "+$0.label}
            let heading=hour>=20 ? "Lịch ngày mai":["Buổi sáng","Ban ngày","Chiều tối","Đêm khuya"][phase]
            let end=Day(day.id+(hour>=20 ? 2:1)).date
            if let first=next.first,first.time<end {
                return AtelierCopy(heading,stamp(first),first.label,forecast,rows+[lunar])
            }
            return AtelierCopy(heading,hour>=20 ? Day(day.id+1).label : "\(day.d) tháng \(day.m)",weather == nil ? "Chưa có lịch hẹn":forecast,weather == nil ? forecast:"Chưa có lịch hẹn",rows+daily)
        case .tree:
            return AtelierCopy("Cây kỷ niệm","\(data.flowers) hoa","\(data.photoCount) ảnh và video","\(data.days) ngày ghé cây",["Tưới nước · Bón phân · Dọn lá","Chăm đủ ba việc để nhận thêm hoa","Chạm để xem cây và lá ảnh"])
        case .family:
            let events=data.familyDates(date)
            let first=events.first
            let title=first.map{$0.label+" "+$0.member} ?? (data.personal ? "Gia đình":"Nhà Việt")
            let sub=first.map{$0.day==day ? "Hôm nay":$0.day.label} ?? (data.personal ? "\(data.family.count) thành viên":"Mở để kết nối")
            return AtelierCopy("Nhà gia đình",title,sub,dateLine,events.prefix(3).map{"\($0.day.d)/\($0.day.m)   "+$0.label+" "+$0.member} + ["Chạm để xem từng thành viên"])
        case .pet:
            return AtelierCopy("Nhà thú cưng",pet.name,pet.message,"Cấp \(pet.level) · \(pet.points) tim",["Độ no    \(pet.food)%","Niềm vui    \(pet.joy)%","Năng lượng    \(pet.energy)%"])
        case .sand:
            let (name,end,p)=data.clock(date)
            let left=Int(ceil(max(0,end.timeIntervalSince(date))/60))
            let time=left==0 ? "Đã đến giờ" : left>=1440 ? "\(left/1440) ngày \(left%1440/60) giờ" : "\(left/60)g \(left%60)ph"
            let h=vn.component(.hour,from:end),m=vn.component(.minute,from:end)
            let target=planTime(h*60+m)+" · "+Day(end).label
            return AtelierCopy("Đồng hồ cát",time,name,target,[target,"Đã qua \(Int((1-p)*100))%","Chạm để đổi mốc đếm ngược"])
        case .flip:
            return AtelierCopy(weekdays[day.week],"Tháng \(day.m)",lunar,String(day.y)+" · "+day.term,["Ngày "+day.name,"Tháng "+day.monthName,"Năm "+day.yearName])
        case .season:
            return AtelierCopy("Bốn mùa Việt Nam",["Đào xuân","Sen hạ","Lúa thu","Sương đông"][season],day.term,day.followingTerm.term+" · "+day.followingTerm.label,[dateLine,lunar,"Tiết kế · "+day.followingTerm.term+" "+day.followingTerm.label])
        case .reward:
            let opened=r.claimDay==day.id
            let note=opened ? (r.current.map{AtelierRewards.gifts[$0]} ?? "Đã mở") : "Chạm để mở quà"
            return AtelierCopy("Quà mỗi ngày",note,"\(r.earned.count)/8 huy chương","Chuỗi \(r.streak) ngày",["Đã mở \(r.boxes) hộp quà","Chuỗi dài nhất · \(r.longest) ngày","Đã hoàn thành \(r.tasks) việc"])
        case .studio:
            return AtelierCopy(style.headline.isEmpty ? weekdays[day.week]:style.headline,"\(day.d) tháng \(day.m)",lunar,day.term+" · "+day.yearName,[dateLine,"Tháng "+day.monthName,"Năm "+day.yearName])
        }
    }

    @ViewBuilder private func object(_ side:CGFloat)->some View {
        switch kind {
        case .tree:AlbumMiniature(data:data,side:side)
        case .flip:FlipBoard(day:day,finish:style.finish,side:side)
        case .sand:SandClock(fraction:data.clock(date).2,side:side)
        case .family:
            ZStack(alignment:.bottom) {
                AtelierPrint(name:"AtHouse")
                HStack(spacing:-side*0.07) {
                    ForEach(Array(data.family.prefix(4))){person in
                        AtelierPrint(name:"Folk\(person.face)").frame(width:side*0.30)
                    }
                }
            }.frame(width:side,height:side)
        case .pet:
            let pose=pet.asleep || hour>=22 || hour<5 ? 4:(hour<11 ? 2:hour<17 ? 3:1)
            ZStack {
                AtelierPrint(name:"AtPet").frame(width:side*0.84).offset(x:side*0.07,y:-side*0.06)
                AtelierPrint(name:"Pal3D\(pet.kind)_\(pose)").frame(width:side*0.62).offset(x:-side*0.18,y:side*0.19)
            }.frame(width:side,height:side)
        default:
            ZStack(alignment:.topTrailing) {
                AtelierPrint(name:objectName)
                if kind == .today {
                    Image(systemName:rain ? "cloud.rain.fill":phase==3 ? "moon.stars.fill":"sun.max.fill")
                        .symbolRenderingMode(.multicolor).font(.system(size:side*0.21))
                }
            }.frame(width:side,height:side)
        }
    }
    private var objectName:String {
        switch kind {
        case .studio:return AtelierStyle.art[style.object]
        case .season:return AtelierStyle.art[season]
        case .reward:return data.rewards.claimDay==day.id ? "AtMedal":"AtGift"
        default:return rain ? "AtWinter":["DeskKarst","AtSummer","DeskLanterns","DeskMoon"][phase]
        }
    }
    @ViewBuilder private func title(_ info:AtelierCopy)->some View {
        let end=data.clock(date).1
        if kind == .sand && end>date && end.timeIntervalSince(date)<86400 {
            Text(timerInterval:date...end,countsDown:true,showsHours:true)
                .monospacedDigit().multilineTextAlignment(small ? .center:.leading)
        } else {Text(info.title)}
    }
    private func labels(_ info:AtelierCopy,_ size:CGFloat)->some View {
        VStack(alignment:small ? .center:.leading,spacing:size*(small ? 0.014:0.032)) {
            if !small {caption(info.caption,size)}
            title(info).font(.system(size:size*(small ? 0.14:0.19),weight:.bold,design:.serif))
                .lineLimit(small ? 1:2).minimumScaleFactor(0.54)
            Text(info.line).font(.system(size:size*(small ? 0.083:0.10),weight:.semibold)).lineLimit(small ? 1:2).minimumScaleFactor(0.65)
            if !small {
                Text(info.note).font(.system(size:size*0.082,weight:.medium)).foregroundStyle(ink.opacity(0.87)).lineLimit(2).minimumScaleFactor(0.75)
            }
        }.frame(maxWidth:.infinity,alignment:small ? .center:.leading)
    }
    private func caption(_ text:String,_ size:CGFloat)->some View {
        Text(text.uppercased()).font(.system(size:size*0.072,weight:.heavy,design:.rounded))
            .tracking(0.72).foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.67)
    }
    var body:some View {
        let info=copy
        let reverse=kind == .studio && style.reversed
        GeometryReader {g in
            let s=min(g.size.width/(small ? 1:2.07),g.size.height/(large ? 2.12:1))
            VStack(spacing:0) {
                if small {
                    VStack(spacing:s*0.008){
                        caption(info.caption,s)
                        if reverse {labels(info,s)}
                        object(s*0.52)
                        if !reverse {labels(info,s)}
                    }.padding(.horizontal,s*0.07).multilineTextAlignment(.center)
                } else {
                    HStack(spacing:s*0.05) {
                        if reverse {object(s*0.85)}
                        labels(info,s)
                        if !reverse {object(s*0.85)}
                    }.padding(.horizontal,s*0.10).frame(height:s)
                }
                if large {
                    VStack(alignment:.leading,spacing:0) {
                        Rectangle().fill(ink.opacity(0.22)).frame(height:1)
                        ForEach(Array(info.rows.prefix(3).enumerated()),id:\.offset){i,line in
                            HStack(spacing:9){
                                Circle().fill(accent).frame(width:6,height:6)
                                Text(line).font(.system(size:s*0.094,weight:.medium)).lineLimit(2).minimumScaleFactor(0.72)
                            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                        }
                    }.padding(.horizontal,18).padding(.bottom,12)
                }
            }.frame(width:g.size.width,height:g.size.height)
        }.foregroundStyle(ink).accessibilityElement(children:.combine)
    }
}
