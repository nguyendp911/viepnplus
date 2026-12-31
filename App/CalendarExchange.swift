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
        SlabList {
            ToolHero("Swap","Ghép lịch hai máy","Xuất ra iCloud Drive, mở trên máy kia rồi chọn thay đổi cần gộp.").bareRow()
            Section {
                Button("Xuất \(b.events.count) lịch trên máy",systemImage:"square.and.arrow.up") {
                    do {document=CalendarFile(bytes:try JSONEncoder().encode(b.events));exporting=true}
                    catch {message=error.localizedDescription}
                }.buttonStyle(SolidAction()).bareRow(10)
                Button("Đối chiếu với tệp khác",systemImage:"doc.text.magnifyingglass"){importing=true}.buttonStyle(SoftAction(wide:true)).bareRow().padding(.top,8)
                if !message.isEmpty {Notice(message).bareRow().padding(.top,8)}
            } footer:{Text("Gộp xong, xuất lại để cập nhật máy đầu. App không tự xóa lịch ở máy kia. Tệp gồm cả ghi chú, ảnh và tên người thân, không gồm nhật ký, gia phả hoặc mẫu Studio.")}
            if !differences.isEmpty {
                Section {
                    ForEach(differences){ incoming in
                        Toggle(isOn:Binding(get:{take.contains(incoming.id)},set:{on in
                            if on {take.insert(incoming.id)} else {take.remove(incoming.id)}
                        })) {
                            VStack(alignment:.leading,spacing:6) {
                                HStack {
                                    Text(incoming.title).font(.headline)
                                    if local[incoming.id]==nil {Chip("Mới")} else {Chip("Khác nhau",tone:.orange)}
                                }
                                Text("Tệp · "+summary(incoming))
                                if let existing=local[incoming.id] {
                                    Text("Máy · "+summary(existing)).foregroundStyle(Porcelain.quiet)
                                    Text("Chọn để thay toàn bộ mục này, gồm ghi chú, ảnh, lịch lặp và tiến độ.").foregroundStyle(.orange)
                                }
                            }.font(.footnote)
                        }
                    }
                    Button("Gộp vào lịch máy") {
                        let incoming=other.filter{take.contains($0.id)}
                        let merged=b.events.filter{!take.contains($0.id)}+incoming
                        b.save(merged)
                        if b.events==merged {message="Đã gộp \(incoming.count) mục.";other=[];take=[]}
                    }.buttonStyle(SolidAction()).disabled(take.isEmpty).bareRow(10)
                } header:{PartTitle("Đã chọn \(take.count)/\(differences.count) mục")}
            }
        }.paper().navigationTitle("Đối chiếu lịch")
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
