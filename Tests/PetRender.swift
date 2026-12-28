import SceneKit
import AppKit
import simd
import AVFoundation
import ImageIO

private typealias V=SIMD3<Float>
private struct Ellipsoid {
    var center:V
    let inv:simd_float3x3
    let pigment:V
    let extent:V
    init(_ node:SCNNode,_ rgb:Int){
        let m=node.simdWorldTransform
        center=V(m.columns.3.x,m.columns.3.y,m.columns.3.z)
        let matrix=simd_float3x3(columns:(
            V(m.columns.0.x,m.columns.0.y,m.columns.0.z),
            V(m.columns.1.x,m.columns.1.y,m.columns.1.z),
            V(m.columns.2.x,m.columns.2.y,m.columns.2.z)))
        inv=matrix.inverse
        let axes=matrix.transpose
        extent=V(simd_length(axes.columns.0),simd_length(axes.columns.1),simd_length(axes.columns.2))
        pigment=V(Float(rgb>>16),Float((rgb>>8)&255),Float(rgb&255))
    }
    func intersect(_ o:V,_ dir:V)->Float {
        let p=inv*(o-center),v=inv*dir
        let a=simd_dot(v,v),b=simd_dot(p,v),q=simd_dot(p,p)-1
        let disc=b*b-a*q
        if disc<=0 || b>0 {return .infinity}
        return (-b-sqrt(disc))/a
    }
}

@main struct PetRender {
    static func main()throws {
        for i in 0..<3 {
            let rig=CompanionRig(kind:i)
            try movie(rig,i)
            try clockFrames(rig,i)
            for frame in 0..<6 {
                var p=PawMotion()
                p.elapsed=0.6
                p.yaw=[-0.44,0.36,-0.34,0.4,-0.5,0.74][frame]
                p.action=[0,1,3,2,0,5][frame]
                p.age=0.72
                p.throwEnd=1.12
                if frame==5 {p.height=0.39}
                rig.pose(p,sleep:frame==4,still:false)
                var shapes=[Ellipsoid]()
                for node in rig.portraitNodes {
                    node.enumerateChildNodes { child,_ in
                        guard child.geometry is SCNSphere,let name=child.geometry?.firstMaterial?.name,let rgb=Int(name) else{return}
                        shapes.append(Ellipsoid(child,rgb))
                    }
                }
                precondition(shapes.count>28)
                try save(raster(shapes,240),"Pal3D\(i)_\(frame)")
            }
        }
        print("Pet care: 18 model portraits rendered")
    }
    private static func raster(_ parts:[Ellipsoid],_ size:Int,_ fixed:Float?=nil)->NSBitmapImageRep {
        var low=V(repeating:100),high=V(repeating:-100)
        for part in parts {
            low=simd_min(low,part.center-part.extent)
            high=simd_max(high,part.center+part.extent)
        }
        let mid=fixed==nil ? (low+high)/2:V(0,1.46,0)
        let span=fixed ?? (max(high.x-low.x,high.y-low.y)*1.12)
        let ray=simd_normalize(V(0,-0.15,-1))
        let up=simd_normalize(V(0,1,-0.15))
        let key=simd_normalize(V(-0.6,0.9,0.7))
        let half=simd_normalize(key-ray)
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bitmapFormat:.alphaNonpremultiplied,bytesPerRow:size*4,bitsPerPixel:32)!
        let pixels=bitmap.bitmapData!
        var visible=0
        for y in 0..<size {
            for x in 0..<size {
                let offset=(y*size+x)*4
                let u=(Float(x)+0.5)/Float(size)-0.5
                let v=0.5-(Float(y)+0.5)/Float(size)
                let origin=mid+V(u*span,0,0)+up*(v*span)-ray*8
                var depth=Float.infinity,hit=0
                for (i,part) in parts.enumerated() where abs(part.center.x-origin.x)<=part.extent.x {
                    let d=part.intersect(origin,ray)
                    if d<depth {depth=d;hit=i}
                }
                guard depth.isFinite else {
                    for c in 0..<4 {pixels[offset+c]=0}
                    continue
                }
                visible+=1
                let piece=parts[hit]
                let point=origin+depth*ray
                let normal=simd_normalize(piece.inv.transpose*(piece.inv*(point-piece.center)))
                var diffuse=max(0,simd_dot(normal,key))
                if diffuse>0 {
                    for (i,part) in parts.enumerated() where i != hit {
                        if part.intersect(point+normal*0.003,key).isFinite {diffuse*=0.54;break}
                    }
                }
                let sheen=pow(max(0,simd_dot(normal,half)),36)*26
                let edge=pow(max(0,1+simd_dot(normal,ray)),3)*34
                let light:Float=0.64+0.43*diffuse+0.09*normal.y
                let color=piece.pigment*light+V(repeating:sheen+edge)
                for c in 0..<3 {pixels[offset+c]=UInt8(min(255,max(0,color[c])))}
                pixels[offset+3]=255
            }
        }
        precondition(visible>size*size/12)
        return bitmap
    }
    private static func save(_ bitmap:NSBitmapImageRep,_ name:String)throws {
        let folder=URL(fileURLWithPath:"Shared/Art.xcassets/"+name+".imageset")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("pet.png"))
        let meta = #"{"images":[{"idiom":"universal","filename":"pet.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
        try Data(meta.utf8).write(to:folder.appendingPathComponent("Contents.json"))
    }
}

