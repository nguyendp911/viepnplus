#if targetEnvironment(simulator)
import SwiftUI

@MainActor func checkVersionTwo() {
    let dir=URL.documentsDirectory
    let presets=(0..<120).map(StudioWork.preset)
    precondition(Set(presets.map{$0.backdrop}).count==120)
    precondition(Wordshelf.start.count*Wordshelf.end.count == 1000)
    precondition(PosterStickers.items.count == 85)
    for item in PosterStickers.items.dropFirst() {precondition(UIImage(named:item.asset) != nil)}
    for art in PaperScene.originals {precondition(UIImage(named:art.1) != nil)}
    for i in 0..<50 { _ = Wordshelf.font(i,24) }
    let glyphs=GlyphShelf.groups.flatMap{$0}
    precondition(glyphs.count==628 && Set(glyphs).count==628)
    let draftFile=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".json")
    defer{try? FileManager.default.removeItem(at:draftFile)}
    try! JSONEncoder().encode(presets[36]).write(to:draftFile,options:[.atomic,.completeFileProtection])
    let draft=try! JSONDecoder().decode(StudioWork.self,from:Data(contentsOf:draftFile))
    precondition(draft==presets[36] && PrivateArchive(studio:[draft]).valid())
    var package=PrivateArchive()

    package.studio=presets
    let encoded=try! JSONEncoder().encode(package)
    let decoded=try! JSONDecoder().decode(PrivateArchive.self,from:encoded)
    precondition(decoded.valid() && decoded.studio==presets)
    package.studio[0].layers[0].art=99999
    precondition(!package.valid())
    for name in TreeCare.flowers+TreeCare.tools+["MemoryTree"] {precondition(UIImage(named:name) != nil)}
    for name in ["TreeTip1","TreeTip2","TreeTip3","PinkPetal","SunPetal","GoldLeaf","BlueDrop","SoilGrain","PeachBud"] {precondition(UIImage(named:name) != nil)}
    for i in 0..<3 {for j in 0..<6 {precondition(UIImage(named:"Pal3D\(i)_\(j)") != nil)}}
    for i in 0...8 {precondition(UIImage(named:"BuddyFace"+String(i)) != nil)}
    for i in 0...8 {precondition(UIImage(named:"VieBuddy"+String(i)) != nil)}
    for i in [0,59,119] {
        autoreleasepool {
            var model=presets[i]
            if i != 0 {
                model.backdrop = i==59 ? 300 : 301
                model.layers[0].art = i==59 ? 76 : 84
                precondition(PrivateArchive(studio:[model]).valid())
            }
            let view=StudioPage(work:model).frame(width:360,height:780)
            let renderer=ImageRenderer(content:view)
            renderer.scale=2
            guard let png=renderer.uiImage?.pngData(),png.count>1000 else{fatalError("Studio export failed")}
            try? png.write(to:dir.appendingPathComponent("Design-\(i).png"))
        }
    }
    try? Data("ok".utf8).write(to:dir.appendingPathComponent("VersionTwoReady"))
}
#endif
