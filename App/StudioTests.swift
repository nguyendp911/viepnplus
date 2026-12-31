#if targetEnvironment(simulator)
import SwiftUI

@MainActor func checkVersionTwo() {
    let dir=URL.documentsDirectory
    let presets=(0..<12).map{i in
        StudioWork(backdrop:i*17,frame:1+i,layers:[StudioLayer(art:10+i,finish:i%7,x:0.5,y:0.35,size:0.31),StudioLayer(words:animals[i],font:i,effect:i%5,y:0.13,size:0.76)])
    }
    precondition(PosterStickers.items.count == 85)
    for item in PosterStickers.items.dropFirst() {precondition(UIImage(named:item.asset) != nil)}
    for art in PaperScene.originals {precondition(UIImage(named:art.1) != nil)}
    let draftFile=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".json")
    defer{try? FileManager.default.removeItem(at:draftFile)}
    try! JSONEncoder().encode(presets[7]).write(to:draftFile,options:[.atomic,.completeFileProtection])
    let draft=try! JSONDecoder().decode(StudioWork.self,from:Data(contentsOf:draftFile))
    precondition(draft==presets[7] && PrivateArchive(studio:[draft]).valid())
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
    try? Data("ok".utf8).write(to:dir.appendingPathComponent("VersionTwoReady"))
}
#endif
