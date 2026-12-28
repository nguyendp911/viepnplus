import SwiftUI

private let porcelain=Color(red:1,green:0.994,blue:0.97)
private let jadeInk=Color(red:0.04,green:0.22,blue:0.20)
private let brass=Color(red:0.75,green:0.55,blue:0.24)

private extension View {
    func porcelainCard()->some View {
        self.padding(15).background(porcelain,in:RoundedRectangle(cornerRadius:21))
            .overlay(RoundedRectangle(cornerRadius:21).stroke(brass.opacity(0.24),lineWidth:0.8).allowsHitTesting(false))
            .shadow(color:jadeInk.opacity(0.055),radius:6,y:3)
            .foregroundStyle(jadeInk)
    }
}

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

struct PersonalGuide:View {
    @AppStorage("guideYear") private var year=0
    @Environment(\.dynamicTypeSize) private var type
    let day:Day
    var previewYear:Int?=nil
    private var birth:Int {previewYear ?? year}
    private var traits:(colors:String,direction:String,dots:[Color]) {
        let element=elements[(birth-4)%60/2]
        switch String(element.split(separator:" ").last ?? "") {
        case "Kim":return ("Trắng, bạc","Tây, Tây Bắc",[.white,Color(white:0.68)])
        case "Mộc":return ("Xanh lá","Đông, Đông Nam",[.green])
        case "Thủy":return ("Xanh biển, đen","Bắc",[.blue,.black])
        case "Hỏa":return ("Đỏ, cam","Nam",[.red,.orange])
        default:return ("Vàng, nâu","Tây Nam, Đông Bắc",[.yellow,.brown])
        }
    }
    private var selector:some View {
        Menu {
            Picker("Năm sinh âm lịch",selection:$year){
                Text("Chọn năm").tag(0)
                ForEach(1900...Day.today.y,id:\.self){n in Text(String(n)).tag(n)}
            }
        } label:{
            HStack(spacing:5){
                Text(birth==0 ? "Chọn năm":String(birth)).font(.subheadline.bold())
                Image(systemName:"chevron.down").font(.caption2.bold())
            }.foregroundStyle(wheat).padding(.horizontal,11).padding(.vertical,6)
            .background(.white.opacity(0.11),in:Capsule())
            .overlay(Capsule().stroke(wheat.opacity(0.5),lineWidth:0.7))
            .frame(minHeight:44).contentShape(Rectangle())
        }.accessibilityLabel("Năm sinh âm lịch").accessibilityValue(String(birth))
    }
    private var identity:some View {
        HStack(spacing:15) {
            ZodiacSeal(asset:zodiacArt[(birth-4)%12],size:66)
            VStack(alignment:.leading,spacing:3) {
                Text(lunarYearName(birth)).font(titleFace(26)).foregroundStyle(wheat)
                Text(elements[(birth-4)%60/2]).font(.subheadline.weight(.medium))
            }
            Spacer(minLength:0)
        }.padding(.bottom,7)
    }
    private var attributes:some View {
        let t=traits
        let layout=type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading,spacing:10)) : AnyLayout(HStackLayout(alignment:.top,spacing:12))
        return layout {
            VStack(alignment:.leading,spacing:4) {
                HStack(spacing:5){
                    HStack(spacing:-3){
                        ForEach(t.dots.indices,id:\.self){k in Circle().fill(t.dots[k]).frame(width:12,height:12).overlay(Circle().stroke(.white.opacity(0.6),lineWidth:0.7))}
                    }
                    Text("Màu hợp")
                }.font(.caption).foregroundStyle(wheat)
                Text(t.colors).font(.subheadline.bold())
            }.frame(maxWidth:.infinity,alignment:.leading)
            VStack(alignment:.leading,spacing:4) {
                Label("Xuất hành",systemImage:"location.north.fill").font(.caption).foregroundStyle(wheat)
                Text(t.direction).font(.subheadline.bold())
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(12).background(.black.opacity(0.13),in:RoundedRectangle(cornerRadius:13))
    }
    private var matched:some View {
        VStack(alignment:.leading,spacing:9){
            HStack {
                Image(systemName:"clock").foregroundStyle(wheat)
                Text("Giờ hợp tuổi").font(.subheadline.bold())
                Spacer()
                Text("Đã loại giờ xung").font(.caption).foregroundStyle(.white.opacity(0.83))
            }
            LazyVGrid(columns:[GridItem(.adaptive(minimum:type.isAccessibilitySize ? 145:86),spacing:6)],spacing:6){
                ForEach(personalHours(day,birth),id:\.self){h in
                    HStack(spacing:4) {
                        Text(animals[h]).fontWeight(.bold).foregroundStyle(wheat)
                        Text(hourRange(h)).monospacedDigit()
                    }.font(.caption).lineLimit(1).minimumScaleFactor(0.85)
                    .frame(maxWidth:.infinity,minHeight:30).background(.white.opacity(0.11),in:RoundedRectangle(cornerRadius:9))
                }
            }
            Text("Tham khảo theo ngũ hành năm sinh âm lịch.").font(.caption).foregroundStyle(.white.opacity(0.78))
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text("Theo tuổi của bạn").font(titleFace(20))
                Spacer(minLength:4)
                selector
            }
            if (1900...2100).contains(birth) {
                identity
                attributes
                matched
            } else {
                Label("Chọn năm sinh âm lịch để xem màu hợp, hướng xuất hành và giờ hợp tuổi.",systemImage:"sparkles").font(.subheadline)
            }
        }.foregroundStyle(.white).padding(.horizontal,16).padding(.top,6).padding(.bottom,15)
        .background {
            ZStack(alignment:.topTrailing){
                LinearGradient(colors:[Color(red:0.07,green:0.36,blue:0.31),jadeInk],startPoint:.topLeading,endPoint:.bottomTrailing)
                Image("Bronze").resizable().scaledToFit().frame(width:174,height:174).opacity(0.13).offset(x:43,y:7)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }.clipShape(RoundedRectangle(cornerRadius:22))
        .overlay(RoundedRectangle(cornerRadius:19).stroke(wheat.opacity(0.28),lineWidth:0.8).padding(4).allowsHitTesting(false))
    }
}

