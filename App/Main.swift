import ActivityKit
import BackgroundTasks
import Combine
import SwiftUI
import PhotosUI
import UserNotifications
import EventKit
import UniformTypeIdentifiers

let inks:[Color] = [Porcelain.red,Porcelain.sea,.indigo,.pink,.orange,.purple,.blue,.brown,.mint,.cyan]
let themes = ["Sơn son","Ngọc bích","Chàm","Sen hồng","Mai vàng","Huế","Biển Đông","Gốm","Lúa non","Trời thu"]
@main struct ViePN:App {
    @StateObject var book = Book()
    @AppStorage("ink") var ink = 1
    @AppStorage("style") var style = 0
    init() {SystemLook.install()}
    var body:some Scene {
        WindowGroup {
            ProtectedHome().environmentObject(book)
                .environment(\.locale,Locale(identifier:"vi_VN")).environment(\.timeZone,zone)
                .environment(\.calendar,vn).tint(inks[inks.indices.contains(ink) ? ink:0])
                .preferredColorScheme(style == 0 ? nil : (style == 1 ? .light : .dark))
        }
        .backgroundTask(.appRefresh(Book.refreshTask)){await book.refreshQuietly()}
    }
}
@MainActor final class Book:ObservableObject {
    @Published var day = Day.today
    @Published var tab = 0
    @Published var events:[Reminder] = []
    @Published var edit:Reminder?
    @Published var error = ""
    let path = URL.documentsDirectory.appendingPathComponent("ViePN.json")
    @Published var cloudStatus=""
    @Published var cloudBusy=false
    var canSync:Bool {readable}
    private var readable=true
    var task:Task<Void,Never>?
    init() {
        load()
    }
    func decode(_ data:Data) throws -> [Reminder] {
        let a = try JSONDecoder().decode([Reminder].self,from:data)
        guard Set(a.map(\.id)).count==a.count, a.allSatisfy({ Day.range.contains($0.start) && Reminder.modes.indices.contains($0.mode) && inks.indices.contains($0.color) && (0..<24).contains($0.hour) && (0..<60).contains($0.minute) && [0,5,15,30,60].contains($0.leadMinutes ?? 0) && $0.validPremiumFields && $0.alerts.allSatisfy{ (0...30).contains($0) } }) else { throw CocoaError(.fileReadCorruptFile) }
        return a
    }
    @discardableResult func save(_ a:[Reminder],upload:Bool=true)->Bool {
        guard a.allSatisfy({$0.validPremiumFields}) else{error="Số tiền hoặc giờ khởi hành không hợp lệ.";return false}
        guard readable else {error="Không thể ghi đè khi chưa đọc được lịch cũ.";return false}
        do {
            try JSONEncoder().encode(a).write(to:path,options:.atomic)
            events = a
            refresh()
            FamilyGroup.shared.nudge()
            if upload && UserDefaults.standard.bool(forKey:"cloud.v3") {Task{await self.cloudSync()}}
            return true
        } catch { self.error = error.localizedDescription;return false }
    }
    /// Before the first unlock after a restart the file cannot be read, so a background launch has to try again later.
    private func load() {
        guard FileManager.default.fileExists(atPath:path.path) else{return}
        do {
            events=try decode(Data(contentsOf:path))
            if !readable {error="";readable=true}
        } catch {readable=false;self.error="Chưa đọc được lịch. Dữ liệu gốc vẫn được giữ. Hãy mở lại ứng dụng sau khi mở khóa máy."}
    }
    static let refreshTask="vn.nguyendp911.viepnplus.nhac"
    func askForRefresh() {
        let family=FamilyGroup.exists
        guard family || events.contains(where:{!$0.alerts.isEmpty || ($0.alarm ?? 0)>0}) else{return}
        let request=BGAppRefreshTaskRequest(identifier:Self.refreshTask)
        request.earliestBeginDate=Date().addingTimeInterval(family ? 3600:12*3600)
        try? BGTaskScheduler.shared.submit(request)
    }
    func refreshQuietly() async {
        askForRefresh()
        refresh()
        await task?.value
        await StoryReminder.sync()
        await FamilyGroup.peek()
    }
    func refresh() {
        if !readable {load()}
        guard readable else{return}
        let taps=PlanStore.taps
        if !taps.isEmpty {
            PlanStore.taps=[:]
            let merged=PlanBoard.apply(taps,to:events)
            if merged != events {
                if !save(merged) {PlanStore.taps=taps}
                return
            }
        }
        AtelierSync.agenda(events)
        let previous=task
        previous?.cancel()
        task = Task {
            await previous?.value
            guard !Task.isCancelled else{return}
            await RealAlarm.sync(events,hide:UserDefaults.standard.bool(forKey:"hideReminderTitles"))
            guard !Task.isCancelled else{return}
            let nudge = !RealAlarm.supported
            let center = UNUserNotificationCenter.current()
            do {
                if events.contains(where:{ !$0.alerts.isEmpty || ($0.leadMinutes ?? 0) > 0 || ($0.leaveBefore ?? 0)>0 || (nudge && ($0.alarm ?? 0)>0) }) {
                    let ok = try await center.requestAuthorization(options:[.alert,.sound])
                    if !ok { return }
                }
                guard !Task.isCancelled else { return }
                let hide = UserDefaults.standard.bool(forKey:"hideReminderTitles")
                var queue=[(slot:AlertSlot,title:String,body:String)]()
                let now=Date()
                for item in events where !item.alerts.isEmpty || (item.leadMinutes ?? 0) > 0 || (item.leaveBefore ?? 0)>0 || (nudge && (item.alarm ?? 0)>0) {
                    var n = Day.today.id
                    for _ in 0..<68 {
                        guard let day = item.nextOpen(Day(n)),Day.range.contains(day) else { break }
                        let due = Day(day).date.addingTimeInterval(Double(item.hour*3600+item.minute*60))
                        var leads = Set(item.alerts.map { $0 * 1440 })
                        if let lead = item.leadMinutes, lead > 0 { leads.insert(lead) }
                        if let t=item.leaveBefore,t>0 {leads.insert(t)}
                        if nudge && (item.alarm ?? 0)>0 {
                            leads.formUnion(AlarmPlan.nudges)
                            if item.alarm==2 {leads.insert(1440+item.clock-AlarmPlan.eveHour*60)}
                        }
                        for lead in leads {
                            let time = due.addingTimeInterval(-Double(lead*60))
                            guard time>now else{continue}
                            let kind = item.category == 7 ? "Nhắc việc" : "Nhắc lịch"
                            let when = String(format:"%02d:%02d",item.hour,item.minute)+" · "+Day(day).label
                            let prefix = lead==item.leaveBefore ? "Đến giờ xuất phát" : lead <= 0 ? "Đến giờ" : (lead < 1440 ? "Còn \(lead) phút" : lead%1440 != 0 ? "Ngày mai" : "Còn \(lead/1440) ngày")
                            queue.append((AlertSlot(time:time,item:item.id,day:day,vital:item.badge<=2 && [4,6].contains(item.mode)),hide ? kind : item.title,prefix+" · "+when))
                        }
                        if item.mode==0 { break }
                        n = day+1
                    }
                }
                guard !Task.isCancelled else{return}
                let pending=await center.pendingNotificationRequests()
                guard !Task.isCancelled else{return}
                let old=pending.map(\.identifier).filter{$0.hasPrefix("vp-")}
                center.removePendingNotificationRequests(withIdentifiers:old)
                // iOS keeps 64 alerts per app. Letters have their own, and one place is left for the reminder to come back.
                let others=pending.count-old.count
                let picked=AlertQueue.pick(queue.map(\.slot),limit:max(8,63-others))
                func add(_ id:String,_ title:String,_ body:String,_ thread:String,_ time:Date) async throws {
                    let content=UNMutableNotificationContent()
                    content.title=title
                    content.body=body
                    content.threadIdentifier=thread
                    content.sound = .default
                    var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:time)
                    parts.timeZone=zone
                    try await center.add(UNNotificationRequest(identifier:id,content:content,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
                }
                for (i,n) in picked.chosen.enumerated() {
                    guard !Task.isCancelled else{return}
                    let row=queue[n]
                    try await add("vp-\(i)",row.title,row.body,row.slot.item.uuidString,row.slot.time)
                }
                if let missed=picked.missed {
                    // Normally the background refresh moves this forward and it is never seen.
                    let time=max(Date().addingTimeInterval(3600),missed.addingTimeInterval(-86_400))
                    try await add("vp-more","Mở ViePN để nhắc tiếp","Các lịch phía sau đang chờ. Mở ứng dụng một lần để không bỏ sót.","vp-more",time)
                }
            } catch { self.error = error.localizedDescription }
        }
    }
    func open(_ date:Day) { day = date.safe; tab = 0 }
}
struct Home:View {
    @EnvironmentObject var b:Book
    @Environment(\.scenePhase) var phase
    @State private var showPet=false
    @State private var showHouse=false
    @State private var lockPage:LifeTool?
    @State private var atelier:AtelierKind?
    @State private var koreanLesson:Day?
    @AppStorage("korean.slow") private var slowKorean=false
    @AppStorage("korean.favorites") private var koreanFavorites=""
    @State var last = Day.today
    @ObservedObject private var dock=DockState.shared
    /// The lit tab of the bar. Beside the TabView the bar kept showing the tab before the change,
    /// so it is told the new number in an update of its own.
    @State private var lit=0
    /// A new number builds the tab again from its first page.
    @State private var roots=[0,0,0,0,0]
    private func root<Page:View>(_ i:Int,@ViewBuilder _ page:()->Page)->some View {
        // The stack keeps its number to itself. Seen by the TabView, five pages numbered 0 were one page
        // to iOS, which then reported the first tab whatever was open.
        ZStack {NavigationStack(root:page).id(roots[i])}.toolbar(.hidden,for:.tabBar).tag(i)
    }
    private func choose(_ i:Int) {
        if b.tab==i {roots[i]+=1} else {b.tab=i;Feel.tick()}
    }
    /// The bar stands below the pages, not over them, so nothing ends up behind it.
    private var tabs:some View {
        VStack(spacing:0) {
            // Only the dock and links choose a tab, so nothing the system writes back is taken.
            TabView(selection:Binding(get:{b.tab},set:{_ in})) {
                root(0){Today()}
                root(1){CalendarPage()}
                root(2){Events()}
                root(3){Tools()}
                root(4){Settings()}
            }
            if !dock.hidden {TabDock(tab:lit,tap:choose)}
        }.background(Porcelain.ground.ignoresSafeArea())
        .onReceive(b.$tab.receive(on:DispatchQueue.main)){lit=$0}
        .onReceive(NotificationCenter.default.publisher(for:UIResponder.keyboardWillShowNotification)){_ in dock.typing=true}
        .onReceive(NotificationCenter.default.publisher(for:UIResponder.keyboardWillHideNotification)){_ in dock.typing=false}
    }
    var body:some View {
        tabs.background {CapsuleGate()}.background {GroupGate()}
        #if targetEnvironment(simulator)
        .fullScreenCover(isPresented:.constant((Int(ProcessInfo.processInfo.environment["PREVIEW_TAB"] ?? "") ?? 0) >= 5)){
            NavigationStack {
                switch ProcessInfo.processInfo.environment["PREVIEW_TAB"] {
                case "6": RiteReader(r:Rite.all[3],x:.today)
                case "7": SeasonGuide(x:.today)
                case "8": ShortcutExchange()
                case "19": PetRoom()
                case "20": PetProof()
                case "25": LeafGuide(photo:UIImage(named:"Brocade"))
                case "23": Lineage(showcase:true)
                case "24": Lineage()
                case "18": TodayCardProof()
                case "17","26","27": AlbumTimeline(showcase:true)
                case "16": Color.clear.task{checkVersionTwo()}
                case "40":PremiumHome()
                case "41":LivingWorld()
                case "42":VillageProof()
                case "43":FilmProof()
                case "44":SeoulCalendar()
                case "45":Treasury()
                case "46":PetShowcase()
                case "47":AuraShowcase()
                case "48":EffectProof()
                case "30":AtelierHub()
                case "31":AtelierGifts()
                case "32":AtelierDetail(kind:.studio)
                case "90":LifeProof(page:90)
                case "91":LifeProof(page:91)
                case let tab? where ["92","93","94","95"].contains(tab):WelcomeProof(page:(Int(tab) ?? 92)-92)
                case "9": WidgetGallery(day:.today).task { exportWidgetProofs() }
                case let tab? where HomeProof.pages.contains(Int(tab) ?? 0):HomeProof(page:Int(tab) ?? 0)
                case let tab? where TetProof.pages.contains(Int(tab) ?? 0):TetProof(page:Int(tab) ?? 0)
                case let tab? where CapsuleProof.pages.contains(Int(tab) ?? 0):CapsuleProof(page:Int(tab) ?? 0)
                case let tab? where KeepsakeProof.pages.contains(Int(tab) ?? 0):KeepsakeProof(page:Int(tab) ?? 0)
                case let tab? where StoryProof.pages.contains(Int(tab) ?? 0):StoryProof(page:Int(tab) ?? 0)
                case let tab? where GroupProof.pages.contains(Int(tab) ?? 0):GroupProof(page:Int(tab) ?? 0)
                case let tab? where LockProof.pages.contains(Int(tab) ?? 0):LockProof(page:Int(tab) ?? 0)
                case let tab? where ToolProof.pages.contains(Int(tab) ?? 0):ToolProof(page:Int(tab) ?? 0)
                case let tab? where SheetProof.pages.contains(Int(tab) ?? 0):SheetProof(page:Int(tab) ?? 0)
                case let tab? where CraftProof.pages.contains(Int(tab) ?? 0):CraftProof(page:Int(tab) ?? 0)
                default: LockStudio(selected:.today)
                }
            }
        }
        .onAppear {
            PreviewWalk.listen()
            if let tab = ProcessInfo.processInfo.environment["PREVIEW_TAB"].flatMap(Int.init), tab<5 { b.tab = tab }
        }
        #endif
        .sheet(isPresented:$showPet) {
            NavigationStack {PetRoom().toolbar{
                ToolbarItem(placement:.cancellationAction){Button("Đóng"){showPet=false}}
            }}
        }
        .fullScreenCover(isPresented:$showHouse) {
            NavigationStack {MemoryHouse().toolbar{
                ToolbarItem(placement:.cancellationAction){Button("Đóng"){showHouse=false}}
            }}
        }
        .sheet(item:$lockPage){tool in
            NavigationStack {tool.page.navigationBarTitleDisplayMode(.inline).toolbar{
                ToolbarItem(placement:.cancellationAction){Button("Đóng"){lockPage=nil}}
            }}
        }
        .sheet(item:$atelier){kind in
            NavigationStack {
                AtelierDetail(kind:kind)
                    .toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){atelier=nil}}}
            }
        }
        .sheet(item:$koreanLesson){day in
            KoreanReview(day:day,raw:$koreanFavorites,slow:$slowKorean)
        }
        .sheet(item:$b.edit) { Editor(item:$0) }
        .alert("ViePN Plus",isPresented:Binding(get:{!b.error.isEmpty},set:{_ in b.error = ""})) { Button("Đóng"){} } message:{Text(b.error)}
        .onOpenURL { open($0) }
        .onReceive(NotificationCenter.default.publisher(for:OpenViePN.knock)) { _ in answer() }
        .onChange(of:b.day){_,_ in if phase == .active {Feel.page()}}
        .onChange(of:phase,initial:true) { _,p in
            if p == .active { roll(); b.refresh(); finishWalks(); answer(); Task {await StoryReminder.sync()} }
            if p == .background {b.askForRefresh()}
        }
        .onReceive(Timer.publish(every:60,on:.main,in:.common).autoconnect()) { _ in roll();finishWalks() }
    }
    private func answer() {
        if let url=OpenViePN.take() {open(url)}
    }
    private func open(_ url:URL) {
        guard url.scheme == "viepn" else { return }
        if url.host == "nhom" {
            if !FamilyGroup.shared.open(url.absoluteString) {b.error="Liên kết nhóm gia đình không đúng hoặc bị thiếu. Hãy nhờ người gửi gửi lại."}
            return
        }
        if url.host == "atelier",let kind=AtelierKind(rawValue:url.lastPathComponent) {
            atelier=kind
            return
        }
        if url.host == "korean",let id=Int(url.lastPathComponent),Day.range.contains(id) {
            koreanLesson=Day(id)
            return
        }
        if url.host == "today" {b.tab = 0;b.day = .today;return}
        if url.host == "pet" {showPet=true;return}
        if url.host == "house" {showHouse=true;return}
        if url.host == "khoa" {lockPage=url.lastPathComponent == "gio" ? .lockTimers:.lockWidgets;return}
        if url.host == "agenda" {
            b.tab = 2
            b.day = .today
            if b.edit == nil && ["task","event"].contains(url.lastPathComponent) {
                let next = Date().addingTimeInterval(3600)
                var draft = Reminder(start:Day(next).safe.id)
                draft.category = url.lastPathComponent == "task" ? 7 : 3
                draft.hour = vn.component(.hour,from:next)
                draft.minute = vn.component(.minute,from:next)
                b.edit = draft
            }
        } else if let i = Int(url.lastPathComponent), Day.range.contains(i) { b.open(Day(i)) }
    }
    private func finishWalks() {
        for live in Activity<PetWalk>.activities where live.attributes.end<=Date() {
            Task {await live.end(nil,dismissalPolicy:.immediate)}
        }
        Task {await LockTimer.sweep()}
    }
    func roll() { if last != Day.today { if b.day == last { b.day = .today }; last = .today; AtelierSync.agenda(b.events) } }
}
struct Events:View {
    @EnvironmentObject var b:Book
    @State private var query = ""
    @State private var searching = false
    var body:some View {
        VStack(spacing:0) {
            PageHeader("Kế hoạch",weekdays[Day.today.week]+", "+Day.today.label) {
                Button("Tìm kế hoạch",systemImage:searching ? "xmark":"magnifyingglass"){searching.toggle();query=""}
                    .buttonStyle(RoundAction()).accessibilityIdentifier("plan.search")
                Button("Thêm",systemImage:"plus"){b.edit = Reminder(start:b.day.id)}
                    .buttonStyle(RoundAction(tone:vermilion,solid:true)).accessibilityIdentifier("plan.add")
            }
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    if searching {SearchWell(prompt:"Tìm theo tên, ghi chú, người thân",text:$query)}
                    else {AgendaProgress(events:b.events)}
                    SavedAgenda(query:query)
                    if !searching {
                        VStack(alignment:.leading,spacing:13) {
                            Text("Tạo nhanh").font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
                            OccasionGrid(selected:nil,action:make)
                        }
                        SlabSection("Cách nhập và nhắc") {
                            DoorRow("Journal","Nhập lịch bằng một câu","“Họp ngày mai lúc 9 giờ”"){SentenceEntry()}
                            Divider()
                            DoorRow("Bell","Báo thức ngày quan trọng","Giỗ và việc lớn, kêu cả khi máy im lặng"){AlarmPage()}
                            Divider()
                            DoorRow("Watch","Đếm ngược trực tiếp","Màn hình khóa và Dynamic Island"){IslandPanel()}
                        }
                        ReminderSettings()
                    }
                }.padding(.horizontal,17).padding(.bottom,24)
            }.underHeader().scrollDismissesKeyboard(.immediately)
        }.paper().overlay {ArrowRain(trigger:b.events.filter{$0.occurs(.today) && $0.done(.today)}.count)}
        .navigationTitle("Kế hoạch").toolbar(.hidden,for:.navigationBar)
    }
    private func make(_ i:Int) {
        var event = Reminder(start:b.day.id)
        event.category = i
        event.mode = [6,4,4,0,5,5,0,0,0][i]
        if i==4 || i==5 {
            let d = b.day.id
            event.start = (d...min(d+30,Day.range.upperBound)).first(where:{Day($0).ld==(i==4 ? 15 : 1)}) ?? d
            event.title = occasionNames[i]
        }
        b.edit = event
    }
}
struct OccasionGrid:View {
    let selected:Int?
    let action:(Int)->Void
    var body:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:11),count:3),spacing:14) {
            ForEach(marks.indices,id:\.self){i in
                Button {action(i)} label:{ArtKey(occasionNames[i],art:marks[i],chosen:selected==i)}
                    .buttonStyle(PressDepth()).accessibilityAddTraits(selected==i ? .isSelected:[])
            }
        }
    }
}
struct Editor:View {
    @EnvironmentObject var b:Book
    @Environment(\.dismiss) var dismiss
    @State var item:Reminder
    @State var picture:PhotosPickerItem?
    @State var result = ""
    @State private var saveIssue = ""
    var body:some View {
        NavigationStack {
            SlabForm {
                HStack(spacing:14) {
                    PrintMark(item.art,58)
                    VStack(alignment:.leading,spacing:6) {
                        TextField("Tên sự kiện",text:$item.title,axis:.vertical).font(titleFace(23))
                        Text(weekdays[Day(item.start).week]+", "+Day(item.start).label+" · Âm "+Day(item.start).lunar).font(.subheadline).foregroundStyle(jadeText)
                    }
                }.padding(.vertical,5)
                if !result.isEmpty {Notice(result).bareRow()}
                Section {
                    DatePicker("Ngày",selection:Binding(get:{Day(item.start).date},set:{item.start = Day($0).safe.id}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                    DatePicker("Giờ",selection:Binding(get:{
                        vn.date(bySettingHour:item.hour,minute:item.minute,second:0,of:Day(item.start).date) ?? Day(item.start).date
                    },set:{
                        item.hour=vn.component(.hour,from:$0);item.minute=vn.component(.minute,from:$0)
                    }),displayedComponents:.hourAndMinute)
                    Picker("Lặp",selection:$item.mode) { ForEach(0..<7,id:\.self){Text(Reminder.modes[$0]).tag($0)} }
                    LabeledContent("Năm âm lịch",value:Day(item.start).yearName)
                } header:{PartTitle("Thời gian")} footer:{
                    if item.mode>=5 { Text("Tháng thiếu dùng ngày cuối tháng. Giỗ tháng nhuận dùng tháng thường khi năm đó không nhuận tháng này.") }
                    else {Text("Giờ Việt Nam, UTC+7.")}
                }
                ScheduleCheck(item:$item,events:b.events)
                Section {
                    ForEach([0,1,3,7],id:\.self){ n in
                        Toggle(n==0 ? "Đúng ngày" : "Trước \(n) ngày",isOn:Binding(get:{item.alerts.contains(n)},set:{ on in
                            item.alerts.removeAll{$0==n}
                            if on { item.alerts.append(n) }
                        }))
                    }
                    Picker("Báo thêm trước giờ",selection:Binding(get:{item.leadMinutes ?? 0},set:{ item.leadMinutes = $0 })) {
                        ForEach([0,5,15,30,60],id:\.self) { m in Text(m == 0 ? "Tắt" : "\(m) phút").tag(m) }
                    }
                } header:{PartTitle("Thông báo")}
                AlarmField(item:$item)
                GroupDayToggle(item:$item)
                Section {
                    OccasionGrid(selected:item.badge){i in item.category = i}
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(spacing:11) {
                            ForEach(0..<10,id:\.self){i in
                                Button {item.color=i} label:{
                                    Circle().fill(inks[i]).frame(width:32,height:32)
                                        .overlay {if item.color==i {Image(systemName:"checkmark").font(.footnote.bold()).foregroundStyle(.white)}}
                                        .padding(4).overlay(Circle().stroke(item.color==i ? inks[i]:.clear,lineWidth:2))
                                        .frame(width:44,height:44).contentShape(Circle())
                                }.buttonStyle(.plain).accessibilityLabel("Màu "+themes[i]).accessibilityAddTraits(item.color==i ? .isSelected:[])
                            }
                        }
                    }
                } header:{PartTitle("Hình và màu")}
                PlanFields(item:$item)
                Section {
                    TextField("Ghi chú",text:$item.note,axis:.vertical).lineLimit(2...10)
                    if let data = item.photo,let image = UIImage(data:data) {
                        Image(uiImage:image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:14))
                        Button("Bỏ ảnh",role:.destructive){item.photo = nil}
                    }
                    PhotosPicker(selection:$picture,matching:.images){Label(item.photo==nil ? "Thêm ảnh":"Đổi ảnh",systemImage:"photo")}
                        .onChange(of:picture){ _,p in Task {
                            if let data = try? await p?.loadTransferable(type:Data.self),let image = UIImage(data:data) {
                                item.photo = image.preparingThumbnail(of:CGSize(width:960,height:960))?.jpegData(compressionQuality:0.8)
                            }
                        }}
                } header:{PartTitle("Ghi chú và ảnh")}
                Button { Task { await export() } } label:{Label("Chép lần đầu sang Lịch Apple",systemImage:"calendar.badge.plus")}.disabled(item.title.isEmpty)
            }.paper().navigationTitle("Chi tiết")
            .alert("Chưa lưu được sự kiện",isPresented:Binding(get:{!saveIssue.isEmpty},set:{_ in saveIssue=""})){Button("Đóng") {}} message:{Text(saveIssue)}
            .toolbar {
                ToolbarItem(placement:.cancellationAction){ Button("Hủy"){ dismiss() } }
                ToolbarItem(placement:.confirmationAction){ Button("Lưu"){ if b.save(b.events.filter{$0.id != item.id}+[item]) {dismiss()} else {saveIssue=b.error;b.error=""} }.disabled(item.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
            }
        }
    }
    @MainActor func export() async {
        let store = EKEventStore()
        do {
            guard try await store.requestWriteOnlyAccessToEvents() else { result = "Chưa được cấp quyền";return }
            let e = EKEvent(eventStore:store)
            e.calendar = store.defaultCalendarForNewEvents
            e.title = item.title
            e.notes = item.note
            e.startDate = Day(item.start).date.addingTimeInterval(Double(item.hour*3600+item.minute*60))
            e.endDate = e.startDate.addingTimeInterval(Double(item.minutes*60))
            try store.save(e,span:.thisEvent)
            result = "Đã thêm vào Lịch Apple"
        } catch { result = error.localizedDescription }
    }
}
private struct ReminderSettings:View {
    @EnvironmentObject private var book:Book
    @Environment(\.scenePhase) private var phase
    @AppStorage("hideReminderTitles") private var hide = false
    @State private var status = "Đang kiểm tra…"
    @State private var needsPermission = false
    var body:some View {
        SlabSection("Nhắc trên màn hình khóa") {
            Button {
                if needsPermission {
                    Task {
                        do {
                            _ = try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])
                            book.refresh()
                            await check()
                        } catch { book.error = error.localizedDescription }
                    }
                } else if let url = URL(string:UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: { Label(status,systemImage:"bell.badge") }.buttonStyle(SoftAction(wide:true))
            Toggle("Ẩn tên trong thông báo",isOn:$hide).onChange(of:hide) { _,_ in book.refresh() }
            Text("Chọn Nhắc việc hoặc Lịch hẹn rồi đặt giờ. iOS có thể trì hoãn thông báo khi bật Tập trung. Ứng dụng lên lịch 60 thông báo gần nhất mỗi lần mở.").foregroundStyle(Porcelain.quiet).font(.footnote)
        }.task(id:phase) { if phase == .active { await check() } }
    }
    private func check() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        needsPermission = settings.authorizationStatus == .notDetermined
        if needsPermission { status = "Cho phép thông báo" }
        else if settings.lockScreenSetting == .enabled && settings.authorizationStatus == .authorized { status = "Đã bật · Cài đặt thông báo" }
        else { status = "Mở Cài đặt để bật Màn hình khóa" }
    }
}
