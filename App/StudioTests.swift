#if targetEnvironment(simulator)
import SwiftUI

@MainActor func checkVersionTwo() {
    let dir=URL.documentsDirectory
    let presets=(0..<120).map(StudioWork.preset)
    precondition(Set(presets.map{$0.backdrop}).count==120)
    precondition(Wordshelf.start.count*Wordshelf.end.count == 1000)
    precondition(PosterStickers.items.count == 76)
    for i in 0..<50 { _ = Wordshelf.font(i,24) }
    let check = LifeStats.streak([Day.today.id:1,Day.today.id-1:2])
    precondition(check == 2)
    for i in [0,59,119] {
        autoreleasepool {
            let model=presets[i]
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
