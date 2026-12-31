import SwiftUI
import WidgetKit

struct EvolutionPanel:View {
    var pet:ViePet
    @AppStorage("pet.trick") private var trick=0
    private var stage:Int {pet.points>=30 ? 3:pet.points>=15 ? 2:pet.points>=5 ? 1:0}
    var body:some View {
        let goals=[5,15,30,30]
        VStack(alignment:.leading,spacing:8) {
            HStack {
                PrintMark(pet.art,59)
                VStack(alignment:.leading) {
                    Text(["Bé con","Bạn nhỏ","Trưởng thành","Ngôi sao"][stage]).font(titleFace(20))
                    Text(["Tinh nghịch","Năng động","Dịu dàng"][pet.kind]+" · \(pet.points) tim").font(.subheadline)
                }
            }
            if stage<3 {
                ProgressView(value:Double(pet.points),total:Double(goals[stage])).tint(.orange)
                Text("Thêm \(goals[stage]-pet.points) tim để lớn lên.").font(.footnote)
            }
            Text("Tuyệt chiêu trong phòng chơi").font(.subheadline.bold())
            ForEach(0..<3,id:\.self){i in
                Button {
                    trick=trick==i+1 ? 0:i+1
                } label:{
                    HStack(spacing:11){
                        Image(systemName:["face.smiling","arrow.triangle.2.circlepath","hare.fill"][i])
                            .frame(width:34,height:34).background(jadeText.opacity(0.13),in:Circle())
                        Text(["Nghiêng đầu khi chào","Xoay khi nhảy","Vẫy tai nhanh"][i]).font(.subheadline.weight(.semibold))
                        Spacer()
                        if stage<i+1 {Label("\(goals[i]) tim",systemImage:"lock.fill").font(.caption.bold())}
                        else {Image(systemName:trick==i+1 ? "checkmark.circle.fill":"circle").font(.title3)}
                    }.foregroundStyle(stage<i+1 ? Porcelain.quiet:jadeText)
                    .padding(8).keyFace(false)
                    .contentShape(Rectangle())
                }.buttonStyle(PressDepth()).disabled(stage<i+1)
            }
        }.tile()
    }
}
struct WorldThemes:View {
    @AppStorage("world.theme") private var active=0
    @AppStorage("ink") private var ink=1
    @AppStorage("landscape") private var landscape=0
    @AppStorage("posterArt") private var poster=0
    @AppStorage("lunarBinding") private var binding=0
    @State private var icons=true
    @State private var info=""
    @State private var working=false
    private let names=["Lịch Việt","Đảo ngọc","Hoàng kim","Sen tím"]
    private let art=["DeskKarst","WorldIsland","WorldDragon","WorldLotus"]
    private func apply(_ i:Int) async {
        working=true;defer{working=false}
        active=i;ink=[1,1,4,5][i];landscape=[0,1,2,3][i];poster=[3,0,1,2][i];binding=i%3
        AtelierStore.edit([.studio]){d in d.style.object=[6,0,2,1][i];d.style.tone=[0,4,3,5][i];d.style.ink=[0,2,1,3][i]}
        info="Đã cập nhật bảng màu, cảnh lịch, nền màn hình khóa và Widget Studio."
        guard icons else{return}
        let app=UIApplication.shared
        guard app.supportsAlternateIcons else{info+=" Máy chưa hỗ trợ đổi biểu tượng.";return}
        let icon=i==0 ? nil:["JadeIcon","GoldIcon","LotusIcon"][i-1]
        if app.alternateIconName != icon {
            do {try await app.setAlternateIconName(icon)}
            catch{info+=" Không đổi được biểu tượng. "+error.localizedDescription}
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                VStack(alignment:.leading,spacing:8) {
                    Toggle("Đổi cả biểu tượng ứng dụng",isOn:$icons)
                    Text("Chọn bộ để áp dụng cho ứng dụng, nền lịch và mẫu Widget Studio. Ảnh cá nhân vẫn được giữ. Hình nền iPhone được xuất riêng.").font(.footnote).foregroundStyle(Porcelain.quiet)
                }.tile()
                ForEach(0..<4,id:\.self){i in
                    Button {Task{await apply(i)}} label:{
                        HStack {
                            PrintMark(art[i],88)
                            Text(names[i]).font(titleFace(22))
                            Spacer()
                            if i==active {Image(systemName:"checkmark.seal.fill")}
                        }.padding(13).foregroundStyle(.white)
                            .slab(in:RoundedRectangle(cornerRadius:22,style:.continuous),tone:i==3 ? Color(red:0.42,green:0.31,blue:0.62):AtelierCard.tint[[0,4,3][i]],depth:5)
                    }.buttonStyle(PressDepth()).disabled(working)
                }
                if !info.isEmpty {Text(info)}
                NavigationLink("Xuất nền màn hình khóa"){LockStudio(selected:.today)}.buttonStyle(SoftAction(wide:true))
            }.pageEdge()
        }.paper().navigationTitle("Chủ đề đồng bộ")
    }
}

