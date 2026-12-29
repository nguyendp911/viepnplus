import AVFoundation
import Photos
import PhotosUI
import SceneKit
import SwiftUI

/// Runs the card on the phone, with its music, and keeps both on the same second.
@MainActor final class TetPlayer:NSObject,ObservableObject {
    @Published private(set) var playing=false
    @Published private(set) var share=0.0
    private(set) var stage:TetStage
    fileprivate weak var view:SCNView?
    private var link:CADisplayLink?
    private var time=0.0,last=0.0
    private var sound:AVAudioPlayer?
    private var tune:(photos:Int,url:URL)?
    private var composing:Task<Void,Never>?
    init(_ card:TetCard) {
        stage=TetStage(card)
        super.init()
        rest()
    }
    /// Without motion the card shows its last scene, like a printed one.
    func rest() {
        pause()
        time=stage.show.finale+2.62
        stage.seek(time)
        share=0
    }
    func apply(_ card:TetCard) {
        let length=stage.show.length
        stage.apply(card)
        if stage.show.length != length {
            sound?.stop();sound=nil
            if playing {play()} else {rest()}
        }
    }
    func play() {
        time=0;last=0;share=0
        playing=true
        stage.seek(0)
        if link==nil {
            let l=CADisplayLink(target:self,selector:#selector(frame(_:)))
            l.preferredFramesPerSecond=PowerSense.shared.rate(30)
            l.add(to:.main,forMode:.common)
            link=l
        }
        listen()
    }
    func pause() {
        playing=false
        link?.invalidate();link=nil
        composing?.cancel();composing=nil
        if sound != nil {
            sound?.stop();sound=nil
            try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        }
    }
    private func listen() {
        composing?.cancel()
        let show=stage.show
        composing=Task {
            if tune?.photos != show.photos {
                let made=await Task.detached(priority:.userInitiated){()->URL? in
                    let url=FileManager.default.temporaryDirectory.appendingPathComponent("Nhac-Tet-\(show.photos).m4a")
                    if FileManager.default.fileExists(atPath:url.path) {return url}
                    let draft=FileManager.default.temporaryDirectory.appendingPathComponent("Nhac-"+UUID().uuidString+".m4a")
                    do {
                        try FilmMixer.write(TetFilm.music(show),to:draft)
                        try? FileManager.default.moveItem(at:draft,to:url)
                        return url
                    } catch{try? FileManager.default.removeItem(at:draft);return nil}
                }.value
                if let made=made {tune=(show.photos,made)}
            }
            guard !Task.isCancelled,playing,let url=tune?.url,let player=try? AVAudioPlayer(contentsOf:url) else{return}
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            try? AVAudioSession.sharedInstance().setActive(true)
            player.currentTime=min(time,max(0,player.duration-0.1))
            player.play()
            sound=player
        }
    }
    @objc private func frame(_ link:CADisplayLink) {
        guard playing else{return}
        if last>0 {time+=min(0.1,link.timestamp-last)}
        last=link.timestamp
        if let s=sound,s.isPlaying {
            // The ear notices a jump, the eye does not: the picture follows the music.
            let gap=s.currentTime-time
            time+=abs(gap)>0.25 ? gap:gap*0.1
        }
        if time>=stage.show.length {rest();return}
        stage.seek(max(0,time))
        let part=(time/stage.show.length*100).rounded()/100
        if part != share {share=part}
    }
}
private struct TetScreen:UIViewRepresentable {
    let player:TetPlayer
    func makeUIView(context:Context)->SCNView {
        let v=SCNView()
        v.scene=player.stage.scene
        v.pointOfView=player.stage.camera
        v.antialiasingMode = .multisampling4X
        v.backgroundColor = .black
        v.isUserInteractionEnabled=false
        v.autoenablesDefaultLighting=false
        player.view=v
        return v
    }
    func updateUIView(_ v:SCNView,context:Context){}
}

struct TetStudio:View {
    /// Filled in when the card is made for somebody in the gift book.
    var recipient=""
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("motion") private var motion=true
    @AppStorage("tet.card.scene") private var scene=0
    @AppStorage("tet.card.title") private var title=0
    @AppStorage("tet.card.wish") private var wish=TetStudio.wishes[0].1
    @AppStorage("tet.card.from") private var from=""
    @AppStorage("tet.card.pets") private var petList="0,2,1"
    @State private var to=""
    @State private var photos=[UIImage]()
    @State private var picks=[PhotosPickerItem]()
    @State private var player:TetPlayer?
    @State private var job:Task<Void,Never>?
    @State private var progress=0.0
    @State private var busy=false
    @State private var loading=false
    @State private var film:URL?
    @State private var message=""
    @State private var warning=false
    @FocusState private var typing:Bool
    static let wishes:[(String,String)]=[
        ("Cả nhà","Năm mới bình an, cả nhà mạnh khỏe, sum vầy và thật nhiều tiếng cười."),
        ("Ông bà","Kính chúc ông bà sống lâu trăm tuổi, an vui bên con cháu, đón một mùa xuân ấm áp."),
        ("Cha mẹ","Con chúc cha mẹ luôn khỏe mạnh, thảnh thơi. Cảm ơn cha mẹ vì một năm yêu thương."),
        ("Anh chị em","Chúc anh chị em một năm làm ăn thuận lợi, con cái ngoan ngoãn, việc gì cũng như ý."),
        ("Bạn bè","Chúc bạn năm mới tiền vào như nước, tình yêu ngọt ngào, gặp nhau nhiều hơn năm cũ nhé!"),
        ("Đồng nghiệp","Kính chúc anh chị và gia đình một năm mới dồi dào sức khỏe, công việc hanh thông, thành công rực rỡ."),
        ("Người thương","Năm mới, điều mong nhất vẫn là được ở cạnh nhau, cùng ăn, cùng cười, cùng về nhà."),
        ("Các cháu","Chúc các cháu hay ăn chóng lớn, học giỏi, ngoan ngoãn và luôn vui vẻ.")]
    private var pets:[Int] {
        let on=Set(petList.split(separator:",").compactMap{Int($0)})
        return [0,2,1].filter(on.contains)
    }
    private var card:TetCard {
        TetCard(scene:min(2,max(0,scene)),title:min(3,max(0,title)),wish:wish,to:to,from:from,pets:pets,photos:photos)
    }
    private func say(_ text:String,_ problem:Bool=false) {message=text;warning=problem}
    private func changed() {
        if let old=film {try? FileManager.default.removeItem(at:old);film=nil}
        player?.apply(card)
    }
    private func toggle(_ kind:Int) {
        var on=Set(pets)
        if !on.insert(kind).inserted {on.remove(kind)}
        petList=on.sorted().map{String($0)}.joined(separator:",")
    }
    private func load(_ list:[PhotosPickerItem]) {
        guard !list.isEmpty else{return}
        loading=true
        Task {
            var added=[UIImage](),failed=0
            for item in list {
                guard photos.count+added.count<6 else{break}
                if let data=try? await item.loadTransferable(type:Data.self),let image=UIImage(data:data)?.preparingThumbnail(of:Self.fit(data)) {added.append(image)}
                else {failed+=1}
            }
            picks=[]
            photos+=added
            loading=false
            say(failed>0 ? "\(failed) ảnh chưa đọc được. Nếu ảnh nằm trên iCloud, hãy mở ảnh một lần rồi chọn lại.":"",failed>0)
        }
    }
    /// Keeps the shape of the photo; the longer side becomes 1600 pixels at most.
    private static func fit(_ data:Data)->CGSize {
        guard let size=UIImage(data:data)?.size,size.width>0,size.height>0 else{return CGSize(width:1600,height:1600)}
        let k=min(1,1600/max(size.width,size.height))
        return CGSize(width:size.width*k,height:size.height*k)
    }
    private func export() {
        typing=false
        player?.rest()
        let made=card
        busy=true;progress=0;say("")
        UIApplication.shared.isIdleTimerDisabled=true
        job=Task {
            defer{busy=false;job=nil;UIApplication.shared.isIdleTimerDisabled=false}
            let work=Task.detached(priority:.userInitiated) {
                try await TetFilm.make(made){n in Task{@MainActor in progress=max(progress,n)}}
            }
            do {
                let url=try await withTaskCancellationHandler{try await work.value} onCancel:{work.cancel()}
                if Task.isCancelled {try? FileManager.default.removeItem(at:url);return}
                film=url
                say("Thiệp đã xong. Bấm Gửi thiệp rồi chọn Zalo, Messenger hoặc Tin nhắn.")
            } catch is CancellationError {say("Đã hủy.")}
            catch {say("Chưa làm được thiệp. "+error.localizedDescription,true)}
        }
    }
    private func keep(_ url:URL?) async {
        guard await PHPhotoLibrary.requestAuthorization(for:.addOnly) == .authorized else{say("Chưa được phép lưu vào Ảnh. Mở Cài đặt, chọn ViePN Plus rồi cho phép thêm ảnh.",true);return}
        do {
            if let url=url {
                try await PHPhotoLibrary.shared().performChanges{PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL:url)}
                say("Đã lưu video vào Ảnh.")
            } else {
                let made=card
                let image=try await Task.detached(priority:.userInitiated){try TetFilm.still(made)}.value
                try await PHPhotoLibrary.shared().performChanges{PHAssetChangeRequest.creationRequestForAsset(from:image)}
                say("Đã lưu ảnh thiệp vào Ảnh.")
            }
        } catch {say(error.localizedDescription,true)}
    }

