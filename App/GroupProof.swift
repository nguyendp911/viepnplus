import SwiftUI

#if targetEnvironment(simulator)
/// Pages 150 to 156 of the screenshot run. 155 sends real things through the lock and back.
struct GroupProof:View {
    let page:Int
    static let pages=150..<157
    @EnvironmentObject private var book:Book
    @StateObject private var kin=KinStore()
    @State private var group:FamilyGroup?
    @State private var note="Đang chạy"
    private static let invite=GroupLink.invite(server:GroupLink.home,code:String(repeating:"a1",count:20),key:Data((0..<32).map{UInt8($0 &* 7)}))

    /// Out of one phone, through the lock, into the same phone after its copy was thrown away.
    @MainActor private func trip(_ source:GroupSource,_ erase:() async throws->Void) async throws->Int {
        let lock=GroupLock(Data(repeating:9,count:32)),before=try await source.here().items
        guard !before.isEmpty else{throw BackupPack.Problem(source.kind+" không có gì để gửi")}
        var files=[String:URL](),letters=[(String,Data)]()
        defer{for url in files.values {try? FileManager.default.removeItem(at:url)}}
        for (key,body) in before {
            letters.append((key,try lock.close(JSONEncoder().encode(body),lock.code(key))))
            for f in body.files {
                let data:Data
                switch try await source.bytes(f.name) {
                case .data(let d):data=d
                case .file(let url):data=try Data(contentsOf:url)
                }
                guard data.count==f.size else{throw BackupPack.Problem(f.name+" sai cỡ")}
                let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try lock.open(lock.close(data,f.name),f.name).write(to:url)
                files[f.name]=url
            }
        }
        try await erase()
        let gone=try await source.here().items
        guard before.keys.allSatisfy({gone[$0] != before[$0]}) else{throw BackupPack.Problem(source.kind+" chưa xóa được")}
        var incoming=[String:GroupBody?]()
        for (key,data) in letters {incoming[key]=try JSONDecoder().decode(GroupBody.self,from:lock.open(data,lock.code(key)))}
        try await source.store(incoming,files:files)
        let after=try await source.here().items
        for (key,body) in before where after[key] != body {throw BackupPack.Problem(key+" khác trước khi gửi")}
        return before.count
    }
    private func check() async {
        let busy=URL.documentsDirectory.appendingPathComponent("ProofBusy"),fm=FileManager.default
        try? Data("1".utf8).write(to:busy)
        defer{try? fm.removeItem(at:busy)}
        let events=book.events,home=StoryShelf.home,tree=try? Data(contentsOf:KinStorage.url)
        StoryShelf.home=fm.temporaryDirectory.appendingPathComponent("NhomChuyen")
        let album=AlbumFiles(root:fm.temporaryDirectory.appendingPathComponent("NhomAnh"))
        let box=CapsuleStore(CapsuleShelf(folder:fm.temporaryDirectory.appendingPathComponent("NhomHop")),keeps:false)
        func clean() {for u in [StoryShelf.home,album.root,box.shelf.folder] {try? fm.removeItem(at:u)}}
        clean()
        do {
            var done=[String]()
            let picture=UIImage(named:"HoiAn")!.preparingThumbnail(of:CGSize(width:900,height:900))!.jpegData(compressionQuality:0.8)!
            var people=kin.graph.people
            people[0].portrait=try KinStorage.portrait(picture)
            try KinStorage.write(KinGraph(people))
            let roster=GroupPeople(fm.temporaryDirectory.appendingPathComponent("NhomNguoi.json"))
            _=try await trip(GroupKinSource(roster)){try KinStorage.write(KinGraph([]))}
            guard Set(try KinStorage.load().people.map(\.id))==Set(people.map(\.id)),try KinStorage.load().byID[people[0].id]?.portrait==people[0].portrait else{throw BackupPack.Problem("Gia phả không đủ")}
            done.append("gia phả")
            var gio=Reminder(start:Day.today.id,title:"Giỗ thử",mode:6,category:0)
            gio.photo=picture;gio.alerts=[7];gio.money=100
            guard book.save([gio]) else{throw BackupPack.Problem(book.error)}
            _=try await trip(GroupDaySource(book)){_=book.save([])}
            guard book.events.count==1,book.events[0].photo==picture,book.events[0].money==nil else{throw BackupPack.Problem("Ngày giỗ không đúng")}
            done.append("ngày giỗ")
            let wish=CapsuleNote(year:CapsuleBox.season(Date()),who:"Mẹ",words:"Bình an",photos:["ABCDEF01"])
            try box.shelf.write(wish,adding:["ABCDEF01":picture])
            _=try await trip(GroupBoxSource(box)){try box.shelf.erase(wish.id)}
            done.append("lời chúc")
            let person=people[1].id,file=StoryTake.name(person,1_700_000_000)
            try fm.createDirectory(at:StoryShelf.voices,withIntermediateDirectories:true)
            try FilmMixer.write((0..<44_100).map{Float(sin(Double($0)*0.03))*0.2},to:StoryShelf.voices.appendingPathComponent(file))
            try StoryShelf.write(StoryBook())
            await StoryStore.shared.load()
            var take=StoryTake(file:file,person:person,key:"0.0",title:"Trò chơi",seconds:1)
            take.note="Cả nhà nghe"
            StoryStore.shared.update(take)
            _=try await trip(GroupVoiceSource()){
                try fm.removeItem(at:StoryShelf.voices.appendingPathComponent(file))
                StoryStore.shared.change{$0.takes=[]}
            }
            done.append("lời kể")
            var photo=try await album.add(picture,day:Day.today.id,caption:"Hội An")
            photo.family=true
            try await album.update(photo)
            _=try await trip(GroupPhotoSource(album)){try await album.remove(photo)}
            done.append("ảnh")
            guard let code=GroupInvite.draw(Self.invite.web),let ci=CIImage(image:code),
                  let seen=CIDetector(ofType:CIDetectorTypeQRCode,context:nil,options:nil)?.features(in:ci.transformed(by:CGAffineTransform(translationX:40,y:40)).composited(over:CIImage(color:.white).cropped(to:ci.extent.insetBy(dx:-40,dy:-40).offsetBy(dx:40,dy:40)))).first as? CIQRCodeFeature,
                  seen.messageString.flatMap(GroupLink.read)==Self.invite else{throw BackupPack.Problem("Mã QR không đọc lại được")}
            done.append("mã QR")
            note="Xong: "+done.joined(separator:", ")+" đi qua khóa của nhóm rồi về nguyên vẹn"
        } catch {note="Lỗi: "+error.localizedDescription}
        clean()
        StoryShelf.home=home
        await StoryStore.shared.load()
        _=book.save(events)
        if let tree=tree {try? tree.write(to:KinStorage.url)} else {try? fm.removeItem(at:KinStorage.url)}
        // The screenshot run prints this file.
        try? Data(note.utf8).write(to:URL.documentsDirectory.appendingPathComponent("TetFilm.txt"))
    }
    var body:some View {
        Group {
            if let group=group {
                switch page {
                case 150:GroupPage(group:group,sample:kin.graph)
                case 151:GroupPage(group:group,sample:kin.graph)
                case 152:GroupInvite(group:group,ready:(Self.invite,Date().addingTimeInterval(3*86400)))
                case 153:GroupEntry(link:Self.invite)
                case 154:GroupPage(group:group,sample:kin.graph).defaultScrollAnchor(.bottom)
                case 156:GroupEntry(link:nil)
                default:Text(note).font(titleFace(22)).multilineTextAlignment(.center).padding()
                }
            } else {ProgressView()}
        }
        .task {
            guard group==nil else{return}
            kin.preview()
            let made=FamilyGroup(live:false)
            if page==151 || page==152 || page==154 {made.pose(kin.graph)}
            group=made
            if page==155 {await check()}
        }
    }
}
#endif
