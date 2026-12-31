import SwiftUI

/// A piece of the ground with two blocks on it.
struct CraftSwatch:View {
    let style:CraftStyle
    var body:some View {
        Canvas {c,z in
            var q=c
            q.scaleBy(x:z.width/56,y:z.width/56)
            let s=style.skin,pen=CraftPen(c:q,s:s,mono:false)
            pen.ground(CGSize(width:56,height:56*z.height/z.width),0.8)
            pen.slab(9,11,22,24,6,s.tile(1),4)
            pen.slab(25,20,22,24,6,s.accent,4)
        }.accessibilityHidden(true)
    }
}
/// The twelve styles in a row, after the choices that are not a style.
struct CraftSwatches:View {
    @Binding var choice:Int
    var first:[(Int,String,String)]=[]
    private func cell<Icon:View>(_ id:Int,_ title:String,@ViewBuilder _ icon:()->Icon)->some View {
        let on=choice==id
        return Button {
            Feel.tick()
            choice=id
        } label:{
            VStack(spacing:6) {
                icon().frame(width:58,height:58).clipShape(RoundedRectangle(cornerRadius:15,style:.continuous))
                    .padding(3).overlay {RoundedRectangle(cornerRadius:18,style:.continuous).strokeBorder(on ? jadeText:Color.clear,lineWidth:2.5)}
                Text(title).font(.caption2.weight(on ? .bold:.medium)).lineLimit(1).minimumScaleFactor(0.72)
            }.frame(width:68).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected:[]).accessibilityIdentifier("craft.style.\(id)")
    }
    var body:some View {
        ScrollViewReader {page in
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:8) {
                    ForEach(first,id:\.0) {item in
                        cell(item.0,item.1) {
                            Image(systemName:item.2).font(.title3.weight(.semibold)).foregroundStyle(jadeText)
                                .frame(maxWidth:.infinity,maxHeight:.infinity).background(jadeText.opacity(0.13))
                        }.id(item.0)
                    }
                    ForEach(CraftStyle.allCases) {s in cell(s.rawValue,s.title) {CraftSwatch(style:s)}.id(s.rawValue)}
                }.padding(.vertical,2)
            }.contentMargins(.horizontal,17,for:.scrollContent).padding(.horizontal,-17)
                .onAppear {page.scrollTo(choice,anchor:.center)}
        }
    }
}

