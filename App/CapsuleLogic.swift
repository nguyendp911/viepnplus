import Foundation

/// One person's part of the family time capsule. The pictures lie next to it as "<id>-<name>.jpg".
struct CapsuleNote:Codable,Identifiable,Equatable,Sendable {
    var id=UUID()
    /// Lunar year whose first minute opens the box.
    var year:Int
    var who=""
    var words=""
    var photos=[String]()
    var edited=Date()
    /// Taken back by its writer. The empty note still travels, so that the other phones drop it too.
    var gone=false
    static let nameLimit=40,wordLimit=1200,photoLimit=4

    static func photoName()->String {String(UUID().uuidString.replacingOccurrences(of:"-",with:"").prefix(8))}
    var file:String {id.uuidString+".json"}
    func file(_ photo:String)->String {id.uuidString+"-"+photo+".jpg"}
    var valid:Bool {
        let hex=Set("0123456789ABCDEF")
        return CapsuleBox.opening(year) != nil && who.count<=Self.nameLimit && words.count<=Self.wordLimit
            && photos.count<=Self.photoLimit && Set(photos).count==photos.count && photos.allSatisfy{$0.count==8 && $0.allSatisfy(hex.contains)}
            && (gone ? words.isEmpty && photos.isEmpty:!who.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !(words.isEmpty && photos.isEmpty))
    }
    func taken(_ now:Date)->CapsuleNote {
        CapsuleNote(id:id,year:year,edited:Self.after(edited,now),gone:true)
    }
    /// A change always counts as newer, also on a phone whose clock is behind.
    static func after(_ old:Date,_ now:Date)->Date {max(now,old.addingTimeInterval(1))}
}

enum CapsuleBox {
    /// Midnight in Vietnam between New Year's Eve and the first of the first month: one moment for the whole family, wherever they are.
    static func opening(_ year:Int)->Date? {TetBook.first(year)?.date}
    static func isOpen(_ year:Int,_ now:Date)->Bool {opening(year).map{$0<=now} ?? false}
    /// The box on the table: this Tet's box stays through the first month, then the next one is filled.
    static func season(_ now:Date)->Int {TetBook.season(Day(now))}
    static func left(_ year:Int,_ now:Date)->(days:Int,hours:Int,minutes:Int,seconds:Int) {
        let n=max(0,Int((opening(year) ?? now).timeIntervalSince(now).rounded(.up)))
        return (n/86400,n/3600%24,n/60%60,n%60)
    }
    /// What a file brings that this phone does not have, or has in an older state.
    static func fresh(_ incoming:[CapsuleNote],_ have:[CapsuleNote])->[CapsuleNote] {
        let known=Dictionary(have.map{($0.id,$0.edited)},uniquingKeysWith:max)
        return incoming.filter{n in known[n.id].map{$0<n.edited} ?? true}
    }
    static func names(_ list:[CapsuleNote])->String {
        let who=list.map{$0.who.trimmingCharacters(in:.whitespacesAndNewlines)}
        let shown=who.prefix(3).joined(separator:", ")
        return who.count>3 ? shown+" và \(who.count-3) người nữa":shown
    }
    /// Plain letters, so that every chat app keeps the name of the file.
    static func fileName(_ year:Int,_ who:String)->String {
        let plain=who.replacingOccurrences(of:"đ",with:"d").replacingOccurrences(of:"Đ",with:"D").folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US"))
        let letters=Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        let words=plain.split{!letters.contains($0)}.joined(separator:"-").prefix(24)
        return "HopTet-\(year)"+(words.isEmpty ? "":"-"+words)+"."+CapsuleShelf.kind
    }
}

/// The folder of the box. It is packed with the same format as the full backup, and only ever adds what is newer.
struct CapsuleShelf:Sendable {
    static let kind="viepnhop"
    let folder:URL
    private var fs:FileManager {.default}
    private static let noteLimit:UInt64=64_000,photoLimit:UInt64=12_000_000

