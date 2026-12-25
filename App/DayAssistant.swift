import SwiftUI
import EventKit
import EventKitUI

struct PlanFields:View {
    @Binding var item:Reminder
    var body:some View {
        Section("Kế hoạch") {
            Stepper("Thời lượng · \(item.minutes) phút",value:Binding(get:{item.minutes},set:{item.duration=$0}),in:1...1440,step:15)
            TextField("Thành viên gia đình (tùy chọn)",text:Binding(get:{item.member ?? ""},set:{item.member=$0}))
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
            Section("Gõ hoặc dùng micro trên bàn phím") {
                TextField("Nhắc tôi…",text:$phrase,axis:.vertical).lineLimit(2...5)
                if let item = VietDraft.parse(phrase,now:Date()) {
                    ArtRow(art:"Bell",title:item.title,subtitle:Day(item.start).label+" · "+planTime(item.clock)+" · "+Reminder.modes[item.mode])
                    Text("\(item.minutes) phút" + (item.leadMinutes.map{" · Báo trước \($0) phút"} ?? "")).font(.subheadline)
                    if Day(item.start).date.addingTimeInterval(Double(item.clock)*60) < Date() {
                        Text("Giờ này đã qua. Chỉnh lại giờ trước khi lưu.").foregroundStyle(.orange)
                    }
                    Button("Xem lại và chỉnh sửa") { b.edit = item }
                } else if !phrase.isEmpty { Text("Chưa nhận ra ngày hoặc giờ. Thử một mẫu dưới đây.").foregroundStyle(.secondary) }
            }
            Section("Chạm để thử") {
                ForEach(["Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ","Họp thứ hai hằng tuần lúc 9h trong 45 phút nhắc trước 15 phút","Tưới cây sau 30 phút","Chuẩn bị lễ rằm hằng tháng lúc 7h","Đón mẹ ngày mai lúc 3 giờ chiều","Đi bộ mỗi ngày lúc 6:30","Đặt vé ngày 25/12 lúc 18h"],id:\.self) { sample in
                    Button(sample){phrase = sample}
                }
            }
            Text("Xử lý văn bản trên máy. Nếu thiếu giờ, dùng 08:00. Kiểm tra ngày bắt đầu và chu kỳ trước khi lưu.").font(.footnote)
        }.navigationTitle("Nhập lịch nhanh").navigationBarTitleDisplayMode(.inline)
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
struct PersonalGuide:View {
    @AppStorage("guideYear") private var year = 0
    let day:Day
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("Theo tuổi của bạn").font(titleFace(20))
                Spacer()
                Picker("Năm sinh âm lịch",selection:$year){
                    Text("Năm sinh").tag(0)
                    ForEach(1900...Day.today.y,id:\.self){i in Text(String(i)).tag(i)}
                }.pickerStyle(.menu)
            }
            if (1900...2100).contains(year) {
                let element = elements[(year-4)%60/2]
                let name = String(element.split(separator:" ").last ?? "")
                let hints = ["Kim":"Trắng, bạc · Tây, Tây Bắc","Mộc":"Xanh lá · Đông, Đông Nam","Thủy":"Xanh biển, đen · Bắc","Hỏa":"Đỏ, cam · Nam","Thổ":"Vàng, nâu · Tây Nam, Đông Bắc"]
                HStack {
                    PrintMark(zodiacArt[(year-4)%12],54)
                    VStack(alignment:.leading) {
                        Text(lunarYearName(year)+" · "+element).font(.headline)
                        Text(hints[name] ?? "").font(.subheadline)
                    }
                }
                Text("Giờ hoàng đạo đã bỏ giờ xung tuổi").font(.caption.bold())
                Text(hourText(personalHours(day,year))).font(.subheadline)
                Text("Màu và hướng xuất hành theo ngũ hành năm sinh âm lịch, chỉ để tham khảo.").font(.caption).foregroundStyle(.secondary)
            } else {Text("Chọn năm sinh âm lịch để xem màu sắc, hướng xuất hành và giờ tham khảo.").font(.subheadline)}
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
            NavigationLink("Gia phả nhiều thế hệ"){Lineage()}
            Section("Gia đình trên máy") {
                Picker("Thành viên",selection:$member) {
                    Text("Tất cả").tag("")
                    ForEach(relatives,id:\.self){Text($0).tag($0)}
                }
                Menu("Thêm ngày cần nhớ") {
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
                }
                Text("Nhập tên thành viên khi lưu. Với ngày giỗ, chọn ngày dương đầu tiên tương ứng với ngày âm bên dưới.").font(.footnote)
                ForEach(local) { p in
                    VStack(alignment:.leading,spacing:9) {
                        Button {b.edit = p.item} label:{ArtRow(art:p.item.art,title:p.item.title,subtitle:p.item.familyName+" · "+p.day.label+" · Âm "+p.day.lunar)}.buttonStyle(.plain)
                        HStack {
                            Button("Chuẩn bị") {
                                var task = Reminder(start:Day(max(Day.today.id,p.day.id-3)).id,title:"Chuẩn bị "+p.item.title)
                                task.member = p.item.familyName
                                task.category = 7
                                task.priority = true
                                b.edit = task
                            }.buttonStyle(.bordered)
                            if calendar != nil {
                                Button("Chia sẻ kỳ này") { newEvent(p) }.buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
            Section("Ngày lễ sắp đến") {
                ForEach((0...365).map{Day(Day.today.id+$0)}.filter{!$0.holiday.isEmpty && $0.holiday != "Ngày rằm" && $0.holiday != "Mùng một"}.prefix(4)) { day in
                    Button {
                        var draft = Reminder(start:day.id,title:day.holiday)
                        draft.alerts = [0,3]
                        draft.countdown = true
                        draft.member = member.isEmpty ? "Gia đình" : member
                        b.edit = draft
                    } label:{Label(day.holiday+" · "+shortDate(day),systemImage:"bell.badge")}
                }
            }
            Section("Lịch Apple dùng chung") {
                Text("Chọn lịch đã chia sẻ với gia đình trong Lịch Apple. Các thành viên có quyền sửa sẽ thấy thay đổi sau khi đồng bộ. ViePN chỉ chép kỳ bạn chọn, không tự gửi ghi chú hay ảnh.").font(.footnote)
                Button(connected ? "Tải lại lịch" : "Kết nối Lịch Apple"){ Task {await connect()} }
                if connected {
                    Picker("Lịch gia đình",selection:$calendarID){
                        Text("Chưa chọn").tag("")
                        ForEach(calendars,id:\.calendarIdentifier){ c in Text(c.title+" · "+(c.source?.title ?? "")).tag(c.calendarIdentifier) }
                    }.onChange(of:calendarID){_,_ in reload()}
                    if calendar != nil {
                        Button("Tạo trên lịch đã chọn"){newEvent(nil)}
                        Text("12 tháng tới").font(.caption)
                        ForEach(Array(entries.enumerated()),id:\.offset){ row in
                            Button {editing = FamilyEdit(event:row.element)} label:{
                                Text((row.element.title ?? "Sự kiện")+" · "+row.element.startDate.formatted(date:.numeric,time:.shortened))
                            }
                        }
                    }
                }
                if !status.isEmpty {Text(status).font(.footnote)}
            }
        }.navigationTitle("Lịch gia đình")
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
