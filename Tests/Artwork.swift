import AppKit
let packs = [
    "Stickers":"Decal1 Decal2 Decal3 Decal4 Decal5 Decal6 Decal7 Decal8 Decal9",
    "Occasions":"Ancestor Cake Rings Booking FullMoon Crescent Gift Bell Journal",
    "Festivals":"Tet Lantern Drum Flag Carp Christmas DoanNgo Rose Vesak",
    "Solar":"Fireworks Hearts Tulips Palace Labour Kite Medal AoDai Teacher",
    "Fortune":"Tea Shop Shovel House Car Boat Contract Boxes Scissors",
    "Instruments":"SolarDay Swap Span Bronze Compass Weather Destiny Scroll Swallow",
    "Studio":"Palette Frame Tiles Backup Archive Fan Watch Bridge Pouch",
    "Zodiac":"Rat Buffalo Tiger Cat Dragon Snake Horse Goat Monkey Rooster Dog Pig"
]
let root = URL(fileURLWithPath:"Shared/Art.xcassets")
for (pack,items) in packs {
    let sheet = NSBitmapImageRep(data:try Data(contentsOf:URL(fileURLWithPath:"Artwork/"+pack+".png")))!.cgImage!
    let columns = pack=="Zodiac" ? 4 : 3
    let w = sheet.width/columns, h = sheet.height/3
    for (i,name) in items.components(separatedBy:" ").enumerated() {
        let rect = CGRect(x:(i%columns)*w,y:(i/columns)*h,width:w,height:h)
        let sprite = sheet.cropping(to:rect)!
        let dir = root.appendingPathComponent(name+".imageset")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let png = NSBitmapImageRep(cgImage:sprite).representation(using:.png,properties:[:])!
        try png.write(to:dir.appendingPathComponent("print.png"))
        let meta = #"{"images":[{"idiom":"universal","filename":"print.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
        try Data(meta.utf8).write(to:dir.appendingPathComponent("Contents.json"))
    }
}
