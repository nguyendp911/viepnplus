import AVFoundation
import SceneKit
import UIKit

/// Turns the Tet card into a film or a still picture, away from the screen.
enum TetFilm {
    struct Size {
        var wide=1080,tall=1920,rate=30
        /// The simulator draws on the processor.
        static let small=Size(wide:360,tall:640,rate:8)
    }
    private static func renderer(_ stage:TetStage)throws->SCNRenderer {
        guard let device=MTLCreateSystemDefaultDevice() else{throw BackupPack.Problem("Máy không vẽ được cảnh 3D.")}
        let r=SCNRenderer(device:device,options:nil)
        r.scene=stage.scene
        r.pointOfView=stage.camera
        r.autoenablesDefaultLighting=false
        return r
    }
    static func still(_ card:TetCard,at time:Double?=nil,wide:Int=1080,tall:Int=1920)throws->UIImage {
        let stage=TetStage(card)
        let r=try renderer(stage)
        // All fireworks up and the wish readable.
        let t=time ?? card.show.finale+2.62
        stage.seek(t)
        return r.snapshot(atTime:t,with:CGSize(width:wide,height:tall),antialiasingMode:.multisampling4X)
    }
    static func music(_ show:TetShow)->[Float] {
        FilmMusic.festive(seconds:show.length,bursts:show.bursts.map{($0.time,$0.reach/380)})
    }
    /// A finished MP4 with music in the temporary folder.
    static func make(_ card:TetCard,size:Size=Size(),music:Bool=true,progress:@escaping @Sendable (Double)->Void) async throws->URL {
        let folder=FileManager.default.temporaryDirectory
        let silent=folder.appendingPathComponent("Thiep-"+UUID().uuidString+".mp4")
        defer{try? FileManager.default.removeItem(at:silent)}
        try await draw(card,size,silent){progress($0*0.95)}
        let result=folder.appendingPathComponent("Thiep-Tet-\(card.year)-"+String(UUID().uuidString.prefix(4))+".mp4")
        if music {
            let mixed=try await FilmMixer.lay(Self.music(card.show),under:silent)
            try FileManager.default.moveItem(at:mixed,to:result)
        } else {try FileManager.default.moveItem(at:silent,to:result)}
        progress(1)
        return result
    }
    private static func draw(_ card:TetCard,_ size:Size,_ url:URL,_ progress:(Double)->Void) async throws {
        let writer=try AVAssetWriter(outputURL:url,fileType:.mp4)
        let input=AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:size.wide,AVVideoHeightKey:size.tall,
            AVVideoColorPropertiesKey:[AVVideoColorPrimariesKey:AVVideoColorPrimaries_ITU_R_709_2,AVVideoTransferFunctionKey:AVVideoTransferFunction_ITU_R_709_2,AVVideoYCbCrMatrixKey:AVVideoYCbCrMatrix_ITU_R_709_2],
            AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:size.wide*size.tall*5,AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel]])
        input.expectsMediaDataInRealTime=false
        let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:size.wide,kCVPixelBufferHeightKey as String:size.tall])
        guard writer.canAdd(input) else{throw CocoaError(.fileWriteUnknown)}
        writer.add(input)
        guard writer.startWriting() else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
        writer.startSession(atSourceTime:.zero)
        var complete=false
        defer{if !complete && writer.status == .writing {writer.cancelWriting()}}
        let stage=TetStage(card)
        let renderer=try renderer(stage)
        let frames=Int(card.show.length*Double(size.rate))
        for n in 0..<frames {
            try Task.checkCancellation()
            let stop=Date().addingTimeInterval(15)
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing,Date()<stop else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
                try await Task.sleep(for:.milliseconds(8))
            }
            let done:Bool=autoreleasepool {
                let t=Double(n)/Double(size.rate)
                stage.seek(t)
                let shot=renderer.snapshot(atTime:t,with:CGSize(width:size.wide,height:size.tall),antialiasingMode:.multisampling4X)
                guard let image=shot.cgImage else{return false}
                return append(image,adaptor,CMTime(value:Int64(n),timescale:Int32(size.rate)),size)
            }
            guard done else{throw writer.error ?? BackupPack.Problem("Không vẽ được khung hình \(n+1). Giữ ViePN mở trên màn hình rồi thử lại.")}
            if n%5==0 {progress(Double(n)/Double(frames))}
        }
        input.markAsFinished()
        writer.endSession(atSourceTime:CMTime(value:Int64(frames),timescale:Int32(size.rate)))
        await writer.finishWriting()
        guard writer.status == .completed else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
        complete=true
    }
    private static func append(_ image:CGImage,_ adaptor:AVAssetWriterInputPixelBufferAdaptor,_ time:CMTime,_ size:Size)->Bool {
        var raw:CVPixelBuffer?
        guard let pool=adaptor.pixelBufferPool,CVPixelBufferPoolCreatePixelBuffer(nil,pool,&raw)==kCVReturnSuccess,let buffer=raw else{return false}
        CVPixelBufferLockBaseAddress(buffer,[])
        defer{CVPixelBufferUnlockBaseAddress(buffer,[])}
        let info=CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let c=CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:size.wide,height:size.tall,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),
                              space:CGColorSpace(name:CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),bitmapInfo:info) else{return false}
        c.draw(image,in:CGRect(x:0,y:0,width:size.wide,height:size.tall))
        return adaptor.append(buffer,withPresentationTime:time)
    }
}
