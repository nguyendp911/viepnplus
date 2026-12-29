import Security
import SwiftUI
import UserNotifications

/// The key of the group. In the keychain where the signing allows it, else in a file that iOS locks with the passcode.
enum GroupVault {
    private static func query(_ name:String)->[CFString:Any] {[kSecClass:kSecClassGenericPassword,kSecAttrService:"vn.nguyendp911.viepnplus.nhom",kSecAttrAccount:name]}
    private static func file(_ name:String)->URL {URL.applicationSupportDirectory.appendingPathComponent("NhomKhoa-"+name+".json")}
    private static func load(_ name:String)->Data? {
        var q=query(name),out:CFTypeRef?
        q[kSecReturnData]=true
        return SecItemCopyMatching(q as CFDictionary,&out)==errSecSuccess ? out as? Data:try? Data(contentsOf:file(name))
    }
    static func read()->GroupPass? {load("nhom").flatMap{try? JSONDecoder().decode(GroupPass.self,from:$0)}}
    static func write(_ pass:GroupPass)throws {try keep(JSONEncoder().encode(pass),"nhom")}
    static func erase() {drop("nhom")}
    /// The code of the owner of a server. It outlives the group, so that this phone can start another one there.
    static func owner(_ server:String)->String? {
        load("chu").flatMap{try? JSONDecoder().decode([String:String].self,from:$0)}?[server]
    }
    static func keep(owner code:String,_ server:String) {
        var all=load("chu").flatMap{try? JSONDecoder().decode([String:String].self,from:$0)} ?? [:]
        all[server]=code
        if let data=try? JSONEncoder().encode(all) {try? keep(data,"chu")}
    }
    private static func keep(_ data:Data,_ name:String)throws {
        drop(name)
        let file=file(name)
        var q=query(name)
        q[kSecValueData]=data;q[kSecAttrAccessible]=kSecAttrAccessibleAfterFirstUnlock
        if SecItemAdd(q as CFDictionary,nil) != errSecSuccess {
            try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
            try data.write(to:file,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
        }
    }
    private static func drop(_ name:String) {
        SecItemDelete(query(name) as CFDictionary)
        try? FileManager.default.removeItem(at:file(name))
    }
}

/// The family group on this phone: who is in it, what is shared, and when it was last brought up to date.
@MainActor final class FamilyGroup:ObservableObject {
    static let shared=FamilyGroup()
    struct Kind:Identifiable {
        let id:String
        let title:String
        let note:String
        let art:String
    }
    static let kinds=[Kind(id:"gp",title:"Gia phả",note:"Hồ sơ, chân dung, quan hệ",art:"MemoryTree"),
                      Kind(id:"lich",title:"Ngày giỗ, sinh nhật",note:"Và lịch bạn chọn chia sẻ",art:"Ancestor"),
                      Kind(id:"hop",title:"Hộp thời gian",note:"Lời chúc, đến giao thừa mới mở",art:"Gift"),
                      Kind(id:"ke",title:"Chuyện ông bà kể",note:"Các bản ghi lời kể",art:"Folk0")]
    private static let folder=URL.applicationSupportDirectory.appendingPathComponent("NhomGiaDinh",isDirectory:true)
    nonisolated private static let seen="group.seen",told="group.told"
    nonisolated static func shareKey(_ kind:String)->String {"group.share."+kind}

    @Published private(set) var pass:GroupPass?
    @Published private(set) var members=[GroupMember]()
    @Published private(set) var people=[String:GroupPerson]()
    @Published private(set) var news=[GroupNews]()
    @Published private(set) var busy=false
    @Published private(set) var last:Date?
    @Published private(set) var bytes=0.0
    @Published private(set) var limit=0.0
    @Published var trouble=""
    /// A link that was opened or scanned, waiting for a yes.
    @Published var pending:GroupOffer?
    private var engine:GroupEngine?
    private var roster:GroupPeople
    private var book:Book?
    private var again=false
    private var soon:Task<Void,Never>?
    private let live:Bool

    init(live:Bool=true) {
        self.live=live
        roster=GroupPeople(Self.folder.appendingPathComponent("Nguoi.json"))
        guard live else{return}
        pass=GroupVault.read()
        if let data=try? Data(contentsOf:Self.folder.appendingPathComponent("Tin.json")) {news=(try? JSONDecoder().decode([GroupNews].self,from:data)) ?? []}
        if let p=pass {
            let e=GroupEngine(p,folder:Self.folder)
            engine=e
            Task {await self.show(e)}
        }
    }
    var linked:Bool {pass != nil}
    var me:String {pass?.member ?? ""}
    func name(_ member:String)->String {people[member]?.name ?? "Người nhà"}
    func use(_ book:Book) {self.book=book}
    private func show(_ e:GroupEngine) async {
        let s=await e.state
        members=s.members;bytes=s.bytes;limit=s.limit
        people=await roster.all
        if s.cursor>0 {UserDefaults.standard.set(s.cursor,forKey:Self.seen)}
        if let mine=members.first(where:{$0.id==me}),mine.boss != pass?.boss,var p=pass {
            p.boss=mine.boss;pass=p
            try? GroupVault.write(p)
        }
    }

