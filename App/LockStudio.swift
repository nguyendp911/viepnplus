import SwiftUI
import Photos
import AppIntents
import WidgetKit
import UniformTypeIdentifiers

struct PosterSpec {
    var art:Int = 0
    var mode:Int = 1
    var binding = 0
    var width = 0.9
    var height = 0.32
    var bottom = 0.15
    var shade = 0.68
    var lettering = Lettering.current
    var sticker = 0
    var decalX = 0.76
    var decalY = 0.36
    var decalSize = 0.23
    var agenda:[Reminder] = []
    var hideTitles = true
    /// Tết, full moon and new moon choose their own layout.
    var smart = false
    var useFamily = false
    var photo:UIImage?
    /// What this design looks like on one day.
    func dressed(_ day:Day)->Self {
        var x = self
        if useFamily { x.photo = LockPhotos.pick(day) }
        guard smart && mode != 0 else { return x }
        if day.tet <= 30 { x.mode = 5 }
        else if day.ld == 1 || day.ld == 15 {
            x.mode = 10
            x.height = max(height,0.41)
            x.bottom = min(bottom,0.13)
        }
        return x
    }
    static var current:Self {
        let d = UserDefaults.standard
        func number(_ key:String,_ fallback:Double)->Double { d.object(forKey:key) as? Double ?? fallback }
        var saved:[Reminder] = []
        if [9,14].contains(d.integer(forKey:"posterMode")),
           let data = try? Data(contentsOf:URL.documentsDirectory.appendingPathComponent("ViePN.json")) {
            saved = (try? JSONDecoder().decode([Reminder].self,from:data)) ?? []
        }
        return Self(art:d.integer(forKey:"posterArt"),mode:d.object(forKey:"posterMode") as? Int ?? 1,binding:d.integer(forKey:"lunarBinding"),
                    width:number("posterWidth",0.9),height:number("posterHeight",0.32),
                    bottom:number("posterBottom",0.15),shade:number("posterShade",0.68),sticker:d.integer(forKey:"posterSticker"),
                    decalX:number("decalX",0.76),decalY:number("decalY",0.36),decalSize:number("decalSize",0.23),agenda:saved,hideTitles:!d.bool(forKey:"posterShowTitles"),
                    smart:d.bool(forKey:"posterSmart"),useFamily:d.bool(forKey:LockPhotos.key))
    }
}
/// The Live Photo needs the picture and what lies on it apart.
enum PosterLayer {case all,back,front}
struct Poster:View {
    let x:Day
    let spec:PosterSpec
    let size:CGSize
    var layer=PosterLayer.all
    var ink:Color { Color(red:0.02,green:0.10,blue:0.125) }
    var body:some View {
        ZStack(alignment:.bottom) {
            if layer == .front {
                Color.clear
            } else if let photo = spec.photo {
                Color.black.overlay { Image(uiImage:photo).resizable().scaledToFill() }
                    .overlay { LinearGradient(colors:[.black.opacity(0.38),.clear,.black.opacity(0.30)],startPoint:.top,endPoint:.bottom) }
                    .frame(width:size.width,height:size.height).clipped()
            } else {
                PaperScene(id:spec.backgroundIndex(x))
                    .frame(width:size.width,height:size.height).clipped()
            }
            if spec.mode != 0 && layer != .back {
                let w = size.width*spec.width
                let h = size.height*spec.height
                if [1,2,3,8].contains(spec.mode) {
                    LunarPaper(x:x,w:w,h:h,theme:spec.binding,shade:spec.shade,mode:spec.mode)
                        .padding(.bottom,size.height*min(spec.bottom,0.72-spec.height))
                } else {
                    FolkPanel(x:x,mode:spec.mode,w:w,h:h,shade:spec.shade,events:spec.agenda,hidden:spec.hideTitles)
                        .padding(.bottom,size.height*min(spec.bottom,0.72-spec.height))
                }
            }
        }.frame(width:size.width,height:size.height).overlay {
            if PosterStickers.valid(spec.sticker) && layer != .back {
                let side = size.width*spec.decalSize
                Image(PosterStickers.items[spec.sticker].asset).resizable().scaledToFit().frame(width:side,height:side)
                    .shadow(color:.black.opacity(0.26),radius:5,y:3)
                    .position(x:side/2+(size.width-side)*spec.decalX,y:side/2+(size.height-side)*spec.decalY)
            }
        }.overlay { if layer != .back { WordMark(style:spec.lettering,size:size) } }.clipped()
    }

}
@MainActor func renderPoster(_ day:Day,spec:PosterSpec,layer:PosterLayer = .all)->UIImage? {
    let screen = UIScreen.main.bounds
    let size = CGSize(width:430,height:430*max(screen.height,screen.width)/min(screen.height,screen.width))
    let renderer = ImageRenderer(content:Poster(x:day,spec:spec.dressed(day),size:size,layer:layer).environment(\.locale,Locale(identifier:"vi_VN")))
    renderer.scale = 3
    renderer.isOpaque = layer != .front
    return renderer.uiImage
}
struct WallpaperIntent:AppIntent {
    static var title:LocalizedStringResource = "Tạo hình nền Lịch Việt"
    static var description = IntentDescription("Xuất hình nền hôm nay theo bố cục đã lưu trong ViePN Plus.")
    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let defaults = UserDefaults.standard
        defaults.set(true,forKey:"posterFailed")
        guard let png = renderPoster(.today,spec:.current)?.pngData() else { throw CocoaError(.fileWriteUnknown) }
        defaults.set(Date().timeIntervalSince1970,forKey:"posterLastExport")
        defaults.set(false,forKey:"posterFailed")
        return .result(value:IntentFile(data:png,filename:"LichViet.png",type:.png))
    }
}
struct LockStudio:View {
    @State var selected:Day
    @AppStorage("posterArt") var art = 0
    @AppStorage("lunarBinding") var binding = 0
    var events:[Reminder] = []
    @State private var section = 4
    @AppStorage("posterLive") private var live = true
    @AppStorage("posterLiveCalendar") private var liveCalendar = false
    @AppStorage(LockMotion.key) private var motion = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var share = 0.0
    @AppStorage("posterShowTitles") private var showTitles = false
    @AppStorage("posterSmart") private var smart = false
    @AppStorage(LockPhotos.key) private var family = false
    @AppStorage("posterMode") var mode = 1
    @AppStorage("posterWidth") var width = 0.9
    @AppStorage("posterHeight") var height = 0.32
    @AppStorage("posterBottom") var bottom = 0.15
    @AppStorage("posterShade") var shade = 0.68
    @AppStorage("posterSticker") var sticker = 0
    @AppStorage("decalX") var decalX = 0.76
    @AppStorage("decalY") var decalY = 0.36
    @AppStorage("decalSize") var decalSize = 0.23
    @AppStorage(Lettering.key) var rawLettering = ""
    private var typeBinding:Binding<Lettering> {
        Binding(get:{Lettering.read(rawLettering)},set:{ value in
            if let data = try? JSONEncoder().encode(value) {rawLettering = String(decoding:data,as:UTF8.self)}
        })
    }
    @State var message = ""
    @State var saving = false
    @State var showTime = true
    @State var typing = false
    var spec:PosterSpec { PosterSpec(art:art,mode:LockDesign.titles.indices.contains(mode) ? mode : 1,binding:binding,width:min(1,max(0.65,width)),height:safeHeight,bottom:min(0.24,max(0.06,bottom)),shade:min(0.95,max(0.4,shade)),lettering:typeBinding.wrappedValue,sticker:sticker,decalX:decalX,decalY:decalY,decalSize:decalSize,agenda:[9,14].contains(mode) ? events : [],hideTitles:!showTitles,smart:smart,useFamily:family) }
    private var moving:LockMotion { LockMotion(rawValue:motion) ?? .season }
    /// A Live Photo carries the calendar only if asked: it cannot follow the days.
    private var shown:PosterSpec {
        var s = spec
        if live && !liveCalendar { s.mode = 0 }
        return s
    }
    private var safeHeight:Double { min(0.55,max(0.23,height)) }
    var preview:some View {
        let bounds = UIScreen.main.bounds
        let h = 430*max(bounds.height,bounds.width)/min(bounds.height,bounds.width)
        let scale = min(0.53,bounds.height*(typing ? 0.19 : 0.36)/h)
        let worn = shown.dressed(selected), size = CGSize(width:430,height:h)
        return LockScene(motion:live ? moving.on(selected) : nil,moves:live && !reduce && !saving,size:size,bright:worn.brightness(selected),detail:0.4) {
            Poster(x:selected,spec:worn,size:size,layer:.back)
        } front: { ZStack(alignment:.top) {
            Poster(x:selected,spec:worn,size:size,layer:.front)
            if showTime {
                VStack(spacing:4) {
                    Text(weekdays[selected.week]+", "+selected.label).font(.system(size:22,weight:.semibold))
                    Text("09:41").font(.system(size:100,weight:.semibold,design:.rounded))
                    HStack(spacing:14) {
                        widget(.sun,.accessoryRectangular).frame(width:172,height:72)
                        widget(.water,.accessoryCircular).frame(width:72,height:72)
                        widget(.love,.accessoryCircular).frame(width:72,height:72)
                    }.padding(.top,6)
                }.foregroundStyle(worn.photo != nil || live || spec.backgroundIndex(selected) >= 2 ? Color.white : pine).padding(.top,78)
                HStack {
                    corner("checklist")
                    Spacer()
                    corner("moon.stars.fill")
                }.padding(.horizontal,46).padding(.bottom,48).frame(height:h,alignment:.bottom)
            }
        } }.frame(width:430,height:h).clipShape(RoundedRectangle(cornerRadius:53))
        .scaleEffect(scale).frame(width:430*scale,height:h*scale)
        .shadow(color:.black.opacity(0.18),radius:12,y:6)
    }
    /// Widgets of ViePN beside the scene, moving with it.
    private func widget(_ face:LockFace,_ family:WidgetFamily)->some View {
        var facts=LockFacts.sample(selected,face)
        if live {facts.air=moving.on(selected).film}
        else {facts.lively=false}
        return LockPro(face:face,now:selected.date.addingTimeInterval(34_860),family:family,facts:facts).allowsHitTesting(false)
    }
    private func corner(_ icon:String)->some View {
        Image(systemName:icon).font(.system(size:21,weight:.medium)).foregroundStyle(.white).frame(width:52,height:52).background(.black.opacity(0.38),in:Circle())
    }
    var body:some View {
        VStack(spacing:10) {
            preview
            if !typing {
                Picker("Kiểu hình nền",selection:$live) {
                    Text("Ảnh động").tag(true)
                    Text("Ảnh tĩnh").tag(false)
                }.pickerStyle(.segmented).padding(.horizontal,60).disabled(saving)
                .onChange(of:live) { _,on in section = on ? 4 : 0 }
            }
            if !typing { ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:10) {
                    ForEach(LockDesign.order,id:\.self) { i in
                        Button {
                            if live { liveCalendar = i != 0 }
                            if !live || i != 0 { mode = i }
                            if i == 9 || i == 14 { section = 3 }
                            if i == 10 && height < 0.4 { height = 0.41; bottom = min(bottom,0.13) }
                        } label: {
                            VStack(spacing:4) {
                                Image(LockDesign.icons[i]).resizable().scaledToFit().frame(width:40,height:40).shadow(color:.black.opacity(0.18),radius:2,y:1)
                                Text(LockDesign.titles[i]).font(.caption.bold()).lineLimit(1)
                            }.padding(8).frame(minWidth:79)
                            .background(shown.mode == i ? pine : Color.white.opacity(0.75),in:RoundedRectangle(cornerRadius:16))
                            .foregroundStyle(shown.mode == i ? Color.white : pine)
                        }.buttonStyle(.plain).accessibilityAddTraits(shown.mode == i ? .isSelected : [])
                    }
                }.padding(.horizontal)
            }.frame(height:84) }
            Picker("Kho trang trí",selection:$section) {
                if live { Text("Động").tag(4) }
                Text("Hình nền").tag(0)
                Text("Chữ").tag(1)
                Text("Sticker").tag(2)
                Text("Bố cục").tag(3)
            }.pickerStyle(.segmented).padding(.horizontal)
            ScrollView {
                VStack(spacing:13) {
                    switch section {
                    case 4:
                        MotionShelf(choice:$motion,calendar:$liveCalendar,day:selected,scene:spec.backgroundIndex(selected))
                    case 0:
                        LockPhotoRow()
                        NavigationLink {LayerStudio()} label:{Label("Studio nhiều lớp · 120 mẫu",systemImage:"square.3.layers.3d")}.buttonStyle(.borderedProminent)
                        ScenePicker(art:$art).disabled(family).opacity(family ? 0.45 : 1)
                        Toggle("Đổi cảnh mỗi ngày",isOn:Binding(get:{ art == 3 },set:{ art = $0 ? 3 : spec.backgroundIndex(selected) }))
                    case 1:
                        LetterStudio(style:typeBinding,typing:$typing)
                    case 2:
                        StickerBar(choice:$sticker,x:$decalX,y:$decalY,scale:$decalSize)
                    default:
                        layoutControls
                    }
                }.padding(.horizontal).padding(.bottom)
            }.id(section).onChange(of:section) { _,_ in typing = false }
            Button {Task {await save()}} label:{
                Label(saving ? (live ? "Đang tạo ảnh động \(Int(share*100))%" : "Đang lưu…") : live ? "Lưu ảnh động vào Ảnh" : "Lưu hình nền vào Ảnh",systemImage:live ? "livephoto" : "square.and.arrow.down")
                    .frame(maxWidth:.infinity).padding(.vertical,6)
            }.buttonStyle(.borderedProminent).disabled(saving).padding(.horizontal).accessibilityIdentifier("lock.save")
        }.scrollDismissesKeyboard(.interactively).padding(.vertical,6).paper().navigationTitle("Màn hình khóa").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) {
                NavigationLink { StudioSetup() } label: { Label("Tự cập nhật",systemImage:"arrow.triangle.2.circlepath").labelStyle(.titleOnly) }
            }
        }
        .onAppear { if !live && section == 4 { section = 0 } }
        #if targetEnvironment(simulator)
        .task {
            if ProcessInfo.processInfo.environment["PREVIEW_TAB"]=="15" {
                let savedLettering = rawLettering
                typeBinding.wrappedValue = Lettering(phrase:"Chúc một ngày an lành",face:15,ink:15)
                for index in [0,1,2,3,0] {
                    section = index
                    try? await Task.sleep(nanoseconds:900_000_000)
                }
                rawLettering = savedLettering
                try? Data("ok".utf8).write(to:URL.documentsDirectory.appendingPathComponent("StudioReady"))
            }
            if ProcessInfo.processInfo.environment["PREVIEW_TAB"]=="5" {
                let initial = spec
                mode = 8
                height = 0.38
                for i in 0..<13 {
                    autoreleasepool {
                    var preset = initial
                    preset.art = i % 3
                    preset.mode = [1,3,5,4,6,7,2,0,8,8,8,10,11][i]
                    if i == 11 { preset.height = 0.41; preset.bottom = 0.13; preset.art = 2 }
                    if i == 8 {
                        preset.sticker = 6
                        preset.height = 0.38
                        preset.decalX = 0.90
                        preset.decalY = 0.34
                        preset.lettering = Lettering(phrase:"Bình an nhé ♡",face:2,ink:1,scale:0.086,tilt:-6,x:0.20,y:0.28)
                    }
                    if i == 9 { preset.binding = 1; preset.width = 0.65; preset.height = 0.23 }
                    if i == 10 { preset.binding = 2; preset.width = 0.98; preset.height = 0.53 }
                    if i == 2 {
                        preset.lettering = Lettering(phrase:"Tết về rồi!",face:0,ink:1,scale:0.136,tilt:-7,x:0.5,y:0.31)
                    }
                    let path = URL.documentsDirectory.appendingPathComponent("Wallpaper-\(i).png")
                    let sample = i == 9 ? Day.from(2027,1,1,false)! : (i == 10 ? Day.from(2025,6,15,true)! : selected)
                    try? renderPoster(sample,spec:preset)?.pngData()?.write(to:path)
                    }
                }
            }
        }
        #endif
        .alert("Hình nền",isPresented:Binding(get:{!message.isEmpty},set:{_ in message = ""})){Button("Đóng") {}} message:{Text(message)}
    }
    private var layoutControls:some View {
        VStack(spacing:13) {
            if mode != 0 {
                Toggle(isOn:$smart) {
                    VStack(alignment:.leading,spacing:2) {
                        Text("Tự đổi bố cục theo ngày")
                        Text("Đón Tết trong 30 ngày cuối năm, Vòng trăng vào rằm và mùng một. Ngày khác dùng bố cục bạn chọn.").font(.footnote).foregroundStyle(.secondary)
                    }
                }.accessibilityIdentifier("lock.smart")
            }
            if mode == 14 {
                Toggle("Hiện tên người trên ảnh",isOn:$showTitles)
                Text("Lấy ngày giỗ, sinh nhật và kỷ niệm lặp hằng năm trong Kế hoạch.").font(.footnote)
            }
            if mode == 9 {
                Toggle("Hiện tên việc trên ảnh",isOn:$showTitles)
                Text("Ảnh lưu tối đa 3 lịch sắp tới theo giờ Việt Nam. Xuất lại ảnh khi lịch thay đổi hoặc dùng Phím tắt mỗi ngày. Bật thông báo trong Kế hoạch để nhận lời nhắc đúng giờ.").font(.footnote)
            }
            if [1,2,3,8].contains(mode) {
                Picker("Màu gáy lịch",selection:$binding) {
                    Text("Ngọc bích").tag(0)
                    Text("Son đỏ").tag(1)
                    Text("Chàm").tag(2)
                }.pickerStyle(.segmented)
            }
            if mode != 0 {
                control("Rộng",$width,0.65...1.0)
                control("Cao",$height,0.23...0.55)
                control("Nâng lên",Binding(get:{min(bottom,0.72-safeHeight)},set:{bottom = $0}),0.06...min(0.24,0.72-safeHeight))
                control([1,2,3,8].contains(mode) ? "Nét tranh" : "Nền tối",$shade,0.4...0.95)
                DatePicker("Ngày hiển thị",selection:Binding(get:{selected.date},set:{selected = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
            }
            Toggle("Xem thử đồng hồ và widget",isOn:$showTime)
            Text("Đồng hồ, widget và hai nút góc chỉ để xem thử, không nằm trong hình đã lưu.").font(.footnote)
            DisclosureGroup("Thêm hai widget cạnh nhau") {
                Text("Nhấn giữ màn hình khóa → Tùy chỉnh → chạm vùng tiện ích dưới đồng hồ. Tìm ViePN Plus, chọn Khóa Premium, Lịch & việc, Lịch Việt, Giờ hoàng đạo hoặc Hẹn sóc vọng. Cần bản IPA giữ widget.").font(.footnote)
            }
            if #available(iOS 18.0,*) {
                DisclosureGroup("Đổi hai nút ở góc màn hình khóa") {
                    Text("Nhấn giữ màn hình khóa → Tùy chỉnh → Màn hình khóa. Chạm dấu trừ trên nút đèn pin hoặc máy ảnh, chạm dấu cộng rồi tìm ViePN Plus để chọn Thêm việc, Thêm lịch hẹn, Âm lịch hôm nay, Thăm thú cưng, Tập trung, Tuần hương, Uống nước hoặc Ngôi nhà ký ức.").font(.footnote)
                }
            }

        }
    }
    func control(_ text:String,_ value:Binding<Double>,_ range:ClosedRange<Double>)->some View {
        HStack {Text(text).frame(width:80,alignment:.leading);Slider(value:value,in:range);Text("\(Int((value.wrappedValue*100).rounded()))%").monospacedDigit().frame(width:45)}.font(.subheadline)
    }
    @MainActor func save() async {
        saving = true
        defer {saving = false}
        let p = await PHPhotoLibrary.requestAuthorization(for:.addOnly)
        guard p == .authorized || p == .limited else {message = "Hãy cho phép ViePN Plus thêm ảnh trong Cài đặt iOS.";return}
        if live {
            share = 0
            do {
                let files = try await LockLive.make(selected,shown,moving) { share = $0 }
                defer { LockLive.discard(files) }
                try await LockLive.store(files)
                message = "Đã lưu ảnh động. Vào Cài đặt → Hình nền → Thêm hình nền mới → Ảnh, chọn ảnh vừa lưu và bật nút Live Photo ở góc dưới bên trái. Ảnh chuyển động mỗi lần bạn bật màn hình."
            } catch { message = error.localizedDescription }
            return
        }
        guard let pic = renderPoster(selected,spec:spec) else {message = "Không thể xuất ảnh.";return}
        do {
            try await PHPhotoLibrary.shared().performChanges { _ = PHAssetChangeRequest.creationRequestForAsset(from:pic) }
            message = "Đã lưu. Mở Ảnh, chọn Chia sẻ → Dùng làm hình nền. Lịch trong ảnh không tự cập nhật."
        } catch {message = error.localizedDescription}
    }
}
private struct ScenePicker: View {
    @Binding var art:Int
    var body:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            LazyHStack(spacing:10) {
                ForEach(PaperScene.ids,id:\.self) { i in
                    Button { art = i } label: {
                        VStack {
                            Color.clear.frame(width:76,height:128).background { PaperScene(id:i) }
                                .clipShape(RoundedRectangle(cornerRadius:13))
                                .overlay(RoundedRectangle(cornerRadius:13).stroke(art == i ? vermilion : Color.clear,lineWidth:3))
                            Text(PaperScene.title(i)).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.65)
                        }.frame(width:76)
                    }.buttonStyle(.plain).accessibilityAddTraits(art == i ? .isSelected : [])
                }
            }.padding(3)
        }.frame(height:160)
    }
}
