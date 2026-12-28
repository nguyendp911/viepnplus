#if targetEnvironment(simulator)
import SwiftUI
import WidgetKit

struct AtelierProof:View {
    let sheet:Int
    let day=Day.today
    var sample:AtelierData {
        var data=AtelierData()
        data.days=24;data.flowers=13;data.photoCount=28
        data.photos=["Brocade","Harbor","HoiAn"].compactMap{UIImage(named:$0)?.preparingThumbnail(of:CGSize(width:123,height:123))?.jpegData(compressionQuality:0.85)}
        data.style.headline="Thương ngày mới"
        data.style.object=1
        data.family=(0..<4).map{AtelierPerson(id:UUID(),name:["An","Hoa","Minh","Linh"][$0],face:2+$0,birthday:Day(day.id+2+$0*3).shift(-240).id)}
        data.agenda=[AtelierMoment(time:day.date.addingTimeInterval(11*3600),label:"Đón con về nhà")]
        data.style.started=day.date
        data.style.destination=day.date.addingTimeInterval(20*3600)
        data.style.occasion="Bữa tối gia đình"
        data.rewards.visit(day.id,done:3,flowers:12,hearts:18)
        return data
    }
    var body:some View {
        let d=sample
        let columns=sheet==8 ? 2:3
        let family:WidgetFamily=sheet==7 ? .systemSmall:sheet==8 ? .systemMedium:.systemLarge
        return VStack(alignment:.leading,spacing:16) {
            ForEach(0..<((9+columns-1)/columns),id:\.self){r in
                HStack(spacing:16){
                    ForEach(0..<columns,id:\.self){c in
                        let i=r*columns+c
                        if i<9 {
                            AtelierSample(kind:AtelierKind.allCases[i],data:d,date:day.date.addingTimeInterval(8*3600),family:family)
                                .frame(width:sheet==7 ? 158:338,height:sheet==9 ? 350:158)
                        }
                    }
                }
            }
        }.padding(18).background(Color(red:0.94,green:0.92,blue:0.87))
    }
}

struct OrbitProof:View {
    @State private var items=[TreePhoto]()
    @State private var care=TreeCare()
    @State private var files=AlbumFiles(root:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    var body:some View {
        OrbitTree(photos:items,files:files,care:care,motion:true).id(items.count)
            .task {
                guard items.isEmpty else{return}
                var result=[TreePhoto]()
                for i in 0..<12 {
                    guard let data=UIImage(named:["Brocade","Harbor","HoiAn","Rice"][i%4])?.jpegData(compressionQuality:0.86),
                          let item=try? await files.add(data,day:Day.today.id-i*93) else{return}
                    result.append(item)
                }
                for i in 0..<24 {care.visit(Day.today.id-i)}
                items=result
                try? Data([1]).write(to:URL.documentsDirectory.appendingPathComponent("OrbitReady"))
            }
    }
}
#endif
