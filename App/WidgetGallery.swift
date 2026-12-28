import SwiftUI
import WidgetKit

struct WidgetSample:View {
    let kind:CardKind
    let day:Day
    let family:WidgetFamily
    var theme:Int
    var scene = "TrangAn"
    var body:some View {
        let tile = WidgetCard(kind:kind,x:day,family:family,theme:theme,landscape:scene,
                              target:Day(day.id+12),event:"Sinh nhật mẹ",location:"Hà Nội",
                              forecast:"24°C · Nắng nhẹ",navigation:kind == .month ? header : nil,today:day)
        tile.background {tile.canvas}
            .clipShape(RoundedRectangle(cornerRadius:23,style:.continuous))
            .shadow(color:.black.opacity(0.13),radius:5,y:3)
            .allowsHitTesting(false)
    }
    var header:AnyView {
        AnyView(HStack {
            Image(systemName:"chevron.left")
            Spacer()
            Text("Tháng \(day.m) · "+String(day.y))
            Spacer()
            Image(systemName:"chevron.right")
        }.font(.system(size:15,weight:.bold,design:.rounded)))
    }
}

struct WidgetGallery:View {
    let day:Day
    @State private var scenes=true
    @State var kind:CardKind = .day
    @State var theme = 0
    @State var picture = 0
    let themes = ["Theo tranh","Giấy ngà","Sơn son","Trăng chàm","Ngọc bích"]
    var appearance:Int {kind.dedicated ? kind.defaultTheme : theme}
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                Picker("Bộ sưu tập",selection:$scenes) {
                    Text("Bộ 3D").tag(true)
                    Text("Cổ điển & khóa").tag(false)
                }.pickerStyle(.segmented)
                if scenes {
                    DeskGallery(day:day.safe)
                } else { classic }
            }.padding(.horizontal,17).padding(.bottom,24)
        }.paper().navigationTitle("Kho widget").navigationBarTitleDisplayMode(.inline)
    }
    private var classic:some View {
        VStack(alignment:.leading,spacing:16) {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(CardKind.allCases) { k in
                            Button {
                                kind = k
                                theme = k.defaultTheme
                            } label:{
                                Text(k.title).font(.subheadline.bold()).padding(.horizontal,14).frame(height:38)
                                    .foregroundStyle(k == kind ? Color.white : Color.primary)
                                    .background(k == kind ? pine : Color.secondary.opacity(0.10),in:Capsule())
                            }.buttonStyle(.plain).accessibilityAddTraits(k == kind ? .isSelected : [])
                        }
                    }
                }
                if !kind.dedicated {
                    HStack {
                        Picker("Phong cách",selection:$theme) {
                            ForEach(themes.indices,id:\.self){i in Text(themes[i]).tag(i)}
                        }.labelsHidden().tint(.primary)
                        Spacer()
                        if theme == 0 && kind != .tet {
                            Picker("Tranh",selection:$picture) {
                                ForEach(places.indices,id:\.self) { i in Text(places[i]).tag(i) }
                            }.labelsHidden().tint(.primary)
                        }
                    }.font(.subheadline.bold())
                }
                sample(.systemMedium).aspectRatio(2.13,contentMode:.fit)
                HStack(spacing:13) {
                    sample(.systemSmall).aspectRatio(1,contentMode:.fit).frame(maxWidth:.infinity)
                    VStack(alignment:.leading,spacing:9) {
                        Text(kind.dedicated ? kind.title : "Lịch Việt").font(titleFace(19))
                        Text(kind.dedicated ? "Chọn đúng tên này khi thêm tiện ích." : "Giữ widget → Sửa tiện ích → "+kind.title+" → "+themes[theme]+".").font(.footnote).foregroundStyle(.secondary)
                        if kind == .weather || kind == .target {Text("Dữ liệu minh họa").font(.caption.bold())}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
                if kind == .hours {
                    Text("Có thể thêm riêng tiện ích Sáu giờ hoàng đạo với nền Ngọc bích.").font(.footnote).foregroundStyle(.secondary)
                }
                Text("Màn hình khóa").font(titleFace(19))
                HStack(spacing:16) {
                    LockMini(x:day,kind:kind,family:.accessoryRectangular,target:Day(day.id+12),event:"Sinh nhật mẹ",weather:"24°C · Nắng nhẹ").frame(width:150,height:55)
                    LockMini(x:day,kind:kind,family:.accessoryCircular,target:Day(day.id+12),event:"Sinh nhật mẹ",weather:"24°C · Nắng nhẹ").frame(width:54,height:54)
                }.foregroundStyle(.white).padding(13).frame(maxWidth:.infinity)
                    .background(pine.gradient,in:RoundedRectangle(cornerRadius:20))
                Text("Cỡ lớn").font(titleFace(19))
                sample(.systemLarge).aspectRatio(0.96,contentMode:.fit)
                Text("Đây là bản xem thử. Để thêm widget, nhấn giữ màn hình chính hoặc màn hình khóa, chọn thêm tiện ích và tìm ViePN Plus. Màu và kích thước có thể thay đổi theo cài đặt iOS.").font(.footnote).foregroundStyle(.secondary)
        }
    }
    func sample(_ family:WidgetFamily)->some View {
        WidgetSample(kind:kind,day:day,family:family,theme:appearance,scene:landscapes[picture])
    }
}