    // MARK: Coming and going
    private func begin(_ p:GroupPass,_ name:String) async throws {
        do {try GroupVault.write(p)} catch {
            // Without its key this phone could never come back; do not leave a ghost in the group.
            try? await GroupWire(p.server,p).leave()
            throw error
        }
        try? FileManager.default.removeItem(at:Self.folder)
        roster=GroupPeople(Self.folder.appendingPathComponent("Nguoi.json"))
        let clean=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40))
        try await roster.set(p.member,GroupPerson(name:clean))
        if (UserDefaults.standard.string(forKey:CapsuleStore.nameKey) ?? "").isEmpty {UserDefaults.standard.set(clean,forKey:CapsuleStore.nameKey)}
        UserDefaults.standard.set(0,forKey:Self.seen);UserDefaults.standard.set(0,forKey:Self.told)
        people=await roster.all
        news=[];trouble="";last=nil
        engine=GroupEngine(p,folder:Self.folder)
        pass=p
        Task {
            _=try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])
            await sync()
        }
    }
    /// Whoever makes the first group on a server becomes its owner, without typing anything.
    func create(_ server:String,code:String?,name:String) async throws {
        guard pass==nil else{throw BackupPack.Problem("Máy này đã ở trong một nhóm. Hãy rời nhóm đó trước.")}
        let made=try await GroupWire(server).create(owner:code ?? GroupVault.owner(server))
        if let owner=made.owner {GroupVault.keep(owner:owner,server)}
        try await begin(made.pass,name)
    }
    /// The owner comes back on a new phone as an ordinary member and takes the role again.
    func claim(_ code:String?) async throws {
        guard let p=pass else{return}
        guard let owner=code ?? GroupVault.owner(p.server) else{throw GroupTrouble.owner}
        try await GroupWire(p.server,p).own(owner)
        GroupVault.keep(owner:owner,p.server)
        await sync()
    }
    func accept(_ link:GroupLink,name:String) async throws {
        switch link {
        case .owner(let server,let code):
            if pass != nil {try await claim(code)} else {try await create(server,code:code,name:name)}
        case .invite(let server,let code,let key):
            guard pass==nil else{throw BackupPack.Problem("Máy này đã ở trong một nhóm. Hãy rời nhóm đó trước khi vào nhóm mới.")}
            try await begin(GroupWire(server).join(code,key:key),name)
        }
    }
    func invite() async throws->(link:GroupLink,until:Date) {
        guard let p=pass else{throw GroupTrouble.removed}
        let i=try await GroupWire(p.server,p).invite()
        return (.invite(server:p.server,code:i.code,key:p.key),Date(timeIntervalSince1970:i.until))
    }
    func uninvite() async throws {
        guard let p=pass else{return}
        try await GroupWire(p.server,p).uninvite()
    }
    func kick(_ member:String) async throws {
        guard let p=pass else{return}
        try await GroupWire(p.server,p).kick(member)
        await sync()
    }
    /// Leaves, or as the owner takes everything off the server. What is on this phone stays.
    func leave(closing:Bool) async throws {
        guard let p=pass else{return}
        let wire=GroupWire(p.server,p)
        do {if closing {try await wire.close()} else {try await wire.leave()}} catch GroupTrouble.removed {}
        await forget()
    }
    private func forget() async {
        guard let p=pass else{return}
        GroupVault.erase()
        GroupEngine.forget(p,folder:Self.folder)
        try? FileManager.default.removeItem(at:Self.folder)
        pass=nil;engine=nil;members=[];people=[:];news=[];last=nil
        roster=GroupPeople(Self.folder.appendingPathComponent("Nguoi.json"))
        // A later group starts from a clean slate: nothing is shared with it by an old choice.
        if let b=book,b.events.contains(where:{$0.family==true}) {b.save(b.events.map{var r=$0;if r.family==true {r.family=nil};return r})}
        let files=AlbumFiles()
        for var photo in (try? await files.list().0) ?? [] where photo.family==true {photo.family=nil;try? await files.update(photo)}
    }
    func rename(_ name:String,kin:UUID?) async {
        let clean=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40))
        guard linked,!clean.isEmpty else{return}
        do {
            try await roster.set(me,GroupPerson(name:clean,kin:kin))
            people=await roster.all
            nudge()
        } catch {trouble=error.localizedDescription}
    }

    // MARK: Keeping up
    static func shares(_ kind:String)->Bool {UserDefaults.standard.object(forKey:shareKey(kind)) as? Bool ?? true}
    private func sources(_ book:Book)->[GroupSource] {
        var list:[GroupSource]=[roster]
        // The tree goes first: voices are filed under its people.
        if Self.shares("gp") {list.append(GroupKinSource(roster))}
        if Self.shares("lich") {list.append(GroupDaySource(book))}
        if Self.shares("hop") {list.append(GroupBoxSource(.shared))}
        if Self.shares("ke") {list.append(GroupVoiceSource())}
        list.append(GroupPhotoSource())
        return list
    }
    /// A moment after something changed, so that a row of edits goes out together.
    func nudge() {
        guard live,linked else{return}
        soon?.cancel()
        soon=Task {
            do {try await Task.sleep(for:.seconds(2))} catch{return}
            // Not cancelled by the next change once it is under way.
            Task {await self.sync()}
        }
    }
    func sync() async {
        guard live,let e=engine,let book=book,UIApplication.shared.isProtectedDataAvailable else{return}
        if busy {again=true;return}
        busy=true
        // Lets an upload finish when the phone is put away.
        var hold=UIBackgroundTaskIdentifier.invalid
        hold=UIApplication.shared.beginBackgroundTask(withName:"nhom"){UIApplication.shared.endBackgroundTask(hold);hold = .invalid}
        defer{
            busy=false
            if hold != .invalid {UIApplication.shared.endBackgroundTask(hold)}
            if again {again=false;nudge()}
        }
        do {
            let r=try await e.round(sources(book))
            guard engine===e else{return}
            trouble=r.trouble ?? ""
            last=Date()
            if !r.news.isEmpty {
                news=GroupNews.add(r.news,to:news)
                try? JSONEncoder().encode(news).write(to:Self.folder.appendingPathComponent("Tin.json"),options:.atomic)
            }
            await show(e)
        } catch GroupTrouble.removed {
            await forget()
            trouble=GroupTrouble.removed.localizedDescription
        } catch is CancellationError {}
        catch {trouble=error.localizedDescription}
    }
    /// In the background the phone is usually locked and nothing can be stored. Asking whether there is news needs only the key.
    nonisolated static func peek() async {
        guard let p=GroupVault.read() else{return}
        let db=UserDefaults.standard,since=max(db.integer(forKey:seen),db.integer(forKey:told))
        guard let found=try? await GroupWire(p.server,p).peek(since),found.count>0 else{return}
        db.set(found.last,forKey:told)
        let content=UNMutableNotificationContent()
        content.title="Nhóm gia đình"
        content.body="Người nhà vừa gửi \(found.count) mục mới. Mở ViePN Plus để xem."
        content.threadIdentifier="nhom"
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:"nhom",content:content,trigger:nil))
    }
    nonisolated static var exists:Bool {GroupVault.read() != nil}

    // MARK: Links
    @discardableResult func open(_ text:String)->Bool {
        guard let link=GroupLink.read(text) else{return false}
        pending=GroupOffer(link:link)
        return true
    }
    #if targetEnvironment(simulator)
    func pose(_ graph:KinGraph) {
        let ids=["a","b","c","d"].map{String(repeating:$0,count:32)}
        pass=GroupPass(server:GroupLink.home,group:ids[0],member:ids[0],token:"",boss:true,key:Data(repeating:7,count:32))
        let now=Date().timeIntervalSince1970
        members=ids.enumerated().map{GroupMember(id:$1,boss:$0==0,made:now-9e5,seen:now-[20,400,7200,200_000][$0])}
        let kin=graph.people
        people=[ids[0]:GroupPerson(name:"Minh An",kin:kin[0].id),ids[1]:GroupPerson(name:"Mẹ Hà",kin:kin[2].id),ids[2]:GroupPerson(name:"Ngọc Lan",kin:kin[3].id),ids[3]:GroupPerson(name:"Dì Út")]
        news=[GroupNews(kind:"hop",author:ids[1],at:Date().addingTimeInterval(-300)),GroupNews(kind:"anh",author:ids[2],count:6,at:Date().addingTimeInterval(-5000)),GroupNews(kind:"gp",author:ids[1],at:Date().addingTimeInterval(-90_000)),GroupNews(kind:"ai",author:ids[3],at:Date().addingTimeInterval(-200_000))]
        last=Date().addingTimeInterval(-25);bytes=186_000_000;limit=2_147_483_648
    }
    #endif
}
struct GroupOffer:Identifiable {
    let id=UUID()
    let link:GroupLink
}

/// Sits behind the tabs: keeps the phone up to date while it is in use, and asks before following a link.
struct GroupGate:View {
    @ObservedObject private var group=FamilyGroup.shared
    @EnvironmentObject private var book:Book
    @Environment(\.scenePhase) private var phase
    var body:some View {
        Color.clear
            .task(id:phase) {
                group.use(book)
                guard phase == .active else{
                    if phase == .background {Task {await group.sync()}}
                    return
                }
                while !Task.isCancelled {
                    // Its own task: leaving the app must not cut an upload short.
                    let round=Task {await group.sync()}
                    await round.value
                    do {try await Task.sleep(for:.seconds(group.trouble.isEmpty ? 30:90))} catch{return}
                }
            }
            .sheet(item:$group.pending){offer in GroupEntry(link:offer.link)}
    }
}
