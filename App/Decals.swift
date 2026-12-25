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

