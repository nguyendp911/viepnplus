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
    @State private var sound=FilmSound.music
    @State private var voices=[FilmVoice]()
    private let files=AlbumFiles()
    private var pace:Int {
        var length:Double?
        if case .voice(let url)=sound {length=voices.first{$0.url==url}?.seconds}
        return FilmMusic.pace(scenes:chosen.count,voice:length)
    }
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
        let list=chosen,seconds=pace,tune=sound
        busy=true;progress=0;message=""
        if let old=movie {try? FileManager.default.removeItem(at:old)}
        movie=nil
        task=Task {
            defer{busy=false}
            do {
                var url=try await MovieWriter().make(list,files:files,title:heading,seconds:seconds){n in progress=tune == .none ? n:n*0.92}
                if tune != .none {
                    let silent=url
                    defer{try? FileManager.default.removeItem(at:silent)}
                    url=try await Task.detached(priority:.userInitiated){try await FilmMixer.add(tune,to:silent)}.value
                }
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
    private func toggle(_ item:TreePhoto) {
        if !selection.insert(item.id).inserted {selection.remove(item.id)}
    }
    private func thumb(_ item:TreePhoto,_ order:Int?)->some View {
        Button {toggle(item)} label:{
            Color.clear.aspectRatio(0.8,contentMode:.fit)
                .overlay {MemoryImage(photo:item,files:files).allowsHitTesting(false)}
                .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
                .overlay(alignment:.bottomLeading) {
                    Text(shortDate(Day(item.day))).font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal,7).padding(.vertical,4).background(.black.opacity(0.45),in:Capsule()).padding(6)
                }
                .overlay(alignment:.topTrailing) {
                    Group {
                        if let order=order {Text(String(order)).font(.caption.bold()).foregroundStyle(.white).frame(width:25,height:25).background(jade,in:Circle())}
                        else {Circle().fill(.black.opacity(0.28)).overlay(Circle().stroke(.white,lineWidth:1.5)).frame(width:25,height:25)}
                    }.padding(6)
                }
                .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).stroke(order==nil ? .clear:Porcelain.live,lineWidth:2.5))
                .opacity(order==nil ? 0.62:1)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(busy)
            .accessibilityLabel((item.caption.isEmpty ? Day(item.day).label:item.caption)+(order==nil ? ", chưa chọn":", cảnh \(order ?? 0)"))
    }
    var body:some View {
        let scenes=chosen
        let order=Dictionary(uniqueKeysWithValues:scenes.enumerated().map{($0.element.id,$0.offset+1)})
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("WorldCinema","Phim kỷ niệm","Ghép ảnh và video trong Album thành phim dọc."){
                    HStack(spacing:9) {
                        FigureTile(value:"\(scenes.count)/36",caption:"Cảnh",icon:"film.fill")
                        FigureTile(value:String(format:"%d:%02d",scenes.count*pace/60,scenes.count*pace%60),caption:"Thời lượng",icon:"clock.fill")
                    }
                }
                if let url=movie {
                    VStack(spacing:12) {
                        AlbumPlayer(url:url).frame(height:420).id(url).clipShape(RoundedRectangle(cornerRadius:18))
                        Button("Lưu vào Ảnh"){Task{await save(url)}}.buttonStyle(SolidAction())
                        ShareLink(item:url){Label("Chia sẻ phim",systemImage:"square.and.arrow.up")}.buttonStyle(SoftAction(wide:true))
                    }.tile()
                }
                if !message.isEmpty {Notice(message)}
                VStack(alignment:.leading,spacing:13) {
                    TextField("Tiêu đề phim",text:$heading).font(titleFace(20)).textFieldStyle(WellField())
                    SlabPicker("Chủ đề",$interval,[(0,"Tháng"),(1,"Năm"),(2,"Sinh nhật"),(3,"Yêu thích")])
                    if interval != 3 {DatePicker("Mốc",selection:$date,displayedComponents:.date)}
                    HStack {
                    Text("Âm thanh")
                    Spacer(minLength:8)
                    Picker("Âm thanh",selection:$sound) {
                        Text("Nhạc đàn tranh").tag(FilmSound.music)
                        ForEach(voices){Text($0.name+String(format:" · %d:%02d",Int($0.seconds)/60,Int($0.seconds)%60)).tag(FilmSound.voice($0.url))}
                        Text("Không có tiếng").tag(FilmSound.none)
                    }.labelsHidden()
                    }
                    if voices.isEmpty {Text("Ghi lời kể trong Gia phả kể chuyện để lồng giọng người thân vào phim.").font(.footnote).foregroundStyle(Porcelain.quiet)}
                    if !busy {Button("Dựng phim",action:run).buttonStyle(SolidAction()).disabled(scenes.isEmpty)}
                    Text("Mỗi cảnh dài \(pace) giây, tối đa 36 cảnh. Video 720p."+(pace>2 ? " Cảnh được kéo dài để vừa lời kể.":"")).font(.footnote).foregroundStyle(Porcelain.quiet)
                }.disabled(busy).tile()
                if busy {
                    VStack(spacing:11) {
                        HStack {Text("Đang dựng phim").font(.headline);Spacer();Text("\(Int(progress*100))%").font(.headline.monospacedDigit())}
                        ProgressView(value:progress).tint(vermilion)
                        Button("Hủy kết xuất"){task?.cancel()}.buttonStyle(SoftAction(tone:.red,wide:true))
                    }.tile()
                }
                if items.isEmpty {
                    VStack(spacing:4) {
                        EmptyHint(art:"Frame",title:"Album chưa có ảnh",note:"Thêm ảnh hoặc video vào Album Timeline trước, rồi quay lại dựng phim.")
                        NavigationLink("Thêm kỷ niệm"){AlbumTimeline()}.buttonStyle(SolidAction())
                    }.tile()
                } else if matches.isEmpty {
                    EmptyHint(art:"SolarDay",title:"Không có ảnh trong khoảng này",note:"Đổi mốc thời gian hoặc chủ đề ở trên.").tile()
                } else {
                    HStack(alignment:.firstTextBaseline) {
                        Text("Chọn cảnh").font(titleFace(20))
                        Spacer()
                        Text("Chạm để chọn hoặc bỏ").font(.footnote).foregroundStyle(Porcelain.quiet)
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:8) {
                        ForEach(matches){item in thumb(item,order[item.id])}
                    }
                }
            }.pageEdge()
        }.paper().pageTitle("Phim kỷ niệm").navigationBarTitleDisplayMode(.inline)
        .task{voices=await FilmVoice.all()}
        .task{do{items=try await files.list().0.sorted{$0.stamp<$1.stamp}}catch{message=error.localizedDescription}}
        .onDisappear{task?.cancel()}
    }
}

