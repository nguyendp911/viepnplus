import SwiftUI
import PDFKit
import ImageIO

/// Finds the photos named in a printed page. Full files go to the PDF untouched; the screen gets small copies.
final class PrintPictures:@unchecked Sendable {
    private let source:(PictureKey)->Data?
    private let small=NSCache<NSString,UIImage>()
    init(_ source:@escaping (PictureKey)->Data?){self.source=source;small.countLimit=60}
    func original(_ key:PictureKey)->Data? {source(key)}
    func preview(_ key:PictureKey,_ pixels:Int)->UIImage? {
        let name="\(key)-\(pixels)" as NSString
        if let hit=small.object(forKey:name) {return hit}
        guard let data=source(key),let src=CGImageSourceCreateWithData(data as CFData,nil) else{return nil}
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:pixels]
        guard let image=CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary) else{return nil}
        let result=UIImage(cgImage:image)
        small.setObject(result,forKey:name)
        return result
    }
    static func aspect(_ data:Data)->CGFloat {
        guard let src=CGImageSourceCreateWithData(data as CFData,nil),
              let info=CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
              let w=info[kCGImagePropertyPixelWidth] as? Double,let h=info[kCGImagePropertyPixelHeight] as? Double,w>0,h>0 else{return 1.33}
        let turned=(info[kCGImagePropertyOrientation] as? Int ?? 1)>=5
        // Panoramas are cropped rather than printed as a thread.
        return min(2.4,max(0.45,CGFloat(turned ? h/w:w/h)))
    }
}

