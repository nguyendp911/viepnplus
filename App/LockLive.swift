import SwiftUI
import Photos
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers

extension LockMotion {
    /// The same scene for the widgets beside it.
    var film:LockFilm? {
        switch self {
        case .peach,.apricot:return .petals
        case .fireworks,.stars:return .stars
        case .fireflies,.sunshine:return .flies
        case .rain:return .rain
        case .season,.drift:return nil
        }
    }
}

/// The lights or petals of one moment. Equal moments are not drawn again: most of the time the scene is at rest.
private struct LockStrokes:View,Equatable {
    let motion:LockMotion
    let front:Bool
    let t:Double
    let size:CGSize
    /// Drawn this much smaller and then enlarged, for a scene that is shown small.
    let detail:Double
    var body:some View {
        Canvas {c,area in
            c.withCGContext {g in
                if front {motion.front(g,area,t)} else {motion.behind(g,area,t)}
            }
        }.frame(width:size.width*detail,height:size.height*detail).scaleEffect(1/detail).frame(width:size.width,height:size.height)
    }
}
/// A picture that the clock of the scene must not lay out again.
private struct LockCalm<Content:View>:View,Equatable {
    let stamp:UUID
    let content:Content
    var body:some View {content}
    nonisolated static func == (a:Self,b:Self)->Bool {a.stamp==b.stamp}
}

/// The wallpaper as the lock screen shows it: the screen wakes, the scene moves and comes to rest.
struct LockScene<Back:View,Front:View>:View {
    let motion:LockMotion?
    let moves:Bool
    let size:CGSize
    let bright:Double
    let detail:Double
    private let back:LockCalm<Back>
    private let front:LockCalm<Front>
    @State private var born=Date()
    /// Seconds from one waking to the next.
    private let round=5.2
    init(motion:LockMotion?,moves:Bool,size:CGSize,bright:Double=1,detail:Double=1,@ViewBuilder back:()->Back,@ViewBuilder front:()->Front) {
        self.motion=motion;self.moves=moves;self.size=size;self.bright=bright;self.detail=detail
        let stamp=UUID()
        self.back=LockCalm(stamp:stamp,content:back())
        self.front=LockCalm(stamp:stamp,content:front())
    }
    var body:some View {
        TimelineView(.animation(minimumInterval:1.0/30,paused:!moves || motion==nil)) {now in
            let s=max(0,now.date.timeIntervalSince(born)).truncatingRemainder(dividingBy:round)
            let t=LockMotion.scene(moves ? LockMotion.film(s-0.3):LockMotion.still)
            let pose=(motion ?? .drift).pose(motion==nil ? LockMotion.end:t)
            let dark=moves && motion != nil ? max(1-s/0.35,1-(round-s)/0.35):0
            ZStack {
                back.equatable().scaleEffect(pose.scale).offset(x:size.width*pose.shift)
                if let two=motion?.night(bright) {LinearGradient(colors:two.map{Color(red:$0.r,green:$0.g,blue:$0.b)},startPoint:.top,endPoint:.bottom).blendMode(.multiply)}
                if let motion=motion {LockStrokes(motion:motion,front:false,t:t,size:size,detail:detail).equatable().blendMode(motion.glows ? .plusLighter:.normal)}
                front.equatable()
                if let motion=motion,motion.nears {LockStrokes(motion:motion,front:true,t:t,size:size,detail:detail).equatable()}
                Color.black.opacity(max(0,dark))
            }.frame(width:size.width,height:size.height).compositingGroup().clipped()
        }.frame(width:size.width,height:size.height).allowsHitTesting(false)
    }
}
/// The same lights and petals without a break, behind a card of the app.
struct LockAir:View {
    let motion:LockMotion
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var born=Date()
    var body:some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:reduce)) {now in
            let t=LockMotion.end+(reduce ? 0:max(0,now.date.timeIntervalSince(born)))
            Canvas{c,area in c.withCGContext{motion.behind($0,area,t)}}
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Draws the wallpaper into a Live Photo.
@MainActor enum LockLive {
    static func make(_ day:Day,_ spec:PosterSpec,_ motion:LockMotion,progress:@escaping @MainActor (Double)->Void) async throws->[URL] {
        guard let back=renderPoster(day,spec:spec,layer:.back)?.cgImage,let front=renderPoster(day,spec:spec,layer:.front)?.cgImage else{throw LivePair.Problem("Không vẽ được hình nền.")}
        let kind=motion.on(day),bright=spec.dressed(day).brightness(day)
        let job=Task.detached(priority:.userInitiated) {
            try film(back,front,kind,bright){v in Task{@MainActor in progress(v)}}
        }
        return try await withTaskCancellationHandler {try await job.value} onCancel:{job.cancel()}
    }
    /// One moment of the film. The context starts at the lower left corner.
    nonisolated static func compose(_ g:CGContext,_ size:CGSize,_ back:CGImage,_ front:CGImage,_ motion:LockMotion,_ bright:Double,_ film:Double) {
        let t=LockMotion.scene(film),pose=motion.pose(t)
        let w=size.width*pose.scale,h=size.height*pose.scale
        g.interpolationQuality = .high
        g.draw(back,in:CGRect(x:(size.width-w)/2+size.width*pose.shift,y:(size.height-h)/2,width:w,height:h))
        func upright(_ draw:()->Void) {
            g.saveGState()
            g.translateBy(x:0,y:size.height)
            g.scaleBy(x:1,y:-1)
            draw()
            g.restoreGState()
        }
        upright{
            motion.darken(g,size,bright)
            motion.behind(g,size,t)
        }
        g.draw(front,in:CGRect(origin:.zero,size:size))
        upright{motion.front(g,size,t)}
    }
    nonisolated static func canvas(_ wide:Int,_ tall:Int)->CGContext? {
        CGContext(data:nil,width:wide,height:tall,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    }
    /// The still and the film. The caller removes their folder.
    nonisolated static func film(_ back:CGImage,_ front:CGImage,_ motion:LockMotion,_ bright:Double,progress:(Double)->Void) throws->[URL] {
        let fm=FileManager.default,folder=fm.temporaryDirectory.appendingPathComponent("Live-"+UUID().uuidString)
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        var complete=false
        defer{if !complete {try? fm.removeItem(at:folder)}}
        let id=UUID().uuidString,small=LivePair.fit(back.width,back.height),area=CGSize(width:small.wide,height:small.tall)
        // The calendar stays still, so it is made smaller only once.
        guard let desk=canvas(small.wide,small.tall) else{throw LivePair.Problem("Không đủ bộ nhớ để tạo ảnh động.")}
        desk.interpolationQuality = .high
        desk.draw(front,in:CGRect(origin:.zero,size:area))
        guard let sheet=desk.makeImage() else{throw LivePair.Problem("Không đủ bộ nhớ để tạo ảnh động.")}
        let movie=folder.appendingPathComponent("ViePN.mov")
        let writer=try LiveMovie(movie,id:id,wide:small.wide,tall:small.tall,rate:LockMotion.rate,key:LockMotion.stillFrame)
        do {
            for n in 0..<LockMotion.frames {
                try Task.checkCancellation()
                try autoreleasepool {
                    try writer.add(n){compose($0,area,back,sheet,motion,bright,Double(n)/Double(LockMotion.rate))}
                }
                if n%4==0 {progress(Double(n)/Double(LockMotion.frames))}
            }
            try writer.finish(LockMotion.frames)
        } catch {
            writer.cancel()
            throw error
        }
        let full=CGSize(width:back.width,height:back.height)
        guard let page=canvas(back.width,back.height) else{throw LivePair.Problem("Không đủ bộ nhớ để tạo ảnh bìa.")}
        compose(page,full,back,front,motion,bright,LockMotion.still)
        guard let image=page.makeImage() else{throw LivePair.Problem("Không đủ bộ nhớ để tạo ảnh bìa.")}
        var still=folder.appendingPathComponent("ViePN.heic")
        do {try LivePair.cover(image,id:id,to:still,type:.heic)} catch {
            still=folder.appendingPathComponent("ViePN.jpg")
            try LivePair.cover(image,id:id,to:still,type:.jpeg)
        }
        progress(1)
        complete=true
        return [still,movie]
    }
    nonisolated static func store(_ files:[URL]) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let wish=PHAssetCreationRequest.forAsset()
            wish.addResource(with:.photo,fileURL:files[0],options:nil)
            wish.addResource(with:.pairedVideo,fileURL:files[1],options:nil)
        }
    }
    static func discard(_ files:[URL]) {
        if let folder=files.first?.deletingLastPathComponent() {try? FileManager.default.removeItem(at:folder)}
    }
}

