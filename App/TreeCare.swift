import Foundation

struct TreeCare:Codable,Equatable {
    static let flowers=["PeachBloom","MaiBloom","WhiteBloom","CamelliaBloom","CosmosBloom","LotusBloom"]
    static let tools=["WaterCan","SoilFeed","FallenLeaves"]
    static let names=["Tưới nước","Bón phân","Dọn lá vàng"]
    private(set) var visits:[Int:Int]=[:]
    var days:Int {visits.count}
    var blooms:Int {days + visits.values.filter{$0==7}.count}
    var species:Int {min(Self.flowers.count,1+days/3)}
    func done(_ task:Int,on day:Int)->Bool {
        Self.tools.indices.contains(task) && ((visits[day] ?? 0) & (1<<task)) != 0
    }
    func completed(_ day:Int)->Int {(visits[day] ?? 0).nonzeroBitCount}
    mutating func visit(_ day:Int) {
        if visits[day]==nil {visits[day]=0}
    }
    mutating func finish(_ task:Int,on day:Int) {
        guard Self.tools.indices.contains(task) else{return}
        visits[day,default:0] |= 1<<task
    }
}

// TreePhoto.day is initialized from the capture date and can be corrected
// by the owner for scans or media with no original timestamp.
enum LeafAge:Int,CaseIterable {
    case spring,green,gold,amber,copper
    static func at(_ capture:Int,on today:Int)->Self {
        switch max(0,today-capture) {
        case 0..<30:return .spring
        case 30..<180:return .green
        case 180..<365:return .gold
        case 365..<1095:return .amber
        default:return .copper
        }
    }
    var label:String {
        switch self {
        case .spring:return "Lá non"
        case .green:return "Lá xanh"
        case .gold:return "Lá vàng"
        case .amber:return "Lá cam"
        case .copper:return "Lá nâu đỏ"
        }
    }
    var range:String {
        switch self {
        case .spring:return "Dưới 30 ngày"
        case .green:return "30 đến 179 ngày"
        case .gold:return "180 đến 364 ngày"
        case .amber:return "1 đến dưới 3 năm"
        case .copper:return "Từ 3 năm"
        }
    }
}
