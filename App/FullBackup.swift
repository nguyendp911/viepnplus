import SwiftUI
import UniformTypeIdentifiers

/// Collects every store of the app into one BackupPack, and puts missing pieces back from one.
struct BackupStore {
    static let keys=["ink","style","motion","wall","landscape","city","guideYear","favorites","life.born","world.theme","world.collection","world.display",
        "posterArt","posterMode","posterCraft","posterWidth","posterHeight","posterBottom","posterShade","posterSticker","posterShowTitles","posterSmart","posterLive","posterLiveCalendar","posterMotion","decalX","decalY","decalSize","lunarBinding",
        "riverScene","riverDensity","tiltScene","todayPaper","timelineSeconds","albumBranchEffect","timeline.care.v1","korean.favorites","korean.slow",
        "pet.trick","pet.walkMinutes","kinFocus.v2","wallet.budget","rites.done","rites.extra","power.saver","tet.card.scene","tet.card.title","tet.card.wish","tet.card.from","tet.card.pets","sharedShortcutLink",AuraLook.key,
        "feel.sound","feel.touch","welcome.v1","house.eve","house.letters",AltarPicture.key,AltarPicture.photoKey,"firstguest.born","firstguest.name","story.weekly","story.weekday","story.hour","story.read","story.speed",
        BookDraft.key,"tree.print.title","tree.print.style","tree.print.portraits","tree.print.memorials","tree.print.couplet",CapsuleStore.mineKey,CapsuleStore.nameKey,CapsuleStore.openedKey]+LiveEffect.allCases.map(\.key)
    static let sharedKeys=["pet.selected","pet.v1.0","pet.v1.1","pet.v1.2","atelier.v1","atelier.costume","atelier.faces",LockStore.countsKey,LockStore.goalKey]
    private static let fm=FileManager.default
    static var album:URL {URL.documentsDirectory.appendingPathComponent("AlbumTimeline",isDirectory:true)}
    static var letters:URL {URL.applicationSupportDirectory.appendingPathComponent("Letters",isDirectory:true)}
    static var voices:URL {URL.applicationSupportDirectory.appendingPathComponent("Voices",isDirectory:true)}

