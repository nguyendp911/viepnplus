#if targetEnvironment(simulator)
import SwiftUI
import PDFKit

/// Memory book, family sheet and alarms with samples, opened by PREVIEW_TAB for screenshots. Nothing is saved to the calendar.
struct KeepsakeProof:View {
    let page:Int
    static let pages=96..<105
    @StateObject private var book=Book()
    @StateObject private var kin=KinStore()
    @State private var files:AlbumFiles?
    @State private var note="Đang chuẩn bị"

    private static func day(_ m:Int,_ d:Int)->Int {Day(vn.date(from:DateComponents(year:Day.today.y,month:m,day:d))!).id}
    static func album() async throws->AlbumFiles {
        let files=AlbumFiles(root:FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let art=["TrangAn","Rice","HoiAn","Brocade","Harbor","TetNight"]
        let words=["Sáng sớm trên bến, cả nhà lên thuyền","Mùa lúa chín ở quê ngoại","Phố lên đèn, Bắp đòi mua đèn lồng","","Biển đêm, ba kể chuyện ngày xưa","Bữa cơm tất niên"]
        for i in 0..<26 {
            let m=[1,1,2,2,2,2,2,3,4,4,4,6,6,6,6,6,6,8,9,9,10,10,11,11,11,11][i],source=UIImage(named:art[i%6])!
            let shape=[0.75,1.33,1,0.56,1.5,1.78][(i*5+i/6)%6],w=source.size.width*source.scale,h=source.size.height*source.scale
            let size=w/h>shape ? CGSize(width:h*shape,height:h):CGSize(width:w,height:w/shape)
            let f=UIGraphicsImageRendererFormat();f.scale=1
            let cut=UIGraphicsImageRenderer(size:size,format:f).image{_ in source.draw(in:CGRect(x:(size.width-w)/2,y:(size.height-h)*0.7,width:w,height:h))}
            var p=try await files.add(cut.jpegData(compressionQuality:0.85)!,day:day(m,2+i%25),caption:words[i%6])
            if i%7==5 {p.favorite=true;try await files.update(p)}
        }
        return files
    }
    static func events()->[Reminder] {
        var a=Reminder(start:day(2,17),title:"Mùng một Tết",note:"Sáng chúc Tết ông bà nội, trưa sang ngoại. Bắp tự khoanh tay chúc, cả nhà cười mãi.",category:2)
        a.member="Cả nhà"
        var rite=Reminder(start:day(4,18)-3653,title:"Giỗ ông nội",note:"",mode:6,category:0);rite.alarm=2;rite.member="Ông nội"
        let cake=Reminder(start:day(6,9)-3652,title:"Sinh nhật mẹ",mode:4,hour:18,category:1)
        var exam=Reminder(start:Day.today.id+5,title:"Khám sức khỏe cho ba",hour:7,minute:30,category:3);exam.priority=true
        var visa=Reminder(start:Day.today.id+2,title:"Nộp hồ sơ nhà",hour:9,category:3);visa.alarm=1
        return [a,rite,cake,exam,visa,Reminder(start:day(11,8),title:"Dọn về nhà mới",note:"Nhà còn trống, cả nhà ngồi bệt ăn mì gói mà vui.",category:2)]
    }
    private func write(_ image:UIImage,_ name:String)throws {
        try image.jpegData(compressionQuality:0.72)!.write(to:URL.documentsDirectory.appendingPathComponent("Proof-\(name).jpg"))
    }
    /// Reads the finished PDF back, so the pictures show what a printer would get.
    private func contact(_ url:URL,columns:Int,side:CGFloat,name:String,limit:Int=60)throws {
        guard let doc=PDFDocument(url:url) else{throw CocoaError(.fileReadCorruptFile)}
        let n=min(limit,doc.pageCount),rows=(n+columns-1)/columns
        let shape=doc.page(at:0)!.bounds(for:.mediaBox).size,high=side*shape.height/shape.width
        let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=true
        try write(UIGraphicsImageRenderer(size:CGSize(width:CGFloat(columns)*(side+8),height:CGFloat(rows)*(high+8)),format:f).image{r in
            UIColor.gray.setFill();r.fill(CGRect(x:0,y:0,width:5000,height:9000))
            for i in 0..<n {
                let page=doc.page(at:i)!,b=page.bounds(for:.mediaBox),k=side/b.width
                r.cgContext.saveGState()
                r.cgContext.translateBy(x:CGFloat(i%columns)*(side+8)+4,y:CGFloat(i/columns)*(high+8)+4+b.height*k)
                r.cgContext.scaleBy(x:k,y:-k)
                UIColor.white.setFill();r.cgContext.fill(b)
                page.draw(with:.mediaBox,to:r.cgContext)
                r.cgContext.restoreGState()
            }
        },name)
    }
    private func export() async {
        do {
            let shelf=await BookShelf.load(try await Self.album(),events:Self.events())
            let letters=[BookLetter(who:"Bắp",body:"Con ơi, khi con đọc lá thư này thì ba mẹ đã già thêm một chút.\n\nHôm nay con vừa tập đi xe đạp, ngã hai lần mà không khóc. Ba muốn con nhớ rằng mỗi lần ngã đều có người chờ con đứng dậy.",day:Self.day(6,1))]
            for size in [BookSize.square,.a4] {
                let pages=MemoryBookPlan(year:Day.today.y,options:BookOptions(owner:"Nhà An và Lan",size:size),photos:shelf.photos,notes:shelf.notes,letters:letters,measure:PrintPainter.measure).pages()
                let url=try PrintPainter.pdf(pages,shelf.pictures,name:"Sach\(size.rawValue)",bleed:size == .a4){_ in}
                let bytes=try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
                print("Keepsake: book",pages.count,"pages",bytes/1024,"KB")
                precondition(PDFDocument(url:url)?.pageCount==pages.count)
                try contact(url,columns:4,side:460,name:"Sach\(size.rawValue)")
            }
            let graph=kin.graph
            let pictures=PrintPictures{key in if case .kin(let id)=key {return graph.byID[id]?.portrait};return nil}
            for style in TreeStyle.allCases {
                let sheet=TreePlan(graph,options:TreeOptions(style:style,paper:.a2),measure:PrintPainter.measure).sheet()
                let url=try PrintPainter.pdf([sheet.page],pictures,name:"GiaPha\(style.rawValue)",bleed:false){_ in}
                try contact(url,columns:1,side:1500,name:"GiaPha\(style.rawValue)")
                if style == .scroll {try contact(PrintPainter.tiles(sheet.page,pictures,name:"GiaPhaA4"){_ in},columns:5,side:360,name:"GiaPhaA4")}
            }
            note="Xong"
        } catch {note=error.localizedDescription;print("Keepsake failed",error)}
        try? Data(note.utf8).write(to:URL.documentsDirectory.appendingPathComponent("KeepsakeReady"))
    }
    var body:some View {
        Group {
            switch page {
            case 96:if let files=files {MemoryBook(files:files,sample:true)} else {ProgressView()}
            case 97:if kin.loaded {TreePrint(graph:kin.graph)} else {ProgressView()}
            case 98:AlarmPage(family:kin.graph.people)
            case 100:Editor(item:Self.events()[1])
            case 101:GlassProof()
            default:Text(note)
            }
        }.environmentObject(book)
        .task {
            if book.events.count<5 {book.events=Self.events()}
            if !kin.loaded {kin.preview()}
            if page==96 {files=try? await Self.album()}
            if page==99 {await export()}
        }
    }
}
/// Every shared button on both kinds of paper.
private struct GlassProof:View {
    var body:some View {
        ScrollView {
            VStack(spacing:14) {
                ToolHero("WorldLotus","Nút dùng chung","Kính trên iOS 26, màu phẳng trên máy cũ.")
                ForEach([false,true],id:\.self){off in
                    VStack(spacing:12) {
                        Button("Việc chính của trang",systemImage:"checkmark"){}.buttonStyle(SolidAction())
                        HStack {Button("Phụ một"){}.buttonStyle(SoftAction(wide:true));Button("Xóa"){}.buttonStyle(SoftAction(tone:.red,wide:true))}
                        HStack {Button("Loa",systemImage:"speaker.fill"){}.buttonStyle(RoundAction());Button("Xóa",systemImage:"trash"){}.buttonStyle(RoundAction(tone:.red));Spacer();Chip("Nhãn")}
                    }.disabled(off).tile()
                }
                ForEach(0..<8,id:\.self){i in Image(landscapes[i%3]).resizable().scaledToFill().frame(height:120).clipShape(RoundedRectangle(cornerRadius:20))}
            }.padding()
        }.paper().navigationTitle("Liquid Glass").toolbar {Button("Thêm",systemImage:"plus"){};Button("Tìm",systemImage:"magnifyingglass"){}}
    }
}
#endif
