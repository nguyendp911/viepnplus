import SwiftUI

enum PosterStickers {
    static let groups = ["Dễ thương","Con giáp","Ngày vui","Lễ hội","Kỷ niệm","Đời sống","Lịch Việt","Trang trí","Dấu Việt"]
    static let items: [(asset:String, title:String, group:Int)] = [
        ("","Tắt",-1),
        ("Decal1","Mèo nón lá",0),
        ("Decal2","Bánh chưng",0),
        ("Decal3","Trâu con",0),
        ("Decal4","Đèn lồng",0),
        ("Decal5","Hoa sen",0),
        ("Decal6","Thỏ ngọc",0),
        ("Decal7","Đầu lân",0),
        ("Decal8","Cà phê",0),
        ("Decal9","Lì xì",0),
        ("Rat","Tý",1),
        ("Buffalo","Sửu",1),
        ("Tiger","Dần",1),
        ("Cat","Mão",1),
        ("Dragon","Thìn",1),
        ("Snake","Tỵ",1),
        ("Horse","Ngọ",1),
        ("Goat","Mùi",1),
        ("Monkey","Thân",1),
        ("Rooster","Dậu",1),
        ("Dog","Tuất",1),
        ("Pig","Hợi",1),
        ("Ancestor","Gia tiên",2),
        ("Cake","Sinh nhật",2),
        ("Rings","Nhẫn cưới",2),
        ("Booking","Lịch hẹn",2),
        ("FullMoon","Trăng tròn",2),
        ("Crescent","Trăng non",2),
        ("Gift","Hộp quà",2),
        ("Bell","Chuông",2),
        ("Journal","Nhật ký",2),
        ("Tet","Tết",3),
        ("Lantern","Lồng đèn",3),
        ("Drum","Trống hội",3),
        ("Flag","Cờ Việt Nam",3),
        ("Carp","Cá chép",3),
        ("Christmas","Giáng sinh",3),
        ("DoanNgo","Đoan Ngọ",3),
        ("Rose","Hoa hồng",3),
        ("Vesak","Phật đản",3),
        ("Fireworks","Pháo hoa",4),
        ("Hearts","Trái tim",4),
        ("Tulips","Tulip",4),
        ("Palace","Dinh thự",4),
        ("Labour","Lao động",4),
        ("Kite","Cánh diều",4),
        ("Medal","Huy chương",4),
        ("AoDai","Áo dài",4),
        ("Teacher","Thầy cô",4),
        ("Tea","Trà",5),
        ("Shop","Cửa hàng",5),
        ("Shovel","Xẻng",5),
        ("House","Ngôi nhà",5),
        ("Car","Ô tô",5),
        ("Boat","Thuyền",5),
        ("Contract","Hợp đồng",5),
        ("Boxes","Thùng đồ",5),
        ("Scissors","Kéo",5),
        ("SolarDay","Ngày mới",6),
        ("Swap","Chuyển đổi",6),
        ("Span","Khoảng ngày",6),
        ("Bronze","Trống đồng",6),
        ("Compass","La bàn",6),
        ("Weather","Thời tiết",6),
        ("Destiny","Vận mệnh",6),
        ("Scroll","Cuộn giấy",6),
        ("Swallow","Chim én",6),
        ("Palette","Bảng màu",7),
        ("Frame","Khung tranh",7),
        ("Tiles","Ô lịch",7),
        ("Backup","Sao lưu",7),
        ("Archive","Hộp lưu trữ",7),
        ("Fan","Quạt",7),
        ("Watch","Đồng hồ",7),
        ("Bridge","Cầu",7),
        ("Pouch","Túi gấm",7),
        ("Coracle","Thuyền thúng",8),
        ("TetRoll","Bánh tét",8),
        ("Teapot","Ấm men lam",8),
        ("OldTown","Nhà phố cổ",8),
        ("Censer","Đỉnh đồng",8),
        ("Dragonfly","Chuồn chuồn",8),
        ("Parasol","Ô hoa sen",8),
        ("Locomotive","Tàu hỏa",8),
        ("LotusPod","Gương sen",8)
    ]
    static func valid(_ id:Int) -> Bool { id > 0 && items.indices.contains(id) }
}

struct StickerBar:View {
    @Binding var choice:Int
    @Binding var x:Double
    @Binding var y:Double
    @Binding var scale:Double
    @State private var group = 0
    private var ids:[Int] { [0] + PosterStickers.items.indices.filter { PosterStickers.items[$0].group == group } }
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text(PosterStickers.valid(choice) ? PosterStickers.items[choice].title : "Sticker").font(.subheadline.bold())
                Spacer()
                Picker("Bộ sticker",selection:$group) {
                    ForEach(PosterStickers.groups.indices,id:\.self) { i in Text(PosterStickers.groups[i]).tag(i) }
                }.pickerStyle(.menu)
            }.onAppear { if PosterStickers.valid(choice) { group = PosterStickers.items[choice].group } }
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(ids,id:\.self) { i in
                        Button { choice = i } label: {
                            Group {
                                if i == 0 { Image(systemName:"nosign").font(.title2) }
                                else { Image(PosterStickers.items[i].asset).resizable().scaledToFit() }
                            }.frame(width:48,height:48).padding(4)
                            .background(choice == i ? pine.opacity(0.2) : Color.clear,in:RoundedRectangle(cornerRadius:13))
                            .overlay(RoundedRectangle(cornerRadius:13).stroke(choice == i ? Porcelain.live : Color.clear,lineWidth:2))
                        }.buttonStyle(.plain).accessibilityLabel(PosterStickers.items[i].title).accessibilityAddTraits(i == choice ? .isSelected : [])
                    }
                }.padding(2)
            }.id(group)
            if choice != 0 {
                slider("Cỡ hình",$scale,0.10...0.46)
                slider("Ngang",$x,0...1)
                slider("Dọc",$y,0...1)
            }
        }
    }
    func slider(_ label:String,_ value:Binding<Double>,_ range:ClosedRange<Double>)->some View {
        HStack { Text(label).frame(width:72,alignment:.leading); Slider(value:value,in:range).accessibilityLabel(label) }.font(.subheadline)
    }
}

