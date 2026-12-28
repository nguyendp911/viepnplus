import SwiftUI

struct PlanHub:View {
    let day:Day
    private func tool(_ name:String,_ icon:String,_ color:Color)->some View {
        VStack(spacing:5){
            Image(systemName:icon).font(.system(size:17,weight:.semibold))
                .foregroundStyle(color).frame(width:38,height:38)
                .background(color.opacity(0.10),in:Circle())
            Text(name).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.72)
        }.frame(maxWidth:.infinity).contentShape(Rectangle())
    }
    var body:some View {
        HStack(spacing:2){
            NavigationLink {DayFinder(start:day)} label:{tool("Tìm ngày","sparkles",.orange)}
            NavigationLink {CompareDates(start:day)} label:{tool("So sánh","rectangle.split.2x1",.teal)}
            NavigationLink {SentenceEntry()} label:{tool("Nhập nhanh","text.bubble.fill",vermilion)}
            NavigationLink {LeaveFinder(start:day)} label:{tool("Kỳ nghỉ","airplane",.blue)}
            NavigationLink {FamilyBoard().toolbar {ToolbarItem(placement:.topBarTrailing){NavigationLink {Lineage()} label:{Label("Gia phả",systemImage:"tree.fill")}.accessibilityIdentifier("family.lineage")}}} label:{tool("Gia đình","person.2.fill",.purple)}
        }.buttonStyle(.plain)
    }
}
private struct RankedDay:Identifiable {
    let day:Day
    let time:Int
    let points:Int
    let reason:String
    var id:Int {day.id}
}
struct DayFinder:View {
    @EnvironmentObject var b:Book
    @AppStorage("guideYear") private var year = 0
    let start:Day
    @State private var goal = 0
    init(start:Day,initialGoal:Int=0){self.start=start;_goal=State(initialValue:initialGoal)}
    @State private var weekend = false
    @State private var nearMoon = false
    @State private var length = 120
    @State private var traditional = true
    private let names = ["Cưới hỏi","Khai trương","Du lịch","Về quê"]
    private var choices:[RankedDay] {
        let now = Date()
        let first = max(start.id,Day(now).id)
        var result:[RankedDay] = []
        for id in first...min(first+89,Day.range.upperBound) {
            let d = Day(id)
            if weekend && d.week<5 {continue}
            if nearMoon && abs(d.ld-15)>2 {continue}
            let plan = DayPlan(d,b.events)
            let lower = d == Day(now) ? max(480,minuteNow(now)+1) : 480
            let slots = plan.slots(from:lower,length:length)
            guard let earliest = slots.first else {continue}
            let good = year == 0 ? d.hours : personalHours(d,year)
            let luckySlot = slots.first{good.contains(($0/60+1)%24/2)}
            var points = max(0,6-plan.items.count)
            var reasons = [plan.items.isEmpty ? "Trống lịch" : "\(plan.items.count) việc khác"]
            if traditional {
                if d.lucky {points += 2;reasons.append("Hoàng đạo")}
                if rules[goal >= 2 ? 5 : goal].contains(d.direct) {points += 3;reasons.append("Trực "+d.duty)}
                if luckySlot != nil {points += 1;reasons.append("Giờ hoàng đạo")}
                if year != 0 && (d.branch+6)%12 == (year-4)%12 {points -= 3;reasons.append("Xung tuổi")}
            }
            if d.week>=5 {points += goal>=2 ? 4 : 1;reasons.append("Cuối tuần")}
            if goal==3 && [1,15].contains(d.ld) {points += 3;reasons.append(d.ld==1 ? "Mùng một" : "Rằm")}
            if goal==2 && d.week==5 {points += 2}
            result.append(RankedDay(day:d,time:traditional ? (luckySlot ?? earliest) : earliest,points:points,reason:reasons.joined(separator:" · ")))
        }
        return Array(result.sorted{$0.points==$1.points ? $0.id<$1.id : $0.points>$1.points}.prefix(5))
    }
    var body:some View {
        Form {
            ToolHero("Compass","Chọn ngày đẹp mà rảnh","Tìm trong 90 ngày từ "+Day(max(start.id,Day.today.id)).label+", ưu tiên ngày ít việc.").bareRow()
            Section {
                HStack(spacing:8) {
                    ForEach(names.indices,id:\.self){i in
                        Button {goal=i} label:{
                            VStack(spacing:5) {
                                PrintMark(["Rings","Shop","Car","House"][i],46)
                                Text(names[i]).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            }.frame(maxWidth:.infinity).padding(.vertical,9)
                                .background(goal==i ? jadeText.opacity(0.15):.clear,in:RoundedRectangle(cornerRadius:14))
                                .overlay(RoundedRectangle(cornerRadius:14).stroke(goal==i ? jadeText:.clear,lineWidth:1.5))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(goal==i ? .isSelected:[])
                    }
                }.padding(.vertical,3)
                Stepper(value:$length,in:60...480,step:60){LabeledContent("Cần trống",value:"\(length/60) giờ")}
                Toggle("Chỉ cuối tuần",isOn:$weekend)
                Toggle("Gần rằm · ngày 13–17 âm",isOn:$nearMoon)
                Toggle("Tham khảo hoàng đạo và trực",isOn:$traditional)
            } header:{PartTitle("Dự định")} footer:{Text("Tìm giờ trống từ 8h đến 21h.")}
            Section {
                let list = choices
                if list.isEmpty {EmptyHint(art:"SolarDay",title:"Không có ngày phù hợp",note:"Thử giảm số giờ cần trống hoặc bỏ bớt bộ lọc.")}
                ForEach(list){r in
                    let best=r.id==list.first?.id
                    VStack(alignment:.leading,spacing:11){
                        HStack(alignment:.top) {
                            DateLine(day:r.day,title:weekdays[r.day.week]+" · "+planTime(r.time),detail:"Âm "+r.day.lunar)
                            if best {Label("Hợp nhất",systemImage:"crown.fill").font(.caption.bold()).foregroundStyle(.white).padding(.horizontal,9).padding(.vertical,5).background(vermilion,in:Capsule())}
                        }
                        FlowRow {
                            ForEach(r.reason.components(separatedBy:" · "),id:\.self){word in Chip(word,tone:word=="Xung tuổi" ? .orange:nil)}
                        }
                        HStack {
                            Button("Đặt lịch") {
                                var item = Reminder(start:r.id,title:names[goal],hour:r.time/60,minute:r.time%60)
                                item.duration = length
                                item.countdown = true
                                b.edit = item
                            }.buttonStyle(SoftAction(tone:vermilion,wide:true))
                            NavigationLink("Chi tiết ngày"){ Detail(x:r.day) }.font(.subheadline).fixedSize()
                        }
                    }.padding(.vertical,7)
                }
            } header:{PartTitle("Gợi ý")}
        }.paper().navigationTitle("Tìm ngày theo việc")
    }
}

struct LeaveFinder:View {
    @EnvironmentObject var b:Book
    let start:Day
    @State private var budget = 2
    var body:some View {
        Form {
            ToolHero("Boat","Nghỉ dài, xin ít","Ghép cuối tuần và ngày lễ trong 12 tháng từ "+Day(max(start.id,Day.today.id)).label+".").bareRow()
            Section {
                Stepper(value:$budget,in:0...5){LabeledContent("Xin nghỉ tối đa",value:"\(budget) ngày")}
            } footer:{Text("Dành cho người nghỉ thứ Bảy và Chủ nhật. Đã tính ngày nghỉ lễ và nghỉ bù. Lịch riêng của cơ quan có thể khác.")}
            Section {
                let options = LeavePlan.suggestions(Day(max(start.id,Day.today.id)),budget:budget)
                if options.isEmpty {EmptyHint(art:"SolarDay",title:"Chưa có kỳ nghỉ từ 3 ngày",note:"Thử tăng số ngày xin nghỉ.")}
                ForEach(options){ p in
                    holidayCard(p)
                }
            } header:{PartTitle("Kỳ nghỉ dài nhất")}
        }.paper().navigationTitle("Tìm kỳ nghỉ")
    }
    /// One square per day: vermilion is a day to ask for, green is already free.
    private func strip(_ p:LeavePlan)->some View {
        LazyVGrid(columns:[GridItem(.adaptive(minimum:33,maximum:40),spacing:5)],alignment:.leading,spacing:5) {
            ForEach(Array(p.id...p.end),id:\.self){id in
                let d=Day(id),ask=p.leave.contains(id)
                VStack(spacing:0) {
                    Text(d.week==6 ? "CN":"T\(d.week+2)").font(.system(size:9,weight:.semibold)).opacity(0.85)
                    Text(String(d.d)).font(.subheadline.bold()).monospacedDigit()
                }.foregroundStyle(.white).frame(maxWidth:.infinity).frame(height:38)
                    .background(ask ? vermilion:Color(red:0.10,green:0.52,blue:0.44),in:RoundedRectangle(cornerRadius:9))
                    .accessibilityElement(children:.ignore).accessibilityLabel(d.label+(ask ? ", xin nghỉ":", được nghỉ"))
            }
        }
    }
    /// Holidays inside the break, each named once. Days in lieu are shown when the holiday itself falls on a weekend.
    private func names(_ p:LeavePlan)->[String] {
        let off=PublicHoliday.offs(Day(p.id).y).merging(PublicHoliday.offs(Day(p.end).y)){a,_ in a}
        var list=[String]()
        for id in p.id...p.end {if let name=off[id],!list.contains(name) {list.append(name)}}
        return list
    }
    private func holidayCard(_ p:LeavePlan)->some View {
        let count = (p.id...p.end).reduce(0){n,i in n+b.events.filter{$0.occurs(Day(i)) && !$0.done(Day(i))}.count}
        return VStack(alignment:.leading,spacing:11) {
            HStack(alignment:.firstTextBaseline) {
                Text("Nghỉ \(p.total) ngày").font(titleFace(22))
                Spacer()
                Chip(p.leave.isEmpty ? "Không cần xin":"Xin \(p.leave.count) ngày",tone:p.leave.isEmpty ? nil:vermilion)
            }
            Text(Day(p.id).label+" – "+Day(p.end).label).font(.subheadline).foregroundStyle(.secondary)
            FlowRow {
                ForEach(names(p),id:\.self){Chip($0)}
                if !PublicHoliday.confirmed(Day(p.id).y) {Chip("Dự kiến",tone:.orange)}
            }
            strip(p)
            if count>0 {Notice("\(count) lịch cần xem lại trong những ngày này.",warning:true)}
            Button("Nhắc chuẩn bị kỳ nghỉ") {
                var item = Reminder(start:p.id,title:"Kỳ nghỉ "+shortDate(Day(p.id))+" – "+shortDate(Day(p.end)))
                item.note = "Ngày xin nghỉ: "+p.leave.map{Day($0).label}.joined(separator:", ")
                item.alerts = [1,7];item.countdown=true
                b.edit = item
            }.buttonStyle(SoftAction(wide:true))
        }.padding(.vertical,8)
    }
}

struct CompareDates:View {
    @EnvironmentObject var b:Book
    @State private var dates:[Day]
    init(start:Day) {
        _dates = State(initialValue:[start,Day(start.id+1).safe,Day(start.id+7).safe])
    }
    var body:some View {
        ScrollView {
            VStack(spacing:16) {
                ToolHero("Destiny","Đặt ba ngày cạnh nhau","So ngày âm, giờ hoàng đạo và số việc đã có.")
                ForEach(0..<3,id:\.self) { i in
                    let d = dates[i]
                    let plan = DayPlan(d,b.events)
                    VStack(alignment:.leading,spacing:13) {
                        HStack(spacing:12) {
                            DateLine(day:d,title:weekdays[d.week],detail:"Âm "+d.lunar+" · "+d.name)
                            DatePicker("Ngày \(i+1)",selection:Binding(get:{dates[i].date},set:{dates[i]=Day($0).safe}),in:Day(Day.range.lowerBound).date...Day(Day.range.upperBound).date,displayedComponents:.date).labelsHidden()
                        }
                        FlowRow {
                            if !d.holiday.isEmpty {Chip(d.holiday,tone:vermilion)}
                            Chip(d.lucky ? "Hoàng đạo":"Hắc đạo",tone:d.lucky ? nil:.gray)
                            Chip(plan.items.isEmpty ? "Trống lịch":"\(plan.items.count) việc",tone:plan.items.isEmpty ? nil:.blue)
                            if !plan.clashes.isEmpty {Chip("\(plan.clashes.count) việc trùng giờ",tone:.orange)}
                        }
                        VStack(alignment:.leading,spacing:6) {
                            Text("Giờ hoàng đạo").font(.caption.bold()).foregroundStyle(.secondary)
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:3),spacing:6) {
                                ForEach(d.hours,id:\.self){h in
                                    HStack(spacing:5) {
                                        PrintMark(zodiacArt[h],24)
                                        VStack(alignment:.leading,spacing:0) {
                                            Text(animals[h]).font(.caption.bold())
                                            Text("\((h*2+23)%24)–\(h*2+1)h").font(.system(size:10)).foregroundStyle(.secondary)
                                        }
                                        Spacer(minLength:0)
                                    }.padding(6).background(wheat.opacity(0.17),in:RoundedRectangle(cornerRadius:10))
                                }
                            }
                        }
                        ForEach(plan.items) { event in
                            Button{b.edit=event} label:{
                                HStack {Text(planTime(event.clock)).font(.subheadline.bold()).monospacedDigit().foregroundStyle(jadeText);Text(event.title).font(.subheadline).foregroundStyle(.primary).lineLimit(1);Spacer(minLength:0)}.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                        Button("Chọn ngày này"){ b.edit = Reminder(start:d.id) }.buttonStyle(SoftAction(tone:vermilion,wide:true))
                    }.tile(16)
                }
            }.padding(16)
        }.paper().navigationTitle("So sánh ba ngày")
    }
}

struct ActivityYear:View {
    @EnvironmentObject var b:Book
    let day:Day
    @Binding var mode:Int
    @State private var totals:[Int] = []
    private var peak:Int {totals.max() ?? 0}
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Mức độ bận · "+String(day.y)).font(titleFace(22))
            Text(peak==0 ? "Chưa có lịch trong năm" : "Bận nhất · Tháng "+totals.indices.filter{totals[$0]==peak}.map{String($0+1)}.joined(separator:", ")+" · \(peak) lượt").font(.subheadline)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:9){
                ForEach(0..<12,id:\.self) { i in
                    let count = totals.indices.contains(i) ? totals[i] : 0
                    let rate = Double(count)/Double(max(1,peak))
                    Button {
                        b.day = Day(day.first).shift(i+1-day.m)
                        mode = 1
                    } label:{
                        VStack(alignment:.leading,spacing:7){
                            Text("Tháng \(i+1)").font(.caption.bold())
                            Text("\(count)").font(titleFace(25))
                            ProgressView(value:rate).tint(rate>0.55 ? wheat : vermilion)
                        }.frame(maxWidth:.infinity,alignment:.leading).padding(11)
                        .foregroundStyle(rate>0.55 ? Color.white : Color.primary)
                        .background(pine.opacity(rate>0.55 ? 0.88 : 0.07+rate*0.45),in:RoundedRectangle(cornerRadius:14))
                    }.buttonStyle(.plain)
                }
            }
            Text("Đếm từng lần xuất hiện, gồm việc lặp và đã xong. Chạm một tháng để mở.").font(.caption).foregroundStyle(.secondary)
        }.tile().task(id:day.y){calculate()}.onChange(of:b.events){_,_ in calculate()}
    }
    private func calculate() {
        let first = Day(day.first).shift(1-day.m)
        totals = (0..<12).map { i in
            let month = first.shift(i)
            return (month.id..<(month.id+month.count)).reduce(0) { n,id in
                n + b.events.filter{$0.occurs(Day(id))}.count
            }
        }
    }
}
