import CoreTransferable
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The lacquer chest, drawn by Tools/capsule/chest.py. Zero is closed, one is wide open.
struct CapsuleChest:View {
    static let frames=14
    let part:Double
    var body:some View {
        let n=min(Self.frames-1,max(0,Int((part*Double(Self.frames-1)).rounded())))
        Image(String(format:"Chest%02d",n)).resizable().scaledToFit().accessibilityHidden(true)
    }
}

/// Fireworks and gold dust for the minute the box opens. Drawn from the time alone, so any moment can be photographed.
struct CapsuleFireworks:View {
    /// Seconds since the box opened.
    let start:Date
    static let length=11.0
    var fixed:Double?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("motion") private var enabled=true
    @State private var over=false
    private static let inks:[Color]=[Color(red:1,green:0.80,blue:0.36),Color(red:1,green:0.42,blue:0.36),Color(red:0.55,green:0.86,blue:1),Color(red:1,green:0.62,blue:0.86),Color(red:0.66,green:1,blue:0.62)]
    private static func chance(_ n:Int)->Double {
        let v=sin(Double(n)*127.1+11.7)*43758.5453
        return v-floor(v)
    }
    private static func paint(_ context:GraphicsContext,_ size:CGSize,_ t:Double) {
        var c=context
        c.blendMode = .plusLighter
        let w=Double(size.width),h=Double(size.height)
        for i in 0..<16 {
            let launch=0.25+Double(i)*0.55
            let age=t-launch
            guard age>0,age<2.9 else{continue}
            let x=w*(0.12+0.76*chance(i*3+1))
            let top=h*(0.10+0.34*chance(i*3+2))
            let ink=inks[i%inks.count]
            if age<0.7 {
                let u=age/0.7
                let rise=1-(1-u)*(1-u)
                let y=h-(h-top)*rise
                var tail=Path()
                tail.move(to:CGPoint(x:x,y:y))
                tail.addLine(to:CGPoint(x:x,y:min(h,y+46*(1-u)+8)))
                c.stroke(tail,with:.linearGradient(Gradient(colors:[.white,ink.opacity(0)]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+46)),style:StrokeStyle(lineWidth:2.2,lineCap:.round))
                continue
            }
            let v=age-0.7
            let fade=max(0,1-v/2.2)
            let spread=1-exp(-2.6*v)
            let size:Double=0.75+0.5*chance(i*3+3)
            let reach:Double=w*0.24*size
            if v<0.22 {
                let flash=1-v/0.22
                let r=reach*0.8
                c.fill(Path(ellipseIn:CGRect(x:x-r,y:top-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(colors:[Color.white.opacity(0.55*flash),ink.opacity(0)]),center:CGPoint(x:x,y:top),startRadius:0,endRadius:r))
            }
            for j in 0..<54 {
                let ring=j<34 ? 1.0:0.55
                let a=Double(j)*2.399963+Double(i)
                let loose:Double=0.86+0.28*chance(i*97+j)
                let far:Double=reach*ring*spread*loose
                let px:Double=x+far*cos(a)
                let fall:Double=27*v*v
                let py:Double=top+far*sin(a)*0.94+fall
                let twinkle=v>1 ? 0.45+0.55*sin(v*26+Double(j)):1.0
                let alpha=fade*max(0,twinkle)
                guard alpha>0.03 else{continue}
                let back=max(0,spread-0.10)/max(0.001,spread)
                var spark=Path()
                spark.move(to:CGPoint(x:x+(px-x)*back,y:top+(py-top)*back))
                spark.addLine(to:CGPoint(x:px,y:py))
                c.stroke(spark,with:.color(ink.opacity(0.75*alpha)),style:StrokeStyle(lineWidth:1.7,lineCap:.round))
                c.fill(Path(ellipseIn:CGRect(x:px-1.5,y:py-1.5,width:3,height:3)),with:.color(.white.opacity(alpha)))
            }
        }
        // Gold dust that leaves the box
        for j in 0..<70 {
            let born=0.5+3.2*chance(j*5+2)
            let age=t-born
            let life=2.6+1.6*chance(j*5+3)
            guard age>0,age<life else{continue}
            let u=age/life
            let sway=sin(age*2.2+Double(j))*12
            let side:Double=chance(j*5+4)-0.5
            let width:Double=0.35+0.75*u
            let x:Double=w*(0.5+side*width)+sway
            let lift:Double=0.55+0.45*chance(j*5+5)
            let y:Double=h*0.72-h*0.62*u*lift
            let r=1.0+2.0*chance(j*5+6)
            let alpha=sin(Double.pi*u)*0.9
            c.fill(Path(ellipseIn:CGRect(x:x-r*2.4,y:y-r*2.4,width:r*4.8,height:r*4.8)),with:.radialGradient(Gradient(colors:[Color(red:1,green:0.83,blue:0.42).opacity(alpha),.clear]),center:CGPoint(x:x,y:y),startRadius:0,endRadius:r*2.4))
        }
    }
    var body:some View {
        ZStack {
            if let fixed=fixed {
                Canvas {c,size in Self.paint(c,size,fixed)}
            } else if enabled && !reduce && !over {
                TimelineView(.animation(minimumInterval:1.0/Double(PowerSense.shared.rate(30)))){tick in
                    Canvas {c,size in Self.paint(c,size,tick.date.timeIntervalSince(start))}
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        .task(id:start){
            let left=Self.length-Date().timeIntervalSince(start)
            guard left>0 else{over=true;return}
            over=false
            do {try await Task.sleep(for:.seconds(left))} catch{return}
            over=true
        }
    }
}

/// Reads a picture small enough for the screen, away from the main thread.
struct CapsulePhoto:View {
    let url:URL
    var side:CGFloat=1100
    @State private var image:UIImage?
    @State private var missing=false
    nonisolated static func read(_ url:URL,_ side:CGFloat)->UIImage? {
        guard let source=CGImageSourceCreateWithURL(url as CFURL,nil) else{return nil}
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,
                                    kCGImageSourceShouldCacheImmediately:true,kCGImageSourceThumbnailMaxPixelSize:side]
        return CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary).map{UIImage(cgImage:$0)}
    }
    var body:some View {
        ZStack {
            Color(red:0.90,green:0.85,blue:0.75)
            if let image=image {Image(uiImage:image).resizable().scaledToFill()}
            else if missing {Image(systemName:"photo").font(.title).foregroundStyle(Porcelain.quiet)}
            else {ProgressView()}
        }
        .task(id:url){
            let url=url,side=side
            image=await Task.detached(priority:.userInitiated){Self.read(url,side)}.value
            missing=image==nil
        }
    }
}

let capsuleInk=Color(red:0.27,green:0.10,blue:0.07)
private let leafGold=Color(red:0.80,green:0.58,blue:0.22)

/// Cream paper with a double gold line, the same in the list and in the picture that is sent.
struct CapsulePaper:ViewModifier {
    func body(content:Content)->some View {
        content
            .background {
                RoundedRectangle(cornerRadius:22,style:.continuous)
                    .fill(LinearGradient(colors:[Color(red:1,green:0.985,blue:0.94),Color(red:0.985,green:0.945,blue:0.86)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:22,style:.continuous).strokeBorder(leafGold,lineWidth:1.5))
                    .overlay(RoundedRectangle(cornerRadius:17,style:.continuous).strokeBorder(leafGold.opacity(0.45),lineWidth:0.8).padding(5))
            }
            .environment(\.colorScheme,.light)
    }
}
struct CapsuleWords:View {
    let note:CapsuleNote
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            if !note.words.isEmpty {
                Text(note.words).font(.system(size:19,design:.serif)).lineSpacing(6).foregroundStyle(capsuleInk).fixedSize(horizontal:false,vertical:true)
            }
            HStack(spacing:9) {
                Rectangle().fill(leafGold.opacity(0.7)).frame(height:1)
                Text(note.who).font(titleFace(20)).foregroundStyle(vermilion).lineLimit(2).multilineTextAlignment(.trailing).layoutPriority(1)
            }
        }
    }
}

/// The picture of one card, painted when somebody shares it.
struct CapsuleKeepsake:Transferable {
    let note:CapsuleNote
    let pictures:[URL]
    static var transferRepresentation:some TransferRepresentation {
        DataRepresentation(exportedContentType:.jpeg){item in try await item.jpeg()}
            .suggestedFileName("Loi-chuc-dau-nam.jpg")
    }
    @MainActor func jpeg()throws->Data {
        let images=pictures.compactMap{CapsulePhoto.read($0,1400)}
        let renderer=ImageRenderer(content:CapsuleSheet(note:note,images:images))
        renderer.scale=3
        renderer.isOpaque=true
        guard let data=renderer.uiImage?.jpegData(compressionQuality:0.88) else{throw CocoaError(.fileWriteUnknown)}
        return data
    }
}
private struct CapsuleSheet:View {
    let note:CapsuleNote
    let images:[UIImage]
    private func shape(_ image:UIImage)->CGFloat {min(1.6,max(0.8,image.size.width/max(1,image.size.height)))}
    var body:some View {
        VStack(spacing:16) {
            Text("HỘP THỜI GIAN · TẾT "+lunarYearName(note.year).uppercased()).font(.system(size:12,weight:.bold)).tracking(1.4).foregroundStyle(wheat)
            VStack(alignment:.leading,spacing:14) {
                ForEach(images.indices,id:\.self){i in
                    Color.clear.aspectRatio(shape(images[i]),contentMode:.fit)
                        .overlay{Image(uiImage:images[i]).resizable().scaledToFill()}
                        .clipShape(RoundedRectangle(cornerRadius:13,style:.continuous))
                }
                CapsuleWords(note:note)
            }.padding(18).modifier(CapsulePaper())
            Text("ViePN Plus").font(.system(size:11,weight:.semibold,design:.serif)).foregroundStyle(wheat.opacity(0.8))
        }
        .padding(18).frame(width:390)
        .background(LinearGradient(colors:[Color(red:0.62,green:0.07,blue:0.08),Color(red:0.36,green:0.02,blue:0.05)],startPoint:.top,endPoint:.bottom))
    }
}
