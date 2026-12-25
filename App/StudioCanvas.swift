import SwiftUI
import PhotosUI
import Photos
import Vision
import CoreImage

struct StudioLayer:Identifiable,Codable,Equatable {
    var id=UUID()
    var glyph:String?
    var words=""
    var art=0
    var photo:Data?
    var finish=0
    var font=0
    var effect=0
    var x=0.5,y=0.39,size=0.32,angle=0.0
}
struct StudioWork:Codable,Identifiable,Equatable {
    var id=UUID()
    var backdrop=0
    var frame=0
    var day=Day.today.id
    var layers:[StudioLayer]=[]
    static func preset(_ i:Int)->Self {
        let sign=i%12
        let name=animals[sign]
        let sticker=StudioLayer(art:10+sign,finish:i%7,x:[0.27,0.5,0.73][i%3],y:0.35,size:0.31,angle:Double(i%5-2)*5)
        let title=StudioLayer(words:name+" · "+["An yên","Bình an","Phát tài","Đón xuân","Như ý","Lộc về","May mắn","Vững vàng","Hạnh phúc","Thịnh vượng"][i/12],font:i%50,effect:i%5,y:0.50,size:0.81)
        return Self(backdrop:i*17%300,frame:1+i%30,layers:[sticker,title])
    }
}
enum Wordshelf {
    static let start = ["Hôm nay","Sáng nay","Ngày mai","Mùa xuân này","Giữa phố đông","Bên khung cửa","Trên đường về","Giữa tháng năm","Lúc bình minh","Sau cơn mưa","Khi nắng lên","Khi lòng mỏi","Giữa đổi thay","Mỗi sớm mai","Trong năm mới","Trên hành trình này","Cuối một ngày","Giữa dòng đời","Khi gió về","Giữa ngày bận rộn","Mỗi cuối tuần","Trong phút lặng","Khi hoa nở","Đầu tháng mới","Mùa này"]
    static let end = ["mình mỉm cười","hãy thở thật sâu","mình cùng cố gắng","đừng quên yêu mình","bình an sẽ đến","mình bước tiếp","hãy cứ ước mơ","ta về nhà nhé","niềm vui ở đây","mình sống chậm lại","hãy tin chính mình","mình chọn dịu dàng","ta lại bắt đầu","bạn cứ là bạn","mình cùng tỏa sáng","nhớ gọi về nhà","ta cùng đi xa","mình trân trọng nhau","hạnh phúc ở gần","hãy ôm người thương","mình học điều mới","ta giữ lòng trong","mình biết ơn đời","lắng nghe tim mình","ta trao nụ cười","để buồn trôi qua","hãy mở lòng ra","mình sẽ làm được","ta dành giờ cho nhau","mong bạn an yên","ta cứ thong dong","mình dám khác đi","ta gieo hy vọng","bước nhỏ cũng quý","mình thôi vội vã","hãy nhìn trời xanh","ta nhẹ lòng hơn","mình vẽ tương lai","hãy thương nhiều hơn","ta còn có nhau"]
    static let styles = ["Sương mai","Kim loại","Neon","Đổ bóng","Viền mực"]
    static func font(_ i:Int,_ size:CGFloat)->Font {
        if i<16 {return Lettering.font(i,size)}
        let weights:[Font.Weight]=[.ultraLight,.thin,.light,.regular,.medium,.semibold,.bold,.heavy,.black]
        let designs:[Font.Design]=[.default,.serif,.rounded,.monospaced]
        let face=Font.system(size:size,weight:weights[(i-16)%9],design:designs[(i-16)/9])
        return i%2==0 ? face.italic() : face
    }
}