enum PrintPainter {
    static func font(_ l:PrintType)->UIFont {
        let base=UIFont.systemFont(ofSize:l.size,weight:[.regular,.semibold,.bold][min(2,max(0,l.weight))])
        var d=base.fontDescriptor
        if l.serif,let s=d.withDesign(.serif) {d=s}
        if l.italic,let i=d.withSymbolicTraits(d.symbolicTraits.union(.traitItalic)) {d=i}
        return UIFont(descriptor:d,size:l.size)
    }
    private static func style(_ l:PrintType,_ align:PrintAlign)->NSParagraphStyle {
        let p=NSMutableParagraphStyle()
        p.alignment=align == .left ? .left:align == .center ? .center:.right
        p.lineSpacing=l.lead
        p.lineBreakMode = .byWordWrapping
        return p
    }
    private static func words(_ text:String,_ l:PrintType,_ align:PrintAlign,_ ink:Ink)->NSAttributedString {
        NSAttributedString(string:text,attributes:[.font:font(l),.paragraphStyle:style(l,align),.kern:l.track,.foregroundColor:color(ink)])
    }
    static let measure:PrintMeasure={text,l,width in
        let r=words(text,l,.left,Ink(0)).boundingRect(with:CGSize(width:width,height:.greatestFiniteMagnitude),options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
        return CGSize(width:ceil(r.width),height:ceil(r.height))
    }
    static func color(_ i:Ink)->UIColor {
        UIColor(red:CGFloat(i.hex>>16&255)/255,green:CGFloat(i.hex>>8&255)/255,blue:CGFloat(i.hex&255)/255,alpha:i.alpha)
    }
    private static func path(_ t:Trace)->CGPath {
        let p=CGMutablePath()
        for step in t.steps {
            switch step {
            case .move(let a):p.move(to:a)
            case .line(let a):p.addLine(to:a)
            case .curve(let a,let b,let c):p.addCurve(to:c,control1:a,control2:b)
            case .close:p.closeSubpath()
            }
        }
        return p
    }
    private static func cover(_ size:CGSize,_ box:CGRect,_ fill:Bool)->CGRect {
        let k=fill ? max(box.width/size.width,box.height/size.height):min(box.width/size.width,box.height/size.height)
        return CGRect(x:box.midX-size.width*k/2,y:box.midY-size.height*k/2,width:size.width*k,height:size.height*k)
    }
    /// Draws one page into the current UIKit context. A pixel limit means a picture for the screen.
    static func draw(_ page:PrintPage,_ c:CGContext,_ pictures:PrintPictures,screen:CGFloat?) {
        for op in page.ops {
            autoreleasepool {
                switch op {
                case .area(let t,.flat(let ink)):
                    c.addPath(path(t));c.setFillColor(color(ink).cgColor);c.fillPath()
                case .area(let t,.fade(let a,let b)):
                    let shape=path(t),box=shape.boundingBoxOfPath
                    guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[color(a).cgColor,color(b).cgColor] as CFArray,locations:[0,1]) else{return}
                    c.saveGState();c.addPath(shape);c.clip()
                    defer{c.restoreGState()}
                    if screen==nil && min(a.alpha,b.alpha)<1 {
                        // A PDF drops the transparency of a gradient, but keeps that of a picture.
                        let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=false;f.preferredRange = .standard
                        UIGraphicsImageRenderer(size:CGSize(width:4,height:512),format:f).image{r in
                            r.cgContext.drawLinearGradient(g,start:.zero,end:CGPoint(x:0,y:512),options:[])
                        }.draw(in:box)
                        return
                    }
                    c.drawLinearGradient(g,start:CGPoint(x:0,y:box.minY),end:CGPoint(x:0,y:box.maxY),options:[])
                case .stroke(let t,let ink,let width,let dash):
                    c.saveGState()
                    c.addPath(path(t));c.setStrokeColor(color(ink).cgColor);c.setLineWidth(width);c.setLineCap(.round);c.setLineJoin(.round)
                    if !dash.isEmpty {c.setLineDash(phase:0,lengths:dash)}
                    c.strokePath();c.restoreGState()
                case .text(let text,let l,let ink,let box,let align):
                    // One point of slack, so rounding can never push the last word to a new line.
                    words(text,l,align,ink).draw(with:CGRect(x:box.minX-0.5,y:box.minY,width:box.width+1,height:box.height+l.size),options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
                case .art(let name,let box,let alpha,let fill):
                    guard let image=UIImage(named:name) else{return}
                    c.saveGState()
                    if fill {c.clip(to:box)}
                    image.draw(in:cover(image.size,box,fill),blendMode:.normal,alpha:alpha)
                    c.restoreGState()
                case .picture(let key,let box,let corner):
                    c.saveGState();c.addPath(path(.round(box,corner)));c.clip()
                    defer{c.restoreGState()}
                    if let screen=screen {
                        let pixels=[160,480,1000].first{CGFloat($0)>=max(box.width,box.height)*screen} ?? 1000
                        if let image=pictures.preview(key,pixels) {image.draw(in:cover(image.size,box,true));return}
                    } else if let data=pictures.original(key),let image=UIImage(data:data) {
                        let frame=cover(image.size,box,true)
                        // A JPEG that needs no turning is stored as it is, which keeps the PDF small and loses nothing.
                        if image.imageOrientation == .up,let provider=CGDataProvider(data:data as CFData),
                           let raw=CGImage(jpegDataProviderSource:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent) {
                            c.translateBy(x:frame.minX,y:frame.maxY);c.scaleBy(x:1,y:-1)
                            c.draw(raw,in:CGRect(origin:.zero,size:frame.size))
                        } else {image.draw(in:frame)}
                        return
                    }
                    c.setFillColor(UIColor(white:0.88,alpha:1).cgColor);c.fill(box)
                }
            }
        }
    }
    /// Picture of a page, at most this many pixels on the long side.
    static func image(_ page:PrintPage,_ pictures:PrintPictures,pixels:CGFloat)->UIImage {
        let k=pixels/max(page.size.width,page.size.height)
        let size=CGSize(width:max(1,(page.size.width*k).rounded()),height:max(1,(page.size.height*k).rounded()))
        let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=true;f.preferredRange = .standard
        return UIGraphicsImageRenderer(size:size,format:f).image{r in
            r.cgContext.scaleBy(x:k,y:k)
            draw(page,r.cgContext,pictures,screen:k)
        }
    }
    /// Writes the PDF. Pages may carry 3 mm of extra picture on every side for the print shop to cut.
    static func pdf(_ pages:[PrintPage],_ pictures:PrintPictures,name:String,bleed:Bool,progress:@escaping @Sendable (Double)->Void)throws->URL {
        let edge=bleed ? MemoryBookPlan.bleed:0
        let url=try target(name)
        let format=UIGraphicsPDFRendererFormat()
        format.documentInfo=[kCGPDFContextTitle as String:name,kCGPDFContextCreator as String:"ViePN Plus"]
        let first=pages.first?.size ?? CGSize(width:595,height:842)
        try UIGraphicsPDFRenderer(bounds:CGRect(origin:.zero,size:first),format:format).writePDF(to:url){r in
            for (i,page) in pages.enumerated() {
                if Task.isCancelled {return}
                let sheet=CGRect(x:0,y:0,width:page.size.width+2*edge,height:page.size.height+2*edge)
                var trim=sheet.insetBy(dx:edge,dy:edge),whole=sheet
                let info:[String:Any]=bleed ? [kCGPDFContextTrimBox as String:Data(bytes:&trim,count:MemoryLayout<CGRect>.size),kCGPDFContextBleedBox as String:Data(bytes:&whole,count:MemoryLayout<CGRect>.size)]:[:]
                r.beginPage(withBounds:sheet,pageInfo:info)
                let c=r.cgContext
                c.saveGState();c.clip(to:sheet);c.translateBy(x:edge,y:edge)
                draw(page,c,pictures,screen:nil)
                c.restoreGState()
                progress(Double(i+1)/Double(pages.count))
            }
        }
        if Task.isCancelled {try? FileManager.default.removeItem(at:url);throw CancellationError()}
        return url
    }
    /// A large sheet cut into A4 pages, after a first page that shows how they fit together.
    static func tiles(_ page:PrintPage,_ pictures:PrintPictures,name:String,progress:@escaping @Sendable (Double)->Void)throws->URL {
        let plan=TreePlan.tiles(page.size),edge=TreePlan.tileEdge
        let whole=CGSize(width:page.size.width*plan.scale,height:page.size.height*plan.scale)
        let cm=[whole.width,whole.height].map{String(Int(($0/mm(10)).rounded()))}.joined(separator:" × ")
        let paper=plan.turned ? CGSize(width:TreePlan.tilePaper.height,height:TreePlan.tilePaper.width):TreePlan.tilePaper
        let url=try target(name)
        let grey=Ink(0x777777),small=PrintType(size:8,serif:false)
        func put(_ text:String,_ l:PrintType,_ ink:Ink,_ box:CGRect,_ a:PrintAlign = .left) {
            words(text,l,a,ink).draw(with:box,options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
        }
        try UIGraphicsPDFRenderer(bounds:CGRect(origin:.zero,size:paper)).writePDF(to:url){r in
            let c=r.cgContext,inner=CGRect(origin:.zero,size:paper).insetBy(dx:edge,dy:edge)
            r.beginPage()
            put("Cách ghép \(plan.list.count) tờ A4",PrintType(size:20,weight:1),Ink(0x0b3b36),CGRect(x:edge*2,y:edge*2,width:paper.width-edge*4,height:40))
            put("Ghép xong được tấm \(cm) cm. In đúng 100%, không chọn “Vừa trang”. Cắt theo nét đứt ở cạnh phải và cạnh dưới của mỗi tờ, rồi dán đè lên mép 9 mm của tờ kế bên theo số hàng, số cột.",PrintType(size:11,serif:false,lead:3),Ink(0x22302c),CGRect(x:edge*2,y:edge*2+34,width:paper.width-edge*4,height:90))
            let area=CGRect(x:edge*2,y:edge*2+100,width:paper.width-edge*4,height:paper.height-edge*4-100)
            let k=min(area.width/whole.width,area.height/whole.height)
            c.saveGState();c.translateBy(x:area.midX-whole.width*k/2,y:area.minY);c.scaleBy(x:k,y:k)
            c.saveGState();c.clip(to:CGRect(origin:.zero,size:whole));c.scaleBy(x:plan.scale,y:plan.scale);draw(page,c,pictures,screen:k*2);c.restoreGState()
            for t in plan.list {
                let box=CGRect(origin:t.origin,size:inner.size).intersection(CGRect(origin:.zero,size:whole))
                c.setStrokeColor(UIColor.systemRed.cgColor);c.setLineWidth(0.8/k);c.stroke(box)
                put("\(t.row+1).\(t.column+1)",PrintType(size:13/k,weight:2,serif:false),Ink(0xc0271a),CGRect(x:box.minX+6/k,y:box.minY+4/k,width:90/k,height:30/k))
            }
            c.restoreGState()
            for (i,t) in plan.list.enumerated() {
                if Task.isCancelled {return}
                r.beginPage()
                c.saveGState();c.clip(to:inner);c.translateBy(x:edge-t.origin.x,y:edge-t.origin.y)
                c.clip(to:CGRect(origin:.zero,size:whole));c.scaleBy(x:plan.scale,y:plan.scale)
                draw(page,c,pictures,screen:nil);c.restoreGState()
                c.saveGState();c.setStrokeColor(color(grey).cgColor);c.setLineWidth(0.5);c.setLineDash(phase:0,lengths:[4,3])
                let right=inner.maxX-edge,bottom=inner.maxY-edge
                if t.column+1<plan.columns {c.move(to:CGPoint(x:right,y:0));c.addLine(to:CGPoint(x:right,y:inner.minY));c.move(to:CGPoint(x:right,y:inner.maxY));c.addLine(to:CGPoint(x:right,y:paper.height))}
                if t.row+1<plan.rows {c.move(to:CGPoint(x:0,y:bottom));c.addLine(to:CGPoint(x:inner.minX,y:bottom));c.move(to:CGPoint(x:inner.maxX,y:bottom));c.addLine(to:CGPoint(x:paper.width,y:bottom))}
                c.strokePath();c.restoreGState()
                put("Hàng \(t.row+1) · Cột \(t.column+1)",small,grey,CGRect(x:inner.minX,y:inner.maxY+6,width:200,height:14))
                progress(Double(i+1)/Double(plan.list.count))
            }
        }
        if Task.isCancelled {try? FileManager.default.removeItem(at:url);throw CancellationError()}
        return url
    }
    static func target(_ name:String,_ ext:String="pdf")throws->URL {
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("BanIn",isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
        let safe=name.components(separatedBy:CharacterSet(charactersIn:"/\\:?%*|\"<>\n")).joined(separator:" ").trimmingCharacters(in:.whitespaces)
        let url=folder.appendingPathComponent(safe.isEmpty ? "ViePN":String(safe.prefix(80))).appendingPathExtension(ext)
        try? FileManager.default.removeItem(at:url)
        return url
    }
}

/// One page on screen, drawn away from the main thread.
struct PrintSheetView:View {
    let page:PrintPage
    let pictures:PrintPictures
    /// Changes whenever the page has to be drawn again.
    let stamp:Int
    var pixels:CGFloat=900
    @State private var image:UIImage?
    var body:some View {
        ZStack {
            Color(red:0.98,green:0.965,blue:0.925)
            if let image=image {Image(uiImage:image).resizable().interpolation(.high)} else {ProgressView()}
        }.aspectRatio(page.size,contentMode:.fit)
        .task(id:stamp){
            let page=page,pictures=pictures,pixels=pixels
            let job=Task.detached(priority:.userInitiated){()->UIImage? in Task.isCancelled ? nil:PrintPainter.image(page,pictures,pixels:pixels)}
            let result=await withTaskCancellationHandler{await job.value} onCancel:{job.cancel()}
            if !Task.isCancelled,let result=result {image=result}
        }
    }
}
struct PrintFile:Identifiable {
    let url:URL
    var id:URL {url}
    var size:String {ByteCountFormatter.string(fromByteCount:Int64((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0),countStyle:.file)}
}
private struct PDFPages:UIViewRepresentable {
    let url:URL
    let sideways:Bool
    func makeUIView(context:Context)->PDFView {
        let v=PDFView()
        v.displayMode = .singlePageContinuous;v.displayDirection = .vertical
        v.backgroundColor=UIColor(white:0.35,alpha:1)
        v.document=PDFDocument(url:url);v.autoScales=true
        return v
    }
    func updateUIView(_ v:PDFView,context:Context) {}
}
/// The finished file, page by page, exactly as it will print.
struct PrintViewer:View {
    let file:PrintFile
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            PDFPages(url:file.url,sideways:false).ignoresSafeArea(edges:.bottom)
                .navigationTitle("Xem bản in").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}}
                    ToolbarItem(placement:.topBarTrailing){ShareLink(item:file.url){Label("Chia sẻ",systemImage:"square.and.arrow.up")}}
                }
        }
    }
}
/// Progress, then what can be done with the file. Shared by the book and the family tree.
struct PrintResult:View {
    let file:PrintFile
    let detail:String
    let open:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:12) {
                Image(systemName:"checkmark.seal.fill").font(.title2).foregroundStyle(jadeText)
                VStack(alignment:.leading,spacing:2) {
                    Text("Bản in đã sẵn sàng").font(.headline)
                    Text(detail+" · "+file.size).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            HStack(spacing:10) {
                Button("Xem",systemImage:"doc.text.magnifyingglass",action:open).buttonStyle(SoftAction(wide:true))
                ShareLink(item:file.url){Label("Gửi hoặc lưu",systemImage:"square.and.arrow.up")}.buttonStyle(SoftAction(wide:true))
            }
        }.frame(maxWidth:.infinity,alignment:.leading).tile()
    }
}
struct PrintProgress:View {
    let title:String
    let share:Double
    let cancel:()->Void
    var body:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {Text(title).font(.headline);Spacer();Text("\(Int(share*100))%").font(.headline.monospacedDigit())}
            ProgressView(value:min(1,share)).tint(vermilion)
            Button("Hủy",action:cancel).buttonStyle(SoftAction(tone:.red,wide:true))
        }.tile()
    }
}
/// Choice drawn as a small card, used for sizes and styles.
struct PrintChoice<Mark:View>:View {
    let title:String
    let note:String
    let on:Bool
    let action:()->Void
    @ViewBuilder let mark:Mark
    var body:some View {
        Button(action:action) {
            VStack(spacing:6) {
                mark.frame(height:50)
                Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }.padding(.horizontal,4).padding(.vertical,10).frame(maxWidth:.infinity)
            .background(on ? jadeText.opacity(0.13):.clear,in:RoundedRectangle(cornerRadius:15,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).stroke(on ? jadeText:Color.gray.opacity(0.25),lineWidth:on ? 1.6:1))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
    }
}
