import AVFoundation
import SwiftUI
import UserNotifications

/// One recording, ready to play. Other pages, such as the memory house, read voices through StoryShelf.
struct StoryClip:Identifiable,Hashable {
    let url:URL
    let take:StoryTake
    var id:String {take.file}
    var person:UUID {take.person}
    var title:String {take.shown}
    var date:Date {take.date}
    var seconds:Double {take.seconds}
    static func ==(a:Self,b:Self)->Bool {a.url==b.url && a.take==b.take}
    func hash(into hasher:inout Hasher) {hasher.combine(url)}
}
enum StoryShelf {
    /// Changed only by the screenshot pages, which keep their samples in a temporary folder.
    nonisolated(unsafe) static var home=URL.applicationSupportDirectory
    static var voices:URL {home.appendingPathComponent("Voices",isDirectory:true)}
    /// Recordings that are not finished. They survive a crash or an empty battery.
    static var drafts:URL {home.appendingPathComponent("VoicesDraft",isDirectory:true)}
    static var index:URL {home.appendingPathComponent("ChuyenKe.json")}
    static func read()throws->StoryBook {
        guard FileManager.default.fileExists(atPath:index.path) else{return StoryBook()}
        return try JSONDecoder().decode(StoryBook.self,from:Data(contentsOf:index))
    }
    static func write(_ book:StoryBook)throws {
        try FileManager.default.createDirectory(at:home,withIntermediateDirectories:true)
        try JSONEncoder().encode(book).write(to:index,options:[.atomic,.completeFileProtection])
    }
    static func files()->[String] {
        ((try? FileManager.default.contentsOfDirectory(atPath:voices.path)) ?? []).filter{StoryTake.owner($0) != nil}
    }
    static func all(_ book:StoryBook)->[StoryClip] {
        book.shelf(files()).map {take in
            var t=take
            let url=voices.appendingPathComponent(t.file)
            if t.seconds<=0 {t.seconds=length(url)}
            return StoryClip(url:url,take:t)
        }
    }
    /// Newest first.
    static func clips(of person:UUID)->[StoryClip] {
        all((try? read()) ?? StoryBook()).filter{$0.person==person}.sorted{$0.date>$1.date}
    }
    /// The voice for the day of remembrance: the one the family chose, else the newest.
    static func keepsake(of person:UUID)->StoryClip? {
        let list=clips(of:person)
        guard let take=StoryBook.keepsake(list.map(\.take)) else{return nil}
        return list.first{$0.take.file==take.file}
    }
    /// Those who have something to hear.
    static func tellers()->Set<UUID> {Set(files().compactMap(StoryTake.owner))}
    static func length(_ url:URL)->Double {
        guard let file=try? AVAudioFile(forReading:url),file.fileFormat.sampleRate>0 else{return 0}
        return Double(file.length)/file.fileFormat.sampleRate
    }
    /// Turns any sound file into the shape of the shelf and puts it there.
    static func keep(_ source:URL,for person:UUID,at time:Int) async throws->(file:String,seconds:Double) {
        let fm=FileManager.default
        try fm.createDirectory(at:voices,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
        var stamp=time
        while fm.fileExists(atPath:voices.appendingPathComponent(StoryTake.name(person,stamp)).path) {stamp+=1}
        let name=StoryTake.name(person,stamp),target=voices.appendingPathComponent(name)
        let asset=AVURLAsset(url:source,options:[AVURLAssetPreferPreciseDurationAndTimingKey:true])
        guard try await !asset.loadTracks(withMediaType:.audio).isEmpty,
              let export=AVAssetExportSession(asset:asset,presetName:AVAssetExportPresetAppleM4A) else{throw CocoaError(.fileReadCorruptFile)}
        let work=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString+".m4a")
        defer{try? fm.removeItem(at:work)}
        export.outputURL=work
        export.outputFileType = .m4a
        await export.export()
        guard export.status == .completed else{throw export.error ?? CocoaError(.fileWriteUnknown)}
        let seconds=length(work)
        guard seconds>0.3 else{throw CocoaError(.fileReadCorruptFile)}
        try fm.moveItem(at:work,to:target)
        try? fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:target.path)
        return (name,seconds)
    }
}

