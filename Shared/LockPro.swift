import SwiftUI
import WidgetKit

/// Everything one Premium lock screen widget needs besides the time.
struct LockFacts {
    var birth=0
    var text=""
    var since:Day?
    var city=LockCity.seoul
    var spot=0
    var goal=8
    var counts=LockCounts()
    var moments:[LockMoment]?
    var board:PlanBoard?
    /// Whether the small pictures move, and what drifts behind the words.
    var lively=true
    var air:LockFilm?
    /// The real time in a preview that shows another hour.
    var clock:Date?
    static func sample(_ day:Day,_ face:LockFace)->LockFacts {
        var counts=LockCounts()
        counts.cups=[day.id:5]
        counts.habits=["Đi bộ":[6,5,3,2,1].map{day.id-$0}]
        let words=face == .habit ? "Đi bộ":face == .love ? "An và Hà":face == .note ? "Chiều nhớ gọi điện cho mẹ nhé":""
        return LockFacts(birth:1992,text:words,since:Day(day.id-1284),counts:counts,
                         moments:[LockMoment(day:day.id+9,title:"Giỗ ông nội",kind:0),LockMoment(day:day.id+17,title:"Sinh nhật mẹ",kind:1),LockMoment(day:day.id+40,title:"Kỷ niệm ngày cưới",kind:2)],
                         board:.sample(Date()),clock:Date())
    }
}
/// The fourteen Premium widgets under the lock screen clock, drawn in one colour so that iOS can tint them.
struct LockPro:View {
    let face:LockFace
    let now:Date
    let family:WidgetFamily
    var facts=LockFacts()
    private var x:Day {Day(now).safe}
    private var hour:Int {vn.component(.hour,from:now)}
    private var minute:Int {hour*60+vn.component(.minute,from:now)}
    private var born:Bool {(1900...2100).contains(facts.birth)}
    private var habit:String {LockCounts.key(facts.text)}
    private var cups:Int {facts.counts.cups[x.id] ?? 0}
    private func daylight(_ day:Day)->(rise:Double,set:Double) {
        let p=LockSpot.points[min(2,max(0,facts.spot))]
        return day.sun(p.0,p.1)
    }
    private var light:(rise:Double,set:Double) {daylight(x)}
    private var nextSun:String {
        let now=Double(minute)
        if now<light.rise {return LockSpot.clock(light.rise)}
        if now<light.set {return LockSpot.clock(light.set)}
        return LockSpot.clock(daylight(Day(x.id+1).safe).rise)
    }
    /// The next round hundred of days together.
    private var milestone:String {
        guard let n=days else{return "Giữ tiện ích để đặt"}
        if n<0 {return "đến ngày hẹn"}
        let rest=100-n%100
        return "Còn \(rest) ngày tới \(n+rest)"
    }
    private var home:String {String(format:"%02d:%02d",hour,minute%60)}
    private var phrase:KoreanPhrase {KoreanPhrase.forDay(x)}
    private var days:Int? {facts.since.map{x.id-$0.id}}
    private var coming:[LockMoment] {(facts.moments ?? []).filter{$0.day>=x.id}}
    private var next:PlanRow? {facts.board?.upcoming(now).first}
    private var left:Int {(facts.board?.on(x) ?? []).filter{!$0.done}.count}
    private func when(_ r:PlanRow)->String {
        let gap=r.day-x.id
        return (gap==0 ? "":gap==1 ? "Mai ":CraftFacts.short[Day(r.day).week]+" ")+r.clock
    }
    private func wait(_ day:Int)->String {day==x.id ? "hôm nay":"\(day-x.id) ngày"}

