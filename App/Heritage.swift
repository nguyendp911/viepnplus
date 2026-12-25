import SwiftUI
import MapKit

struct Heritage:View {
    @EnvironmentObject var b:Book
    @State private var region = "Tất cả"
    @State private var month = 0
    @State private var variant = 0
    private struct Stop:Identifiable {
        let id:String,area:String
        let m,d:Int
        let lat,lon:Double
        init(_ title:String,_ area:String,_ m:Int,_ d:Int,_ lat:Double,_ lon:Double){
            id=title;self.area=area;self.m=m;self.d=d;self.lat=lat;self.lon=lon
        }
    }
    private let stops = [
        Stop("Khai hội chùa Hương","Hà Nội",1,6,20.62,105.75),
        Stop("Giỗ Tổ Hùng Vương","Phú Thọ",3,10,21.37,105.33),
        Stop("Hội Gióng Phù Đổng","Hà Nội",4,9,21.05,105.96),
        Stop("Khai hội Vía Bà Chúa Xứ","An Giang",4,22,10.68,105.08),
        Stop("Trung thu Hội An","Đà Nẵng",8,15,15.88,108.33)
    ]
    private var filtered:[Stop]{stops.filter{(region=="Tất cả" || region==$0.area) && (month==0 || month==$0.m)}}
    let history = [(203,1930,"Thành lập Đảng Cộng sản Việt Nam"),(430,1975,"Thống nhất đất nước"),(507,1954,"Chiến thắng Điện Biên Phủ"),(819,1945,"Cách mạng Tháng Tám"),(902,1945,"Quốc khánh Việt Nam")]
    private let stories = [
        "Sớm ở Tràng An, mái chèo chạm nước. Cô lái đò khẽ nhắc cả nhà cúi đầu trước cửa hang. Lúc ngẩng lên, ai cũng thấy một khoảng trời mới.",
        "Ở Hội An, bé gửi chiếc đèn giấy xuống dòng sông. Mẹ bảo điều ước đẹp nhất là năm sau cả nhà lại cùng thả đèn.",
        "Chú bé theo ông ra ruộng sau mưa. Ông chỉ những vệt bùn trên bờ. Hóa ra đêm qua đàn cò đã về.",
        "Chiều cuối năm, ba bày lá dong ra sân. Lần đầu gói bánh méo, con buồn. Ba lấy dây lạt đánh dấu chiếc bánh để dành cho hai cha con.",
        "Một hạt cốm còn vương trên lá sen. Mở gói quà của bà, cô gái ở xa nhà bỗng nhớ con đường có hàng sấu sau cơn mưa.",
        "Trên đồi chè, chị hái những búp non. Em bé nhặt một chiếc lá già làm thuyền, thả theo dòng nước chảy qua chân đồi.",
        "Ngoại ngồi hong tóc bên hiên. Chỉ với một tàu lá dừa, ngoại làm ra chiếc đồng hồ đầu tiên cho cháu."
    ]
    var body:some View {
        List {
            Section("Chuyện nhỏ mỗi ngày · "+b.day.label) {
                PrintMark(b.day.festival ?? b.day.sign,70)
                Text(stories[(b.day.id+70000)%stories.count]).font(.body.italic())
                NavigationLink("Hành trình 24 tiết khí"){SeasonGuide(x:b.day)}
            }
            festivalList
            Section("Ngày này năm xưa") {
                let matches = history.filter{$0.0==b.day.m*100+b.day.d && $0.1<=b.day.y}
                if matches.isEmpty {Text("Chưa có tư liệu cho ngày đang xem.").foregroundStyle(.secondary)}
                ForEach(matches,id:\.0){ h in Text(String(h.1)+" · "+h.2) }
                DisclosureGroup("Các mốc lịch sử") {
                    ForEach(history,id:\.0){h in Text("\(h.0/100)/\(h.0%100)/"+String(h.1)+" · "+h.2)}
                }
                Link("Nguồn · Công báo Chính phủ",destination:URL(string:"https://congbao.chinhphu.vn/tai-ve-van-ban-so-145-2013-nd-cp-5206-5333?format=pdf")!)
            }
            Section("Hôm nay ăn gì?") {MealChoice(day:b.day)}
            Section("Sổ tay phong tục") {
                ForEach(Array(["Tết · Lên danh sách người về nhà, chuẩn bị bánh chưng hoặc bánh tét, dọn bàn thờ và hẹn giờ sum họp.","Ngày giỗ · Đối chiếu ngày âm với gia đình, phân công chuẩn bị món quen của người đã khuất và dành thời gian kể chuyện cho con cháu.","Trung thu · Làm lồng đèn, chuẩn bị mâm quả, chia bánh nướng và bánh dẻo cùng trà.","Rằm · Hỏi ý kiến người lớn về nếp nhà, chọn hoa quả theo mùa và sắp xếp buổi cơm chung."].enumerated()),id:\.offset){ r in
                    Text(r.element)
                }
                NavigationLink("Tra cứu văn khấn"){RiteShelf(x:b.day)}
            }
        }.navigationTitle("Dấu Việt")
    }
    private var areas:[String] { ["Tất cả"]+Set(stops.map{$0.area}).sorted() }
    private var festivalMap:some View {
        Map {
            ForEach(filtered){ s in
                Marker(s.id,coordinate:CLLocationCoordinate2D(latitude:s.lat,longitude:s.lon))
            }
        }.frame(height:230).id(region+String(month))
    }
    private func stopRow(_ s:Stop)->some View {
        let date = Day.from(b.day.ly,s.m,s.d,false)
        let label = date?.label ?? "Ngoài phạm vi"
        let message = "\(s.id) · \(s.area)\n\(s.d)/\(s.m) âm · \(label)"
        return Button(message){if let d=date { b.open(d) }}
    }
    private var festivalList:some View {
        Section("Bản đồ lễ hội · tuyển chọn") {
            Picker("Tỉnh, thành",selection:$region){
                ForEach(areas,id:\.self){Text($0).tag($0)}
            }
            Picker("Tháng âm",selection:$month){
                Text("Cả năm").tag(0)
                ForEach(1...12,id:\.self){Text("Tháng \($0)").tag($0)}
            }
            if filtered.isEmpty {Text("Chưa có điểm phù hợp.")}
            else {
                festivalMap
                ForEach(filtered){ s in stopRow(s) }
            }
            Text("Mốc âm lịch thường lệ và vị trí gần đúng. Kiểm tra lịch tổ chức từng năm trước khi đi.").font(.footnote)
            Link("Di sản · UNESCO",destination:URL(string:"https://ich.unesco.org/en/state/viet-nam-VN")!)
        }
    }
}
private struct MealChoice:View {
    let day:Day
    @AppStorage("city") var city=0
    @State private var weather:LocalSky?
    @State private var i=0
    var body:some View {
        let hot = (weather?.current.temperature_2m ?? 0)>29
        let wet = (weather?.current.weather_code ?? 0)>=51
        let meals:[String] = wet ? ["Bún bò Huế","Cháo gà","Canh cá nóng"] : hot ? ["Gỏi cuốn","Bún thịt nướng","Canh chua cá"] : ["Xuân":["Bánh cuốn","Bún thang","Cơm gà"],"Hạ":["Canh cua","Bún cá","Gỏi ngó sen"],"Thu":["Chả cốm","Bún ốc","Cơm sen"],"Đông":["Phở bò","Bún riêu","Cháo sườn"]][day.seasonName] ?? ["Cơm nhà"]
        VStack(alignment:.leading) {
            Text(meals[i%meals.count]).font(.headline)
            Text(weather?.summary ?? "Gợi ý theo mùa "+day.seasonName).font(.footnote)
            Button("Gợi ý món khác"){i+=1}
        }.task(id:day.id){weather = nil;if day == .today { weather = await LocalSky.read(city) }}
    }
}
