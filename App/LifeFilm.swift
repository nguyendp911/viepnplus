import AVFoundation
import UIKit

/// Writes what the camera page shows into a film, picture by picture, with the voices in the room.
final class LifeFilm:@unchecked Sendable {
    static let longest=60.0
    let hasVoice:Bool
    private let size:CGSize
    private let writer:AVAssetWriter
    private let picture:AVAssetWriterInput
    private let paint:AVAssetWriterInputPixelBufferAdaptor
    private let voice:AVAssetWriterInput?
    private let line=DispatchQueue(label:"viepn.film",qos:.userInitiated)
    private let gate=NSLock()
    // Only touched on the line.
    private var began:CMTime?,latest=CMTime.zero
    private var shift:CMTime?
    // Behind the gate.
    private var waiting=0

    init(view:CGSize,voice hears:Bool)throws {
        // As large as the phone films, with even sides, as H.264 asks.
        let zoom=1920/max(1,max(view.width,view.height))
        size=CGSize(width:(view.width*zoom/2).rounded()*2,height:(view.height*zoom/2).rounded()*2)
        hasVoice=hears
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("ViePN-"+UUID().uuidString+".mp4")
        writer=try AVAssetWriter(outputURL:url,fileType:.mp4)
        picture=AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:Int(size.width),AVVideoHeightKey:Int(size.height),
            AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:12_000_000,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]])
        picture.expectsMediaDataInRealTime=true
        paint=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:picture,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:Int(size.width),kCVPixelBufferHeightKey as String:Int(size.height),
            kCVPixelBufferIOSurfacePropertiesKey as String:[String:Any]()])
        writer.add(picture)
        if hears {
            let input=AVAssetWriterInput(mediaType:.audio,outputSettings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:44_100,
                AVNumberOfChannelsKey:1,AVEncoderBitRateKey:128_000])
            input.expectsMediaDataInRealTime=true
            writer.add(input)
            voice=input
        } else {voice=nil}
        guard writer.startWriting() else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
    }
    /// False while the writer is behind, so that the page skips a picture instead of filling the memory.
    var ready:Bool {
        gate.lock();defer{gate.unlock()}
        return waiting<3
    }
    private func count(_ n:Int) {
        gate.lock();waiting+=n;gate.unlock()
    }
    func add(_ image:CGImage,at seconds:Double) {
        count(1)
        line.async{[self] in
            defer{count(-1)}
            let time=CMTime(seconds:seconds,preferredTimescale:60_000)
            guard writer.status == .writing,picture.isReadyForMoreMediaData,began==nil || time>latest,let pool=paint.pixelBufferPool else{return}
            var made:CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&made)==kCVReturnSuccess,let buffer=made else{return}
            CVPixelBufferLockBaseAddress(buffer,[])
            if let space=CGColorSpace(name:CGColorSpace.sRGB),
               let c=CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:Int(size.width),height:Int(size.height),bitsPerComponent:8,
                               bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),space:space,
                               bitmapInfo:CGImageAlphaInfo.noneSkipFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue) {
                c.interpolationQuality = .medium
                c.draw(image,in:CGRect(origin:.zero,size:size))
            }
            CVPixelBufferUnlockBaseAddress(buffer,[])
            if began==nil {writer.startSession(atSourceTime:time);began=time}
            if paint.append(buffer,withPresentationTime:time) {latest=time}
        }
    }
    /// Voices carry the clock of the microphone. If that is not the clock of the pictures, they are moved onto it.
    func add(_ sound:CMSampleBuffer,now:Double) {
        guard let voice=voice else{return}
        line.async{[self] in
            guard let start=began,writer.status == .writing,voice.isReadyForMoreMediaData else{return}
            let own=CMSampleBufferGetPresentationTimeStamp(sound)
            if shift==nil {
                let gap=CMTimeSubtract(CMTime(seconds:now,preferredTimescale:60_000),own)
                shift=abs(gap.seconds)>1 ? gap:.zero
            }
            let move=shift ?? .zero
            guard CMTimeAdd(own,move)>=start else{return}
            guard move != .zero else{voice.append(sound);return}
            var timing=CMSampleTimingInfo(duration:CMTime(value:1,timescale:44_100),presentationTimeStamp:CMTimeAdd(own,move),decodeTimeStamp:.invalid)
            _=CMSampleBufferGetSampleTimingInfo(sound,at:0,timingInfoOut:&timing)
            timing.presentationTimeStamp=CMTimeAdd(own,move)
            timing.decodeTimeStamp = .invalid
            var moved:CMSampleBuffer?
            CMSampleBufferCreateCopyWithNewTiming(allocator:nil,sampleBuffer:sound,sampleTimingEntryCount:1,sampleTimingArray:&timing,sampleBufferOut:&moved)
            if let moved=moved {voice.append(moved)}
        }
    }
    /// The last picture stays until the moment the button was pressed, so that even a very short film has a length.
    func finish(at seconds:Double) async throws->URL {
        try await withCheckedThrowingContinuation{(done:CheckedContinuation<URL,Error>) in
            line.async{[self] in
                guard let start=began,writer.status == .writing else {
                    let issue=writer.error ?? CocoaError(.fileWriteUnknown)
                    writer.cancelWriting()
                    done.resume(throwing:issue)
                    return
                }
                picture.markAsFinished()
                voice?.markAsFinished()
                let least=CMTimeAdd(start,CMTime(seconds:1,preferredTimescale:600))
                writer.endSession(atSourceTime:CMTimeMaximum(least,CMTime(seconds:seconds,preferredTimescale:60_000)))
                writer.finishWriting{[self] in
                    if writer.status == .completed {done.resume(returning:writer.outputURL)}
                    else {done.resume(throwing:writer.error ?? CocoaError(.fileWriteUnknown))}
                }
            }
        }
    }
}
