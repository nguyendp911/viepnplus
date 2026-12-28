import AppKit
let packs = [
    "LivingWorld":"WorldIsland WorldGlobe WorldCinema WorldLetter WorldMic WorldPlan WorldDragon WorldCarp WorldLotus",
    "FourSeasons":"AtSpring AtSummer AtAutumn AtWinter AtHouse AtSand AtGift AtMedal AtPet",
    "Household":"Folk0 Folk1 Folk2 Folk3 Folk4 Folk5 Folk6 Folk7 Folk8",
    "DeskScenes":"DeskKarst DeskMoon DeskCoast DeskTet DeskKorean DeskBirthday DeskLanterns DeskSundial DeskBonsai",
    "BuddyFaces":"BuddyFace0 BuddyFace1 BuddyFace2 BuddyFace3 BuddyFace4 BuddyFace5 BuddyFace6 BuddyFace7 BuddyFace8",
    "Buddies":"VieBuddy0 VieBuddy1 VieBuddy2 VieBuddy3 VieBuddy4 VieBuddy5 VieBuddy6 VieBuddy7 VieBuddy8",
    "Wind":"TreeTip1 TreeTip2 TreeTip3 PinkPetal SunPetal GoldLeaf BlueDrop SoilGrain PeachBud",
    "Botanical":"PeachBloom MaiBloom WhiteBloom CamelliaBloom CosmosBloom LotusBloom WaterCan SoilFeed FallenLeaves",
    "HeritageA":"Coracle TetRoll Teapot OldTown Censer Dragonfly Parasol Locomotive LotusPod",
    "Stickers":"Decal1 Decal2 Decal3 Decal4 Decal5 Decal6 Decal7 Decal8 Decal9",
    "Occasions":"Ancestor Cake Rings Booking FullMoon Crescent Gift Bell Journal",
    "Festivals":"Tet Lantern Drum Flag Carp Christmas DoanNgo Rose Vesak",
    "Solar":"Fireworks Hearts Tulips Palace Labour Kite Medal AoDai Teacher",
    "Fortune":"Tea Shop Shovel House Car Boat Contract Boxes Scissors",
    "Instruments":"SolarDay Swap Span Bronze Compass Weather Destiny Scroll Swallow",
    "Studio":"Palette Frame Tiles Backup Archive Fan Watch Bridge Pouch",
    "Zodiac":"Rat Buffalo Tiger Cat Dragon Snake Horse Goat Monkey Rooster Dog Pig"
]
func checkEdges(_ image:CGImage,name:String) {
    let bitmap=NSBitmapImageRep(cgImage:image)
    let w=image.width,h=image.height
    precondition(bitmap.hasAlpha,"Missing transparency on "+name)
    // Allow the wisps of mist and soft shadows in the original artwork.
    func clear(_ x:Int,_ y:Int)->Bool {
        (bitmap.colorAt(x:x,y:y)?.alphaComponent ?? 1)<0.5
    }
    precondition((0..<w).allSatisfy{clear($0,0) && clear($0,h-1)},"Vertical crop clipped "+name)
    precondition((0..<h).allSatisfy{clear(0,$0) && clear(w-1,$0)},"Horizontal crop clipped "+name)
}
let root = URL(fileURLWithPath:"Shared/Art.xcassets")
for (pack,items) in packs {
    let sheet = NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:"Artwork/"+pack+".png")))!.cgImage!
    let columns = pack=="Zodiac" ? 4 : 3
    // Gutters measured per row on the original 1254-pixel transparent atlases.
    let horizontal:[String:[Int]] = [
        "LivingWorld":[0,418,813,1254],
        "FourSeasons":[0,412,818,1254],"Household":[0,425,845,1254],
        "DeskScenes":[0,433,826,1254],
        "BuddyFaces":[0,411,813,1254], "Buddies":[0,401,806,1254], "Botanical":[0,412,844,1254], "HeritageA":[0,410,818,1254], "Festivals":[0,414,813,1254], "Zodiac":[0,400,804,1254],
        "Instruments":[0,405,824,1254], "Occasions":[0,419,817,1254],
        "Solar":[0,415,819,1254], "Studio":[0,421,829,1254], "Stickers":[0,414,838,1254]
    ]
    let vertical:[String:[[Int]]] = [
        "LivingWorld":[[0,423,835,1254],[0,446,802,1254],[0,413,827,1254]],
        "FourSeasons":[[0,430,822,1254],[0,404,876,1254],[0,422,802,1254]],"Household":[[0,422,830,1254],[0,424,832,1254],[0,434,826,1254]],
        "DeskScenes":[[0,425,826,1254],[0,410,842,1254],[0,416,815,1254]],
        "Buddies":[[0,418,807,1254],[0,411,790,1254],[0,392,791,1254]],
        "Botanical":[[0,424,832,1254],[0,415,821,1254],[0,427,816,1254]],
        "HeritageA":[[0,418,831,1254],[0,422,820,1254],[0,418,833,1254]],
        "Zodiac":[[0,315,624,944,1254],[0,316,607,936,1254],[0,307,614,930,1254]],
        "Instruments":[[0,430,814,1254],[0,426,812,1254],[0,395,820,1254]],
        "Festivals":[[0,430,814,1254],[0,441,827,1254],[0,412,820,1254]],
        "Stickers":[[0,420,829,1254],[0,392,825,1254],[0,409,818,1254]]
    ]
    let ys = horizontal[pack] ?? [0,418,836,1254]
    for (i,name) in items.components(separatedBy:" ").enumerated() {
        let r = i/columns, c = i%columns
        let xs = vertical[pack]?[r] ?? [0,418,836,1254]
        let left = xs[c]*sheet.width/1254, top = ys[r]*sheet.height/1254
        let rect = CGRect(x:left,y:top,width:xs[c+1]*sheet.width/1254-left,height:ys[r+1]*sheet.height/1254-top)
        let sprite = sheet.cropping(to:rect)!
        if ["DeskScenes","FourSeasons","LivingWorld"].contains(pack) {
            checkEdges(sprite,name:name)
        }
        let target = (pack=="Botanical" || pack=="Wind") ? URL(fileURLWithPath:"App/Assets.xcassets") : root
        let dir = target.appendingPathComponent(name+".imageset")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let png = NSBitmapImageRep(cgImage:sprite).representation(using:.png,properties:[:])!
        try png.write(to:dir.appendingPathComponent("print.png"))
        let meta = #"{"images":[{"idiom":"universal","filename":"print.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
        try Data(meta.utf8).write(to:dir.appendingPathComponent("Contents.json"))
    }
}


