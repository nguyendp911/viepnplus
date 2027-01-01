import AVFoundation
import CoreMedia
import ImageIO
import UniformTypeIdentifiers
import VideoToolbox

/// The two files of a Live Photo, written so that the lock screen also plays them.
///
/// Photos only asks for one name in both files. The lock screen of iOS 17 and later refuses such a pair with
/// "Motion Not Available" unless the film also carries the two metadata tracks of the camera, is at most 1920 pixels
/// long and has its still at least half a second in. Apple does not document this. The layout of the tracks and the
/// camera's own values were measured by LivePaper, whose notice stands at the end of this file.
enum LivePair {
    struct Problem:LocalizedError {
        let errorDescription:String?
        init(_ text:String) {errorDescription=text}
    }
    static let longest=1920
    static let clock:CMTimeScale=600
    static let stillKey="com.apple.quicktime.still-image-time",turnKey="com.apple.quicktime.live-photo-still-image-transform"
    static let infoKey="com.apple.quicktime.live-photo-info"
    /// The same shape with even sides, small enough for the lock screen.
    static func fit(_ wide:Int,_ tall:Int)->(wide:Int,tall:Int) {
        let k=min(1,Double(longest)/Double(max(1,wide,tall)))
        func side(_ n:Int)->Int {max(2,Int((Double(n)*k/2).rounded())*2)}
        return (min(longest,side(wide)),min(longest,side(tall)))
    }
    /// The still, with the shared name in Apple's maker note.
    static func cover(_ image:CGImage,id:String,to url:URL,type:UTType) throws {
        guard let out=CGImageDestinationCreateWithURL(url as CFURL,type.identifier as CFString,1,nil) else{throw Problem("Không tạo được ảnh bìa.")}
        let note:[String:Any]=[kCGImagePropertyMakerAppleDictionary as String:["17":id],kCGImageDestinationLossyCompressionQuality as String:0.95]
        CGImageDestinationAddImage(out,image,note as CFDictionary)
        guard CGImageDestinationFinalize(out) else{throw Problem("Không ghi được ảnh bìa.")}
    }
    /// What the lock screen would miss in a film, or nil.
    static func fault(_ url:URL) async throws->String? {
        let asset=AVURLAsset(url:url)
        var keys=Set<String>()
        for track in try await asset.loadTracks(withMediaType:.metadata) {
            for form in try await track.load(.formatDescriptions) {
                for key in (CMMetadataFormatDescriptionGetIdentifiers(form) as? [String]) ?? [] {keys.insert(key)}
            }
        }
        for key in [stillKey,turnKey,infoKey] where !keys.contains("mdta/"+key) {return "missing "+key}
        guard let film=try await asset.loadTracks(withMediaType:.video).first else{return "no picture"}
        let size=try await film.load(.naturalSize)
        guard max(size.width,size.height)<=CGFloat(longest) else{return "too large"}
        guard try await asset.load(.metadata).contains(where:{$0.identifier == .quickTimeMetadataContentIdentifier}) else{return "no name"}
        return nil
    }

