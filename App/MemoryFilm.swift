import SwiftUI
import AVKit
import Photos

struct MemoryFilm:View {
    @State private var items=[TreePhoto]()
    @State private var interval=0
    @State private var date=Date()
    @State private var heading="Tháng ngày thương nhớ"
    @State private var movie:URL?
    @State private var busy=false
    @State private var message=""
    @State private var selection=Set<UUID>()
    @State private var task:Task<Void,Never>?
    @State private var progress=0.0
    private let files=AlbumFiles()
    private var matches:[TreePhoto] {
        let d=Day(date)
        return items.filter{item in
            let other=Day(item.day)
            switch interval {
            case 0:return item.month==d.y*100+d.m
            case 1:return other.y==d.y
            case 2:return other.m==d.m && other.d==d.d
            default:return item.favorite
            }
        }
    }
    private var chosen:[TreePhoto] {Array(matches.filter{!selection.contains($0.id)}.prefix(36))}
    private func run(){
        let list=chosen
        busy=true;progress=0;message=""
        if let old=movie {try? FileManager.default.removeItem(at:old)}
        movie=nil
        task=Task {
            defer{busy=false}
            do {
                let url=try await MovieWriter().make(list,files:files,title:heading){n in progress=n}
                if Task.isCancelled {try? FileManager.default.removeItem(at:url);return}
                movie=url
                message="Phim đã sẵn sàng. Hãy lưu hoặc chia sẻ trước khi rời trang."
            }catch {message=Task.isCancelled ? "Đã hủy.":"Không xuất được phim. "+error.localizedDescription}
        }
    }
    private func save(_ url:URL) async {
        guard await PHPhotoLibrary.requestAuthorization(for:.addOnly) == .authorized else {message="Chưa được phép lưu vào Ảnh.";return}
        do {
            try await PHPhotoLibrary.shared().performChanges {PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL:url)}
            message="Đã lưu video vào Ảnh."
        } catch {message=error.localizedDescription}
    }
    var body:some View {
        List {
            Section("Tạo phim từ Album Timeline"){
                Picker("Chủ đề",selection:$interval) {
                    Text("Tháng").tag(0);Text("Năm").tag(1);Text("Sinh nhật").tag(2);Text("Yêu thích").tag(3)
                }.pickerStyle(.segmented)
                if interval != 3 {DatePicker("Mốc",selection:$date,displayedComponents:.date)}
                TextField("Tiêu đề phim",text:$heading)
                Text("Tự dựng \(chosen.count) cảnh theo thời gian, tối đa 36. Mỗi mục dài 2 giây. Video dọc 720p, không âm thanh.").font(.footnote)
                if !busy {Button("Dựng phim",action:run).disabled(chosen.isEmpty)}
            }.disabled(busy)
            if busy {ProgressView(value:progress);Button("Hủy kết xuất"){task?.cancel()}}
            if let url=movie {
                AlbumPlayer(url:url).frame(height:320).id(url)
                Button("Lưu vào Ảnh"){Task{await save(url)}}
                ShareLink(item:url)
            }
            if !message.isEmpty {Text(message)}
            if items.isEmpty {NavigationLink("Thêm kỷ niệm"){AlbumTimeline()}}
            Section("Chạm để chọn hoặc bỏ"){
                ForEach(matches){item in
                    Button {
                        if !selection.insert(item.id).inserted {selection.remove(item.id)}
                    }label:{
                        HStack {
                            MemoryImage(photo:item,files:files).frame(width:54,height:54).clipShape(RoundedRectangle(cornerRadius:10))
                            Text(item.caption.isEmpty ? Day(item.day).label:item.caption).lineLimit(2)
                            Spacer()
                            Image(systemName:chosen.contains(where:{$0.id==item.id}) ? "checkmark.circle.fill":"circle")
                        }
                    }.disabled(busy)
                }
            }
        }.navigationTitle("Phim kỷ niệm").navigationBarTitleDisplayMode(.inline)
        .task{do{items=try await files.list().0.sorted{$0.stamp<$1.stamp}}catch{message=error.localizedDescription}}
        .onDisappear{task?.cancel()}
    }
}

