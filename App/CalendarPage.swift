import SwiftUI

// The calendar tab, read from top to bottom: which month, the grid, the chosen day, its plan,
// what else the month holds. Same cards and type as the page of today.

struct CalendarPage:View {
    enum Span:Int,CaseIterable,Identifiable {
        case week,month,year
        var id:Int {rawValue}
        var title:String {["Tuần","Tháng","Năm"][rawValue]}
    }
    @EnvironmentObject var b:Book
    @AppStorage("motion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var span:Span
    @State private var choosing = false
    init(span:Span = .month) {_span=State(initialValue:span)}
    private var x:Day { b.day }
    private var fade:Animation? { motion && !reduce ? .easeOut(duration:0.2):nil }

    var body:some View {
        VStack(spacing:0) {
            VStack(spacing:10) {
                header
                controls
            }.padding(.horizontal,17).padding(.top,5)
            ScrollView {
                VStack(spacing:15) {
                    if span == .year {
                        YearBoard(year:x.y) {month in
                            b.day=Day(month).safe
                            withAnimation(fade){span = .month}
                        }.contentShape(Rectangle()).simultaneousGesture(swipe)
                    } else {
                        grid
                        DaySummary(x:x)
                        Workday(day:x)
                        if span == .month {MonthNotes(x:x)}
                    }
                    TodayCard("Công cụ lịch") {PlanHub(day:x)}
                }.padding(.horizontal,17).padding(.bottom,24)
            }.underHeader()
        }.paper().navigationTitle("Lịch").toolbar(.hidden,for:.navigationBar)
        .sheet(isPresented:$choosing) {
            DatePicker("Chọn ngày",selection:Binding(get:{x.date},set:{b.day = Day($0).safe;choosing = false}),in:Day(Day.range.lowerBound).date...Day(Day.range.upperBound).date,displayedComponents:.date)
                .datePickerStyle(.graphical).padding().presentationDetents([.medium,.large])
        }
    }

    // MARK: Top

    private var heading:String {
        switch span {
        case .week:
            let from=Day(start).safe,to=Day(start+6).safe
            return "\(from.d)/\(from.m) – "+to.label
        case .month:return "Tháng \(x.m), "+String(x.y)
        case .year:return "Năm "+String(x.y)
        }
    }
    /// The lunar months that the page covers.
    private var lunar:String {
        guard span != .year else {return "Năm "+lunarYearName(x.y)}
        let from=Day(span == .week ? start:x.first).safe,to=Day(span == .week ? start+6:x.first+x.count-1).safe
        func name(_ d:Day)->String {String(d.lm)+(d.leap ? " nhuận":"")}
        let months=name(from)==name(to) ? name(from):name(from)+" – "+name(to)
        return "Tháng "+months+" âm lịch · "+x.yearName
    }
    private var header:some View {
        HStack(spacing:6) {
            Button {choosing = true} label:{
                VStack(alignment:.leading,spacing:1) {
                    HStack(spacing:7) {
                        Text(heading).font(titleFace(28)).foregroundStyle(jadeText)
                        Image(systemName:"chevron.down").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                    }
                    Text(lunar).font(.subheadline).foregroundStyle(Porcelain.quiet)
                }.lineLimit(1).minimumScaleFactor(0.7).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(heading+", "+lunar).accessibilityHint("Chọn ngày khác").accessibilityIdentifier("calendar.title")
            Spacer(minLength:4)
            if x != .today {Button("Hôm nay"){withAnimation(fade){b.day = .today}}.buttonStyle(SoftAction()).fixedSize().accessibilityIdentifier("calendar.today")}
            Button {b.edit = Reminder(start:x.id)} label:{Image(systemName:"plus")}.buttonStyle(RoundAction(tone:vermilion,solid:true)).accessibilityLabel("Thêm sự kiện").accessibilityIdentifier("calendar.add")
        }
    }
    private var controls:some View {
        HStack(spacing:4) {
            Button("Trước",systemImage:"chevron.left"){move(-1)}.accessibilityIdentifier("calendar.back")
            SlabPicker("Khoảng xem",$span.animation(fade),Span.allCases.map{($0,$0.title)})
            Button("Sau",systemImage:"chevron.right"){move(1)}.accessibilityIdentifier("calendar.next")
        }.buttonStyle(RoundAction())
    }
    private func move(_ n:Int) {
        withAnimation(fade) {
            switch span {
            case .week:b.day=Day(x.id+7*n).safe
            case .month:b.day=x.shift(n)
            case .year:b.day=x.shift(12*n)
            }
        }
    }
    private var swipe:some Gesture {
        DragGesture(minimumDistance:40).onEnded{v in
            guard abs(v.translation.width)>abs(v.translation.height)*2 else{return}
            move(v.translation.width<0 ? 1:-1)
        }
    }

    // MARK: Grid

    private var start:Int { span == .week ? x.id-x.week:x.first-Day(x.first).week }
    private var weeks:Int { span == .week ? 1:(x.count+Day(x.first).week+6)/7 }
    private var grid:some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(0..<7,id:\.self){i in
                    Text(i==6 ? "CN":"T\(i+2)").font(.caption.weight(.semibold))
                        .foregroundStyle(i==6 ? Porcelain.red:Porcelain.quiet).frame(maxWidth:.infinity)
                }
            }.padding(.bottom,8).accessibilityHidden(true)
            VStack(spacing:6) {
                ForEach(0..<weeks,id:\.self){w in
                    HStack(spacing:5) {
                        ForEach(0..<7,id:\.self){n in cell(Day(start+7*w+n))}
                    }
                }
            }.id(start).transition(.opacity)
        }.tile(12).simultaneousGesture(swipe)
    }
    private func cell(_ a:Day)->some View {
        let chosen=a==x,now=a == .today,outside=span == .month && a.m != x.m
        let feast=a.ld==1 || a.ld==15
        let red=a.week==6 || !a.holiday.isEmpty && !Self.plain(a)
        let items=b.events.filter{$0.occurs(a)}
        return Button {b.day=a} label:{
            VStack(spacing:0) {
                Text(String(a.d)).font(.system(size:18,weight:chosen || now ? .bold:.semibold,design:.rounded)).monospacedDigit()
                    .foregroundStyle(chosen ? Color.white:(red || now ? Porcelain.red:Color.primary)).padding(.top,4)
                Text(a.ld==1 ? a.lunar:String(a.ld)).font(.system(size:11,weight:feast ? .bold:.regular)).monospacedDigit()
                    .foregroundStyle(chosen ? Color.white.opacity(0.9):(feast ? Porcelain.red:Porcelain.quiet)).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing:3) {
                    ForEach(items.prefix(3)){Circle().fill(chosen ? Color.white:inks[$0.color]).frame(width:5,height:5)}
                }.frame(height:9)
            }.frame(maxWidth:.infinity).modifier(DayKey(outside:outside,chosen:chosen,now:now)).contentShape(Rectangle())
        }.buttonStyle(PressDepth()).contextMenu {
            Button("Thêm lịch hẹn"){b.edit=Reminder(start:a.id,category:3)}
            Button("Nhắc việc"){b.edit=Reminder(start:a.id,category:7)}
            Button("Ngày giỗ"){b.edit=Reminder(start:a.id,mode:6,category:0)}
        }.disabled(!Day.range.contains(a.id)).opacity(outside ? 0.38:1)
        .accessibilityLabel(weekdays[a.week]+" "+a.label+", âm lịch "+a.lunar+(a.holiday.isEmpty ? "":", "+a.holiday))
        .accessibilityValue(items.isEmpty ? "Không có lịch":"\(items.count) lịch")
        .accessibilityAddTraits(chosen ? .isSelected:[]).accessibilityIdentifier("calendar.day.\(a.id)")
    }
    /// The first and the full moon of an ordinary month: worth a mark on the lunar date, not a red day.
    static func plain(_ a:Day)->Bool {["Mùng một","Ngày rằm"].contains(a.holiday)}
}

