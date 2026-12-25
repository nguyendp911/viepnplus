import SwiftUI

struct StickerBar:View {
    @Binding var choice:Int
    @Binding var x:Double
    @Binding var y:Double
    @Binding var scale:Double
    let labels = ["Tắt","Mèo nón lá","Bánh chưng","Trâu con","Đèn lồng","Hoa sen","Thỏ ngọc","Đầu lân","Cà phê","Lì xì"]
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            Text("Sticker  ·  "+labels[choice]).font(.subheadline.bold())
            ScrollView(.horizontal,showsIndicators:false) {
                HStack {
                    ForEach(0...9,id:\.self) { i in
                        Button { choice = i } label: {
                            Group {
                                if i == 0 { Image(systemName:"nosign").font(.title2) }
                                else { Image("Decal"+String(i)).resizable().scaledToFit() }
                            }.frame(width:48,height:48).padding(4)
                            .background(choice == i ? pine.opacity(0.2) : Color.clear,in:RoundedRectangle(cornerRadius:13))
                            .overlay(RoundedRectangle(cornerRadius:13).stroke(choice == i ? vermilion : Color.clear,lineWidth:2))
                        }.buttonStyle(.plain).accessibilityLabel(labels[i]).accessibilityAddTraits(i == choice ? .isSelected : [])
                    }
                }.padding(2)
            }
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

struct LunarPoster:View {
    let x:Day
    let w,h:CGFloat
    var body:some View {
        let unit = min(w,h)
        return VStack(spacing:0) {
            HStack {
                Text("ÂM LỊCH").tracking(2)
                Spacer()
                Text(weekdays[x.week]+"  •  "+x.label)
            }.font(.system(size:unit*0.052,weight:.semibold)).foregroundStyle(wheat)
            Spacer()
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:unit*0.02) {
                    Text((x.ld <= 10 ? "Mùng " : "Ngày ")+String(x.ld)).font(titleFace(unit*0.15))
                    Text("Tháng \(x.lm)"+(x.leap ? " nhuận" : "")+" · "+x.yearName).font(titleFace(unit*0.073)).foregroundStyle(wheat)
                }
                Spacer()
                Image(x.sign).resizable().scaledToFit().frame(width:unit*0.25,height:unit*0.25).shadow(color:.black.opacity(0.34),radius:4,y:3)
            }
            Spacer()
            Rectangle().fill(wheat.opacity(0.55)).frame(height:1)
            Spacer()
            HStack {
                Text("Ngày "+x.name)
                Spacer()
                Text("Tháng "+x.monthName)
            }
            Spacer()
            HStack {
                Text(x.term)
                Spacer()
                Text("Trực "+x.duty+"  ·  "+(x.lucky ? "Hoàng đạo" : "Hắc đạo"))
            }
            Spacer()
            Text("Giờ tốt  ·  "+x.hourNames).foregroundStyle(wheat).bold()
            if !x.holiday.isEmpty {
                Spacer()
                Text(x.holiday).font(titleFace(unit*0.058))
            }
        }.font(.system(size:unit*0.052,weight:.medium)).frame(width:w*0.88,height:h*0.85)
    }
}