    struct Summary:Equatable {
        var events=0,photos=0,letters=0,voices=0,designs=0
        var family=false,settings=false
        var bytes:Int64=0
        var empty:Bool {events+photos+letters+voices+designs==0 && !family}
    }
    private static func files(_ part:BackupPack.Part)->[(String,URL)] {
        func inside(_ folder:URL)->[(String,URL)] {
            let list=(try? fm.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []
            return list.sorted{$0.lastPathComponent<$1.lastPathComponent}.map{(part.rawValue+"/"+$0.lastPathComponent,$0)}.filter{BackupPack.parse($0.0) != nil}
        }
        switch part {
        case .events:return [("lich/ViePN.json",URL.documentsDirectory.appendingPathComponent("ViePN.json"))].filter{fm.fileExists(atPath:$0.1.path)}
        case .studio:return [("studio/BoSuuTap-2.json",PrivateArchive.catalog)].filter{fm.fileExists(atPath:$0.1.path)}
        case .family:return [("giapha/GiaPha-v2.json",KinStorage.url)].filter{fm.fileExists(atPath:$0.1.path)}
        case .tet:return [("tet/SoTet.json",TetStorage.url)].filter{fm.fileExists(atPath:$0.1.path)}
        case .stories:return [("chuyen/ChuyenKe.json",StoryShelf.index)].filter{fm.fileExists(atPath:$0.1.path)}
        case .album:return inside(album)
        case .letters:return inside(letters)
        case .voices:return inside(voices)
        case .box:return inside(CapsuleStore.home)
        case .home:return inside(HomeFiles.home)
        case .settings:return []
        }
    }
    private static func size(_ url:URL)->Int64 {Int64((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0)}
    private static func json(_ list:[(String,URL)])->Int {list.filter{$0.0.hasSuffix(".json")}.count}
    static func current(events:Int)->Summary {
        let photos=files(.album),notes=files(.letters),clips=files(.voices),studio=files(.studio),tree=files(.family)
        var s=Summary(events:events,photos:json(photos),letters:json(notes),voices:clips.count,family:!tree.isEmpty,settings:true)
        if !s.family,let old=try? KinStorage.load() {s.family = !old.people.isEmpty}
        s.designs=((try? PrivateArchive.works()) ?? []).count
        for group in [photos,notes,clips,studio,tree,files(.events),files(.tet),files(.stories),files(.box),files(.home)] {
            for (_,url) in group {s.bytes+=size(url)}
        }
        return s
    }
    private static func plist(_ db:UserDefaults,_ names:[String])throws->Data {
        var values:[String:Any]=[:]
        for name in names {if let v=db.object(forKey:name) {values[name]=v}}
        return try PropertyListSerialization.data(fromPropertyList:values,format:.binary,options:0)
    }
    static var free:Int64 {
        (try? URL.documentsDirectory.resourceValues(forKeys:[.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? .max
    }

    /// Writes the pack into the temporary folder and returns it.
    static func make(progress:@escaping @Sendable (Double)->Void)throws->URL {
        let folder=fm.temporaryDirectory.appendingPathComponent("SaoLuu",isDirectory:true)
        try? fm.removeItem(at:folder)
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let list=BackupPack.Part.allCases.flatMap(files)
        var total:Int64=1
        for (_,url) in list {total+=size(url)}
        guard free>total+50_000_000 else{throw BackupPack.Problem("Máy không đủ chỗ trống để tạo bản sao.")}
        let day=Day.today
        let url=folder.appendingPathComponent(String(format:"ViePN-SaoLuu-%04d-%02d-%02d.viepn",day.y,day.m,day.d))
        do {
            let pack=try BackupPack.Writer(url)
            var done:Int64=0
            for (path,file) in list {
                try pack.add(path,file:file){n in done+=Int64(n);progress(Double(done)/Double(total))}
            }
            if !fm.fileExists(atPath:KinStorage.url.path) {
                let tree=try KinStorage.load()
                if !tree.people.isEmpty {try pack.add("giapha/GiaPha-v2.json",data:JSONEncoder().encode(tree.people))}
            }
            try pack.add("caidat/app.plist",data:plist(.standard,keys))
            try pack.add("caidat/chung.plist",data:plist(PetHome.store,sharedKeys))
            try pack.finish()
            try fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
        } catch {
            try? fm.removeItem(at:url)
            throw error
        }
        return url
    }
    static func describe(_ list:[BackupPack.Entry])->Summary {
        var s=Summary()
        for e in list {
            guard let item=BackupPack.parse(e.path) else{continue}
            let main=item.name.hasSuffix(".json")
            s.bytes+=Int64(e.size)
            switch item.part {
            case .album:if main {s.photos+=1}
            case .letters:if main {s.letters+=1}
            case .voices:s.voices+=1
            case .family:s.family=true
            case .settings:s.settings=true
            case .events,.studio,.tet,.stories,.box,.home:break
            }
        }
        return s
    }
    struct Unpacked {
        let folder:URL
        let entries:[BackupPack.Entry]
        var events=[Reminder]()
        var summary=Summary()
        func file(_ path:String)->URL {folder.appendingPathComponent(path.replacingOccurrences(of:"/",with:"~"))}
    }
    /// Copies the pack into a private folder, checking every byte before anything on the phone changes.
    static func open(_ source:URL,progress:@escaping @Sendable (Double)->Void)throws->Unpacked {
        let scope=source.startAccessingSecurityScopedResource()
        defer{if scope {source.stopAccessingSecurityScopedResource()}}
        let list=try BackupPack.scan(source)
        var total:Int64=1
        for e in list {total+=Int64(e.size)}
        guard free>2*total+50_000_000 else{throw BackupPack.Problem("Máy không đủ chỗ trống để khôi phục.")}
        let folder=fm.temporaryDirectory.appendingPathComponent("KhoiPhuc",isDirectory:true)
        try? fm.removeItem(at:folder)
        try fm.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
        var result=Unpacked(folder:folder,entries:list)
        do {
            var done:Int64=0
            for e in list {
                try BackupPack.extract(e,from:source,to:result.file(e.path)){n in done+=Int64(n);progress(Double(done)/Double(total))}
            }
            result.summary=describe(list)
            if list.contains(where:{$0.path=="lich/ViePN.json"}) {
                result.events=try JSONDecoder().decode([Reminder].self,from:Data(contentsOf:result.file("lich/ViePN.json")))
                result.summary.events=result.events.count
            }
            if list.contains(where:{$0.path=="studio/BoSuuTap-2.json"}) {
                let works=try JSONDecoder().decode([StudioWork].self,from:Data(contentsOf:result.file("studio/BoSuuTap-2.json")))
                guard PrivateArchive(studio:works).valid() else{throw BackupPack.Problem("Mẫu Studio trong bản sao không hợp lệ.")}
                result.summary.designs=works.count
            }
        } catch {
            try? fm.removeItem(at:folder)
            throw error
        }
        return result
    }
    /// Adds only what the phone does not have. Nothing is replaced or deleted.
    static func addFiles(_ pack:Unpacked)throws->(photos:Int,letters:Int,voices:Int) {
        var added=(photos:0,letters:0,voices:0)
        // Pictures and clips go first, so that a description never points to a file that is not there yet.
        let ordered=pack.entries.sorted{!$0.path.hasSuffix(".json") && $1.path.hasSuffix(".json")}
        for e in ordered {
            guard let item=BackupPack.parse(e.path) else{continue}
            let folder:URL
            switch item.part {
            case .album:folder=album
            case .letters:folder=letters
            case .voices:folder=voices
            case .box:folder=CapsuleStore.home
            // The books themselves are joined below.
            case .home:
                if item.name.hasSuffix(".json") {continue}
                folder=HomeFiles.home
            default:continue
            }
            let target=folder.appendingPathComponent(item.name)
            guard !fm.fileExists(atPath:target.path) else{continue}
            try fm.createDirectory(at:folder,withIntermediateDirectories:true)
            try fm.moveItem(at:pack.file(e.path),to:target)
            try? fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:target.path)
            if item.part == .voices {added.voices+=1}
            else if item.name.hasSuffix(".json") {
                if item.part == .album {added.photos+=1} else {added.letters+=1}
            }
        }
        if pack.entries.contains(where:{$0.path=="studio/BoSuuTap-2.json"}) {
            let works=try JSONDecoder().decode([StudioWork].self,from:Data(contentsOf:pack.file("studio/BoSuuTap-2.json")))
            _=try PrivateArchive(studio:works).addMissing()
        }
        func join<Value:ShelfValue>(_ type:Value.Type)throws {
            let path="nep/"+Value.file
            if pack.entries.contains(where:{$0.path==path}) {try HomeFiles.join(type,pack.file(path))}
        }
        try join(TrayBook.self);try join(LuckBook.self);try join(ClanBook.self)
        try join(GraveBook.self);try join(PaperBook.self);try join(ChildBook.self)
        if pack.entries.contains(where:{$0.path=="tet/SoTet.json"}) {
            let old=try JSONDecoder().decode(TetBook.self,from:Data(contentsOf:pack.file("tet/SoTet.json")))
            try TetStorage.write(TetStorage.load().adding(old))
        }
        if pack.entries.contains(where:{$0.path=="chuyen/ChuyenKe.json"}) {
            let old=try JSONDecoder().decode(StoryBook.self,from:Data(contentsOf:pack.file("chuyen/ChuyenKe.json")))
            try StoryShelf.write(StoryShelf.read().adding(old))
        }
        if pack.entries.contains(where:{$0.path=="giapha/GiaPha-v2.json"}) {
            // Importing a family file replaces people with the same code; a restore must only add the missing ones.
            let tree=try KinStorage.load()
            let known=Set(tree.people.map(\.id))
            let people=try JSONDecoder().decode([Kin].self,from:KinStorage.read(pack.file("giapha/GiaPha-v2.json"))).filter{!known.contains($0.id)}
            if !people.isEmpty {
                let file=pack.folder.appendingPathComponent("GiaPha-Them.json")
                try JSONEncoder().encode(people).write(to:file,options:[.atomic,.completeFileProtection])
                try KinStorage.write(KinStorage.imported(file,into:tree))
            }
        }
        return added
    }
    static func applySettings(_ pack:Unpacked) {
        for (name,db,names) in [("caidat/app.plist",UserDefaults.standard,keys),("caidat/chung.plist",PetHome.store,sharedKeys)] {
            guard pack.entries.contains(where:{$0.path==name}),let data=try? Data(contentsOf:pack.file(name)),
                  let values=(try? PropertyListSerialization.propertyList(from:data,options:[],format:nil)) as? [String:Any] else{continue}
            for key in names {
                guard let v=values[key] else{continue}
                if key=="city",!cities.indices.contains(v as? Int ?? -1) {continue}
                db.set(v,forKey:key)
            }
        }
    }
}

struct FullBackup:View {
    @EnvironmentObject private var book:Book
    @AppStorage("backup.last") private var last=0.0
    @State private var now=BackupStore.Summary()
    @State private var busy=""
    @State private var share=0.0
    @State private var job:Task<Void,Never>?
    @State private var file:URL?
    @State private var moving=false
    @State private var importing=false
    @State private var pack:BackupStore.Unpacked?
    @State private var settings=false
    @State private var status=""
    @State private var warning=false
    private func say(_ text:String,_ problem:Bool=false) {status=text;warning=problem}
    private func weight(_ n:Int64)->String {ByteCountFormatter.string(fromByteCount:n,countStyle:.file)}
    private var lastText:String {
        guard last>0 else{return "Chưa có bản sao nào từ máy này."}
        let days=Day.today.id-Day(Date(timeIntervalSince1970:last)).id
        return days<=0 ? "Bản sao gần nhất: hôm nay.":"Bản sao gần nhất: \(days) ngày trước."
    }
    private func run(_ title:String,_ work:@escaping (@escaping @Sendable (Double)->Void) async throws->Void) {
        busy=title;share=0;status=""
        job=Task {
            defer{busy="";job=nil}
            do {try await work{value in Task{@MainActor in share=value}}}
            catch is CancellationError {say("Đã hủy.")}
            catch {say(error.localizedDescription,true)}
        }
    }
    private func detached<T:Sendable>(_ work:@escaping @Sendable ()throws->T) async throws->T {
        let task=Task.detached(priority:.userInitiated,operation:work)
        return try await withTaskCancellationHandler{try await task.value} onCancel:{task.cancel()}
    }
    private func create() {
        run("Đang tạo bản sao") {report in
            file=try await detached{try BackupStore.make(progress:report)}
            moving=true
        }
    }
    private func read(_ url:URL) {
        run("Đang kiểm tra bản sao") {report in
            let result=try await detached{UncheckedBox(try BackupStore.open(url,progress:report))}.value
            // The calendar has its own rules, checked by the same decoder that reads it at launch.
            _=try book.decode(JSONEncoder().encode(result.events))
            pack=result
            settings=book.events.isEmpty
        }
    }
    private func restore(_ content:BackupStore.Unpacked) {
        run("Đang khôi phục") {_ in
            let box=UncheckedBox(content)
            let added=try await detached{try BackupStore.addFiles(box.value)}
            let known=Set(book.events.map(\.id))
            let fresh=content.events.filter{!known.contains($0.id)}
            if !fresh.isEmpty && !book.save(book.events+fresh) {throw BackupPack.Problem(book.error)}
            if settings {BackupStore.applySettings(content)}
            await FuturePost.remindAll()
            await StoryStore.shared.load()
            await StoryReminder.sync(ask:true)
            await CapsuleStore.shared.restored()
            try? FileManager.default.removeItem(at:content.folder)
            pack=nil
            let parts:[String]=["\(fresh.count) sự kiện","\(added.photos) ảnh và video","\(added.letters) thư","\(added.voices) bản ghi"]
            say("Đã thêm "+parts.joined(separator:", ")+". Mục đã có được giữ nguyên.")
            now=BackupStore.current(events:book.events.count)
        }
    }
    private func rows(_ s:BackupStore.Summary)->some View {
        var list:[(String,String)]=[("Booking","\(s.events) sự kiện"),("Frame","\(s.photos) ảnh và video"),("WorldLetter","\(s.letters) thư tương lai"),("WorldMic","\(s.voices) bản ghi âm"),
                     ("MemoryTree",s.family ? "Gia phả":"Chưa có gia phả")]
        if s.designs>0 {list.append(("Palette","\(s.designs) thiết kế cũ"))}
        let columns=[GridItem(.flexible(),alignment:.leading),GridItem(.flexible(),alignment:.leading)]
        return LazyVGrid(columns:columns,spacing:12) {
            ForEach(list.indices,id:\.self){i in
                HStack(spacing:8) {PrintMark(list[i].0,32);Text(list[i].1).font(.subheadline)}
            }
        }.padding(.vertical,5)
    }
    var body:some View {
        SlabForm {
            ToolHero("Backup","Sao lưu toàn bộ",lastText){
                FigureTile(value:weight(now.bytes),caption:"Dữ liệu trên máy",icon:"internaldrive.fill")
            }.bareRow()
            if !busy.isEmpty {
                VStack(alignment:.leading,spacing:11) {
                    HStack {Text(busy).font(.headline);Spacer();Text("\(Int(share*100))%").font(.headline.monospacedDigit())}
                    ProgressView(value:min(1,share)).tint(vermilion)
                    Button("Hủy"){job?.cancel()}.buttonStyle(SoftAction(tone:.red,wide:true))
                }.padding(.vertical,5)
            }
            if !status.isEmpty {Notice(status,warning:warning).bareRow()}
            if let pack=pack {
                Section {
                    rows(pack.summary)
                    if pack.summary.settings {Toggle("Khôi phục cả cài đặt và thú cưng",isOn:$settings)}
                    Button("Thêm phần còn thiếu vào máy"){restore(pack)}.buttonStyle(SolidAction()).disabled(!busy.isEmpty).cardRow()
                    Button("Bỏ qua bản sao này",role:.destructive){try? FileManager.default.removeItem(at:pack.folder);self.pack=nil}.disabled(!busy.isEmpty)
                } header:{PartTitle("Trong bản sao · "+weight(pack.summary.bytes))} footer:{Text("Dữ liệu đang có không bị thay hay xóa. Riêng cài đặt và thú cưng sẽ được thay bằng bản trong tệp nếu bạn bật mục trên.")}
            }
            Section {
                rows(now)
                Button("Tạo bản sao",systemImage:"square.and.arrow.down.on.square"){create()}.buttonStyle(SolidAction()).disabled(!busy.isEmpty).cardRow()
                Button("Khôi phục từ tệp",systemImage:"folder"){importing=true}.buttonStyle(SoftAction(wide:true)).disabled(!busy.isEmpty).cardRow()
            } header:{PartTitle("Trên máy này")} footer:{Text("Nên lưu vào iCloud Drive hoặc máy tính trước khi gỡ app hay đổi máy. Tệp không có mật khẩu và chứa ảnh, thư, giọng nói của gia đình, hãy giữ ở nơi riêng tư.")}
        }.paper().pageTitle("Sao lưu toàn bộ").navigationBarTitleDisplayMode(.inline)
        .task{now=BackupStore.current(events:book.events.count)}
        .onDisappear{job?.cancel()}
        .fileMover(isPresented:$moving,file:file){r in
            switch r {
            case .success:last=Date().timeIntervalSince1970;say("Đã lưu bản sao.")
            case .failure(let e):say(e.localizedDescription,true)
            }
            file=nil
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[UTType(filenameExtension:"viepn") ?? .data,.data]){r in
            switch r {case .success(let url):read(url);case .failure(let e):say(e.localizedDescription,true)}
        }
    }
}
/// The unpacked list is only read after it is handed over.
private struct UncheckedBox<T>:@unchecked Sendable {
    let value:T
    init(_ value:T){self.value=value}
}
