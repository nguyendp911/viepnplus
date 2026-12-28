import AppKit
import Foundation

// A rendered island has a terracotta roof and a sunlit or lamp-lit wall.
// The SwiftUI background alone is blue/teal. Ignore text, toolbar and controls.
let file=URL(fileURLWithPath:CommandLine.arguments[1])
guard let image=NSBitmapImageRep(data:try Data(contentsOf:file)) else{exit(1)}
let width=image.pixelsWide,height=image.pixelsHigh
var warm=0
for y in stride(from:height*23/100,to:height*50/100,by:5) {
    for x in stride(from:width/4,to:width*3/4,by:5) {
        guard let color=image.colorAt(x:x,y:y)?.usingColorSpace(.deviceRGB) else{continue}
        if color.redComponent>0.35 && color.redComponent>1.3*color.blueComponent &&
            color.redComponent>1.1*color.greenComponent {warm+=1}
    }
}
print("Island warm pixels sampled: \(warm)")
exit(warm>=50 ? 0:1)