extension PetRender {
    private static func movie(_ rig:CompanionRig,_ k:Int)throws {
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
        let art=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil)!,0,nil)!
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
        var p=PawMotion()
        p.x = -1.5
        p.goal=0
        for n in 0..<60 {
            autoreleasepool {
                if n==18 {p.trigger(5)}
                if n==36 {p.trigger(1)}
                p.advance(1/30.0,asleep:false,still:false,rabbit:false)
                rig.pose(p,sleep:false,still:false)
                var shapes=[Ellipsoid]()
                for node in rig.portraitNodes {
                    node.enumerateChildNodes { child,_ in
                        guard child.geometry is SCNSphere,let name=child.geometry?.firstMaterial?.name,let rgb=Int(name) else{return}
                        var shape=Ellipsoid(child,rgb)
                        shape.center-=V(Float(p.x),Float(p.height),0)
                        shapes.append(shape)
                    }
                }
                let pet=raster(shapes,432,4.0).cgImage!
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
                let r=111-50*p.height
                ctx.setFillColor(red:0.02,green:0.1,blue:0.09,alpha:0.36)
                ctx.fillEllipse(in:CGRect(x:x-r,y:495,width:r*2,height:46))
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

extension PetRender {
    // One complete traversal of the seconds dial. Evaluate the 3D joints at
    // each beat, retaining the same camera so the movements stay visible.
    private static func clockFrames(_ rig:CompanionRig,_ k:Int)throws {
        for i in 0..<10 {
            var paw=PawMotion()
            paw.elapsed=Double(i)*0.42
            paw.x=[0,0.36,0.63,0.77,0.54,0,-0.42,-0.74,-0.56,-0.28][i]
            paw.yaw=[0.32,0.95,0.96,0.12,-0.68,-1,-1.08,-0.42,0.62,0.72][i]
            paw.height=[0,0.14,0.06,0,0.1,0.54,0.12,0,0.15,0.05][i]
            paw.speed=i==0 || i==3 || i==7 ? 0:0.98
            paw.stridePhase=Double(i)*Double.pi+1.38
            if i==3 || i==7 {paw.action=1;paw.age=0.75}
            rig.pose(paw,sleep:false,still:false)
            var parts=[Ellipsoid]()
            for node in rig.portraitNodes {
                node.enumerateChildNodes { n,_ in
                    guard n.geometry is SCNSphere,let value=n.geometry?.firstMaterial?.name,let color=Int(value) else{return}
                    var shape=Ellipsoid(n,color)
                    shape.center.y-=0.24
                    parts.append(shape)
                }
            }
            let art=raster(parts,192,4.15)
            try save(art,"PawStep\(k)_\(i)")
            let url=URL(fileURLWithPath:"/tmp/PawBeat\(k)-\(i).png")
            try art.representation(using:.png,properties:[:])!.write(to:url)
        }
    }
}