    var body:some View {
        Group {
            switch family {
            case .accessoryInline:Text(inline)
            case .accessoryCircular:
                tap {
                    GeometryReader {g in
                        let side=min(g.size.width,g.size.height)
                        dial(side/62).frame(width:side,height:side).frame(width:g.size.width,height:g.size.height)
                    }.lineLimit(1).minimumScaleFactor(0.55)
                }
            default:
                tap {
                    GeometryReader {g in
                        ZStack {
                        behind(g.size)
                        strip(min(g.size.width/160,g.size.height/68))
                            .frame(width:g.size.width,height:g.size.height,alignment:.leading)
                        }
                    }.lineLimit(1).minimumScaleFactor(0.65)
                }
            }
        }
    }
    /// Water and habits answer to a touch, the others open the app.
    @ViewBuilder private func tap<V:View>(@ViewBuilder _ content:()->V)->some View {
        let drawn=content().accessibilityElement(children:.ignore).accessibilityLabel(inline)
        switch face {
        case .water:Button(intent:DrinkWater()) {drawn.contentShape(Rectangle())}.buttonStyle(.plain).accessibilityHint("Thêm một ly")
        case .habit:Button(intent:TickHabit(habit)) {drawn.contentShape(Rectangle())}.buttonStyle(.plain).accessibilityHint("Đánh dấu hôm nay")
        case .focus:Button(intent:StartLockTimer(0)) {drawn.contentShape(Rectangle())}.buttonStyle(.plain).accessibilityHint("Bắt đầu đếm ngược")
        case .tasks:
            if let r=next {Button(intent:TickPlan(r.id)) {drawn.contentShape(Rectangle())}.buttonStyle(.plain).accessibilityHint("Đánh dấu xong")} else {drawn}
        default:drawn
        }
    }
    var inline:String {
        switch face {
        case .age:
            guard born else{return "Nhập năm sinh để xem giờ tốt"}
            guard let next=LockSpot.next(x,hour,facts.birth) else{return "Giờ hợp tuổi"}
            return "Giờ tốt kế: \(animals[next.chi]) \(Day.span(next.chi))"+(next.tomorrow ? " mai":"")
        case .path:return "Hỷ thần \(x.joy) · Tài thần \(x.direction)"
        case .family:
            guard let m=coming.first else{return "Chưa có ngày nhớ"}
            return m.title+" · "+wait(m.day)
        case .water:return "Nước \(cups)/\(facts.goal) ly"
        case .habit:return habit+" · \(facts.counts.streak(habit,on:x.id)) ngày liền"
        case .sun:return "Mọc \(LockSpot.clock(light.rise)) · Lặn \(LockSpot.clock(light.set))"
        case .year:
            let y=x.yearSpan
            return y.day==y.total ? "Ngày cuối năm \(String(x.y))":"Năm \(String(x.y)) còn \(y.total-y.day) ngày"
        case .world:return "VN \(home) · \(facts.city.title) \(facts.city.clock(now))"
        case .love:
            guard let n=days else{return "Chọn ngày bắt đầu"}
            return n<0 ? "Còn \(-n) ngày nữa":"Bên nhau \(n) ngày"
        case .korean:return phrase.hangul
        case .note:return facts.text.isEmpty ? "Giữ tiện ích để viết lời nhắn":facts.text
        case .tasks:
            guard let r=next else{return facts.board==nil ? "Mở ViePN Plus một lần":"Không còn việc sắp tới"}
            return when(r)+" "+r.title
        case .focus:return "Tập trung 25 phút"
        case .term:return "\(x.term) · còn \(x.nextTerm.days) ngày"
        }
    }
    private func word(_ s:String,_ size:CGFloat,_ weight:Font.Weight = .bold)->some View {
        Text(s).font(.system(size:size,weight:weight,design:.rounded))
    }
    private func serif(_ s:String,_ size:CGFloat)->some View {
        Text(s).font(.system(size:size,weight:.bold,design:.serif)).widgetAccentable()
    }
    private func small(_ s:String,_ u:CGFloat)->some View {
        Text(s).font(.system(size:11.5*u,weight:.medium)).opacity(0.9)
    }

    // MARK: Moving parts

    private func live(_ film:LockFilm,_ side:CGFloat)->some View {LivePicture(film:film,side:side,clock:facts.clock ?? now,moves:facts.lively)}
    /// The first of the coming days: a flame for the dead, a heart for the couple.
    @ViewBuilder private func sign(_ kind:Int,_ side:CGFloat)->some View {
        if kind==0 {live(.flame,side)}
        else if kind==2 {live(.heart,side)}
        else {icon("birthday.cake.fill",side*0.78).frame(width:side,height:side)}
    }
    private var level:CGFloat {CGFloat(min(1,Double(cups)/Double(max(1,facts.goal))))}
    @ViewBuilder private func behind(_ size:CGSize)->some View {
        if face == .water {
            // The water stands as high as the glasses that were drunk.
            let side=max(size.height,size.width/2)
            live(.wave,side).frame(width:size.width,height:size.height,alignment:.top)
                .offset(y:size.height*0.86*(1-level)).opacity(cups>0 ? 0.24:0).frame(width:size.width,height:size.height).clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
        } else if let film=facts.air,facts.lively {
            LiveAir(film:film,size:size,clock:facts.clock ?? now).opacity(0.30)
        }
    }