#if targetEnvironment(simulator)
struct WidgetProof:View {
    let day:Day
    let index:Int
    func pair(_ a:CardKind,_ b:CardKind,_ left:Int,_ right:Int)->some View {
        HStack(spacing:16) {
            tile(a,.systemSmall,left)
            tile(b,.systemSmall,right)
        }.frame(width:344,height:164)
    }
    func tile(_ k:CardKind,_ f:WidgetFamily,_ theme:Int)->some View {
        WidgetSample(kind:k,day:day,family:f,theme:theme,scene:index == 0 ? "HoiAn" : "Rice")
            .frame(width:f == .systemSmall ? 164 : 344,height:f == .systemLarge ? 360 : 164)
    }
    var body:some View {
        VStack(spacing:16) {
            if index == 0 {
                tile(.day,.systemMedium,0)
                pair(.lunar,.moon,1,3)
                tile(.tet,.systemMedium,0)
                tile(.hours,.systemMedium,4)
            } else if index == 1 {
                tile(.month,.systemLarge,1)
                pair(.season,.animal,4,1)
                tile(.week,.systemMedium,2)
            } else if index == 2 {
                tile(.lunar,.systemLarge,1)
                pair(.target,.weather,2,0)
                tile(.proverb,.systemMedium,3)
            } else {
                ForEach([CardKind.lunar,.day,.season,.animal,.moon,.hours,.tet,.week],id:\.self) { k in
                    HStack(spacing:22) {
                        LockMini(x:day,kind:k,family:.accessoryRectangular).frame(width:154,height:58)
                        LockMini(x:day,kind:k,family:.accessoryCircular).frame(width:56,height:56)
                    }.frame(width:344,height:72)
                }.foregroundStyle(.white)
            }
        }.padding(18).background(index == 3 ? pine : Color(red:0.945,green:0.926,blue:0.875))
    }
}
@MainActor func exportWidgetProofs() {
    let required=DeskKind.allCases.map(\.art)+["DeskBrass"]
    for name in required {precondition(UIImage(named:name) != nil,"Missing "+name)}
    for name in AtelierStyle.art + (0..<9).map({"Folk"+String($0)}) + ["AtGift","AtBloom","AtSand"] {
        precondition(UIImage(named:name) != nil,"Missing "+name)
    }
    for i in 0..<10 {
        autoreleasepool {
            let sample=i<4 ? AnyView(WidgetProof(day:.today,index:i)) : i<7 ? AnyView(DeskSheet(index:i,day:.today)) : AnyView(AtelierProof(sheet:i))
            let renderer = ImageRenderer(content:sample.environment(\.locale,Locale(identifier:"vi_VN")))
            renderer.scale = 2
            let out = URL.documentsDirectory.appendingPathComponent("Widget-\(i).png")
            try? renderer.uiImage?.pngData()?.write(to:out)
        }
    }
}
#endif