/// Chooses what moves. The chosen one shows itself moving.
struct MotionShelf:View {
    @Binding var choice:Int
    @Binding var calendar:Bool
    let day:Day
    let scene:Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let size=CGSize(width:84,height:148)
    private func card(_ m:LockMotion)->some View {
        let on=m.rawValue==choice
        return Button {
            Feel.tick()
            choice=m.rawValue
        } label:{
            VStack(spacing:6) {
                LockScene(motion:m.on(day),moves:on && !reduce,size:size,bright:PaperScene.dark.contains(scene) ? 0.3:1) {PaperScene(id:scene).frame(width:size.width,height:size.height).clipped()} front:{EmptyView()}
                    .clipShape(RoundedRectangle(cornerRadius:15,style:.continuous))
                    .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).stroke(on ? vermilion:Color.clear,lineWidth:3))
                Text(m.title).font(.caption.weight(on ? .bold:.medium)).lineLimit(1)
            // The scene itself takes no touches, the card does.
            }.frame(width:size.width).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[]).accessibilityIdentifier("lock.motion.\(m.rawValue)")
    }
    var body:some View {
        VStack(alignment:.leading,spacing:13) {
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:11) {ForEach(LockMotion.allCases){card($0)}}.padding(3)
            }.frame(height:180)
            if choice==0 {Text("Hoa đào trước Tết, pháo hoa đêm giao thừa, sao băng ngày rằm. Hôm nay là "+LockMotion.season.on(day).title.lowercased()+".").font(.footnote).foregroundStyle(.secondary)}
            Toggle(isOn:$calendar) {
                VStack(alignment:.leading,spacing:2) {
                    Text("In lịch lên ảnh động")
                    Text("iOS không cho ảnh động tự đổi theo ngày. Tắt mục này rồi xem ngày bằng widget thì không bao giờ bị cũ.").font(.footnote).foregroundStyle(.secondary)
                }
            }.accessibilityIdentifier("lock.liveCalendar")
            if reduce {Text("iPhone đang bật Giảm chuyển động nên phần xem thử đứng yên.").font(.footnote)}
        }
    }
}

