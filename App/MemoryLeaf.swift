import SwiftUI

struct MemoryLeaf {
    let photo:UIImage
    let age:LeafAge

    private var colors:[Color] {
        let hex:[Int]
        switch age {
        case .spring:hex=[0xf4ff98,0xa2db32,0x378339]
        case .green:hex=[0xcdf7a1,0x44bd78,0x065847]
        case .gold:hex=[0xfff4a0,0xffcc24,0xb66b0c]
        case .amber:hex=[0xffd37a,0xff842b,0xa92e0c]
        case .copper:hex=[0xf0a66c,0xb54125,0x66241b]
        }
        return hex.map{n in Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)}
    }
    // Tip high right, stem low left. The portrait remains upright inside the blade.
    private static let blade:Path = {
        var p=Path()
        p.move(to:CGPoint(x:-36,y:29))
        p.addCurve(to:CGPoint(x:9,y:-34),control1:CGPoint(x:-56,y:-3),control2:CGPoint(x:-26,y:-34))
        p.addQuadCurve(to:CGPoint(x:47,y:-44),control:CGPoint(x:36,y:-35))
        p.addCurve(to:CGPoint(x:-36,y:29),control1:CGPoint(x:47,y:4),control2:CGPoint(x:27,y:61))
        p.closeSubpath()
        return p
    }()
    private static let stem:Path = {
        var s=Path()
        s.move(to:CGPoint(x:-50,y:44))
        s.addQuadCurve(to:CGPoint(x:-23,y:21),control:CGPoint(x:-46,y:34))
        return s
    }()
    private static let veins:Path = {
        var p=Path()
        p.move(to:CGPoint(x:14,y:-16))
        p.addQuadCurve(to:CGPoint(x:45,y:-41),control:CGPoint(x:34,y:-29))
        p.move(to:CGPoint(x:31,y:-29))
        p.addLine(to:CGPoint(x:32,y:-19))
        p.move(to:CGPoint(x:34,y:-31))
        p.addLine(to:CGPoint(x:25,y:-32))
        p.move(to:CGPoint(x:-36,y:29))
        p.addLine(to:CGPoint(x:-34,y:13))
        p.move(to:CGPoint(x:-36,y:29))
        p.addLine(to:CGPoint(x:-17,y:31))
        return p
    }()
    func draw(_ context:GraphicsContext,x:CGFloat,y:CGFloat,size:CGFloat,angle:Double,alpha:Double,tilt:CGFloat=1) {
        guard alpha>0,photo.size.width>0,photo.size.height>0 else{return}
        var layer=context
        layer.opacity=min(1,alpha)
        layer.translateBy(x:x,y:y)
        layer.rotate(by:.degrees(angle))
        layer.scaleBy(x:size*tilt/100,y:size/100)
        let palette=colors
        let leaf=Self.blade
        var shade=layer
        shade.translateBy(x:1,y:4)
        shade.fill(leaf,with:.color(.black.opacity(0.18)))
        layer.stroke(Self.stem,with:.color(palette[2]),style:StrokeStyle(lineWidth:4,lineCap:.round))
        layer.fill(leaf,with:.linearGradient(Gradient(colors:palette),startPoint:CGPoint(x:8,y:-44),endPoint:CGPoint(x:-4,y:40)))
        layer.stroke(leaf,with:.color(.white.opacity(0.64)),lineWidth:1.6)
        layer.stroke(Self.veins,with:.color(palette[2].opacity(0.74)),lineWidth:1.7)
        let inset=leaf.applying(CGAffineTransform(scaleX:0.79,y:0.79))
        var picture=layer
        picture.clip(to:inset)
        let scale=78/max(1,min(photo.size.width,photo.size.height))
        let w=photo.size.width*scale,h=photo.size.height*scale
        picture.draw(Image(uiImage:photo),in:CGRect(x:-w/2,y:-h/2,width:w,height:h))
        layer.stroke(inset,with:.color(.white.opacity(0.9)),lineWidth:1.8)
    }
}

struct LeafGuide:View {
    let photo:UIImage?
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:12){
                    Text("Màu viền đổi dần theo ngày chụp của ảnh hoặc ngày quay video.").font(.subheadline)
                    ForEach(LeafAge.allCases,id:\.rawValue){age in
                        HStack(spacing:14){
                            Canvas {context,size in
                                if let image=photo ?? UIImage(named:"Brocade") {
                                    MemoryLeaf(photo:image,age:age).draw(context,x:size.width/2,y:size.height/2,size:64,angle:0,alpha:1)
                                }
                            }.frame(width:68,height:63)
                            VStack(alignment:.leading,spacing:4){
                                Text(age.label).font(.headline)
                                Text(age.range).font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                            Spacer()
                        }.tile(8)
                    }
                    Text("Nếu thiếu ngày chụp, cây dùng ngày thêm vào album. Bạn có thể mở ảnh hoặc video, sửa Ngày kỷ niệm rồi lưu để đổi màu lá.").font(.footnote).foregroundStyle(Porcelain.quiet)
                }.pageEdge()
            }.paper().navigationTitle("Màu lá kỷ niệm").navigationBarTitleDisplayMode(.inline)
            .toolbar {Button("Đóng"){dismiss()}}
        }
    }
}
