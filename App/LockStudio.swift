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
    /// Style of a 3D calendar, or -1 for the one of its ground.
    var craft = -1
    var photo:UIImage?
    private func ground(_ day:Day)->CraftStyle? { photo == nil ? LockPreset.style(backgroundIndex(day)) : nil }
    func block(_ day:Day)->(style:CraftStyle,ground:CraftStyle?) {
        let under = ground(day)
        return (CraftStyle(rawValue:craft) ?? under ?? LockPreset.form(mode)?.natural ?? .porcelain,under)
    }
    /// Colour of the clock in the previews.
    func clock(_ day:Day)->Color {
        if let under = ground(day) { return under.skin.on.color }
        return photo != nil || backgroundIndex(day) >= 2 ? .white : pine
    }
    /// What this design looks like on one day.
    func dressed(_ day:Day)->Self {
        var x = self
        if useFamily { x.photo = LockPhotos.pick(day) }
        guard smart && mode != 0 else { return x }
        let solid = LockPreset.form(mode) != nil
        if day.tet <= 30 { x.mode = solid ? LockPreset.layout+CraftForm.count.index : 5 }
        else if day.ld == 1 || day.ld == 15 {
            x.mode = solid ? LockPreset.layout+CraftForm.dial.index : 10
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
                    smart:d.bool(forKey:"posterSmart"),useFamily:d.bool(forKey:LockPhotos.key),craft:d.object(forKey:"posterCraft") as? Int ?? -1)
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
                if let form = LockPreset.form(spec.mode) {
                    CraftPanel(day:x,form:form,spec:spec,w:w,h:h)
                        .padding(.bottom,size.height*min(spec.bottom,0.72-spec.height))
                } else if [1,2,3,8].contains(spec.mode) {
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
/// A 3D calendar on the wallpaper: free on its own ground, on a dark plate over paintings and photos.
private struct CraftPanel:View {
    let day:Day
    let form:CraftForm
    let spec:PosterSpec
    let w,h:CGFloat
    var body:some View {
        let look = spec.block(day), free = look.ground != nil
        CraftView(form:form,style:look.style,facts:CraftFacts(day),size:.panel,bare:!free,over:look.ground)
            .padding(free ? 0 : w*0.03)
            .frame(width:w,height:h)
            .background {
                if !free {
                    let deep = look.style.bright ? Color(red:0.03,green:0.13,blue:0.14) : look.style.skin.ground[1].color
                    RoundedRectangle(cornerRadius:w*0.075,style:.continuous).fill(deep.opacity(spec.shade))
                        .overlay { RoundedRectangle(cornerRadius:w*0.075,style:.continuous).strokeBorder(.white.opacity(0.22),lineWidth:1) }
                        .shadow(color:.black.opacity(0.3),radius:w*0.04,y:w*0.022)
                }
            }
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
/// The wallpaper with a clock and widgets over it, as large as the space allows.
struct LockStage:View {
    let day:Day
    /// Already dressed for the day.
    let spec:PosterSpec
    let motion:LockMotion?
    let moves:Bool
    let tall:CGFloat
    var clock = true
    var body:some View {
        let bounds = UIScreen.main.bounds
        let h = 430*max(bounds.height,bounds.width)/min(bounds.height,bounds.width)
        let scale = min(0.53,tall/h), size = CGSize(width:430,height:h)
        LockScene(motion:motion,moves:moves,size:size,bright:spec.brightness(day),detail:0.4) {
            Poster(x:day,spec:spec,size:size,layer:.back)
        } front: { ZStack(alignment:.top) {
            Poster(x:day,spec:spec,size:size,layer:.front)
            if clock {
                VStack(spacing:4) {
                    Text(weekdays[day.week]+", "+day.label).font(.system(size:22,weight:.semibold))
                    Text("09:41").font(.system(size:100,weight:.semibold,design:.rounded))
                    HStack(spacing:14) {
                        widget(.sun,.accessoryRectangular).frame(width:172,height:72)
                        widget(.water,.accessoryCircular).frame(width:72,height:72)
                        widget(.love,.accessoryCircular).frame(width:72,height:72)
                    }.padding(.top,6)
                }.foregroundStyle(motion == nil ? spec.clock(day) : Color.white).padding(.top,78)
                HStack {
                    corner("checklist")
                    Spacer()
                    corner("moon.stars.fill")
                }.padding(.horizontal,46).padding(.bottom,48).frame(height:h,alignment:.bottom)
            }
        } }.frame(width:430,height:h).clipShape(RoundedRectangle(cornerRadius:53))
        .scaleEffect(scale).frame(width:430*scale,height:h*scale)
        .shadow(color:.black.opacity(0.18),radius:12,y:6)
        .accessibilityElement(children:.ignore).accessibilityLabel("Xem thử màn hình khóa")
    }
    /// Widgets of ViePN beside the scene.
    private func widget(_ face:LockFace,_ family:WidgetFamily)->some View {
        var facts=LockFacts.sample(day,face)
        facts.lively=motion != nil
        return LockPro(face:face,now:day.date.addingTimeInterval(34_860),family:family,facts:facts).allowsHitTesting(false)
    }
    private func corner(_ icon:String)->some View {
        Image(systemName:icon).font(.system(size:21,weight:.medium)).foregroundStyle(.white).frame(width:52,height:52).background(.black.opacity(0.38),in:Circle())
    }
}
@MainActor enum LockSaver {
    /// Puts the wallpaper in Photos and says what to do next.
    static func save(_ day:Day,_ spec:PosterSpec,_ motion:LockMotion?,progress:@escaping @MainActor (Double)->Void) async -> String {
        let p = await PHPhotoLibrary.requestAuthorization(for:.addOnly)
        guard p == .authorized || p == .limited else {return "Hãy cho phép ViePN Plus thêm ảnh trong Cài đặt iOS."}
        do {
            if let motion {
                let files = try await LockLive.make(day,spec,motion,progress:progress)
                defer { LockLive.discard(files) }
                try await LockLive.store(files)
                return "Đã lưu ảnh động. Vào Cài đặt → Hình nền → Thêm hình nền mới → Ảnh, chọn ảnh vừa lưu và bật nút Live Photo ở góc dưới bên trái. Ảnh chuyển động mỗi lần bạn bật màn hình."
            }
            guard let pic = renderPoster(day,spec:spec) else {return "Không thể xuất ảnh."}
            try await PHPhotoLibrary.shared().performChanges { _ = PHAssetChangeRequest.creationRequestForAsset(from:pic) }
            return "Đã lưu. Mở Ảnh, chọn Chia sẻ → Dùng làm hình nền."+(spec.mode == 0 ? "" : " Lịch trong ảnh không tự cập nhật.")
        } catch {return error.localizedDescription}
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
    @AppStorage("posterCraft") private var craft = -1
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
    var spec:PosterSpec { PosterSpec(art:art,mode:LockDesign.titles.indices.contains(mode) ? mode : 1,binding:binding,width:min(1,max(0.65,width)),height:safeHeight,bottom:min(0.24,max(0.06,bottom)),shade:min(0.95,max(0.4,shade)),lettering:typeBinding.wrappedValue,sticker:sticker,decalX:decalX,decalY:decalY,decalSize:decalSize,agenda:[9,14].contains(mode) ? events : [],hideTitles:!showTitles,smart:smart,useFamily:family,craft:craft) }
    private var moving:LockMotion { LockMotion(rawValue:motion) ?? .season }
    /// A Live Photo carries the calendar only if asked: it cannot follow the days.
    private var shown:PosterSpec {
        var s = spec
        if live && !liveCalendar { s.mode = 0 }
        return s
    }
    private var safeHeight:Double { min(0.55,max(0.23,height)) }
    var preview:some View {
        LockStage(day:selected,spec:shown.dressed(selected),motion:live ? moving.on(selected) : nil,moves:live && !reduce && !saving,
                  tall:UIScreen.main.bounds.height*(typing ? 0.19 : 0.36),clock:showTime)
    }
    var body:some View {
        VStack(spacing:10) {
            preview
            if !typing {
                SlabPicker("Kiểu hình nền",$live,[(true,"Ảnh động"),(false,"Ảnh tĩnh")]).padding(.horizontal,60).disabled(saving)
                .onChange(of:live) { _,on in section = on ? 4 : 0 }
            }
            if !typing { ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:10) {
                    ForEach(LockDesign.order,id:\.self) { i in
                        Button {
                            if live { liveCalendar = i != 0 }
                            if !live || i != 0 { mode = i }
                            if i == 9 || i == 14 || LockPreset.form(i) != nil { section = 3 }
                            if LockDesign.tall(i) && height < 0.4 { height = LockPreset.form(i) == nil ? 0.41 : 0.42; bottom = min(bottom,0.13) }
                        } label: {
                            VStack(spacing:4) {
                                if let form = LockPreset.form(i) {
                                    CraftTile(form:form,style:form.natural,facts:CraftFacts(selected),corner:9).frame(width:40,height:40)
                                } else {
                                    Image(LockDesign.icons[i]).resizable().scaledToFit().frame(width:40,height:40).shadow(color:.black.opacity(0.18),radius:2,y:1)
                                }
                                Text(LockDesign.titles[i]).font(.caption.bold()).lineLimit(1)
                            }.padding(8).frame(minWidth:79)
                            .keyFace(shown.mode == i,radius:16)
                            .foregroundStyle(shown.mode == i ? Color.white : Color.primary)
                        }.buttonStyle(PressDepth()).accessibilityAddTraits(shown.mode == i ? .isSelected : [])
                    }
                }.padding(.horizontal)
            }.frame(height:84) }
            SlabPicker("Kho trang trí",$section,shelves).padding(.horizontal)
            ScrollView {
                VStack(spacing:13) {
                    switch section {
                    case 4:
                        MotionShelf(choice:$motion,calendar:$liveCalendar,day:selected,scene:spec.backgroundIndex(selected))
                    case 0:
                        LockPhotoRow()
                        ScenePicker(art:$art).disabled(family).opacity(family ? 0.45 : 1)
                        NavigationLink { LockLibrary() } label: { Label("Xem kho mẫu có sẵn",systemImage:"square.grid.2x2.fill") }.buttonStyle(SoftAction())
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
                Label(saving ? (live && share < 1 ? "Đang tạo ảnh động \(Int(share*100))%" : "Đang lưu vào Ảnh…") : live ? "Lưu ảnh động vào Ảnh" : "Lưu hình nền vào Ảnh",systemImage:live ? "livephoto" : "square.and.arrow.down")
                    .frame(maxWidth:.infinity).padding(.vertical,6)
            }.buttonStyle(SolidAction()).disabled(saving).padding(.horizontal).accessibilityIdentifier("lock.save")
        }.scrollDismissesKeyboard(.interactively).padding(.vertical,6).paper().pageTitle("Màn hình khóa").navigationBarTitleDisplayMode(.inline)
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
    private var shelves:[(Int,String)] {
        let all=[(4,"Động"),(0,"Hình nền"),(1,"Chữ"),(2,"Sticker"),(3,"Bố cục")]
        return live ? all:Array(all.dropFirst())
    }
    private var layoutControls:some View {
        VStack(spacing:13) {
            if mode != 0 {
                Toggle(isOn:$smart) {
                    VStack(alignment:.leading,spacing:2) {
                        Text("Tự đổi bố cục theo ngày")
                        Text("Đón Tết trong 30 ngày cuối năm, Vòng trăng vào rằm và mùng một. Ngày khác dùng bố cục bạn chọn.").font(.footnote).foregroundStyle(Porcelain.quiet)
                    }
                }.accessibilityIdentifier("lock.smart")
            }
            if LockPreset.form(mode) != nil {
                VStack(alignment:.leading,spacing:8) {
                    Text("Phong cách khối").font(.subheadline.bold())
                    CraftSwatches(choice:$craft,first:[(-1,"Theo nền","photo.fill")])
                }
            }
            if mode == 14 {
                Toggle("Hiện tên người trên ảnh",isOn:$showTitles)
                Text("Lấy ngày giỗ, sinh nhật và kỷ niệm lặp hằng năm trong Kế hoạch.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            if mode == 9 {
                Toggle("Hiện tên việc trên ảnh",isOn:$showTitles)
                Text("Ảnh lưu tối đa 3 lịch sắp tới theo giờ Việt Nam. Xuất lại ảnh khi lịch thay đổi hoặc dùng Phím tắt mỗi ngày. Bật thông báo trong Kế hoạch để nhận lời nhắc đúng giờ.").font(.footnote)
            }
            if [1,2,3,8].contains(mode) {
                SlabPicker("Màu gáy lịch",$binding,[(0,"Ngọc bích"),(1,"Son đỏ"),(2,"Chàm")])
            }
            if mode != 0 {
                control("Rộng",$width,0.65...1.0)
                control("Cao",$height,0.23...0.55)
                control("Nâng lên",Binding(get:{min(bottom,0.72-safeHeight)},set:{bottom = $0}),0.06...min(0.24,0.72-safeHeight))
                if LockPreset.form(mode) == nil || spec.block(selected).ground == nil || family { control([1,2,3,8].contains(mode) ? "Nét tranh" : "Nền tối",$shade,0.4...0.95) }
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
        share = 0
        message = await LockSaver.save(selected,live ? shown : spec,live ? moving : nil) { share = $0 }
        saving = false
    }
}
private struct ScenePicker: View {
    @Binding var art:Int
    var body:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            LazyHStack(spacing:10) {
                ForEach(PaperScene.grounds+PaperScene.ids,id:\.self) { i in
                    Button { art = i } label: {
                        VStack {
                            Color.clear.frame(width:76,height:128).background { PaperScene(id:i) }
                                .clipShape(RoundedRectangle(cornerRadius:13))
                                .overlay(RoundedRectangle(cornerRadius:13).stroke(art == i ? Porcelain.live : Color.clear,lineWidth:3))
                            Text(PaperScene.title(i)).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.65)
                        }.frame(width:76)
                    }.buttonStyle(.plain).accessibilityAddTraits(art == i ? .isSelected : [])
                }
            }.padding(3)
        }.frame(height:160)
    }
}