@MainActor final class StoryStore:ObservableObject {
    static let shared=StoryStore()
    @Published private(set) var book=StoryBook()
    @Published private(set) var clips=[StoryClip]()
    @Published private(set) var ready=false
    @Published var problem=""
    /// Reads the shelf again and finishes recordings that were cut off.
    func load() async {
        do {
            book=try StoryShelf.read()
            ready=true
        } catch {
            ready=false
            problem="Không đọc được sổ chuyện kể. Bản gốc vẫn được giữ. "+error.localizedDescription
        }
        if ready {await rescue()}
        list()
    }
    private func list() {clips=StoryShelf.all(book)}
    func clips(of person:UUID)->[StoryClip] {clips.filter{$0.person==person}}
    @discardableResult func change(_ edit:(inout StoryBook)->Void)->Bool {
        guard ready else{problem="Sổ chuyện kể chưa sẵn sàng.";return false}
        var next=book
        edit(&next)
        do {
            try StoryShelf.write(next)
            book=next
            list()
            return true
        } catch {problem=error.localizedDescription;return false}
    }
    func update(_ take:StoryTake) {
        change {b in
            if let i=b.takes.firstIndex(where:{$0.file==take.file}) {b.takes[i]=take} else {b.takes.append(take)}
        }
    }
    func mark(_ clip:StoryClip,_ on:Bool) {
        change {b in
            if !b.takes.contains(where:{$0.file==clip.take.file}) {b.takes.append(clip.take)}
            b.mark(clip.take.file,on)
        }
    }
    func remove(_ clip:StoryClip) {
        do {
            try FileManager.default.removeItem(at:clip.url)
            change {b in b.takes.removeAll{$0.file==clip.take.file}}
        } catch {problem=error.localizedDescription}
    }
    /// Moves a finished recording to the shelf. The draft stays when anything goes wrong.
    func finish(_ draft:StoryDraft) async throws->StoryTake {
        let kept=try await StoryShelf.keep(draft.sound,for:draft.person,at:draft.time)
        let take=StoryTake(file:kept.file,person:draft.person,key:draft.key,ask:draft.ask,title:draft.title,seconds:kept.seconds)
        guard change({b in b.add(take)}) else {
            try? FileManager.default.removeItem(at:StoryShelf.voices.appendingPathComponent(kept.file))
            throw KinProblem(problem)
        }
        draft.discard()
        return take
    }
    func bring(_ source:URL,for person:UUID) async throws->StoryTake {
        let access=source.startAccessingSecurityScopedResource()
        defer{if access{source.stopAccessingSecurityScopedResource()}}
        // An old recording keeps the day it was made.
        let made=(try? source.resourceValues(forKeys:[.contentModificationDateKey]))?.contentModificationDate ?? Date()
        let time=min(Date().timeIntervalSince1970,max(1,made.timeIntervalSince1970))
        let kept=try await StoryShelf.keep(source,for:person,at:Int(time))
        let name=source.deletingPathExtension().lastPathComponent
        let take=StoryTake(file:kept.file,person:person,title:String(name.prefix(60)),seconds:kept.seconds)
        change {b in b.add(take)}
        return take
    }
    private func rescue() async {
        for draft in StoryDraft.left() where draft.id != StoryRecorder.busy {
            do {
                let take=try await finish(draft)
                problem="Đã cứu một bản ghi dở: "+take.shown+"."
            } catch {
                // Nothing audible was written yet.
                let size=(try? draft.sound.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0
                if size<4_000 {draft.discard()}
            }
        }
    }
}

/// What is being recorded, written next to the sound so that it can be finished later.
struct StoryDraft:Codable,Identifiable {
    var id=UUID()
    let person:UUID
    let time:Int
    var key:String?
    var ask=""
    var title=""
    var sound:URL {StoryShelf.drafts.appendingPathComponent(id.uuidString+".aac")}
    private var note:URL {StoryShelf.drafts.appendingPathComponent(id.uuidString+".json")}
    init(person:UUID,prompt:StoryBook.Prompt?) {
        self.person=person
        time=Int(Date().timeIntervalSince1970)
        key=prompt?.key;ask=prompt?.ask ?? "";title=prompt.map{$0.key=="own" ? "":$0.title} ?? ""
    }
    func begin()throws {
        // The phone may lock while somebody is talking, so the open file has to stay writable.
        try FileManager.default.createDirectory(at:StoryShelf.drafts,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.completeUnlessOpen])
        try JSONEncoder().encode(self).write(to:note,options:[.atomic,.completeFileProtectionUnlessOpen])
    }
    func discard() {
        try? FileManager.default.removeItem(at:sound)
        try? FileManager.default.removeItem(at:note)
    }
    static func left()->[StoryDraft] {
        let files=(try? FileManager.default.contentsOfDirectory(at:StoryShelf.drafts,includingPropertiesForKeys:nil)) ?? []
        return files.filter{$0.pathExtension=="json"}.compactMap{try? JSONDecoder().decode(StoryDraft.self,from:Data(contentsOf:$0))}.sorted{$0.time<$1.time}
    }
}

