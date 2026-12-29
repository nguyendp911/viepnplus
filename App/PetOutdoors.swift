import AVKit
import Photos
import SceneKit
import SwiftUI

/// The way out of the pet room.
struct OutdoorsDoor:View {
    let open:()->Void
    var body:some View {
        Button(action:open) {
            HStack(spacing:13) {
                Image(systemName:"camera.viewfinder").font(.title.weight(.semibold)).foregroundStyle(wheat)
                    .frame(width:52,height:52).background(.white.opacity(0.13),in:RoundedRectangle(cornerRadius:16,style:.continuous))
                VStack(alignment:.leading,spacing:3) {
                    Text("Ra đời thật").font(titleFace(20))
                    Text("Đặt bé lên bàn, chụp ảnh và quay phim chung").font(.subheadline).foregroundStyle(wheat)
                }.multilineTextAlignment(.leading)
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.footnote.bold())
            }.foregroundStyle(.white).padding(14)
                .background(LinearGradient(colors:[pine,Color(red:0.03,green:0.12,blue:0.20)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22,style:.continuous))
                .contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier("pet.outdoors")
    }
}

private struct StageWindow:UIViewRepresentable {
    let stage:LifeStage
    func makeUIView(context:Context)->SCNView {stage.view}
    func updateUIView(_ v:SCNView,context:Context){}
}
private struct GlassRound:ButtonStyle {
    var on=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:18,weight:.semibold)).foregroundStyle(on ? Color.black:.white)
            .frame(width:44,height:44).background(on ? AnyShapeStyle(wheat):AnyShapeStyle(.black.opacity(0.42)),in:Circle())
            .contentShape(Circle()).opacity(configuration.isPressed ? 0.7:1)
    }
}

struct PetOutdoors:View {
    /// Pictures of this page are taken without a finger.
    var auto=false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduced
    @StateObject private var stage=LifeStage()
    @State private var film=false
    @State private var delay=0
    @State private var left=0
    @State private var counting:Task<Void,Never>?

