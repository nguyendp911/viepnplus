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
    func hourStem(_ h:Int)->String {
        let stem = stems[((x.id+2440637)*2+h)%10]
        let mark = x.hours.contains(h) ? " ✦" : ""
        return stem+" "+animals[h]+mark
    }
    @AppStorage("city") var city = 0
    var body:some View {
        List {
            NavigationLink { SeasonGuide(x:x) } label: { ArtRow(art:x.sign,title:x.name,subtitle:"Tiết "+x.term+" · Xem 24 tiết khí") }
            Section(x.label+" · Âm "+x.lunar) {
                LabeledContent("Nạp âm ngày",value:elements[(x.id+2440637)%60/2])
                LabeledContent("Trực",value:x.duty)
                LabeledContent("Nhị thập bát tú",value:x.mansion)
                LabeledContent(x.lucky ? "Hoàng đạo" : "Hắc đạo",value:x.spirit)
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
                Text(suitable.isEmpty ? "Theo bộ lọc này nên hoãn việc lớn." : "Việc hợp trực "+x.duty.lowercased()+": "+suitable.joined(separator:", "))
                let avoid = jobs.indices.filter { !rules[$0].contains(x.direct) }.map{jobs[$0]}
                if !avoid.isEmpty { Text("Không ưu tiên theo trực ngày: "+avoid.joined(separator:", ")) }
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
                    HStack {PrintMark(zodiacArt[h],35);LabeledContent(hourLabel(h),value:hourStem(h))}
                }
            }
        }.navigationTitle(x.name)
    }
}
struct Tools:View {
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
                        Text("Lọc theo hoàng đạo, trực phù hợp và tránh chi xung năm sinh. Tối đa 366 ngày tính từ "+x.label+". Chạm sao để lưu.")
                        if days.isEmpty {Text("Không có ngày phù hợp. Hãy đổi khoảng ngày.")}
                        ForEach(days){ a in
                            HStack {
                                NavigationLink(a.label+" · "+a.name+" · "+a.duty){ Detail(x:a) }
                                Button("Lưu",systemImage:saved.contains(a.id) ? "star.fill" : "star") {
                                    favorites = (saved.contains(a.id) ? saved.filter{$0 != a.id} : saved+[a.id]).map{String($0)}.joined(separator:",")
                                }.buttonStyle(.borderless).labelStyle(.iconOnly)
                            }
                        }
                    }.navigationTitle(jobs[job])
    }
    var converter:some View {
                    Form {
                        Picker("Năm",selection:$year){ForEach(1899...2100,id:\.self){Text(String($0)).tag($0)}}
                        Stepper("Tháng \(month)",value:$month,in:1...12)
                        Stepper("Ngày \(day)",value:$day,in:1...30)
                        Toggle("Tháng nhuận",isOn:$leap)
                        if let a = Day.from(year,month,day,leap) { Button("Xem ngày "+a.label){b.open(a)} }
                        else { Text("Ngày không tồn tại hoặc ngoài phạm vi") }
                    }.navigationTitle("Đổi ngày âm")
    }
    var saved:[Int] { favorites.split(separator:",").compactMap{Int($0)} }
    var weatherView:some View {
        List {
            Section {
                ArtRow(art:"Weather",title:"Thời tiết",subtitle:cities[city])
                Picker("Thành phố",selection:$city) { ForEach(0..<3,id:\.self){Text(cities[$0]).tag($0)} }.onChange(of:city){ _,_ in weather = "Chạm để tải" }
                Button(weather) {
                    let current = city
                    weather = "Đang cập nhật…"
                    Task {
                        let info = await Forecast.summary(current)
                        if current == city {weather = info ?? "Mất kết nối · Thử lại"}
                    }
                }
                Link("Nguồn dự báo · Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption)
            }

        }.paper().navigationTitle("Thời tiết")
    }
    var period:some View {
        Section("Khoảng ngày") {
                ArtRow(art:"SolarDay",title:x.label,subtitle:weekdays[x.week])
                DatePicker("Dương lịch",selection:Binding(get:{x.date},set:{b.day = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date)
                Text("Âm lịch "+x.lunar+" năm "+x.yearName)

                HStack {PrintMark("Span");DatePicker("Đến ngày",selection:$end,in:Day(-25567).date...Day(47846).date,displayedComponents:.date)}
                Text("Khoảng cách \(abs(Day(end).id-x.id)) ngày")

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
                NavigationLink("Ngày hợp trong khoảng đã chọn") {matches}
            }
            Section("Đã lưu") {
                ForEach(saved,id:\.self){ i in
                    NavigationLink(Day(i).label+" · "+Day(i).name){Detail(x:Day(i))}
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
            Picker("Năm sinh âm lịch",selection:$born){ForEach(1900...2100,id:\.self){Text(String($0)).tag($0)}}
            ArtRow(art:zodiacArt[(born-4)%12],title:lunarYearName(born),subtitle:elements[(born-4)%60/2])
            if x.ly>=born { LabeledContent("Tuổi mụ",value:String(x.ly-born+1)) }
            LabeledContent("Cung phi nam / nữ",value:palace)
            NavigationLink("Xem ngày theo tuổi"){fortune}
        }.paper().navigationTitle("Tuổi & mệnh")
        case 9:SeasonGuide(x:x)
        case 10:LockStudio(selected:x,events:b.events)
        case 11:StudioSetup()
        default:Gallery()
        }
    }
    var body:some View {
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
        List {
            ForEach((first..<first+366).map{Day($0)}.filter{$0.y==year && !$0.holiday.isEmpty && (search.isEmpty || $0.holiday.localizedCaseInsensitiveContains(search))}){ a in
                Button {b.open(a)} label:{ArtRow(art:a.festival ?? "Swallow",title:a.holiday,subtitle:a.label+" · Âm "+a.lunar)}.buttonStyle(.plain)
            }
        }.searchable(text:$search).navigationTitle("Ngày lễ "+String(year))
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
                NavigationLink {DeviceSafety()} label:{Label("Bảo mật và iCloud",systemImage:"lock.icloud")}
                NavigationLink {LayerStudio()} label:{ArtRow(art:"Palette",title:"Studio nhiều lớp",subtitle:"Tách nền, ghép chữ, sticker và 12 con giáp")}
                NavigationLink {LockStudio(selected:b.day,events:b.events)} label:{ArtRow(art:"Tiles",title:"Màn hình khóa",subtitle:"Hình nền toàn màn hình và widget")}
                NavigationLink {Lineage()} label:{ArtRow(art:"MemoryTree",title:"Gia phả",subtitle:"Chân dung, các thế hệ và quan hệ họ hàng")}

                NavigationLink {AlbumTimeline()} label:{Label("Album Timeline",systemImage:"tree.fill")}

                Toggle("Hiệu ứng chuyển động",isOn:$motion)
                MotionControls()
                ArtRow(art:"Palette",title:"Diện mạo")
                Picker("Màu chủ đạo",selection:$ink){ForEach(themes.indices,id:\.self){Text(themes[$0]).tag($0)}}
                Picker("Chế độ",selection:$style){Text("Hệ thống").tag(0);Text("Sáng").tag(1);Text("Tối").tag(2)}
                NavigationLink {Gallery()} label:{ArtRow(art:"Frame",title:"Tranh quê hương")}
                PhotosPicker("Đổi tranh trang chủ",selection:$picture,matching:.images).onChange(of:picture){ _,p in Task {
                    if let d = try? await p?.loadTransferable(type:Data.self),let im = UIImage(data:d),let data = im.preparingThumbnail(of:CGSize(width:1400,height:1400))?.jpegData(compressionQuality:0.85) { wall = data }
                }}
                if !wall.isEmpty {Button("Bỏ ảnh cá nhân"){wall = Data()}}
            }
            Section {
                NavigationLink {PetRoom()} label:{Label("Thú cưng",systemImage:"pawprint.fill")}
                NavigationLink("Widget & trực tiếp"){IslandPanel()}
                NavigationLink {WidgetGallery(day:b.day)} label:{ ArtRow(art:"DeskKarst",title:"Kho widget",subtitle:"Bộ 3D · Xem mẫu và cách cài") }
                Text("Nhấn giữ màn hình chính, chọn thêm tiện ích rồi tìm ViePN Plus. Nhấn giữ widget để chọn kiểu lịch. Bản có widget cần giữ tiện ích khi ký IPA.")
            }
            Section("Dữ liệu trên iPhone") {
                NavigationLink("Sao lưu Studio"){PrivateVault()}
                NavigationLink("Đối chiếu lịch · iCloud Drive"){CalendarExchange()}
                if !b.events.isEmpty { ShareLink(item:b.path){ArtRow(art:"Backup",title:"Sao lưu sự kiện")} }
                Button {importing = true} label:{ArtRow(art:"Archive",title:"Nhập bản sao JSON")}
                Text("Chỉ thêm sự kiện chưa có. Hãy sao lưu trước khi gỡ ứng dụng.").font(.footnote)
            }
            Text("ViePN Plus · \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") (\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""))\nLịch Việt tính theo UTC+7, giai đoạn 1900–2100. Tiết khí và giờ mặt trời là giá trị gần đúng.")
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