    // MARK: Atoms
    fileprivate static func big<T:FixedWidthInteger>(_ n:T)->Data {withUnsafeBytes(of:n.bigEndian){Data($0)}}
    private static func atom(_ name:String,_ body:Data)->Data {big(UInt32(8+body.count))+Data(name.utf8)+body}
    private static func atom(_ key:UInt32,_ body:Data)->Data {big(UInt32(8+body.count))+big(key)+body}
    private static func named(_ key:String)->Data {atom("keyd",Data("mdta".utf8)+Data(key.utf8))}
    private static func plain(_ type:UInt32)->Data {atom("dtyp",big(UInt32(0))+big(type))}
    private static func form(_ keys:Data) throws->CMFormatDescription {
        let body:Data=Data(count:6)+big(UInt16(1))+atom("keys",keys)
        let all=atom("mebx",body)
        var made:CMFormatDescription?
        let status=all.withUnsafeBytes{raw in
            CMMetadataFormatDescriptionCreateFromBigEndianMetadataDescriptionData(allocator:kCFAllocatorDefault,
                bigEndianMetadataDescriptionData:raw.bindMemory(to:UInt8.self).baseAddress!,size:all.count,flavor:nil,formatDescriptionOut:&made)
        }
        guard status==noErr,let ready=made else{throw Problem("Không tạo được dữ liệu Live Photo.")}
        return ready
    }
    /// One camera record for every frame.
    static func infoForm() throws->CMFormatDescription {
        let setup:Data=atom("cfgv",cameraSetup)+atom("dims",big(UInt32(1920))+big(UInt32(1440)))
        let own:Data=atom("dtyp",big(UInt32(1))+Data(("com.apple.quicktime."+infoKey).utf8))
        let key:Data=named(infoKey)+own+atom("setu",setup)+atom("ctps",plain(0))
        return try form(atom(1,key))
    }
    /// The second of the still, and a transform that changes nothing.
    static func stillForm() throws->CMFormatDescription {
        let time:Data=atom(1,named(stillKey)+plain(0x41)),turn:Data=atom(2,named(turnKey)+plain(0x53))
        return try form(time+turn)
    }
    private static func sample(_ bytes:Data,_ form:CMFormatDescription,_ time:CMTime,_ length:CMTime) throws->CMSampleBuffer {
        let failed=Problem("Không ghi được dữ liệu Live Photo.")
        var room:CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator:kCFAllocatorDefault,memoryBlock:nil,blockLength:bytes.count,blockAllocator:kCFAllocatorDefault,
                                                 customBlockSource:nil,offsetToData:0,dataLength:bytes.count,flags:kCMBlockBufferAssureMemoryNowFlag,blockBufferOut:&room)==noErr,let block=room else{throw failed}
        let copied=bytes.withUnsafeBytes{CMBlockBufferReplaceDataBytes(with:$0.baseAddress!,blockBuffer:block,offsetIntoDestination:0,dataLength:bytes.count)}
        guard copied==noErr else{throw failed}
        var timing=CMSampleTimingInfo(duration:length,presentationTimeStamp:time,decodeTimeStamp:.invalid)
        var size=bytes.count
        var made:CMSampleBuffer?
        guard CMSampleBufferCreateReady(allocator:kCFAllocatorDefault,dataBuffer:block,formatDescription:form,sampleCount:1,sampleTimingEntryCount:1,sampleTimingArray:&timing,
                                        sampleSizeEntryCount:1,sampleSizeArray:&size,sampleBufferOut:&made)==noErr,let ready=made else{throw failed}
        return ready
    }
    static func info(_ form:CMFormatDescription,_ time:CMTime,_ length:CMTime) throws->CMSampleBuffer {
        try sample(atom(1,cameraRecord),form,time,length)
    }
    static func still(_ form:CMFormatDescription,_ time:CMTime) throws->CMSampleBuffer {
        var turn=Data()
        for n in [1.0,0,0,0,1,0,0,0,1] {turn+=big(n.bitPattern)}
        return try sample(atom(1,Data([0xff]))+atom(2,turn),form,time,CMTime(value:1,timescale:clock))
    }
    private static func bytes(_ hex:String)->Data {
        let digits=Array(hex.utf8)
        func value(_ c:UInt8)->UInt8 {c<58 ? c-48:c-87}
        return Data(stride(from:0,to:digits.count-1,by:2).map{value(digits[$0])<<4 | value(digits[$0+1])})
    }
    private static let cameraSetup=bytes(
        "62706c6973743030d301020304050c5f10214c69766550686f746f4d6574616461746153657475704461746156657273696f6e5d53797374656d5665"
        + "7273696f6e5f10114672616d65776f726b56657273696f6e731001d3060708090a0b5f101350726f647563744275696c6456657273696f6e5b50726f"
        + "647563744e616d655e50726f6475637456657273696f6e583231413532373768596950686f6e65204f535431372e30d40d0e0f10111213145a436f72"
        + "654d6f74696f6e5d434d43617074757265436f72655e483130495350536572766963657359436f72654d6564696158323836382e302e32573434362e"
        + "352e335432302e325e333034352e36392e322e31312e340008000f0033004100550057005e00740080008f009800a200a700b000bb00c900d800e200"
        + "eb00f300f80000000000000201000000000000001500000000000000000000000000000107")
    private static let cameraRecord=bytes(
        "03000000bdc36d3ce3b5eb6d800000007b80ad425a2d64410a08cb3e7feea6bd79e9f63f000080400400ff0000000000000000000000000000000000"
        + "0000000007000000525e873ee66e52bf1b2a6ac4d37862bf761ed23dde3f8ec313f52f39b2f04439ff309dbf1a17f1ed1b070000206796ed1b070000"
        + "00000000000000000000000000000000")
}

