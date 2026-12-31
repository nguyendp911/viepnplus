import SwiftUI
import AppIntents
#if canImport(AlarmKit)
import AlarmKit
import ActivityKit

@available(iOS 26.0,*)
struct FamilyAlarm:AlarmMetadata {
    var event=""
}
/// "10 phút nữa" on the ringing screen.
@available(iOS 26.0,*)
struct SnoozeAlarm:LiveActivityIntent {
    static var title:LocalizedStringResource="Nhắc lại sau 10 phút"
    static var isDiscoverable=false
    @Parameter(title:"Mã") var alarm:String
    @Parameter(title:"Tên") var name:String
    init() {}
    init(_ id:UUID,_ title:String) {alarm=id.uuidString;name=title}
    func perform() async throws->some IntentResult {
        try await RealAlarm.snooze(alarm,name)
        return .result()
    }
}
#endif

/// Real alarms, which ring even in silent mode and through Focus. They need iOS 26.
enum RealAlarm {
    enum Permission {case unsupported,ask,allowed,denied}
    private static let laterKey="alarm.later.v1"
    static var supported:Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {return true}
        #endif
        return false
    }
    static var permission:Permission {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {
            switch AlarmManager.shared.authorizationState {
            case .authorized:return .allowed
            case .denied:return .denied
            default:return .ask
            }
        }
        #endif
        return .unsupported
    }
    static func request() async->Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {return (try? await AlarmManager.shared.requestAuthorization()) == .authorized}
        #endif
        return false
    }
    /// Alarms put off for ten minutes, by code, with the moment they ring.
    private static var later:[String:Double] {
        get {(UserDefaults.standard.dictionary(forKey:laterKey) as? [String:Double] ?? [:]).filter{$0.value>Date().timeIntervalSince1970-3600}}
        set {UserDefaults.standard.set(newValue,forKey:laterKey)}
    }
    #if canImport(AlarmKit)
    @available(iOS 26.0,*)
    private static func set(_ id:UUID,_ title:String,_ time:Date) async throws {
        let snooze=AlarmButton(text:"10 phút nữa",textColor:.white,systemImageName:"zzz")
        let text=LocalizedStringResource(stringLiteral:title)
        let alert:AlarmPresentation.Alert
        if #available(iOS 26.1,*) {
            alert=AlarmPresentation.Alert(title:text,secondaryButton:snooze,secondaryButtonBehavior:.custom)
        } else {
            alert=AlarmPresentation.Alert(title:text,stopButton:AlarmButton(text:"Tắt",textColor:.white,systemImageName:"stop.fill"),secondaryButton:snooze,secondaryButtonBehavior:.custom)
        }
        let look=AlarmAttributes<FamilyAlarm>(presentation:AlarmPresentation(alert:alert),metadata:FamilyAlarm(event:id.uuidString),tintColor:Color(red:0.76,green:0.21,blue:0.115))
        let plan=AlarmManager.AlarmConfiguration<FamilyAlarm>.alarm(schedule:.fixed(time),attributes:look,secondaryIntent:SnoozeAlarm(id,title))
        _=try await AlarmManager.shared.schedule(id:id,configuration:plan)
    }
    #endif
    static func snooze(_ id:String,_ title:String) async throws {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {
            if let old=UUID(uuidString:id) {try? AlarmManager.shared.stop(id:old)}
            let time=Date().addingTimeInterval(600),fresh=UUID()
            try await set(fresh,title,time)
            later[fresh.uuidString]=time.timeIntervalSince1970
        }
        #endif
    }
    static func test() async throws {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {
            let time=Date().addingTimeInterval(10),id=UUID()
            try await set(id,"Thử báo thức ViePN",time)
            later[id.uuidString]=time.timeIntervalSince1970
        }
        #endif
    }
    /// Makes the phone hold exactly the alarms of the calendar. Returns what went wrong, or an empty text.
    @discardableResult static func sync(_ events:[Reminder],hide:Bool) async->String {
        #if canImport(AlarmKit)
        if #available(iOS 26.0,*) {
            let wants=AlarmPlan.slots(events,now:Date(),hide:hide)
            let manager=AlarmManager.shared
            guard manager.authorizationState == .authorized else{return ""}
            guard let held=try? manager.alarms else{return "Không đọc được danh sách báo thức của máy."}
            let put=later
            var busy=Set(put.keys.compactMap{UUID(uuidString:$0)})
            for a in held where a.state != .scheduled {busy.insert(a.id)}
            let step=AlarmPlan.change(held:held.map(\.id),busy:busy,wanted:wants)
            for id in step.cancel {try? manager.cancel(id:id)}
            for slot in step.add {
                if Task.isCancelled {return ""}
                do {try await set(slot.id,slot.title,slot.time)}
                catch AlarmManager.AlarmError.maximumLimitReached {return "Máy đã đủ số báo thức. Các lần sau sẽ được đặt khi báo thức gần nhất kêu xong."}
                catch {return "Chưa đặt được báo thức “\(slot.title)”. "+error.localizedDescription}
            }
        }
        #endif
        return ""
    }
}