struct StudioBackground:View {
    let index:Int
    var body:some View {
        if index >= 300 {
            PaperScene(id:4+PaperScene.designs.count+(index-300))
        } else { tinted }
    }
    private var tinted:some View {
        let set=index/15
        let base=Color(hue:Double(set)/20,saturation:0.52,brightness:0.34)
        return ZStack {
            PaperScene(id:4+index%15).hueRotation(.degrees(Double(set)*18))
            Canvas {ctx,size in
                let w=size.width,h=size.height
                for i in 0..<(6+set) {
                    let z=Double(i)/Double(6+set)
                    let x=w*(0.5+0.56*cos(z*Double.pi*2)),y=h*(0.52+0.46*sin(z*Double.pi*2))
                    let r=w*0.14
                    let circle=Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
                    ctx.stroke(circle,with:.color(.white.opacity(0.17)),lineWidth:max(0.4,w*0.002))
                }
            }
            LinearGradient(colors:[base.opacity(0.6),.clear,base.opacity(0.52)],startPoint:.top,endPoint:.bottom)
        }.clipped()
    }
}
struct LayerArt:View {
    let layer:StudioLayer
    let width:CGFloat
    var body:some View {
        Group {
            if let symbol=layer.glyph {RaisedGlyph(symbol:symbol,side:width)}
            else if let bytes=layer.photo,let im=UIImage(data:bytes){
                Image(uiImage:im).resizable().scaledToFit().frame(width:width,height:width)
            } else if PosterStickers.valid(layer.art) {
                ZStack {
                    if layer.finish>0 {
                        let tint = [Color.clear,wheat,.mint,.pink,.cyan,.indigo,.orange][layer.finish]
                        RoundedRectangle(cornerRadius:width*(layer.finish%2==0 ? 0.48:0.22))
                            .fill(LinearGradient(colors:[.white,tint,tint.opacity(0.4)],startPoint:.topLeading,endPoint:.bottomTrailing))
                            .overlay(RoundedRectangle(cornerRadius:width*(layer.finish%2==0 ? 0.48:0.22)).stroke(.white.opacity(0.84),lineWidth:width*0.02))
                            .rotationEffect(.degrees(Double(layer.finish-3)*6))
                    }
                    Image(PosterStickers.items[layer.art].asset).resizable().scaledToFit().padding(layer.finish==0 ? 0 : width*0.08)
                }.frame(width:width,height:width).shadow(color:.black.opacity(0.26),radius:width*0.05,y:width*0.04)
            } else {
                let colors:[[Color]]=[[.white,.mint],[.yellow,.white,.orange,wheat],[.white,.cyan],[.white,.white],[wheat,.white]]
                Text(layer.words).font(Wordshelf.font(layer.font,width*0.14)).lineLimit(3).minimumScaleFactor(0.35)
                    .multilineTextAlignment(.center).frame(width:width)
                    .foregroundStyle(LinearGradient(colors:colors[layer.effect],startPoint:.top,endPoint:.bottom))
                    .shadow(color:layer.effect==2 ? .cyan : .black.opacity(0.7),radius:layer.effect==2 ? 9:1,y:layer.effect==3 ? 5:1)
                    .shadow(color:layer.effect==4 ? .black : .clear,radius:0,x:-1,y:-1)
                    .shadow(color:layer.effect==4 ? .black : .clear,radius:0,x:1,y:1)
            }
        }
    }
}

struct StudioPage:View {
    let work:StudioWork
    var active:UUID?
    var change:((StudioLayer)->Void)?
    var body:some View {
        GeometryReader { geo in
            let w=geo.size.width,h=geo.size.height
            ZStack {
                StudioBackground(index:work.backdrop)
                if work.frame>0 {
                    let f=work.frame-1
                    let color=[pine,vermilion,Color.indigo,.purple,.brown,.blue][f/5]
                    let radius=w*Double(f%5+1)*0.026
                    let d=Day(work.day)
                    VStack(spacing:h*0.009) {
                        Text(weekdays[d.week].uppercased()).font(.system(size:w*0.04,weight:.bold))
                        Text(d.label).font(titleFace(w*0.085))
                        Text("Âm "+d.lunar+" · "+d.name).font(.system(size:w*0.04))
                    }.foregroundStyle(.white).padding(w*0.04).frame(width:w*(0.70+Double(f%5)*0.045))
                        .background(color.opacity(0.82),in:RoundedRectangle(cornerRadius:radius))
                        .overlay(RoundedRectangle(cornerRadius:radius).stroke(wheat,lineWidth:w*0.004))
                        .position(x:w*0.5,y:h*0.74)
                }
                ForEach(work.layers){ layer in
                    EditablePiece(layer:layer,area:geo.size,selected:active==layer.id,change:change)
                }
            }.frame(width:w,height:h).clipped()
        }
    }
}
private struct EditablePiece:View {
    let layer:StudioLayer
    let area:CGSize
    let selected:Bool
    let change:((StudioLayer)->Void)?
    @GestureState private var drag=CGSize.zero
    @GestureState private var scale:CGFloat=1
    @GestureState private var rotation=Angle.zero
    var body:some View {
        let move=DragGesture(minimumDistance:3,coordinateSpace:.global).updating($drag){v,s,_ in s=v.translation}
        let zoom=MagnificationGesture().updating($scale){v,s,_ in s=v}
        let turn=RotationGesture().updating($rotation){v,s,_ in s=v}
        let gesture=move.simultaneously(with:zoom).simultaneously(with:turn).onEnded{ value in
            var copy=layer
            let delta=value.first?.first?.translation ?? .zero
            copy.x=min(0.98,max(0.02,copy.x+delta.width/max(area.width,1)))
            copy.y=min(0.98,max(0.02,copy.y+delta.height/max(area.height,1)))
            copy.size=min(1.5,max(0.06,copy.size*(value.first?.second ?? 1)))
            copy.angle += value.second?.degrees ?? 0
            change?(copy)
        }
        LayerArt(layer:layer,width:area.width*layer.size)
            .overlay(Rectangle().stroke(.white.opacity(selected ? 0.72:0),style:StrokeStyle(lineWidth:1,dash:[4,3])))
            .contentShape(Rectangle()).scaleEffect(scale).rotationEffect(.degrees(layer.angle+rotation.degrees))
            .onTapGesture{change?(layer)}.gesture(gesture)
            .position(x:area.width*layer.x+drag.width,y:area.height*layer.y+drag.height)
    }
}
