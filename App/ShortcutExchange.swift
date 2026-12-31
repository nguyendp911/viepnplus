import SwiftUI
import UniformTypeIdentifiers

struct ShortcutExchange: View {
    private static let viepn=URL(string:"https://www.icloud.com/shortcuts/b7b29564d66c4c2fbf6bbd73abb1fa46")!
    @AppStorage("sharedShortcutLink") private var link = ""
    @State private var picker = false
    @State private var file:URL?
    @State private var error = ""
    @State private var daily = true
    @State private var closed = false
    @State private var apps = "ViePN Plus"
    @State private var time = Calendar.current.date(bySettingHour:0,minute:1,second:0,of:Date()) ?? Date()
    var url:URL? {
        let address = link.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let u = URL(string:address),u.scheme == "https",
              ["www.icloud.com","icloud.com"].contains(u.host?.lowercased() ?? ""),
              u.user == nil,u.password == nil,u.port == nil,u.pathComponents.count == 3,
              u.pathComponents[1] == "shortcuts",u.lastPathComponent.range(of:"^[0-9a-fA-F]{32}$",options:.regularExpression) != nil
        else { return nil }
        return URL(string:"https://www.icloud.com/shortcuts/"+u.lastPathComponent)
    }
    var recipe:String {
        let target=url ?? Self.viepn
        var lines = [target==Self.viepn ? "ViePN Lịch khóa":"Phím tắt cá nhân",target.absoluteString]
        lines.append("Kiểm tra các tác vụ trước khi nhập. Chọn lại màn hình khóa ảnh trên iPhone của bạn và chạy thử.")
        lines.append("Mở Phím tắt → Tự động hóa → +. Tạo riêng từng lịch sau, chọn Chạy ngay lập tức và chọn phím tắt vừa thêm.")
        if daily { lines.append("• Hằng ngày lúc "+time.formatted(date:.omitted,time:.shortened)+" theo giờ máy.") }
        if closed { lines.append("• Ứng dụng → "+apps+" → Bị đóng.") }
        return lines.joined(separator:"\n")
    }
    var body:some View {
        SlabForm {
            ToolHero("Watch","Chia sẻ phím tắt","Gửi phím tắt màn hình khóa cùng cách hẹn giờ chạy.").bareRow()
            Section(header:PartTitle("ViePN Lịch khóa")) {
                Link(destination:Self.viepn) {
                    Label("Mở phím tắt trên iCloud",systemImage:"icloud.and.arrow.down")
                }.accessibilityIdentifier("shortcut.icloud")
                ShareLink(item:Self.viepn) {
                    Label("Chia sẻ ViePN Lịch khóa",systemImage:"square.and.arrow.up")
                }.accessibilityIdentifier("shortcut.share")
                Text("Kiểm tra các tác vụ trước khi thêm. Chọn màn hình khóa muốn cập nhật rồi chạy thử.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            Section(header:PartTitle("Liên kết cá nhân (tùy chọn)")) {
                Link("Mở ViePN Lịch khóa trong Phím tắt",destination:URL(string:"shortcuts://open-shortcut?name=ViePN%20L%E1%BB%8Bch%20kh%C3%B3a")!)
                Text("Dán liên kết khác nếu muốn gửi phím tắt riêng kèm lịch chạy.").font(.footnote)
                TextField("Liên kết phím tắt",text:$link,prompt:Text(verbatim:"icloud.com/shortcuts/…")).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                if let url {
                    ShareLink(item:url) { Label("Chia sẻ liên kết cá nhân",systemImage:"square.and.arrow.up") }
                    Button("Quên liên kết trên máy",role:.destructive) { link = "" }
                } else if !link.isEmpty { Text("Hãy dán liên kết chia sẻ iCloud của Phím tắt.").foregroundStyle(.red) }
            }
            Section(header:PartTitle("Tệp đã xuất từ Phím tắt")) {
                Button("Chọn tệp .shortcut trong Tệp") { picker = true }
                if let file {
                    ShareLink(item:file) { Label("Chia sẻ "+file.lastPathComponent,systemImage:"square.and.arrow.up") }
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }
            Section(header:PartTitle("Gửi cách thiết lập tự động hóa")) {
                Text("Chọn lại các điều kiện giống trên máy bạn. App không đọc tự động hóa riêng của iOS. Người nhận cần tạo lịch chạy trên máy của họ.").font(.footnote)
                Toggle("Hằng ngày",isOn:$daily)
                if daily { DatePicker("Giờ chạy",selection:$time,displayedComponents:.hourAndMinute).environment(\.timeZone,.current) }
                Toggle("Khi đóng ứng dụng",isOn:$closed)
                if closed { TextField("Tên ứng dụng",text:$apps) }
                Text(recipe).font(.footnote).foregroundStyle(Porcelain.quiet)
                ShareLink(item:recipe) { Label("Gửi liên kết kèm lịch chạy",systemImage:"paperplane") }
                    .disabled((!link.isEmpty && url==nil) || (!daily && !closed) || (closed && apps.trimmingCharacters(in:.whitespaces).isEmpty))
            }
        }.paper().navigationTitle("Chia sẻ phím tắt").navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented:$picker,allowedContentTypes:[UTType(filenameExtension:"shortcut") ?? .data]) { result in
            do {
                let source = try result.get()
                guard source.pathExtension.lowercased() == "shortcut" else { error = "Chọn tệp .shortcut"; return }
                let access = source.startAccessingSecurityScopedResource()
                defer { if access { source.stopAccessingSecurityScopedResource() } }
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                let target = folder.appendingPathComponent(source.lastPathComponent)
                try FileManager.default.copyItem(at:source,to:target)
                clear()
                file = target
                error = ""
            } catch let problem { error = problem.localizedDescription }
        }
        .onDisappear { clear() }
    }
    private func clear() {
        if let file { try? FileManager.default.removeItem(at:file) }
        file = nil
    }
}