@MainActor final class StoryRecorder:ObservableObject {
    enum State:Equatable {case idle,recording,paused,saving}
    @Published private(set) var state=State.idle
    @Published private(set) var clock=0.0
    @Published private(set) var levels=[Double](repeating:0,count:40)
    @Published var problem=""
    /// The draft in use, which must not be rescued.
    static var busy:UUID?
    private var recorder:AVAudioRecorder?
    private var draft:StoryDraft?
    private var pulse:Task<Void,Never>?
    private var watcher:NSObjectProtocol?
    #if targetEnvironment(simulator)
    func pose(_ seconds:Double) {
        state = .recording;clock=seconds
        for i in levels.indices {
            let x=Double(i)
            let fast:Double=sin(x*0.55),slow:Double=cos(x*0.21)
            levels[i]=0.18+0.72*abs(fast*slow)
        }
    }
    #endif
    func start(_ person:UUID,_ prompt:StoryBook.Prompt?) async {
        guard state == .idle else{return}
        guard await AVAudioApplication.requestRecordPermission() else {
            problem="Chưa có quyền dùng micro. Mở Cài đặt → ViePN Plus → Micro để bật."
            return
        }
        StoryPlayer.shared.pause()
        let next=StoryDraft(person:person,prompt:prompt)
        do {
            try next.begin()
            let session=AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,mode:.default,options:.defaultToSpeaker)
            try session.setActive(true)
            // Raw AAC frames: whatever was written before a crash can still be played.
            let r=try AVAudioRecorder(url:next.sound,settings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:44_100,
                AVNumberOfChannelsKey:1,AVEncoderBitRateKey:96_000])
            r.isMeteringEnabled=true
            guard r.record() else{throw CocoaError(.fileWriteUnknown)}
            try? FileManager.default.setAttributes([.protectionKey:FileProtectionType.completeUnlessOpen],ofItemAtPath:next.sound.path)
            recorder=r;draft=next;Self.busy=next.id
            state = .recording;problem="";clock=0
            levels=[Double](repeating:0,count:levels.count)
            UIApplication.shared.isIdleTimerDisabled=true
            watch()
        } catch {
            next.discard()
            problem=error.localizedDescription
            release()
        }
    }
    private func watch() {
        pulse?.cancel()
        pulse=Task {[weak self] in
            while !Task.isCancelled {
                self?.sample()
                try? await Task.sleep(for:.milliseconds(90))
            }
        }
        watcher=NotificationCenter.default.addObserver(forName:AVAudioSession.interruptionNotification,object:nil,queue:.main){[weak self] note in
            let began=(note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)==AVAudioSession.InterruptionType.began.rawValue
            guard began else{return}
            Task {@MainActor in
                guard let self=self,self.state == .recording else{return}
                self.recorder?.pause()
                self.state = .paused
                self.problem="Bản ghi tạm dừng vì có cuộc gọi hoặc âm thanh khác. Bấm Ghi tiếp khi sẵn sàng."
            }
        }
    }
    private func sample() {
        guard let r=recorder,state == .recording else{return}
        r.updateMeters()
        clock=r.currentTime
        levels.removeFirst()
        levels.append(min(1,max(0,Double(r.averagePower(forChannel:0)+50)/45)))
    }
    func pause() {
        guard state == .recording else{return}
        recorder?.pause();state = .paused
    }
    func resume() {
        guard state == .paused,let r=recorder else{return}
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            guard r.record() else{throw CocoaError(.fileWriteUnknown)}
            problem="";state = .recording
        } catch {problem="Chưa ghi tiếp được. Bấm Xong để giữ phần đã ghi."}
    }
    /// Closes the file and puts it on the shelf.
    func stop() async->StoryTake? {
        guard state == .recording || state == .paused,let item=draft else{return nil}
        recorder?.stop()
        state = .saving
        defer{release()}
        do {return try await StoryStore.shared.finish(item)}
        catch {
            problem="Chưa cất được bản ghi, phần đã ghi vẫn được giữ và sẽ thử lại lần sau. "+error.localizedDescription
            return nil
        }
    }
    func cancel() {
        recorder?.stop()
        draft?.discard()
        release()
    }
    private func release() {
        pulse?.cancel();pulse=nil
        if let w=watcher {NotificationCenter.default.removeObserver(w)}
        watcher=nil;recorder=nil;draft=nil
        Self.busy=nil
        state = .idle
        UIApplication.shared.isIdleTimerDisabled=false
        if !StoryPlayer.shared.playing {try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
    }
}

