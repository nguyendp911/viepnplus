import SwiftUI
import EventKit
import EventKitUI

struct PlanFields:View {
    @Binding var item:Reminder
    var body:some View {
        Section("Kế hoạch") {
            Stepper("Thời lượng · \(item.minutes) phút",value:Binding(get:{item.minutes},set:{item.duration=$0}),in:1...1440,step:15)
            TextField("Thành viên gia đình (tùy chọn)",text:Binding(get:{item.member ?? ""},set:{item.member=$0}))
            Picker("Nhóm báo cáo",selection:Binding(get:{item.lifeArea ?? (item.familyName.isEmpty ? (item.badge==7 ? 0:3):1)},set:{item.lifeArea=$0})){
                ForEach(LifePlanner.areas.indices,id:\.self){i in Text(LifePlanner.areas[i]).tag(i)}
            }
            if item.money != nil {
                TextField("Số tiền có dấu",value:Binding(get:{item.money ?? 0},set:{item.money=$0}),format:.number).keyboardType(.numbersAndPunctuation)
                Text("Số âm là khoản chi, số dương là khoản thu.").font(.caption)
                if (item.money ?? 0)<0 {
                    Picker("Nhóm chi tiêu",selection:Binding(get:{item.spend ?? 0},set:{item.spend=$0})) {
                        ForEach(Wallet.groups.indices,id:\.self){Text(Wallet.groups[$0]).tag($0)}
                    }
                }
            }
            if let leave=item.leaveBefore {
                Text("Xuất phát trước \(leave) phút")
                Button("Bỏ nhắc xuất phát"){item.leaveBefore=nil}
            }
            Toggle("Quan trọng",isOn:Binding(get:{item.priority == true},set:{item.priority=$0}))
            Toggle("Đếm ngược trên Hôm nay",isOn:Binding(get:{item.countdown ?? (!item.familyName.isEmpty || [0,1,2,4,5].contains(item.badge))},set:{item.countdown=$0}))
            if item.duration == nil {Text("Mặc định tính 30 phút nếu chưa đặt thời lượng.").font(.caption)}
        }
    }
}

