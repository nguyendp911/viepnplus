import Foundation

/// Designs that were saved in the layered studio, carried along by the full backup.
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
    func addMissing()throws->String {
        let saved=try Self.works()
        let existing=Set(saved.map{$0.id})
        let new=studio.filter{!existing.contains($0.id)}
        if !new.isEmpty {try JSONEncoder().encode(saved+new).write(to:Self.catalog,options:[.atomic,.completeFileProtection])}
        return "Đã thêm \(new.count) thiết kế."
    }
}
