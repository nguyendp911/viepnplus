import SwiftUI
import UserNotifications

/// The box on this phone. Every page and every received file goes through the shared one.
@MainActor final class CapsuleStore:ObservableObject {
    static let shared=CapsuleStore(CapsuleShelf(folder:home),keeps:true)
    nonisolated static let mineKey="capsule.mine",nameKey="capsule.name",openedKey="capsule.opened"
    nonisolated static var home:URL {URL.applicationSupportDirectory.appendingPathComponent("Capsule",isDirectory:true)}

    /// What the last received files brought.
    struct Arrival:Identifiable {
        let id=UUID()
        let title:String
        let text:String
        let warning:Bool
    }
    @Published private(set) var notes=[CapsuleNote]()
    @Published private(set) var mine:Set<UUID>
    @Published private(set) var openedYears:Set<Int>
    @Published var arrival:Arrival?
    let shelf:CapsuleShelf
    /// False for the samples of the screenshots, which leave no trace in the settings.
    private let keeps:Bool
    private var taking=false

    init(_ shelf:CapsuleShelf,keeps:Bool) {
        self.shelf=shelf
        self.keeps=keeps
        let db=UserDefaults.standard
        mine=keeps ? Set((db.stringArray(forKey:Self.mineKey) ?? []).compactMap{UUID(uuidString:$0)}):[]
        openedYears=keeps ? Set((db.array(forKey:Self.openedKey) as? [Int]) ?? []):[]
        load()
    }
    func load() {notes=shelf.read()}
    func list(_ year:Int)->[CapsuleNote] {notes.filter{$0.year==year && !$0.gone}}
    var years:[Int] {Set(notes.filter{!$0.gone}.map(\.year)).sorted(by:>)}
    func isMine(_ note:CapsuleNote)->Bool {mine.contains(note.id)}

    func open(_ year:Int) {
        openedYears.insert(year)
        if keeps {UserDefaults.standard.set(openedYears.sorted(),forKey:Self.openedKey)}
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["capsule-\(year)"])
    }
    private func own(_ id:UUID) {
        mine.insert(id)
        if keeps {UserDefaults.standard.set(mine.map(\.uuidString).sorted(),forKey:Self.mineKey)}
    }
    func put(_ note:CapsuleNote,pictures:[String:Data]) async throws {
        let shelf=shelf
        try await Task.detached(priority:.userInitiated){try shelf.write(note,adding:pictures)}.value
        own(note.id)
        load()
        if keeps {Task {await remind(note.year)}}
    }
    /// My own words are taken back everywhere at the next sending; somebody else's part only leaves this phone.
    func remove(_ note:CapsuleNote)throws {
        if isMine(note) {try shelf.write(note.taken(Date()))} else {try shelf.erase(note.id)}
        load()
    }
    func pack(_ year:Int,from who:String) async throws->URL {
        let shelf=shelf,name=CapsuleBox.fileName(year,who)
        // Taken back parts travel too.
        let list=notes.filter{$0.year==year}
        return try await Task.detached(priority:.userInitiated){try shelf.pack(list,named:name)}.value
    }

    /// Parts that came through the family group.
    func arrived(_ years:Set<Int>) {
        load()
        if keeps {Task {for year in years {await remind(year)}}}
    }

    // MARK: Receiving
    func take(_ url:URL) async {
        let shelf=shelf
        do {
            let fresh=try await Task.detached(priority:.userInitiated){()->[CapsuleNote] in
                let scope=url.startAccessingSecurityScopedResource()
                defer{if scope {url.stopAccessingSecurityScopedResource()}}
                return try shelf.take(url)
            }.value
            load()
            let parts=fresh.filter{!$0.gone}
            if parts.isEmpty {
                arrival=Arrival(title:"Không có gì mới",text:"Hộp của bạn đã có đủ các phần trong tệp này.",warning:false)
            } else {
                Feel.done()
                let later=parts.contains{!CapsuleBox.isOpen($0.year,Date())}
                arrival=Arrival(title:"Đã bỏ vào hộp",text:"Vừa nhận phần của "+CapsuleBox.names(parts)+"."+(later ? " Đến giao thừa mới xem được.":""),warning:false)
            }
            // Asking for permission may take a while; the next file must not wait for it.
            Task {for year in Set(parts.map(\.year)) {await remind(year)}}
        } catch {arrival=Arrival(title:"Chưa nhận được",text:error.localizedDescription,warning:true)}
    }
    private static var inbox:URL {URL.documentsDirectory.appendingPathComponent("Inbox",isDirectory:true)}
    /// iOS copies a file opened from Zalo or AirDrop into the Inbox folder. Looking there also finds
    /// files that arrived while the app was still locked.
    func sweep() async {
        guard keeps,!taking else{return}
        taking=true
        defer{taking=false}
        while let file=waiting().first {
            await take(file)
            do {try FileManager.default.removeItem(at:file)} catch {return}
        }
    }
    private func waiting()->[URL] {
        let files=(try? FileManager.default.contentsOfDirectory(at:Self.inbox,includingPropertiesForKeys:nil)) ?? []
        return files.filter{$0.pathExtension.lowercased()==CapsuleShelf.kind}.sorted{$0.lastPathComponent<$1.lastPathComponent}
    }
    func receive(_ url:URL) async {
        if url.path.contains("/Documents/Inbox/") {await sweep()} else {await take(url)}
    }

    // MARK: The bell at midnight
    private func remind(_ year:Int) async {
        guard let time=CapsuleBox.opening(year),time>Date() else{return}
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["PREVIEW_TAB"] != nil {return}
        #endif
        let center=UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options:[.alert,.sound])) == true else{return}
        let content=UNMutableNotificationContent()
        content.title="Chúc mừng năm mới!"
        content.body="Hộp thời gian của gia đình đã mở được rồi. Mời cả nhà cùng xem."
        content.sound = .default
        var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:time)
        parts.timeZone=zone
        try? await center.add(UNNotificationRequest(identifier:"capsule-\(year)",content:content,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
    }
    /// After a backup was put back: the files and settings are there, the bell is not.
    func restored() async {
        let db=UserDefaults.standard
        mine.formUnion((db.stringArray(forKey:Self.mineKey) ?? []).compactMap{UUID(uuidString:$0)})
        openedYears.formUnion((db.array(forKey:Self.openedKey) as? [Int]) ?? [])
        load()
        for year in years {await remind(year)}
    }
}

