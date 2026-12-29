import AVFoundation

enum FilmSound:Hashable {
    case none,music,voice(URL)
}
struct FilmVoice:Identifiable {
    let url:URL
    let name:String
    let seconds:Double
    var id:URL {url}
    /// Recordings made in "Gia phả kể chuyện", with the teller's name.
    static func all() async->[FilmVoice] {
        let folder=URL.applicationSupportDirectory.appendingPathComponent("Voices",isDirectory:true)
        let files=((try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []).filter{$0.pathExtension=="m4a"}
        let people=(try? KinStorage.load())?.byID ?? [:]
        var list=[FilmVoice]()
        for file in files.sorted(by:{$0.lastPathComponent>$1.lastPathComponent}) {
            guard let length=try? await AVURLAsset(url:file).load(.duration).seconds,length>0.5 else{continue}
            let stem=file.deletingPathExtension().lastPathComponent
            var person="",day=""
            if let id=UUID(uuidString:String(stem.prefix(36))) {person=people[id]?.name ?? ""}
            if let last=stem.split(separator:"-").last,let time=Double(String(last)) {day=Day(Date(timeIntervalSince1970:time)).label}
            let name=person.isEmpty ? "Lời kể":person
            list.append(FilmVoice(url:file,name:"\(name) · \(day)",seconds:length))
        }
        return list
    }
}
enum FilmMixer {
    private static func samples(_ url:URL,limit:Double) async throws->[Float] {
        let asset=AVURLAsset(url:url)
        guard let track=try await asset.loadTracks(withMediaType:.audio).first else{throw CocoaError(.fileReadCorruptFile)}
        let reader=try AVAssetReader(asset:asset)
        let output=AVAssetReaderTrackOutput(track:track,outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM,AVSampleRateKey:FilmMusic.rate,
            AVNumberOfChannelsKey:1,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false,AVLinearPCMIsBigEndianKey:false,AVLinearPCMIsNonInterleaved:false])
        guard reader.canAdd(output) else{throw CocoaError(.fileReadCorruptFile)}
        reader.add(output)
        guard reader.startReading() else{throw reader.error ?? CocoaError(.fileReadUnknown)}
        let most=Int(limit*Double(FilmMusic.rate))
        var all=[Float]()
        while all.count<most,let piece=output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let block=CMSampleBufferGetDataBuffer(piece) else{continue}
            let size=CMBlockBufferGetDataLength(block)
            var raw=[Int16](repeating:0,count:size/2)
            guard CMBlockBufferCopyDataBytes(block,atOffset:0,dataLength:raw.count*2,destination:&raw)==kCMBlockBufferNoErr else{continue}
            all+=raw.map{Float($0)/32768}
        }
        if reader.status == .reading {reader.cancelReading()}
        if reader.status == .failed {throw reader.error ?? CocoaError(.fileReadCorruptFile)}
        return Array(all.prefix(most))
    }
    static func write(_ samples:[Float],to url:URL)throws {
        let rate=Double(FilmMusic.rate)
        let file=try AVAudioFile(forWriting:url,settings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:rate,AVNumberOfChannelsKey:1,AVEncoderBitRateKey:128_000])
        let step=65_536
        var at=0
        while at<samples.count {
            let n=min(step,samples.count-at)
            guard let buffer=AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(n)),let line=buffer.floatChannelData?[0] else{throw CocoaError(.fileWriteUnknown)}
            for i in 0..<n {line[i]=samples[at+i]}
            buffer.frameLength=AVAudioFrameCount(n)
            try file.write(from:buffer)
            at+=n
        }
    }
    /// Returns a new film with sound. The silent one is left for the caller to remove.
    static func add(_ sound:FilmSound,to film:URL) async throws->URL {
        let source=AVURLAsset(url:film)
        let length=try await source.load(.duration)
        var voice:[Float]?
        if case .voice(let url)=sound {voice=try await samples(url,limit:length.seconds)}
        return try await lay(FilmMusic.blend(seconds:length.seconds,voice:voice,music:true),under:film)
    }
    static func lay(_ mixed:[Float],under film:URL) async throws->URL {
        let source=AVURLAsset(url:film)
        let length=try await source.load(.duration)
        try Task.checkCancellation()
        let folder=FileManager.default.temporaryDirectory
        let audio=folder.appendingPathComponent("Nhac-"+UUID().uuidString+".m4a")
        defer{try? FileManager.default.removeItem(at:audio)}
        try write(mixed,to:audio)
        let track=AVURLAsset(url:audio)
        let whole=AVMutableComposition()
        guard let picture=try await source.loadTracks(withMediaType:.video).first,let tune=try await track.loadTracks(withMediaType:.audio).first,
              let a=whole.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid),
              let b=whole.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid) else{throw CocoaError(.fileWriteUnknown)}
        try a.insertTimeRange(CMTimeRange(start:.zero,duration:length),of:picture,at:.zero)
        let heard=try await track.load(.duration)
        try b.insertTimeRange(CMTimeRange(start:.zero,duration:CMTimeMinimum(length,heard)),of:tune,at:.zero)
        let result=folder.appendingPathComponent("ViePN-"+UUID().uuidString+".mp4")
        guard let export=AVAssetExportSession(asset:whole,presetName:AVAssetExportPresetPassthrough) else{throw CocoaError(.fileWriteUnknown)}
        export.outputURL=result
        export.outputFileType = .mp4
        await export.export()
        guard export.status == .completed else {
            try? FileManager.default.removeItem(at:result)
            throw export.error ?? CocoaError(.fileWriteUnknown)
        }
        return result
    }
}