    // MARK: Round

    private func plate()->some View {Circle().fill(.primary).opacity(0.18)}
    private func ring(_ value:Double,_ u:CGFloat)->some View {
        ZStack {
            Circle().inset(by:2.5*u).stroke(.primary,lineWidth:4*u).opacity(0.26)
            Circle().inset(by:2.5*u).trim(from:0,to:min(1,max(0.012,value)))
                .stroke(.primary,style:StrokeStyle(lineWidth:4*u,lineCap:.round)).rotationEffect(.degrees(-90)).widgetAccentable()
        }
    }
    private func icon(_ name:String,_ size:CGFloat)->some View {Image(systemName:name).font(.system(size:size,weight:.semibold))}
    private func needle(_ side:CGFloat)->some View {
        ZStack {
            Circle().strokeBorder(.primary,lineWidth:side*0.045).opacity(0.4)
            ForEach(0..<8,id:\.self) {i in
                Capsule().fill(.primary).frame(width:side*0.04,height:side*(i%2==0 ? 0.12:0.07)).opacity(i%2==0 ? 0.9:0.5)
                    .offset(y:-side*0.4).rotationEffect(.degrees(Double(i)*45))
            }
            live(.needle,side*0.52)
                .rotationEffect(.degrees(LockSpot.angle(x.joy))).widgetAccentable()
        }.frame(width:side,height:side)
    }
    @ViewBuilder private func dial(_ u:CGFloat)->some View {
        switch face {
        case .age:
            let next=born ? LockSpot.next(x,hour,facts.birth):nil
            ZStack {
                HourRing(lucky:born ? personalHours(x,facts.birth):[],now:Day.chi(hour),width:4.4*u)
                VStack(spacing:-1*u) {
                    word(next.map{animals[$0.chi]} ?? "Tuổi",18*u,.heavy)
                    word(next.map{Day.span($0.chi)} ?? "nhập năm",9.5*u)
                }.frame(width:42*u)
            }
        case .path:
            VStack(spacing:1*u) {
                needle(43*u)
                word(x.joy,10.5*u,.heavy)
            }
        case .family:
            let next=coming.first
            ZStack {
                plate()
                VStack(spacing:0) {
                    sign(next?.kind ?? 0,20*u).frame(height:19*u)
                    word(next.map{$0.day==x.id ? "Nay":String($0.day-x.id)} ?? "–",20*u,.heavy)
                    word("ngày",9*u).opacity(next?.day==x.id ? 0:1)
                }
            }
        case .water:
            ZStack {
                live(.wave,54*u).frame(width:54*u,height:54*u).offset(y:54*u*0.88*(1-level)).opacity(cups>0 ? 0.34:0).clipShape(Circle())
                ring(Double(cups)/Double(max(1,facts.goal)),u)
                VStack(spacing:0) {
                    icon(cups>=facts.goal ? "checkmark":"drop.fill",13*u).frame(height:16*u)
                    word("\(cups)/\(facts.goal)",15*u,.heavy)
                }.frame(width:44*u)
            }
        case .habit:
            let done=facts.counts.done(habit,on:x.id)
            ZStack {
                plate()
                if done {Circle().inset(by:1.5*u).stroke(.primary,lineWidth:3*u)} else {live(.orbit,62*u)}
                VStack(spacing:0) {
                    icon(done ? "checkmark":"circle.dashed",18*u).frame(height:22*u)
                    word("\(facts.counts.streak(habit,on:x.id)) ngày",10.5*u,.heavy)
                }.frame(width:48*u)
            }
        case .sun:
            let up=Double(minute)<light.rise,down=Double(minute)>=light.set
            ZStack {
                ring((Double(minute)-light.rise)/max(1,light.set-light.rise),u).opacity(up || down ? 0.5:1)
                VStack(spacing:0) {
                    if up || down {icon("moon.stars.fill",15*u).frame(height:20*u)} else {live(.rays,22*u).frame(height:20*u)}
                    word(nextSun,13*u,.heavy)
                }.frame(width:45*u)
            }
        case .year:
            let y=x.yearSpan
            ZStack {
                ring(Double(y.day)/Double(y.total),u)
                VStack(spacing:-1*u) {
                    word("\(y.day*100/y.total)%",16*u,.heavy)
                    word(String(x.y),10*u)
                }.frame(width:44*u)
            }
        case .world:
            ZStack {
                plate()
                live(.orbit,62*u)
                VStack(spacing:0) {
                    word(facts.city.title,9.5*u).frame(width:46*u)
                    word(facts.city.clock(now),17*u,.heavy).monospacedDigit()
                    word(["hôm qua","cùng ngày","ngày mai"][min(2,max(0,facts.city.dayGap(now)+1))],8.5*u).opacity(0.85)
                }
            }
        case .love:
            ZStack {
                live(.heart,62*u).opacity(0.30)
                VStack(spacing:-2*u) {
                    word(days.map{String(abs($0))} ?? "–",abs(days ?? 0)>9999 ? 13*u:18*u,.heavy)
                    word("ngày",9.5*u)
                }.frame(width:42*u).offset(y:-2*u)
            }
        case .korean:
            ZStack {
                plate()
                live(.orbit,62*u)
                VStack(spacing:0) {
                    word("한",27*u,.heavy)
                    word("mỗi ngày",9*u)
                }
            }
        case .note:
            ZStack {
                plate()
                live(.orbit,62*u)
                if facts.text.isEmpty {icon("square.and.pencil",22*u)}
                else {
                    Text(facts.text).font(.system(size:12*u,weight:.bold,design:.serif)).multilineTextAlignment(.center)
                        .lineLimit(3).minimumScaleFactor(0.6).frame(width:46*u,height:42*u)
                }
            }
        case .tasks:
            ZStack {
                plate()
                VStack(spacing:0) {
                    icon(next==nil ? "checkmark":"checklist",16*u).frame(height:20*u)
                    word(next.map(when) ?? "Trống",14*u,.heavy)
                    word(left>0 ? "\(left) việc":"hôm nay",9*u).opacity(0.85)
                }.frame(width:48*u)
            }
        case .focus:
            ZStack {
                ring(25.0/60,u)
                VStack(spacing:0) {
                    icon("play.fill",15*u).frame(height:19*u)
                    word("25 phút",11*u,.heavy)
                }.frame(width:45*u)
            }
        case .term:
            let n=x.nextTerm.days,gone=x.termDay
            ZStack {
                ring(Double(gone)/Double(max(1,gone+n)),u)
                VStack(spacing:0) {
                    Text(x.term).font(.system(size:12.5*u,weight:.heavy,design:.serif)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    word("còn \(n)n",9*u).opacity(0.85)
                }.frame(width:44*u)
            }
        }
    }

    // MARK: Wide

    private func header(_ a:String,_ b:String,_ u:CGFloat)->some View {
        HStack(alignment:.firstTextBaseline,spacing:6*u) {
            Text(a).font(.system(size:13.5*u,weight:.bold))
            Spacer(minLength:0)
            Text(b).font(.system(size:12*u,weight:.semibold)).opacity(0.86)
        }
    }
    @ViewBuilder private func strip(_ u:CGFloat)->some View {
        switch face {
        case .age:
            let good=born ? personalHours(x,facts.birth):[]
            let chi=Day.chi(hour)
            VStack(alignment:.leading,spacing:4*u) {
                header(born ? "Tuổi "+lunarYearName(facts.birth):"Giờ hợp tuổi",born ? (good.contains(chi) ? "Giờ tốt":"Giờ "+animals[chi]):"",u)
                HStack(alignment:.bottom,spacing:3*u) {
                    ForEach(0..<12,id:\.self) {i in
                        let fit=good.contains(i)
                        VStack(spacing:2*u) {
                            if i==chi {Circle().fill(.primary).frame(width:4.5*u,height:4.5*u)}
                            RoundedRectangle(cornerRadius:3*u).fill(.primary).frame(height:(fit ? 20:10)*u)
                                .opacity(i==chi ? 1:(fit ? 0.78:0.28))
                        }
                    }
                }.frame(height:27*u,alignment:.bottom)
                small(born ? inline:"Giữ tiện ích để nhập năm sinh",u)
            }
        case .path:
            HStack(spacing:10*u) {
                needle(54*u)
                VStack(alignment:.leading,spacing:2*u) {
                    small("Hỷ thần",u)
                    serif(x.joy,18*u)
                    small("Tài thần \(x.direction) · Trực \(x.duty)",u)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        case .family:
            if coming.isEmpty {
                VStack(alignment:.leading,spacing:3*u) {
                    serif("Ngày nhớ",17*u)
                    small(facts.moments==nil ? "Mở ViePN Plus một lần":"Thêm ngày giỗ, sinh nhật",u)
                    small(facts.moments==nil ? "để đưa ngày nhớ lên đây":"trong Kế hoạch",u)
                }
            } else {
                VStack(spacing:0) {
                    ForEach(Array(coming.prefix(3).enumerated()),id:\.offset) {i,m in
                        HStack(spacing:6*u) {
                            if i==0 {sign(m.kind,16*u)}
                            else {icon(["flame.fill","birthday.cake.fill","heart.fill"][m.kind],10.5*u).frame(width:16*u)}
                            Text(m.title).font(.system(size:13*u,weight:i==0 ? .bold:.medium))
                            Spacer(minLength:0)
                            word(m.day==x.id ? "nay":"\(m.day-x.id) ngày",11.5*u).opacity(0.85)
                        }.frame(maxHeight:.infinity).opacity(i==0 ? 1:0.86)
                    }
                }.privacySensitive()
            }
        case .water:
            VStack(alignment:.leading,spacing:5*u) {
                header("Uống nước","\(cups)/\(facts.goal) ly",u)
                HStack(spacing:3*u) {
                    ForEach(0..<facts.goal,id:\.self) {i in
                        Image(systemName:i<cups ? "drop.fill":"drop").font(.system(size:(facts.goal>10 ? 11:15)*u,weight:.semibold))
                            .opacity(i<cups ? 1:0.42).frame(maxWidth:.infinity)
                    }
                }.frame(height:20*u).widgetAccentable()
                small(cups>=facts.goal ? "Đủ nước hôm nay rồi":"Chạm để thêm một ly",u)
            }
        case .habit:
            let done=facts.counts.done(habit,on:x.id)
            HStack(spacing:10*u) {
                Image(systemName:done ? "checkmark.circle.fill":"circle").font(.system(size:38*u,weight:.semibold)).widgetAccentable()
                VStack(alignment:.leading,spacing:4*u) {
                    Text(habit).font(.system(size:14*u,weight:.bold))
                    HStack(spacing:4*u) {
                        ForEach(0..<7,id:\.self) {i in
                            Circle().fill(.primary).opacity(facts.counts.done(habit,on:x.id-6+i) ? 1:0.26).frame(width:9.5*u,height:9.5*u)
                        }
                    }
                    small("\(facts.counts.streak(habit,on:x.id)) ngày liền",u)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        case .sun:
            let share=CGFloat(min(1,max(0,(Double(minute)-light.rise)/max(1,light.set-light.rise))))
            let length=Int((light.set-light.rise).rounded())
            VStack(alignment:.leading,spacing:5*u) {
                HStack(spacing:4*u) {
                    icon("sunrise.fill",12*u)
                    word(LockSpot.clock(light.rise),14*u)
                    Spacer(minLength:0)
                    word(LockSpot.clock(light.set),14*u)
                    icon("sunset.fill",12*u)
                }
                GeometryReader {g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.primary).opacity(0.28).frame(height:5*u)
                        Capsule().fill(.primary).frame(width:max(5*u,g.size.width*share),height:5*u)
                        live(.rays,24*u).offset(x:(g.size.width-24*u)*share).widgetAccentable()
                    }.frame(height:g.size.height)
                }.frame(height:18*u)
                small("Ban ngày dài \(length/60) giờ \(length%60) phút",u)
            }
        case .year:
            let y=x.yearSpan
            VStack(alignment:.leading,spacing:5*u) {
                header("Năm "+String(x.y),"\(y.day*100/y.total)%",u)
                HStack(spacing:3*u) {
                    ForEach(1...12,id:\.self) {m in
                        let part:CGFloat=m<x.m ? 1:(m==x.m ? CGFloat(x.d)/CGFloat(x.count):0)
                        GeometryReader {g in
                            ZStack(alignment:.bottom) {
                                RoundedRectangle(cornerRadius:3*u).fill(.primary).opacity(0.26)
                                RoundedRectangle(cornerRadius:3*u).fill(.primary).frame(height:g.size.height*part).widgetAccentable()
                            }
                        }
                    }
                }.frame(height:21*u)
                small(y.day==y.total ? "Hôm nay là ngày cuối năm":"Còn \(y.total-y.day) ngày · Âm lịch \(x.yearName)",u)
            }
        case .world:
            HStack(spacing:0) {
                place("Việt Nam",home,weekdays[x.week],u)
                Rectangle().fill(.primary).opacity(0.3).frame(width:1,height:46*u).padding(.horizontal,9*u)
                place(facts.city.title,facts.city.clock(now),weekdays[(x.week+facts.city.dayGap(now)+7)%7],u)
            }
        case .love:
            HStack(spacing:10*u) {
                live(.heart,42*u).widgetAccentable()
                VStack(alignment:.leading,spacing:1*u) {
                    Text(facts.text.isEmpty ? "Bên nhau":facts.text).font(.system(size:12.5*u,weight:.semibold))
                    serif(days.map{$0<0 ? "Còn \(-$0) ngày":"\($0) ngày"} ?? "Chọn ngày",20*u)
                    small(milestone,u)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.privacySensitive()
        case .korean:
            VStack(alignment:.leading,spacing:3*u) {
                Text(phrase.hangul).font(.system(size:16.5*u,weight:.bold)).widgetAccentable()
                small(phrase.reading,u)
                Text(phrase.translation).font(.system(size:12.5*u,weight:.semibold))
            }
        case .note:
            HStack(spacing:8*u) {
                Capsule().fill(.primary).frame(width:3*u,height:56*u)
                Text(facts.text.isEmpty ? "Giữ tiện ích, chọn Sửa rồi viết lời nhắn của bạn.":facts.text)
                    .font(.system(size:14.5*u,weight:.semibold,design:.serif)).lineLimit(3)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }.privacySensitive(!facts.text.isEmpty)
        case .tasks:
            if let r=next {
                HStack(spacing:9*u) {
                    Image(systemName:"circle").font(.system(size:34*u,weight:.semibold)).widgetAccentable()
                    VStack(alignment:.leading,spacing:2*u) {
                        small(when(r)+(left>1 ? " · còn \(left) việc":""),u)
                        Text(r.title).font(.system(size:15*u,weight:.bold)).lineLimit(2).minimumScaleFactor(0.8)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.privacySensitive()
            } else {
                VStack(alignment:.leading,spacing:3*u) {
                    serif(facts.board==nil ? "Việc kế tiếp":"Ngày thảnh thơi",17*u)
                    small(facts.board==nil ? "Mở ViePN Plus một lần":"Không còn việc sắp tới",u)
                }
            }
        case .focus:
            HStack(spacing:10*u) {
                ZStack {
                    Circle().fill(.primary).opacity(0.2)
                    Image(systemName:"play.fill").font(.system(size:22*u,weight:.bold)).widgetAccentable()
                }.frame(width:50*u,height:50*u)
                VStack(alignment:.leading,spacing:1*u) {
                    small("Tập trung",u)
                    word("25 phút",21*u,.heavy)
                    small("Chạm để bắt đầu",u)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        case .term:
            let next=x.nextTerm
            VStack(alignment:.leading,spacing:4*u) {
                HStack(alignment:.firstTextBaseline) {
                    serif(x.term,18*u)
                    Spacer(minLength:0)
                    small("Mùa "+x.seasonName.lowercased(),u)
                }
                HStack(spacing:2*u) {
                    ForEach(0..<24,id:\.self) {i in
                        let on=i==(x.termID+3)%24
                        Capsule().fill(.primary).opacity(on ? 1:i<(x.termID+3)%24 ? 0.55:0.24).frame(height:(on ? 17:10)*u)
                    }
                }.frame(height:17*u)
                small("Còn \(next.days) ngày tới \(next.name)",u)
            }
        }
    }
    private func place(_ name:String,_ clock:String,_ day:String,_ u:CGFloat)->some View {
        VStack(alignment:.leading,spacing:0) {
            Text(name).font(.system(size:11.5*u,weight:.semibold))
            word(clock,22*u,.heavy).monospacedDigit().widgetAccentable()
            small(day,u)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}