    private func guardFile(_ url:URL) {
        #if canImport(ObjectiveC)
        try? fs.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
        #endif
    }
    func url(_ name:String)->URL {folder.appendingPathComponent(name)}
    func pictures(_ note:CapsuleNote)->[URL] {note.photos.map{url(note.file($0))}}
    func read()->[CapsuleNote] {
        let files=(try? fs.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []
        return files.filter{$0.pathExtension=="json"}
            .compactMap{f in (try? JSONDecoder().decode(CapsuleNote.self,from:Data(contentsOf:f))).flatMap{$0.valid && $0.file==f.lastPathComponent ? $0:nil}}
            .sorted{a,b in a.edited==b.edited ? a.id.uuidString<b.id.uuidString:a.edited<b.edited}
    }
    /// Pictures first and the note last, so that a note never points to a picture that is missing.
    func write(_ note:CapsuleNote,adding pictures:[String:Data]=[:])throws {
        guard note.valid else{throw BackupPack.Problem("Hãy điền tên và viết lời chúc hoặc chọn ảnh.")}
        try fs.createDirectory(at:folder,withIntermediateDirectories:true)
        for (name,data) in pictures where note.photos.contains(name) {
            try data.write(to:url(note.file(name)),options:.atomic)
            guardFile(url(note.file(name)))
        }
        guard self.pictures(note).allSatisfy({fs.fileExists(atPath:$0.path)}) else{throw BackupPack.Problem("Ảnh chưa được lưu. Hãy chọn lại ảnh.")}
        try JSONEncoder().encode(note).write(to:url(note.file),options:.atomic)
        guardFile(url(note.file))
        sweep(note.id,keep:Set(note.photos.map{note.file($0)}))
    }
    private func sweep(_ id:UUID,keep:Set<String>) {
        for name in (try? fs.contentsOfDirectory(atPath:folder.path)) ?? [] where name.hasPrefix(id.uuidString+"-") && !keep.contains(name) {
            try? fs.removeItem(at:url(name))
        }
    }
    /// Only from this phone. The same note comes back when somebody sends it again.
    func erase(_ id:UUID)throws {
        try fs.removeItem(at:url(id.uuidString+".json"))
        sweep(id,keep:[])
    }
    func pack(_ notes:[CapsuleNote],named name:String)throws->URL {
        let target=fs.temporaryDirectory.appendingPathComponent("HopGui",isDirectory:true)
        try? fs.removeItem(at:target)
        try fs.createDirectory(at:target,withIntermediateDirectories:true)
        let file=target.appendingPathComponent(name)
        do {
            let out=try BackupPack.Writer(file)
            for n in notes {
                for p in n.photos {try out.add("hop/"+n.file(p),file:url(n.file(p)))}
                try out.add("hop/"+n.file,data:JSONEncoder().encode(n))
            }
            try out.finish()
        } catch {try? fs.removeItem(at:target);throw error}
        return file
    }
    /// Puts a received file into the box and tells which parts are new. Everything is checked before the box changes.
    func take(_ source:URL)throws->[CapsuleNote] {
        let list:[BackupPack.Entry]
        do {list=try BackupPack.scan(source)} catch {throw BackupPack.Problem("Tệp này không phải Hộp thời gian, hoặc tải về chưa đủ. Hãy nhờ người gửi gửi lại.")}
        guard !list.isEmpty,list.allSatisfy({BackupPack.parse($0.path)?.part == .box}) else{
            throw BackupPack.Problem("Đây là bản sao lưu ViePN, không phải Hộp thời gian. Mở nó trong Cá nhân, mục Sao lưu toàn bộ.")
        }
        guard list.count<=3000,list.allSatisfy({$0.size<=($0.path.hasSuffix(".json") ? Self.noteLimit:Self.photoLimit)}) else{throw BackupPack.Problem("Tệp quá lớn so với một Hộp thời gian.")}
        let desk=fs.temporaryDirectory.appendingPathComponent("HopNhan-"+UUID().uuidString,isDirectory:true)
        try fs.createDirectory(at:desk,withIntermediateDirectories:true)
        defer{try? fs.removeItem(at:desk)}
        let entries=Dictionary(list.map{($0.path,$0)},uniquingKeysWith:{a,_ in a})
        var incoming=[CapsuleNote]()
        for e in list where e.path.hasSuffix(".json") {
            let file=desk.appendingPathComponent("note.json")
            try BackupPack.extract(e,from:source,to:file)
            guard let n=try? JSONDecoder().decode(CapsuleNote.self,from:Data(contentsOf:file)),n.valid,"hop/"+n.file==e.path,
                  n.photos.allSatisfy({entries["hop/"+n.file($0)] != nil}) else{throw BackupPack.Problem("Có phần trong tệp bị hỏng. Hộp của bạn vẫn như cũ.")}
            incoming.append(n)
        }
        let fresh=CapsuleBox.fresh(incoming,read())
        for n in fresh {
            for p in n.photos {
                guard let e=entries["hop/"+n.file(p)] else{continue}
                let file=desk.appendingPathComponent(n.file(p))
                try BackupPack.extract(e,from:source,to:file)
                let input=try FileHandle(forReadingFrom:file)
                let head=try input.read(upToCount:3)
                try? input.close()
                guard head==Data([0xFF,0xD8,0xFF]) else{throw BackupPack.Problem("Có ảnh trong tệp bị hỏng. Hộp của bạn vẫn như cũ.")}
            }
        }
        for n in fresh {
            var pictures=[String:Data]()
            for p in n.photos {pictures[p]=try Data(contentsOf:desk.appendingPathComponent(n.file(p)))}
            try write(n,adding:pictures)
        }
        return fresh
    }
}