actor MovieWriter {
    private let size=CGSize(width:720,height:1280)
    private let fps:Int32=15
    /// `opening` and `closing` are whole pictures of 720 by 1280 that stand before and after the photos.
    func make(_ photos:[TreePhoto],files:AlbumFiles,title:String,seconds:Int=2,opening:UIImage?=nil,closing:UIImage?=nil,report:@escaping @MainActor (Double)->Void) async throws->URL {
        guard !photos.isEmpty else{throw CocoaError(.fileReadUnknown)}
        var list:[(photo:TreePhoto?,card:UIImage?)]=[]
        if let card=opening {list.append((photo:nil,card:card))}
        for p in photos {list.append((photo:p,card:nil))}
        if let card=closing {list.append((photo:nil,card:card))}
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
        for (i,scene) in list.enumerated() {
            let item=scene.photo
            var picture=scene.card
            if let item=item {picture=UIImage(data:try await files.display(item,large:false,pixels:1450))}
            guard let cover=picture else{throw CocoaError(.fileReadCorruptFile)}
            var generator:AVAssetImageGenerator?
            if let source=item.flatMap(files.movieURL) {
                let frames=AVAssetImageGenerator(asset:AVURLAsset(url:source))
                frames.appliesPreferredTrackTransform=true;frames.maximumSize=size
                frames.requestedTimeToleranceBefore = .zero
                frames.requestedTimeToleranceAfter=CMTime(value:1,timescale:30)
                generator=frames
            }
            let length=Int(fps)*seconds
            for frame in 0..<length {
                try Task.checkCancellation()
                var photo=cover
                if let generator=generator {
                    let second=min(Double(frame)/Double(fps),max(0,(item?.duration ?? 2)-0.06))
                    if let result=try? await generator.image(at:CMTime(seconds:second,preferredTimescale:600)){
                        photo=UIImage(cgImage:result.image)
                    }
                }
                let stop=Date().addingTimeInterval(12)
                while !input.isReadyForMoreMediaData {
                    guard writer.status == .writing,Date()<stop else{throw writer.error ?? CocoaError(.fileWriteUnknown)}
                    try await Task.sleep(for:.milliseconds(12))
                }
                let fade=min(1,Double(min(frame+1,length-frame))/4.0)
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
    private func render(_ photo:UIImage,_ item:TreePhoto?,_ title:String,_ index:Int,_ fade:Double,_ adaptor:AVAssetWriterInputPixelBufferAdaptor,_ time:CMTime)->Bool {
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
        guard let item=item else {
            photo.draw(in:CGRect(origin:.zero,size:size))
            UIGraphicsPopContext()
            CVPixelBufferUnlockBaseAddress(buffer,[])
            return adaptor.append(buffer,withPresentationTime:time)
        }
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