struct SentenceEntry:View {
    @EnvironmentObject var b:Book
    @State private var phrase = ""
    var body:some View {
        Form {
            ToolHero("Bell","Gõ một câu là xong","Viết như đang nhắn tin, ViePN tách ngày, giờ và chu kỳ.").bareRow()
            Section {
                TextField("Nhắc tôi…",text:$phrase,axis:.vertical).lineLimit(2...5).font(.title3)
                if let item = VietDraft.parse(phrase,now:Date()) {
                    DateLine(day:Day(item.start),title:item.title,detail:weekdays[Day(item.start).week]+" · "+planTime(item.clock))
                    FlowRow {
                        Chip(Reminder.modes[item.mode])
                        Chip("\(item.minutes) phút")
                        if let lead=item.leadMinutes {Chip("Báo trước \(lead) phút")}
                    }
                    if Day(item.start).date.addingTimeInterval(Double(item.clock)*60) < Date() {
                        Notice("Giờ này đã qua. Chỉnh lại giờ trước khi lưu.",warning:true).bareRow()
                    }
                    Button("Xem lại và chỉnh sửa") { b.edit = item }.buttonStyle(SolidAction()).bareRow(10)
                } else if !phrase.isEmpty { Text("Chưa nhận ra ngày hoặc giờ. Thử một mẫu dưới đây.").foregroundStyle(.secondary) }
            } footer:{Text("Bạn có thể dùng micro trên bàn phím. Nếu thiếu giờ, ViePN dùng 08:00.")}
            Section {
                ForEach(["Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ","Họp thứ hai hằng tuần lúc 9h trong 45 phút nhắc trước 15 phút","Tưới cây sau 30 phút","Chuẩn bị lễ rằm hằng tháng lúc 7h","Đón mẹ ngày mai lúc 3 giờ chiều","Đi bộ mỗi ngày lúc 6:30","Đặt vé ngày 25/12 lúc 18h"],id:\.self) { sample in
                    Button {phrase = sample} label:{
                        HStack(spacing:11) {
                            Image(systemName:"text.quote").foregroundStyle(jadeText)
                            Text(sample).foregroundStyle(.primary).multilineTextAlignment(.leading)
                            Spacer(minLength:0)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            } header:{PartTitle("Chạm để thử")}
        }.paper().navigationTitle("Nhập lịch nhanh").navigationBarTitleDisplayMode(.inline)
    }
}

func minuteNow(_ now:Date)->Int { vn.component(.hour,from:now)*60+vn.component(.minute,from:now) }
func shortDate(_ d:Day)->String { "\(d.d)/\(d.m)" }
func personalHours(_ d:Day,_ year:Int)->[Int] {d.hours.filter{($0+6)%12 != (year-4)%12}}
func hourText(_ hours:[Int])->String {hours.map{animals[$0]+" "+String(($0*2+23)%24)+"–"+String($0*2+1)+"h"}.joined(separator:"  ·  ")}
struct MorningBrief:View {
    @EnvironmentObject var b:Book
    @AppStorage("city") var city = 0
    @State private var weather = ""
    @State private var sky:LocalSky?
    let day:Day
    var body:some View {
        TimelineView(.everyMinute) { tick in
            let plan = DayPlan(day,b.events)
            let current = day == Day(tick.date)
            let now = current ? minuteNow(tick.date) : 0
            let remaining = plan.items.filter{!$0.done(day)}
            let next = remaining.first{$0.clock+$0.minutes>now}
            let important = remaining.filter{$0.priority == true}
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text(current ? (now<720 ? "Chào buổi sáng" : (now<1080 ? "Chào buổi chiều" : "Chào buổi tối")) : weekdays[day.week]).font(titleFace(23))
                    Spacer()
                    Text("Âm "+day.lunar).font(.subheadline.bold()).foregroundStyle(wheat)
                }
                HStack {
                    Text("\(plan.items.count) việc · \(important.count) quan trọng")
                    Spacer()
                    if current { Text("\(now*100/1440)% ngày").monospacedDigit() }
                }.font(.caption.bold())
                if current { DayMeter(fraction:Double(now)/1440) }
                RiverBanner(day:day,sky:current ? sky : nil)
                HStack {
                    PhaseGlobe(day:day).frame(width:40,height:40)
                    Text("Trăng ngày \(day.ld) · ước tính").font(.caption)
                    Spacer()
                    if current,let sky {Text("↑ "+planTime(sky.dawn)+"   ↓ "+planTime(sky.dusk)).font(.caption.bold())}
                }
                if let next {
                    Button {b.edit = next} label:{
                        Label(planTime(next.clock)+"   "+next.title,systemImage:"clock.fill").font(.headline).multilineTextAlignment(.leading)
                    }.buttonStyle(.plain)
                } else {
                    Text(remaining.isEmpty ? (plan.items.isEmpty ? "Bạn chưa có lịch hẹn." : "Đã hoàn thành mọi việc.") : "Còn \(remaining.count) việc chưa đánh dấu xong.").font(.subheadline)
                }
                if let urgent = important.first,urgent.id != next?.id {
                    Label(urgent.title,systemImage:"star.fill").font(.subheadline).foregroundStyle(wheat)
                }
                if current {
                    Menu {
                        ForEach(0..<3,id:\.self){i in Button(cities[i]){city=i}}
                    } label:{
                        Label(cities[city]+" · "+(weather.isEmpty ? "Đang tải…" : weather),systemImage:"cloud.sun.fill").font(.caption).multilineTextAlignment(.leading)
                    }
                    Link("Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption2)
                }
                KoreanDaily(day:day)

            }.foregroundStyle(.white).padding(17).background(LinearGradient(colors:[pine,Color(red:0.05,green:0.36,blue:0.34)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:23))
        }.task(id:"\(city)-\(day.id)") {
            guard day == .today else {return}
            weather = ""
            sky = nil
            let report = await LocalSky.read(city)
            if !Task.isCancelled { sky = report; weather = report?.summary ?? "Chưa có dự báo" }
        }
    }
}

struct Workday:View {
    @EnvironmentObject var b:Book
    let day:Day
    @State private var duration = 30
    var body:some View {
        TimelineView(.everyMinute) { tick in
            let plan = DayPlan(day,b.events)
            let start = day == Day(tick.date) ? max(480,minuteNow(tick.date)+1) : 480
            let free = plan.slots(from:start,length:duration)
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("Lịch trình").font(titleFace(21))
                    Spacer()
                    Text("\(plan.items.filter{$0.done(day)}.count)/\(plan.items.count) xong").font(.caption.bold())
                    Button { b.edit = Reminder(start:day.id) } label:{ Image(systemName:"plus.circle.fill").font(.title2) }.accessibilityLabel("Thêm việc")
                }
                if !plan.clashes.isEmpty {Label("Có lịch trùng giờ · chạm để sửa",systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange).font(.subheadline.bold())}
                ForEach(plan.items) { item in
                    taskRow(item,conflict:plan.clashes.contains(item.id))
                }
                Divider()
                HStack {
                    Text("Giờ trống").font(.headline)
                    Spacer()
                    Picker("Thời lượng",selection:$duration) { ForEach([15,30,60,90,120],id:\.self){ n in Text("\(n) phút").tag(n) } }.pickerStyle(.menu)
                }
                if free.isEmpty {Text("Không còn khoảng phù hợp từ 8h đến 21h.").font(.footnote)}
                else {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack { ForEach(free,id:\.self){ t in
                            Button(planTime(t)) { var draft = Reminder(start:day.id,hour:t/60,minute:t%60);draft.duration = duration;b.edit=draft }.buttonStyle(.bordered)
                        } }
                    }
                }
                Text("Tính theo lịch ViePN chưa hoàn thành · UTC+7").font(.caption).foregroundStyle(.secondary)
            }.tile()
            .overlay {ArrowRain(trigger:plan.items.filter{$0.done(day)}.count).id(day.id).clipShape(RoundedRectangle(cornerRadius:21))}
        }
    }
    func taskRow(_ item:Reminder,conflict:Bool)->some View {
        HStack(spacing:10) {
            Button {
                var events = b.events
                guard let i = events.firstIndex(where:{$0.id==item.id}) else {return}
                var done = Set(events[i].completed ?? [])
                if !done.insert(day.id).inserted {done.remove(day.id)}
                events[i].completed = done.sorted()
                b.save(events)
            } label:{ DoneMedallion(done:item.done(day)) }
            .accessibilityLabel(item.done(day) ? "Đánh dấu chưa xong" : "Hoàn thành")
            Button {b.edit=item} label:{
                HStack {
                    Text(planTime(item.clock)).font(.subheadline.monospacedDigit().bold()).foregroundStyle(conflict ? Color.red : inks[item.color])
                    VStack(alignment:.leading) {
                        Text(item.title).strikethrough(item.done(day)).font(.headline)
                        Text("\(item.minutes) phút"+(item.familyName.isEmpty ? "" : " · "+item.familyName)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if conflict {Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(.orange)}
                    if item.priority==true {Image(systemName:"star.fill").foregroundStyle(.yellow)}
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }
}

private struct Milestone:Identifiable {
    let item:Reminder
    let day:Day
    var id:UUID {item.id}
}
private func milestones(_ events:[Reminder],from:Day,family:Bool)->[Milestone] {
    events.compactMap { item -> Milestone? in
        let relative = !item.familyName.isEmpty || [0,1,2,4,5].contains(item.badge)
        if (family ? !relative : !(item.countdown ?? relative)) {return nil}
        guard let d = item.nextOpen(from) else { return nil }
        return Milestone(item:item,day:Day(d))
    }.sorted{$0.day.id < $1.day.id}
}
struct Moments:View {
    @EnvironmentObject var b:Book
    let day:Day
    var body:some View {
        let list = milestones(b.events,from:day,family:false)
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("Đếm ngược").font(titleFace(21))
                Spacer()
                Menu {
                    ForEach(["Sinh nhật","Ngày cưới","Kỳ nghỉ","Ngày nhận lương"],id:\.self) { name in
                        Button(name) {
                            var draft = Reminder(start:day.id,title:name)
                            draft.mode = name=="Ngày nhận lương" ? 3 : (name=="Kỳ nghỉ" ? 0 : 4)
                            draft.category = name=="Sinh nhật" ? 1 : (name=="Ngày cưới" ? 2 : 3)
                            draft.countdown = true
                            b.edit = draft
                        }
                    }
                } label:{ Label("Thêm",systemImage:"plus") }
            }
            if list.isEmpty {Text("Ghim ngày nhận lương, sinh nhật hoặc kỳ nghỉ của bạn.").font(.subheadline).foregroundStyle(.secondary)}
            ForEach(list) { p in
                Button {b.edit=p.item} label:{
                    HStack {
                        PrintMark(p.item.art,37)
                        VStack(alignment:.leading) {Text(p.item.title).font(.headline);Text(p.day.label).font(.caption)}
                        Spacer()
                        Text(p.day == day ? "Trong ngày" : "\(p.day.id-day.id) ngày").font(.headline).foregroundStyle(vermilion)
                    }
                }.buttonStyle(.plain)
            }
        }.tile()
    }
}
struct FamilyBoard:View {
    @EnvironmentObject var b:Book
    @State private var member = ""
    @State private var store = EKEventStore()
    @State private var calendars:[EKCalendar] = []
    @AppStorage("familyCalendarId") private var calendarID = ""
    @State private var entries:[EKEvent] = []
    @State private var status = ""
    @State private var editing:FamilyEdit?
    @State private var connected = false
    private var calendar:EKCalendar? { calendars.first{$0.calendarIdentifier==calendarID} }
    private var relatives:[String] { Array(Set(b.events.map{$0.familyName}.filter{!$0.isEmpty})).sorted() }
    private var local:[Milestone] {milestones(b.events,from:.today,family:true).filter{member.isEmpty || $0.item.familyName==member}}
    var body:some View {
        List {
            ToolHero("Folk0","Ngày của cả nhà",local.isEmpty ? "Thêm ngày giỗ, sinh nhật, ngày cưới để không ai quên.":"\(local.count) ngày cần nhớ sắp tới.").bareRow()
            Section {NavigationLink{Lineage()} label:{ArtRow(art:"MemoryTree",title:"Gia phả nhiều thế hệ",subtitle:"Chân dung và quan hệ họ hàng")}}
            Section {
                if !relatives.isEmpty {
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:7) {
                            ForEach([""]+relatives,id:\.self){name in
                                Button(name.isEmpty ? "Tất cả":name){member=name}
                                    .buttonStyle(SoftAction(tone:member==name ? vermilion:.secondary)).accessibilityAddTraits(member==name ? .isSelected:[])
                            }
                        }.padding(.vertical,2)
                    }
                }
                if local.isEmpty {EmptyHint(art:"Ancestor",title:"Chưa có ngày nào",note:"Nhập tên thành viên khi lưu. Với ngày giỗ, chọn ngày dương đầu tiên ứng với ngày âm bên dưới.")}
                ForEach(local) { p in
                    VStack(alignment:.leading,spacing:10) {
                        Button {b.edit = p.item} label:{
                            HStack(spacing:8) {
                                DateLine(day:p.day,title:p.item.title,detail:p.item.familyName+" · Âm "+p.day.lunar)
                                Text(p.day.id<=Day.today.id ? "Hôm nay":"còn \(p.day.id-Day.today.id) ngày").font(.caption.weight(.semibold)).foregroundStyle(p.day.id-Day.today.id<=7 ? vermilion:jadeText)
                                PrintMark(p.item.art,38)
                            }
                        }.buttonStyle(.plain)
                        HStack {
                            Button("Chuẩn bị") {
                                var task = Reminder(start:Day(max(Day.today.id,p.day.id-3)).id,title:"Chuẩn bị "+p.item.title)
                                task.member = p.item.familyName
                                task.category = 7
                                task.priority = true
                                b.edit = task
                            }.buttonStyle(SoftAction(wide:true))
                            if calendar != nil {
                                Button("Chia sẻ kỳ này") { newEvent(p) }.buttonStyle(SoftAction(wide:true))
                            }
                        }
                    }.padding(.vertical,5)
                }
                Menu {
                    ForEach([0,1,2,7],id:\.self){i in
                        Button(occasionNames[i]) {
                            var draft = Reminder(start:Day.today.id,title:occasionNames[i])
                            draft.category = i
                            draft.mode = i==0 ? 6 : (i==7 ? 0 : 4)
                            draft.member = member
                            draft.alerts = [0,1,7]
                            draft.countdown = true
                            b.edit = draft
                        }
                    }
                } label:{Label("Thêm ngày cần nhớ",systemImage:"plus.circle.fill").font(.headline).foregroundStyle(jadeText)}
            } header:{PartTitle("Gia đình trên máy")}
            Section {
                ForEach((0...365).map{Day(Day.today.id+$0)}.filter{!$0.holiday.isEmpty && $0.holiday != "Ngày rằm" && $0.holiday != "Mùng một"}.prefix(4)) { day in
                    Button {
                        var draft = Reminder(start:day.id,title:day.holiday)
                        draft.alerts = [0,3]
                        draft.countdown = true
                        draft.member = member.isEmpty ? "Gia đình" : member
                        b.edit = draft
                    } label:{
                        HStack {
                            DateLine(day:day,title:day.holiday,detail:"Âm "+day.lunar)
                            Image(systemName:"bell.badge").foregroundStyle(jadeText)
                        }
                    }.buttonStyle(.plain)
                }
            } header:{PartTitle("Ngày lễ sắp đến")} footer:{Text("Chạm một ngày để đặt nhắc cho cả nhà.")}
            Section {
                Button(connected ? "Tải lại lịch" : "Kết nối Lịch Apple"){ Task {await connect()} }.buttonStyle(SoftAction(wide:true))
                if connected {
                    Picker("Lịch gia đình",selection:$calendarID){
                        Text("Chưa chọn").tag("")
                        ForEach(calendars,id:\.calendarIdentifier){ c in Text(c.title+" · "+(c.source?.title ?? "")).tag(c.calendarIdentifier) }
                    }.onChange(of:calendarID){_,_ in reload()}
                    if calendar != nil {
                        Button("Tạo trên lịch đã chọn"){newEvent(nil)}.buttonStyle(SoftAction(wide:true))
                        if entries.isEmpty {Text("Lịch này chưa có sự kiện trong 12 tháng tới.").font(.subheadline).foregroundStyle(.secondary)}
                        ForEach(Array(entries.enumerated()),id:\.offset){ row in
                            Button {editing = FamilyEdit(event:row.element)} label:{
                                DateLine(day:Day(row.element.startDate),title:row.element.title ?? "Sự kiện",detail:row.element.startDate.formatted(date:.omitted,time:.shortened))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                if !status.isEmpty {Notice(status).bareRow()}
            } header:{PartTitle("Lịch Apple dùng chung")} footer:{Text("Chọn lịch đã chia sẻ với gia đình trong Lịch Apple. Các thành viên có quyền sửa sẽ thấy thay đổi sau khi đồng bộ. ViePN chỉ chép kỳ bạn chọn, không tự gửi ghi chú hay ảnh.")}
        }.paper().navigationTitle("Lịch gia đình")
        .sheet(item:$editing,onDismiss:{reload()}){ edit in CalendarEditor(store:store,event:edit.event) }
    }
    @MainActor private func connect() async {
        do {
            guard try await store.requestFullAccessToEvents() else {status="Cần cấp quyền truy cập lịch trong Cài đặt.";return}
            calendars = store.calendars(for:.event).filter{$0.allowsContentModifications}
            connected = true
            status = calendars.isEmpty ? "Chưa có lịch cho phép sửa." : ""
            reload()
        } catch { status = error.localizedDescription }
    }
    private func reload() {
        guard let c = calendar else { entries = [];return }
        let query = store.predicateForEvents(withStart:Day.today.date,end:Day(Day.today.id+366).date,calendars:[c])
        entries = store.events(matching:query).sorted{$0.startDate < $1.startDate}
    }
    private func newEvent(_ p:Milestone?) {
        guard let c = calendar else {return}
        let e = EKEvent(eventStore:store)
        e.calendar = c
        e.title = p?.item.title ?? ""
        e.startDate = p.map{$0.day.date.addingTimeInterval(Double($0.item.clock)*60)} ?? Date().addingTimeInterval(3600)
        e.endDate = e.startDate.addingTimeInterval(Double(p?.item.minutes ?? 30)*60)
        editing = FamilyEdit(event:e)
    }
}
private struct FamilyEdit:Identifiable {let id = UUID();let event:EKEvent}
private struct CalendarEditor:UIViewControllerRepresentable {
    let store:EKEventStore
    let event:EKEvent
    @Environment(\.dismiss) var dismiss
    final class Delegate:NSObject,EKEventEditViewDelegate {
        var close:()->Void
        init(_ close:@escaping ()->Void){self.close=close}
        func eventEditViewController(_ controller:EKEventEditViewController,didCompleteWith action:EKEventEditViewAction) {close()}
    }
    func makeCoordinator()->Delegate {Delegate{dismiss()}}
    func makeUIViewController(context:Context)->EKEventEditViewController {
        let vc = EKEventEditViewController()
        vc.eventStore=store
        vc.event=event
        vc.editViewDelegate=context.coordinator
        return vc
    }
    func updateUIViewController(_ controller:EKEventEditViewController,context:Context){}
}

struct ScheduleCheck:View {
    @Binding var item:Reminder
    let events:[Reminder]
    var body:some View {
        let check=ScheduleAdvice(item,events:events,now:Date())
        if !check.conflicts.isEmpty {
            Section("Trùng lịch trong ViePN") {
                Label(check.conflicts.map{$0.label}.joined(separator:", "),systemImage:"exclamationmark.triangle").foregroundStyle(.orange)
                if check.alternatives.isEmpty {
                    Text("Chưa tìm thấy giờ trống chung từ 7h đến 22h.")
                } else {
                    Text("Đổi giờ cho cả lịch · Đã kiểm tra \(check.checked) lần hẹn sắp tới")
                    HStack {
                        ForEach(check.alternatives,id:\.self) { t in
                            Button(planTime(t)){item.hour=t/60;item.minute=t%60}.buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }
}
