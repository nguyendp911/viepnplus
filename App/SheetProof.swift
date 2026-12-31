#if targetEnvironment(simulator)
import SwiftUI

/// Pages 190 to 205 of the screenshot run: sheets and pickers that are only reached from inside other pages.
struct SheetProof:View {
    let page:Int
    static let pages=190..<206
    @StateObject private var book=Book()
    @StateObject private var kin=KinStore()
    /// These bring their own bar.
    private var framed:Bool {[192,193,194,197,199,201,202,203,204].contains(page)}
    @ViewBuilder private var content:some View {
        let people=kin.graph.people,year=TetBook.season(.today)
        switch page {
        case 190:AltarPicker()
        case 191:Gallery()
        case 192:KinEditor(store:kin,draft:KinDraft())
        case 193:KinEditor(store:kin,draft:KinDraft(person:people[0]))
        case 194:KinRoute(graph:kin.graph,source:people[0],target:people[people.count-1]){_ in}
        case 195:KinChooser(people:people,title:"Chọn người thân"){_ in}
        case 196:WidgetGallery(day:.today)
        case 197:KoreanReview(day:.today,raw:.constant(""),slow:.constant(false))
        case 198:WorldThemes()
        case 199:StoryTellers(graph:kin.graph)
        case 200:StoryEditor(take:StoryTake(file:"mau.m4a",person:people[2].id,ask:"Ngày xưa ông bà gặp nhau thế nào?",title:"Ngày gặp ông",seconds:312),fresh:true,close:{})
        case 201:GiftSheet(gift:Lixi(year:year,name:"Bé Na",group:0,amount:200_000),isNew:true,book:TetProof.sample){_ in true}
        case 202:TaskSheet(task:TetTask(year:year,title:"Đặt bánh chưng"),isNew:true){_ in true}
        case 203:AmountSheet(title:"Ngân sách Tết",note:"Số tiền cả nhà định chi cho Tết này.",value:12_000_000,quick:[5_000_000,10_000_000,20_000_000]){_ in true}
        case 204:PlacePicker(current:"Hà Nội"){_ in}
        default:AtelierHouse()
        }
    }
    var body:some View {
        Group {
            if !kin.loaded {ProgressView()}
            else if framed {content.toolbar(.hidden,for:.navigationBar)}
            else {content.navigationBarTitleDisplayMode(.inline)}
        }.environmentObject(book).task {if !kin.loaded {kin.preview()}}
    }
}
#endif
