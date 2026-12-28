import SwiftUI
import CoreLocation

struct WeatherPlace:Codable,Equatable,Identifiable {
    var name:String
    var latitude:Double
    var longitude:Double
    var here=false
    var id:String {name}
    private static let towns:[(String,Double,Double)]=[
        ("Hà Nội",21.03,105.85),("TP.HCM",10.78,106.70),("Đà Nẵng",16.05,108.20),("Hải Phòng",20.86,106.68),("Cần Thơ",10.03,105.78),("Huế",16.46,107.59),
        ("Hạ Long",20.95,107.07),("Sa Pa",22.34,103.84),("Điện Biên Phủ",21.39,103.02),("Sơn La",21.33,103.91),("Lạng Sơn",21.85,106.76),("Cao Bằng",22.67,106.26),
        ("Hà Giang",22.82,104.98),("Thái Nguyên",21.59,105.85),("Việt Trì",21.32,105.40),("Bắc Ninh",21.19,106.07),("Nam Định",20.42,106.17),("Ninh Bình",20.25,105.97),
        ("Thanh Hóa",19.81,105.78),("Vinh",18.68,105.68),("Hà Tĩnh",18.34,105.91),("Đồng Hới",17.47,106.62),("Đông Hà",16.82,107.10),("Hội An",15.88,108.33),
        ("Quảng Ngãi",15.12,108.80),("Quy Nhơn",13.78,109.22),("Pleiku",13.98,108.00),("Kon Tum",14.35,108.00),("Buôn Ma Thuột",12.67,108.04),("Nha Trang",12.24,109.19),
        ("Đà Lạt",11.94,108.44),("Phan Thiết",10.93,108.10),("Vũng Tàu",10.35,107.08),("Biên Hòa",10.95,106.82),("Tây Ninh",11.31,106.10),("Mỹ Tho",10.36,106.36),
        ("Rạch Giá",10.01,105.08),("Phú Quốc",10.22,103.96),("Cà Mau",9.18,105.15),("Seoul",37.57,126.98),("Tokyo",35.68,139.69),("Đài Bắc",25.03,121.57)
    ]
    static let all:[WeatherPlace]=towns.map{WeatherPlace(name:$0.0,latitude:$0.1,longitude:$0.2)}
}
struct WeekSky:Codable {
    struct Now:Codable {let temperature_2m,relative_humidity_2m,apparent_temperature,wind_speed_10m:Double;let weather_code:Int}
    struct Days:Codable {
        let time:[String]
        let weather_code:[Int?]
        let temperature_2m_max,temperature_2m_min,precipitation_probability_max:[Double?]
        let sunrise,sunset:[String?]
    }
    struct Row:Identifiable {
        let id:Int
        let day:Day
        let code:Int
        let low,high:Double
        let rain:Int
    }
    let current:Now
    let daily:Days
    var rows:[Row] {
        let read=DateFormatter()
        read.locale=Locale(identifier:"en_US_POSIX");read.timeZone=zone;read.dateFormat="yyyy-MM-dd"
        let n=[daily.time.count,daily.weather_code.count,daily.temperature_2m_max.count,daily.temperature_2m_min.count].min() ?? 0
        return (0..<n).compactMap{i in
            guard let date=read.date(from:daily.time[i]),let low=daily.temperature_2m_min[i],let high=daily.temperature_2m_max[i] else{return nil}
            let rain=daily.precipitation_probability_max.indices.contains(i) ? daily.precipitation_probability_max[i]:nil
            return Row(id:i,day:Day(date),code:daily.weather_code[i] ?? 3,low:low,high:high,rain:Int((rain ?? 0).rounded()))
        }
    }
    func sun(_ list:[String?])->String {list.first.flatMap{$0}.map{String($0.suffix(5))} ?? "–"}
    static func words(_ code:Int)->String {
        switch code {
        case 0:return "Trời quang"
        case 1,2:return "Ít mây"
        case 3:return "Nhiều mây"
        case 45...48:return "Sương mù"
        case 51...57:return "Mưa phùn"
        case 61...63:return "Mưa"
        case 65...67:return "Mưa to"
        case 71...77,85,86:return "Có tuyết"
        case 80...82:return "Mưa rào"
        case 95...99:return "Dông"
        default:return "Nhiều mây"
        }
    }
    static func symbol(_ code:Int)->String {
        switch code {
        case 0:return "sun.max.fill"
        case 1,2:return "cloud.sun.fill"
        case 45...48:return "cloud.fog.fill"
        case 51...57:return "cloud.drizzle.fill"
        case 61...67,80...82:return "cloud.rain.fill"
        case 71...77,85,86:return "cloud.snow.fill"
        case 95...99:return "cloud.bolt.rain.fill"
        default:return "cloud.fill"
        }
    }
    static func address(_ p:WeatherPlace)->URL? {
        let spot=String(format:"latitude=%.2f&longitude=%.2f",locale:Locale(identifier:"en_US_POSIX"),p.latitude,p.longitude)
        let now="temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m"
        let days="weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
        return URL(string:"https://api.open-meteo.com/v1/forecast?\(spot)&current=\(now)&daily=\(days)&forecast_days=7&timezone=auto")
    }
}
/// The last answer, so that the page opens with something to read while it refreshes or when offline.
struct SkyCache:Codable {
    let place:WeatherPlace
    let time:Date
    let sky:WeekSky
    static let key="weather.cache"
    static func load(_ p:WeatherPlace)->SkyCache? {
        guard let data=UserDefaults.standard.data(forKey:key),let old=try? JSONDecoder().decode(Self.self,from:data),old.place==p,
              Date().timeIntervalSince(old.time)<86_400 else{return nil}
        return old
    }
}
/// Asks for one coarse fix and stops. Coordinates are rounded to about one kilometre before they leave the phone.
@MainActor final class PlaceFinder:NSObject,ObservableObject,CLLocationManagerDelegate {
    @Published var busy=false
    @Published var problem=""
    @Published var found:WeatherPlace?
    private lazy var manager:CLLocationManager={
        let m=CLLocationManager()
        m.desiredAccuracy=kCLLocationAccuracyKilometer
        m.delegate=self
        return m
    }()
    func start() {
        problem="";found=nil
        switch manager.authorizationStatus {
        case .notDetermined:busy=true;manager.requestWhenInUseAuthorization()
        case .denied,.restricted:problem="ViePN chưa được dùng vị trí. Bật trong Cài đặt iPhone, hoặc chọn thành phố bên dưới."
        default:busy=true;manager.requestLocation()
        }
    }
    private func permission(_ status:CLAuthorizationStatus) {
        guard busy,status != .notDetermined else{return}
        if status == .denied || status == .restricted {
            busy=false;problem="Bạn chưa cho phép dùng vị trí. Hãy chọn thành phố bên dưới."
        } else {manager.requestLocation()}
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager:CLLocationManager) {
        let status=manager.authorizationStatus
        Task {@MainActor in self.permission(status)}
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        guard let c=locations.last?.coordinate else{return}
        let place=WeatherPlace(name:"Vị trí của tôi",latitude:(c.latitude*100).rounded()/100,longitude:(c.longitude*100).rounded()/100,here:true)
        Task {@MainActor in self.busy=false;self.found=place}
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) {
        Task {@MainActor in self.busy=false;self.problem="Chưa lấy được vị trí. Hãy thử lại hoặc chọn thành phố."}
    }
}

