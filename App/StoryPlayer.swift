import AVFoundation
import MediaPlayer
import SwiftUI

/// Reads a question aloud into a file, once. Without a Vietnamese voice on the phone there is no file.
@MainActor enum StoryVoice {
    private static var speaker:AVSpeechSynthesizer?
    static var available:Bool {AVSpeechSynthesisVoice(language:"vi-VN")?.language.hasPrefix("vi") == true}
    private static var folder:URL {URL.cachesDirectory.appendingPathComponent("StoryAsk",isDirectory:true)}
    private static func name(_ text:String)->String {
        var sum:UInt64=0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            sum^=UInt64(byte)
            sum=sum &* 0x100_0000_01b3
        }
        return String(sum,radix:16)+".caf"
    }
    private final class Pen:@unchecked Sendable {
        // Buffers arrive one after the other on the synthesizer's own queue.
        private let lock=NSLock()
        private var file:AVAudioFile?
        private var answer:CheckedContinuation<Bool,Never>?
        private let url:URL
        init(_ url:URL,_ answer:CheckedContinuation<Bool,Never>) {self.url=url;self.answer=answer}
        func take(_ buffer:AVAudioBuffer) {
            guard let pcm=buffer as? AVAudioPCMBuffer,pcm.frameLength>0 else{close(true);return}
            lock.lock()
            do {
                if file==nil {file=try AVAudioFile(forWriting:url,settings:pcm.format.settings,commonFormat:pcm.format.commonFormat,interleaved:pcm.format.isInterleaved)}
                try file?.write(from:pcm)
                lock.unlock()
            } catch {lock.unlock();close(false)}
        }
        func close(_ good:Bool) {
            lock.lock()
            let reply=answer,wrote=file != nil
            answer=nil;file=nil
            lock.unlock()
            reply?.resume(returning:good && wrote)
        }
    }
    // Called back on a queue of the system, so the closure must not belong to the main actor.
    nonisolated private static func write(_ text:AVSpeechUtterance,with tool:AVSpeechSynthesizer,to pen:Pen) {
        tool.write(text){buffer in pen.take(buffer)}
    }
    static func file(_ text:String) async->URL? {
        guard !text.isEmpty,let voice=AVSpeechSynthesisVoice(language:"vi-VN"),voice.language.hasPrefix("vi") else{return nil}
        let fm=FileManager.default,url=folder.appendingPathComponent(name(text))
        if fm.fileExists(atPath:url.path) {return url}
        try? fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let draft=folder.appendingPathComponent(UUID().uuidString+".caf")
        defer{try? fm.removeItem(at:draft)}
        let utterance=AVSpeechUtterance(string:text)
        utterance.voice=voice
        utterance.rate=AVSpeechUtteranceDefaultSpeechRate*0.92
        let tool=AVSpeechSynthesizer()
        speaker=tool
        let good=await withCheckedContinuation{(reply:CheckedContinuation<Bool,Never>) in
            let pen=Pen(draft,reply)
            Self.write(utterance,with:tool,to:pen)
            Task {
                // A voice that never answers must not hold the book back.
                try? await Task.sleep(for:.seconds(12))
                pen.close(false)
            }
        }
        speaker=nil
        guard good,(try? fm.moveItem(at:draft,to:url)) != nil else{return nil}
        return url
    }
    /// Three notes of đàn tranh between two stories.
    static func bell()->URL? {
        let url=folder.appendingPathComponent("bell.m4a")
        if FileManager.default.fileExists(atPath:url.path) {return url}
        try? FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var mix=[Float](repeating:0,count:Int(2.2*Double(FilmMusic.rate)))
        var noise=FilmMusic.Noise(seed:0x5EED_0C0A)
        for (i,step) in [5,7,10].enumerated() {FilmMusic.pluck(step,0.06+Double(i)*0.21,0.5,into:&mix,&noise)}
        do {try FilmMixer.write(FilmMusic.level(mix,to:0.32),to:url);return url}
        catch {try? FileManager.default.removeItem(at:url);return nil}
    }
}

/// Plays the audio book. It goes on with the screen locked and answers the buttons of the lock screen and headphones.
@MainActor final class StoryPlayer:NSObject,ObservableObject,AVAudioPlayerDelegate {
    static let shared=StoryPlayer()
    @Published private(set) var list=[StoryClip]()
    @Published private(set) var at=0
    @Published private(set) var playing=false
    /// The question is being read before the story.
    @Published private(set) var asking=false
    @Published private(set) var clock=0.0
    @Published var problem=""
    private(set) var name=""
    private var cover:UIImage?
    private var sound:AVAudioPlayer?
    private var pulse:Task<Void,Never>?
    private var step:Task<Void,Never>?
    private var wired=false
    var current:StoryClip? {list.indices.contains(at) ? list[at]:nil}
    var speed:Double {
        let v=UserDefaults.standard.double(forKey:"story.speed")
        return [1,1.25,1.5].contains(v) ? v:1
    }
    private var reads:Bool {UserDefaults.standard.object(forKey:"story.read") as? Bool ?? true}