/// The eleven 3D calendars for the home screen, in any style.
struct CraftShelf:View {
    let day:Day
    @State private var size=0
    @State private var choice = -1
    @State private var open:CraftForm?
    @Environment(\.dynamicTypeSize) private var type
    private var facts:CraftFacts {CraftFacts(day,hour:vn.component(.hour,from:Date()))}
    private func style(_ form:CraftForm)->CraftStyle {CraftStyle(rawValue:choice) ?? form.natural}
    /// The twelfth place leads to the same calendars as wallpapers.
    private var walls:some View {
        NavigationLink {LockLibrary()} label:{
            VStack(alignment:.leading,spacing:8) {
                Color.clear.aspectRatio(1,contentMode:.fit).overlay {
                    GeometryReader {g in
                        let w=g.size.width*0.44
                        ZStack {
                            LinearGradient(colors:[jade,pine],startPoint:.topLeading,endPoint:.bottomTrailing)
                            WallShot(preset:LockPreset.all[1],day:day,width:w).rotationEffect(.degrees(-9)).offset(x:-w*0.47,y:w*0.42)
                            WallShot(preset:LockPreset.all[6],day:day,width:w).rotationEffect(.degrees(9)).offset(x:w*0.47,y:w*0.42)
                        }.frame(width:g.size.width,height:g.size.height)
                    }
                }.clipShape(RoundedRectangle(cornerRadius:23,style:.continuous)).shadow(color:Porcelain.drop,radius:7,y:5)
                HStack(spacing:4) {
                    Text("Kho hình nền").font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.76)
                    Spacer(minLength:0)
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                }.padding(.horizontal,3)
            }.contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityLabel("Kho hình nền").accessibilityIdentifier("craft.walls")
    }
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            VStack(alignment:.leading,spacing:4) {
                Text("Lịch khối 3D").font(titleFace(26)).accessibilityAddTraits(.isHeader)
                Text("11 kiểu lịch, mỗi kiểu mặc được 12 phong cách.").font(.subheadline).foregroundStyle(Porcelain.quiet)
            }
            CraftSwatches(choice:$choice,first:[(-1,"Theo mẫu","square.grid.2x2.fill")])
            SlabPicker("Kích thước",$size,[(0,"Nhỏ"),(1,"Vừa"),(2,"Lớn")])
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:size==0 && !type.isAccessibilitySize ? 2:1),spacing:20) {
                ForEach(CraftForm.allCases) {form in
                    Button {open=form} label:{
                        VStack(alignment:.leading,spacing:8) {
                            CraftTile(form:form,style:style(form),facts:facts,size:size==0 ? .small:size==1 ? .medium:.large)
                                .shadow(color:Porcelain.drop,radius:7,y:5)
                            HStack(spacing:4) {
                                Text(form.title).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.76)
                                Spacer(minLength:0)
                                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                            }.padding(.horizontal,3)
                        }.contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityLabel(form.title+" 3D").accessibilityHint("Xem các cỡ và cách thêm widget").accessibilityIdentifier("craft."+form.rawValue)
                }
                if size==0 {walls}
            }
            CraftStrips(day:day)
        }.sheet(item:$open) {form in NavigationStack {CraftDetail(form:form,day:day,choice:style(form).rawValue)}}
    }
}
/// The six small faces under the clock.
struct CraftStrips:View {
    let day:Day
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Dưới đồng hồ").font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            VStack(alignment:.leading,spacing:18) {
                LazyVGrid(columns:[GridItem(.flexible(),spacing:18),GridItem(.flexible())],alignment:.leading,spacing:18) {
                    ForEach(CraftStrip.allCases) {face in
                        VStack(alignment:.leading,spacing:7) {
                            CraftStripView(face:face,facts:CraftFacts(day)).aspectRatio(160.0/68,contentMode:.fit)
                            Text(face.title).font(.caption.weight(.semibold)).opacity(0.86)
                        }
                    }
                }
                Text("Trên màn hình khóa: Tùy chỉnh → chạm vùng dưới đồng hồ → ViePN Plus → Lịch khóa 3D. Chạm lại vào tiện ích để chọn một trong sáu mẫu.").font(.footnote).opacity(0.86)
            }.padding(18).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(.white)
                .background(LinearGradient(colors:[pine,Color(red:0.03,green:0.12,blue:0.20)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:24,style:.continuous))
        }
    }
}
struct CraftDetail:View {
    let form:CraftForm
    let day:Day
    @State var choice:Int
    @Environment(\.dismiss) private var close
    private var style:CraftStyle {CraftStyle(rawValue:choice) ?? form.natural}
    private var facts:CraftFacts {CraftFacts(day,hour:vn.component(.hour,from:Date()))}
    private func step(_ n:Int,_ text:String)->some View {
        HStack(alignment:.firstTextBaseline,spacing:10) {
            Text(String(n)).font(.footnote.bold()).foregroundStyle(jadeText).frame(width:24,height:24).background(jadeText.opacity(0.12),in:Circle())
            Text(text).font(.subheadline).fixedSize(horizontal:false,vertical:true)
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                CraftTile(form:form,style:style,facts:facts,size:.medium).shadow(color:Porcelain.drop,radius:8,y:6)
                Text(form.note).font(.subheadline).foregroundStyle(Porcelain.quiet)
                CraftSwatches(choice:$choice)
                VStack(alignment:.leading,spacing:11) {
                    Text("Thêm vào màn hình chính").font(titleFace(19))
                    step(1,"Nhấn giữ vùng trống trên màn hình chính, chọn Sửa rồi Thêm tiện ích.")
                    step(2,"Tìm ViePN Plus, vuốt đến “\(form.title) 3D” và chọn cỡ.")
                    step(3,"Giữ tiện ích → Sửa tiện ích → Phong cách → \(style.title). Có thể chọn Mỗi ngày một kiểu hoặc Đổi theo mùa.")
                    if form == .count {step(4,"Muốn đếm ngày riêng, điền Tên ngày và Ngày cần đếm ngay trong phần sửa đó.")}
                }.tile(16)
                HStack(alignment:.top,spacing:14) {
                    CraftTile(form:form,style:style,facts:facts).frame(width:158)
                    VStack(alignment:.leading,spacing:5) {
                        Text("Cỡ nhỏ").font(titleFace(19))
                        Text(form.hourly ? "Tự sang giờ mới mỗi hai tiếng.":"Tự sang ngày mới lúc nửa đêm.").font(.footnote).foregroundStyle(Porcelain.quiet)
                    }.padding(.top,4)
                }
                Text("Cỡ lớn").font(titleFace(19))
                CraftTile(form:form,style:style,facts:facts,size:.large).shadow(color:Porcelain.drop,radius:8,y:6)
            }.pageEdge()
        }.paper().navigationTitle(form.title+" 3D").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.confirmationAction) {Button("Đóng") {close()}}}
    }
}
