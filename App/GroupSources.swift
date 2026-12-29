import SwiftUI

extension Notification.Name {
    /// Something from the family was stored. The object is its kind.
    static let familyArrived=Notification.Name("vn.nguyendp911.viepnplus.giadinh")
}
private func arrived(_ kind:String) {NotificationCenter.default.post(name:.familyArrived,object:kind)}
private func size(_ url:URL)->Int {(try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0}
/// Moves a fetched file to its place. What is there already stays: names never change their content.
private func settle(_ file:URL,_ target:URL)throws {
    let fm=FileManager.default
    guard !fm.fileExists(atPath:target.path) else{return}
    try fm.createDirectory(at:target.deletingLastPathComponent(),withIntermediateDirectories:true)
    try fm.copyItem(at:file,to:target)
    try? fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:target.path)
}

/// The whole family tree.
@MainActor final class GroupKinSource:GroupSource {
    nonisolated let kind="gp"
    static let key="gp/cay"
    private let people:GroupPeople
    private var portraits=[String:Data]()
    init(_ people:GroupPeople) {self.people=people}
    nonisolated private static func name(_ photo:Data)->String {"gp/"+GroupLock.hash(photo)}
    nonisolated private static func body(_ rows:[Kin])throws->(GroupBody,[String:Data]) {
        var photos=[String:Data]()
        let value=try GroupTree.pack(rows){p in let n=name(p);photos[n]=p;return n}
        return (GroupBody(value:value,files:photos.map{GroupFile(name:$0.key,size:$0.value.count)}.sorted{$0.name<$1.name}),photos)
    }
    func here() async throws->(items:[String:GroupBody],held:Set<String>) {
        let made=try await Task.detached(priority:.utility){()->(GroupBody,[String:Data])? in
            let graph=try KinStorage.load()
            if graph.people.isEmpty && !FileManager.default.fileExists(atPath:KinStorage.url.path) {return nil}
            return try Self.body(graph.people)
        }.value
        guard let made=made else{return ([:],[])}
        portraits.merge(made.1){a,_ in a}
        return ([Self.key:made.0],[])
    }
    func bytes(_ file:String)throws->GroupBytes {
        guard let d=portraits[file] else{throw GroupTrouble.blob}
        return .data(d)
    }
    func holds(_ file:String)->Bool {portraits[file] != nil}
    /// While names are compared, a portrait is only its name.
    private static func light(_ body:GroupBody)throws->[Kin] {try GroupTree.open(body.value){Data($0.utf8)}}
    private static func pack(_ rows:[Kin],_ files:[GroupFile])throws->GroupBody {
        let value=try GroupTree.pack(rows){String(decoding:$0,as:UTF8.self)}
        let used=Set(GroupTree.photos(value))
        return GroupBody(value:value,files:Set(files).filter{used.contains($0.name)}.sorted{$0.name<$1.name})
    }
    func merge(_ base:GroupBody?,_ mine:GroupBody,_ theirs:GroupBody)throws->GroupBody {
        let files=mine.files+theirs.files,left=try Self.light(mine),right=try Self.light(theirs)
        if let base=base,let value=GroupValue.merge(base.value,mine.value,theirs.value) {
            let rows=GroupTree.mend(try GroupTree.open(value){Data($0.utf8)})
            if (try? KinGraph(rows)) != nil {return try Self.pack(rows,files)}
        }
        let rows=GroupTree.join(left,right)
        return (try? KinGraph(rows))==nil ? theirs:try Self.pack(rows,files)
    }
    func adopt(_ incoming:[String:GroupBody]) async throws {
        guard let body=incoming[Self.key] else{return}
        let mine=try KinStorage.load().people
        let names=GroupTree.same(mine,try Self.light(body))
        guard !names.isEmpty else{return}
        let tree=try KinGraph(GroupTree.rename(mine,names)),fm=FileManager.default
        // Voices first: if this stops half way, the next round finds the same names again and goes on.
        for file in StoryShelf.files() {
            guard let new=GroupTree.rename(file,names) else{continue}
            let target=StoryShelf.voices.appendingPathComponent(new)
            if !fm.fileExists(atPath:target.path) {try fm.moveItem(at:StoryShelf.voices.appendingPathComponent(file),to:target)}
        }
        try StoryShelf.write(GroupTree.rename(StoryShelf.read(),names))
        try await people.rename(names)
        try KinStorage.write(tree)
        if let old=UserDefaults.standard.string(forKey:"kinFocus.v2").flatMap({UUID(uuidString:$0)}),let new=names[old] {UserDefaults.standard.set(new.uuidString,forKey:"kinFocus.v2")}
        await StoryStore.shared.load()
        arrived(kind)
    }
    func store(_ items:[String:GroupBody?],files:[String:URL]) async throws {
        guard let body=items[Self.key] ?? nil else{return}
        for (name,url) in files {
            let data=try Data(contentsOf:url)
            if data.count<=256*1024 {portraits[name]=data}
        }
        let photos=portraits
        let graph=try KinGraph(try GroupTree.open(body.value){photos[$0]})
        try KinStorage.write(graph)
        AtelierSync.family(graph)
        arrived(kind)
    }
    func takesBack(_ key:String,mine:Bool)->Bool {false}
}

