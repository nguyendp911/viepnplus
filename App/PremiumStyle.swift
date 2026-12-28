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
                    }.foregroundStyle(stage<i+1 ? Color.secondary:jadeText)
                    .padding(8).background(jadeText.opacity(trick==i+1 && stage>i ? 0.14:0.05),in:RoundedRectangle(cornerRadius:14))
                    .contentShape(Rectangle())
                }.buttonStyle(PressDepth()).disabled(stage<i+1)
            }
        }.tile()
    }
}
struct WorldThemes:View {
    @AppStorage("world.theme") private var active=0
    @AppStorage("ink") private var ink=0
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
        active=i;ink=[0,1,4,5][i];landscape=[0,1,2,3][i];poster=[3,0,1,2][i];binding=i%3
        AtelierStore.edit([.studio]){d in d.style.object=[6,0,2,1][i];d.style.tone=[0,4,3,5][i];d.style.ink=[0,2,1,3][i]}
        info="Đã cập nhật bảng màu, cảnh lịch, nền trong Studio và Widget Studio."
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
                Toggle("Đổi cả biểu tượng ứng dụng",isOn:$icons)
                Text("Chọn bộ để áp dụng cho ứng dụng, nền lịch và mẫu Widget Studio. Ảnh cá nhân vẫn được giữ. Hình nền iPhone được xuất riêng.").font(.footnote)
                ForEach(0..<4,id:\.self){i in
                    Button {Task{await apply(i)}} label:{
                        HStack {
                            PrintMark(art[i],88)
                            Text(names[i]).font(titleFace(22))
                            Spacer()
                            if i==active {Image(systemName:"checkmark.seal.fill")}
                        }.padding(13).foregroundStyle(.white)
                            .background(LinearGradient(colors:[AtelierCard.tint[[0,4,3,5][i]],.black],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
                    }.buttonStyle(.plain).disabled(working)
                }
                if !info.isEmpty {Text(info)}
                NavigationLink("Xuất nền màn hình khóa"){LockStudio(selected:.today)}
            }.padding()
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
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                DatePicker("Ngày sinh",selection:Binding(get:{Day(birth).safe.date},set:{birth=Day($0).safe.id;confirmed=true}),in:Day(Day.range.lowerBound).date...Date(),displayedComponents:.date)
                if !confirmed {Button("Xác nhận mốc bắt đầu"){UserDefaults.standard.set(birth,forKey:"life.born");confirmed=true}}
                else {
                    let lived=LifePlanner.weeks(Day(birth),.today)
                    Text("\(lived) tuần đã qua").font(titleFace(26))
                    Stepper("Khung nhìn \(years) năm",value:$years,in:20...120,step:10)
                    let marks=Set(milestones.map{LifePlanner.weeks(Day(birth),Day($0.start))})
                    Canvas {ctx,size in
                        let side=size.width/52
                        for i in 0..<(52*years) {
                            let rect=CGRect(x:CGFloat(i%52)*side,y:CGFloat(i/52)*side,width:side*0.80,height:side*0.80)
                            let color:Color=marks.contains(i) ? .orange : i==lived ? .pink:i<lived ? .teal:.gray.opacity(0.23)
                            ctx.fill(Path(roundedRect:rect,cornerRadius:1.25),with:.color(color))
                        }
                    }.aspectRatio(52.0/CGFloat(years),contentMode:.fit)
                    Text("Mỗi ô là một tuần. Xanh là thời gian đã qua, hồng là tuần này, cam là cột mốc. Mỗi hàng có 52 tuần.").font(.footnote)
                    TextField("Dự định mới",text:$goal).textFieldStyle(.roundedBorder)
                    DatePicker("Ngày mục tiêu",selection:$date,displayedComponents:.date)
                    Button("Thêm cột mốc"){
                        let r=Reminder(start:Day(date).safe.id,title:goal,countdown:true,category:2)
                        if book.save(book.events+[r]) {goal=""}
                    }.disabled(goal.isEmpty)
                    ForEach(milestones){r in
                        Button {book.edit=r} label:{LabeledContent(r.title,value:Day(r.start).label)}.tile()
                    }
                }
            }.padding()
        }.paper().navigationTitle("Dòng đời")
    }
}