    private func shoot() {
        if stage.recording {Task {await stage.stopFilm()};return}
        if counting != nil {counting?.cancel();counting=nil;left=0;return}
        guard delay>0 else{fire();return}
        counting=Task {
            for n in stride(from:delay,to:0,by:-1) {
                left=n
                Feel.tick()
                do {try await Task.sleep(for:.seconds(1))} catch{return}
            }
            left=0;counting=nil
            fire()
        }
    }
    private func fire() {
        if film {Task {await stage.startFilm()}} else {stage.photograph()}
    }
    private var hint:String? {
        switch stage.phase {
        case .searching:return "Hướng máy xuống mặt bàn hoặc sàn nhà"
        case .ready:return "Chạm để đặt bé xuống"
        case .placed:return stage.everyoneSleeps ? "Bé đang ngủ ngon, vẫn chụp ảnh được":nil
        default:return nil
        }
    }
    private var top:some View {
        HStack(spacing:10) {
            Button {dismiss()} label:{Image(systemName:"xmark")}.accessibilityLabel("Đóng").accessibilityIdentifier("life.close")
            Spacer()
            if stage.recording {
                HStack(spacing:7) {
                    Circle().fill(.red).frame(width:9,height:9)
                    Text(String(format:"%d:%02d",stage.seconds/60,stage.seconds%60)).monospacedDigit().font(.subheadline.bold())
                }.foregroundStyle(.white).padding(.horizontal,14).frame(height:36).background(.black.opacity(0.5),in:Capsule())
                    .accessibilityElement(children:.combine).accessibilityLabel("Đang quay, \(stage.seconds) giây")
            } else {
                HStack(spacing:4) {
                    ForEach(0..<3,id:\.self){i in
                        let here=stage.kinds.contains(i)
                        Button {stage.toggle(i)} label:{
                            PetPortrait(pet:ViePet(kind:i),side:34).frame(width:44,height:44)
                                .background(here ? wheat.opacity(0.9):.clear,in:Circle()).opacity(here ? 1:0.55)
                        }.buttonStyle(.plain).accessibilityLabel(PetHome.read(i).name).accessibilityAddTraits(here ? .isSelected:[])
                            .accessibilityIdentifier("life.pet.\(i)")
                    }
                }.padding(4).background(.black.opacity(0.42),in:Capsule())
            }
            Spacer()
            Button {delay=[0:3,3:10][delay] ?? 0;Feel.tick()} label:{
                if delay==0 {Image(systemName:"timer")} else {Text("\(delay)s").font(.subheadline.bold())}
            }.buttonStyle(GlassRound(on:delay>0)).opacity(stage.recording ? 0:1).disabled(stage.recording)
                .accessibilityLabel(delay==0 ? "Hẹn giờ, đang tắt":"Hẹn giờ \(delay) giây")
        }.buttonStyle(GlassRound())
    }
    private var tricks:some View {
        HStack(spacing:8) {
            ForEach([(5,"Nhảy","hare.fill"),(2,"Ném bóng","tennisball.fill"),(3,"Cho ăn","fork.knife"),(6,"Biểu diễn","sparkles")],id:\.0){item in
                Button {stage.perform(item.0)} label:{
                    VStack(spacing:4) {
                        Image(systemName:item.2).font(.system(size:17,weight:.semibold))
                        Text(item.1).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    }.frame(maxWidth:.infinity,minHeight:52).foregroundStyle(.white)
                        .background(.black.opacity(0.42),in:RoundedRectangle(cornerRadius:16,style:.continuous)).contentShape(Rectangle())
                }.buttonStyle(PressDepth()).accessibilityIdentifier("life.trick.\(item.0)")
            }
        }
    }
    private var shutter:some View {
        HStack {
            Button {stage.lift()} label:{Image(systemName:"arrow.counterclockwise")}
                .accessibilityLabel("Đặt lại chỗ khác").accessibilityIdentifier("life.lift").opacity(stage.recording ? 0:1).disabled(stage.recording)
            Spacer()
            Button(action:shoot) {
                ZStack {
                    Circle().stroke(.white,lineWidth:4).frame(width:76,height:76)
                    RoundedRectangle(cornerRadius:stage.recording ? 8:31,style:.continuous).fill(film ? Color.red:.white)
                        .frame(width:stage.recording ? 32:62,height:stage.recording ? 32:62)
                }.contentShape(Circle())
            }.buttonStyle(PressDepth()).accessibilityIdentifier("life.shutter")
                .accessibilityLabel(stage.recording ? "Dừng quay":(film ? "Bắt đầu quay":"Chụp ảnh"))
                .animation(reduced ? nil:.snappy(duration:0.22),value:stage.recording)
            Spacer()
            Button {film.toggle();Feel.tick()} label:{Image(systemName:film ? "camera.fill":"video.fill")}
                .accessibilityLabel(film ? "Chuyển sang chụp ảnh":"Chuyển sang quay phim").accessibilityIdentifier("life.mode")
                .opacity(stage.recording ? 0:1).disabled(stage.recording || counting != nil)
        }.buttonStyle(GlassRound()).padding(.horizontal,18)
    }
    private var refusal:some View {
        VStack(spacing:16) {
            Image(systemName:"camera.fill").font(.system(size:44)).foregroundStyle(wheat)
            Text("Cần dùng máy ảnh").font(titleFace(25))
            Text("Bé hiện ra trên hình từ máy ảnh. Hình chỉ được lưu khi bạn chọn.").multilineTextAlignment(.center)
            Button("Mở Cài đặt"){if let url=URL(string:UIApplication.openSettingsURLString){openURL(url)}}.buttonStyle(SolidAction())
        }.foregroundStyle(.white).padding(30).frame(maxWidth:.infinity,maxHeight:.infinity).background(pine)
    }
    var body:some View {
        ZStack {
            Color.black
            if stage.phase == .denied {refusal} else {StageWindow(stage:stage).accessibilityLabel("Máy ảnh, có thú cưng của bạn").accessibilityIdentifier("life.window")}
        }.ignoresSafeArea()
        .overlay {if left>0 {Text(String(left)).font(.system(size:130,weight:.bold,design:.serif)).foregroundStyle(.white).shadow(radius:12).contentTransition(.numericText()).allowsHitTesting(false)}}
        .overlay(alignment:.top){top.padding(.horizontal,16).padding(.top,8)}
        .overlay(alignment:.bottom){
            VStack(spacing:16) {
                if let hint=hint,!stage.recording {
                    Text(hint).font(.subheadline.bold()).foregroundStyle(.white).padding(.horizontal,16).padding(.vertical,10)
                        .background(.black.opacity(0.5),in:Capsule()).allowsHitTesting(false).accessibilityIdentifier("life.hint")
                }
                if stage.phase == .ready {
                    Button {stage.place()} label:{Label("Đặt xuống đây",systemImage:"pawprint.fill")}.buttonStyle(SolidAction()).accessibilityIdentifier("life.place")
                }
                if stage.phase == .placed {
                    if !stage.everyoneSleeps {tricks}
                    shutter
                }
            }.padding(.horizontal,16).padding(.bottom,10)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .statusBarHidden()
        .task {
            stage.reduced=reduced
            await stage.start()
            guard auto else{return}
            try? await Task.sleep(for:.seconds(3))
            stage.place()
        }
        .onChange(of:reduced){_,on in stage.reduced=on}
        .onChange(of:phase){_,now in
            if now == .active {if stage.shot==nil {stage.resume()}}
            else if now == .background {counting?.cancel();counting=nil;left=0;stage.pause()}
        }
        .onDisappear {counting?.cancel();stage.pause()}
        .fullScreenCover(item:$stage.shot,onDismiss:{stage.resume()}){shot in ShotReview(shot:shot).onAppear{stage.pause()}}
        .alert("Máy ảnh",isPresented:Binding(get:{!stage.trouble.isEmpty},set:{_ in stage.trouble=""})){Button("Đóng"){}} message:{Text(stage.trouble)}
    }
}

/// Looks at what was taken, then keeps it, sends it or throws it away.
struct ShotReview:View {
    let shot:LifeShot
    @Environment(\.dismiss) private var dismiss
    @State private var player:AVPlayer?
    @State private var tune=false
    @State private var scored:URL?
    @State private var busy=false
    @State private var note=""
    @State private var warning=false
    @State private var kept=Set<Int>()
    @State private var picture:URL?
    private var film:URL? {tune ? (scored ?? shot.film):shot.film}

