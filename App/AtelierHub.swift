import SwiftUI
import WidgetKit

struct AtelierSample:View {
    let kind:AtelierKind
    let data:AtelierData
    let date:Date
    var family:WidgetFamily = .systemMedium
    var weather:Forecast.Current?
    var body:some View {
        let tile=AtelierCard(kind:kind,data:data,date:date,family:family,weather:weather)
        tile.background{tile.background}
            .clipShape(RoundedRectangle(cornerRadius:23,style:.continuous))
            .shadow(color:.black.opacity(0.13),radius:6,y:4)
            .allowsHitTesting(false)
    }
}
struct AtelierLink:View {
    var body:some View {
        NavigationLink {AtelierHub().toolbar(.visible,for:.navigationBar)} label:{
            HStack(spacing:11){
                PrintMark("AtSpring",56)
                VStack(alignment:.leading,spacing:4){
                    Text("Widget Studio").font(.headline)
                    Text("Bốn mùa · Nhà Việt · Quà mỗi ngày").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }.tile(12).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("atelier.open")
    }
}
struct AtelierHub:View {
    @State private var data=AtelierStore.read()
    @State private var size=0
    @State private var weather:Forecast.Current?
    var body:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:15){
                HStack{
                    VStack(alignment:.leading,spacing:4) {
                        Text("Bộ sưu tập 3D").font(titleFace(26))
                        Text("Chạm để dùng thử và tùy chỉnh").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    NavigationLink{AtelierGifts()} label:{PrintMark("AtGift",51)}.accessibilityLabel("Quà mỗi ngày")
                }
                NavigationLink {AtelierDetail(kind:.studio)} label:{
                    Label("Tạo widget của bạn",systemImage:"paintpalette.fill")
                        .font(.headline).frame(maxWidth:.infinity,minHeight:48)
                        .background(pine,in:RoundedRectangle(cornerRadius:16)).foregroundStyle(.white)
                }.buttonStyle(.plain).accessibilityIdentifier("atelier.create")
                AtelierPrivacy()
                Picker("Kích thước",selection:$size) {
                    Text("Vừa").tag(0)
                    Text("Nhỏ").tag(1)
                    Text("Lớn").tag(2)
                }.pickerStyle(.segmented)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:14),count:size==1 ? 2:1),spacing:18){
                    ForEach(AtelierKind.allCases){k in
                        NavigationLink {AtelierDetail(kind:k)} label:{
                            VStack(spacing:7){
                                AtelierSample(kind:k,data:data,date:Date(),family:size==1 ? .systemSmall:size==2 ? .systemLarge:.systemMedium,weather:k == .today ? weather:nil)
                                    .aspectRatio(size==1 ? 1:size==2 ? 0.96:2.13,contentMode:.fit)
                                HStack {
                                    Text(k.title).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7)
                                    Spacer(minLength:2)
                                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                                }.padding(.horizontal,4)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("atelier."+k.rawValue)
                    }
                }
            }.padding(16)
        }.paper().navigationTitle("Widget Studio").navigationBarTitleDisplayMode(.inline)
            .task{
                data=AtelierStore.read()
                weather=await Forecast.reading(data.style.city)
            }
    }
}