    func play(_ clips:[StoryClip],from file:String?=nil,name:String,cover:UIImage?,intro:Bool=true) {
        halt()
        list=clips;self.name=name;self.cover=cover
        at=clips.firstIndex{$0.id==file} ?? 0
        guard !clips.isEmpty else{return}
        wire()
        open(intro:intro)
    }
    private func open(intro:Bool,playing go:Bool=true) {
        step?.cancel()
        sound?.stop();sound=nil
        clock=0
        guard let clip=current else{halt();return}
        playing=go
        step=Task {
            asking=true
            if go {
                do {
                    try AVAudioSession.sharedInstance().setCategory(.playback,mode:.spokenAudio)
                    try AVAudioSession.sharedInstance().setActive(true)
                } catch {problem=error.localizedDescription}
            }
            if intro,go {
                var before=[URL]()
                if let bell=StoryVoice.bell() {before.append(bell)}
                if reads,!clip.take.ask.isEmpty,let ask=await StoryVoice.file(clip.take.ask) {before.append(ask)}
                for url in before {
                    guard !Task.isCancelled else{return}
                    await sing(url)
                }
            }
            guard !Task.isCancelled else{return}
            asking=false
            do {
                let p=try AVAudioPlayer(contentsOf:clip.url)
                p.delegate=self
                p.enableRate=true
                p.rate=Float(speed)
                sound=p
                // The person may have pressed pause while the question was being read.
                if playing {guard p.play() else{throw CocoaError(.fileReadUnknown)}}
                watch();tell()
            } catch {
                problem="Không mở được bản ghi này. "+error.localizedDescription
                playing=false;tell()
            }
        }
    }
    /// Plays a short file to its end, holding while paused.
    private func sing(_ url:URL) async {
        guard let p=try? AVAudioPlayer(contentsOf:url) else{return}
        sound=p
        if playing {p.play()}
        tell()
        var waited=0.0
        while !Task.isCancelled,waited<p.duration+0.12 {
            try? await Task.sleep(for:.milliseconds(60))
            if playing {
                if !p.isPlaying && waited<p.duration-0.2 {p.play()}
                waited+=0.06
            }
        }
        p.stop()
    }
    private func watch() {
        pulse?.cancel()
        pulse=Task {[weak self] in
            while !Task.isCancelled {
                if let self=self,!self.asking,let p=self.sound {self.clock=p.currentTime}
                try? await Task.sleep(for:.milliseconds(200))
            }
        }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ player:AVAudioPlayer,successfully flag:Bool) {
        let who=ObjectIdentifier(player)
        Task {@MainActor in
            guard let p=self.sound,ObjectIdentifier(p)==who else{return}
            if self.at+1<self.list.count {self.at+=1;self.open(intro:true)}
            else {self.halt()}
        }
    }
    func toggle() {
        if playing {pause()} else {resume()}
    }
    func pause() {
        guard playing else{return}
        sound?.pause();playing=false;tell()
    }
    func resume() {
        guard current != nil,!playing else{return}
        try? AVAudioSession.sharedInstance().setCategory(.playback,mode:.spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        playing=true
        if let p=sound {p.play()} else if !asking {open(intro:false)}
        tell()
    }
    func jump(_ way:Int) {
        guard list.indices.contains(at+way) else{return}
        at+=way
        open(intro:true,playing:true)
    }
    func seek(_ time:Double) {
        guard !asking,let p=sound else{return}
        // A player moved to its very end would never say that it has finished.
        p.currentTime=min(max(0,time),max(0,p.duration-0.3))
        clock=p.currentTime
        tell()
    }
    func setSpeed(_ v:Double) {
        UserDefaults.standard.set(v,forKey:"story.speed")
        if !asking {sound?.rate=Float(speed)}
        objectWillChange.send()
        tell()
    }
    /// Called when a recording is deleted while it is in the list.
    func forget(_ file:String) {
        guard let i=list.firstIndex(where:{$0.id==file}) else{return}
        if i==at {halt();return}
        list.remove(at:i)
        if i<at {at-=1}
    }
    func halt() {
        step?.cancel();step=nil
        pulse?.cancel();pulse=nil
        let was=sound != nil || playing
        sound?.stop();sound=nil
        list=[];at=0;clock=0;playing=false;asking=false
        MPNowPlayingInfoCenter.default().nowPlayingInfo=nil
        if was,StoryRecorder.busy==nil {try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
    }
    private func tell() {
        guard let clip=current else{return}
        var info:[String:Any]=[MPMediaItemPropertyTitle:clip.title,MPMediaItemPropertyArtist:name,MPMediaItemPropertyAlbumTitle:"Chuyện "+name+" kể",
            MPMediaItemPropertyPlaybackDuration:clip.seconds,MPNowPlayingInfoPropertyElapsedPlaybackTime:asking ? 0:(sound?.currentTime ?? 0),
            MPNowPlayingInfoPropertyPlaybackRate:playing && !asking ? speed:0]
        if let image=cover {info[MPMediaItemPropertyArtwork]=Self.artwork(image)}
        MPNowPlayingInfoCenter.default().nowPlayingInfo=info
    }
    // Asked for on a queue of the system, so it must not belong to the main actor.
    nonisolated private static func artwork(_ image:UIImage)->MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize:image.size){_ in image}
    }
    private func wire() {
        guard !wired else{return}
        wired=true
        let center=MPRemoteCommandCenter.shared()
        func on(_ command:MPRemoteCommand,_ act:@escaping @MainActor (StoryPlayer)->Void) {
            command.addTarget {_ in
                Task {@MainActor in act(StoryPlayer.shared)}
                return .success
            }
        }
        on(center.playCommand){$0.resume()}
        on(center.pauseCommand){$0.pause()}
        on(center.togglePlayPauseCommand){$0.toggle()}
        on(center.nextTrackCommand){$0.jump(1)}
        on(center.previousTrackCommand){$0.jump(-1)}
        center.changePlaybackPositionCommand.addTarget {event in
            guard let time=(event as? MPChangePlaybackPositionCommandEvent)?.positionTime else{return .commandFailed}
            Task {@MainActor in StoryPlayer.shared.seek(time)}
            return .success
        }
        let bell=NotificationCenter.default
        bell.addObserver(forName:AVAudioSession.interruptionNotification,object:nil,queue:.main){note in
            let began=(note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)==AVAudioSession.InterruptionType.began.rawValue
            if began {Task {@MainActor in StoryPlayer.shared.pause()}}
        }
        // Headphones pulled out: the story should not go on aloud.
        bell.addObserver(forName:AVAudioSession.routeChangeNotification,object:nil,queue:.main){note in
            let gone=(note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)==AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
            if gone {Task {@MainActor in StoryPlayer.shared.pause()}}
        }
    }
}

