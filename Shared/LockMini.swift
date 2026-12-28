import SwiftUI
import WidgetKit

/// The small widgets under the lock screen clock. Each kind has its own drawing, so that two of them side by side can be told apart at a glance.
struct LockMini:View {
    let x:Day
    let kind:CardKind
    let family:WidgetFamily
    var target:Day?
    var event=""
    var sky:SkyNow?
    var hour=9
    private var chi:Int {Day.chi(hour)}
    private var goal:Day {x.nextMoon}
    private var eventName:String {event.isEmpty ? "Sự kiện":event}
    private var gap:Int {(target?.id ?? x.id)-x.id}
    private var shortWeek:String {x.week==6 ? "CN":"T\(x.week+2)"}
    private var proverb:String {proverbs[(x.id+70000)%proverbs.count]}

    var body:some View {
        switch family {
        case .accessoryInline:Text(inline)
        case .accessoryCircular:
            GeometryReader {g in
                let side=min(g.size.width,g.size.height)
                dial(side/62).frame(width:side,height:side).frame(width:g.size.width,height:g.size.height)
            }.lineLimit(1).minimumScaleFactor(0.6)
                .accessibilityElement(children:.ignore).accessibilityLabel(inline)
        default:
            GeometryReader {g in
                strip(min(g.size.width/160,g.size.height/68),g.size.width)
                    .frame(width:g.size.width,height:g.size.height,alignment:.leading)
            }.lineLimit(1).minimumScaleFactor(0.65)
                .accessibilityElement(children:.ignore).accessibilityLabel(inline)
        }
    }

    private var inline:String {
        switch kind {
        case .day,.lunar:return "Âm \(x.lunar) · \(x.name)"
        case .month,.week:return "\(weekdays[x.week]) · Âm \(x.lunar)"
        case .season:return "\(x.term) · còn \(x.followingTerm.id-x.id) ngày"
        case .animal:return "Ngày \(x.name) · xung \(animals[(x.branch+6)%12])"
        case .moon:return (goal.ld==1 ? "Mùng một":"Rằm")+" · "+wait(goal.id-x.id)
        case .tet:return x.tet==0 ? "Chúc mừng năm mới":"Tết \(x.tetDay.yearName) · còn \(x.tet) ngày"
        case .hours:return "Giờ \(animals[chi]) · "+(x.hours.contains(chi) ? "Hoàng đạo":nextHour)
        case .target:return target==nil ? "Chọn ngày cho sự kiện":eventName+" · "+wait(gap)
        case .proverb:return proverb
        case .weather:return sky.map{"\($0.place) \($0.temp)° · "+$0.words} ?? "Chưa có thời tiết"
        }
    }
    private func wait(_ n:Int)->String {n==0 ? "hôm nay":(n>0 ? "còn \(n) ngày":"đã qua \(-n) ngày")}
    private var nextHour:String {
        let next=x.luckyAfter(hour)
        return "tốt kế: \(animals[next.chi]) \(Day.span(next.chi))"+(next.tomorrow ? " mai":"")
    }
    private func word(_ s:String,_ size:CGFloat,_ weight:Font.Weight = .bold)->some View {
        Text(s).font(.system(size:size,weight:weight,design:.rounded))
    }
    private func title(_ s:String,_ size:CGFloat)->some View {
        Text(s).font(.system(size:size,weight:.bold,design:.serif))
    }

    // MARK: Round