/// One day of the grid: a raised key, red when chosen, ringed when it is today, flat outside the month.
private struct DayKey:ViewModifier {
    let outside:Bool
    let chosen:Bool
    let now:Bool
    @ViewBuilder func body(content:Content)->some View {
        let shape=RoundedRectangle(cornerRadius:11,style:.continuous)
        if outside && !chosen {content.padding(.bottom,3)}
        else {
            content.overlay {if now && !chosen {shape.strokeBorder(vermilion,lineWidth:1.5)}}
                .slab(in:shape,tone:chosen ? vermilion:nil,depth:3,soft:false)
        }
    }
}

/// The chosen day in one look. Everything else about it is one tap away.
private struct DaySummary:View {
    let x:Day
    var body:some View {
        NavigationLink {Detail(x:x).toolbar(.visible,for:.navigationBar)} label:{
            VStack(alignment:.leading,spacing:12) {
                HStack(spacing:14) {
                    Text(String(x.d)).font(.system(size:50,weight:.semibold,design:.serif)).monospacedDigit()
                        .foregroundStyle(x.week==6 ? Porcelain.red:jadeText).frame(minWidth:60)
                    VStack(alignment:.leading,spacing:3) {
                        Text(weekdays[x.week]).font(titleFace(21))
                        Text("Âm lịch "+x.lunar+" · Ngày "+x.name).font(.subheadline).foregroundStyle(Porcelain.quiet)
                        if !x.holiday.isEmpty {Text(x.holiday).font(.subheadline.weight(.semibold)).foregroundStyle(Porcelain.red)}
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                }
                FlowRow {
                    Chip(x.lucky ? "Hoàng đạo":"Hắc đạo",tone:x.lucky ? nil:.gray)
                    Chip("Trực "+x.duty,tone:.gray)
                    Chip("Tiết "+x.term,tone:.gray)
                }
                Label("Giờ tốt: "+x.hourNames,systemImage:"clock").font(.footnote).foregroundStyle(Porcelain.quiet)
            }.frame(maxWidth:.infinity,alignment:.leading).tile(16).contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier("calendar.detail")
    }
}

/// Feasts, full moons and solar terms of the month.
private struct MonthNotes:View {
    @EnvironmentObject var b:Book
    let x:Day
    private struct Row:Identifiable {
        let day:Day
        let title:String
        var id:Int {day.id}
    }
    private var rows:[Row] {
        (x.first..<(x.first+x.count)).map{id in
            let d=Day(id)
            let names=[d.holiday,d.termStart==d ? "Tiết "+d.term:""].filter{!$0.isEmpty}
            return Row(day:d,title:names.joined(separator:" · "))
        }.filter{!$0.title.isEmpty}
    }
    var body:some View {
        let list=rows
        if !list.isEmpty {
            TodayCard("Trong tháng \(x.m)") {
                VStack(spacing:0) {
                    ForEach(list){row in
                        if row.day != list[0].day {Divider()}
                        Button {b.day=row.day} label:{
                            HStack(spacing:12) {
                                Text(String(row.day.d)).font(titleFace(20)).monospacedDigit()
                                    .foregroundStyle(CalendarPage.plain(row.day) || row.day.holiday.isEmpty ? jadeText:Porcelain.red).frame(width:32)
                                VStack(alignment:.leading,spacing:1) {
                                    Text(row.title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                                    Text(weekdays[row.day.week]+" · Âm lịch "+row.day.lunar).font(.caption).foregroundStyle(Porcelain.quiet)
                                }
                                Spacer(minLength:0)
                                if row.day==x {Image(systemName:"checkmark").font(.caption.bold()).foregroundStyle(jadeText)}
                            }.padding(.vertical,9).frame(minHeight:44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// Twelve small months. A tinted day has something planned, the darker the more.
private struct YearBoard:View {
    private struct Key:Equatable {let year:Int;let events:[Reminder]}
    @EnvironmentObject var b:Book
    let year:Int
    let open:(Int)->Void
    @State private var counts=[Int:Int]()
    private var months:[Day] {
        (1...12).compactMap{vn.date(from:DateComponents(year:year,month:$0,day:1))}.map{Day($0)}
    }
    private func total(_ m:Day)->Int {(m.id..<(m.id+m.count)).reduce(0){$0+(counts[$1] ?? 0)}}
    private var note:String {
        let totals=months.map{total($0)}
        guard let peak=totals.max(),peak>0 else {return "Năm nay chưa có lịch nào."}
        let busy=months.indices.filter{totals[$0]==peak}.map{String($0+1)}.joined(separator:", ")
        return "Cả năm \(totals.reduce(0,+)) lượt lịch, bận nhất tháng \(busy). Ngày tô đậm là ngày có lịch."
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),count:3),spacing:10) {
                ForEach(months){m in
                    Button {open(m.id)} label:{MonthMini(first:m,counts:counts)}
                        .buttonStyle(PressDepth()).accessibilityLabel("Tháng \(m.m)").accessibilityValue("\(total(m)) lượt lịch")
                        .accessibilityIdentifier("calendar.month.\(m.m)")
                }
            }
            Text(note).font(.footnote).foregroundStyle(Porcelain.quiet).padding(.horizontal,4)
        }.task(id:Key(year:year,events:b.events)) {
            var found=[Int:Int]()
            for m in months {
                for id in m.id..<(m.id+m.count) {
                    let day=Day(id),n=b.events.filter{$0.occurs(day)}.count
                    if n>0 {found[id]=n}
                }
                // The board shows at once and stays responsive with a full calendar.
                await Task.yield()
                if Task.isCancelled {return}
            }
            counts=found
        }
    }
}
private struct MonthMini:View {
    let first:Day
    let counts:[Int:Int]
    var body:some View {
        let today=Day.today.id,days=first.count,lead=first.week,tint=jadeText,base=first.id
        let current=(base..<(base+days)).contains(today)
        VStack(alignment:.leading,spacing:5) {
            Text("Tháng \(first.m)").font(.subheadline.weight(.semibold)).foregroundStyle(current ? Porcelain.red:Color.primary)
            Canvas {c,size in
                let side=size.width/7
                for i in 0..<days {
                    let at=CGPoint(x:(CGFloat((i+lead)%7)+0.5)*side,y:(CGFloat((i+lead)/7)+0.5)*side)
                    let n=counts[base+i] ?? 0,now=base+i==today,sunday=(i+lead)%7==6
                    let disc=Path(ellipseIn:CGRect(x:at.x-side*0.48,y:at.y-side*0.48,width:side*0.96,height:side*0.96))
                    if now {c.fill(disc,with:.color(vermilion))}
                    else if n>0 {c.fill(disc,with:.color(tint.opacity(min(0.42,0.12+0.08*Double(n)))))}
                    let ink:Color=now ? .white:(sunday ? Porcelain.red:.primary)
                    c.draw(Text(String(i+1)).font(.system(size:side*0.56,weight:now || n>0 ? .bold:.regular)).foregroundStyle(ink),at:at)
                }
            }.aspectRatio(7.0/6,contentMode:.fit)
        }.padding(8).slab(in:RoundedRectangle(cornerRadius:15,style:.continuous),depth:4).contentShape(Rectangle())
    }
}
