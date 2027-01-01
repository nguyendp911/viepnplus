import SwiftUI
import WidgetKit

/// The live 3D widgets, drawn with sample facts.
struct LifeShelf:View {
    let choice:Int
    let size:Int
    @State private var open:LifeForm?
    @Environment(\.dynamicTypeSize) private var type
    private let facts=LifeFacts.sample()
    private func style(_ form:LifeForm)->CraftStyle {CraftStyle(rawValue:choice) ?? form.natural}
    private func room(_ form:LifeForm)->CraftSize {size==0 ? .small:size==2 && form.sizes.contains(.large) ? .large:.medium}
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            VStack(alignment:.leading,spacing:4) {
                Text("Widget sống 3D").font(titleFace(21)).accessibilityAddTraits(.isHeader)
                Text("Đổi theo ngày của bạn, có nút chạm ngay trên màn hình chính. Hình ở đây là minh họa.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:size==0 && !type.isAccessibilitySize ? 2:1),spacing:20) {
                ForEach(LifeForm.allCases) {form in
                    Button {open=form} label:{
                        VStack(alignment:.leading,spacing:8) {
                            LifeTile(form:form,style:style(form),facts:facts,size:room(form)).shadow(color:Porcelain.drop,radius:7,y:5)
                            HStack(spacing:4) {
                                Text(form.title).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.76)
                                Spacer(minLength:0)
                                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                            }.padding(.horizontal,3)
                        }.contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).accessibilityLabel(form.title+" 3D").accessibilityHint("Xem các cỡ và cách thêm widget").accessibilityIdentifier("live."+form.rawValue)
                }
            }
        }.sheet(item:$open) {form in NavigationStack {LifeDetail(form:form,choice:style(form).rawValue)}}
    }
}
struct LifeDetail:View {
    let form:LifeForm
    @State var choice:Int
    @Environment(\.dismiss) private var close
    private let facts=LifeFacts.sample()
    private var style:CraftStyle {CraftStyle(rawValue:choice) ?? form.natural}
    private func step(_ n:Int,_ text:String)->some View {
        HStack(alignment:.firstTextBaseline,spacing:10) {
            Text(String(n)).font(.footnote.bold()).foregroundStyle(.white).frame(width:24,height:24).background(jade,in:Circle())
            Text(text).font(.subheadline).fixedSize(horizontal:false,vertical:true)
        }
    }
    /// What is special about setting up this one.
    private var extra:String {
        switch form {
        case .weather:return "Cũng ở phần sửa, chọn Hà Nội, Đà Nẵng hoặc TP.HCM. Widget tải lại khoảng mỗi giờ."
        case .sun:return "Cũng ở phần sửa, chọn Hà Nội, Đà Nẵng hoặc TP.HCM. Mặt trời nhích mỗi 15 phút."
        case .habit:return "Cũng ở phần sửa, điền Tên thói quen, ví dụ Đi bộ. Mỗi widget theo một thói quen."
        case .water:return "Mục tiêu mỗi ngày đặt trong Premium → Nước và thói quen."
        case .tasks:return "Chạm vòng tròn để đánh dấu xong. Lịch trong app cập nhật khi bạn mở lại."
        case .family:return "Giỗ, sinh nhật và kỷ niệm lấy từ Kế hoạch."
        }
    }
    private var small:String {
        switch form {
        case .weather:return "Nhiệt độ bây giờ, cao nhất và thấp nhất trong ngày."
        case .tasks:return "Ba việc gần nhất, chạm vòng tròn để đánh dấu xong."
        case .water:return "Chạm dấu cộng mỗi khi uống xong một ly."
        case .habit:return "Chạm vòng tròn khi đã làm xong hôm nay."
        case .family:return "Ngày nhớ gần nhất và số ngày còn lại."
        case .sun:return "Mặt trời đang ở đâu, còn bao lâu thì lặn."
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                LifeTile(form:form,style:style,facts:facts,size:.medium).shadow(color:Porcelain.drop,radius:8,y:6)
                Text(form.note).font(.subheadline).foregroundStyle(Porcelain.quiet)
                CraftSwatches(choice:$choice)
                VStack(alignment:.leading,spacing:11) {
                    Text("Thêm vào màn hình chính").font(titleFace(19))
                    step(1,"Nhấn giữ vùng trống trên màn hình chính, chọn Sửa rồi Thêm tiện ích.")
                    step(2,"Tìm ViePN Plus, vuốt đến “\(form.title) 3D” và chọn cỡ.")
                    step(3,"Giữ tiện ích → Sửa tiện ích → Phong cách → \(style.title).")
                    step(4,extra)
                }.frame(maxWidth:.infinity,alignment:.leading).tile(16)
                if PetHome.shared==nil && form != .weather && form != .sun {
                    Notice("Bản này được ký không có App Group, nên widget chưa đọc được dữ liệu của app.",warning:true)
                }
                HStack(alignment:.top,spacing:14) {
                    LifeTile(form:form,style:style,facts:facts).frame(width:158)
                    VStack(alignment:.leading,spacing:6) {
                        Text("Cỡ nhỏ").font(titleFace(19))
                        Text(small).font(.subheadline).foregroundStyle(Porcelain.quiet).fixedSize(horizontal:false,vertical:true)
                    }.padding(.top,4)
                }
                if form.sizes.contains(.large) {
                    Text("Cỡ lớn").font(titleFace(19))
                    LifeTile(form:form,style:style,facts:facts,size:.large).shadow(color:Porcelain.drop,radius:8,y:6)
                }
            }.pageEdge()
        }.paper().pageTitle(form.title+" 3D").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.confirmationAction) {Button("Đóng") {close()}}}
    }
}

