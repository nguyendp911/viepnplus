import SwiftUI

enum LockDesign {
    static let titles = ["Chỉ tranh","Lịch tháng","Lịch ngày","Lịch bloc","Con giáp","Đón Tết","Vạn niên","Phong thủy","Âm lịch chi tiết"]
    static let icons = ["Frame","Tiles","SolarDay","Scroll","Dragon","Tet","Bronze","Compass","FullMoon"]
    static let zodiac = ["Rat","Buffalo","Tiger","Cat","Dragon","Snake","Horse","Goat","Monkey","Rooster","Dog","Pig"]
}

extension PosterSpec {
    func backgroundIndex(_ day: Day) -> Int {
        art == 3 ? ((day.id % 3) + 3) % 3 : art
    }
}

struct FolkPanel: View {
    let x: Day
    let mode: Int
    let w, h: CGFloat
    private var u: CGFloat { min(w,h) }
    private var gold: Color { Color(red:1, green:0.87, blue:0.58) }
    private var hours: String { x.hours.map { animals[$0] }.joined(separator:"  ·  ") }
    private var icon: String { mode == 4 ? LockDesign.zodiac[x.branch] : LockDesign.icons[mode] }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text(weekdays[x.week].uppercased()).tracking(1)
                Spacer()
                Text(mode == 3 ? "THÁNG \(x.m)  /  "+String(x.y) : x.label)
            }.font(.system(size:u*0.054,weight:.bold)).foregroundStyle(gold)
            Rectangle().fill(gold.opacity(0.5)).frame(height:1).padding(.vertical,h*0.035)
            if mode == 3 {
                HStack(spacing:0) {
                    Text(String(x.d)).font(titleFace(u*0.42)).foregroundStyle(vermilion)
                        .frame(width:w*0.42,height:h*0.51)
                        .background(Color(red:1,green:0.96,blue:0.86),in:RoundedRectangle(cornerRadius:u*0.05))
                    Spacer()
                    VStack(spacing:u*0.025) {
                        Text("ÂM LỊCH").font(.system(size:u*0.05,weight:.bold)).tracking(2)
                        Text(x.lunar).font(titleFace(u*0.13)).foregroundStyle(gold)
                        Text(x.name).font(titleFace(u*0.083))
                    }.frame(width:w*0.43)
                }
            } else {
                HStack(spacing:w*0.04) {
                    Image(icon).resizable().scaledToFit().frame(width:u*0.38,height:u*0.38)
                        .clipShape(Circle()).shadow(color:.black.opacity(0.24),radius:6,y:4)
                    VStack(alignment:.leading,spacing:u*0.018) {
                        switch mode {
                        case 4:
                            Text("CON GIÁP TRONG NGÀY").font(.system(size:u*0.044,weight:.bold))
                            Text(x.name).font(titleFace(u*0.131)).foregroundStyle(gold)
                            Text("Âm lịch  ·  "+x.lunar)
                        case 5:
                            let next = Day(x.id+x.tet)
                            Text("TẾT "+next.yearName.uppercased()).bold()
                            Text(x.tet == 0 ? "Mùng Một" : "\(x.tet) ngày").font(titleFace(u*0.126)).foregroundStyle(gold)
                            Text(x.tet == 0 ? "Chúc mừng năm mới" : "Mùng Một  ·  "+next.label)
                        case 6:
                            Text("ÂM LỊCH  ·  "+x.yearName.uppercased()).bold()
                            Text(x.lunar).font(titleFace(u*0.14)).foregroundStyle(gold)
                            Text("Tháng "+x.monthName)
                        default:
                            Text("NGÀY "+x.name.uppercased()).bold()
                            Text(x.lucky ? "Hoàng đạo" : "Hắc đạo").font(titleFace(u*0.10)).foregroundStyle(gold)
                            Text("Tiết "+x.term)
                        }
                    }.font(.system(size:u*0.058,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:h*0.51)
            }
            Rectangle().fill(gold.opacity(0.5)).frame(height:1).padding(.vertical,h*0.035)
            if mode == 7 {
                Text("Giờ tốt  ·  "+hours).font(.system(size:u*0.058,weight:.semibold))
            } else {
                Text(x.holiday.isEmpty ? (mode == 6 ? "Ngày "+x.name : "Năm "+x.yearName)+"   •   "+x.term : x.holiday)
                    .font(titleFace(u*0.067))
            }
        }.frame(width:w*0.88)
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
        List {
            Section {
                NavigationLink { ShortcutExchange() } label: {
                    Label("Chia sẻ phím tắt và lịch chạy",systemImage:"square.and.arrow.up")
                }
            }
            Section("Kiểm tra cập nhật") {
                Label(failed ? "Lần tạo ảnh gần nhất bị lỗi" : stale ? "Chưa tạo ảnh hôm nay" : "Đã tạo ảnh hôm nay",
                      systemImage:failed || stale ? "exclamationmark.circle" : "checkmark.circle.fill")
                    .foregroundStyle(failed || stale ? vermilion : pine)
                if last > 0 {
                    Text("Lần xuất qua Phím tắt • "+Date(timeIntervalSince1970:last).formatted(date:.numeric,time:.shortened))
                }
                Text("Chỉ kiểm tra được bước tạo ảnh. Hãy nhìn màn hình khóa để xác nhận iOS đã đặt đúng hình.").font(.footnote).foregroundStyle(.secondary)
            }
            Section("1   Tạo phím tắt một lần") {
                Text("Tạo phím tắt trống và đặt tên chính xác là “"+name+"”.")
                Button(copied ? "Đã sao chép tên" : "Sao chép tên") {
                    UIPasteboard.general.string = name
                    copied = true
                }
                Text("Thêm “Tạo hình nền Lịch Việt” của ViePN Plus. Tiếp theo, thêm “Đặt ảnh hình nền” và chọn ảnh đầu ra của bước trước.")
                Text("Chạm vào mục hình nền trong tác vụ thứ hai, chọn màn hình khóa ảnh muốn cập nhật, chỉ bật Màn hình khóa và tắt Xem trước nếu có. Lưu lại.")
                Button("Mở trình tạo Phím tắt") { launch("create-shortcut") }
            }
            Section("2   Thử trên màn hình khóa") {
                Text("Lần đầu, chạy khi máy đang mở khóa và cấp quyền nếu iOS yêu cầu. Bước này có thể thay ảnh nền đã chọn.")
                Button("Chạy ngay với ngày hôm nay") { launch("run-shortcut",named:true) }
                Button("Sửa phím tắt hoặc chọn lại màn hình") { launch("open-shortcut",named:true) }
            }
            Section("3   Chọn thời điểm tự cập nhật") {
                Text("Trong Phím tắt → Tự động hóa → +, chọn một hoặc cả hai cách dưới đây. Tạo riêng từng tự động hóa.")
                Label("Hằng ngày • Thời gian trong ngày → 00:01 → Hằng ngày.",systemImage:"moon.stars")
                Label("Khi đóng app • Ứng dụng → Chọn ViePN Plus, Lịch hoặc Lời nhắc → Bị đóng. Bỏ chọn Được mở.",systemImage:"app.badge")
                Text("Chọn Chạy ngay lập tức → Tiếp → “"+name+"”. Nếu chưa thấy tên, chọn tự động hóa trống rồi thêm tác vụ Chạy phím tắt.")
                Button("Mở Phím tắt") { launch("") }
            }
            Section("Khắc phục") {
                Text("Chưa tạo ảnh? Kiểm tra đúng tên, lịch chạy và tác vụ ViePN Plus. Nếu đã xóa phím tắt, tạo lại rồi chọn lại trong Tự động hóa.")
                Text("Có ảnh mà lịch vẫn cũ? Chọn lại hình nền đích trong bước 2. Nếu cần, tạo một màn hình khóa dùng ảnh trước. Kiểm tra chế độ Tập trung có đổi màn hình khóa không.")
            }
        }.navigationTitle("Tự cập nhật").navigationBarTitleDisplayMode(.inline)
        .onChange(of:phase) { _, value in if value == .active { now = Date() } }
        .alert("Không mở được Phím tắt",isPresented:$error) { Button("Đóng") {} } message: { Text("Kiểm tra ứng dụng Phím tắt đã được cài trên iPhone.") }
    }
}
