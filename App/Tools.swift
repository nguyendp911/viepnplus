import SwiftUI
import PhotosUI
import UniformTypeIdentifiers


let elements = "Hải Trung Kim|Lư Trung Hỏa|Đại Lâm Mộc|Lộ Bàng Thổ|Kiếm Phong Kim|Sơn Đầu Hỏa|Giản Hạ Thủy|Thành Đầu Thổ|Bạch Lạp Kim|Dương Liễu Mộc|Tuyền Trung Thủy|Ốc Thượng Thổ|Tích Lịch Hỏa|Tùng Bách Mộc|Trường Lưu Thủy|Sa Trung Kim|Sơn Hạ Hỏa|Bình Địa Mộc|Bích Thượng Thổ|Kim Bạch Kim|Phú Đăng Hỏa|Thiên Hà Thủy|Đại Trạch Thổ|Thoa Xuyến Kim|Tang Đố Mộc|Đại Khê Thủy|Sa Trung Thổ|Thiên Thượng Hỏa|Thạch Lựu Mộc|Đại Hải Thủy".components(separatedBy:"|")
extension Day {
    var direct:Int { (branch+24-((termID+3)%24)/2-2)%12 }
    var star:Int { (id+2440588+11)%28 }
    var mansion:String { "Giác Cang Đê Phòng Tâm Vĩ Cơ Đẩu Ngưu Nữ Hư Nguy Thất Bích Khuê Lâu Vị Mão Tất Chủy Sâm Tỉnh Quỷ Liễu Tinh Trương Dực Chẩn".components(separatedBy:" ")[star] }
    var direction:String {
        let dirs = ["Đông Nam","Đông Nam","Đông","Đông","Bắc","Bắc","Đông","Đông","Nam","Nam"]
        return dirs[(id+2440637)%10]
    }
    var duty:String { "Kiến Trừ Mãn Bình Định Chấp Phá Nguy Thành Thu Khai Bế".components(separatedBy:" ")[direct] }
    var spirit:String { "Thanh Long|Minh Đường|Thiên Hình|Chu Tước|Kim Quỹ|Kim Đường|Bạch Hổ|Ngọc Đường|Thiên Lao|Huyền Vũ|Tư Mệnh|Câu Trần".components(separatedBy:"|")[(branch+24-2*((lm-1)%6))%12] }
    func daylight(_ lat:Double,_ lon:Double) -> String {
        let a = 2*Double.pi*Double((vn.ordinality(of:.day,in:.year,for:date) ?? 1)-1)/365
        let delta = 0.006918-0.399912*cos(a)+0.070257*sin(a)-0.006758*cos(2*a)+0.000907*sin(2*a)-0.002697*cos(3*a)+0.00148*sin(3*a)
        let eq = 229.18*(0.000075+0.001868*cos(a)-0.032077*sin(a)-0.014615*cos(2*a)-0.040849*sin(2*a))
        let p = lat*Double.pi/180
        let half = 720*acos(cos(90.833*Double.pi/180)/(cos(p)*cos(delta))-tan(p)*tan(delta))/Double.pi
        func hm(_ h:Double)->String {let n = Int(h.rounded());return String(format:"%02d:%02d",n/60,n%60)}
        let noon = 1140-4*lon-eq
        return hm(noon-half)+" – "+hm(noon+half)
    }
}
let jobs = ["Cưới hỏi","Khai trương","Động thổ","Nhập trạch","Mua xe","Xuất hành","Ký hợp đồng","Chuyển nhà","Cắt tóc"]
let rules = [[4,8],[10,8,2],[0,4,8],[4,8,10],[8,9],[0,10],[4,8],[1,8,10],[1,3]]
struct Detail:View {
    let x:Day
    func hourLabel(_ h:Int)->String {
        let start = (h*2+23)%24
        let end = h*2+1
        return "\(start)h – \(end)h"
    }
    @AppStorage("city") var city = 0
    var body:some View {
        List {
            ToolHero(x.sign,"Ngày "+x.name,weekdays[x.week]+", "+x.label+" · Âm "+x.lunar){
                HStack(spacing:9) {
                    FigureTile(value:x.duty,caption:"Trực",icon:"seal.fill")
                    FigureTile(value:x.lucky ? "Hoàng đạo":"Hắc đạo",caption:x.spirit,icon:x.lucky ? "sun.max.fill":"moon.fill")
                }
            }.bareRow()
            NavigationLink { SeasonGuide(x:x) } label: { ArtRow(art:"SolarDay",title:"Tiết "+x.term,subtitle:"Xem 24 tiết khí") }
            Section("Xem ngày") {
                LabeledContent("Nạp âm ngày",value:elements[(x.id+2440637)%60/2])
                LabeledContent("Nhị thập bát tú",value:x.mansion)
                LabeledContent("Xung chi",value:animals[(x.branch+6)%12])
                LabeledContent("Hỷ thần",value:["Đông Bắc","Tây Bắc","Tây Nam","Nam","Đông Nam"][(x.id+2440637)%5])
                LabeledContent("Tài thần",value:x.direction)
                let elem = elements[(x.id+2440637)%60/2].components(separatedBy:" ").last ?? ""
                let chain = ["Kim","Thủy","Mộc","Hỏa","Thổ"]
                if let pos = chain.firstIndex(of:elem) {
                    LabeledContent("Tương sinh",value:elem+" sinh "+chain[(pos+1)%5])
                    LabeledContent("Tương khắc",value:elem+" khắc "+chain[(pos+2)%5])
                }
                let suitable = jobs.indices.filter { rules[$0].contains(x.direct) }.map{jobs[$0]}
                VStack(alignment:.leading,spacing:8) {
                    Text("Việc hợp ngày").font(.subheadline.bold())
                    if suitable.isEmpty {Text("Theo bộ lọc này nên hoãn việc lớn.").font(.subheadline).foregroundStyle(.secondary)}
                    FlowRow {ForEach(suitable,id:\.self){Chip($0)}}
                }.padding(.vertical,5)
                let avoid = jobs.indices.filter { !rules[$0].contains(x.direct) }.map{jobs[$0]}
                if !avoid.isEmpty {
                    VStack(alignment:.leading,spacing:8) {
                        Text("Không ưu tiên").font(.subheadline.bold())
                        FlowRow {ForEach(avoid,id:\.self){Chip($0,tone:.gray)}}
                    }.padding(.vertical,5)
                }
                Text("Quan niệm dân gian để tham khảo. Bộ lọc dùng trực ngày, hoàng đạo và chi xung.").font(.caption)
            }
            Section("Mặt trời và mặt trăng") {
                ArtRow(art:"Watch",title:"Nhịp mặt trời")
                Picker("Thành phố",selection:$city){Text("Hà Nội").tag(0);Text("Đà Nẵng").tag(1);Text("TP.HCM").tag(2)}
                LabeledContent("Mọc – lặn (ước tính)",value:x.daylight([21.03,16.05,10.78][city],[105.85,108.2,106.7][city]))
                let light = Int(50-50*cos(Double(x.ld-1)*2*Double.pi/29.53))
                Label("Trăng \(x.ld<16 ? "lớn" : "khuyết") · sáng khoảng \(light)%",systemImage:x.ld<8 ? "moonphase.waxing.crescent" : x.ld<14 ? "moonphase.waxing.gibbous" : x.ld<17 ? "moonphase.full.moon" : "moonphase.waning.crescent")
            }
            Section("Can chi giờ") {
                ForEach(0..<12,id:\.self){ h in
                    let good=x.hours.contains(h)
                    HStack(spacing:12) {
                        PrintMark(zodiacArt[h],35)
                        VStack(alignment:.leading,spacing:1) {
                            Text(stems[((x.id+2440637)*2+h)%10]+" "+animals[h]).font(.subheadline.weight(.semibold))
                            Text(hourLabel(h)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if good {Chip("Hoàng đạo",tone:.orange)}
                    }.listRowBackground(good ? wheat.opacity(0.20):Color(uiColor:.secondarySystemGroupedBackground))
                }
            }
        }.paper().navigationTitle(x.name)
    }
}
struct Tools:View {
    /// Opens a single tool instead of the whole menu.
    var only:Int?
    @AppStorage("city") var city = 0
    @State var weather = "Chạm để tải"

    @EnvironmentObject var b:Book
    @State var year = Day.today.ly
    @State var month = 1
    @State var day = 1
    @State var born = 1990
    @State var job = 0
    @State var leap = false
    @State var end = Day.today.shift(3).date
    @AppStorage("favorites") var favorites = ""
    var x:Day { b.day }
    var palace:String {
        let sum = String(born).compactMap { $0.wholeNumberValue }.reduce(0,+)
        let male = ["Khôn","Khảm","Ly","Cấn","Đoài","Càn","Khôn","Tốn","Chấn"]
        let female = ["Tốn","Cấn","Càn","Đoài","Cấn","Ly","Khảm","Khôn","Chấn"]
        return male[sum%9]+" / "+female[sum%9]
    }
    var days:[Day] {
        let stop = min(x.id+365,Day(end).id)
        guard stop >= x.id else { return [] }
        let birthBranch = (born-4)%12
        return (x.id...stop).compactMap { n -> Day? in
            let candidate = Day(n)
            guard candidate.lucky, rules[job].contains(candidate.direct), (candidate.branch+6)%12 != birthBranch else { return nil }
            return candidate
        }
    }
    var matches:some View {
        List {
            ToolHero(jobArt[job],jobs[job],days.isEmpty ? "Không có ngày hợp trong khoảng này.":"\(days.count) ngày hợp từ "+x.label+".").bareRow()
            if days.isEmpty {EmptyHint(art:"SolarDay",title:"Chưa tìm thấy ngày",note:"Quay lại và nới rộng khoảng ngày.")}
            Section {
                ForEach(days){ a in
                    HStack {
                        NavigationLink{ Detail(x:a) } label:{DateLine(day:a,title:"Ngày "+a.name,detail:weekdays[a.week]+" · Trực "+a.duty+" · Âm "+a.lunar)}
                        Button("Lưu ngày",systemImage:saved.contains(a.id) ? "star.fill" : "star") {
                            favorites = (saved.contains(a.id) ? saved.filter{$0 != a.id} : saved+[a.id]).map{String($0)}.joined(separator:",")
                        }.buttonStyle(RoundAction(tone:saved.contains(a.id) ? .orange:.secondary))
                    }
                }
            } footer:{Text("Lọc theo hoàng đạo, trực phù hợp và tránh chi xung năm sinh. Tối đa 366 ngày. Chạm sao để lưu.")}
        }.paper().navigationTitle(jobs[job])
    }
    var converter:some View {
        Form {
            if let a = Day.from(year,month,day,leap) {
                ToolHero(a.sign,a.label,weekdays[a.week]+" · Ngày "+a.name){
                    Text("Âm \(day)/\(month)"+(leap ? " nhuận":"")+" · Năm "+lunarYearName(year)).font(.subheadline.weight(.semibold))
                }.bareRow()
            } else {
                ToolHero("Swap","Không có ngày này","Tháng âm này thiếu ngày hoặc không nhuận.").bareRow()
            }
            Section {
                Picker("Năm",selection:$year){ForEach(1899...2100,id:\.self){Text(String($0)+" · "+lunarYearName($0)).tag($0)}}
                Stepper(value:$month,in:1...12){LabeledContent("Tháng",value:month==1 ? "Giêng":month==12 ? "Chạp":String(month))}
                Stepper(value:$day,in:1...30){LabeledContent("Ngày",value:String(day))}
                Toggle("Tháng nhuận",isOn:$leap)
            } header:{PartTitle("Ngày âm lịch")}
            Button("Mở ngày này trong Lịch"){if let a = Day.from(year,month,day,leap) {b.open(a)}}
                .buttonStyle(SolidAction()).disabled(Day.from(year,month,day,leap)==nil).bareRow()
        }.paper().navigationTitle("Đổi ngày âm")
    }
    var saved:[Int] { favorites.split(separator:",").compactMap{Int($0)} }
    var weatherView:some View {
        Form {
            let part=weather.components(separatedBy:" · ")
            let ready=weather.contains("°")
            ToolHero("Weather",ready ? part[0]:cities[city],ready ? cities[city]+" · "+part.dropFirst().joined(separator:" · "):weather=="Chạm để tải" ? "Bấm nút bên dưới để xem thời tiết lúc này.":weather).bareRow()
            Section {
                Picker("Thành phố",selection:$city) { ForEach(0..<3,id:\.self){Text(cities[$0]).tag($0)} }.pickerStyle(.segmented).onChange(of:city){ _,_ in weather = "Chạm để tải" }
                Button {
                    let current = city
                    weather = "Đang cập nhật…"
                    Task {
                        let info = await Forecast.summary(current)
                        if current == city {weather = info ?? "Mất kết nối · Thử lại"}
                    }
                } label:{Label(ready ? "Cập nhật lại":"Xem thời tiết",systemImage:"arrow.clockwise")}
                    .buttonStyle(SolidAction()).disabled(weather=="Đang cập nhật…").bareRow()
            }
            Section {
                LabeledContent("Mặt trời mọc – lặn",value:Day.today.daylight([21.03,16.05,10.78][city],[105.85,108.2,106.7][city]))
                LabeledContent("Tiết khí",value:Day.today.term)
            } header:{PartTitle("Hôm nay")} footer:{Link("Nguồn dự báo · Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)}
        }.paper().navigationTitle("Thời tiết")
    }
    var period:some View {
        Section {
            let last=Day(end),gap=abs(last.id-x.id)
            ToolHero("Span","\(gap) ngày",gap<7 ? "Giữa hai mốc đã chọn.":"\(gap/7) tuần"+(gap%7==0 ? "":" và \(gap%7) ngày")){
                HStack(spacing:10) {
                    DateBadge(day:x)
                    Rectangle().fill(wheat.opacity(0.6)).frame(height:1.5)
                    Image(systemName:last.id>=x.id ? "arrow.right":"arrow.left").foregroundStyle(wheat)
                    Rectangle().fill(wheat.opacity(0.6)).frame(height:1.5)
                    DateBadge(day:last)
                }
            }.bareRow()
            DatePicker("Từ ngày",selection:Binding(get:{x.date},set:{b.day = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
            DatePicker("Đến ngày",selection:$end,in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
            LabeledContent("Âm lịch ngày đầu",value:x.lunar+" · "+x.yearName)
            LabeledContent("Âm lịch ngày cuối",value:last.lunar+" · "+last.yearName)
        }
    }
    var ageInfo:String {
        let age = x.ly-born+1
        guard age>0 else {return ""}
        let start:Int = [2,11,8,5][(born-4)%4]
        let tam = (x.ly+8-start)%12<3 ? "Tam Tai" : "Không Tam Tai"
        let kim = [1,3,6,8].contains(age%9) ? "Kim Lâu" : "Không Kim Lâu"
        let houses = ["Lục Hoang Ốc","Nhất Cát","Nhì Nghi","Tam Địa Sát","Tứ Tấn Tài","Ngũ Thọ Tử"]
        return [tam,kim,houses[(age/10+age%10)%6]].joined(separator:" · ")
    }
    var ageSection:some View {
        Section("Năm sinh âm lịch") {
            ArtRow(art:zodiacArt[(born-4)%12],title:lunarYearName(born),subtitle:elements[(born-4)%60/2])
            Picker("Năm sinh",selection:$born){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
            if x.ly >= born {
                LabeledContent("Tuổi mụ",value:String(x.ly-born+1))
                LabeledContent("Cung phi nam / nữ",value:palace)
                Text(ageInfo).font(.footnote)
            }
        }
    }
    var jobGrid:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10) {
            ForEach(jobs.indices,id:\.self){i in
                Button {job = i} label:{
                    VStack {
                        PrintMark(jobArt[i],60)
                        Text(jobs[i]).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                    }.padding(.vertical,8).frame(maxWidth:.infinity).background(job==i ? vermilion.opacity(0.14) : Color.clear,in:RoundedRectangle(cornerRadius:15))
                }.buttonStyle(.plain)
            }
        }
    }
    var fortune:some View {
        List {
            period
            ageSection
            Section("Ngày tốt · tham khảo") {
                ArtRow(art:"Compass",title:"Chọn việc xem ngày")
                jobGrid
                NavigationLink{matches} label:{Text("Xem \(days.count) ngày hợp · "+jobs[job]).font(.headline).foregroundStyle(jadeText)}
            }
            Section("Đã lưu") {
                if saved.isEmpty {Text("Chạm sao cạnh một ngày để giữ lại ở đây.").font(.subheadline).foregroundStyle(.secondary)}
                ForEach(saved,id:\.self){ i in
                    NavigationLink{Detail(x:Day(i))} label:{DateLine(day:Day(i),title:"Ngày "+Day(i).name,detail:Day(i).label)}
                        .swipeActions{Button("Bỏ",role:.destructive){favorites = saved.filter{$0 != i}.map{String($0)}.joined(separator:",")}}
                }
            }
        }.paper().navigationTitle("Xem ngày tốt")
    }
    let icons = ["Swap","Span","Bronze","Compass","Swallow","Scroll","Weather","Destiny","Frame","SolarDay","Tiles","Watch"]
    let titles = ["Đổi âm dương","Đếm ngày","Vạn niên","Xem ngày tốt","Ngày lễ","Văn khấn","Thời tiết","Tuổi & mệnh","Bộ sưu tập","Tiết khí","Màn hình khóa","Phím tắt"]
    @ViewBuilder func destination(_ i:Int)->some View {
        switch i {
        case 0:converter
        case 1:List {period}.paper().navigationTitle("Đếm ngày")
        case 2:Detail(x:x)
        case 3:fortune
        case 4:Holidays(year:x.y)
        case 5:RiteShelf(x:x)
        case 6:weatherView
        case 7:List {
            ToolHero(zodiacArt[(born-4)%12],"Tuổi "+lunarYearName(born),"Mệnh "+elements[(born-4)%60/2]){
                HStack(spacing:9) {
                    if x.ly>=born {FigureTile(value:String(x.ly-born+1),caption:"Tuổi mụ",icon:"person.fill")}
                    FigureTile(value:palace,caption:"Cung nam / nữ",icon:"circle.grid.3x3.fill")
                }
            }.bareRow()
            Picker("Năm sinh âm lịch",selection:$born){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
            NavigationLink("Xem ngày theo tuổi"){fortune}
        }.paper().navigationTitle("Tuổi & mệnh")
        case 9:SeasonGuide(x:x)
        case 10:LockStudio(selected:x,events:b.events)
        case 11:StudioSetup()
        default:Gallery()
        }
    }
    var body:some View {
        if let only=only {destination(only)} else {menu}
    }
    private var menu:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Button { b.open(x) } label:{
                    HStack {
                        VStack(alignment:.leading,spacing:7) {
                            Text(x.label+"   ·   "+x.term).font(.subheadline.bold()).foregroundStyle(wheat)
                            Text("Ngày "+x.name).font(titleFace(25))
                            Text("Âm "+x.lunar+" · "+x.yearName).font(.subheadline)
                        }
                        Spacer()
                        PrintMark(x.sign,69).padding(4)
                    }.foregroundStyle(.white).padding(20).background(pine,in:RoundedRectangle(cornerRadius:21))
                }.buttonStyle(.plain)
                NavigationLink {Heritage()} label:{ArtRow(art:"Bronze",title:"Dấu Việt",subtitle:"Lễ hội, chuyện Việt, ẩm thực và phong tục").tile()}.buttonStyle(.plain)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:12) {
                    ForEach(icons.indices,id:\.self){i in
                        NavigationLink {destination(i)} label:{
                            VStack(spacing:10) {
                                PrintMark(icons[i],72)
                                Text(titles[i]).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72)
                            }.frame(maxWidth:.infinity).padding(.vertical,10).tile(6)
                        }.buttonStyle(PressDepth())
                    }
                }
                NavigationLink {ShortcutExchange()} label:{
                    ArtRow(art:icons[11],title:"ViePN Lịch khóa",subtitle:"Mở trên iCloud hoặc chia sẻ phím tắt").tile()
                }.buttonStyle(.plain)
                NavigationLink {PetRoom()} label:{
                    ArtRow(art:"VieBuddy1",title:"Thú cưng",subtitle:"Dynamic Island · Màn hình khóa").tile()
                }.buttonStyle(.plain)
                PremiumDoor()
                AtelierLink()
                NavigationLink {WidgetGallery(day:x)} label:{
                    HStack {
                        ArtRow(art:"DeskKarst",title:"Kho widget",subtitle:"18 widget 3D · Bộ cổ điển")
                        Image(systemName:"chevron.right").font(.caption.bold())
                    }.tile()
                }.buttonStyle(.plain)
                Text("Sắp đến").font(titleFace(22))
                ForEach(upcoming) { a in
                    Button {b.open(a)} label:{
                        ArtRow(art:a.festival ?? "Swallow",title:a.holiday,subtitle:a.label+" · Âm "+a.lunar).tile()
                    }.buttonStyle(.plain)
                }
            }.padding(.horizontal,17).padding(.bottom,30)
        }.paper().navigationTitle("Khám phá")
    }
    var upcoming:[Day] {
        let now = Day.today.id
        return Array((now...now+90).map {Day($0)}.filter{ $0.festival != nil }.prefix(3))
    }
}
struct Holidays:View {
    @EnvironmentObject var b:Book
    let year:Int
    @State var search = ""
    var body:some View {
        let first = Day(vn.date(from:DateComponents(year:year,month:1,day:1))!).id
        let list = (first..<first+366).map{Day($0)}.filter{$0.y==year && !$0.holiday.isEmpty && (search.isEmpty || $0.holiday.localizedCaseInsensitiveContains(search))}
        let today = Day.today.id
        List {
            if list.isEmpty {EmptyHint(art:"SolarDay",title:"Không thấy ngày lễ",note:"Thử một từ khác.")}
            ForEach(1...12,id:\.self){m in
                let rows=list.filter{$0.m==m}
                if !rows.isEmpty {
                    Section {
                        ForEach(rows){ a in
                            Button {b.open(a)} label:{
                                HStack(spacing:8) {
                                    DateLine(day:a,title:a.holiday,detail:weekdays[a.week]+" · Âm "+a.lunar)
                                    if a.id==today {Chip("Hôm nay",tone:vermilion)}
                                    else if a.id>today && a.id-today<=60 {Text("còn \(a.id-today) ngày").font(.caption.weight(.semibold)).foregroundStyle(jadeText)}
                                    PrintMark(a.festival ?? "Swallow",38)
                                }.opacity(a.id<today && year==Day.today.y ? 0.55:1)
                            }.buttonStyle(.plain)
                        }
                    } header:{PartTitle("Tháng \(m)")}
                }
            }
        }.paper().searchable(text:$search,prompt:"Tìm ngày lễ").navigationTitle("Ngày lễ "+String(year))
    }
}
struct Settings:View {
    @EnvironmentObject var b:Book
    @AppStorage("ink") var ink = 0
    @AppStorage("style") var style = 0
    @AppStorage("motion") var motion = true
    @AppStorage("wall") var wall = Data()
    @State var picture:PhotosPickerItem?
    @State var importing = false
    var body:some View {
        Form {
            Section {
                NavigationLink {Lineage()} label:{ArtRow(art:"MemoryTree",title:"Gia phả",subtitle:"Chân dung, các thế hệ và quan hệ họ hàng")}
                NavigationLink {AlbumTimeline()} label:{ArtRow(art:"Frame",title:"Album Timeline",subtitle:"Ảnh và video trên cây kỷ niệm")}
                NavigationLink {PetRoom()} label:{ArtRow(art:"VieBuddy1",title:"Thú cưng",subtitle:"Chăm bé, sân chơi và hào quang")}
            } header:{PartTitle("Gia đình và kỷ niệm")}
            Section {
                Picker("Màu chủ đạo",selection:$ink){ForEach(themes.indices,id:\.self){Text(themes[$0]).tag($0)}}
                Picker("Chế độ",selection:$style){Text("Hệ thống").tag(0);Text("Sáng").tag(1);Text("Tối").tag(2)}
                NavigationLink {Gallery()} label:{ArtRow(art:"Bridge",title:"Tranh quê hương",subtitle:"Chọn tranh cho tờ lịch")}
                PhotosPicker(selection:$picture,matching:.images){Label("Đổi tranh trang chủ",systemImage:"photo")}.onChange(of:picture){ _,p in Task {
                    if let d = try? await p?.loadTransferable(type:Data.self),let im = UIImage(data:d),let data = im.preparingThumbnail(of:CGSize(width:1400,height:1400))?.jpegData(compressionQuality:0.85) { wall = data }
                }}
                if !wall.isEmpty {Button("Bỏ ảnh cá nhân",role:.destructive){wall = Data()}}
            } header:{PartTitle("Diện mạo")}
            Section {
                Toggle("Hiệu ứng chuyển động",isOn:$motion)
                MotionControls()
            } header:{PartTitle("Chuyển động")}
            Section {
                NavigationLink {LayerStudio()} label:{ArtRow(art:"Palette",title:"Studio nhiều lớp",subtitle:"Tách nền, ghép chữ, sticker và 12 con giáp")}
                NavigationLink {LockStudio(selected:b.day,events:b.events)} label:{ArtRow(art:"Tiles",title:"Màn hình khóa",subtitle:"Hình nền toàn màn hình và widget")}
                NavigationLink {WidgetGallery(day:b.day)} label:{ ArtRow(art:"DeskKarst",title:"Kho widget",subtitle:"Bộ 3D · Xem mẫu và cách cài") }
                NavigationLink {IslandPanel()} label:{ArtRow(art:"Watch",title:"Widget & trực tiếp",subtitle:"Đếm ngược và Dynamic Island")}
            } header:{PartTitle("Màn hình và widget")} footer:{Text("Nhấn giữ màn hình chính, chọn thêm tiện ích rồi tìm ViePN Plus. Nhấn giữ widget để chọn kiểu lịch. Bản có widget cần giữ tiện ích khi ký IPA.")}
            Section {
                NavigationLink {DeviceSafety()} label:{ArtRow(art:"WorldLotus",title:"Bảo mật và iCloud",subtitle:"Khóa ứng dụng, đồng bộ lịch")}
                NavigationLink{CalendarExchange()} label:{ArtRow(art:"Swap",title:"Đối chiếu lịch",subtitle:"Ghép lịch hai máy qua iCloud Drive")}
                NavigationLink{PrivateVault()} label:{ArtRow(art:"Pouch",title:"Sao lưu Studio",subtitle:"Xuất và nhập các thiết kế")}
                if !b.events.isEmpty { ShareLink(item:b.path){ArtRow(art:"Backup",title:"Sao lưu sự kiện",subtitle:"\(b.events.count) sự kiện, gửi thành một tệp")} }
                Button {importing = true} label:{ArtRow(art:"Archive",title:"Nhập bản sao JSON",subtitle:"Chỉ thêm sự kiện chưa có")}
            } header:{PartTitle("Bảo mật và dữ liệu")} footer:{Text("Hãy sao lưu trước khi gỡ ứng dụng.")}
            Section {} footer:{
                Text("ViePN Plus · \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))\nLịch Việt tính theo UTC+7, giai đoạn 1900–2100. Tiết khí và giờ mặt trời là giá trị gần đúng.")
                    .frame(maxWidth:.infinity).multilineTextAlignment(.center)
            }
        }.paper().navigationTitle("Cá nhân").fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
            do {
                let url = try result.get()
                let ok = url.startAccessingSecurityScopedResource()
                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                let additions = try b.decode(Data(contentsOf:url)).filter{e in !b.events.contains{$0.id==e.id}}
                b.save(b.events+additions)
            } catch { b.error = error.localizedDescription }
        }
    }
}