import SwiftUI
import PhotosUI
import UserNotifications
import EventKit
import UniformTypeIdentifiers

let inks:[Color] = [Color(red:0.77,green:0.21,blue:0.11),Color(red:0.04,green:0.44,blue:0.38),.indigo,.pink,.orange,.purple,.blue,.brown,.mint,.cyan]
let themes = ["Sơn son","Ngọc bích","Chàm","Sen hồng","Mai vàng","Huế","Biển Đông","Gốm","Lúa non","Trời thu"]
@main struct ViePN:App {
    @StateObject var book = Book()
    @AppStorage("ink") var ink = 0
    @AppStorage("style") var style = 0
    var body:some Scene {
        WindowGroup {
            Home().environmentObject(book)
                .environment(\.locale,Locale(identifier:"vi_VN")).environment(\.timeZone,zone)
                .environment(\.calendar,vn).tint(inks[ink])
                .preferredColorScheme(style == 0 ? nil : (style == 1 ? .light : .dark))
        }
    }
}
@MainActor final class Book:ObservableObject {
    @Published var day = Day.today
    @Published var tab = 0
    @Published var events:[Reminder] = []
    @Published var edit:Reminder?
    @Published var error = ""
    let path = URL.documentsDirectory.appendingPathComponent("ViePN.json")
    var task:Task<Void,Never>?
    init() {
        if FileManager.default.fileExists(atPath:path.path) {
            do { events = try decode(Data(contentsOf:path)) } catch { self.error = error.localizedDescription }
        }
    }
    func decode(_ data:Data) throws -> [Reminder] {
        let a = try JSONDecoder().decode([Reminder].self,from:data)
        guard Set(a.map(\.id)).count==a.count, a.allSatisfy({ Day.range.contains($0.start) && Reminder.modes.indices.contains($0.mode) && inks.indices.contains($0.color) && (0..<24).contains($0.hour) && (0..<60).contains($0.minute) && $0.alerts.allSatisfy{ (0...30).contains($0) } }) else { throw CocoaError(.fileReadCorruptFile) }
        return a
    }
    func save(_ a:[Reminder]) {
        do {
            try JSONEncoder().encode(a).write(to:path,options:.atomic)
            events = a
            refresh()
        } catch { self.error = error.localizedDescription }
    }
    func refresh() {
        task?.cancel()
        task = Task {
            let center = UNUserNotificationCenter.current()
            do {
                if events.contains(where:{ !$0.alerts.isEmpty }) {
                    let ok = try await center.requestAuthorization(options:[.alert,.sound])
                    if !ok { self.error = "Hãy bật thông báo cho ViePN Plus trong Cài đặt iOS." }
                }
                guard !Task.isCancelled else { return }
                var queue:[(Date,String)] = []
                for item in events where !item.alerts.isEmpty {
                    var n = Day.today.id
                    for _ in 0..<68 {
                        guard let day = item.next(n),Day.range.contains(day) else { break }
                        for offset in item.alerts {
                            let time = Day(day-offset).date.addingTimeInterval(Double(item.hour*3600+item.minute*60))
                            if time > Date() { queue.append((time,item.title+" · "+Day(day).label)) }
                        }
                        if item.mode==0 { break }
                        n = day+1
                    }
                }
                center.removeAllPendingNotificationRequests()
                for (i,pair) in queue.sorted(by:{$0.0<$1.0}).prefix(60).enumerated() {
                    guard !Task.isCancelled else { return }
                    let content = UNMutableNotificationContent()
                    content.title = pair.1
                    content.sound = .default
                    var parts = vn.dateComponents([.year,.month,.day,.hour,.minute],from:pair.0)
                    parts.timeZone = zone
                    let trigger = UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)
                    try await center.add(UNNotificationRequest(identifier:"vp-\(i)",content:content,trigger:trigger))
                }
            } catch { self.error = error.localizedDescription }
        }
    }
    func open(_ date:Day) { day = date.safe; tab = 0 }
}
struct Home:View {
    @EnvironmentObject var b:Book
    @Environment(\.scenePhase) var phase
    @State var last = Day.today
    var body:some View {
        TabView(selection:$b.tab) {
            NavigationStack { Today() }.tabItem { Label("Hôm nay",systemImage:"sun.max") }.tag(0)
            NavigationStack { CalendarPage() }.tabItem { Label("Lịch",systemImage:"calendar") }.tag(1)
            NavigationStack { Events() }.tabItem { Label("Sự kiện",systemImage:"bell") }.tag(2)
            NavigationStack { Tools() }.tabItem { Label("Tiện ích",systemImage:"square.grid.2x2") }.tag(3)
            NavigationStack { Settings() }.tabItem { Label("Cài đặt",systemImage:"gearshape") }.tag(4)
        }
        .sheet(item:$b.edit) { Editor(item:$0) }
        .alert("ViePN Plus",isPresented:Binding(get:{!b.error.isEmpty},set:{_ in b.error = ""})) { Button("Đóng"){} } message:{Text(b.error)}
        .onOpenURL { url in if url.scheme=="viepn",let i = Int(url.lastPathComponent), Day.range.contains(i) { b.open(Day(i)) } }
        .onChange(of:phase,initial:true) { _,p in
            if p == .active { roll(); b.refresh() }
        }
        .onReceive(Timer.publish(every:60,on:.main,in:.common).autoconnect()) { _ in roll() }
    }
    func roll() { if last != Day.today { if b.day == last { b.day = .today }; last = .today } }
}
struct Events:View {
    @EnvironmentObject var b:Book
    @State var query = ""
    var body:some View {
        List {
            Section("Sắp tới và đã lưu") {
                ForEach(b.events.filter { query.isEmpty || ($0.title+" "+$0.note).localizedCaseInsensitiveContains(query) }.sorted { ($0.next(Day.today.id) ?? Int.max) < ($1.next(Day.today.id) ?? Int.max) }) { e in
                    Button { b.edit = e } label:{
                        let next = e.next(Day.today.id)
                        VStack(alignment:.leading) {
                            Label(e.title,systemImage:"circle.fill").foregroundStyle(inks[e.color])
                            Text((next.map { Day($0).label } ?? "Đã qua")+" · "+Reminder.modes[e.mode]).font(.caption).foregroundStyle(.secondary)
                        }
                    }.swipeActions { Button("Xóa",role:.destructive){ b.save(b.events.filter{$0.id != e.id}) } }
                }
                if b.events.isEmpty { Text("Thêm ngày giỗ, sinh nhật hoặc lịch hẹn bằng dấu +.") }
            }
            Section("Nhắc định kỳ") {
                ForEach([1,15],id:\.self) { n in
                    Button(n==1 ? "Nhắc mùng một" : "Nhắc ngày rằm") {
                        let i = Day.today.id
                        if let d = (i...i+30).first(where:{Day($0).ld==n}) {
                            b.edit = Reminder(start:d,title:n==1 ? "Mùng một" : "Ngày rằm",mode:5)
                        }
                    }
                }
            }
            Text("Lịch nhắc theo giờ Việt Nam. Mỗi lần mở ứng dụng sẽ cập nhật 60 thông báo gần nhất.").font(.footnote)
        }.navigationTitle("Sự kiện").searchable(text:$query)
        .toolbar { Button("Thêm",systemImage:"plus"){ b.edit = Reminder(start:b.day.id) } }
    }
}
struct Editor:View {
    @EnvironmentObject var b:Book
    @Environment(\.dismiss) var dismiss
    @State var item:Reminder
    @State var picture:PhotosPickerItem?
    @State var result = ""
    var body:some View {
        NavigationStack {
            Form {
                TextField("Tên sự kiện",text:$item.title)
                TextField("Ghi chú",text:$item.note,axis:.vertical)
                DatePicker("Ngày",selection:Binding(get:{Day(item.start).date},set:{item.start = Day($0).safe.id}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                Text("Âm lịch "+Day(item.start).lunar+" · "+Day(item.start).yearName)
                Picker("Lặp",selection:$item.mode) { ForEach(0..<7,id:\.self){Text(Reminder.modes[$0]).tag($0)} }
                if item.mode>=5 { Text("Tháng thiếu dùng ngày cuối tháng. Giỗ tháng nhuận dùng tháng thường khi năm đó không nhuận tháng này.").font(.footnote) }
                Picker("Màu",selection:$item.color) { ForEach(0..<10,id:\.self){Text(themes[$0]).tag($0)} }
                Section("Thông báo · UTC+7") {
                    Stepper("Giờ \(item.hour)",value:$item.hour,in:0...23)
                    Stepper("Phút \(item.minute)",value:$item.minute,in:0...59)
                    ForEach([0,1,3,7],id:\.self){ n in
                        Toggle(n==0 ? "Đúng ngày" : "Trước \(n) ngày",isOn:Binding(get:{item.alerts.contains(n)},set:{ on in
                            item.alerts.removeAll{$0==n}
                            if on { item.alerts.append(n) }
                        }))
                    }
                }
                PhotosPicker("Chọn ảnh",selection:$picture,matching:.images)
                    .onChange(of:picture){ _,p in Task {
                        if let data = try? await p?.loadTransferable(type:Data.self),let image = UIImage(data:data) {
                            item.photo = image.preparingThumbnail(of:CGSize(width:960,height:960))?.jpegData(compressionQuality:0.8)
                        }
                    }}
                if let data = item.photo,let image = UIImage(data:data) {
                    Image(uiImage:image).resizable().scaledToFit()
                    Button("Bỏ ảnh"){item.photo = nil}
                }
                Button("Chép lần đầu sang Lịch Apple"){ Task { await export() } }.disabled(item.title.isEmpty)
                Text(result)
            }.navigationTitle("Chi tiết").toolbar {
                ToolbarItem(placement:.cancellationAction){ Button("Hủy"){ dismiss() } }
                ToolbarItem(placement:.confirmationAction){ Button("Lưu"){ b.save(b.events.filter{$0.id != item.id}+[item]); dismiss() }.disabled(item.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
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
            e.endDate = e.startDate.addingTimeInterval(3600)
            try store.save(e,span:.thisEvent)
            result = "Đã thêm vào Lịch Apple"
        } catch { result = error.localizedDescription }
    }
}