struct AtelierDetail:View {
    let kind:AtelierKind
    @EnvironmentObject private var book:Book
    @State private var data=AtelierStore.read()
    @State private var saved=false
    @State private var weather:Forecast.Current?
    @State private var offset=0
    @State private var previewSeason:Int?
    @State private var manual=false
    @State private var chosen=Date().addingTimeInterval(86400)
    @State private var at=Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        Group {
            switch kind {
            case .pet:PetRoom()
            case .family:AtelierHouse()
            case .reward:AtelierGifts()
            case .tree:AlbumTimeline()
            default:editor
            }
        }
    }
    private var date:Date {
        let base=Day(at)
        if let s=previewSeason {
            for i in 0...370 {
                let d=Day(base.id+i)
                if AtelierData.season(d)==s{return d.date}
            }
        }
        return kind == .flip ? Day(base.id+offset).safe.date:at
    }
    private func commit(){
        if kind == .sand {
            data.style.destination=manual ? chosen:nil
            data.style.started=manual ? Date():nil
        }
        AtelierStore.edit([kind]){d in
            switch kind {
            case .today:d.style.city=data.style.city
            case .flip:d.style.finish=data.style.finish
            case .sand:
                d.style.destination=data.style.destination
                d.style.started=data.style.started
                d.style.occasion=data.style.occasion
            case .studio:
                d.style.object=data.style.object
                d.style.tone=data.style.tone
                d.style.ink=data.style.ink
                d.style.reversed=data.style.reversed
                d.style.headline=String(data.style.headline.prefix(28))
            default:break
            }
        }
        saved=true
    }
    private var demo:AtelierData {
        var d=data
        if kind == .sand {
            d.style.destination=manual ? chosen:nil
            if chosen != data.style.destination {d.style.started=Date()}
        }
        return d
    }
    private var editor:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                AtelierSample(kind:kind,data:demo,date:date,weather:weather)
                    .aspectRatio(2.13,contentMode:.fit)
                Text(kind.hint).font(.subheadline).foregroundStyle(.secondary)
                options
                if kind != .season {
                    Button(action:commit){
                        Label(saved ? "Đã lưu":"Lưu cho widget",systemImage:saved ? "checkmark.circle.fill":"checkmark")
                            .frame(maxWidth:.infinity,minHeight:36)
                    }.buttonStyle(.borderedProminent).tint(pine).accessibilityIdentifier("atelier.save")
                }
                VStack(alignment:.leading,spacing:9){
                    Text("Đặt lên màn hình chính").font(titleFace(20))
                    Text("Giữ vùng trống trên màn hình chính, chọn thêm tiện ích, tìm Lịch Việt hoặc ViePN Plus và chọn “"+kind.title+" 3D”.")
                    if kind == .studio {Text("Trong Sửa tiện ích, chọn Theo Widget Studio để dùng mẫu vừa lưu. Bạn cũng có thể chọn một mẫu riêng cho từng widget.")}
                    if PetHome.shared==nil {
                        Text("Bản cài hiện tại chưa kết nối App Group. Cần ký ứng dụng và tiện ích cùng nhóm để đồng bộ cài đặt và dữ liệu.").foregroundStyle(.orange)
                    }
                }.font(.subheadline).tile()
                AtelierSample(kind:kind,data:demo,date:date,family:.systemLarge,weather:weather).aspectRatio(0.96,contentMode:.fit)
            }.padding(17)
        }.paper().navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline)
        .onAppear {
            manual=data.style.destination != nil
            if let end=data.style.destination {chosen=end}
        }
        .task(id:data.style.city){
            guard kind == .today else{return}
            weather=nil
            let result=await Forecast.reading(data.style.city)
            if !Task.isCancelled {weather=result}
        }
        .onChange(of:data.style){_,_ in saved=false}
        .onChange(of:chosen){_,_ in saved=false}
        .onChange(of:manual){_,_ in saved=false}
        .onReceive(Timer.publish(every:30,on:.main,in:.common).autoconnect()){now in at=now}
    }
    @ViewBuilder private var options:some View {
        switch kind {
        case .studio:design
        case .today:
            Picker("Thành phố",selection:$data.style.city){
                ForEach(cities.indices,id:\.self){i in Text(cities[i]).tag(i)}
            }.pickerStyle(.segmented)
            if weather==nil {Text("Chưa có dữ liệu thời tiết. Tạm hiển thị tiết khí.").font(.footnote).foregroundStyle(.secondary)}
            Link("Thời tiết từ Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption)
            AtelierPrivacy()
            NavigationLink("Mở Kế hoạch"){Events()}
        case .sand:
            Toggle("Đặt mốc riêng",isOn:$manual)
            if manual {
                TextField("Tên sự kiện",text:$data.style.occasion).textFieldStyle(.roundedBorder)
                DatePicker("Đếm đến",selection:$chosen,in:Day(Day.range.lowerBound).date...Day(Day.range.upperBound).date).environment(\.timeZone,zone)
                if chosen<=Date(){Text("Mốc này đã qua. Hãy chọn giờ khác để đếm tiếp.").font(.footnote)}
            } else {
                Text("Tự chọn cuộc hẹn chưa hoàn thành gần nhất. Nếu lịch trống, đồng hồ đếm đến nửa đêm.").font(.footnote)
            }
            AtelierPrivacy()
        case .flip:
            MechanicalCalendar(day:Day(date),finish:data.style.finish)
            HStack {
                Button {offset-=1} label:{Image(systemName:"chevron.left").frame(width:44,height:44)}
                Spacer()
                Button("Hôm nay"){offset=0}
                Spacer()
                Button {offset+=1} label:{Image(systemName:"chevron.right").frame(width:44,height:44)}
            }.buttonStyle(.bordered)
            Picker("Chất liệu",selection:$data.style.finish){
                ForEach(AtelierStyle.finishes.indices,id:\.self){i in Text(AtelierStyle.finishes[i]).tag(i)}
            }.pickerStyle(.segmented)
        case .season:
            Picker("Xem mùa",selection:Binding(get:{previewSeason ?? AtelierData.season(.today)},set:{previewSeason=$0})){
                ForEach(0..<4,id:\.self){i in Text(["Xuân","Hạ","Thu","Đông"][i]).tag(i)}
            }.pickerStyle(.segmented)
            if previewSeason != nil {Button("Trở về mùa hiện tại"){previewSeason=nil}}
            Text("Xem thử ngày "+Day(date).label).font(.caption)
            NavigationLink("Khám phá 24 tiết khí"){SeasonGuide(x:Day(date))}
        default:EmptyView()
        }
    }
    private var design:some View {
        VStack(alignment:.leading,spacing:14){
            TextField("Lời nhắn · tối đa 28 ký tự",text:$data.style.headline).textFieldStyle(.roundedBorder)
                .onChange(of:data.style.headline){_,s in if s.count>28 {data.style.headline=String(s.prefix(28))}}
            Text("Vật thể · "+AtelierStyle.objects[data.style.object]).font(.headline)
            ScrollView(.horizontal,showsIndicators:false){
                HStack {
                    ForEach(AtelierStyle.art.indices,id:\.self){i in
                        Button {data.style.object=i} label:{
                            PrintMark(AtelierStyle.art[i],62).padding(6)
                                .background(Color.secondary.opacity(0.08),in:RoundedRectangle(cornerRadius:16))
                                .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(data.style.object==i ? vermilion:Color.clear,lineWidth:2))
                        }.accessibilityLabel(AtelierStyle.objects[i])
                    }
                }
            }
            swatches("Nền",AtelierStyle.tones,AtelierCard.tint,$data.style.tone)
            swatches("Chữ",AtelierStyle.inks,AtelierCard.pens,$data.style.ink)
            Toggle("Đảo vị trí chữ và vật thể",isOn:$data.style.reversed)
        }.tile()
    }
    private func swatches(_ title:String,_ names:[String],_ colors:[Color],_ index:Binding<Int>)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(title+" · "+names[index.wrappedValue]).font(.subheadline.bold())
            HStack(spacing:6) {
                ForEach(names.indices,id:\.self){i in
                    Button {index.wrappedValue=i} label:{
                        Circle().fill(colors[i].gradient).frame(width:33,height:33)
                            .overlay(Circle().stroke(Color.secondary.opacity(0.40)))
                            .padding(3).overlay(Circle().strokeBorder(index.wrappedValue==i ? Color.primary:Color.clear,lineWidth:2))
                    }.accessibilityLabel(names[i])
                }
            }
        }
    }
}

