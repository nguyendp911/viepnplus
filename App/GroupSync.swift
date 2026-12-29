import Foundation

/// One kind of thing the family shares: the tree, days, wishes, voices, pictures. Each knows its own files on the phone.
protocol GroupSource:Sendable {
    /// First part of every key, such as "lich" in "lich/<id>".
    var kind:String {get}
    /// Makes this phone use the family's codes for people and days it wrote down itself, before anything is compared.
    func adopt(_ incoming:[String:GroupBody]) async throws
    /// Everything on this phone that the family should have, and the keys that cannot be read just now.
    func here() async throws->(items:[String:GroupBody],held:Set<String>)
    func bytes(_ file:String) async throws->GroupBytes
    /// Files that need not be fetched again.
    func holds(_ file:String) async->Bool
    /// Stores what came in. A missing body means that its writer took it back.
    func store(_ items:[String:GroupBody?],files:[String:URL]) async throws
    func merge(_ base:GroupBody?,_ mine:GroupBody,_ theirs:GroupBody) async throws->GroupBody
    /// Whether removing it here takes it back from everybody. Otherwise it only leaves this phone.
    func takesBack(_ key:String,mine:Bool) async->Bool
}
extension GroupSource {
    func adopt(_ incoming:[String:GroupBody]) async throws {}
    func holds(_ file:String) async->Bool {false}
    func merge(_ base:GroupBody?,_ mine:GroupBody,_ theirs:GroupBody) async throws->GroupBody {
        let value=GroupValue.merge(base?.value,mine.value,theirs.value) ?? theirs.value
        let named=Dictionary((mine.files+theirs.files).map{($0.name,$0)},uniquingKeysWith:{a,_ in a})
        // Files follow the fields that name them; the item types that change files merge on their own.
        return GroupBody(value:value,files:theirs.files.isEmpty ? mine.files:theirs.files.compactMap{named[$0.name]})
    }
    func takesBack(_ key:String,mine:Bool) async->Bool {mine}
}

/// What this phone knows about the group. Losing it is harmless: everything is compared again.
struct GroupState:Codable,Sendable {
    struct Entry:Codable,Sendable {
        /// Version on the server that this phone has seen.
        var seq=0
        /// What this phone and the family last agreed on.
        var base:GroupBody?
        /// Newer on the server, not yet stored here.
        var got:GroupBody?
        var gotGone=false
        var mine=false
        var author=""
        /// Taken back by its writer.
        var dead=false
        /// Removed from this phone only.
        var off=false
        var waiting:Bool {got != nil || gotGone}
    }
    var cursor=0
    var items=[String:Entry]()
    var members=[GroupMember]()
    var bytes=0.0,limit=0.0
}