print("Vie3: all 27 illustrations have transparent margins")
    
// The four stems are independent transparent cutouts. Trim each at a
// bare section of stem, so consecutive days meet under the leaf nodes.
let vineSource=try Data(contentsOf:URL(fileURLWithPath:"Artwork/ClimbingVines.png"))
let vineSheet=NSBitmapImageRep(data:vineSource)!.cgImage!
let vineBounds=[(6,311),(319,616),(632,935),(942,1252)]
for (i,bounds) in vineBounds.enumerated() {
    let left=bounds.0*vineSheet.width/1254
    let right=bounds.1*vineSheet.width/1254
    let top=14*vineSheet.height/1254
    let bottom=1237*vineSheet.height/1254
    let crop=CGRect(x:left,y:top,width:right-left,height:bottom-top)
    let piece=vineSheet.cropping(to:crop)!
    precondition(piece.width>=180 && piece.height>=800)
    let folder=URL(fileURLWithPath:"App/Assets.xcassets/ClimbingVine\(i).imageset")
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let png=NSBitmapImageRep(cgImage:piece).representation(using:.png,properties:[:])!
    try png.write(to:folder.appendingPathComponent("vine.png"))
    let info = #"{"images":[{"idiom":"universal","filename":"vine.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
    try Data(info.utf8).write(to:folder.appendingPathComponent("Contents.json"))
}
print("Vine: four transparent climbing stems ready")

// Orthographic projection of a polished brass torus. Bake its specular
// lighting once at build time. Each timeline masks it to the live fraction.
func makeDeskRing() throws {
    let n=432
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,
        samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:n*4,bitsPerPixel:32)!
    let pixels=bitmap.bitmapData!
    for j in 0..<n {
        for i in 0..<n {
            let x=(Double(i)+0.5)/Double(n)*2-1
            let y=(Double(j)+0.5)/Double(n)*2-1
            let radius=hypot(x,y)
            let distance=(radius-0.932)/0.048
            let p=pixels.advanced(by:4*(n*j+i))
            guard abs(distance)<1 else {p[0]=0;p[1]=0;p[2]=0;p[3]=0;continue}
            let nx=x*distance/radius,ny=y*distance/radius,nz=sqrt(1-distance*distance)
            let light=max(0,-0.42*nx-0.62*ny+0.66*nz)
            let specular=pow(max(0,-0.24*nx-0.36*ny+0.9*nz),22)
            let strip=pow(abs(sin(3.8*distance+x-y)),12)
            let glow=0.38+0.50*light+0.13*nz
            let shine=0.84*specular+0.33*strip
            let alpha=min(1,(1-abs(distance))*10)
            for (channel,tone) in [1.0,0.74,0.34].enumerated() {
                p[channel]=UInt8(min(1,tone*glow+shine)*255*alpha)
            }
            p[3]=UInt8(255*alpha)
        }
    }
    let dir=root.appendingPathComponent("DeskBrass.imageset")
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    try bitmap.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("ring.png"))
    let meta = #"{"images":[{"idiom":"universal","filename":"ring.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
    try Data(meta.utf8).write(to:dir.appendingPathComponent("Contents.json"))
}
try makeDeskRing()
print("Desk: nine miniatures and brass progress ring ready")

// The widget only needs one small flower from the app's full botanical atlas.
let appFlower=URL(fileURLWithPath:"App/Assets.xcassets/PeachBloom.imageset")
let widgetFlower=root.appendingPathComponent("AtBloom.imageset")
try FileManager.default.createDirectory(at:widgetFlower,withIntermediateDirectories:true)
for file in ["print.png","Contents.json"] {
    try Data(contentsOf:appFlower.appendingPathComponent(file)).write(to:widgetFlower.appendingPathComponent(file))
}
print("Atelier: family figures, dioramas and blossom ready")

for (i,name) in ["JadeIcon","GoldIcon","LotusIcon"].enumerated() {
    let dir=URL(fileURLWithPath:"App/Assets.xcassets/"+name+".appiconset")
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    let key=["WorldIsland","WorldDragon","WorldLotus"][i]
    let art=NSImage(contentsOf:root.appendingPathComponent(key+".imageset/print.png"))!
    let ctx=CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:4096,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(cgContext:ctx,flipped:false)
    let base=[NSColor.systemTeal,NSColor.systemOrange,NSColor.systemIndigo][i]
    NSGradient(starting:base,ending:NSColor.black)!.draw(in:NSRect(x:0,y:0,width:1024,height:1024),angle:-65)
    art.draw(in:NSRect(x:72,y:72,width:880,height:880))
    NSGraphicsContext.restoreGraphicsState()
    try NSBitmapImageRep(cgImage:ctx.makeImage()!).representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent("Icon.png"))
    let meta = #"{"images":[{"idiom":"universal","filename":"Icon.png","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}"#
    try Data(meta.utf8).write(to:dir.appendingPathComponent("Contents.json"))
}
