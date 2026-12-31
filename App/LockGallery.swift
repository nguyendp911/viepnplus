import SwiftUI

enum LockDesign {
    /// The 3D calendars follow the older layouts, whose numbers are saved on phones.
    static let titles = older + CraftForm.allCases.map {$0 == .bloc ? "Bloc 3D" : $0.title}
    private static let older = ["Chỉ tranh","Lịch tháng","Lịch ngày","Lịch bloc","Con giáp","Đón Tết","Vạn niên","Phong thủy","Âm lịch chi tiết","Lịch hẹn & việc","Vòng trăng","Chữ lớn","Năm trong chấm","Lời hay","Ngày nhớ"]
    static let icons = ["Frame","Tiles","SolarDay","Scroll","Dragon","Tet","Bronze","Compass","FullMoon","Bell","Crescent","Fan","Tiles","Journal","Ancestor"]
    /// Order in the studio, newest first.
    static let order = CraftForm.allCases.map {LockPreset.layout+$0.index} + [12,14,13,10,11,1,8,9,5,4,6,7,3,2,0]
    /// Round and square panels need more height than the flat ones.
    static func tall(_ mode:Int) -> Bool { mode == 10 || LockPreset.form(mode) != nil }
}

extension PosterSpec {
    func backgroundIndex(_ day: Day) -> Int {
        let ids = PaperScene.ids
        if art == 3 { return ids[((day.id % ids.count) + ids.count) % ids.count] }
        return ids.contains(art) || LockPreset.style(art) != nil ? art : 0
    }
    /// How much a night has to darken this picture.
    func brightness(_ day: Day) -> Double {
        photo != nil ? 0.6 : (PaperScene.dark.contains(backgroundIndex(day)) ? 0.3 : 1)
    }
}

struct StudioSetup: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @AppStorage("posterLastExport") private var last = 0.0
    @AppStorage("posterFailed") private var failed = false
    @State private var now = Date()
    @State private var error = false
    @State private var copied = false
    private let name = "ViePN Lịch khóa"
    private var stale: Bool { last == 0 || Day(Date(timeIntervalSince1970:last)).id != Day(now).id }
    private func launch(_ action:String, named:Bool = false) {
        var url = URLComponents(string:"shortcuts://"+action)!
        if named { url.queryItems = [URLQueryItem(name:"name",value:name)] }
        guard let target = url.url else { return }
        openURL(target) { accepted in error = !accepted }
    }
    var body: some View {
        SlabList {
            Section {
                NavigationLink { ShortcutExchange() } label: {
                    Label("Chia sẻ phím tắt và lịch chạy",systemImage:"square.and.arrow.up")
                }
            }
            Section(header:PartTitle("Kiểm tra cập nhật")) {
                Label(failed ? "Lần tạo ảnh gần nhất bị lỗi" : stale ? "Chưa tạo ảnh hôm nay" : "Đã tạo ảnh hôm nay",
                      systemImage:failed || stale ? "exclamationmark.circle" : "checkmark.circle.fill")
                    .foregroundStyle(failed || stale ? Porcelain.red : jadeText)
                if last > 0 {
                    Text("Lần xuất qua Phím tắt • "+Date(timeIntervalSince1970:last).formatted(date:.numeric,time:.shortened))
                }
                Text("Chỉ kiểm tra được bước tạo ảnh. Hãy nhìn màn hình khóa để xác nhận iOS đã đặt đúng hình.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            Section(header:PartTitle("1   Tạo phím tắt một lần")) {
                Text("Tạo phím tắt trống và đặt tên chính xác là “"+name+"”.")
                Button(copied ? "Đã sao chép tên" : "Sao chép tên") {
                    UIPasteboard.general.string = name
                    copied = true
                }
                Text("Thêm “Tạo hình nền Lịch Việt” của ViePN Plus. Tiếp theo, thêm “Đặt ảnh hình nền” và chọn ảnh đầu ra của bước trước.")
                Text("Chạm vào mục hình nền trong tác vụ thứ hai, chọn màn hình khóa ảnh muốn cập nhật, chỉ bật Màn hình khóa và tắt Xem trước nếu có. Lưu lại.")
                Button("Mở trình tạo Phím tắt") { launch("create-shortcut") }
            }
            Section(header:PartTitle("2   Thử trên màn hình khóa")) {
                Text("Lần đầu, chạy khi máy đang mở khóa và cấp quyền nếu iOS yêu cầu. Bước này có thể thay ảnh nền đã chọn.")
                Button("Chạy ngay với ngày hôm nay") { launch("run-shortcut",named:true) }
                Button("Sửa phím tắt hoặc chọn lại màn hình") { launch("open-shortcut",named:true) }
            }
            Section(header:PartTitle("3   Chọn thời điểm tự cập nhật")) {
                Text("Trong Phím tắt → Tự động hóa → +, chọn một hoặc cả hai cách dưới đây. Tạo riêng từng tự động hóa.")
                Label("Hằng ngày • Thời gian trong ngày → 00:01 → Hằng ngày.",systemImage:"moon.stars")
                Label("Khi đóng app • Ứng dụng → Chọn ViePN Plus, Lịch hoặc Lời nhắc → Bị đóng. Bỏ chọn Được mở.",systemImage:"app.badge")
                Text("Chọn Chạy ngay lập tức → Tiếp → “"+name+"”. Nếu chưa thấy tên, chọn tự động hóa trống rồi thêm tác vụ Chạy phím tắt.")
                Button("Mở Phím tắt") { launch("") }
            }
            Section(header:PartTitle("Khắc phục")) {
                Text("Chưa tạo ảnh? Kiểm tra đúng tên, lịch chạy và tác vụ ViePN Plus. Nếu đã xóa phím tắt, tạo lại rồi chọn lại trong Tự động hóa.")
                Text("Có ảnh mà lịch vẫn cũ? Chọn lại hình nền đích trong bước 2. Nếu cần, tạo một màn hình khóa dùng ảnh trước. Kiểm tra chế độ Tập trung có đổi màn hình khóa không.")
            }
        }.navigationTitle("Tự cập nhật").navigationBarTitleDisplayMode(.inline)
        .onChange(of:phase) { _, value in if value == .active { now = Date() } }
        .alert("Không mở được Phím tắt",isPresented:$error) { Button("Đóng") {} } message: { Text("Kiểm tra ứng dụng Phím tắt đã được cài trên iPhone.") }
    }
}

