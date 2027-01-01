import SwiftUI
import PhotosUI
import UniformTypeIdentifiers


let elements = "Hải Trung Kim|Lư Trung Hỏa|Đại Lâm Mộc|Lộ Bàng Thổ|Kiếm Phong Kim|Sơn Đầu Hỏa|Giản Hạ Thủy|Thành Đầu Thổ|Bạch Lạp Kim|Dương Liễu Mộc|Tuyền Trung Thủy|Ốc Thượng Thổ|Tích Lịch Hỏa|Tùng Bách Mộc|Trường Lưu Thủy|Sa Trung Kim|Sơn Hạ Hỏa|Bình Địa Mộc|Bích Thượng Thổ|Kim Bạch Kim|Phú Đăng Hỏa|Thiên Hà Thủy|Đại Trạch Thổ|Thoa Xuyến Kim|Tang Đố Mộc|Đại Khê Thủy|Sa Trung Thổ|Thiên Thượng Hỏa|Thạch Lựu Mộc|Đại Hải Thủy".components(separatedBy:"|")
extension Day {
    var star:Int { (id+2440588+11)%28 }
    var mansion:String { "Giác Cang Đê Phòng Tâm Vĩ Cơ Đẩu Ngưu Nữ Hư Nguy Thất Bích Khuê Lâu Vị Mão Tất Chủy Sâm Tỉnh Quỷ Liễu Tinh Trương Dực Chẩn".components(separatedBy:" ")[star] }
    var spirit:String { "Thanh Long|Minh Đường|Thiên Hình|Chu Tước|Kim Quỹ|Kim Đường|Bạch Hổ|Ngọc Đường|Thiên Lao|Huyền Vũ|Tư Mệnh|Câu Trần".components(separatedBy:"|")[(branch+24-2*((lm-1)%6))%12] }
    func daylight(_ lat:Double,_ lon:Double) -> String {
        let day=sun(lat,lon)
        return LockSpot.clock(day.rise)+" – "+LockSpot.clock(day.set)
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
    private var facts:[(String,String)] {
        let sound=elements[(x.id+2440637)%60/2]
        var rows=[("Nạp âm ngày",sound),("Nhị thập bát tú",x.mansion),("Xung chi",animals[(x.branch+6)%12]),("Hỷ thần",x.joy),("Tài thần",x.direction)]
        let elem=sound.components(separatedBy:" ").last ?? ""
        let chain=["Kim","Thủy","Mộc","Hỏa","Thổ"]
        if let pos=chain.firstIndex(of:elem) {
            rows.append(("Tương sinh",elem+" sinh "+chain[(pos+1)%5]))
            rows.append(("Tương khắc",elem+" khắc "+chain[(pos+2)%5]))
        }
        return rows
    }
    private func hour(_ h:Int)->some View {
        let good=x.hours.contains(h)
        return VStack(spacing:2) {
            PrintMark(zodiacArt[h],38)
            Text(stems[((x.id+2440637)*2+h)%10]+" "+animals[h]).font(.subheadline.weight(.semibold)).foregroundStyle(good ? Color.white:Color.primary)
            Text(hourLabel(h)).font(.caption).foregroundStyle(good ? Color.white.opacity(0.85):Porcelain.quiet)
        }.lineLimit(1).minimumScaleFactor(0.75).padding(.vertical,8).frame(maxWidth:.infinity).keyFace(good,radius:16)
            .accessibilityElement(children:.combine).accessibilityValue(good ? "Hoàng đạo":"")
    }
    var body:some View {
        SlabList {
            ToolHero(x.sign,"Ngày "+x.name,weekdays[x.week]+", "+x.label+" · Âm "+x.lunar){
                HStack(spacing:9) {
                    FigureTile(value:x.duty,caption:"Trực",icon:"seal.fill")
                    FigureTile(value:x.lucky ? "Hoàng đạo":"Hắc đạo",caption:x.spirit,icon:x.lucky ? "sun.max.fill":"moon.fill")
                }
            }.bareRow()
            Section {NavigationLink { SeasonGuide(x:x) } label: { ArtRow(art:"SolarDay",title:"Tiết "+x.term,subtitle:"Xem 24 tiết khí") }}
            Section(header:PartTitle("Xem ngày")) {
                Facts(facts)
                let suitable = jobs.indices.filter { rules[$0].contains(x.direct) }.map{jobs[$0]}
                VStack(alignment:.leading,spacing:8) {
                    Text("Việc hợp ngày").font(.subheadline.bold())
                    if suitable.isEmpty {Text("Theo bộ lọc này nên hoãn việc lớn.").font(.subheadline).foregroundStyle(Porcelain.quiet)}
                    FlowRow {ForEach(suitable,id:\.self){Chip($0)}}
                }.padding(.vertical,5)
                let avoid = jobs.indices.filter { !rules[$0].contains(x.direct) }.map{jobs[$0]}
                if !avoid.isEmpty {
                    VStack(alignment:.leading,spacing:8) {
                        Text("Không ưu tiên").font(.subheadline.bold())
                        FlowRow {ForEach(avoid,id:\.self){Chip($0,tone:.gray)}}
                    }.padding(.vertical,5)
                }
                Text("Quan niệm dân gian để tham khảo. Bộ lọc dùng trực ngày, hoàng đạo và chi xung.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            Section(header:PartTitle("Mặt trời và mặt trăng")) {
                SlabPicker("Thành phố",$city,[(0,"Hà Nội"),(1,"Đà Nẵng"),(2,"TP.HCM")])
                LabeledContent("Mọc – lặn (ước tính)",value:x.daylight([21.03,16.05,10.78][city],[105.85,108.2,106.7][city]))
                let light = Int(50-50*cos(Double(x.ld-1)*2*Double.pi/29.53))
                Label("Trăng \(x.ld<16 ? "lớn" : "khuyết") · sáng khoảng \(light)%",systemImage:x.ld<8 ? "moonphase.waxing.crescent" : x.ld<14 ? "moonphase.waxing.gibbous" : x.ld<17 ? "moonphase.full.moon" : "moonphase.waning.crescent")
            }
            Section(header:PartTitle("Can chi giờ")) {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),count:3),spacing:9) {
                    ForEach(0..<12,id:\.self){hour($0)}
                }.bareRow(4)
                Text("Ô ngọc là giờ hoàng đạo.").font(.footnote).foregroundStyle(Porcelain.quiet).bareRow(6)
            }
        }.pageTitle("Chi tiết ngày")
    }
}
struct Tools:View {
    /// Opens a single tool instead of the whole menu.
    var only:Int?
    @EnvironmentObject var b:Book
    @State var year = Day.today.ly
    @State var month = Day.today.lm
    @State var day = Day.today.ld
    @State var born = 1990
    @State var job = 0
    @State var leap = Day.today.leap
    /// Which way the converter turns, and the solar date it starts from.
    @State private var toLunar = true
    @State private var solar = Date()
    @State private var listing = false
    @State var end = Day.today.shift(3).date
    @AppStorage("favorites") var favorites = ""
    @State private var query = ""
    @State private var searching = false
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
    private func starred(_ id:Int)->some View {
        let on=saved.contains(id)
        return Button("Lưu ngày",systemImage:on ? "star.fill" : "star") {
            favorites = (on ? saved.filter{$0 != id} : saved+[id]).map{String($0)}.joined(separator:",")
        }.buttonStyle(RoundAction(tone:on ? .orange:Porcelain.quiet)).accessibilityLabel(on ? "Bỏ lưu ngày":"Lưu ngày")
    }
    var matches:some View {
        let list=days
        return SlabList {
            ToolHero(jobArt[job],jobs[job],list.isEmpty ? "Không có ngày hợp trong khoảng này.":"\(list.count) ngày hợp, từ "+x.label+" đến "+Day(end).label+".").bareRow()
            if list.isEmpty {EmptyHint(art:"SolarDay",title:"Chưa tìm thấy ngày",note:"Quay lại và nới rộng khoảng ngày.")}
            Section {
                ForEach(list){ a in
                    HStack {
                        NavigationLink{ Detail(x:a) } label:{DateLine(day:a,title:"Ngày "+a.name,detail:weekdays[a.week]+" · Trực "+a.duty+" · Âm "+a.lunar)}
                        starred(a.id)
                    }
                }
            } footer:{Text("Lọc theo hoàng đạo, trực phù hợp và tránh chi xung năm sinh. Chạm sao để lưu.")}
        }.pageTitle(jobs[job])
    }
    /// Only some years repeat a month.
    private var twice:Bool {Almanac.shared.months.contains{$0[1]==year && $0[2]==month && $0[3]==1}}
    private var length:Int {Day.from(year,month,30,leap && twice)==nil ? 29:30}
    var converter:some View {
        let lunar=Day.from(year,month,min(day,length),leap && twice)
        let found:Day? = toLunar ? Day(solar).safe:lunar
        return SlabForm {
            SlabPicker("Chiều đổi",$toLunar,[(true,"Dương sang âm"),(false,"Âm sang dương")]).bareRow()
            if let a=found {
                ToolHero(a.sign,toLunar ? "Ngày "+a.lunar+" âm":a.label,weekdays[a.week]+(toLunar ? ", "+a.label:" · Âm "+a.lunar)){
                    HStack(spacing:9) {
                        FigureTile(value:a.name,caption:"Ngày",icon:"sun.max.fill")
                        FigureTile(value:a.yearName,caption:"Năm",icon:"calendar")
                    }
                }.bareRow(12)
            } else {
                ToolHero("Swap","Ngoài khoảng lịch","Lịch có từ năm 1900 đến 2100.").bareRow(12)
            }
            Section {
                if toLunar {
                    DatePicker("Ngày dương lịch",selection:$solar,in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                        .datePickerStyle(.wheel).labelsHidden().frame(maxWidth:.infinity).frame(height:172).clipped()
                } else {
                    HStack(spacing:0) {
                        Picker("Ngày",selection:Binding(get:{min(day,length)},set:{day=$0})){ForEach(1...length,id:\.self){Text(String($0)).tag($0)}}
                        Picker("Tháng",selection:$month){ForEach(1...12,id:\.self){Text($0==1 ? "Giêng":$0==12 ? "Chạp":"Tháng \($0)").tag($0)}}
                        Picker("Năm",selection:$year){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
                    }.pickerStyle(.wheel).frame(height:172).clipped()
                    if twice {Toggle("Tháng nhuận",isOn:$leap)}
                }
            } header:{PartTitle(toLunar ? "Ngày dương lịch":"Ngày âm lịch")}
            Button("Mở ngày này trong Lịch"){if let a=found {b.open(a)}}.buttonStyle(SolidAction()).disabled(found==nil).bareRow(12)
        }.pageTitle("Đổi âm dương")
    }
    var saved:[Int] { favorites.split(separator:",").compactMap{Int($0)} }
    @ViewBuilder var period:some View {
        let last=Day(end),gap=abs(last.id-x.id)
        Section {
            ToolHero("Span","\(gap) ngày",gap<7 ? "Giữa hai mốc đã chọn.":"\(gap/7) tuần"+(gap%7==0 ? "":" và \(gap%7) ngày")){
                HStack(spacing:10) {
                    DateBadge(day:x)
                    Rectangle().fill(wheat.opacity(0.6)).frame(height:1.5)
                    Image(systemName:last.id>=x.id ? "arrow.right":"arrow.left").foregroundStyle(wheat)
                    Rectangle().fill(wheat.opacity(0.6)).frame(height:1.5)
                    DateBadge(day:last)
                }
            }.bareRow()
        }
        Section {
            DatePicker("Từ ngày",selection:Binding(get:{x.date},set:{b.day = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
            DatePicker("Đến ngày",selection:$end,in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
            Facts([("Âm lịch ngày đầu",x.lunar+" · "+x.yearName),("Âm lịch ngày cuối",last.lunar+" · "+last.yearName)])
        }
    }
    private static let heavy:Set<String> = ["Tam Tai","Kim Lâu","Lục Hoang Ốc","Tam Địa Sát","Ngũ Thọ Tử"]
    var ageInfo:String {
        let age = x.ly-born+1
        guard age>0 else {return ""}
        let start:Int = [2,11,8,5][(born-4)%4]
        let tam = (x.ly+8-start)%12<3 ? "Tam Tai" : "Không Tam Tai"
        let kim = [1,3,6,8].contains(age%9) ? "Kim Lâu" : "Không Kim Lâu"
        let houses = ["Lục Hoang Ốc","Nhất Cát","Nhì Nghi","Tam Địa Sát","Tứ Tấn Tài","Ngũ Thọ Tử"]
        return [tam,kim,houses[(age/10+age%10)%6]].joined(separator:" · ")
    }
    var jobGrid:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10) {
            ForEach(jobs.indices,id:\.self){i in
                Button {job = i} label:{
                    VStack {
                        PrintMark(jobArt[i],60)
                        Text(jobs[i]).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                    }.padding(.vertical,8).frame(maxWidth:.infinity).foregroundStyle(job==i ? Color.white:Color.primary).keyFace(job==i).contentShape(Rectangle())
                }.buttonStyle(PressDepth()).accessibilityAddTraits(job==i ? .isSelected:[])
            }
        }
    }
    var fortune:some View {
        let count=days.count
        return SlabList {
            ToolHero("Compass",count==0 ? "Chưa có ngày hợp":"\(count) ngày hợp",jobs[job]+", từ "+x.label+" đến "+Day(end).label+".").bareRow()
            Section {jobGrid.bareRow(2)} header:{PartTitle("Bạn định làm gì")}
            Section {
                DatePicker("Từ ngày",selection:Binding(get:{x.date},set:{b.day = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                DatePicker("Đến ngày",selection:$end,in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                Picker("Năm sinh âm lịch",selection:$born){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
                if x.ly >= born {
                    VStack(alignment:.leading,spacing:8) {
                        Facts([("Tuổi",lunarYearName(born)),("Tuổi mụ",String(x.ly-born+1)),("Cung phi nam / nữ",palace)])
                        FlowRow {ForEach(ageInfo.components(separatedBy:" · "),id:\.self){word in Chip(word,tone:Self.heavy.contains(word) ? .orange:nil)}}
                    }.padding(.vertical,3)
                }
            } header:{PartTitle("Khoảng ngày và tuổi")} footer:{Text("Tìm tối đa 366 ngày kể từ ngày đầu.")}
            Button(count==0 ? "Không có ngày hợp":"Xem \(count) ngày hợp"){listing=true}.buttonStyle(SolidAction()).disabled(count==0).bareRow(12)
            if !saved.isEmpty {
                Section(header:PartTitle("Ngày đã lưu")) {
                    ForEach(saved,id:\.self){ i in
                        HStack {
                            NavigationLink{Detail(x:Day(i))} label:{DateLine(day:Day(i),title:"Ngày "+Day(i).name,detail:weekdays[Day(i).week]+" · Âm "+Day(i).lunar)}
                            starred(i)
                        }
                    }
                }
            }
        }.pageTitle("Xem ngày tốt").navigationDestination(isPresented:$listing){matches}
    }
    let icons = ["Swap","Span","Bronze","Compass","Swallow","Scroll","Weather","Destiny","Frame","SolarDay","Tiles","Watch"]
    let titles = ["Đổi âm dương","Đếm ngày","Vạn niên","Xem ngày tốt","Ngày lễ","Văn khấn","Thời tiết","Tuổi & mệnh","Bộ sưu tập","Tiết khí","Màn hình khóa","Phím tắt"]
    @ViewBuilder func destination(_ i:Int)->some View {
        switch i {
        case 0:converter
        case 1:SlabList {period}.paper().pageTitle("Đếm ngày")
        case 2:Detail(x:x)
        case 3:fortune
        case 4:Holidays(year:x.y)
        case 5:RiteShelf(x:x)
        case 6:WeatherPage()
        case 7:SlabList {
            ToolHero(zodiacArt[(born-4)%12],"Tuổi "+lunarYearName(born),"Mệnh "+elements[(born-4)%60/2]){
                HStack(spacing:9) {
                    if x.ly>=born {FigureTile(value:String(x.ly-born+1),caption:"Tuổi mụ",icon:"person.fill")}
                    FigureTile(value:palace,caption:"Cung nam / nữ",icon:"circle.grid.3x3.fill")
                }
            }.bareRow()
            Section {
                Picker("Năm sinh âm lịch",selection:$born){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
                NavigationLink("Xem ngày theo tuổi"){fortune}
            }
        }.paper().pageTitle("Tuổi & mệnh")
        case 9:SeasonGuide(x:x)
        case 10:LockStudio(selected:x,events:b.events)
        case 11:StudioSetup()
        default:Gallery()
        }
    }
    var body:some View {
        if let only=only {destination(only)} else {menu}
    }
    /// One key of the page. Its words are what the search looks through besides the title.
    private struct Door:Identifiable {
        let title:String
        let art:String
        let words:String
        let page:@MainActor ()->AnyView
        var id:String {title}
        init<Page:View>(_ title:String,_ art:String,_ words:String="",@ViewBuilder _ page:@escaping @MainActor ()->Page) {
            self.title=title;self.art=art;self.words=words;self.page={AnyView(page())}
        }
        func fits(_ text:String)->Bool {text.isEmpty || title.localizedStandardContains(text) || words.localizedStandardContains(text)}
    }
    private struct Shelf:Identifiable {
        let title:String
        let doors:[Door]
        var id:String {title}
    }
    private func tool(_ i:Int,_ words:String="")->Door {Door(titles[i],icons[i],words){destination(i)}}
    private var dayDoors:[Door] {
        [
            tool(0,"đổi ngày âm lịch dương lịch chuyển"),tool(3,"cưới hỏi khai trương nhập trạch"),tool(2,"can chi trực hoàng đạo"),
            tool(1,"khoảng cách hai ngày"),tool(4,"lễ hội Việt Nam"),tool(9,"mùa thời vụ"),
            tool(7,"cung mệnh ngũ hành con giáp"),Door("Kỳ nghỉ","Boat","nghỉ phép du lịch"){LeaveFinder(start:x)},tool(6,"mưa nắng nhiệt độ")
        ]
    }
    private var homeDoors:[Door] {
        [
            Door("Nhóm gia đình","Rings","nối máy chia sẻ"){GroupPage()},Door("Gia phả","MemoryTree","họ hàng thế hệ"){Lineage()},Door("Lịch cúng","Ancestor","rằm mùng một ngày giỗ"){OfferingCalendar()},
            Door("Nhà ký ức","AtHouse","ngôi nhà bàn thờ tranh thờ"){MemoryHouse()},Door("Album","Frame","ảnh video cây kỷ niệm timeline"){AlbumTimeline()},Door("Sách kỷ niệm","Journal","in ảnh thư"){MemoryBook()},
            Door("Chuyện ông bà","Folk0","kể chuyện sách nói ghi âm"){StoryHome()},Door("Thư tương lai","WorldLetter","hẹn ngày mở"){FuturePost()},Door("Phim kỷ niệm","WorldCinema","video"){MemoryFilm()},
            Door("Quỹ họ","Pouch","góp giỗ góp Tết sổ thu chi dòng họ"){ClanFunds()},Door("Mộ phần","Censer","bản đồ nghĩa trang tảo mộ thanh minh"){GraveMap()},Door("Con lớn khôn","Kite","chiều cao cân nặng em bé cột mốc"){ChildrenPage()}
        ]
    }
    private var feastDoors:[Door] {
        [
            Door("Xông đất","House","hợp tuổi gia chủ mùng một"){FirstGuestPage()},Door("Mâm cúng","TetRoll","đi chợ cỗ tất niên giao thừa ông táo giỗ"){TrayPage()},Door("Hái lộc","Decal9","lời chúc đầu năm cành mai"){LuckTree()},
            Door("Sổ Tết","Gift","lì xì sắm Tết"){TetBookPage()},Door("Thiệp Tết","Fireworks","video chúc mừng năm mới"){TetStudio()},Door("Hộp thời gian","Archive","giao thừa lời chúc"){CapsulePage()},
            Door("Dấu Việt","Drum","lễ hội ẩm thực phong tục"){Heritage()},tool(5,"cúng khấn rằm giỗ"),Door("Tranh quê","Bridge","bộ sưu tập phong cảnh"){Gallery()}
        ]
    }
    private var extraDoors:[Door] {
        [
            Door("Premium","WorldIsland","đảo báu vật ca xoay thu chi trợ lý"){PremiumHome()},Door("Thú cưng","VieBuddy1","chó mèo thỏ sân chơi"){PetRoom()},tool(10,"hình nền"),
            Door("Widget Studio","AtSpring","bốn mùa nhà Việt quà"){AtelierHub()},Door("Kho widget","DeskKarst","màn hình chính khối 3D phong cách lịch bloc"){WidgetGallery(day:x)},Door("Kho hình nền","Crescent","kho màn hình khóa hình nền khóa mẫu có sẵn lịch 3D ảnh động"){LockLibrary()},
            Door("Phím tắt","Palette","tự đổi hình nền lịch khóa iCloud"){StudioSetup()},Door("Hẹn giờ khóa","Tea","tập trung tuần hương bánh chưng"){LockTimers()},Door("Báo thức","Bell","ngày quan trọng"){AlarmPage()},
            Door("Tủ giấy tờ","Contract","hộ chiếu đăng kiểm bảo hiểm bảo hành hết hạn"){PaperCabinet()},Door("Năm nhà mình","Medal","tổng kết năm phim ảnh"){FamilyYear()},Door("Địa cầu","WorldGlobe","bản đồ ảnh nơi đã đi"){MemoryAtlas()}
        ]
    }
    private var shelves:[Shelf] {
        [Shelf(title:"Lịch và ngày tốt",doors:dayDoors),
         Shelf(title:"Gia đình và ký ức",doors:homeDoors),
         Shelf(title:"Tết và nếp Việt",doors:feastDoors),
         Shelf(title:"Màn hình và tiện ích",doors:extraDoors)]
    }
    private var menu:some View {
        VStack(spacing:0) {
            PageHeader("Khám phá","Công cụ, gia đình và ký ức") {
                Button("Tìm công cụ",systemImage:searching ? "xmark":"magnifyingglass"){searching.toggle();query=""}
                    .buttonStyle(RoundAction()).accessibilityIdentifier("explore.search")
            }
            ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    if searching {SearchWell(prompt:"Tìm công cụ",text:$query)} else {today}
                    ForEach(found){shelf in
                        VStack(alignment:.leading,spacing:12) {
                            Text(shelf.title).font(titleFace(22)).padding(.leading,4).accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:11),count:3),spacing:15) {
                                ForEach(shelf.doors){door in
                                    NavigationLink {Later(door.page).toolbar(.visible,for:.navigationBar)} label:{ArtKey(door.title,art:door.art)}
                                        .buttonStyle(PressDepth())
                                }
                            }
                        }
                    }
                    if found.isEmpty {EmptyHint(art:"Compass",title:"Không thấy công cụ nào",note:"Thử một từ khác, ví dụ: giỗ, ảnh, widget.").tile()}
                    if !searching {coming}
                }.padding(.horizontal,17).padding(.bottom,24)
            }.underHeader().scrollDismissesKeyboard(.immediately)
        }.paper().navigationTitle("Khám phá").toolbar(.hidden,for:.navigationBar)
    }
    private var found:[Shelf] {
        let text=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return shelves.map{Shelf(title:$0.title,doors:$0.doors.filter{$0.fits(text)})}.filter{!$0.doors.isEmpty}
    }
    private var today:some View {
        Button { b.open(x) } label:{
            HeroSlab(x.sign) {
                VStack(alignment:.leading,spacing:6) {
                    Text(x.label+"  ·  "+x.term).font(.subheadline.bold()).foregroundStyle(wheat)
                    Text("Ngày "+x.name).font(titleFace(25))
                    Text("Âm "+x.lunar+" · "+x.yearName).font(.subheadline)
                }.lineLimit(1).minimumScaleFactor(0.75)
            }.contentShape(Rectangle())
        }.buttonStyle(PressDepth())
    }
    private var coming:some View {
        SlabSection("Sắp đến") {
            ForEach(upcoming) { a in
                Button {b.open(a)} label:{
                    HStack(spacing:8) {
                        DateLine(day:a,title:a.holiday,detail:weekdays[a.week]+" · Âm "+a.lunar)
                        PrintMark(a.festival ?? "Swallow",44)
                    }
                }.buttonStyle(PressDepth())
            }
        }
    }
    var upcoming:[Day] {
        let now = Day.today.id
        return Array((now...now+90).map {Day($0)}.filter{ $0.festival != nil }.prefix(3))
    }
}
struct Holidays:View {
    @EnvironmentObject var b:Book
    @State private var year:Int
    @State private var search:String
    init(year:Int,search:String="") {
        // Late in December nothing is left of this year, so the page opens on the next one.
        let now=Day.today
        let over=year==now.y && !(now.id...now.id+31).contains{Day($0).y==year && !Day($0).holiday.isEmpty}
        _year=State(initialValue:over ? year+1:year);_search=State(initialValue:search)
    }
    private func turn(_ n:Int) {year=min(max(1900,year+n),2100)}
    var body:some View {
        let first = Day(vn.date(from:DateComponents(year:year,month:1,day:1))!).id
        let list = (first..<first+366).map{Day($0)}.filter{$0.y==year && !$0.holiday.isEmpty && (search.isEmpty || $0.holiday.localizedCaseInsensitiveContains(search))}
        let today = Day.today.id
        // What is still to come stands first in this year; what is over can be scrolled back to.
        let next = year==Day.today.y && search.isEmpty ? list.first(where:{$0.id>=today})?.id:nil
        ScrollViewReader {scroll in
        SlabList {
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
                                }.opacity(a.id<today && year==Day.today.y ? 0.6:1)
                            }.buttonStyle(.plain).id(a.id)
                        }
                    } header:{PartTitle("Tháng \(m)")}
                }
            }
        }
        .task(id:year) {
            guard let next,next != list.first?.id else {return}
            try? await Task.sleep(for:.milliseconds(80))
            scroll.scrollTo(next,anchor:.center)
        }
        }.searchBar("Tìm ngày lễ",$search).pageTitle("Ngày lễ "+String(year)).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement:.topBarTrailing) {
                Button("Năm trước",systemImage:"chevron.left"){turn(-1)}.disabled(year<=1900)
                Button("Năm sau",systemImage:"chevron.right"){turn(1)}.disabled(year>=2100)
            }
        }.tint(jadeText)
    }
}
struct Settings:View {
    @EnvironmentObject var b:Book
    @AppStorage("ink") var ink = 1
    @AppStorage("style") var style = 0
    @AppStorage("motion") var motion = true
    @AppStorage("wall") var wall = Data()
    @State var picture:PhotosPickerItem?
    @State var importing = false
    private var family:some View {
        SlabSection("Gia đình và kỷ niệm") {
            GroupDoor()
            Divider()
            DoorRow("MemoryTree","Gia phả","Chân dung, các thế hệ và quan hệ họ hàng"){Lineage()}
            Divider()
            StoryDoor()
            Divider()
            DoorRow("Frame","Album Timeline","Ảnh và video trên cây kỷ niệm"){AlbumTimeline()}
            Divider()
            DoorRow("Journal","Sách kỷ niệm","Ảnh, ngày nhớ và thư trong năm, in thành sách"){MemoryBook()}
            Divider()
            DoorRow("VieBuddy1","Thú cưng","Chăm bé, sân chơi và hào quang"){PetRoom()}
        }
    }
    private var looks:some View {
        SlabSection("Diện mạo") {
            SlabPicker("Chế độ",$style,[(0,"Hệ thống"),(1,"Sáng"),(2,"Tối")])
            LabeledContent("Màu chủ đạo") {
                Picker("Màu chủ đạo",selection:$ink){ForEach(themes.indices,id:\.self){Text(themes[$0]).tag($0)}}.pickerStyle(.menu)
            }
            Divider()
            DoorRow("Bridge","Tranh quê hương","Chọn tranh cho tờ lịch"){Gallery()}
            PhotosPicker(selection:$picture,matching:.images){Label("Đổi tranh trang chủ",systemImage:"photo")}.buttonStyle(SoftAction(wide:true)).onChange(of:picture){ _,p in Task {
                if let d = try? await p?.loadTransferable(type:Data.self),let im = UIImage(data:d),let data = im.preparingThumbnail(of:CGSize(width:1400,height:1400))?.jpegData(compressionQuality:0.85) { wall = data }
            }}
            if !wall.isEmpty {Button("Bỏ ảnh cá nhân",role:.destructive){wall = Data()}.buttonStyle(SoftAction(tone:.red,wide:true))}
        }
    }
    private var screens:some View {
        SlabSection("Màn hình và widget",note:"Nhấn giữ màn hình chính, chọn thêm tiện ích rồi tìm ViePN Plus. Nhấn giữ widget để chọn kiểu lịch. Bản có widget cần giữ tiện ích khi ký IPA.") {
            DoorRow("Tiles","Màn hình khóa","Hình nền toàn màn hình và widget"){LockStudio(selected:b.day,events:b.events)}
            Divider()
            DoorRow("Crescent","Widget khóa Premium","Mười bốn mẫu dưới đồng hồ và nút góc màn hình"){LockWidgets()}
            Divider()
            DoorRow("Tea","Hẹn giờ trên màn hình khóa","Tập trung, tuần hương, nồi bánh chưng"){LockTimers()}
            Divider()
            DoorRow("DeskKarst","Kho widget","Khối 3D 18 phong cách, thời tiết, việc, nước uống"){WidgetGallery(day:b.day)}
            Divider()
            DoorRow("Frame","Kho hình nền","\(LockPreset.all.count) mẫu màn hình khóa, ảnh tĩnh và ảnh động"){LockLibrary()}
            Divider()
            DoorRow("Watch","Widget & trực tiếp","Đếm ngược và Dynamic Island"){IslandPanel()}
        }
    }
    private var data:some View {
        SlabSection("Bảo mật và dữ liệu",note:"Hãy sao lưu trước khi gỡ ứng dụng.") {
            DoorRow("Backup","Sao lưu toàn bộ","Ảnh, thư, giọng nói, lịch, gia phả và cài đặt"){FullBackup()}
            Divider()
            DoorRow("WorldLotus","Bảo mật và iCloud","Khóa ứng dụng, đồng bộ lịch"){DeviceSafety()}
            Divider()
            DoorRow("Swap","Đối chiếu lịch","Ghép lịch hai máy qua iCloud Drive"){CalendarExchange()}
            Divider()
            if !b.events.isEmpty {
                ShareLink(item:b.path){ArtRow(art:"Backup",title:"Sao lưu sự kiện",subtitle:"\(b.events.count) sự kiện, gửi thành một tệp")}.buttonStyle(PressDepth())
                Divider()
            }
            Button {importing = true} label:{ArtRow(art:"Archive",title:"Nhập bản sao JSON",subtitle:"Chỉ thêm sự kiện chưa có")}.buttonStyle(PressDepth())
        }
    }
    var body:some View {
        VStack(spacing:0) {
            PageHeader("Cá nhân","Gia đình, diện mạo và dữ liệu") {EmptyView()}
            ScrollView {
                VStack(alignment:.leading,spacing:24) {
                    family
                    looks
                    SlabSection("Hiệu ứng và phong cảnh") {
                        DoorRow("PinkPetal","Hiệu ứng",motion ? "Bật, tắt từng loại chuyển động":"Đang tắt hết"){EffectSettings()}.accessibilityIdentifier("settings.effects")
                        Divider()
                        MotionControls()
                    }
                    SlabSection("Âm thanh và rung") {
                        FeelSwitches()
                        Button("Xem lại màn chào",systemImage:"sparkles"){UserDefaults.standard.set(false,forKey:WelcomeGate.key)}.buttonStyle(SoftAction(wide:true))
                    }
                    screens
                    data
                    Text("ViePN Plus · \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))\nLịch Việt tính theo UTC+7, giai đoạn 1900–2100. Tiết khí và giờ mặt trời là giá trị gần đúng.")
                        .font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity).multilineTextAlignment(.center)
                }.padding(.horizontal,17).padding(.top,4).padding(.bottom,24)
            }.underHeader()
        }.paper().navigationTitle("Cá nhân").toolbar(.hidden,for:.navigationBar).fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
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