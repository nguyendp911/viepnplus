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
    @Environment(\.scenePhase) var phase
    @AppStorage("motion") var motion = true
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
            if motion && !reduced && phase == .active { BlossomScene().allowsHitTesting(false).accessibilityHidden(true) }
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
        .overlay(RoundedRectangle(cornerRadius:25).stroke(wheat.opacity(0.42),lineWidth:1))
        .shadow(color:pine.opacity(0.19),radius:10,y:6)
        .animation(motion && !reduced ? .easeInOut(duration:0.45) : nil,value:x.id)
    }
}
struct DateStrip:View {
    @EnvironmentObject var b:Book
    let x:Day
    var body:some View {
        HStack(spacing:2) {
            ForEach(0..<7,id:\.self) { n in
                let a = Day(x.id-x.week+n)
                Button { b.day = a } label:{
                    VStack(spacing:6) {
                        Text(n==6 ? "CN" : "T\(n+2)").font(.caption2.bold()).opacity(0.8)
                        Text(String(a.d)).font(titleFace(20))
                        Circle().fill(a==Day.today || a.festival != nil ? (x==a ? wheat : vermilion) : .clear).frame(width:4,height:4)
                    }.frame(maxWidth:.infinity).padding(.vertical,8)
                    .foregroundStyle(x==a ? Color.white : n==6 ? vermilion : Color.primary)
                    .background(x==a ? vermilion : Color.clear,in:Capsule())
                }.disabled(!Day.range.contains(a.id)).accessibilityLabel(weekdays[n]+" "+a.label)
            }
        }.buttonStyle(.plain)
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
                if !subtitle.isEmpty {Text(subtitle).font(.subheadline).foregroundStyle(.secondary)}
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
                }.buttonStyle(.plain)
                ForEach(0..<3,id:\.self){ i in
                    Button {choice = i+1;wall = Data();dismiss()} label:{
                        Color.clear.frame(height:153).background{Image(landscapes[i]).resizable().scaledToFill()}.clipped()
                            .overlay(alignment:.bottomLeading){Text(places[i]).font(titleFace(21)).padding(13).foregroundStyle(.white).background(pine.opacity(0.85),in:RoundedRectangle(cornerRadius:16)).padding(8)}
                            .clipShape(RoundedRectangle(cornerRadius:22))
                    }
                }
            }.padding()
        }.paper().navigationTitle("Tranh quê hương")
    }
}
struct CalendarPage:View {
    @AppStorage("motion") private var motion = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var focus
    private var glide:Animation? { motion && !reduce ? .spring(response:0.38,dampingFraction:0.84) : nil }
    @EnvironmentObject var b:Book
    @State var mode = 1
    var x:Day { b.day }
    func move(_ n:Int){b.day = mode==0 ? Day(x.id+7*n).safe : x.shift(mode==1 ? n : 12*n)}
    private var cellCount:Int { if mode==0 {return 7};let n=x.count+Day(x.first).week;return ((n+6)/7)*7 }
    private func dayCell(_ i:Int)->some View {
        let a=Day(i)
        let selected=a==x
        let accent=a.week==6 || !a.holiday.isEmpty
        let lunarMark=a.ld==1 || a.ld==15
        let items=b.events.filter{$0.occurs(a)}
        return Button {b.day=a} label:{
            VStack(spacing:2){
                Text(String(a.d)).font(.system(.body,design:.rounded).weight(.semibold))
                    .foregroundStyle(selected ? Color.white:(accent ? vermilion:Color.primary))
                Text(a.ld==1 ? a.lunar:String(a.ld)).font(.caption2.weight(lunarMark ? .bold:.regular))
                    .foregroundStyle(selected ? Color.white.opacity(0.94):(lunarMark ? Color.orange:Color.secondary))
                    .lineLimit(1).minimumScaleFactor(0.52)
                PlanDots(items:items,selected:selected)
            }.frame(maxWidth:.infinity,minHeight:49)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius:13)
                        .fill(LinearGradient(colors:[Color(red:0.93,green:0.35,blue:0.16),vermilion],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .matchedGeometryEffect(id:"selected-day",in:focus)
                        .shadow(color:vermilion.opacity(0.25),radius:4,y:3)
                } else if a.week>=5 || !a.holiday.isEmpty {
                    RoundedRectangle(cornerRadius:11).fill(vermilion.opacity(0.055))
                }
            }.overlay(RoundedRectangle(cornerRadius:13).stroke(a == .today && !selected ? vermilion:.clear,lineWidth:1.4))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).contextMenu {
            Button("Thêm lịch hẹn"){b.edit=Reminder(start:a.id,category:3)}
            Button("Nhắc việc"){b.edit=Reminder(start:a.id,category:7)}
            Button("Ngày giỗ"){b.edit=Reminder(start:a.id,mode:6,category:0)}
        }.disabled(!Day.range.contains(i)).opacity(mode==1 && a.m != x.m ? 0.35:1)
        .accessibilityLabel(weekdays[a.week]+" "+a.label+", âm lịch "+a.lunar)
        .accessibilityValue("\(items.count) sự kiện")
        .accessibilityAddTraits(selected ? .isSelected:[])
    }
    private var dayGrid:some View {
        VStack(spacing:8){
            HStack(spacing:3){
                ForEach(0..<7,id:\.self){i in
                    Text(i==6 ? "CN":"T\(i+2)").font(.caption.bold())
                        .foregroundStyle(i==6 ? vermilion:Color.secondary).frame(maxWidth:.infinity)
                }
            }.padding(.top,5)
            Divider()
            LazyVGrid(columns:cols,spacing:4){
                ForEach(start..<(start+cellCount),id:\.self){i in dayCell(i)}
            }
        }.tile(10).animation(glide,value:x.id).animation(glide,value:mode)
    }
    private func arrow(_ n:Int)->some View {
        Button {move(n)} label:{
            Image(systemName:n<0 ? "chevron.left":"chevron.right").font(.subheadline.bold())
                .frame(width:34,height:34).floating(.black.opacity(0.28),in:Circle())
                .frame(width:44,height:44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(n<0 ? "Trước":"Sau")
    }
    private var masthead:some View {
        VStack(alignment:.leading,spacing:13){
            HStack(spacing:0){
                VStack(alignment:.leading,spacing:4){
                    Text(heading).font(titleFace(26)).contentTransition(.numericText())
                    Text(x.term+"  ·  "+x.yearName).font(.subheadline.weight(.medium)).foregroundStyle(wheat)
                }.lineLimit(1).minimumScaleFactor(0.62)
                Spacer(minLength:4)
                arrow(-1)
                arrow(1)
            }
            HStack(spacing:3){
                ForEach(0..<3,id:\.self){i in
                    Button {withAnimation(glide){mode=i}} label:{
                        Text(["Tuần","Tháng","Năm"][i]).font(.subheadline.bold())
                            .frame(maxWidth:.infinity,minHeight:34)
                            .foregroundStyle(mode==i ? pine:Color.white)
                            .background(mode==i ? Color.white:.clear,in:Capsule())
                            .contentShape(Capsule())
                    }.accessibilityAddTraits(mode==i ? .isSelected:[])
                }
            }.buttonStyle(.plain).padding(3).background(.black.opacity(0.32),in:Capsule())
        }.padding(15).foregroundStyle(.white)
        .background {
            GeometryReader {g in
                Image(landscapes[(x.m-1)%3]).resizable().scaledToFill()
                    .frame(width:g.size.width,height:g.size.height).clipped()
                    .overlay(LinearGradient(colors:[pine.opacity(0.94),pine.opacity(0.65),pine.opacity(0.2)],startPoint:.leading,endPoint:.trailing))
            }
        }.clipShape(RoundedRectangle(cornerRadius:22,style:.continuous))
    }
    private var heading:String {
        if mode==0 {
            let first=Day(start).safe,last=Day(start+6).safe
            return "\(first.d)/\(first.m) – "+last.label
        }
        return (mode==2 ? "Năm " : "Tháng \(x.m) · ")+String(x.y)
    }
    var start:Int { mode==0 ? x.id-x.week : x.first-Day(x.first).week }
    var body:some View {
        ScrollView {
            VStack(spacing:12) {
                masthead
                PlanHub(day:x)
                if mode==2 {
                    ActivityYear(day:x,mode:$mode)
                } else {
                    dayGrid
                    NavigationLink {Detail(x:x)} label:{
                        VStack(alignment:.leading,spacing:10) {
                            HStack(spacing:12) {
                                PrintMark(x.festival ?? x.sign,54).padding(4).background(wheat.opacity(0.26),in:Circle())
                                VStack(alignment:.leading,spacing:5) {
                                    Text(weekdays[x.week]+" · "+x.label).font(titleFace(19)).lineLimit(1).minimumScaleFactor(0.72)
                                    Text("Âm "+x.lunar+" · "+x.name).font(.subheadline)
                                }
                                Spacer(minLength:0)
                                Image(systemName:"chevron.right").font(.caption.bold())
                            }
                            Divider()
                            Text([x.holiday.isEmpty ? x.spirit:x.holiday,x.term,"Trực "+x.duty].joined(separator:"  ·  ")).font(.footnote.bold()).foregroundStyle(.secondary)
                        }.tile().contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Workday(day:x)
                    Button {b.edit=Reminder(start:x.id)} label:{
                        Label("Thêm sự kiện ngày "+x.label,systemImage:"plus.circle.fill").frame(maxWidth:.infinity,minHeight:36)
                    }.buttonStyle(.borderedProminent).tint(pine)
                }
            }.padding(.horizontal,14).padding(.vertical,8)
        }.paper().navigationTitle("Lịch").navigationBarTitleDisplayMode(.inline).toolbar { Button("Hôm nay"){ b.day = .today } }
        .simultaneousGesture(DragGesture(minimumDistance:45).onEnded{ v in
            if abs(v.translation.width)>abs(v.translation.height)*2 {
                let n = v.translation.width<0 ? 1 : -1
                b.day = mode==0 ? Day(x.id+7*n).safe : x.shift(mode==1 ? n : 12*n)
            }
        })
    }
}
private struct PlanDots:View {
    let items:[Reminder]
    let selected:Bool
    var body:some View {
        HStack(spacing:2) {
            ForEach(items.prefix(3)){ e in
                Circle().fill(selected ? Color.white : inks[e.color]).frame(width:5,height:5)
            }
            if items.count>3 {Text("+").font(.system(size:9,weight:.heavy)).foregroundStyle(selected ? Color.white:Color.primary)}
        }.frame(height:6)
    }
}