struct WeatherPage:View {
    /// Theme city used by the Today page and widgets.
    @AppStorage("city") private var city=0
    @AppStorage("weather.place") private var stored=Data()
    @StateObject private var finder=PlaceFinder()
    @State private var data:SkyCache?
    @State private var busy=false
    @State private var failed=false
    @State private var choosing=false
    @State private var turn=0
    private var place:WeatherPlace {
        (try? JSONDecoder().decode(WeatherPlace.self,from:stored)) ?? WeatherPlace.all[city==1 ? 2:city==2 ? 1:0]
    }
    private func pick(_ p:WeatherPlace) {
        stored=(try? JSONEncoder().encode(p)) ?? stored
        if let i=cities.firstIndex(of:p.name) {city=i}
    }
    private func load(_ p:WeatherPlace,force:Bool) async {
        failed=false
        data=SkyCache.load(p)
        if !force,let old=data,Date().timeIntervalSince(old.time)<900 {return}
        guard let url=WeekSky.address(p) else{return}
        busy=true
        defer{busy=false}
        do {
            let (bytes,_)=try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:12))
            let fresh=SkyCache(place:p,time:Date(),sky:try JSONDecoder().decode(WeekSky.self,from:bytes))
            guard !Task.isCancelled else{return}
            data=fresh
            UserDefaults.standard.set(try? JSONEncoder().encode(fresh),forKey:SkyCache.key)
        } catch {if !Task.isCancelled {failed=true}}
    }
    private func spoken(_ row:WeekSky.Row)->String {
        let low=Int(row.low.rounded()),high=Int(row.high.rounded())
        return "\(weekdays[row.day.week]) \(row.day.d)/\(row.day.m), \(WeekSky.words(row.code)), từ \(low) đến \(high) độ, khả năng mưa \(row.rain)%"
    }
    private func line(_ row:WeekSky.Row,_ low:Double,_ high:Double)->some View {
        let span=max(1,high-low)
        let special=row.day.ld==1 || row.day.ld==15
        let moon=row.day.ld==1 ? "Mùng 1":row.day.ld==15 ? "Rằm":"Âm \(row.day.ld)"
        return HStack(spacing:10) {
            VStack(alignment:.leading,spacing:1) {
                Text(row.day==Day.today ? "Hôm nay":weekdays[row.day.week]).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text("\(row.day.d)/\(row.day.m) · \(moon)").font(.caption).foregroundStyle(special ? vermilion:Color.secondary)
            }.frame(width:88,alignment:.leading)
            VStack(spacing:1) {
                Image(systemName:WeekSky.symbol(row.code)).symbolRenderingMode(.multicolor).font(.subheadline).frame(width:36,height:30)
                    .background(LinearGradient(colors:[Color(red:0.24,green:0.52,blue:0.76),Color(red:0.46,green:0.70,blue:0.88)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:9))
                if row.rain>=20 {Text("\(row.rain)%").font(.caption2.bold()).foregroundStyle(.blue)}
            }.frame(width:40)
            Text("\(Int(row.low.rounded()))°").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary).frame(width:32,alignment:.trailing)
            GeometryReader {g in
                let from=(row.low-low)/span*g.size.width,to=(row.high-low)/span*g.size.width
                ZStack(alignment:.leading) {
                    Capsule().fill(Color.gray.opacity(0.16))
                    Capsule().fill(LinearGradient(colors:[Color(red:0.25,green:0.62,blue:0.80),Color(red:0.96,green:0.66,blue:0.20)],startPoint:.leading,endPoint:.trailing))
                        .frame(width:max(8,to-from)).offset(x:min(from,g.size.width-8))
                }
            }.frame(height:7)
            Text("\(Int(row.high.rounded()))°").font(.subheadline.bold().monospacedDigit()).frame(width:32,alignment:.leading)
        }.padding(.vertical,3).accessibilityElement(children:.ignore)
            .accessibilityLabel(spoken(row))
    }
    var body:some View {
        let here=place
        Form {
            if let sky=data?.sky {
                ToolHero("Weather","\(Int(sky.current.temperature_2m.rounded()))°C",here.name+" · "+WeekSky.words(sky.current.weather_code)){
                    HStack(spacing:9) {
                        FigureTile(value:"\(Int(sky.current.apparent_temperature.rounded()))°",caption:"Cảm giác",icon:"thermometer.medium")
                        FigureTile(value:"\(Int(sky.current.relative_humidity_2m.rounded()))%",caption:"Độ ẩm",icon:"humidity.fill")
                        FigureTile(value:"\(Int(sky.current.wind_speed_10m.rounded()))",caption:"Gió (km/h)",icon:"wind")
                    }
                }.bareRow()
            } else {
                ToolHero("Weather",here.name,failed ? "Chưa tải được dự báo.":"Đang tải dự báo 7 ngày…").bareRow()
            }
            if failed {Notice(data==nil ? "Không kết nối được. Kiểm tra mạng rồi thử lại.":"Không kết nối được. Đang hiện dự báo đã lưu.",warning:true).bareRow()}
            Section {
                Button {finder.start()} label:{
                    HStack {
                        Label("Dùng vị trí của tôi",systemImage:here.here ? "location.fill":"location")
                        Spacer()
                        if finder.busy {ProgressView()}
                    }
                }.foregroundStyle(jadeText).disabled(finder.busy)
                Button {choosing=true} label:{
                    HStack {
                        Label("Chọn thành phố",systemImage:"mappin.and.ellipse")
                        Spacer()
                        Text(here.name).foregroundStyle(Color.secondary)
                    }
                }.foregroundStyle(jadeText)
                if !finder.problem.isEmpty {Notice(finder.problem,warning:true)}
            } footer:{Text("Vị trí được làm tròn khoảng 1 km rồi gửi tới Open-Meteo để lấy dự báo. ViePN không lưu lịch sử di chuyển.")}
            if let sky=data?.sky {
                let rows=sky.rows
                Section {
                    let low=rows.map(\.low).min() ?? 0,high=rows.map(\.high).max() ?? 1
                    ForEach(rows){line($0,low,high)}
                } header:{PartTitle("7 ngày tới")}
                Section {
                    LabeledContent("Mặt trời mọc – lặn",value:sky.sun(sky.daily.sunrise)+" – "+sky.sun(sky.daily.sunset))
                    LabeledContent("Tiết khí",value:Day.today.term)
                } header:{PartTitle("Hôm nay")} footer:{
                    VStack(alignment:.leading,spacing:4) {
                        if let time=data?.time {Text("Cập nhật lúc "+time.formatted(date:.omitted,time:.shortened)+". Kéo xuống để tải lại.")}
                        Link("Nguồn dự báo · Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)
                    }
                }
            } else if failed {
                Button("Thử lại"){turn+=1}.buttonStyle(SolidAction()).disabled(busy).bareRow(10)
            }
        }.paper().navigationTitle("Thời tiết")
        .task(id:here.name+"\(here.latitude),\(here.longitude),\(turn)"){await load(here,force:turn>0)}
        .refreshable {await load(here,force:true)}
        .onChange(of:finder.found){_,p in if let p=p {pick(p)}}
        .sheet(isPresented:$choosing){PlacePicker(current:here.name){pick($0)}}
    }
}
private struct PlacePicker:View {
    let current:String
    let choose:(WeatherPlace)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var search=""
    var body:some View {
        NavigationStack {
            List(WeatherPlace.all.filter{search.isEmpty || $0.name.range(of:search,options:[.caseInsensitive,.diacriticInsensitive]) != nil}){p in
                Button {choose(p);dismiss()} label:{
                    HStack {
                        Text(p.name).foregroundStyle(.primary)
                        Spacer()
                        if p.name==current {Image(systemName:"checkmark").foregroundStyle(jadeText)}
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }.searchable(text:$search,prompt:"Tìm thành phố").navigationTitle("Chọn thành phố").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}}}
        }
    }
}