/// The weekly question as a notification.
enum StoryReminder {
    static let on="story.weekly",weekday="story.weekday",hour="story.hour"
    static let keys=[on,weekday,hour]
    static var enabled:Bool {UserDefaults.standard.bool(forKey:on)}
    /// Six weeks at a time, set again whenever the app opens or something was told.
    @discardableResult static func sync(ask:Bool=false) async->Bool {
        let center=UNUserNotificationCenter.current(),db=UserDefaults.standard
        let old=await center.pendingNotificationRequests().map(\.identifier).filter{$0.hasPrefix("story-")}
        guard enabled else {center.removePendingNotificationRequests(withIdentifiers:old);return true}
        if ask {
            guard (try? await center.requestAuthorization(options:[.alert,.sound])) == true else{return false}
        }
        // Behind the lock screen neither file can be read; the reminders already set stay.
        guard let graph=try? KinStorage.load(),let book=try? StoryShelf.read() else{return true}
        let list=book.nudges(graph,now:Date(),weekday:db.object(forKey:weekday) as? Int ?? 6,hour:db.object(forKey:hour) as? Int ?? 9)
        let hide=db.bool(forKey:"hideReminderTitles")
        center.removePendingNotificationRequests(withIdentifiers:old)
        for (i,n) in list.enumerated() {
            let content=UNMutableNotificationContent()
            content.title=hide ? "Câu hỏi tuần này":"Tuần này hỏi "+n.name
            content.body=hide ? "Mở ViePN để xem câu hỏi và ghi lại lời kể.":n.ask
            content.threadIdentifier="story"
            content.sound = .default
            var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:n.time)
            parts.timeZone=zone
            try? await center.add(UNNotificationRequest(identifier:"story-\(i)",content:content,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
        }
        return true
    }
}