struct CycleSummary:View {
    let day:Day
    var body:some View {
        HStack(spacing:12){
            ZodiacSeal(asset:day.sign,size:55)
            VStack(alignment:.leading,spacing:5){
                Text("Ngày "+day.name).font(titleFace(21))
                Text("Tháng "+day.monthName+" · Trực "+day.duty).font(.subheadline).foregroundStyle(jadeInk.opacity(0.78))
            }
            Spacer(minLength:0)
            Image(systemName:"chevron.right").font(.caption.bold()).frame(width:28,height:28).background(jadeInk.opacity(0.07),in:Circle())
        }.porcelainCard().contentShape(Rectangle())
    }
}

struct LuckyClock:View {
    let day:Day
    var previewHour:Int?=nil
    @Environment(\.dynamicTypeSize) private var type
    private func slot(_ h:Int,_ active:Bool)->some View {
        HStack(spacing:3) {
            PrintMark(zodiacArt[h],32)
            VStack(spacing:2) {
            Text(animals[h]).font(.subheadline.bold())
            Text(hourRange(h)).font(.caption.monospacedDigit())
            }
        }.lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth:.infinity).padding(.vertical,7)
        .foregroundStyle(active ? Color.white:jadeInk)
        .background(active ? pine:pine.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
        .overlay {if active {EdgeLight().padding(-EdgeLight.margin)}}
        .zIndex(active ? 1:0)
        .accessibilityElement(children:.combine).accessibilityValue(active ? "Giờ hiện tại":"")
    }
    var body:some View {
        TimelineView(.everyMinute){tick in
            let current=(vn.component(.hour,from:tick.date)+1)%24/2
            VStack(spacing:12){
                HStack {
                    Text("Giờ hoàng đạo").font(titleFace(21))
                    Spacer()
                    Text(day.spirit).font(.caption.bold()).foregroundStyle(vermilion)
                        .padding(.horizontal,9).padding(.vertical,5).background(vermilion.opacity(0.09),in:Capsule())
                }
                let columns=type.isAccessibilitySize ? 1:(type > .large ? 2:3)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:columns),spacing:6){
                    ForEach(day.hours,id:\.self){h in slot(h,previewHour.map{$0==h} ?? (current==h && day==Day(tick.date)))}
                }
            }.porcelainCard()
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
        }.clipShape(RoundedRectangle(cornerRadius:20)).contentShape(Rectangle())
    }
}

struct DailySaying:View {
    let day:Day
    var body:some View {
        VStack(spacing:6) {
            HStack(spacing:12){
                Rectangle().fill(brass.opacity(0.46)).frame(height:1)
                PrintMark("Swallow",47)
                Rectangle().fill(brass.opacity(0.46)).frame(height:1)
            }
            Text(proverbs[(day.id+70000)%proverbs.count]).font(.system(.title3,design:.serif)).italic()
                .multilineTextAlignment(.center).lineSpacing(4).foregroundStyle(jadeInk)
        }.padding(.horizontal,22).padding(.bottom,24).foregroundStyle(jadeInk)
    }
}

#if targetEnvironment(simulator)
struct TodayCardProof:View {
    let sample=Day(vn.date(from:DateComponents(year:2026,month:12,day:26))!)
    var body:some View {
        ScrollView {
            VStack(spacing:11) {
                PersonalGuide(day:sample,previewYear:1992)
                CycleSummary(day:sample)
                LuckyClock(day:sample)
                TetCountdown(day:sample)
                DailySaying(day:sample)
            }.frame(maxWidth:340).padding(.horizontal,10)
        }.paper().toolbar(.hidden,for:.navigationBar)
    }
}
#endif