    private func ring(_ value:Double,_ u:CGFloat)->some View {
        ZStack {
            Circle().inset(by:2.5*u).stroke(.primary,lineWidth:4*u).opacity(0.26)
            Circle().inset(by:2.5*u).trim(from:0,to:min(1,max(0.012,value)))
                .stroke(.primary,style:StrokeStyle(lineWidth:4*u,lineCap:.round)).rotationEffect(.degrees(-90))
        }
    }
    @ViewBuilder private func dial(_ u:CGFloat)->some View {
        switch kind {
        case .lunar:
            let n=x.monthDays
            ZStack {
                ForEach(1...n,id:\.self) {i in
                    let mark:CGFloat=i==x.ld ? 7:(i==1 || i==15 ? 4.4:2.6)
                    Circle().fill(.primary).frame(width:mark*u,height:mark*u).opacity(i<=x.ld ? 1:0.36)
                        .offset(y:-27.4*u).rotationEffect(.degrees(Double(i-1)*360/Double(n)))
                }
                VStack(spacing:-2*u) {
                    word(String(x.ld),25*u,.heavy)
                    word("Th \(x.lm)",10*u)
                }
            }
        case .day:
            ZStack {
                Circle().fill(.primary).opacity(0.18)
                VStack(spacing:-2*u) {
                    word(shortWeek,10*u)
                    word(String(x.d),25*u,.heavy)
                    word("\(x.ld)/\(x.lm)",11*u)
                }
            }
        case .month,.week:
            VStack(spacing:0) {
                word("TH \(x.m)",10*u,.heavy).frame(maxWidth:.infinity).frame(height:16*u)
                    .background {Rectangle().fill(.primary).opacity(0.34)}
                word(String(x.d),25*u,.heavy).frame(maxHeight:.infinity)
            }.background {Rectangle().fill(.primary).opacity(0.16)}
                .clipShape(RoundedRectangle(cornerRadius:12*u,style:.continuous)).frame(width:48*u,height:50*u)
        case .moon:
            VStack(spacing:3*u) {
                MoonFace(phase:x.phase,size:37*u)
                word(goal.id==x.id ? (x.ld==1 ? "Mùng 1":"Rằm"):"\(goal.id-x.id) ngày",12*u)
            }
        case .tet:
            ZStack {
                BlossomShape().fill(.primary).opacity(0.27)
                if x.tet==0 {word("Tết",20*u,.heavy)}
                else {
                    VStack(spacing:-2*u) {
                        word(String(x.tet),23*u,.heavy)
                        word("TẾT",9.5*u,.heavy)
                    }
                }
            }
        case .hours:
            ZStack {
                HourRing(lucky:x.hours,now:chi,width:4.4*u)
                VStack(spacing:-1*u) {
                    word(animals[chi],18*u,.heavy)
                    word(Day.span(chi),9.5*u)
                }.frame(width:42*u)
            }
        case .season:
            let done=Double(x.id-x.termStart.id+1)/Double(max(1,x.followingTerm.id-x.termStart.id))
            ZStack {
                Circle().inset(by:2.5*u).trim(from:0,to:0.76).stroke(.primary,style:StrokeStyle(lineWidth:4.6*u,lineCap:.round))
                    .rotationEffect(.degrees(133)).opacity(0.26)
                Circle().inset(by:2.5*u).trim(from:0,to:0.76*done).stroke(.primary,style:StrokeStyle(lineWidth:4.6*u,lineCap:.round))
                    .rotationEffect(.degrees(133))
                word(String(x.followingTerm.id-x.id),25*u,.heavy)
                word("ngày",10.5*u).offset(y:24*u)
            }
        case .animal:
            VStack(spacing:0) {
                Portrait(name:x.sign,size:45*u)
                word(animals[x.branch],12*u,.heavy)
            }
        case .target:
            ZStack {
                ring(target==nil ? 0:1-min(1,Double(abs(gap))/365),u)
                VStack(spacing:-2*u) {
                    word(target==nil ? "–":String(abs(gap)),abs(gap)>999 ? 16*u:22*u,.heavy)
                    word(gap<0 ? "đã qua":"ngày",10*u)
                }.frame(width:44*u)
            }
        case .weather:
            ZStack {
                Circle().fill(.primary).opacity(0.18)
                VStack(spacing:0) {
                    Image(systemName:sky?.symbol ?? "cloud").font(.system(size:17*u,weight:.semibold)).frame(height:21*u)
                    word(sky.map{"\($0.temp)°"} ?? "–",19*u,.heavy)
                }
            }
        case .proverb:
            ZStack {
                Circle().fill(.primary).opacity(0.18)
                VStack(spacing:2*u) {
                    Image(systemName:"quote.opening").font(.system(size:18*u,weight:.bold))
                    word("Lời xưa",10*u)
                }
            }
        }
    }

    // MARK: Wide