struct AtelierPrivacy:View {
    @EnvironmentObject private var book:Book
    @AppStorage("protect.v3") private var protection=false
    @State private var enabled=AtelierStore.read().personal
    @State private var busy=false
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            Toggle("Tên và ảnh trên widget",isOn:$enabled).disabled(busy || protection)
                .onChange(of:enabled){_,value in
                    busy=true
                    Task {await AtelierSync.setPersonal(value,events:book.events);busy=false}
                }
            Text("Cho phép hiện tên lịch, thành viên, sinh nhật, ngày giỗ và tối đa 4 ảnh nhỏ của album trên màn hình chính. Tắt để xóa bản sao của widget.").font(.caption).foregroundStyle(.secondary)
            if busy {ProgressView()}
            if PetHome.shared==nil {
                Text("Chưa có App Group chung. Widget trên màn hình chính chưa nhận được dữ liệu cá nhân.").font(.footnote).foregroundStyle(.orange)
            }
        }.tile()
    }
}

private struct MechanicalCalendar:View {
    let day:Day
    let finish:Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var angle=0.0
    @State private var shown:Day?
    var body:some View {
        FlipBoard(day:shown ?? day,finish:finish,side:166)
            .rotation3DEffect(.degrees(angle),axis:(x:1,y:0,z:0),perspective:0.65)
            .frame(maxWidth:.infinity).padding(.vertical,8)
            .background(pine.gradient,in:RoundedRectangle(cornerRadius:23))
            .task(id:day.id){
                guard !reduce,let previous=shown else{shown=day;angle=0;return}
                let sign=previous.id<day.id ? 1.0:-1.0
                withAnimation(.easeIn(duration:0.15)){angle=89*sign}
                try? await Task.sleep(for:.milliseconds(160))
                guard !Task.isCancelled else{return}
                shown=day;angle = -89*sign
                try? await Task.sleep(for:.milliseconds(12))
                if !Task.isCancelled {withAnimation(.spring(duration:0.36)){angle=0}}
            }
    }
}