/// Days of remembrance, birthdays and what somebody marked for the family.
@MainActor final class GroupDaySource:GroupSource {
    nonisolated let kind="lich"
    private let book:Book
    init(_ book:Book) {self.book=book}
    private func key(_ r:Reminder)->String {"lich/"+r.id.uuidString}
    private func name(_ photo:Data)->String {"lich/"+GroupLock.hash(photo)}
    func here()throws->(items:[String:GroupBody],held:Set<String>) {
        guard book.canSync else{throw CocoaError(.fileReadNoPermission)}
        var out=[String:GroupBody]()
        for r in book.events where GroupDay.shared(r) {
            let photo=r.photo.map{GroupFile(name:name($0),size:$0.count)}
            out[key(r)]=GroupBody(value:try GroupDay.pack(r,photo:photo?.name),files:photo.map{[$0]} ?? [])
        }
        return (out,[])
    }
    func bytes(_ file:String)throws->GroupBytes {
        guard let d=book.events.compactMap(\.photo).first(where:{name($0)==file}) else{throw GroupTrouble.blob}
        return .data(d)
    }
    func holds(_ file:String)->Bool {book.events.contains{$0.photo.map(name)==file}}
    func merge(_ base:GroupBody?,_ mine:GroupBody,_ theirs:GroupBody)->GroupBody {
        let value=GroupValue.merge(base?.value,mine.value,theirs.value) ?? theirs.value,photo=GroupDay.photo(value)
        return GroupBody(value:value,files:Array((mine.files+theirs.files).filter{$0.name==photo}.prefix(1)))
    }
    /// The same day of remembrance, written down on both phones, becomes one.
    func adopt(_ incoming:[String:GroupBody]) {
        var list=book.events,changed=false
        for (key,body) in incoming.sorted(by:{$0.key<$1.key}) {
            guard let id=UUID(uuidString:String(key.dropFirst(5))),!list.contains(where:{$0.id==id}),
                  let theirs=try? GroupDay.open(body.value,id:id,over:nil,photo:nil),
                  let i=list.firstIndex(where:{incoming[self.key($0)]==nil && GroupDay.shared($0) && GroupDay.same($0,theirs)}) else{continue}
            list[i].id=id
            changed=true
        }
        if changed {book.save(list)}
    }
    func store(_ items:[String:GroupBody?],files:[String:URL])throws {
        guard book.canSync else{throw CocoaError(.fileReadNoPermission)}
        var list=book.events
        let photos=Dictionary(list.compactMap{r in r.photo.map{(name($0),$0)}},uniquingKeysWith:{a,_ in a})
        for (key,body) in items {
            guard let id=UUID(uuidString:String(key.dropFirst(5))) else{continue}
            let i=list.firstIndex{$0.id==id}
            guard let body=body else{if let i=i {list.remove(at:i)};continue}
            let photo=try GroupDay.photo(body.value).flatMap{n in try files[n].map{try Data(contentsOf:$0)} ?? photos[n]}
            let r=try GroupDay.open(body.value,id:id,over:i.map{list[$0]},photo:photo)
            // The same rules as for the file that is read at launch.
            guard (try? book.decode(JSONEncoder().encode([r]))) != nil else{continue}
            if let i=i {list[i]=r} else {list.append(r)}
        }
        guard list==book.events || book.save(list) else{
            let text=book.error;book.error=""
            throw BackupPack.Problem(text)
        }
        arrived(kind)
    }
}

