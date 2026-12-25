import SwiftUI
import UniformTypeIdentifiers

struct CalendarExchange:View {
    @EnvironmentObject var b:Book
    @State private var importing=false
    @State private var exporting=false
    @State private var other:[Reminder]=[]
    @State private var take:Set<UUID>=[]
    @State private var message=""
    @State private var document=CalendarFile(bytes:Data())
    private var local:[UUID:Reminder] {Dictionary(uniqueKeysWithValues:b.events.map{($0.id,$0)})}
    private var differences:[Reminder] {
        let old=local
        return other.filter{old[$0.id] != $0}
    }
    var body:some View {
        List {
            Section("Đồng bộ qua Tệp") {
                Text("Xuất lịch ra iCloud Drive. Trên máy thứ hai, mở tệp, chọn những thay đổi cần gộp rồi xuất lại để cập nhật máy đầu. Không tự xóa lịch ở máy kia.")
                Text("Tệp gồm cả ghi chú, ảnh và tên người thân. Chọn thư mục riêng. Không gồm nhật ký, gia phả hoặc mẫu Studio.").font(.footnote)
                Button("Xuất \(b.events.count) lịch trên máy") {
                    do {document=CalendarFile(bytes:try JSONEncoder().encode(b.events));exporting=true}
                    catch {message=error.localizedDescription}
                }
                Button("Đối chiếu với tệp khác"){importing=true}
                Text(message).font(.footnote)
            }
            if !differences.isEmpty {
                Section("Chọn bản trong tệp · \(take.count) mục") {
                    ForEach(differences){ incoming in
                        Toggle(isOn:Binding(get:{take.contains(incoming.id)},set:{on in
                            if on {take.insert(incoming.id)} else {take.remove(incoming.id)}
                        })) {
                            VStack(alignment:.leading,spacing:5) {
                                Text(incoming.title).font(.headline)
                                Text("Tệp · "+summary(incoming))
                                if let existing=local[incoming.id] {
                                    Text("Máy · "+summary(existing))
                                    Text("Chọn để thay toàn bộ mục này, gồm ghi chú, ảnh, lịch lặp và tiến độ.").foregroundStyle(.orange)
                                } else {Text("Sự kiện mới")}
                            }.font(.footnote)
                        }
                    }
                    Button("Gộp vào lịch máy") {
                        let incoming=other.filter{take.contains($0.id)}
                        let merged=b.events.filter{!take.contains($0.id)}+incoming
                        b.save(merged)
                        if b.events==merged {message="Đã gộp \(incoming.count) mục.";other=[];take=[]}
                    }.disabled(take.isEmpty)
                }
            }
        }.navigationTitle("Đối chiếu lịch")
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]){result in
            do {
                let url=try result.get()
                let access=url.startAccessingSecurityScopedResource()
                defer{if access {url.stopAccessingSecurityScopedResource()}}
                let decoded=try b.decode(Data(contentsOf:url))
                let before=local
                other=decoded
                take=Set(decoded.filter{before[$0.id]==nil}.map{$0.id})
                message="\(decoded.filter{before[$0.id] != $0}.count) mục khác. Mục trùng mã cần chọn thủ công."
            }catch{message=error.localizedDescription}
        }
        .fileExporter(isPresented:$exporting,document:document,contentType:.json,defaultFilename:"ViePN-Lich"){r in
            switch r {case .success:message="Đã xuất bản lịch.";case .failure(let e):message=e.localizedDescription}
        }
    }
    func summary(_ entry:Reminder)->String {
        Day(entry.start).label+" · "+planTime(entry.clock)+" · "+Reminder.modes[entry.mode]+" · \(entry.completed?.count ?? 0) lần xong"
    }
}
private struct CalendarFile:FileDocument {
    static var readableContentTypes:[UTType]{[.json]}
    var bytes:Data
    init(bytes:Data){self.bytes=bytes}
    init(configuration:ReadConfiguration)throws{bytes=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:bytes)}
}
