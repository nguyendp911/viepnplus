import SwiftUI

private let porcelain=Color(red:1,green:0.994,blue:0.97)
private let brass=Color(red:0.75,green:0.55,blue:0.24)

private struct ZodiacSeal:View {
    let asset:String
    let size:CGFloat
    var body:some View {
        ZStack {
            Circle().fill(LinearGradient(colors:[porcelain,wheat],startPoint:.topLeading,endPoint:.bottomTrailing))
            Circle().stroke(brass.opacity(0.65),lineWidth:1).padding(3)
            PrintMark(asset,size*0.85)
        }.frame(width:size,height:size)
        .overlay(Circle().stroke(wheat.opacity(0.7),lineWidth:1).padding(-2))
        .accessibilityHidden(true)
    }
}

private func hourRange(_ h:Int)->String {"\((2*h+23)%24)–\(2*h+1)h"}

/// A good hour is raised, the present one in jade; an hour against the reader's age lies flat.
private struct HourKey:ViewModifier {
    let active:Bool
    let clash:Bool
    @ViewBuilder func body(content:Content)->some View {
        if clash && !active {content.well(12).padding(.bottom,3)}
        else {content.slab(in:RoundedRectangle(cornerRadius:12,style:.continuous),tone:active ? jade:nil,depth:3,soft:false)}
    }
}
/// Lucky hours of the day and, once the birth year is known, what they mean for that age.
struct LuckyClock:View {
    let day:Day
    var previewHour:Int?=nil
    var previewYear:Int?=nil
    @AppStorage("guideYear") private var year=0
    @Environment(\.dynamicTypeSize) private var type
    private var birth:Int {previewYear ?? year}
    private var known:Bool {(1900...2100).contains(birth)}
    private var element:String {elements[(birth-4)%60/2]}
    private var traits:(colors:String,direction:String,dots:[Color]) {
        switch String(element.split(separator:" ").last ?? "") {
        case "Kim":return ("Trắng, bạc","Tây, Tây Bắc",[.white,Color(white:0.68)])
        case "Mộc":return ("Xanh lá","Đông, Đông Nam",[.green])
        case "Thủy":return ("Xanh biển, đen","Bắc",[.blue,.black])
        case "Hỏa":return ("Đỏ, cam","Nam",[.red,.orange])
        default:return ("Vàng, nâu","Tây Nam, Đông Bắc",[.yellow,.brown])
        }
    }
    private func slot(_ h:Int,active:Bool,clash:Bool)->some View {
        VStack(spacing:2) {
            Text(animals[h]).font(.subheadline.bold())
            Text(clash ? "Kỵ tuổi":hourRange(h)).font(.caption.monospacedDigit())
        }.lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth:.infinity).padding(.vertical,8)
        .foregroundStyle(active ? Color.white:(clash ? Porcelain.quiet:Color.primary))
        .overlay {if active {EdgeLight().padding(-EdgeLight.margin)}}
        .modifier(HourKey(active:active,clash:clash))
        .zIndex(active ? 1:0)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(animals[h]+" "+hourRange(h)+(clash ? ", kỵ tuổi":""))
        .accessibilityValue(active ? "Giờ hiện tại":"")
    }
    private var hours:some View {
        TimelineView(.everyMinute){tick in
            let current=(vn.component(.hour,from:tick.date)+1)%24/2
            let fit=known ? personalHours(day,birth):day.hours
            let columns=type.isAccessibilitySize ? 1:(type > .large ? 2:3)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:columns),spacing:6){
                ForEach(day.hours,id:\.self){h in
                    slot(h,active:previewHour.map{$0==h} ?? (current==h && day==Day(tick.date)),clash:!fit.contains(h))
                }
            }
        }
    }
    private var chooser:some View {
        Menu {
            Picker("Năm sinh âm lịch",selection:$year){
                Text("Chọn năm").tag(0)
                ForEach(1900...Day.today.y,id:\.self){n in Text(String(n)).tag(n)}
            }
        } label:{
            HStack(spacing:4) {
                Text(known ? String(birth):"Chọn năm sinh")
                Image(systemName:"chevron.down").font(.caption2.bold())
            }.font(.subheadline.weight(.medium)).foregroundStyle(jadeText).frame(minHeight:44).contentShape(Rectangle())
        }.accessibilityLabel("Năm sinh âm lịch").accessibilityValue(known ? String(birth):"Chưa chọn")
    }
    @ViewBuilder private var personal:some View {
        HStack(spacing:11) {
            if known {ZodiacSeal(asset:zodiacArt[(birth-4)%12],size:42)}
            VStack(alignment:.leading,spacing:2) {
                Text(known ? "Tuổi "+lunarYearName(birth):"Theo tuổi của bạn").font(.headline)
                Text(known ? element:"Giờ kỵ, màu, hướng đi").font(.caption).foregroundStyle(Porcelain.quiet)
            }
            Spacer(minLength:4)
            chooser
        }
        if known {
            let t=traits
            LabeledContent("Màu hợp") {
                HStack(spacing:6) {
                    HStack(spacing:-3) {
                        ForEach(t.dots.indices,id:\.self){k in Circle().fill(t.dots[k]).frame(width:12,height:12).overlay(Circle().stroke(Color.gray.opacity(0.5),lineWidth:0.7))}
                    }
                    Text(t.colors)
                }.foregroundStyle(.primary)
            }.font(.subheadline)
            LabeledContent("Hướng xuất hành") {Text(t.direction).foregroundStyle(.primary)}.font(.subheadline)
        }
    }
    var body:some View {
        TodayCard("Giờ tốt") {
            hours
            Divider()
            personal
            Divider()
            NavigationLink {Detail(x:day).toolbar(.visible,for:.navigationBar)} label:{
                HStack {
                    Text("Chi tiết ngày "+day.name).font(.subheadline.weight(.semibold))
                    Spacer(minLength:4)
                    Text("Trực "+day.duty).font(.subheadline).foregroundStyle(Porcelain.quiet)
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                }.frame(minHeight:32).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Text("Tham khảo theo quan niệm dân gian.").font(.caption).foregroundStyle(Porcelain.quiet)
        } action:{
            Chip(day.lucky ? "Hoàng đạo":"Hắc đạo",tone:day.lucky ? nil:Porcelain.quiet)
        }
    }
}