#if targetEnvironment(simulator)
/// Every live widget in every style, and with nothing to show, opened by PREVIEW_TAB.
struct LiveWidgetProof:View {
    static let pages=250..<255
    let page:Int
    @StateObject private var book=Book()
    private var morning:Date {Day.today.date.addingTimeInterval(34860)}
    private var facts:LifeFacts {.sample(morning)}
    var body:some View {content.environmentObject(book)}
    @ViewBuilder private var content:some View {
        switch page {
        case 250:NavigationStack {LifeDetail(form:.tasks,choice:LifeForm.tasks.natural.rawValue)}
        case 251:sheets
        case 252:tinted
        case 253:empty
        default:NavigationStack {CraftDetail(form:.shelf,day:.today,choice:CraftForm.shelf.natural.rawValue)}
        }
    }
    private func sky(_ code:Int,_ hour:Int)->LifeFacts {
        let time=Day.today.date.addingTimeInterval(Double(hour)*3600+600)
        var f=LifeFacts.sample(time)
        f.sky?.code=code
        return f
    }
    private var sheets:some View {
        ScrollView {
            VStack(spacing:10) {ForEach(LifeForm.allCases) {LifeTile(form:$0,style:$0.natural,facts:facts,size:.medium)}}.padding(12)
        }.task {
            CraftProof.busy(true)
            for part in 0..<3 {
                let some=Array(CraftStyle.allCases[(part*6)..<(part*6+6)])
                let small=VStack(spacing:8) {
                    ForEach(LifeForm.allCases) {form in
                        HStack(spacing:8) {ForEach(some) {LifeTile(form:form,style:$0,facts:facts).frame(width:158,height:158)}}
                    }
                }.padding(10).background(Color.gray.opacity(0.4))
                CraftProof.keep(small,"Life-S\(part)",1.6)
                let wide=VStack(spacing:8) {
                    ForEach(LifeForm.allCases) {form in
                        HStack(spacing:8) {ForEach(some) {LifeTile(form:form,style:$0,facts:facts,size:.medium).frame(width:338,height:158)}}
                    }
                }.padding(10).background(Color.gray.opacity(0.4))
                CraftProof.keep(wide,"Life-M\(part)",0.95)
                await Task.yield()
            }
            CraftProof.busy(false)
        }
    }
    private var tinted:some View {
        ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(116),spacing:8),count:3),spacing:10) {
                ForEach(LifeForm.allCases) {LifeView(form:$0,style:$0.natural,facts:facts,size:.small,mono:true).frame(width:116,height:116).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:17))}
            }.padding(.vertical,10)
            LazyVGrid(columns:[GridItem(.fixed(172),spacing:16),GridItem(.fixed(172))],spacing:14) {
                ForEach(CraftStrip.allCases) {CraftStripView(face:$0,facts:CraftFacts(.today,hour:9)).frame(width:172,height:73)}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(62),spacing:16),count:4),spacing:14) {
                ForEach(CraftStrip.allCases) {CraftStripView(face:$0,facts:CraftFacts(.today,hour:9),round:true).frame(width:62,height:62)}
            }.padding(.vertical,14)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(.white).background(Color(red:0.10,green:0.20,blue:0.32))
    }
    /// All kinds of sky, the night, and widgets that have nothing yet.
    private var empty:some View {
        let skies=[sky(0,10),sky(1,10),sky(3,10),sky(63,10),sky(95,10),sky(45,10),sky(71,10),sky(0,21),sky(1,21)]
        let bare=LifeFacts(now:morning,board:PlanBoard(rows:[],until:Day.today.id+5),moments:[])
        let lost=LifeFacts(now:morning.addingTimeInterval(43200))
        return ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(116),spacing:8),count:3),spacing:10) {
                ForEach(skies.indices,id:\.self) {LifeTile(form:.weather,style:$0%2==0 ? .ocean:.porcelain,facts:skies[$0],corner:16).frame(width:116)}
                ForEach(LifeForm.allCases) {LifeTile(form:$0,style:.mint,facts:bare,corner:16).frame(width:116)}
                ForEach(LifeForm.allCases) {LifeTile(form:$0,style:.graphite,facts:lost,corner:16).frame(width:116)}
            }.padding(.vertical,10)
            VStack(spacing:10) {
                ForEach([LifeForm.weather,.tasks,.family]) {LifeTile(form:$0,style:.sakura,facts:lost,size:.medium)}
                LifeTile(form:.sun,style:.sunset,facts:lost,size:.medium)
                LifeTile(form:.tasks,style:.cafe,facts:bare,size:.large)
            }.padding(12)
        }
    }
}
#endif