/// Wishes and pictures of the time capsule.
@MainActor final class GroupBoxSource:GroupSource {
    nonisolated let kind="hop"
    private let box:CapsuleStore
    init(_ box:CapsuleStore) {self.box=box}
    private func note(_ body:GroupBody)throws->CapsuleNote {
        let n=try body.value.to(CapsuleNote.self)
        guard n.valid else{throw GroupTrouble.broken}
        return n
    }
    func here()->(items:[String:GroupBody],held:Set<String>) {
        var out=[String:GroupBody]()
        for n in box.shelf.read() {
            let files=n.photos.map{GroupFile(name:"hop/"+n.file($0),size:size(box.shelf.url(n.file($0))))}
            if files.allSatisfy({$0.size>0}),let v=try? GroupValue.of(n) {out["hop/"+n.id.uuidString]=GroupBody(value:v,files:files)}
        }
        let all=((try? FileManager.default.contentsOfDirectory(atPath:box.shelf.folder.path)) ?? []).filter{$0.hasSuffix(".json")}.map{"hop/"+$0.dropLast(5)}
        return (out,Set(all).subtracting(out.keys))
    }
    func bytes(_ file:String)->GroupBytes {.file(box.shelf.url(String(file.dropFirst(4))))}
    func holds(_ file:String)->Bool {size(box.shelf.url(String(file.dropFirst(4))))>0}
    func merge(_ base:GroupBody?,_ mine:GroupBody,_ theirs:GroupBody)throws->GroupBody {
        // As with files over Zalo: the newest writing wins as a whole.
        try note(mine).edited>note(theirs).edited ? mine:theirs
    }
    func store(_ items:[String:GroupBody?],files:[String:URL])throws {
        var years=Set<Int>()
        for body in items.values.compactMap({$0}) {
            let n=try note(body)
            var pictures=[String:Data]()
            for p in n.photos {
                guard let url=files["hop/"+n.file(p)] else{continue}
                let data=try Data(contentsOf:url)
                guard data.starts(with:[0xFF,0xD8,0xFF]) else{throw GroupTrouble.broken}
                pictures[p]=data
            }
            try box.shelf.write(n,adding:pictures)
            if !n.gone {years.insert(n.year)}
        }
        box.arrived(years)
        arrived(kind)
    }
    /// Taking back a wish is written in the wish itself.
    func takesBack(_ key:String,mine:Bool)->Bool {false}
}

/// What the elders told.
@MainActor final class GroupVoiceSource:GroupSource {
    nonisolated let kind="ke"
    private func url(_ file:String)->URL {StoryShelf.voices.appendingPathComponent(file)}
    func here()throws->(items:[String:GroupBody],held:Set<String>) {
        var out=[String:GroupBody](),held=Set<String>()
        for t in try StoryShelf.read().shelf(StoryShelf.files()) {
            let file=url(t.file),info=try? file.resourceValues(forKeys:[.fileSizeKey,.contentModificationDateKey])
            // Somebody may still be talking.
            guard let n=info?.fileSize,n>0,n<100_000_000,let at=info?.contentModificationDate,Date().timeIntervalSince(at)>60 || t.seconds>0 else{held.insert("ke/"+t.file);continue}
            out["ke/"+t.file]=GroupBody(value:try .of(t),files:[GroupFile(name:"ke/"+t.file,size:n)])
        }
        return (out,held)
    }
    func bytes(_ file:String)->GroupBytes {.file(url(String(file.dropFirst(3))))}
    func holds(_ file:String)->Bool {size(url(String(file.dropFirst(3))))>0}
    func store(_ items:[String:GroupBody?],files:[String:URL]) async throws {
        if !StoryStore.shared.ready {await StoryStore.shared.load()}
        var takes=[StoryTake](),gone=Set<String>()
        for (key,body) in items {
            let file=String(key.dropFirst(3))
            guard StoryTake.owner(file) != nil else{continue}
            guard let body=body else{gone.insert(file);continue}
            let t=try body.value.to(StoryTake.self)
            guard t.file==file else{throw GroupTrouble.broken}
            if let new=files[key] {try settle(new,url(file))}
            takes.append(t)
        }
        let old=(try StoryShelf.read()).takes
        let same=takes.allSatisfy(old.contains) && !old.contains{gone.contains($0.file)}
        guard same || StoryStore.shared.change({b in
            b.takes.removeAll{t in gone.contains(t.file) || takes.contains{$0.file==t.file}}
            b.takes+=takes
        }) else{throw BackupPack.Problem(StoryStore.shared.problem)}
        for file in gone {try? FileManager.default.removeItem(at:url(file))}
        await StoryStore.shared.load()
        arrived(kind)
    }
}