actor MovieWriter {
    private let size=CGSize(width:720,height:1280)
    private let fps:Int32=15
    func make(_ list:[TreePhoto],files:AlbumFiles,title:String,report:@escaping @MainActor (Double)->Void) async throws->URL {
        guard !list.isEmpty else{throw CocoaError(.fileReadUnknown)}
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("ViePN-"+UUID().uuidString+".mp4")
        let writer=try AVAssetWriter(outputURL:url,fileType:.mp4)
        let settings:[String:Any]=[AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:720,AVVideoHeightKey:1280]
        let input=AVAssetWriterInput(mediaType:.video,outputSettings:settings)
        let adaptor=AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:input,sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:720,kCVPixelBufferHeightKey as String:1280])
        guard writer.canAdd(input) else{throw CocoaError(.fileWriteUnknown)}
        writer.add(input)
        guard writer.startWriting() else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
        writer.startSession(atSourceTime:.zero)
        var complete=false
        defer {
            if !complete {
                if writer.status == .writing {writer.cancelWriting()}
                try? FileManager.default.removeItem(at:url)
            }
        }
        var number:Int64=0
        for (i,item) in list.enumerated() {
            let bytes=try await files.display(item,large:false,pixels:1450)
            guard let cover=UIImage(data:bytes) else{throw CocoaError(.fileReadCorruptFile)}
            var generator:AVAssetImageGenerator?
            if let source=files.movieURL(item) {
                let frames=AVAssetImageGenerator(asset:AVURLAsset(url:source))
                frames.appliesPreferredTrackTransform=true;frames.maximumSize=size
                frames.requestedTimeToleranceBefore = .zero
                frames.requestedTimeToleranceAfter=CMTime(value:1,timescale:30)
                generator=frames
            }
            for frame in 0..<Int(fps)*2 {
                try Task.checkCancellation()
                var photo=cover
                if let generator=generator {
                    let second=min(Double(frame)/Double(fps),max(0,(item.duration ?? 2)-0.06))
                    if let result=try? await generator.image(at:CMTime(seconds:second,preferredTimescale:600)){
                        photo=UIImage(cgImage:result.image)
                    }
                }
                let stop=Date().addingTimeInterval(12)
                while !input.isReadyForMoreMediaData {
                    guard writer.status == .writing,Date()<stop else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
                    try await Task.sleep(for:.milliseconds(12))
                }
                let fade=min(1,Double(min(frame+1,30-frame))/4.0)
                let success=autoreleasepool {
                    render(photo,item,title,i,fade,adaptor,CMTime(value:number,timescale:fps))
                }
                if !success {throw writer.error ?? CocoaError(.fileWriteUnknown)}
                number+=1
            }
            await report(Double(i+1)/Double(list.count))
        }
        input.markAsFinished()
        writer.endSession(atSourceTime:CMTime(value:number,timescale:fps))
        await writer.finishWriting()
        guard writer.status == .completed else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
        complete=true
        return url
    }
    private func render(_ photo:UIImage,_ item:TreePhoto,_ title:String,_ index:Int,_ fade:Double,_ adaptor:AVAssetWriterInputPixelBufferAdaptor,_ time:CMTime)->Bool {
        var raw:CVPixelBuffer?
        guard let pool=adaptor.pixelBufferPool,CVPixelBufferPoolCreatePixelBuffer(nil,pool,&raw)==kCVReturnSuccess,let buffer=raw else{return false}
        CVPixelBufferLockBaseAddress(buffer,[])
        let info=CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let c=CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:720,height:1280,bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:info)
        else{CVPixelBufferUnlockBaseAddress(buffer,[]);return false}
        c.translateBy(x:0,y:size.height);c.scaleBy(x:1,y:-1)
        UIGraphicsPushContext(c)
        let bg=UIColor(red:0.025,green:0.16,blue:0.17,alpha:1)
        bg.setFill();c.fill(CGRect(origin:.zero,size:size))
        c.setAlpha(CGFloat(fade))
        let scale=min(676/photo.size.width,900/photo.size.height)
        let w=scale*photo.size.width,h=scale*photo.size.height
        let frame=CGRect(x:(720-w)/2,y:610-h/2,width:w,height:h)
        c.saveGState();UIBezierPath(roundedRect:frame,cornerRadius:32).addClip()
        photo.draw(in:frame);c.restoreGState()
        let style=NSMutableParagraphStyle();style.alignment = .center;style.lineBreakMode = .byTruncatingTail
        func line(_ s:String,y:CGFloat,size:CGFloat,color:UIColor) {
            let attrs:[NSAttributedString.Key:Any]=[.font:UIFont.systemFont(ofSize:size,weight:.semibold),.foregroundColor:color,.paragraphStyle:style]
            (s as NSString).draw(in:CGRect(x:26,y:y,width:668,height:92),withAttributes:attrs)
        }
        line(title,y:65,size:39,color:.white)
        line(Day(item.day).label,y:1092,size:29,color:UIColor(red:1,green:0.85,blue:0.53,alpha:1))
        line(item.caption,y:1151,size:34,color:.white)
        UIGraphicsPopContext()
        CVPixelBufferUnlockBaseAddress(buffer,[])
        return adaptor.append(buffer,withPresentationTime:time)
    }
}
