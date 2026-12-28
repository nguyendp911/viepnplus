import AppKit

// Require a moving, visible silhouette for every species on the actual simulator.
let directory=URL(fileURLWithPath:CommandLine.arguments[1])
let width:CGFloat=1080,height:CGFloat=576
let sheet=NSImage(size:NSSize(width:width,height:height))
sheet.lockFocus()
NSColor(red:0.04,green:0.22,blue:0.22,alpha:1).setFill()
NSRect(x:0,y:0,width:width,height:height).fill()
for k in 0..<3 {
    var centers=[Double]()
    for i in 0..<4 {
        let url=directory.appendingPathComponent("Stride-\(k)-\(i).png")
        let bytes=try Data(contentsOf:url)
        let rep=NSBitmapImageRep(data:bytes)!
        let image=NSImage(data:bytes)!
        let ratio=min(258/image.size.width,178/image.size.height)
        let w=image.size.width*ratio,h=image.size.height*ratio
        let x=CGFloat(i*270)+135-w/2
        let y=CGFloat((2-k)*192)+96-h/2
        image.draw(in:NSRect(x:x,y:y,width:w,height:h))
        var sum=0.0,count=0
        for sy in stride(from:0,to:rep.pixelsHigh,by:6){
            for sx in stride(from:0,to:rep.pixelsWide,by:6){
                guard let pixel=rep.colorAt(x:sx,y:sy)?.usingColorSpace(.deviceRGB),
                      pixel.alphaComponent>0.5,pixel.redComponent>0.38 else{continue}
                sum+=Double(sx);count+=1
            }
        }
        precondition(count>20,"Empty pet silhouette")
        centers.append(sum/Double(count)/Double(rep.pixelsWide))
    }
    print("Autoplay pet \(k): horizontal centers \(centers)")
    precondition(centers.max()! - centers.min()! > 0.17,"The pet did not travel across the scene")
}
sheet.unlockFocus()
let proof=NSBitmapImageRep(data:sheet.tiffRepresentation!)!
try proof.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Screens/PetMotion.png"))
