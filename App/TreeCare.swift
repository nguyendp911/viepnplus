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
