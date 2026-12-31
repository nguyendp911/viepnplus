import SwiftUI

let cols = Array(repeating:GridItem(.flexible(),spacing:3),count:7)
let vermilion = Color(red:0.76,green:0.21,blue:0.115)
var pine:Color {
    switch UserDefaults.standard.integer(forKey:"world.theme") {
    case 1:return Color(red:0.02,green:0.34,blue:0.31)
    case 2:return Color(red:0.40,green:0.20,blue:0.06)
    case 3:return Color(red:0.24,green:0.15,blue:0.43)
    default:return Color(red:0.045,green:0.25,blue:0.23)
    }
}
let wheat = Color(red:1,green:0.88,blue:0.61)
func titleFace(_ size:CGFloat)->Font { .system(size:size,weight:.semibold,design:.serif) }

struct SceneCard:View {
    let x:Day
    @Environment(\.accessibilityReduceMotion) var reduced
    @AppStorage("motion") var motion = true
    @Environment(\.scenePhase) private var phase
    @EffectOn(.petals) private var petals
    @AppStorage("landscape") var choice = 0
    @AppStorage("wall") var wall = Data()
    var index:Int { choice==0 ? x.scene : choice-1 }
    var body:some View {
        ZStack {
            GeometryReader { g in
                Group {
                    if let photo = UIImage(data:wall) { Image(uiImage:photo).resizable() }
                    else { Image(landscapes[index]).resizable() }
                }.scaledToFill().frame(width:g.size.width,height:g.size.height,alignment:.center)
                    .offset(y:wall.isEmpty ? -g.size.width*0.27 : 0).clipped()
                    .id(index).transition(.opacity)
            }
            LinearGradient(colors:[pine.opacity(0.83),pine.opacity(0.33),.clear],startPoint:.leading,endPoint:.trailing)
            LinearGradient(colors:[.clear,.black.opacity(0.48)],startPoint:.center,endPoint:.bottom)
            if petals && phase == .active {BlossomScene().allowsHitTesting(false).accessibilityHidden(true)}
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Text(weekdays[x.week].uppercased()).tracking(2.4).font(.caption.bold())
                    Spacer()
                    Text(x.term).font(.caption.weight(.semibold)).padding(.horizontal,11).padding(.vertical,6).background(pine.opacity(0.8),in:Capsule())
                }
                Text(String(x.d)).font(.system(size:100,weight:.medium,design:.serif)).tracking(-4).contentTransition(.numericText())
                Text("Tháng \(x.m) · "+String(x.y)).font(titleFace(21))
                Spacer()
                HStack(alignment:.bottom) {
                    VStack(alignment:.leading,spacing:4) {
                        Text("ÂM LỊCH").tracking(1.7).font(.caption2.bold()).foregroundStyle(wheat)
                        Text(x.lunar+" · "+x.yearName).font(.headline)
                    }
                    Spacer()
                    if wall.isEmpty { Label(places[index],systemImage:"mappin").font(.caption.weight(.medium)).labelStyle(.titleAndIcon) }
                }
            }.foregroundStyle(.white).padding(19).lineLimit(1).minimumScaleFactor(0.7)
        }.frame(height:271).clipShape(RoundedRectangle(cornerRadius:25,style:.continuous))
        .slab(in:RoundedRectangle(cornerRadius:25,style:.continuous),depth:5)
        .animation(motion && !reduced ? .easeInOut(duration:0.45) : nil,value:x.id)
    }
}
struct DateStrip:View {
    @EnvironmentObject var b:Book
    let x:Day
    var body:some View {
        HStack(spacing:6) {
            ForEach(0..<7,id:\.self) { n in
                let a = Day(x.id-x.week+n)
                Button { b.day = a } label:{
                    VStack(spacing:4) {
                        Text(n==6 ? "CN" : "T\(n+2)").font(.caption2.bold()).opacity(0.8)
                        Text(String(a.d)).font(titleFace(20))
                        Circle().fill(a==Day.today || a.festival != nil ? (x==a ? wheat : vermilion) : .clear).frame(width:5,height:5)
                    }.frame(maxWidth:.infinity).padding(.vertical,7)
                    .foregroundStyle(x==a ? Color.white : n==6 ? Porcelain.red : Color.primary)
                    .slab(in:RoundedRectangle(cornerRadius:14,style:.continuous),tone:x==a ? vermilion:nil,depth:4,soft:false)
                }.disabled(!Day.range.contains(a.id)).accessibilityLabel(weekdays[n]+" "+a.label).accessibilityAddTraits(x==a ? .isSelected:[])
            }
        }.buttonStyle(PressDepth())
    }
}
struct ArtRow:View {
    let art:String
    let title:String
    var subtitle:String = ""
    var body:some View {
        HStack(spacing:13) {
            PrintMark(art,51)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.headline).foregroundStyle(.primary)
                if !subtitle.isEmpty {Text(subtitle).font(.subheadline).foregroundStyle(Porcelain.quiet)}
            }.multilineTextAlignment(.leading)
            Spacer(minLength:0)
        }.contentShape(Rectangle())
    }
}
struct Gallery:View {
    @Environment(\.dismiss) var dismiss
    @AppStorage("landscape") var choice = 0
    @AppStorage("wall") var wall = Data()
    var body:some View {
        ScrollView {
            VStack(spacing:14) {
                Button {choice = 0;wall = Data();dismiss()} label:{
                    ArtRow(art:"Tiles",title:"Đổi tranh theo ngày",subtitle:"Tràng An, Hội An và Mù Cang Chải").tile()
                }.buttonStyle(PressDepth())
                ForEach(0..<3,id:\.self){ i in
                    Button {choice = i+1;wall = Data();dismiss()} label:{
                        Color.clear.frame(height:153).background{Image(landscapes[i]).resizable().scaledToFill()}.clipped()
                            .overlay(alignment:.bottomLeading){Text(places[i]).font(titleFace(21)).padding(13).foregroundStyle(.white).background(pine.opacity(0.85),in:RoundedRectangle(cornerRadius:16)).padding(8)}
                            .clipShape(RoundedRectangle(cornerRadius:22,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:22,style:.continuous),depth:5)
                    }
                }
            }.pageEdge()
        }.paper().navigationTitle("Tranh quê hương")
    }
}
