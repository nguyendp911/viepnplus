#if targetEnvironment(simulator)
import CoreLocation
import SwiftUI

/// Pages of the new Premium tools with a family of samples, for the screenshots and the tap tests.
struct NewProof:View {
    let page:Int
    static let pages=220..<246
    @StateObject private var book=Book()
    @StateObject private var kin=KinStore()
    @State private var files:AlbumFiles?
    @State private var pictures=[UUID]()
    /// Made once: every sample has codes of its own.
    private struct Kit {
        let elders:[Kin]
        let graves:GraveBook
        let clan:ShelfStore<ClanBook>
        let graveStore:ShelfStore<GraveBook>
        let paperStore:ShelfStore<PaperBook>
        let childStore:ShelfStore<ChildBook>
    }
    @State private var kit:Kit?
    /// These bring their own bar.
    private var framed:Bool {[224,227,229,232,236,241,242,243].contains(page)}
    private static func day(_ y:Int,_ m:Int,_ d:Int)->Int {Day(vn.date(from:DateComponents(year:y,month:m,day:d))!).id}

    private var fund:ClanFund {
        let t=Day.today.id
        var f=ClanFund(name:"Giỗ tổ họ Trần",kind:0,share:500_000,due:t+24,how:"Gửi bác Sơn trưởng họ, hoặc đưa trực tiếp hôm giỗ.",made:t-10)
        func person(_ name:String,_ shares:Int,_ paid:Int,_ ago:Int)->FundMember {FundMember(name:name,shares:shares,paid:paid,paidOn:paid>0 ? t-ago:nil)}
        f.members=[person("Nhà bác Sơn",2,1_000_000,8),person("Nhà cô Hà",1,500_000,5),person("Nhà chú An",1,200_000,2),person("Minh Anh",1,0,0),person("Nhà bác Tư",2,0,0)]
        f.costs=[FundCost(title:"Đặt cọc mâm cỗ",amount:800_000,day:t-3),FundCost(title:"Hoa, trái cây",amount:250_000,day:t-1)]
        return f
    }
    private var clan:ClanBook {
        let t=Day.today.id
        var second=ClanFund(name:"Sửa nhà thờ họ",kind:2,share:2_000_000,due:t+120,made:t-40)
        for i in 1...6 {
            let done=i<6
            second.members.append(FundMember(name:"Nhà số \(i)",paid:done ? 2_000_000:0,paidOn:done ? t-20:nil))
        }
        return ClanBook(funds:[fund,second])
    }
    /// The same people, two of them gone.
    private var elders:[Kin] {
        var a=Kin(name:"Trần Văn Lộc",birthday:Self.day(1935,4,2),memorial:Self.day(2012,9,14),sex:.male)
        var b=Kin(name:"Phạm Thị Mận",birthday:Self.day(1938,11,20),memorial:Self.day(2019,3,6),sex:.female)
        var c=Kin(name:"Trần Văn Thành",birthday:Self.day(1941,1,9),memorial:Self.day(2021,7,1),sex:.male)
        a.emblem=1;b.emblem=0;c.emblem=5
        return [a,b,c]
    }
    private func graves(_ people:[Kin])->GraveBook {
        GraveBook(graves:[
            Grave(name:"Trần Văn Lộc",kin:people[0].id,latitude:15.8839,longitude:108.3181,place:"Nghĩa trang Thanh Hà, Hội An",plot:"Khu B, hàng 4, số 12",hint:"Cổng phía tây, đi thẳng tới cây đa rồi rẽ trái.",photos:Array(pictures.prefix(2)),visited:Day.today.id-210),
            Grave(name:"Phạm Thị Mận",kin:people[1].id,latitude:15.8846,longitude:108.3190,place:"Nghĩa trang Thanh Hà, Hội An",plot:"Khu B, hàng 4, số 13")
        ])
    }
    private var papers:PaperBook {
        let t=Day.today.id
        func paper(_ kind:Int,_ owner:String,_ left:Int,_ lead:Int)->HomePaper {HomePaper(kind:kind,owner:owner,expires:t+left,lead:lead)}
        var b=PaperBook()
        b.papers=[paper(2,"43A 123.45",12,21),paper(0,"Trần Minh An",160,210),paper(5,"Mẹ Hà",95,30),paper(3,"43A 123.45",240,14),paper(7,"Tủ lạnh",-9,21),paper(9,"Thuê nhà",900,45)]
        return b
    }
    private var children:ChildBook {
        let born=Day.today.id-792
        var c=HomeChild(name:"Hạ Vy",birthday:born,girl:true)
        let days=[0,61,122,183,275,366,458,550,670,780],tall=[49.5,57.4,62.5,66.0,70.4,74.6,78.0,81.2,84.6,87.6],heavy=[3.3,5.3,6.6,7.5,8.5,9.1,9.9,10.5,11.3,12.0]
        c.measures=days.indices.map{ChildMeasure(day:born+days[$0],height:tall[$0],weight:heavy[$0])}
        c.marks=[ChildMark(day:born+44,title:"Nụ cười đầu tiên"),ChildMark(day:born+380,title:"Bước đi đầu tiên",note:"Đi từ tay mẹ sang tay ba, ba bước rồi ngồi bệt xuống cười.",photo:pictures.dropFirst(2).first)]
        let ages=[30,183,366,550]
        for (i,id) in pictures.prefix(4).enumerated() {c.photos.append(ChildPhoto(id:id,day:born+ages[i]))}
        return ChildBook(children:[c,HomeChild(name:"Gia Bảo",birthday:Self.day(2018,5,18))])
    }
    private var tray:TrayBook {
        var a=TrayPlan(people:12,dishes:Feast.yearEnd.start(south:false));a.bought=["Gà ta","Giò lụa","Hương"]
        var b=TrayPlan(people:20,south:true,dishes:Feast.memorial.start(south:true));b.extra=["Cá lóc nướng"]
        return TrayBook(plans:[Feast.yearEnd.rawValue:a,Feast.memorial.rawValue:b])
    }
    private var luck:LuckBook {
        let y=TetBook.season(.today),t=Day.today.id
        return LuckBook(picks:[LuckyPick(year:y,name:"Mẹ Hà",wish:3,day:t),LuckyPick(year:y,name:"Ba Sơn",wish:11,day:t)])
    }
    @ViewBuilder private func content(_ kit:Kit)->some View {
        let people=kin.graph.people,old=kit.elders
        switch page {
        case 220:FirstGuestPage(sample:people,born:1962)
        case 221:TrayPage(sample:tray)
        case 222:TrayPage(sample:tray,feast:.memorial)
        case 223:LuckTree(sample:luck)
        case 224:WishSheet(pick:luck.picks[0])
        case 225:ClanFunds(sample:kit.clan.value)
        case 226:FundPage(store:kit.clan,id:kit.clan.value.funds[0].id)
        case 227:ScrollView {FundSheet(fund:kit.clan.value.funds[0]).frame(width:390)}
        case 228:GraveMap(sample:kit.graves,people:old)
        case 229:GraveEditor(store:kit.graveStore,grave:kit.graves.graves[0],people:old)
        case 230:SpotPicker(start:CLLocationCoordinate2D(latitude:15.8839,longitude:108.3181),words:"Hội An"){_ in}
        case 231:PaperCabinet(sample:kit.paperStore.value)
        case 232:PaperEditor(store:kit.paperStore,paper:kit.paperStore.value.papers[1])
        case 233:ChildrenPage(sample:kit.childStore.value)
        case 234:ChildPage(store:kit.childStore,id:kit.childStore.value.children[0].id)
        case 235:FamilyYear(files:files ?? AlbumFiles())
        case 236:GuestInvite(guest:FirstGuestPage.Guest(person:people[0],match:FirstGuest(born:1992,host:1962,year:TetBook.season(.today))),host:"ông Sơn",first:TetBook.first(TetBook.season(.today)) ?? .today,hours:FirstGuest.hours(TetBook.first(TetBook.season(.today)) ?? .today))
        case 237:TrayPage(sample:TrayBook(),feast:.plain)
        case 238:GraveMap(sample:GraveBook(),people:old)
        // The real book on the phone, to see that it is still there after a restart.
        case 239:ClanFunds()
        case 240:PaperCabinet(sample:PaperBook())
        case 241:FundPeople(known:[]){_ in}
        case 242:MemberEditor(fund:kit.clan.value.funds[0],member:kit.clan.value.funds[0].members[2]){_ in}
        case 243:MeasureEditor(birthday:Day.today.id-400){_ in true}
        case 244:ChildrenPage(sample:ChildBook())
        default:YearCard(top:"Nhà mình",main:"2026",bottom:"Một năm của nhà mình")
        }
    }
    var body:some View {
        Group {
            if let kit=kit {
                if framed {content(kit).toolbar(.hidden,for:.navigationBar)} else {content(kit).navigationBarTitleDisplayMode(.inline)}
            } else {ProgressView()}
        }.environmentObject(book).task {
            guard kit==nil else{return}
            kin.preview()
            if page != 239 {
                HomeFiles.home=FileManager.default.temporaryDirectory.appendingPathComponent("NepNhaMau",isDirectory:true)
                if [228,229,233,234].contains(page) {
                    for name in ["HoiAn","Rice","TrangAn","Harbor"] {
                        if let data=UIImage(named:name)?.jpegData(compressionQuality:0.8),let id=try? HomeFiles.keep(data,most:900) {pictures.append(id)}
                    }
                }
            }
            if page==235 {
                let album=AlbumFiles(root:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
                let y=Day.today.y-1
                for (i,item) in [("HoiAn",2,"Phố Hội ngày rằm"),("Rice",5,"Lúa chín quê ngoại"),("TrangAn",5,"Đi thuyền cùng bà"),("Harbor",8,"Hoàng hôn trên vịnh")].enumerated() {
                    if let data=UIImage(named:item.0)?.jpegData(compressionQuality:0.8) {_=try? await album.add(data,day:Self.day(y,item.1,4+i*3),caption:item.2)}
                }
                files=album
            }
            let old=elders,yard=graves(old)
            kit=Kit(elders:old,graves:yard,clan:ShelfStore(clan),graveStore:ShelfStore(yard),paperStore:ShelfStore(papers),childStore:ShelfStore(children))
        }
    }
}
#endif
