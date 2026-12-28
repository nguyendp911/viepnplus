import SwiftUI
import WidgetKit

struct DeskSample:View {
    let kind:DeskKind
    let day:Day
    let family:WidgetFamily
    var body:some View {
        let model=DeskModel(kind:kind,today:day,hour:vn.component(.hour,from:Date()),
            person:"Sinh nhật mẹ",birth:Day(day.id+12).shift(-480))
        let tile=DeskScene(model:model,family:family)
        tile.background {tile.background}
            .clipShape(RoundedRectangle(cornerRadius:family == .systemSmall ? 21:24,style:.continuous))
            .shadow(color:.black.opacity(0.14),radius:6,y:4)
            .allowsHitTesting(false)
    }
}

struct DeskGallery:View {
    let day:Day
    @State private var size=0
    @State private var selection:DeskKind?
    @Environment(\.dynamicTypeSize) private var type
    private var family:WidgetFamily {size==0 ? .systemSmall:size==1 ? .systemMedium:.systemLarge}
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            AtelierLink()
            Text("Tiểu cảnh 3D").font(titleFace(26))
            Text("9 mẫu cho màn hình chính. Chạm vào một mẫu để xem cách cài.").font(.subheadline).foregroundStyle(.secondary)
            Picker("Kích thước",selection:$size) {
                Text("Nhỏ").tag(0)
                Text("Vừa").tag(1)
                Text("Lớn").tag(2)
            }.pickerStyle(.segmented)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:size==0 && !type.isAccessibilitySize ? 2:1),spacing:20) {
                ForEach(DeskKind.allCases){kind in
                    Button {selection=kind} label:{
                        VStack(alignment:.leading,spacing:8) {
                            DeskSample(kind:kind,day:day,family:family)
                                .aspectRatio(size==0 ? 1:size==1 ? 2.13:0.96,contentMode:.fit)
                                .frame(maxWidth:size==0 ? 195:.infinity)
                            HStack(spacing:4) {
                                Text(kind.title).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.76)
                                Spacer(minLength:0)
                                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                            }.padding(.horizontal,3)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(kind.title+" 3D").accessibilityHint("Xem các cỡ và cách thêm widget")
                }
            }
            Text("Mẫu sinh nhật dùng dữ liệu minh họa. Để thấy đủ màu và ánh sáng, hãy chọn kiểu biểu tượng mặc định trên iPhone.").font(.footnote).foregroundStyle(.secondary)
        }.sheet(item:$selection){kind in
            NavigationStack {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        DeskSample(kind:kind,day:day,family:.systemMedium).aspectRatio(2.13,contentMode:.fit)
                        Text(kind.guide)
                        if kind == .birthday {
                            Text("Ví dụ minh họa. Ngày sinh 29/2 được tính vào 28/2 trong năm thường.").font(.footnote).foregroundStyle(.secondary)
                        }
                        Text("Thêm vào màn hình chính").font(titleFace(21))
                        Text("1. Nhấn giữ vùng trống trên màn hình chính, rồi chọn thêm tiện ích.")
                        Text("2. Tìm ViePN Plus hoặc Lịch Việt.")
                        Text("3. Vuốt đến “"+kind.title+" 3D”, chọn kích thước rồi nhấn Thêm tiện ích.")
                        Text("Cỡ nhỏ").font(titleFace(19))
                        DeskSample(kind:kind,day:day,family:.systemSmall).frame(width:162,height:162)
                        Text("Cỡ lớn").font(titleFace(19))
                        DeskSample(kind:kind,day:day,family:.systemLarge).aspectRatio(0.96,contentMode:.fit)
                    }.padding(18)
                }.paper().navigationTitle(kind.title+" 3D").navigationBarTitleDisplayMode(.inline)
                    .toolbar {ToolbarItem(placement:.confirmationAction){Button("Đóng"){selection=nil}}}
            }
        }
    }
}

#if targetEnvironment(simulator)
struct DeskSheet:View {
    let index:Int
    let day:Day
    var family:WidgetFamily {index==4 ? .systemSmall:index==5 ? .systemMedium:.systemLarge}
    var columns:Int {index==5 ? 2:3}
    var body:some View {
        let items=DeskKind.allCases
        return VStack(alignment:.leading,spacing:16){
            ForEach(0..<((items.count+columns-1)/columns),id:\.self){row in
                HStack(spacing:16){
                    ForEach(0..<columns,id:\.self){column in
                        let i=row*columns+column
                        if i<items.count {
                            DeskSample(kind:items[i],day:day,family:family)
                                .frame(width:index==4 ? 158:338,height:index==6 ? 350:158)
                        }
                    }
                }
            }
        }.padding(18).background(Color(red:0.94,green:0.92,blue:0.87))
    }
}
#endif