/// Writes the film of a Live Photo, frame by frame.
final class LiveMovie {
    let wide:Int,tall:Int
    let hevc:Bool
    private let rate:Int
    private let writer:AVAssetWriter
    private let picture:AVAssetWriterInput,info:AVAssetWriterInput
    private let paint:AVAssetWriterInputPixelBufferAdaptor
    private let infoForm:CMFormatDescription
    private let space=CGColorSpace(name:CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    /// Two seconds of film take a few seconds to write. After this long something is wrong, and it is better to say so.
    private let limit=Date().addingTimeInterval(150)

    /// The still is frame number `key`, at least half a second in.
    init(_ url:URL,id:String,wide:Int,tall:Int,rate:Int,key:Int) throws {
        self.wide=wide;self.tall=tall;self.rate=rate
        writer=try AVAssetWriter(outputURL:url,fileType:.mov)
        let name=AVMutableMetadataItem()
        name.identifier = .quickTimeMetadataContentIdentifier
        name.value=id as NSString
        name.dataType=kCMMetadataBaseDataType_UTF8 as String
        writer.metadata=[name]
        func settings(_ codec:AVVideoCodecType,_ profile:String)->[String:Any] {
            [AVVideoCodecKey:codec,AVVideoWidthKey:wide,AVVideoHeightKey:tall,
             AVVideoColorPropertiesKey:[AVVideoColorPrimariesKey:AVVideoColorPrimaries_ITU_R_709_2,AVVideoTransferFunctionKey:AVVideoTransferFunction_ITU_R_709_2,AVVideoYCbCrMatrixKey:AVVideoYCbCrMatrix_ITU_R_709_2],
             AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:16_000_000,AVVideoProfileLevelKey:profile,AVVideoAllowFrameReorderingKey:false,AVVideoMaxKeyFrameIntervalKey:rate]]
        }
        // The lock screen wants HEVC. Every iPhone can write it; a build machine may not.
        let fine=settings(.hevc,kVTProfileLevel_HEVC_Main_AutoLevel as String)
        #if targetEnvironment(simulator)
        // On the build machine the simulator accepted HEVC but stopped taking frames.
        hevc=false
        #else
        hevc=writer.canApply(outputSettings:fine,forMediaType:.video)
        #endif
        picture=AVAssetWriterInput(mediaType:.video,outputSettings:hevc ? fine:settings(.h264,AVVideoProfileLevelH264HighAutoLevel))
        paint=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:picture,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:wide,kCVPixelBufferHeightKey as String:tall,
            kCVPixelBufferIOSurfacePropertiesKey as String:[String:Any]()])
        infoForm=try LivePair.infoForm()
        let stillForm=try LivePair.stillForm()
        info=AVAssetWriterInput(mediaType:.metadata,outputSettings:nil,sourceFormatHint:infoForm)
        let mark=AVAssetWriterInput(mediaType:.metadata,outputSettings:nil,sourceFormatHint:stillForm)
        let about=AVAssetTrack.AssociationType.metadataReferent.rawValue
        for input in [picture,info,mark] {
            input.expectsMediaDataInRealTime=false
            guard writer.canAdd(input) else{throw LivePair.Problem("Máy không ghi được phim Live Photo.")}
            writer.add(input)
            if input !== picture && input.canAddTrackAssociation(withTrackOf:picture,type:about) {input.addTrackAssociation(withTrackOf:picture,type:about)}
        }
        guard writer.startWriting() else{throw writer.error ?? LivePair.Problem("Máy không ghi được phim Live Photo.")}
        writer.startSession(atSourceTime:.zero)
        let at=CMTime(value:Int64(key)*Int64(LivePair.clock)/Int64(rate),timescale:LivePair.clock)
        guard mark.append(try LivePair.still(stillForm,at)) else{throw writer.error ?? LivePair.Problem("Không đánh dấu được ảnh bìa.")}
        mark.markAsFinished()
    }
    private func time(_ n:Int)->CMTime {CMTime(value:Int64(n)*Int64(LivePair.clock)/Int64(rate),timescale:LivePair.clock)}
    private var slow:LivePair.Problem {LivePair.Problem("Máy ghi phim quá chậm. Giữ ViePN mở rồi thử lại.")}
    private func wait(_ input:AVAssetWriterInput,_ n:Int) throws {
        let stop=min(limit,Date().addingTimeInterval(20))
        if Date()>limit {throw slow}
        while !input.isReadyForMoreMediaData {
            guard writer.status == .writing,Date()<stop else{
                print("Live film stopped at frame \(n), \(input===picture ? "picture":"metadata"), status \(writer.status.rawValue)")
                throw writer.error ?? slow
            }
            Thread.sleep(forTimeInterval:0.004)
        }
    }
    /// The drawing starts at the lower left corner, one unit is one pixel.
    func add(_ n:Int,_ draw:(CGContext) throws->Void) throws {
        try wait(picture,n)
        var made:CVPixelBuffer?
        guard let pool=paint.pixelBufferPool,CVPixelBufferPoolCreatePixelBuffer(nil,pool,&made)==kCVReturnSuccess,let buffer=made else{throw writer.error ?? LivePair.Problem("Không đủ bộ nhớ để ghi phim.")}
        // Named as sRGB, so that the film gets the same brightness as the still.
        CVBufferSetAttachment(buffer,kCVImageBufferColorPrimariesKey,kCVImageBufferColorPrimaries_ITU_R_709_2,.shouldPropagate)
        CVBufferSetAttachment(buffer,kCVImageBufferTransferFunctionKey,kCVImageBufferTransferFunction_sRGB,.shouldPropagate)
        CVPixelBufferLockBaseAddress(buffer,[])
        do {
            defer{CVPixelBufferUnlockBaseAddress(buffer,[])}
            let flags=CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            guard let g=CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:wide,height:tall,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),space:space,bitmapInfo:flags) else{throw LivePair.Problem("Không vẽ được khung hình.")}
            try draw(g)
        }
        guard paint.append(buffer,withPresentationTime:time(n)) else{throw writer.error ?? LivePair.Problem("Không ghi được khung hình.")}
        try wait(info,n)
        guard info.append(try LivePair.info(infoForm,time(n),time(1))) else{throw writer.error ?? LivePair.Problem("Không ghi được dữ liệu Live Photo.")}
    }
    func finish(_ frames:Int) throws {
        picture.markAsFinished()
        info.markAsFinished()
        writer.endSession(atSourceTime:time(frames))
        let done=DispatchSemaphore(value:0)
        writer.finishWriting{done.signal()}
        guard done.wait(timeout:.now()+60) == .success,writer.status == .completed else{throw writer.error ?? LivePair.Problem("Không hoàn tất được phim.")}
    }
    func cancel() {if writer.status == .writing {writer.cancelWriting()}}
}

// LivePaper's notice, for the metadata layout and the camera's values above (github.com/Yuyang16Z/LivePaper):
//
// MIT License
//
// Copyright (c) 2026 Yuyang Zeng
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.