#if targetEnvironment(simulator)
/// Writes real Live Photos, reads them back the way Photos does, and leaves a sheet with all effects.
struct LiveProof:View {
    @State private var photo:PHLivePhoto?
    @State private var line="Đang tạo…"
    var body:some View {
        VStack(spacing:16) {
            if let photo=photo {LiveProofView(photo:photo).frame(width:300,height:650).clipShape(RoundedRectangle(cornerRadius:34))}
            Text(line).font(.headline).multilineTextAlignment(.center)
        }.padding().task {
            let fm=FileManager.default,busy=URL.documentsDirectory.appendingPathComponent("ProofBusy")
            fm.createFile(atPath:busy.path,contents:Data("1".utf8))
            do {
                try await prove()
                try? await Task.sleep(for:.seconds(2))
                try? fm.removeItem(at:busy)
            } catch {
                try? fm.removeItem(at:busy)
                fatalError("Live Photo: \(error)")
            }
        }
    }
    private func prove() async throws {
        for film in LockFilm.allCases where UIFont(name:film.font,size:20)==nil {throw LivePair.Problem("no font "+film.font)}
        for k in 0..<3 {
            let pet=PawWallpaper.pair(k)
            guard pet.count==2 else{throw LivePair.Problem("no pet \(k)")}
            if let bad=try await LivePair.fault(pet[1]) {throw LivePair.Problem("pet \(k): "+bad)}
        }
        var spec=PosterSpec(art:2,mode:0)
        let began=Date()
        let files=try await LockLive.make(.today,spec,.peach){_ in}
        let took=Date().timeIntervalSince(began)
        if let bad=try await LivePair.fault(files[1]) {throw LivePair.Problem(bad)}
        guard let made=await PawWallpaper.load(files) else{throw LivePair.Problem("Photos refused the pair")}
        photo=made
        let film=AVURLAsset(url:files[1]),length=try await film.load(.duration).seconds
        guard abs(length-LockMotion.length)<0.05 else{throw LivePair.Problem("length \(length)")}
        let reader=AVAssetImageGenerator(asset:film)
        reader.requestedTimeToleranceBefore = .zero;reader.requestedTimeToleranceAfter = .zero
        let rest=try await reader.image(at:CMTime(seconds:LockMotion.still,preferredTimescale:600)).image
        // Every effect at the moment the screen wakes, half way and at rest.
        spec.art=2
        let kinds=LockMotion.allCases.filter{$0 != .season},w=300.0,h=650.0
        let scenes=[2,0,17,6,18,9,8,1]
        guard let desk=LockLive.canvas(Int(w)*(kinds.count+1),Int(h)*3) else{return}
        for (i,m) in kinds.enumerated() {
            spec.art=PaperScene.ids.contains(scenes[i]) ? scenes[i]:0
            spec.mode=i==1 ? 1:0
            guard let back=renderPoster(.today,spec:spec,layer:.back)?.cgImage,let front=renderPoster(.today,spec:spec,layer:.front)?.cgImage else{continue}
            for (j,film) in [1.0,1.2,LockMotion.still].enumerated() {
                desk.saveGState()
                desk.translateBy(x:Double(i)*w,y:Double(2-j)*h)
                desk.clip(to:CGRect(x:0,y:0,width:w,height:h))
                LockLive.compose(desk,CGSize(width:w,height:h),back,front,m,spec.brightness(.today),film)
                desk.restoreGState()
            }
        }
        desk.draw(rest,in:CGRect(x:Double(kinds.count)*w,y:0,width:w,height:h))
        if let sheet=desk.makeImage() {
            try LivePair.cover(sheet,id:"proof",to:URL.documentsDirectory.appendingPathComponent("Proof-Live.jpg"),type:.jpeg)
        }
        let codec=try await film.loadTracks(withMediaType:.video).first?.load(.formatDescriptions).first.map{CMFormatDescriptionGetMediaSubType($0)==kCMVideoCodecType_HEVC ? "HEVC":"H.264"} ?? "?"
        line="Live Photo đạt · \(codec) · \(String(format:"%.1f",took)) giây"
        print(line)
        LockLive.discard(files)
    }
}
private struct LiveProofView:UIViewRepresentable {
    let photo:PHLivePhoto
    func makeUIView(context:Context)->PHLivePhotoView {
        let view=PHLivePhotoView()
        view.contentMode = .scaleAspectFill
        view.livePhoto=photo
        return view
    }
    func updateUIView(_ view:PHLivePhotoView,context:Context) {}
}
#endif
