import SwiftUI
import UniformTypeIdentifiers
import ImageIO

enum KinStorage {
    static let url=URL.applicationSupportDirectory.appendingPathComponent("GiaPha-v2.json")
    static let limit=96*1024*1024
    static func read(_ file:URL)throws->Data {
        let size=try file.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size<=limit else{throw KinProblem("Tệp gia phả vượt 96 MB.")}
        return try Data(contentsOf:file,options:.mappedIfSafe)
    }
    static func load()throws->KinGraph {
        let data:Data
        if FileManager.default.fileExists(atPath:url.path) {data=try read(url)}
        else {data=UserDefaults.standard.data(forKey:"kinData") ?? Data()}
        if data.isEmpty && !FileManager.default.fileExists(atPath:url.path) {return .empty}
        return try KinGraph(JSONDecoder().decode([Kin].self,from:data))
    }
    static func portrait(_ data:Data)throws->Data {
        let opts:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:480]
        guard let source=CGImageSourceCreateWithData(data as CFData,nil),
              let frame=CGImageSourceCreateThumbnailAtIndex(source,0,opts as CFDictionary),
              let photo=UIImage(cgImage:frame).jpegData(compressionQuality:0.82),photo.count<=256*1024
        else{throw KinProblem("Không đọc được ảnh. Hãy chọn chân dung khác.")}
        return photo
    }
    static func imported(_ file:URL,into graph:KinGraph)throws->KinGraph {
        let access=file.startAccessingSecurityScopedResource()
        defer{if access{file.stopAccessingSecurityScopedResource()}}
        var incoming=try JSONDecoder().decode([Kin].self,from:read(file))
        guard incoming.count<=1500 else{throw KinProblem("Tệp có quá nhiều thành viên.")}
        for i in incoming.indices {
            if let photo=incoming[i].portrait {incoming[i].portrait=try portrait(photo)}
        }
        return try graph.merging(incoming)
    }
    static func write(_ graph:KinGraph)throws {
        let data=try JSONEncoder().encode(graph.people)
        guard data.count<=limit else{throw KinProblem("Gia phả vượt 96 MB. Hãy giảm số ảnh chân dung.")}
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        try data.write(to:url,options:[.atomic,.completeFileProtection])
    }
}
@MainActor final class KinStore:ObservableObject {
    @Published private(set) var graph=KinGraph.empty
    @Published var focus:UUID?
    @Published private(set) var loaded=false
    @Published var busy=false
    @Published var problem=""
    var active:Kin? {focus.flatMap{graph.byID[$0]} ?? graph.people.first}
    private let key="kinFocus.v2"
    #if targetEnvironment(simulator)
    var demo=false
    #endif
    private var watcher:NSObjectProtocol?
    init() {
        // The family changed the tree while a page shows it.
        watcher=NotificationCenter.default.addObserver(forName:.familyArrived,object:"gp",queue:.main){[weak self] _ in
            Task {@MainActor in
                guard let self=self,self.loaded else{return}
                await self.load()
            }
        }
    }
    deinit {if let w=watcher {NotificationCenter.default.removeObserver(w)}}
    func select(_ id:UUID) {
        focus=id
        #if targetEnvironment(simulator)
        if demo {return}
        #endif
        UserDefaults.standard.set(id.uuidString,forKey:key)
    }
    func load() async {
        guard !busy else{return}
        #if targetEnvironment(simulator)
        if demo {return}
        #endif
        busy=true
        defer{busy=false}
        do {
            graph=try await Task.detached(priority:.userInitiated){try KinStorage.load()}.value
            focus=UserDefaults.standard.string(forKey:key).flatMap{UUID(uuidString:$0)}
            loaded=true
        } catch {loaded=false;problem="Không đọc được gia phả. Bản gốc vẫn được giữ. "+error.localizedDescription}
    }
    func save(_ rows:[Kin],show id:UUID?) async throws {
        guard loaded,!busy else{throw KinProblem("Gia phả chưa sẵn sàng. Vui lòng thử lại.")}
        busy=true
        defer{busy=false}
        var persist=true
        #if targetEnvironment(simulator)
        persist = !demo
        #endif
        let writeToDisk=persist
        let updated=try await Task.detached(priority:.userInitiated){
            let checked=try KinGraph(rows)
            if writeToDisk {try KinStorage.write(checked)}
            return checked
        }.value
        graph=updated
        if persist {AtelierSync.family(updated);FamilyGroup.shared.nudge()}
        if let id=id,updated.byID[id] != nil {select(id)}
        else if let first=updated.people.first {select(first.id)}
        else {focus=nil}
    }
    #if targetEnvironment(simulator)
    func preview() {
        demo=true
        func person(_ name:String,_ year:Int,_ sex:KinSex,_ art:Int?=nil)->Kin {
            Kin(name:name,birthday:Day(vn.date(from:DateComponents(year:year,month:5,day:18))!).id,sex:sex,emblem:art)
        }
        var dad=person("Trần Văn Sơn",1962,.male)
        var mom=person("Nguyễn Thu Hà",1965,.female)
        var main=person("Trần Minh An",1992,.male,8)
        var partner=person("Lê Ngọc Lan",1993,.female,9)
        var sister=person("Trần Minh Anh",1996,.female)
        var boy=person("Trần Gia Bảo",2018,.male,10)
        var girl=person("Trần Hạ Vy",2023,.female,3)
        dad.spouse=mom.id;mom.spouse=dad.id
        main.parents=[KinParent(id:dad.id,role:.father),KinParent(id:mom.id,role:.mother)]
        sister.parents=main.parents
        main.origin="Hội An";main.spouse=partner.id;partner.spouse=main.id
        boy.parents=[KinParent(id:main.id,role:.father),KinParent(id:partner.id,role:.mother)]
        girl.parents=boy.parents
        graph=try! KinGraph([main,dad,mom,partner,sister,boy,girl])
        focus=main.id
        loaded=true
    }
    #endif
}
struct KinFile:FileDocument {
    static var readableContentTypes:[UTType]{[.json]}
    var bytes:Data
    init(bytes:Data){self.bytes=bytes}
    init(configuration:ReadConfiguration)throws{bytes=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:bytes)}
}