    private func score(_ on:Bool) async {
        guard let plain=shot.film else{return}
        if on && scored==nil {
            busy=true
            defer{busy=false}
            do {scored=try await Task.detached(priority:.userInitiated){try await FilmMixer.add(.music,to:plain)}.value}
            catch {tune=false;warning=true;note="Chưa ghép được nhạc. "+error.localizedDescription;return}
        }
        kept=[]
        if let url=film {
            player?.pause()
            player=AVPlayer(url:url)
            player?.play()
        }
    }
    private func keep() async {
        busy=true
        defer{busy=false}
        guard await PHPhotoLibrary.requestAuthorization(for:.addOnly) == .authorized else {
            warning=true;note="Chưa được phép lưu vào Ảnh. Hãy mở Cài đặt rồi cho phép ViePN Plus thêm ảnh.";return
        }
        do {
            let url=film,image=shot.image
            try await PHPhotoLibrary.shared().performChanges {
                if let url=url {_=PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL:url)}
                else if let image=image {_=PHAssetChangeRequest.creationRequestForAsset(from:image)}
            }
            kept.insert(0);warning=false;note="Đã lưu vào Ảnh."
            Feel.done()
        } catch {warning=true;note="Chưa lưu được. "+error.localizedDescription}
    }
    private func album() async {
        busy=true
        defer{busy=false}
        do {
            let files=AlbumFiles()
            if let url=film {_=try await files.addMovie(url,day:Day.today.id)}
            else if let data=shot.image?.jpegData(compressionQuality:0.92) {_=try await files.add(data,day:Day.today.id,caption:"Cùng thú cưng")}
            kept.insert(1);warning=false;note="Đã thêm vào Album Timeline."
            Feel.done()
        } catch {warning=true;note="Chưa thêm được. "+error.localizedDescription}
    }
    private func close() {
        player?.pause()
        if shot.film != nil {try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
        for url in [shot.film,scored,picture] {if let url=url {try? FileManager.default.removeItem(at:url)}}
        dismiss()
    }
    var body:some View {
        VStack(spacing:14) {
            HStack {
                Button(action:close) {Label("Đóng",systemImage:"xmark")}.buttonStyle(GlassRound()).labelStyle(.iconOnly).accessibilityIdentifier("shot.close")
                Spacer()
                Text(shot.film==nil ? "Ảnh chụp chung":"Phim quay chung").font(titleFace(21)).foregroundStyle(.white)
                Spacer()
                Color.clear.frame(width:44,height:44)
            }
            Group {
                if let image=shot.image {Image(uiImage:image).resizable().scaledToFit().accessibilityLabel("Ảnh vừa chụp")}
                else if let player=player {VideoPlayer(player:player)}
                else {Color.clear}
            }.clipShape(RoundedRectangle(cornerRadius:22,style:.continuous)).frame(maxWidth:.infinity,maxHeight:.infinity)
                .overlay {if busy {ProgressView().tint(.white).padding(20).background(.black.opacity(0.5),in:RoundedRectangle(cornerRadius:16))}}
            if shot.film != nil {
                Picker("Âm thanh",selection:$tune){Text(shot.hasVoice ? "Tiếng thật":"Không tiếng").tag(false);Text("Nhạc đàn tranh").tag(true)}
                    .pickerStyle(.segmented).disabled(busy).environment(\.colorScheme,.dark)
                    .onChange(of:tune){_,on in Task {await score(on)}}
            }
            if !note.isEmpty {
                Label(note,systemImage:warning ? "exclamationmark.triangle.fill":"checkmark.circle.fill").font(.subheadline.weight(.semibold))
                    .foregroundStyle(warning ? Color.orange:wheat).accessibilityIdentifier("shot.note")
            }
            Button {Task {await keep()}} label:{Label(kept.contains(0) ? "Đã lưu vào Ảnh":"Lưu vào Ảnh",systemImage:kept.contains(0) ? "checkmark":"square.and.arrow.down")}
                .buttonStyle(SolidAction()).disabled(busy || kept.contains(0)).environment(\.colorScheme,.dark).accessibilityIdentifier("shot.save")
            HStack(spacing:10) {
                if let url=shot.film==nil ? picture:film {ShareLink(item:url){Label("Gửi đi",systemImage:"square.and.arrow.up")}}
                Button {Task {await album()}} label:{Label(kept.contains(1) ? "Đã vào Album":"Thêm vào Album",systemImage:kept.contains(1) ? "checkmark":"leaf.fill")}
                    .disabled(kept.contains(1)).accessibilityIdentifier("shot.album")
            }.buttonStyle(SoftAction(tone:wheat,wide:true)).disabled(busy)
        }
        .padding(16).background(LinearGradient(colors:[pine,Color(red:0.02,green:0.08,blue:0.12)],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .task {
            if let film=shot.film {
                player=AVPlayer(url:film)
                try? AVAudioSession.sharedInstance().setCategory(.playback)
                player?.play()
            } else if let data=shot.image?.jpegData(compressionQuality:0.92) {
                let url=FileManager.default.temporaryDirectory.appendingPathComponent("ViePN-"+String(shot.id.uuidString.prefix(8))+".jpg")
                try? data.write(to:url,options:.atomic)
                picture=url
            }
        }
        .onReceive(NotificationCenter.default.publisher(for:.AVPlayerItemDidPlayToEndTime)){note in
            guard let player=player,let item=player.currentItem,note.object as? AVPlayerItem===item,item.duration.seconds>0.5 else{return}
            player.seek(to:.zero);player.play()
        }
    }
}

#if targetEnvironment(simulator)
/// Places the companions on the drawn table, films them and opens the result, without a finger.
struct LifeProof:View {
    let page:Int
    @StateObject private var stage=LifeStage()
    @State private var shot:LifeShot?
    @State private var state="Đang chạy"
    private func check() async throws {
        await stage.start()
        for _ in 0..<60 where stage.phase != .ready {try await Task.sleep(for:.milliseconds(200))}
        guard stage.phase == .ready else{throw CocoaError(.featureUnsupported)}
        stage.toggle(PetHome.selected==0 ? 1:0);stage.toggle(PetHome.selected==2 ? 1:2)
        stage.place()
        try await Task.sleep(for:.seconds(3))
        let folder=URL.documentsDirectory
        try stage.view.snapshot().jpegData(compressionQuality:0.8)?.write(to:folder.appendingPathComponent("Proof-life.jpg"))
        await stage.startFilm()
        try await Task.sleep(for:.seconds(3))
        await stage.stopFilm()
        guard let film=stage.shot?.film else{throw CocoaError(.fileWriteUnknown)}
        let asset=AVURLAsset(url:film)
        let length=try await asset.load(.duration).seconds
        let track=try await asset.loadTracks(withMediaType:.video).first
        let size=try await track?.load(.naturalSize) ?? .zero
        let frame=try await AVAssetImageGenerator(asset:asset).image(at:CMTime(seconds:1,preferredTimescale:600)).image
        try UIImage(cgImage:frame).jpegData(compressionQuality:0.8)?.write(to:folder.appendingPathComponent("Proof-film.jpg"))
        let song=try await FilmMixer.add(.music,to:film)
        let heard=try await AVURLAsset(url:song).loadTracks(withMediaType:.audio).count
        guard length>1.5,max(size.width,size.height)==1920,heard==1 else{throw CocoaError(.fileReadCorruptFile)}
        state="Phim \(Int(size.width))×\(Int(size.height)), \(String(format:"%.1f",length)) giây"
        try Data(state.utf8).write(to:folder.appendingPathComponent("LifeReady"))
        shot=stage.shot
    }
    var body:some View {
        Group {
            if page==90 {PetOutdoors(auto:true)}
            else if let shot=shot {ShotReview(shot:shot)}
            else {StageWindow(stage:stage).overlay(alignment:.bottom){Text(state).padding().background(.white)}}
        }.toolbar(.hidden,for:.navigationBar)
        .task {
            guard page==91 else{return}
            do {try await check()} catch {
                state="Lỗi: "+error.localizedDescription
                try? Data(state.utf8).write(to:URL.documentsDirectory.appendingPathComponent("LifeError"))
            }
        }
    }
}
#endif