    // MARK: Parts
    @ViewBuilder private var screen:some View {
        let show=TetShow(photos:photos.count)
        ZStack {
            if let player=player {
                TetScreen(player:player)
                TetControls(player:player)
            } else {
                Image("TetBanner\(min(2,max(0,scene)))").resizable().scaledToFill()
                ProgressView().tint(.white)
            }
        }
        .aspectRatio(9.0/16,contentMode:.fit)
        .clipShape(RoundedRectangle(cornerRadius:24,style:.continuous))
        .shadow(color:.black.opacity(0.25),radius:14,y:8)
        .frame(maxHeight:520).frame(maxWidth:.infinity)
        .accessibilityElement(children:.contain).accessibilityLabel("Xem trước thiệp, dài \(Int(show.length.rounded())) giây")
    }
    private func label(_ text:String)->some View {Text(text).font(titleFace(19))}
    private var scenes:some View {
        VStack(alignment:.leading,spacing:11) {
            label("Cảnh nền")
            HStack(alignment:.top,spacing:10) {
                ForEach(0..<3,id:\.self){i in
                    Button {scene=i} label:{
                        VStack(spacing:6) {
                            Color.clear.aspectRatio(1.05,contentMode:.fit)
                                .overlay(alignment:.trailing){Image("TetBanner\(i)").resizable().scaledToFill().offset(x:-14)}
                                .clipShape(RoundedRectangle(cornerRadius:15,style:.continuous))
                                .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).stroke(scene==i ? vermilion:.clear,lineWidth:3))
                            Text(TetCard.scenes[i]).font(.subheadline.weight(.semibold)).foregroundStyle(scene==i ? vermilion:Color.primary)
                            Text(TetCard.places[i]).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }.contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityAddTraits(scene==i ? .isSelected:[])
                }
            }
        }.tile()
    }
    private var titles:some View {
        VStack(alignment:.leading,spacing:11) {
            label("Chữ vàng")
            LazyVGrid(columns:[GridItem(.flexible(),spacing:9),GridItem(.flexible(),spacing:9)],spacing:9) {
                ForEach(0..<4,id:\.self){i in
                    Button {title=i} label:{
                        Image("TetTitle\(i)").resizable().scaledToFit().padding(.horizontal,14).padding(.vertical,5).frame(maxWidth:.infinity)
                            .background(LinearGradient(colors:[Color(red:0.55,green:0.05,blue:0.08),Color(red:0.30,green:0.02,blue:0.05)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:15,style:.continuous))
                            .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).stroke(title==i ? Color.orange:.clear,lineWidth:3))
                    }.buttonStyle(PressDepth()).accessibilityLabel(TetCard.titles[i]).accessibilityAddTraits(title==i ? .isSelected:[])
                }
            }
        }.tile()
    }
    private var pictures:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                label("Ảnh gia đình")
                Spacer()
                Text("\(photos.count)/6").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            if photos.isEmpty {
                Text("Không bắt buộc. Mỗi ảnh hiện khoảng 3 giây trong khung sơn son.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:9) {
                        ForEach(photos.indices,id:\.self){i in
                            Image(uiImage:photos[i]).resizable().scaledToFill().frame(width:84,height:94).clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
                                .overlay(alignment:.topTrailing) {
                                    Button {if photos.indices.contains(i) {photos.remove(at:i)}} label:{
                                        Image(systemName:"xmark.circle.fill").font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white,.black.opacity(0.6)).frame(width:44,height:44).contentShape(Rectangle())
                                    }.buttonStyle(.plain).offset(x:9,y:-9).accessibilityLabel("Bỏ ảnh \(i+1)")
                                }
                                .contextMenu {
                                    if i>0 {Button("Đưa lên trước",systemImage:"arrow.left"){photos.swapAt(i,i-1)}}
                                    if i<photos.count-1 {Button("Đưa ra sau",systemImage:"arrow.right"){photos.swapAt(i,i+1)}}
                                }
                        }
                    }.padding(.top,4)
                }
            }
            if loading {ProgressView("Đang đọc ảnh")}
            PhotosPicker(selection:$picks,maxSelectionCount:max(1,6-photos.count),selectionBehavior:.ordered,matching:.images){
                Label(photos.isEmpty ? "Chọn ảnh":"Thêm ảnh",systemImage:"photo.on.rectangle.angled")
            }.buttonStyle(SoftAction(wide:true)).disabled(photos.count>=6 || loading)
        }.tile()
    }
    private var words:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                label("Lời chúc")
                Spacer()
                Menu {
                    ForEach(Self.wishes.indices,id:\.self){i in Button(Self.wishes[i].0){wish=Self.wishes[i].1}}
                } label:{Label("Gợi ý",systemImage:"text.quote")}.buttonStyle(SoftAction(tone:vermilion))
            }
            field("Gửi tới (không bắt buộc)",$to)
            TextField("Viết lời chúc",text:$wish,axis:.vertical).lineLimit(3...6).focused($typing)
                .padding(12).background(Color.gray.opacity(0.11),in:RoundedRectangle(cornerRadius:13))
                .onChange(of:wish){_,text in if text.count>TetCard.wishLimit {wish=String(text.prefix(TetCard.wishLimit))}}
            Text("\(wish.count)/\(TetCard.wishLimit)").font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.trailing)
            field("Người gửi, ví dụ Gia đình Minh Anh",$from)
        }.tile()
    }
    private func field(_ hint:String,_ text:Binding<String>)->some View {
        TextField(hint,text:text).focused($typing).padding(12).background(Color.gray.opacity(0.11),in:RoundedRectangle(cornerRadius:13))
            .onChange(of:text.wrappedValue){_,typed in if typed.count>36 {text.wrappedValue=String(typed.prefix(36))}}
    }
    private var friends:some View {
        VStack(alignment:.leading,spacing:11) {
            label("Ai cùng chúc Tết?")
            HStack(spacing:9) {
                ForEach([0,2,1],id:\.self){kind in
                    let on=pets.contains(kind)
                    Button {toggle(kind)} label:{
                        VStack(spacing:4) {
                            Image("Pal3D\(kind)_0").resizable().scaledToFit().frame(height:72).saturation(on ? 1:0).opacity(on ? 1:0.45)
                            HStack(spacing:4) {
                                Image(systemName:on ? "checkmark.circle.fill":"circle").foregroundStyle(on ? jadeText:Color.secondary)
                                Text(PetHome.read(kind).name).lineLimit(1).minimumScaleFactor(0.7)
                            }.font(.subheadline.weight(.semibold))
                        }.frame(maxWidth:.infinity).padding(.vertical,9).background(jadeText.opacity(on ? 0.12:0.04),in:RoundedRectangle(cornerRadius:15,style:.continuous)).contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityAddTraits(on ? .isSelected:[])
                }
            }
        }.tile()
    }
    @ViewBuilder private var output:some View {
        if busy {
            VStack(spacing:11) {
                HStack {Text("Đang dựng thiệp").font(.headline);Spacer();Text("\(Int(progress*100))%").font(.headline.monospacedDigit())}
                ProgressView(value:min(1,progress)).tint(vermilion)
                Text("Giữ ViePN mở trên màn hình trong lúc dựng.").font(.footnote).foregroundStyle(.secondary)
                Button("Hủy"){job?.cancel()}.buttonStyle(SoftAction(tone:.red,wide:true))
            }.tile()
        } else if let film=film {
            VStack(spacing:10) {
                ShareLink(item:film){Label("Gửi thiệp",systemImage:"paperplane.fill")}.buttonStyle(SolidAction())
                HStack(spacing:9) {
                    Button("Lưu video"){Task{await keep(film)}}.buttonStyle(SoftAction(wide:true))
                    Button("Lưu ảnh"){Task{await keep(nil)}}.buttonStyle(SoftAction(wide:true))
                }
            }
        } else {
            VStack(spacing:10) {
                Button("Tạo video thiệp",systemImage:"film.stack"){export()}.buttonStyle(SolidAction()).accessibilityIdentifier("tet.export")
                Button("Chỉ lưu ảnh thiệp"){Task{await keep(nil)}}.buttonStyle(SoftAction(wide:true))
            }
        }
        if !message.isEmpty {Notice(message,warning:warning)}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                screen
                output
                Group {scenes;titles;words;pictures;friends}.disabled(busy)
                Text("Video dọc 1080 × 1920, dài \(Int(TetShow(photos:photos.count).length.rounded())) giây, có nhạc và tiếng pháo hoa. Mọi thứ được dựng ngay trên máy.").font(.footnote).foregroundStyle(.secondary)
            }.padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .paper().navigationTitle("Thiệp Tết").navigationBarTitleDisplayMode(.inline)
        .task {
            guard player==nil else{return}
            to=recipient
            // Lets the page slide in before the models are read.
            try? await Task.sleep(for:.milliseconds(350))
            guard !Task.isCancelled else{return}
            let p=TetPlayer(card)
            player=p
            if motion && !reduce {p.play()}
        }
        .onChange(of:picks){_,list in load(list)}
        .onChange(of:card){_,_ in changed()}
        .onChange(of:phase){_,p in
            if p != .active {
                player?.rest()
                // iOS stops drawing for apps in the background.
                if p == .background {job?.cancel()}
            }
        }
        .onDisappear {player?.rest();job?.cancel()}
        .toolbar {ToolbarItemGroup(placement:.keyboard){Spacer();Button("Xong"){typing=false}}}
    }
}
private struct TetControls:View {
    @ObservedObject var player:TetPlayer
    var body:some View {
        ZStack(alignment:.bottom) {
            Button {player.playing ? player.rest():player.play()} label:{
                ZStack {
                    Color.clear
                    if !player.playing {
                        Image(systemName:"play.fill").font(.title.weight(.bold)).foregroundStyle(.white).frame(width:68,height:68)
                            .background(.black.opacity(0.42),in:Circle()).overlay(Circle().stroke(.white.opacity(0.75),lineWidth:1.5))
                    }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(player.playing ? "Dừng xem thử":"Xem thử có nhạc").accessibilityIdentifier("tet.play")
            if player.playing {
                GeometryReader {g in
                    Capsule().fill(.white.opacity(0.28)).overlay(alignment:.leading){Capsule().fill(wheat).frame(width:g.size.width*player.share)}
                }.frame(height:3).padding(.horizontal,16).padding(.bottom,12).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