/// Alarm choice inside the event form.
struct AlarmField:View {
    @Binding var item:Reminder
    @State private var denied=false
    var body:some View {
        Section {
            Picker(selection:Binding(get:{item.alarm ?? 0},set:{n in
                item.alarm=n==0 ? nil:n
                guard n>0,RealAlarm.permission == .ask else{return}
                Task {denied = !(await RealAlarm.request())}
            })) {
                Text("Tắt").tag(0);Text("Đúng giờ").tag(1);Text("Tối hôm trước và đúng giờ").tag(2)
            } label:{Label {Text("Báo thức")} icon:{Image(systemName:"alarm.fill").symbolRenderingMode(.monochrome).foregroundStyle(jadeText)}}
            if (item.alarm ?? 0)>0 && (denied || RealAlarm.permission == .denied) {AlarmDenied()}
        } header:{PartTitle("Báo thức thật")} footer:{
            Text(RealAlarm.supported ? "Kêu cả khi máy im lặng hoặc bật Tập trung.\((item.alarm ?? 0)==2 ? " Tối hôm trước kêu lúc \(AlarmPlan.eveHour):00.":"")":"Báo thức xuyên chế độ im lặng cần iOS 26. Trên máy này app gửi 3 thông báo, cách nhau 5 phút.")
        }
    }
}
private struct AlarmDenied:View {
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Text("ViePN chưa được phép đặt báo thức.").font(.subheadline)
            Button("Mở Cài đặt"){if let url=URL(string:UIApplication.openSettingsURLString) {UIApplication.shared.open(url)}}.buttonStyle(SoftAction())
        }
    }
}

