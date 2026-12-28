import AppKit
import AVFoundation
import ImageIO

/// Sets the pictures of Tools/preview/art.mjs into a Live Photo for the lock screen, one per companion.
@main struct PetRender {
    static func main()throws {
        for k in 0..<3 {try movie(k)}
    }
    private static func picture(_ path:String)->CGImage {
        guard let source=CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(source,0,nil) else{fatalError("Missing "+path)}
        return image
    }
    private static func movie(_ k:Int)throws {
        let w=900,h=1950
        let base=URL(fileURLWithPath:"App/PawWake\(k)")
        let dest=base.appendingPathExtension("mov")
        if FileManager.default.fileExists(atPath:dest.path) {try FileManager.default.removeItem(at:dest)}
        let id=UUID().uuidString
        let writer=try AVAssetWriter(outputURL:dest,fileType:.mov)
        let tag=AVMutableMetadataItem()
        tag.identifier = .quickTimeMetadataContentIdentifier
        tag.value=id as NSString
        tag.dataType=kCMMetadataBaseDataType_UTF8 as String
        writer.metadata=[tag]
        let input=AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h,
            AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:9000000,AVVideoAllowFrameReorderingKey:false]])
        let pixels=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:w,kCVPixelBufferHeightKey as String:h,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String:true])
        writer.add(input)
        let field="mdta/com.apple.quicktime.still-image-time"
        let spec=[kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as String:field,
                  kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as String:kCMMetadataBaseDataType_SInt8 as String]
        var desc:CMFormatDescription?
        let result=CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator:kCFAllocatorDefault,metadataType:kCMMetadataFormatType_Boxed,metadataSpecifications:[spec] as CFArray,formatDescriptionOut:&desc)
        precondition(result==0)
        let meta=AVAssetWriterInput(mediaType:.metadata,outputSettings:nil,sourceFormatHint:desc)
        let adapter=AVAssetWriterInputMetadataAdaptor(assetWriterInput:meta)
        writer.add(meta)
        precondition(writer.startWriting())
        writer.startSession(atSourceTime:.zero)
        let mark=AVMutableMetadataItem()
        mark.keySpace = .quickTimeMetadata
        mark.key="com.apple.quicktime.still-image-time" as NSString
        mark.value=NSNumber(value:Int8(0))
        mark.dataType=kCMMetadataBaseDataType_SInt8 as String
        let still=49
        let time=CMTimeRange(start:CMTime(value:Int64(still),timescale:30),duration:CMTime(value:1,timescale:30))
        precondition(adapter.append(AVTimedMetadataGroup(items:[mark],timeRange:time)))
        meta.markAsFinished()
        let cs=CGColorSpaceCreateDeviceRGB()
        let flags=CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        let bg=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:cs,bitmapInfo:flags)!
        let path="Shared/Art.xcassets/WidgetVista.imageset/vista.png"
        let art=picture(path)
        let width=max(900.0,1950*Double(art.width)/Double(art.height))
        bg.draw(art,in:CGRect(x:(900-width)/2,y:0,width:width,height:1950))
        let gradient=CGGradient(colorsSpace:cs,colors:[CGColor(red:0.03,green:0.16,blue:0.19,alpha:0.68),CGColor(red:0.93,green:0.78,blue:0.46,alpha:0.08)] as CFArray,locations:[0,1])!
        bg.drawLinearGradient(gradient,start:CGPoint(x:0,y:1950),end:CGPoint(x:0,y:740),options:[])
        for i in 0..<3 {
            bg.setFillColor(red:0.12,green:0.43-CGFloat(i)*0.07,blue:0.32,alpha:1)
            bg.fillEllipse(in:CGRect(x:-600+i*110,y:-1020-i*65,width:2100,height:1620))
        }
        for i in 0..<85 {
            let x=i*233%900,y=i*139%420+70
            bg.setFillColor(red:1,green:0.85,blue:0.45,alpha:i%3==0 ? 0.68:0.22)
            bg.fillEllipse(in:CGRect(x:x,y:y,width:5+i%8,height:5+i%8))
        }
        let backdrop=bg.makeImage()!
        let shade=CGGradient(colorsSpace:cs,colors:[CGColor(red:0.01,green:0.06,blue:0.06,alpha:0.62),CGColor(red:0.01,green:0.06,blue:0.06,alpha:0.30),CGColor(red:0.01,green:0.06,blue:0.06,alpha:0)] as CFArray,locations:[0,0.55,1])!
        var p=PawMotion()
        p.x = -1.5
        p.goal=0
        for n in 0..<60 {
            autoreleasepool {
                if n==18 {p.trigger(5)}
                if n==36 {p.trigger(1)}
                p.advance(1/30.0,asleep:false,still:false,rabbit:k==2,dog:k==1)
                let pet=picture("Tools/wake/\(k)-"+String(format:"%02d",n)+".webp")
                var count=0
                while !input.isReadyForMoreMediaData {
                    count+=1
                    precondition(count<3000 && writer.status == .writing)
                    Thread.sleep(forTimeInterval:0.01)
                }
                var raw:CVPixelBuffer?
                precondition(CVPixelBufferPoolCreatePixelBuffer(nil,pixels.pixelBufferPool!,&raw)==0)
                let buffer=raw!
                CVPixelBufferLockBaseAddress(buffer,[])
                let ctx=CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:w,height:h,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),space:cs,bitmapInfo:flags)!
                ctx.draw(backdrop,in:CGRect(x:0,y:0,width:w,height:h))
                let x=450+p.x*145
                // The shadow softens and shrinks as the companion leaves the ground.
                ctx.saveGState()
                ctx.translateBy(x:x,y:540)
                ctx.scaleBy(x:1,y:0.24)
                let r=150-62*p.height
                ctx.drawRadialGradient(shade,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:r,options:[])
                ctx.restoreGState()
                ctx.draw(pet,in:CGRect(x:x-290,y:440+p.height*145,width:580,height:580))
                if n==still {
                    let jpg=CGImageDestinationCreateWithURL(base.appendingPathExtension("jpg") as CFURL,"public.jpeg" as CFString,1,nil)!
                    let properties:[String:Any]=[kCGImagePropertyMakerAppleDictionary as String:["17":id],kCGImageDestinationLossyCompressionQuality as String:0.96]
                    CGImageDestinationAddImage(jpg,ctx.makeImage()!,properties as CFDictionary)
                    precondition(CGImageDestinationFinalize(jpg))
                }
                CVPixelBufferUnlockBaseAddress(buffer,[])
                precondition(pixels.append(buffer,withPresentationTime:CMTime(value:Int64(n),timescale:30)))
            }
        }
        input.markAsFinished()
        let done=DispatchSemaphore(value:0)
        writer.finishWriting {done.signal()}
        precondition(done.wait(timeout:.now()+60) == .success && writer.status == .completed)
        print("Pet care: 60 frames for \(k)")
    }
}