/// Pictures and films that somebody chose from the album.
@MainActor final class GroupPhotoSource:GroupSource {
    nonisolated let kind="anh"
    nonisolated static let limit=100_000_000
    private let files:AlbumFiles
    init(_ files:AlbumFiles=AlbumFiles()) {self.files=files}
    private struct Card:Codable {
        var day:Int
        var stamp:Date
        var caption:String
        var movie:String?
        var duration:Double?
    }
    private func parts(_ p:TreePhoto)->[URL] {
        [files.root.appendingPathComponent(p.id.uuidString+".jpg")]+(p.isMovie ? [files.movieURL(p)].compactMap{$0}:[])
    }
    func here() async throws->(items:[String:GroupBody],held:Set<String>) {
        let list=try await files.list().0
        var out=[String:GroupBody](),seen=Set<String>()
        for p in list {
            let key="anh/"+p.id.uuidString,urls=parts(p)
            guard p.family==true else{seen.insert(key);continue}
            let sizes=urls.map(size)
            guard sizes.allSatisfy({$0>0 && $0<=Self.limit}) else{continue}
            // Where it was taken stays on this phone.
            let card=Card(day:p.day,stamp:p.stamp,caption:p.caption,movie:p.movieExtension,duration:p.duration)
            out[key]=GroupBody(value:try .of(card),files:zip(urls,sizes).map{GroupFile(name:"anh/"+$0.lastPathComponent,size:$1)})
        }
        let all=((try? FileManager.default.contentsOfDirectory(atPath:files.root.path)) ?? []).filter{$0.hasSuffix(".json")}.map{"anh/"+$0.dropLast(5)}
        return (out,Set(all).subtracting(out.keys).subtracting(seen))
    }
    func bytes(_ file:String)->GroupBytes {.file(files.root.appendingPathComponent(String(file.dropFirst(4))))}
    func holds(_ file:String)->Bool {size(files.root.appendingPathComponent(String(file.dropFirst(4))))>0}
    func store(_ items:[String:GroupBody?],files incoming:[String:URL]) async throws {
        let old=Dictionary(try await files.list().0.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        for (key,body) in items {
            guard let id=UUID(uuidString:String(key.dropFirst(4))) else{continue}
            guard let body=body else{
                if let p=old[id] {try await files.remove(p)}
                continue
            }
            let card=try body.value.to(Card.self)
            guard Day.range.contains(card.day),card.movie==nil || ["mov","mp4","m4v"].contains(card.movie ?? "") else{throw GroupTrouble.broken}
            var p=old[id] ?? TreePhoto(id:id,day:card.day)
            p.day=card.day;p.stamp=card.stamp;p.caption=String(card.caption.prefix(180));p.movieExtension=card.movie;p.duration=card.duration;p.family=true
            for url in parts(p) {
                if let new=incoming["anh/"+url.lastPathComponent] {try settle(new,url)}
                guard size(url)>0 else{throw GroupTrouble.blob}
            }
            try await files.update(p)
        }
        arrived(kind)
    }
}