/// Sits behind the tabs: takes in files that were opened with the app and calls the family at midnight.
struct CapsuleGate:View {
    @ObservedObject private var store=CapsuleStore.shared
    @Environment(\.scenePhase) private var phase
    @State private var showing=false
    private func call() async {
        await store.sweep()
        // A page opened by hand shows its own countdown; here it is only about the other tabs.
        while !Task.isCancelled {
            let now=Date(),year=CapsuleBox.season(now)
            guard !store.list(year).isEmpty,!store.openedYears.contains(year),let time=CapsuleBox.opening(year) else{return}
            if time<=now {
                // Only the first days, so that a box left closed on purpose does not come up all month.
                // In the house the family is watching the fireworks, and the chest there opens on its own.
                if now.timeIntervalSince(time)<3*86400,!CapsulePage.onScreen,!MemoryHouse.onScreen {showing=true}
                return
            }
            guard time.timeIntervalSince(now)<86400 else{return}
            do {try await Task.sleep(for:.seconds(time.timeIntervalSince(now)+0.05))} catch{return}
        }
    }
    var body:some View {
        Color.clear
            .task(id:phase){if phase == .active {await call()}}
            .onOpenURL{url in
                if url.isFileURL && url.pathExtension.lowercased()==CapsuleShelf.kind {Task {await store.receive(url)}}
            }
            .alert(store.arrival?.title ?? "",isPresented:Binding(get:{store.arrival != nil && !CapsulePage.onScreen},set:{if !$0 {store.arrival=nil}}),presenting:store.arrival){item in
                if !item.warning {Button("Xem hộp"){store.arrival=nil;showing=true}}
                Button("Đóng",role:.cancel){}
            } message:{item in Text(item.text)}
            .fullScreenCover(isPresented:$showing){
                NavigationStack {
                    CapsulePage().toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){showing=false}}}
                }
            }
    }
}