struct TetCountdown:View {
    let day:Day
    var body:some View {
        let left=day.tet
        let tet=Day(day.id+left)
        HStack(spacing:0){
            VStack(alignment:.leading,spacing:5){
                Text("TẾT "+lunarYearName(tet.y).uppercased()).font(.caption.bold()).tracking(1.2).foregroundStyle(wheat)
                if left==0 {Text("Chúc mừng năm mới").font(titleFace(21))}
                else {
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text("Còn").font(.subheadline)
                        Text(String(left)).font(titleFace(33))
                        Text("ngày").font(.subheadline)
                    }.lineLimit(1).minimumScaleFactor(0.75).shadow(color:.black.opacity(0.5),radius:2,y:1)
                }
                HStack(spacing:6){
                    Text(tet.label)
                    Image(systemName:"chevron.right").font(.caption2.bold())
                }.font(.caption.bold()).foregroundStyle(wheat).shadow(color:.black.opacity(0.75),radius:2,y:1)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Color.clear.frame(width:1,height:1).frame(maxWidth:.infinity)
        }.foregroundStyle(.white).padding(.horizontal,16).padding(.vertical,12).frame(minHeight:106)
        .background {
            Image("TetRibbon").resizable().scaledToFill()
                .overlay(LinearGradient(colors:[Color(red:0.32,green:0.02,blue:0).opacity(0.72),.clear],startPoint:.leading,endPoint:.trailing))
                .overlay {TetBlaze(left:left)}
                .allowsHitTesting(false)
        }.clipShape(RoundedRectangle(cornerRadius:22,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:22,style:.continuous),tone:vermilion,depth:5).contentShape(Rectangle())
    }
}

#if targetEnvironment(simulator)
struct TodayCardProof:View {
    let sample=Day(vn.date(from:DateComponents(year:2026,month:12,day:26))!)
    var body:some View {
        ScrollView {
            VStack(spacing:11) {
                LuckyClock(day:sample,previewHour:sample.hours[1],previewYear:1992)
                Moments(day:sample)
                DailyCard(day:sample)
            }.frame(maxWidth:340).padding(.horizontal,10)
        }.paper().toolbar(.hidden,for:.navigationBar)
    }
}
#endif