struct AlarmPage:View {
    @EnvironmentObject private var book:Book
    @Environment(\.scenePhase) private var phase
    @AppStorage("hideReminderTitles") private var hide=false
    @State private var permission=RealAlarm.permission
    @State private var people=[Kin]()
    @State private var note=""
    @State private var warning=false
    var family:[Kin]?
    private var on:[Reminder] {book.events.filter{($0.alarm ?? 0)>0 && $0.money==nil}}
    /// A yearly day is listed once a year, so next year's repeats do not fill the page.
    private var upcoming:[AlarmSlot] {
        let year=slots.filter{$0.time.timeIntervalSinceNow<370*86_400}
        return Array((year.isEmpty ? slots:year).prefix(8))
    }
    private var slots:[AlarmSlot] {AlarmPlan.slots(book.events,now:Date(),hide:false)}
    /// Family days first, then the ones marked important.
    private var ideas:[Reminder] {
        book.events.filter{($0.alarm ?? 0)==0 && $0.money==nil && $0.shiftBatch==nil && ($0.badge==0 || $0.priority==true || $0.mode==6) && $0.nextOpen(.today) != nil}
            .sorted{($0.nextOpen(.today) ?? .max)<($1.nextOpen(.today) ?? .max)}
    }
    /// People in the family tree whose death anniversary is not in the calendar yet.
    private var missing:[Kin] {
        people.filter{p in
            guard let day=p.memorial else{return false}
            let d=Day(day)
            return !book.events.contains{e in e.badge==0 && (e.member==p.name || e.title.localizedCaseInsensitiveContains(p.name) || (e.mode==6 && Day(e.start).lm==d.lm && Day(e.start).ld==d.ld))}
        }
    }
    private func allow() async->Bool {
        if permission == .ask {_=await RealAlarm.request();permission=RealAlarm.permission}
        return permission != .denied
    }
    private func set(_ e:Reminder,_ level:Int) {
        Task {
            if level>0 {guard await allow() else{return}}
            var row=e;row.alarm=level==0 ? nil:level
            book.save(book.events.map{$0.id==e.id ? row:$0})
        }
    }
    private func add(_ p:Kin) {
        guard let day=p.memorial else{return}
        Task {
            let ok=await allow()
            var item=Reminder(start:day,title:"Giỗ "+p.name,mode:6,category:0)
            item.member=p.name;item.alerts=[0,3,7];item.alarm=ok ? 2:nil
            if book.save(book.events+[item]) {note="Đã thêm Giỗ \(p.name) vào lịch.";warning=false}
        }
    }
    private func when(_ s:AlarmSlot)->String {
        let day=Day(s.time),gap=day.id-Day.today.id
        let minutes=Int(s.time.timeIntervalSince(day.date)/60)
        return planTime(minutes)+" · "+(gap==0 ? "hôm nay":gap==1 ? "ngày mai":"còn \(gap) ngày")+" · Âm "+day.lunar
    }
    private var status:String {
        switch permission {
        case .unsupported:return "Máy cần iOS 26 để kêu khi im lặng. Hiện app gửi 3 thông báo liền nhau."
        case .denied:return "ViePN đang bị tắt quyền báo thức."
        case .ask:return "Kêu cả khi máy im lặng hoặc bật Tập trung."
        case .allowed:return on.isEmpty ? "Kêu cả khi máy im lặng hoặc bật Tập trung.":"Đang canh \(on.count) việc cho bạn."
        }
    }
    var body:some View {
        SlabForm {
            ToolHero("Bell","Báo thức ngày quan trọng",status){
                if let next=slots.first {
                    HStack(spacing:9) {
                        FigureTile(value:planTime(Int(next.time.timeIntervalSince(Day(next.time).date)/60)),caption:"Lần tới",icon:"clock.fill")
                        FigureTile(value:Day(next.time).label,caption:next.title,icon:"calendar")
                    }
                }
            }.bareRow()
            if permission == .denied {AlarmDenied()}
            if permission == .ask {
                Button("Cho phép báo thức",systemImage:"alarm.waves.left.and.right.fill"){Task{_=await allow();book.refresh()}}.buttonStyle(SolidAction()).bareRow(10)
            }
            if !note.isEmpty {Notice(note,warning:warning).bareRow().padding(.top,8)}
            if !slots.isEmpty {
                Section {
                    ForEach(upcoming,id:\.id){s in
                        Button {book.edit=book.events.first{$0.id==s.event}} label:{DateLine(day:Day(s.time),title:s.title,detail:when(s))}.buttonStyle(.plain)
                    }
                } header:{PartTitle("Sắp kêu")}
            }
            if !on.isEmpty {
                Section {
                    ForEach(on){e in
                        Picker(selection:Binding(get:{e.alarm ?? 0},set:{set(e,$0)})) {
                            Text("Tắt").tag(0);Text("Đúng giờ").tag(1);Text("Tối trước và đúng giờ").tag(2)
                        } label:{
                            VStack(alignment:.leading,spacing:2) {
                                Text(e.title).font(.headline)
                                Text(planTime(e.clock)+" · "+Reminder.modes[e.mode]).font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                        }
                    }
                } header:{PartTitle("Đang bật")}
            }
            if !missing.isEmpty {
                Section {
                    ForEach(missing){p in
                        HStack(spacing:12) {
                            KinPortrait(person:p,size:42)
                            VStack(alignment:.leading,spacing:2) {
                                Text("Giỗ "+p.name).font(.headline)
                                Text("Ngày \(Day(p.memorial ?? 0).lunar) âm lịch").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                            Spacer(minLength:0)
                            Button("Bật"){add(p)}.buttonStyle(SoftAction())
                        }
                    }
                } header:{PartTitle("Từ gia phả")} footer:{Text("Thêm vào lịch, lặp mỗi năm theo ngày âm. Kêu 19:00 tối hôm trước và 08:00 đúng ngày.")}
            }
            if !ideas.isEmpty {
                Section {
                    ForEach(ideas.prefix(12)){e in
                        HStack(spacing:12) {
                            PrintMark(e.art,42)
                            VStack(alignment:.leading,spacing:2) {
                                Text(e.title).font(.headline)
                                if let n=e.nextOpen(.today) {Text(planTime(e.clock)+" · "+Day(n).label+" · Âm "+Day(n).lunar).font(.subheadline).foregroundStyle(Porcelain.quiet)}
                            }
                            Spacer(minLength:0)
                            Button("Bật"){set(e,e.badge==0 ? 2:1)}.buttonStyle(SoftAction())
                        }
                    }
                } header:{PartTitle("Nên bật")}
            }
            if on.isEmpty && missing.isEmpty && ideas.isEmpty {
                EmptyHint(art:"Ancestor",title:"Chưa có ngày quan trọng",note:"Thêm ngày giỗ trong Gia phả hoặc Kế hoạch, rồi bật báo thức tại đây.")
            }
            if permission == .allowed {
                Section {
                    Button("Kêu thử sau 10 giây",systemImage:"speaker.wave.2.fill"){
                        Task {
                            do {try await RealAlarm.test();note="Khóa máy và chờ 10 giây. Bạn có thể gạt im lặng để thử.";warning=false}
                            catch {note=error.localizedDescription;warning=true}
                        }
                    }.buttonStyle(SoftAction(wide:true)).bareRow()
                } footer:{Text("App giữ \(AlarmPlan.limit) lần kêu gần nhất và tự đặt tiếp mỗi khi bạn mở app. Giờ tính theo giờ Việt Nam.")}
            }
        }.paper().navigationTitle("Báo thức").navigationBarTitleDisplayMode(.inline)
        .task {
            if let family=family {people=family} else {people=(try? await Task.detached{try KinStorage.load()}.value)?.people ?? []}
        }
        .task(id:book.events){
            guard permission == .allowed else{return}
            let issue=await RealAlarm.sync(book.events,hide:hide)
            if !issue.isEmpty {note=issue;warning=true}
        }
        .onChange(of:phase){_,p in if p == .active {permission=RealAlarm.permission}}
    }
}
