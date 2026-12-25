import SwiftUI
import Photos
import AppIntents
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
    static var current:Self {
        let d = UserDefaults.standard
        func number(_ key:String,_ fallback:Double)->Double { d.object(forKey:key) as? Double ?? fallback }
        var saved:[Reminder] = []
        if d.integer(forKey:"posterMode") == 9,
           let data = try? Data(contentsOf:URL.documentsDirectory.appendingPathComponent("ViePN.json")) {
            saved = (try? JSONDecoder().decode([Reminder].self,from:data)) ?? []
        }
        return Self(art:d.integer(forKey:"posterArt"),mode:d.object(forKey:"posterMode") as? Int ?? 1,binding:d.integer(forKey:"lunarBinding"),
                    width:number("posterWidth",0.9),height:number("posterHeight",0.32),
                    bottom:number("posterBottom",0.15),shade:number("posterShade",0.68),sticker:d.integer(forKey:"posterSticker"),
                    decalX:number("decalX",0.76),decalY:number("decalY",0.36),decalSize:number("decalSize",0.23),agenda:saved,hideTitles:!d.bool(forKey:"posterShowTitles"))
    }
}
struct Poster:View {
    let x:Day
    let spec:PosterSpec
    let size:CGSize
    var ink:Color { Color(red:0.02,green:0.10,blue:0.125) }
    var body:some View {
        ZStack(alignment:.bottom) {
            PaperScene(id:spec.backgroundIndex(x))
                .frame(width:size.width,height:size.height).clipped()
            if spec.mode != 0 {
                let w = size.width*spec.width
                let h = size.height*spec.height
                if [1,2,3,8].contains(spec.mode) {
                    LunarPaper(x:x,w:w,h:h,theme:spec.binding,shade:spec.shade,mode:spec.mode)
                        .padding(.bottom,size.height*min(spec.bottom,0.72-spec.height))
                } else {
                VStack(spacing:h*0.035) {
                    if spec.mode == 9 {
                        PaperAgenda(day:x,events:spec.agenda,hidden:spec.hideTitles,w:w,h:h)
                    } else {
                        FolkPanel(x:x,mode:spec.mode,w:w,h:h)
                    }
                }.frame(width:w,height:h)
                .background((spec.mode == 5 ? Color(red:0.38,green:0.045,blue:0.025) : ink).opacity(spec.shade),in:RoundedRectangle(cornerRadius:w*0.08))
                .overlay(RoundedRectangle(cornerRadius:w*0.08).stroke(wheat.opacity(0.53),lineWidth:0.8))
                .padding(.bottom,size.height*min(spec.bottom,0.72-spec.height))
                .foregroundStyle(.white).minimumScaleFactor(0.6).lineLimit(1)
                }
            }
        }.frame(width:size.width,height:size.height).overlay {
            if PosterStickers.valid(spec.sticker) {
                let side = size.width*spec.decalSize
                Image(PosterStickers.items[spec.sticker].asset).resizable().scaledToFit().frame(width:side,height:side)
                    .shadow(color:.black.opacity(0.26),radius:5,y:3)
                    .position(x:side/2+(size.width-side)*spec.decalX,y:side/2+(size.height-side)*spec.decalY)
            }
        }.overlay { WordMark(style:spec.lettering,size:size) }.clipped()
    }

}
@MainActor func renderPoster(_ day:Day,spec:PosterSpec)->UIImage? {
    let screen = UIScreen.main.bounds
    let size = CGSize(width:430,height:430*max(screen.height,screen.width)/min(screen.height,screen.width))
    let renderer = ImageRenderer(content:Poster(x:day,spec:spec,size:size).environment(\.locale,Locale(identifier:"vi_VN")))
    renderer.scale = 3
    renderer.isOpaque = true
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
    @State private var section = 0
    @AppStorage("posterShowTitles") private var showTitles = false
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
    var spec:PosterSpec { PosterSpec(art:art,mode:LockDesign.titles.indices.contains(mode) ? mode : 1,binding:binding,width:min(1,max(0.65,width)),height:safeHeight,bottom:min(0.24,max(0.06,bottom)),shade:min(0.95,max(0.4,shade)),lettering:typeBinding.wrappedValue,sticker:sticker,decalX:decalX,decalY:decalY,decalSize:decalSize,agenda:mode == 9 ? events : [],hideTitles:!showTitles) }
    private var safeHeight:Double { min(0.55,max(0.23,height)) }
    var preview:some View {
        let bounds = UIScreen.main.bounds
        let h = 430*max(bounds.height,bounds.width)/min(bounds.height,bounds.width)
        let scale = min(0.53,bounds.height*(typing ? 0.19 : 0.36)/h)
        return ZStack(alignment:.top) {
            Poster(x:selected,spec:spec,size:CGSize(width:430,height:h))
            if showTime {
                VStack(spacing:4) {
                    Text(weekdays[selected.week]+", "+selected.label).font(.system(size:22,weight:.semibold))
                    Text("09:41").font(.system(size:100,weight:.semibold,design:.rounded))
                }.foregroundStyle(spec.backgroundIndex(selected) >= 2 ? Color.white : pine).padding(.top,78)
            }
        }.frame(width:430,height:h).clipShape(RoundedRectangle(cornerRadius:53))
        .scaleEffect(scale).frame(width:430*scale,height:h*scale)
        .shadow(color:.black.opacity(0.18),radius:12,y:6)
    }
    var body:some View {
        VStack(spacing:10) {
            preview
            if !typing { ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:10) {
                    ForEach([1,9,8,3,4,5,6,7,2,0],id:\.self) { i in
                        Button {
                            mode = i
                            if i == 9 { section = 3 }
                        } label: {
                            VStack(spacing:4) {
                                Image(LockDesign.icons[i]).resizable().scaledToFit().frame(width:40,height:40).shadow(color:.black.opacity(0.18),radius:2,y:1)
                                Text(LockDesign.titles[i]).font(.caption.bold()).lineLimit(1)
                            }.padding(8).frame(minWidth:79)
                            .background(mode == i ? pine : Color.white.opacity(0.75),in:RoundedRectangle(cornerRadius:16))
                            .foregroundStyle(mode == i ? Color.white : pine)
                        }.buttonStyle(.plain).accessibilityAddTraits(mode == i ? .isSelected : [])
                    }
                }.padding(.horizontal)
            }.frame(height:84) }
            Picker("Kho trang trí",selection:$section) {
                Text("Hình nền").tag(0)
                Text("Chữ").tag(1)
                Text("Sticker").tag(2)
                Text("Bố cục").tag(3)
            }.pickerStyle(.segmented).padding(.horizontal)
            ScrollView {
                VStack(spacing:13) {
                    switch section {
                    case 0:
                        NavigationLink {LayerStudio()} label:{Label("Studio nhiều lớp · 120 mẫu",systemImage:"square.3.layers.3d")}.buttonStyle(.borderedProminent)
                        ScenePicker(art:$art)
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
                Label(saving ? "Đang lưu…" : "Lưu hình nền vào Ảnh",systemImage:"square.and.arrow.down")
                    .frame(maxWidth:.infinity).padding(.vertical,6)
            }.buttonStyle(.borderedProminent).disabled(saving).padding(.horizontal)
        }.scrollDismissesKeyboard(.interactively).padding(.vertical,6).paper().navigationTitle("Màn hình khóa").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) {
                NavigationLink { StudioSetup() } label: { Label("Tự cập nhật",systemImage:"arrow.triangle.2.circlepath").labelStyle(.titleOnly) }
            }
        }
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
                for i in 0..<11 {
                    autoreleasepool {
                    var preset = initial
                    preset.art = i % 3
                    preset.mode = [1,3,5,4,6,7,2,0,8,8,8][i]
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
            Toggle("Xem thử đồng hồ iOS",isOn:$showTime)
            Text("Đồng hồ chỉ để xem thử. Hình đã lưu là ảnh tĩnh. Trong Ảnh, chọn Chia sẻ → Dùng làm hình nền.").font(.footnote)
            DisclosureGroup("Thêm hai widget cạnh nhau") {
                Text("Nhấn giữ màn hình khóa → Tùy chỉnh → chạm vùng tiện ích dưới đồng hồ. Tìm ViePN Plus, chọn hai ô chữ nhật Lịch Việt và Tiết khí & ngày lễ. Cần bản IPA giữ widget.").font(.footnote)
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

private struct PaperAgenda:View {
    let day:Day
    let events:[Reminder]
    let hidden:Bool
    let w,h:CGFloat
    private var rows:[(time:Date,item:Reminder)] {
        let now = day.id == Day.today.id ? Date() : day.date
        var list:[(time:Date,item:Reminder)] = []
        for event in events {
            var start = day.id
            for _ in 0..<4 {
                guard Day.range.contains(start), let id = event.nextOpen(Day(start)), Day.range.contains(id) else { break }
                let time = Day(id).date.addingTimeInterval(Double(event.hour*3600+event.minute*60))
                if time >= now { list.append((time,event)) }
                if event.mode == 0 { break }
                start = id+1
            }
        }
        return Array(list.sorted { $0.time < $1.time }.prefix(3))
    }
    var body:some View {
        let items = rows
        VStack(alignment:.leading,spacing:h*0.053) {
            Label("Sắp tới · "+day.label,systemImage:"calendar").font(.system(size:min(w*0.06,h*0.14),weight:.bold)).foregroundStyle(wheat)
            if items.isEmpty { Text("Chưa có lịch sắp tới") }
            ForEach(items.indices,id:\.self) { i in
                let entry = items[i]
                let date = Day(entry.time)
                let task = entry.item.category == 7
                HStack {
                    Text(String(format:"%02d/%02d  %02d:%02d",date.d,date.m,entry.item.hour,entry.item.minute)).monospacedDigit()
                    Image(systemName:task ? "checkmark.circle" : "calendar")
                    Text(hidden ? (task ? "Nhắc việc" : "Sự kiện") : entry.item.title).lineLimit(1)
                }.font(.system(size:min(w*0.045,h*0.105),weight:.medium))
            }
        }.padding(.horizontal,w*0.06).frame(maxWidth:.infinity,alignment:.leading)
    }
}