struct PaperScene: View {
    let id: Int
    // 3 is reserved for daily rotation in existing preferences.
    static let designs: [(name:String, asset:String, top:Int, base:Int)] = [
        ("Xuân đỏ","Tet",0x83142a,0xf6984e),
        ("Én về","Swallow",0x18516d,0xf1bc74),
        ("Đêm hội","Lantern",0x261848,0xbb3e46),
        ("Sen ngọc","Decal5",0x06413a,0x81c8b0),
        ("Vườn hồng","Rose",0x742645,0xffc6a4),
        ("Tháng tư","Tulips",0x432569,0xef9aa8),
        ("Trăng vàng","FullMoon",0x101733,0x386495),
        ("Trăng non","Crescent",0x27204d,0x9971ae),
        ("Bờ sông","Boat",0x063258,0x3bb5ba),
        ("Đông Sơn","Bronze",0x402316,0xb88039),
        ("Dáng Việt","AoDai",0x6c1831,0xf39480),
        ("Quạt lụa","Fan",0x213c59,0x87a5ab),
        ("Diều bay","Kite",0x12678c,0x82d9f2),
        ("Trà chiều","Tea",0x47302a,0xc8a16a),
        ("Phố đêm","Fireworks",0x110c39,0x703777)
    ]
    static let originals = [("Mùa vàng","Brocade"),("Bến đêm","Harbor")]
    static let ids = [0,1,2] + Array(4..<(4+designs.count+originals.count))
    /// Pictures of the evening and the night.
    static let dark: Set<Int> = Set([2,6,10,11,12,18,20]).union(grounds.filter {LockPreset.style($0)?.bright == false})
    /// Grounds of the twelve 3D styles.
    static let grounds = CraftStyle.allCases.map {LockPreset.ground+$0.rawValue}
    static func title(_ i:Int) -> String { LockPreset.style(i)?.title ?? plainTitle(i) }
    private static func plainTitle(_ i:Int) -> String { i >= 4+designs.count ? originals[i-4-designs.count].0 : (i < 3 ? places[i] : designs[i-4].name) }
    private func tint(_ hex:Int) -> Color {
        Color(red:Double(hex >> 16)/255, green:Double((hex >> 8) & 255)/255, blue:Double(hex & 255)/255)
    }
    var body:some View {
        if let style = LockPreset.style(id) {
            CraftGround(style:style,across:318)
        } else if id >= 4+Self.designs.count {
            let printID = id-4-Self.designs.count
            if Self.originals.indices.contains(printID) {
                Color.clear.background { Image(Self.originals[printID].1).resizable().scaledToFill() }.clipped().allowsHitTesting(false)
            }
        } else if id < 3 {
            Image(landscapes[id]).resizable().scaledToFill()
        } else {
            let item = Self.designs[id-4]
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                let x = w * [CGFloat(0.28),0.5,0.72][(id-4)%3]
                let y = h * 0.39
                ZStack {
                    LinearGradient(colors:[tint(item.top),tint(item.base)],startPoint:.top,endPoint:.bottomTrailing)
                    Circle().fill(RadialGradient(colors:[.white.opacity(0.34),.clear],center:.center,startRadius:0,endRadius:w*0.5))
                        .frame(width:w,height:w).position(x:x,y:y)
                    ForEach(0..<4,id:\.self) { j in
                        Circle().stroke(.white.opacity(0.20),lineWidth:w*0.0016)
                            .frame(width:w*(0.45+CGFloat(j)*0.11))
                            .position(x:x,y:y)
                    }
                    ForEach(0..<5,id:\.self) { j in
                        Ellipse().fill(tint(item.top).opacity(0.18))
                            .frame(width:w*2,height:h*0.86)
                            .rotationEffect(.degrees(j % 2 == 0 ? 16 : -16))
                            .position(x:j % 2 == 0 ? 0 : w,y:h*(1.03+CGFloat(j)*0.054))
                    }
                    Image(item.asset).resizable().scaledToFit()
                        .frame(width:w*0.39,height:w*0.39)
                        .shadow(color:.black.opacity(0.23),radius:w*0.023,y:w*0.018)
                        .position(x:x,y:y)
                }.frame(width:w,height:h).clipped()
            }
        }
    }
}
