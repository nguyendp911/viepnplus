import Foundation
let proverbs = ["Uống nước nhớ nguồn.","Có công mài sắt, có ngày nên kim.","Ăn quả nhớ kẻ trồng cây.","Một cây làm chẳng nên non, ba cây chụm lại nên hòn núi cao.","Đi một ngày đàng, học một sàng khôn.","Lá lành đùm lá rách.","Thương người như thể thương thân."]
let cities = ["Hà Nội","Đà Nẵng","TP.HCM"]
struct Forecast:Decodable {
    struct Current:Decodable { let temperature_2m,relative_humidity_2m:Double; let weather_code:Int? }
    let current:Current
    static func summary(_ i:Int) async ->String? {
        guard let c=await reading(i) else{return nil}
        return String(format:"%.0f°C · Ẩm %.0f%%",c.temperature_2m,c.relative_humidity_2m)
    }
    static func reading(_ i:Int) async ->Current? {
        guard cities.indices.contains(i) else{return nil}
        let coords = ["21.03&longitude=105.85","16.05&longitude=108.2","10.78&longitude=106.7"]
        guard let url = URL(string:"https://api.open-meteo.com/v1/forecast?latitude="+coords[i]+"&current=temperature_2m,relative_humidity_2m,weather_code") else {return nil}
        do {
            let (data,_) = try await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:8))
            let c = try JSONDecoder().decode(Self.self,from:data).current
            return c
        } catch {return nil}
    }
}