/// Joins the stories of one person into a single file to send or keep.
enum StoryExport {
    static func safe(_ name:String)->String {
        let clean=name.map{"/\\:?%*|\"<>\n".contains($0) ? " ":$0}
        return String(String(clean).trimmingCharacters(in:.whitespaces).prefix(60))
    }
    @MainActor static func make(_ clips:[StoryClip],name:String,cover:UIImage?,reads:Bool,progress:@escaping (Double)->Void) async throws->URL {
        let whole=AVMutableComposition()
        guard !clips.isEmpty,let line=whole.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid) else{throw CocoaError(.fileWriteUnknown)}
        var end=CMTime.zero
        let gap=CMTime(seconds:0.7,preferredTimescale:44_100)
        func add(_ url:URL) async throws {
            let asset=AVURLAsset(url:url,options:[AVURLAssetPreferPreciseDurationAndTimingKey:true])
            guard let track=try await asset.loadTracks(withMediaType:.audio).first else{throw CocoaError(.fileReadCorruptFile)}
            let range=try await track.load(.timeRange)
            try line.insertTimeRange(range,of:track,at:end)
            end=CMTimeAdd(end,range.duration)
        }
        let bell=StoryVoice.bell()
        for (i,clip) in clips.enumerated() {
            try Task.checkCancellation()
            if let bell=bell {try await add(bell)}
            if reads,!clip.take.ask.isEmpty,let ask=await StoryVoice.file(clip.take.ask) {
                try await add(ask)
                end=CMTimeAdd(end,gap)
            }
            try await add(clip.url)
            end=CMTimeAdd(end,gap)
            progress(0.4*Double(i+1)/Double(clips.count))
        }
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("SachNoi",isDirectory:true)
        try? FileManager.default.removeItem(at:folder)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let url=folder.appendingPathComponent(safe("Chuyện "+name+" kể")+".m4a")
        guard let export=AVAssetExportSession(asset:whole,presetName:AVAssetExportPresetAppleM4A) else{throw CocoaError(.fileWriteUnknown)}
        func item(_ key:AVMetadataIdentifier,_ value:NSCopying&NSObjectProtocol)->AVMetadataItem {
            let m=AVMutableMetadataItem()
            m.identifier=key;m.value=value;m.extendedLanguageTag="und"
            return m
        }
        export.metadata=[item(.commonIdentifierTitle,("Chuyện "+name+" kể") as NSString),item(.commonIdentifierArtist,name as NSString)]
        if let bytes=cover?.jpegData(compressionQuality:0.85) {export.metadata?.append(item(.commonIdentifierArtwork,bytes as NSData))}
        export.outputURL=url
        export.outputFileType = .m4a
        let meter=Task {@MainActor in
            while !Task.isCancelled {
                progress(0.4+0.6*Double(export.progress))
                try? await Task.sleep(for:.milliseconds(250))
            }
        }
        defer{meter.cancel()}
        await withTaskCancellationHandler{await export.export()} onCancel:{export.cancelExport()}
        try Task.checkCancellation()
        guard export.status == .completed else{throw export.error ?? CocoaError(.fileWriteUnknown)}
        try? FileManager.default.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:url.path)
        return url
    }
}