struct LifeWeeks:View {
    @EnvironmentObject var book:Book
    @AppStorage("life.born") private var birth=Day.today.shift(-240).id
    @State private var years=90
    @State private var goal=""
    @State private var date=Date().addingTimeInterval(86400*30)
    @State private var selected:Int?
    @State private var confirmed=UserDefaults.standard.object(forKey:"life.born") != nil
    private var milestones:[Reminder] {book.events.filter{$0.start>=birth && ($0.countdown==true || $0.badge==2)}.sorted{$0.start<$1.start}}
    private func legend(_ name:String,_ color:Color)->some View {
        HStack(spacing:5) {RoundedRectangle(cornerRadius:3).fill(color).frame(width:11,height:11);Text(name).font(.caption)}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                let lived=LifePlanner.weeks(Day(birth),.today)
                ToolHero("AtSand","Dòng đời",confirmed ? "Mỗi ô là một tuần bạn đã sống và sẽ sống.":"Chọn ngày sinh để vẽ các tuần của bạn."){
                    if confirmed {
                        HStack(spacing:9) {
                            FigureTile(value:lived.formatted(.number.locale(Locale(identifier:"vi_VN"))),caption:"Tuần đã qua",icon:"hourglass.bottomhalf.filled")
                            FigureTile(value:max(0,52*years-lived).formatted(.number.locale(Locale(identifier:"vi_VN"))),caption:"Đến \(years) tuổi",icon:"sparkles")
                        }
                    }
                }
                VStack(spacing:12) {
                    DatePicker("Ngày sinh",selection:Binding(get:{Day(birth).safe.date},set:{birth=Day($0).safe.id;confirmed=true}),in:Day(Day.range.lowerBound).date...Date(),displayedComponents:.date)
                    if confirmed {Stepper(value:$years,in:20...120,step:10){LabeledContent("Khung nhìn",value:"\(years) năm")}}
                    else {Button("Xác nhận mốc bắt đầu"){UserDefaults.standard.set(birth,forKey:"life.born");confirmed=true}.buttonStyle(SolidAction())}
                }.tile()
                if confirmed {
                    let marks=Set(milestones.map{LifePlanner.weeks(Day(birth),Day($0.start))})
                    VStack(alignment:.leading,spacing:12) {
                        Canvas {ctx,size in
                            let side=size.width/52
                            for i in 0..<(52*years) {
                                let rect=CGRect(x:CGFloat(i%52)*side,y:CGFloat(i/52)*side,width:side*0.80,height:side*0.80)
                                let color:Color=marks.contains(i) ? .orange : i==lived ? .pink:i<lived ? .teal:.gray.opacity(0.23)
                                ctx.fill(Path(roundedRect:rect,cornerRadius:1.25),with:.color(color))
                            }
                        }.aspectRatio(52.0/CGFloat(years),contentMode:.fit).accessibilityLabel("\(lived) tuần đã qua trong khung \(years) năm")
                        FlowRow(gap:12) {
                            legend("Đã qua",.teal);legend("Tuần này",.pink);legend("Cột mốc",.orange)
                            Text("Mỗi hàng 52 tuần").font(.caption).foregroundStyle(Porcelain.quiet)
                        }
                    }.tile()
                    Text("Cột mốc").font(titleFace(20))
                    VStack(spacing:12) {
                        TextField("Dự định mới",text:$goal).textFieldStyle(WellField())
                        DatePicker("Ngày mục tiêu",selection:$date,displayedComponents:.date)
                        Button("Thêm cột mốc"){
                            let r=Reminder(start:Day(date).safe.id,title:goal,countdown:true,category:2)
                            if book.save(book.events+[r]) {goal=""}
                        }.buttonStyle(SolidAction()).disabled(goal.isEmpty)
                    }.tile()
                    ForEach(milestones){r in
                        Button {book.edit=r} label:{
                            DateLine(day:Day(r.start),title:r.title,detail:r.start>Day.today.id ? "Còn \(r.start-Day.today.id) ngày · "+Day(r.start).label:Day(r.start).label).tile(12)
                        }.buttonStyle(PressDepth())
                    }
                }
            }.pageEdge()
        }.paper().navigationTitle("Dòng đời")
    }
}
