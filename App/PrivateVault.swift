import SwiftUI
import UniformTypeIdentifiers

struct PrivateVault:View {
    @State private var importing=false
    @State private var exporting=false
    @State private var busy=false
    @State private var preview:PrivateArchive?
    @State private var file=VaultFile(bytes:Data())
    @State private var status=""
    var body:some View {
        Form {
            ToolHero("Archive","Giữ lại thiết kế","Lưu các mẫu trong Studio ra tệp, hoặc thêm lại từ tệp.").bareRow()
            Section {
                Button("Tạo bản sao",systemImage:"square.and.arrow.up"){Task{await prepare()}}.buttonStyle(SolidAction()).disabled(busy).bareRow(10)
                Button("Chọn tệp khôi phục",systemImage:"folder"){importing=true}.buttonStyle(SoftAction(wide:true)).disabled(busy).bareRow().padding(.top,8)
                if busy {ProgressView().frame(maxWidth:.infinity)}
                if !status.isEmpty {Notice(status).bareRow().padding(.top,8)}
            } footer:{Text("Tệp có cả ảnh riêng tư và chữ trong thiết kế, chỉ lưu ở nơi bạn tin cậy. Lịch và gia phả dùng tệp riêng.")}
            if let pack=preview {
                Section {
                    ArtRow(art:"Palette",title:"\(pack.studio.count) thiết kế trong tệp",subtitle:"Chỉ thêm thiết kế chưa có trên máy")
                    Button("Thêm vào máy") {Task{await restore(pack)}}.buttonStyle(SolidAction()).disabled(busy).bareRow(10)
                    Button("Hủy"){preview=nil}.disabled(busy)
                } header:{PartTitle("Xem trước")}
            }
        }.paper().navigationTitle("Bản sao riêng tư")
        .fileExporter(isPresented:$exporting,document:file,contentType:.json,defaultFilename:"ViePN-Studio"){r in
            file=VaultFile(bytes:Data())
            switch r {case .success:status="Đã xuất tệp.";case .failure(let e):status=e.localizedDescription}
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]){r in
            Task {
                busy=true;preview=nil;defer{busy=false}
                do{
                    let url=try r.get()
                    preview=try await Task.detached(priority:.userInitiated){try PrivateArchive.read(url)}.value
                    status="Đã kiểm tra tệp."
                }catch{status=error.localizedDescription}
            }
        }
    }
    private func prepare()async {
        busy=true;defer{busy=false};preview=nil
        do{
            let data=try await Task.detached(priority:.userInitiated){try PrivateArchive.collect()}.value
            file=VaultFile(bytes:data);exporting=true
        }catch{status=error.localizedDescription}
    }
    private func restore(_ pack:PrivateArchive)async {
        busy=true;defer{busy=false}
        do{
            status=try await Task.detached(priority:.userInitiated){try pack.addMissing()}.value
            preview=nil
        }catch{status=error.localizedDescription}
    }
}
struct PrivateArchive:Codable {
    var version=1
    var studio:[StudioWork]=[]
    static var root:URL{URL.documentsDirectory}
    static var catalog:URL{root.appendingPathComponent("BoSuuTap-2.json")}
    static func works() throws ->[StudioWork] {
        guard FileManager.default.fileExists(atPath:catalog.path) else{return []}
        let list=try JSONDecoder().decode([StudioWork].self,from:Data(contentsOf:catalog))
        guard Self(studio:list).valid() else{throw CocoaError(.fileReadCorruptFile)}
        return list
    }
    static func collect() throws ->Data {
        var pack=Self()
        pack.studio=try works()
        return try JSONEncoder().encode(pack)
    }
    func valid()->Bool {
        guard version==1,Set(studio.map{$0.id}).count==studio.count else{return false}
        for w in studio {
            guard (0..<(300+PaperScene.originals.count)).contains(w.backdrop),(0...30).contains(w.frame),Day.range.contains(w.day),
                  w.layers.count<=16,Set(w.layers.map{$0.id}).count==w.layers.count else{return false}
            for l in w.layers {
                guard PosterStickers.items.indices.contains(l.art),(0..<50).contains(l.font),
                      (0..<7).contains(l.finish),(0..<5).contains(l.effect),
                      (0...1).contains(l.x),(0...1).contains(l.y),(0.05...1.5).contains(l.size),
                      l.words.count<=128,(l.glyph?.count ?? 0)<=1,abs(l.angle)<1_000_000 else{return false}
            }
        }
        return true
    }
    static func read(_ url:URL)throws->Self {
        let scope=url.startAccessingSecurityScopedResource()
        defer{if scope{url.stopAccessingSecurityScopedResource()}}
        let data=try Data(contentsOf:url,options:.mappedIfSafe)
        let pack=try JSONDecoder().decode(Self.self,from:data)
        guard pack.valid() else{throw CocoaError(.fileReadCorruptFile)}
        return pack
    }
    func addMissing()throws->String {
        let saved=try Self.works()
        let existing=Set(saved.map{$0.id})
        let new=studio.filter{!existing.contains($0.id)}
        if !new.isEmpty {try JSONEncoder().encode(saved+new).write(to:Self.catalog,options:[.atomic,.completeFileProtection])}
        return "Đã thêm \(new.count) thiết kế."
    }
}
private struct VaultFile:FileDocument {
    static var readableContentTypes:[UTType]{[.json]}
    var bytes:Data
    init(bytes:Data){self.bytes=bytes}
    init(configuration:ReadConfiguration)throws{bytes=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:bytes)}
}