    private func column<V:View>(_ u:CGFloat,@ViewBuilder _ content:()->V)->some View {
        VStack(alignment:.leading,spacing:2*u) {content()}.frame(maxWidth:.infinity,alignment:.leading)
    }
    private func header(_ a:String,_ b:String,_ u:CGFloat)->some View {
        HStack(alignment:.firstTextBaseline,spacing:6*u) {
            Text(a).font(.system(size:13.5*u,weight:.bold))
            Spacer(minLength:0)
            Text(b).font(.system(size:12*u,weight:.semibold)).opacity(0.86)
        }
    }
    @ViewBuilder private func strip(_ u:CGFloat,_ w:CGFloat)->some View {
        switch kind {
        case .day,.lunar:
            HStack(spacing:10*u) {
                MoonFace(phase:x.phase,size:46*u)
                column(u) {
                    Text(kind == .lunar ? "Tháng \(x.monthName)":"\(weekdays[x.week]), \(x.d)/\(x.m)").font(.system(size:12*u,weight:.semibold))
                    title("\(x.ld) tháng \(x.lm)"+(x.leap ? " nhuận":""),18*u).widgetAccentable()
                    Text(kind == .lunar ? "\(x.name) · \(x.yearName)":(x.holiday.isEmpty ? "\(x.name) · \(x.term)":x.holiday)).font(.system(size:12*u,weight:.medium)).opacity(0.88)
                }
            }
        case .week,.month:
            let start=kind == .week ? x.id-x.week:x.id
            VStack(spacing:3*u) {
                header("Tháng \(x.m)",x.holiday.isEmpty ? x.term:x.holiday,u)
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) {i in
                        let d=Day(start+i)
                        let now=d.id==x.id
                        VStack(spacing:0) {
                            word(d.week==6 ? "CN":"T\(d.week+2)",9*u).opacity(now ? 1:0.75)
                            word(String(d.d),16*u,.heavy)
                            word(d.ld==1 ? "1/\(d.lm)":String(d.ld),10.5*u).opacity(now ? 1:0.8)
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background {if now {RoundedRectangle(cornerRadius:7*u,style:.continuous).fill(.primary).opacity(0.28)}}
                    }
                }
            }
        case .moon:
            VStack(spacing:5*u) {
                header(goal.ld==1 ? "Mùng một":"Ngày rằm",goal.id==x.id ? "Hôm nay":"\(goal.id-x.id) ngày nữa",u)
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) {i in
                        let d=Day(x.id+i)
                        VStack(spacing:3*u) {
                            MoonFace(phase:d.phase,size:19.5*u)
                            word(d.ld==1 ? "1/\(d.lm)":String(d.ld),11*u,i==0 ? .heavy:.semibold).opacity(i==0 ? 1:0.75)
                        }.frame(maxWidth:.infinity)
                    }
                }
            }
        case .hours:
            VStack(alignment:.leading,spacing:4*u) {
                header("Giờ "+animals[chi],x.hours.contains(chi) ? "Hoàng đạo":"Giờ thường",u)
                HStack(alignment:.bottom,spacing:3*u) {
                    ForEach(0..<12,id:\.self) {i in
                        let good=x.hours.contains(i)
                        VStack(spacing:2*u) {
                            if i==chi {Circle().fill(.primary).frame(width:4.5*u,height:4.5*u)}
                            RoundedRectangle(cornerRadius:3*u).fill(.primary).frame(height:(good ? 20:10)*u)
                                .opacity(i==chi ? 1:(good ? 0.78:0.28))
                        }
                    }
                }.frame(height:27*u,alignment:.bottom)
                Text(nextHour.prefix(1).uppercased()+nextHour.dropFirst()).font(.system(size:11.5*u,weight:.medium)).opacity(0.9)
            }
        case .season:
            let total=max(1,x.followingTerm.id-x.termStart.id),done=x.id-x.termStart.id
            VStack(alignment:.leading,spacing:5*u) {
                HStack(alignment:.firstTextBaseline) {
                    title(x.term,15.5*u)
                    Spacer(minLength:0)
                    Text(x.followingTerm.term).font(.system(size:12*u,weight:.semibold)).opacity(0.86)
                }
                HStack(spacing:4*u) {
                    ForEach(0..<total,id:\.self) {i in
                        Capsule().fill(.primary).frame(height:(i==done ? 18:10)*u).opacity(i<=done ? 1:0.28)
                    }
                }.frame(height:18*u)
                Text("Còn \(x.followingTerm.id-x.id) ngày · \(x.followingTerm.d)/\(x.followingTerm.m) lúc \(x.followingTerm.crossing)").font(.system(size:11.5*u,weight:.medium)).opacity(0.9)
            }
        case .tet:
            HStack(spacing:10*u) {
                ZStack {
                    BlossomShape().fill(.primary)
                    Circle().frame(width:11*u,height:11*u).blendMode(.destinationOut)
                    ForEach(0..<5,id:\.self) {i in
                        Capsule().frame(width:1.6*u,height:8*u).offset(y:-10.5*u).rotationEffect(.degrees(Double(i)*72)).blendMode(.destinationOut)
                    }
                }.compositingGroup().frame(width:48*u,height:48*u)
                column(u) {
                    Text("Tết "+x.tetDay.yearName).font(.system(size:12*u,weight:.semibold))
                    title(x.tet==0 ? "Mừng xuân mới":"\(x.tet) ngày",x.tet==0 ? 16*u:20*u).widgetAccentable()
                    bar(1-Double(x.tet)/385,u)
                    Text("\(weekdays[x.tetDay.week]), \(x.tetDay.d)/\(x.tetDay.m)").font(.system(size:11*u,weight:.medium)).opacity(0.88)
                }
            }
        case .target:
            column(u) {
                header(eventName,target?.label ?? "",u)
                title(target==nil ? "Chọn ngày":(gap==0 ? "Hôm nay":(gap>0 ? "Còn \(gap) ngày":"Qua \(-gap) ngày")),20*u).widgetAccentable()
                if target==nil {Text("Giữ widget để đặt ngày").font(.system(size:11.5*u,weight:.medium))}
                else {bar(1-min(1,Double(abs(gap))/365),u).padding(.top,3*u)}
            }
        case .animal:
            HStack(spacing:9*u) {
                Portrait(name:x.sign,size:54*u)
                column(u) {
                    Text("Ngày con giáp").font(.system(size:11.5*u,weight:.semibold))
                    title(x.name,18*u)
                    Text("Hợp \(animals[(x.branch+4)%12]), \(animals[(x.branch+8)%12]) · Xung \(animals[(x.branch+6)%12])").font(.system(size:11.5*u,weight:.medium)).opacity(0.9)
                }
            }
        case .weather:
            HStack(spacing:9*u) {
                Image(systemName:sky?.symbol ?? "cloud").font(.system(size:30*u,weight:.semibold)).frame(width:46*u)
                column(u) {
                    Text(sky?.place ?? "Thời tiết").font(.system(size:12*u,weight:.semibold))
                    word(sky.map{"\($0.temp)°"} ?? "Chưa có",22*u,.heavy)
                    Text(sky.map{"\($0.words) · \($0.low)°/\($0.high)°"} ?? "Cần kết nối mạng").font(.system(size:11.5*u,weight:.medium)).opacity(0.9)
                }
            }
        case .proverb:
            HStack(spacing:8*u) {
                Capsule().fill(.primary).frame(width:3*u,height:56*u)
                Text(proverb).font(.system(size:14*u,weight:.semibold,design:.serif)).italic().lineLimit(3).fixedSize(horizontal:false,vertical:false)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
    private func bar(_ value:Double,_ u:CGFloat)->some View {
        GeometryReader {g in
            ZStack(alignment:.leading) {
                Capsule().fill(.primary).opacity(0.28)
                Capsule().fill(.primary).frame(width:g.size.width*CGFloat(min(1,max(0.03,value))))
            }
        }.frame(height:4.5*u)
    }
}
/// Artwork that keeps its own colours when the home screen is tinted, instead of turning into a flat patch.
struct Portrait:View {
    let name:String
    let size:CGFloat
    var body:some View {AtelierPrint(name:name).frame(width:size,height:size).accessibilityHidden(true)}
}
/// The next three holidays, or solar terms, for the slot beside another widget.
struct FestivalStrip:View {
    let x:Day
    var rows:[(day:Day,name:String)] {
        var list=[(day:Day,name:String)]()
        for i in 0...70 {
            let d=Day(x.id+i)
            if let name=d.holiday.components(separatedBy:" · ").first,!name.isEmpty {list.append((d,name))}
            else if d.id==d.termStart.id {list.append((d,"Tiết "+d.term))}
            if list.count==3 {break}
        }
        return list
    }
    var body:some View {
        GeometryReader {g in
            let u=min(g.size.width/160,g.size.height/68)
            VStack(spacing:0) {
                ForEach(Array(rows.enumerated()),id:\.offset) {i,row in
                    HStack(spacing:6*u) {
                        Text("\(row.day.d)/\(row.day.m)").font(.system(size:12.5*u,weight:.heavy,design:.rounded)).monospacedDigit().frame(width:36*u,alignment:.leading)
                        Text(row.name).font(.system(size:12.5*u,weight:i==0 ? .bold:.medium))
                        Spacer(minLength:0)
                        Text(row.day.id==x.id ? "nay":"\(row.day.id-x.id) ngày").font(.system(size:11.5*u,weight:.bold,design:.rounded)).opacity(0.8)
                    }.frame(maxHeight:.infinity).opacity(i==0 ? 1:0.86)
                }
            }
        }.lineLimit(1).minimumScaleFactor(0.7).accessibilityElement(children:.combine)
    }
}
