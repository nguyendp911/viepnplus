#if targetEnvironment(simulator)
import SwiftUI

/// The memory house at fixed moments with a sample family, opened by PREVIEW_TAB for screenshots.
struct HomeProof:View {
    let page:Int
    static let pages=110..<127
    @State private var sample:MemoryHouse.Sample?
    private static func at(_ y:Int,_ m:Int,_ d:Int,_ h:Double)->Date {
        vn.date(from:DateComponents(timeZone:zone,year:y,month:m,day:d))!.addingTimeInterval(h*3600)
    }
    private static func family(_ rite:Date?)->[Kin] {
        func face(_ name:String)->Data? {UIImage(named:name).flatMap{$0.jpegData(compressionQuality:0.8)}}
        let day=rite.map{Day($0)}
        // Ten lunar years before the day that is shown.
        let past=day.flatMap{Day.from($0.ly-10,$0.lm,$0.ld,false)?.id}
        return [Kin(name:"Trần Văn Sơn",memorial:past ?? Day.from(2015,8,12,false)?.id,portrait:face("Folk0")),Kin(name:"Nguyễn Thị Hoa",memorial:Day.from(2019,3,4,false)?.id),
                Kin(name:"Trần Minh An"),Kin(name:"Lê Thu Hà"),Kin(name:"Trần Gia Bảo"),Kin(name:"Trần Khánh Linh"),Kin(name:"Trần Quốc Huy"),Kin(name:"Phạm Ngọc Mai")]
    }
    private func make() async->MemoryHouse.Sample {
        typealias S=MemoryHouse.Sample
        let files=[110,116].contains(page) ? try? await KeepsakeProof.album():nil
        func s(_ d:Date,_ weather:Int=1,_ place:HomePlace = .yard,letters:Int=0,rite:Bool=false,altar:String?=nil)->S {
            S(moment:d,weather:weather,place:place,people:Self.family(rite ? d:nil),files:files,letters:letters,altar:altar)
        }
        switch page {
        case 110:return s(Self.at(2026,12,29,9.5))
        case 111:return s(Self.at(2027,1,20,17.92),2)
        case 112:return s(Self.at(2027,1,22,21.5),1)
        case 113:return s(Self.at(2027,2,6,8.5))
        // Fifty seconds pass before the picture is taken.
        case 114:return s(Self.at(2027,2,6,-0.0055))
        case 115:return s(Self.at(2026,12,29,19),1,.altar,rite:true)
        case 116:return s(Self.at(2026,12,29,10),1,.photos)
        case 117:return s(Self.at(2026,12,29,10),1,.letters,letters:2)
        case 118:return s(Self.at(2026,12,29,10),1,.tree)
        case 119:return s(Self.at(2026,12,29,15),63)
        case 120:return s(Self.at(2026,12,29,20),1,.stories)
        case 121:return s(Self.at(2027,2,4,19.5),1,.chest)
        case 123:return s(Self.at(2026,12,29,19),1,.altar,rite:true,altar:"AltarBuddha")
        // An ordinary evening: both ancestors stand beside the picture.
        case 125:return s(Self.at(2026,12,28,10),1,.altar,altar:"AltarSacredHeart")
        case 122:return s(Self.at(2027,2,5,23.95))
        default:return s(Self.at(2027,2,6,8.5))
        }
    }
    var body:some View {
        Group {
            if page==124 {MemoryHouse()} else if page==126 {AltarPicker()} else if let sample=sample {MemoryHouse(sample:sample)} else {ProgressView()}
        }.task {if page != 124 && page != 126 {sample=await make()}}
    }
}
#endif