/// Everything about talking with the family happens in one place, one round at a time.
actor GroupEngine {
    private struct Letter:Codable {
        var k:String
        var v=1
        var b:GroupBody?
        /// A long item travels as a file.
        var x:GroupFile?
    }
    struct Report:Sendable {
        var news=[GroupNews]()
        var sent=0,received=0
        /// The first thing that did not work; the rest went through.
        var trouble:String?
    }
    private let wire:GroupWire
    private let lock:GroupLock
    private let me:String
    private let file:URL
    private let desk:URL
    private(set) var state:GroupState
    private var running=false

    init(_ pass:GroupPass,folder:URL) {
        wire=GroupWire(pass.server,pass)
        lock=GroupLock(pass.key)
        me=pass.member
        file=folder.appendingPathComponent("Nhom-"+pass.group+".json")
        desk=folder.appendingPathComponent("NhomTam",isDirectory:true)
        state=(try? JSONDecoder().decode(GroupState.self,from:Data(contentsOf:file))) ?? GroupState()
    }
    private func save()throws {
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        #if canImport(ObjectiveC)
        try JSONEncoder().encode(state).write(to:file,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
        #else
        try JSONEncoder().encode(state).write(to:file,options:.atomic)
        #endif
    }
    static func forget(_ pass:GroupPass,folder:URL) {
        try? FileManager.default.removeItem(at:folder.appendingPathComponent("Nhom-"+pass.group+".json"))
        try? FileManager.default.removeItem(at:folder.appendingPathComponent("NhomTam"))
    }
    private func temp()throws->URL {
        try FileManager.default.createDirectory(at:desk,withIntermediateDirectories:true)
        return desk.appendingPathComponent(UUID().uuidString)
    }

    // MARK: Letters
    /// Notes what the server has. Returns the key, or nothing for an item this version cannot read.
    private func note(_ row:GroupWire.Row) async throws {
        let letter=try JSONDecoder().decode(Letter.self,from:lock.open(row.d,row.i))
        guard lock.code(letter.k)==row.i else{throw GroupTrouble.broken}
        var e=state.items[letter.k] ?? GroupState.Entry()
        guard row.s>e.seq else{return}
        var body=letter.b
        if let long=letter.x {
            let url=try temp()
            defer{try? FileManager.default.removeItem(at:url)}
            try await wire.download(lock.code(long.name),size:long.size,to:url,lock)
            body=try JSONDecoder().decode(GroupBody.self,from:Data(contentsOf:url))
        }
        e.seq=row.s;e.author=row.m
        e.gotGone=row.g
        e.got=row.g ? nil:body
        state.items[letter.k]=e
    }
    private func pull() async throws->String? {
        var trouble:String?
        while true {
            let page=try await wire.pull(state.cursor)
            for row in page.rows {
                do {try await note(row)}
                catch let e as GroupTrouble where e == .broken || e == .blob {trouble=e.errorDescription}
                catch is DecodingError {trouble=GroupTrouble.broken.errorDescription}
            }
            state.members=page.members;state.bytes=page.bytes;state.limit=page.limit
            state.cursor=page.seq
            try save()
            if !page.more {return trouble}
        }
    }
    private func push(_ key:String,_ body:GroupBody?,_ source:GroupSource) async throws {
        let code=lock.code(key)
        var letter=Letter(k:key,b:body),files=body?.files ?? []
        var long:Data?
        if let body=body,body.value.weight>250_000 {
            let data=try JSONEncoder().encode(body)
            let f=GroupFile(name:"dai/"+GroupLock.hash(data),size:data.count)
            letter.b=nil;letter.x=f;long=data
            files.append(f)
        }
        let codes=files.map{lock.code($0.name)}
        if !files.isEmpty {
            let there=try await wire.has(codes)
            for (f,c) in zip(files,codes) where !there.contains(c) {
                let bytes:GroupBytes
                if let long=long,f==files.last {bytes = .data(long)} else {bytes=try await source.bytes(f.name)}
                try await wire.upload(bytes,size:f.size,as:c,lock)
            }
        }
        let e=state.items[key] ?? GroupState.Entry()
        do {
            let s=try await wire.push(code,base:e.seq,gone:body==nil,files:codes,lock.close(JSONEncoder().encode(letter),code))
            var n=state.items[key] ?? GroupState.Entry()
            if n.seq==0 {n.mine=true}
            n.seq=s;n.base=body;n.got=nil;n.gotGone=false;n.dead=body==nil;n.author=me
            state.items[key]=n
        } catch let c as GroupWire.Conflict {
            // Somebody was faster: take theirs in, the next pass merges.
            if let row=c.row {try await note(row)} else {state.items[key]?.seq=0}
            throw c
        }
    }

    // MARK: One round
    func round(_ sources:[GroupSource]) async throws->Report {
        guard !running else{return Report()}
        running=true
        defer{running=false;try? FileManager.default.removeItem(at:desk)}
        var report=Report()
        report.trouble=try await pull()
        for source in sources {
            do {
                var again=true,turn=0
                while again && turn<4 {again=try await settle(source,&report);turn+=1}
            } catch let e as GroupTrouble where [.offline,.removed,.setup].contains(e) {try? save();throw e}
            catch is CancellationError {try? save();throw CancellationError()}
            catch {report.trouble=report.trouble ?? error.localizedDescription}
            try save()
        }
        return report
    }
    private func mine(_ kind:String)->[String] {state.items.keys.filter{$0.hasPrefix(kind+"/")}}

    /// Brings one kind of things to the same state on both sides. True when somebody else wrote in between.
    private func settle(_ source:GroupSource,_ report:inout Report) async throws->Bool {
        let first=state.items.filter{$0.key.hasPrefix(source.kind+"/") && $0.value.base==nil && !$0.value.off}.compactMapValues(\.got)
        if !first.isEmpty {try await source.adopt(first)}
        let (local,held)=try await source.here()
        var incoming=[String:GroupBody?](),outgoing=[String:GroupBody?](),again=false
        for key in Set(local.keys).union(mine(source.kind)) where !held.contains(key) {
            var e=state.items[key] ?? GroupState.Entry()
            let l=local[key]
            if e.gotGone {
                if l==nil || e.base==nil {
                    // Never had it, or it came back from a backup: then it stays, on this phone only.
                    e.dead=true;e.base=nil;e.got=nil;e.gotGone=false
                    state.items[key]=e
                } else {incoming[key] = .some(nil)}
            } else if let r=e.got {
                if l==r {e.base=r;e.got=nil;e.dead=false;e.off=false;state.items[key]=e}
                else if let l=l {
                    if l==e.base {incoming[key]=r}
                    else {
                        let m=try await source.merge(e.base,l,r)
                        if m != l {incoming[key]=m}
                        if m != r {outgoing[key]=m}
                        // Only once the result is on this phone does the family's version count as seen.
                        if m==l {e.base=r;e.got=nil;e.dead=false;state.items[key]=e}
                    }
                } else if e.off {continue}
                else if e.base != nil,await source.takesBack(key,mine:e.mine) {outgoing[key] = .some(nil)}
                else if e.base != nil {e.off=true;state.items[key]=e}
                else {incoming[key]=r}
            } else if let l=l {
                if e.dead {continue}
                if e.off {e.off=false;state.items[key]=e}
                if l != e.base {outgoing[key]=l}
            } else if e.base != nil,!e.off,!e.dead {
                if await source.takesBack(key,mine:e.mine) {outgoing[key] = .some(nil)} else {e.off=true;state.items[key]=e}
            }
        }
        try await store(incoming,local,source,&report)
        for (key,body) in outgoing.sorted(by:{$0.key<$1.key}) {
            // What was merged must be on this phone before the others get it.
            if body != nil,state.items[key]?.waiting==true {continue}
            do {
                try await push(key,body,source)
                report.sent+=1
                if report.sent%20==0 {try save()}
            } catch is GroupWire.Conflict {again=true}
            catch let e as GroupTrouble where e == .blob {again=true}
            catch let e as GroupTrouble where [.offline,.removed,.setup,.space,.full].contains(e) {throw e}
            catch is CancellationError {throw CancellationError()}
            catch {report.trouble=report.trouble ?? error.localizedDescription}
        }
        return again
    }
    private func store(_ incoming:[String:GroupBody?],_ seen:[String:GroupBody],_ source:GroupSource,_ report:inout Report) async throws {
        // Small batches keep what already arrived when the network drops, light items go in one.
        let keys=incoming.keys.sorted(),heavy=keys.contains{!(incoming[$0]??.files ?? []).isEmpty}
        let step=heavy ? 8:500
        for i in stride(from:0,to:keys.count,by:step) {
            var batch=[String:GroupBody?](),files=[String:URL]()
            defer{for url in files.values {try? FileManager.default.removeItem(at:url)}}
            for key in keys[i..<min(i+step,keys.count)] {
                guard let body=incoming[key] else{continue}
                do {
                    for f in body?.files ?? [] where files[f.name]==nil {
                        if await source.holds(f.name) {continue}
                        let url=try temp()
                        try await wire.download(lock.code(f.name),size:f.size,to:url,lock)
                        files[f.name]=url
                    }
                    batch[key]=body
                } catch let e as GroupTrouble where e == .blob || e == .broken {report.trouble=report.trouble ?? e.errorDescription}
            }
            // Something may have been changed on this phone while the pictures came down.
            let now=try await source.here()
            for key in batch.keys where now.items[key] != seen[key] || now.held.contains(key) {batch[key]=nil}
            guard !batch.isEmpty else{continue}
            try await source.store(batch,files:files)
            let after=try await source.here().items
            for (key,body) in batch {
                guard var e=state.items[key] else{continue}
                let new=e.base==nil && !e.dead,theirs=e.got
                if body==nil {e.dead=true;e.base=nil}
                else {e.base=theirs;e.dead=false}
                e.got=nil;e.gotGone=false
                state.items[key]=e
                report.received+=1
                if let b=body,b.value["gone"] != .flag(true),e.author != me,new || source.kind=="gp" {report.news.append(GroupNews(kind:source.kind,author:e.author))}
                // An item this version stores differently must not be sent back and forth.
                if let body=body,body==theirs,let kept=after[key],kept != body {state.items[key]?.base=kept}
            }
            try save()
        }
    }
}
extension GroupValue {
    /// Rough size in bytes.
    var weight:Int {
        switch self {
        case .none,.flag:return 5
        case .number:return 12
        case .text(let s):return s.utf8.count+3
        case .list(let l):return l.reduce(2){$0+$1.weight+1}
        case .map(let m):return m.reduce(2){$0+$1.key.utf8.count+4+$1.value.weight}
        }
    }
}

/// Who is who: each member writes one line about themselves.
struct GroupPerson:Codable,Equatable,Sendable {
    var name:String
    /// Their place in the family tree.
    var kin:UUID?
}
actor GroupPeople:GroupSource {
    nonisolated let kind="ai"
    private let file:URL
    private(set) var all:[String:GroupPerson]
    init(_ file:URL) {
        self.file=file
        all=(try? JSONDecoder().decode([String:GroupPerson].self,from:Data(contentsOf:file))) ?? [:]
    }
    private func write()throws {
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(all).write(to:file,options:.atomic)
    }
    func set(_ member:String,_ person:GroupPerson)throws {all[member]=person;try write()}
    func rename(_ names:[UUID:UUID])throws {
        for (id,p) in all {if let k=p.kin,let new=names[k] {all[id]?.kin=new}}
        try write()
    }
    func here()throws->(items:[String:GroupBody],held:Set<String>) {
        (Dictionary(uniqueKeysWithValues:try all.map{("ai/"+$0.key,GroupBody(value:try .of($0.value)))}),[])
    }
    func bytes(_ file:String)throws->GroupBytes {throw GroupTrouble.blob}
    func store(_ items:[String:GroupBody?],files:[String:URL])throws {
        for (key,body) in items {all[String(key.dropFirst(3))]=try body?.value.to(GroupPerson.self)}
        try write()
    }
}
