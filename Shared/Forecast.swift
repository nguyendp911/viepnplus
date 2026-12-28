import Foundation
let proverbs = ["Uống nước nhớ nguồn.","Có công mài sắt, có ngày nên kim.","Ăn quả nhớ kẻ trồng cây.","Một cây làm chẳng nên non, ba cây chụm lại nên hòn núi cao.","Đi một ngày đàng, học một sàng khôn.","Lá lành đùm lá rách.","Thương người như thể thương thân."]
let cities = ["Hà Nội","Đà Nẵng","TP.HCM"]
enum SkyWords {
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
    static func symbol(_ code:Int,night:Bool=false)->String {
        switch code {
        case 0:return night ? "moon.stars.fill":"sun.max.fill"
        case 1,2:return night ? "cloud.moon.fill":"cloud.sun.fill"
        case 45...48:return "cloud.fog.fill"
        case 51...57:return "cloud.drizzle.fill"
        case 61...67,80...82:return "cloud.rain.fill"
        case 71...77,85,86:return "cloud.snow.fill"
        case 95...99:return "cloud.bolt.rain.fill"
        default:return "cloud.fill"
        }
    }
    static func night(_ hour:Int)->Bool {hour<6 || hour>=18}
}
/// What the weather widgets show: the current reading and the next hours.
struct SkyNow:Codable,Equatable {
    struct Hour:Codable,Equatable {
        let hour,temp,code:Int
    }
    var place:String
    var temp:Int
    var humidity:Int
    var code:Int
    var low:Int
    var high:Int
    var hours:[Hour]
    var time:Date
    private var night:Bool {SkyWords.night(vn.component(.hour,from:time))}
    var words:String {SkyWords.words(code)}
    var symbol:String {SkyWords.symbol(code,night:night)}
    var clock:String {String(format:"%02d:%02d",vn.component(.hour,from:time),vn.component(.minute,from:time))}
    static func sample(_ time:Date)->SkyNow {
        let h=vn.component(.hour,from:time)
        let next=(1...5).map{i in Hour(hour:(h+i*3)%24,temp:[21,20,18,17,19][i-1],code:[1,3,61,3,1][i-1])}
        return SkyNow(place:"Hà Nội",temp:19,humidity:72,code:2,low:15,high:21,hours:next,time:time)
    }
}
struct Forecast:Decodable {
    struct Current:Decodable { let temperature_2m,relative_humidity_2m:Double; let weather_code:Int? }
    struct Hours:Decodable { let time:[Int]; let temperature_2m:[Double?]; let weather_code:[Int?] }
    struct Days:Decodable { let temperature_2m_max,temperature_2m_min:[Double?] }
    let current:Current
    var hourly:Hours?
    var daily:Days?
    private static let coords=["21.03&longitude=105.85","16.05&longitude=108.2","10.78&longitude=106.7"]
    private static func fetch(_ i:Int,_ extra:String="") async ->Forecast? {
        guard cities.indices.contains(i),
              let url=URL(string:"https://api.open-meteo.com/v1/forecast?latitude="+coords[i]+"&current=temperature_2m,relative_humidity_2m,weather_code"+extra) else{return nil}
        do {
            let (data,_)=try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:8))
            return try JSONDecoder().decode(Self.self,from:data)
        } catch {return nil}
    }
    static func reading(_ i:Int) async ->Current? {await fetch(i)?.current}
    func sky(_ place:String,at now:Date)->SkyNow {
        let temp=Int(current.temperature_2m.rounded())
        var rows=[SkyNow.Hour]()
        if let h=hourly {
            for i in 0..<min(h.time.count,h.temperature_2m.count,h.weather_code.count) {
                let when=Date(timeIntervalSince1970:Double(h.time[i]))
                guard rows.count<5,when>=now.addingTimeInterval(Double(rows.count)*10800+3600),let t=h.temperature_2m[i] else{continue}
                rows.append(SkyNow.Hour(hour:vn.component(.hour,from:when),temp:Int(t.rounded()),code:h.weather_code[i] ?? 3))
            }
        }
        let low=daily?.temperature_2m_min.first.flatMap{$0}.map{Int($0.rounded())} ?? temp
        let high=daily?.temperature_2m_max.first.flatMap{$0}.map{Int($0.rounded())} ?? temp
        return SkyNow(place:place,temp:temp,humidity:Int(current.relative_humidity_2m.rounded()),code:current.weather_code ?? 3,
                      low:min(low,temp),high:max(high,temp),hours:rows,time:now)
    }
    /// The last good answer is kept for six hours, so one failed request does not blank the widget.
    static func sky(_ i:Int) async ->SkyNow? {
        guard cities.indices.contains(i) else{return nil}
        let key="sky.v1.\(i)",now=Date()
        let extra="&hourly=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min&forecast_days=2&timeformat=unixtime&timezone=Asia%2FBangkok"
        if let fresh=await fetch(i,extra)?.sky(cities[i],at:now) {
            if let raw=try? JSONEncoder().encode(fresh) {UserDefaults.standard.set(raw,forKey:key)}
            return fresh
        }
        guard let raw=UserDefaults.standard.data(forKey:key),let old=try? JSONDecoder().decode(SkyNow.self,from:raw),
              now.timeIntervalSince(old.time)<21600,now>=old.time else{return nil}
        return old
    }
}
