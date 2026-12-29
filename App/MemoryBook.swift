import SwiftUI

/// What the reader chose for one year, kept so the book can be finished later.
struct BookDraft:Codable,Equatable {
    var title=""
    var owner=""
    var preface=""
    var size=0
    var notes=true
    var letters=true
    var loved=false
    var skipped=Set<String>()
    static let key="book.drafts.v1"
    static func all()->[String:BookDraft] {(UserDefaults.standard.data(forKey:key)).flatMap{try? JSONDecoder().decode([String:BookDraft].self,from:$0)} ?? [:]}
    static func load(_ year:Int)->BookDraft {
        let list=all()
        if let mine=list[String(year)] {return mine}
        // A new year starts with the same family name and format as the last book.
        var fresh=BookDraft()
        if let last=list.max(by:{$0.key<$1.key})?.value {fresh.owner=last.owner;fresh.size=last.size}
        return fresh
    }
    func save(_ year:Int) {
        var list=Self.all();list[String(year)]=self
        if let data=try? JSONEncoder().encode(list) {UserDefaults.standard.set(data,forKey:Self.key)}
    }
}

/// Everything in the app that can go into a book.
struct BookShelf {
    var photos=[BookPhoto]()
    var covers=[PictureKey:Data]()
    var notes=[BookNote]()
    var letters=[BookLetter]()
    var root=BackupStore.album
    var years:[Int] {
        let found=Set((photos.map(\.day)+letters.map(\.day)+notes.map(\.day)).map{Day($0).y})
        return found.union([Day.today.y]).sorted(by:>)
    }
    /// January readers still want the year that has just ended.
    var start:Int {
        let now=Day.today
        if now.m<=2,photos.filter({Day($0.day).y==now.y}).count<12,years.contains(now.y-1) {return now.y-1}
        if photos.contains(where:{Day($0.day).y==now.y}) {return now.y}
        return photos.map{Day($0.day).y}.max() ?? now.y
    }
    var pictures:PrintPictures {
        let covers=covers,root=root
        return PrintPictures{key in
            switch key {
            case .album(let id):return try? Data(contentsOf:root.appendingPathComponent(id.uuidString+".jpg"),options:.mappedIfSafe)
            case .letter(let id):return try? Data(contentsOf:SealedNote.folder.appendingPathComponent(id.uuidString+".jpg"),options:.mappedIfSafe)
            default:return covers[key]
            }
        }
    }
    static func load(_ files:AlbumFiles,events:[Reminder]) async->BookShelf {
        var shelf=BookShelf()
        let list=((try? await files.list().0) ?? []).sorted{$0.day==$1.day ? $0.stamp<$1.stamp:$0.day<$1.day}
        let root=files.root
        return await Task.detached(priority:.userInitiated){
            shelf.root=root
            shelf.photos=list.compactMap{p in
                guard let data=try? Data(contentsOf:root.appendingPathComponent(p.id.uuidString+".jpg"),options:.mappedIfSafe) else{return nil}
                return BookPhoto(key:.album(p.id),day:p.day,caption:p.caption,aspect:PrintPictures.aspect(data),favorite:p.favorite,movie:p.isMovie)
            }
            shelf.add(events,until:Day.today.id)
            for item in SealedNote.opened() {
                var letter=BookLetter(who:item.who,body:item.body,day:Day(item.release).safe.id)
                if item.attachment=="jpg",let url=item.media,let data=try? Data(contentsOf:url,options:.mappedIfSafe) {letter.picture = .letter(item.id);letter.aspect=PrintPictures.aspect(data)}
                shelf.letters.append(letter)
            }
            return shelf
        }.value
    }
    /// Calendar entries worth keeping: family days, milestones and anything with a note or a photo. Chores, shifts and money stay out.
    private mutating func add(_ events:[Reminder],until today:Int) {
        for e in events where e.money==nil && e.shiftBatch==nil && e.badge != 7 && ![1,2,3].contains(e.mode) {
            let story=e.note.trimmingCharacters(in:.whitespacesAndNewlines)
            if let photo=e.photo,e.start<=today {
                covers[.event(e.id)]=photo
                photos.append(BookPhoto(key:.event(e.id),day:e.start,caption:e.title,aspect:PrintPictures.aspect(photo)))
            }
            guard !story.isEmpty || e.badge<=2 || e.countdown==true else{continue}
            var day=e.start
            while day<=today {
                // The note belongs to the day it was written for; later years only repeat the title.
                notes.append(BookNote(day:day,title:e.title,body:day==e.start ? story:""))
                guard e.mode != 0,let next=e.next(day+1) else{break}
                day=next
            }
        }
        photos.sort{$0.day<$1.day}
    }
}

struct MemoryBook:View {
    @EnvironmentObject private var book:Book
    var files=AlbumFiles()
    var sample=false
    @State private var shelf:BookShelf?
    @State private var year=Day.today.y
    @State private var draft=BookDraft()
    @State private var pages=[PrintPage]()
    @State private var pictures=PrintPictures{_ in nil}
    @State private var stamp=0
    @State private var place:Int?
    @State private var bleed=false
    @State private var share:Double?
    @State private var job:Task<Void,Never>?
    @State private var file:PrintFile?
    @State private var viewing:PrintFile?
    @State private var status=""

    private var candidates:[BookPhoto] {(shelf?.photos ?? []).filter{Day($0.day).y==year && (!draft.loved || $0.favorite)}}
    private var chosen:[BookPhoto] {candidates.filter{!draft.skipped.contains(Self.name($0.key))}}
    private var notes:[BookNote] {(shelf?.notes ?? []).filter{Day($0.day).y==year}}
    private var letters:[BookLetter] {(shelf?.letters ?? []).filter{Day($0.day).y==year}}
    static func name(_ key:PictureKey)->String {
        switch key {case .album(let id),.event(let id),.letter(let id),.kin(let id):return id.uuidString}
    }
    private struct Recipe:Equatable {let year:Int;let draft:BookDraft;let ready:Bool}

    private func lay() async {
        guard let shelf=shelf else{return}
        // Wait for a pause in typing.
        try? await Task.sleep(for:.milliseconds(pages.isEmpty ? 0:350))
        guard !Task.isCancelled else{return}
        if !sample {draft.save(year)}
        let options=BookOptions(title:draft.title,owner:draft.owner,preface:draft.preface,size:BookSize(rawValue:draft.size) ?? .square)
        let year=year,photos=chosen,notes=draft.notes ? notes:[],letters=draft.letters ? letters:[]
        let result=await Task.detached(priority:.userInitiated){MemoryBookPlan(year:year,options:options,photos:photos,notes:notes,letters:letters,measure:PrintPainter.measure).pages()}.value
        guard !Task.isCancelled else{return}
        pictures=shelf.pictures;pages=result;stamp+=1;file=nil
        if let p=place,p>=result.count {place=result.count-1}
    }
    private func export() {
        let pages=pages,pictures=pictures,bleed=bleed,name=draft.title.isEmpty ? MemoryBookPlan.defaultTitle(year):draft.title
        share=0;status=""
        job=Task {
            defer{share=nil;job=nil}
            let work=Task.detached(priority:.userInitiated){try PrintPainter.pdf(pages,pictures,name:name,bleed:bleed){n in Task{@MainActor in if share != nil {share=n}}}}
            do {
                let url=try await withTaskCancellationHandler{try await work.value} onCancel:{work.cancel()}
                file=PrintFile(url:url)
            } catch is CancellationError {status="Đã hủy."}
            catch {status="Không tạo được sách. "+error.localizedDescription}
        }
    }
    private var hero:some View {
        ToolHero("Journal","Sách kỷ niệm",shelf==nil ? "Đang gom ảnh, ghi chú và thư…":"Một năm của nhà mình thành cuốn sách để in."){
            HStack(spacing:9) {
                FigureTile(value:String(chosen.count),caption:"Ảnh",icon:"photo.fill")
                FigureTile(value:String(draft.notes ? notes.count:0),caption:"Ngày nhớ",icon:"star.fill")
                FigureTile(value:String(pages.count),caption:"Trang",icon:"book.fill")
            }
        }
    }
    private var reader:some View {
        VStack(spacing:10) {
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:14) {
                    ForEach(pages.indices,id:\.self){i in
                        PrintSheetView(page:pages[i],pictures:pictures,stamp:stamp)
                            .clipShape(RoundedRectangle(cornerRadius:4))
                            .shadow(color:.black.opacity(0.22),radius:7,y:4)
                            .containerRelativeFrame(.horizontal){w,_ in draft.size==0 ? min(w*0.8,320):min(w*0.62,240)}
                            .accessibilityLabel(i==0 ? "Bìa trước":i==pages.count-1 ? "Bìa sau":"Trang \(i)")
                    }
                }.scrollTargetLayout().padding(.vertical,10)
            }.contentMargins(.horizontal,16,for:.scrollContent).scrollTargetBehavior(.viewAligned).scrollPosition(id:$place)
            .frame(height:(draft.size==0 ? 320:340)+24)
            let n=place ?? 0
            Text(n==0 ? "Bìa trước":n>=pages.count-1 ? "Bìa sau":"Trang \(n) / \(max(0,pages.count-2))").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).monospacedDigit()
        }.padding(.horizontal,-16)
    }
    private var words:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Bìa và lời tựa").font(titleFace(20))
            TextField(MemoryBookPlan.defaultTitle(year),text:$draft.title,axis:.vertical).font(titleFace(19)).lineLimit(1...2)
                .onChange(of:draft.title){_,s in if s.count>60 {draft.title=String(s.prefix(60))}}
            Divider()
            TextField("Tên gia đình, ví dụ Nhà An và Lan",text:$draft.owner)
                .onChange(of:draft.owner){_,s in if s.count>50 {draft.owner=String(s.prefix(50))}}
            Divider()
            TextField(MemoryBookPlan.defaultPreface(year),text:$draft.preface,axis:.vertical).lineLimit(3...9)
                .onChange(of:draft.preface){_,s in if s.count>900 {draft.preface=String(s.prefix(900))}}
        }.tile()
    }
    private var format:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Khổ sách").font(titleFace(20))
            HStack(spacing:9) {
                ForEach(BookSize.allCases,id:\.self){s in
                    PrintChoice(title:s.title,note:s.note,on:draft.size==s.rawValue,action:{draft.size=s.rawValue;place=0}) {
                        let k:CGFloat=s == .a5 ? 36:s == .a4 ? 48:40
                        RoundedRectangle(cornerRadius:3).fill(LinearGradient(colors:[pine.opacity(0.85),pine],startPoint:.top,endPoint:.bottom))
                            .frame(width:k*s.points.width/s.points.height,height:k)
                            .overlay(RoundedRectangle(cornerRadius:1).stroke(wheat.opacity(0.8),lineWidth:0.8).padding(3))
                    }
                }
            }
            Toggle(isOn:$bleed){VStack(alignment:.leading,spacing:2){Text("Thêm 3 mm để tiệm in xén");Text("Bật khi đặt in ở tiệm. In tại nhà thì tắt.").font(.caption).foregroundStyle(.secondary)}}
                .onChange(of:bleed){_,_ in file=nil}
        }.tile()
    }
    private var content:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Trong sách có gì").font(titleFace(20))
            NavigationLink {BookPhotoPicker(photos:candidates,pictures:pictures,skipped:$draft.skipped)} label:{
                HStack {
                    Text("Chọn ảnh").foregroundStyle(.primary)
                    Spacer()
                    Text("\(chosen.count) / \(candidates.count)").foregroundStyle(.secondary).monospacedDigit()
                    Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                }.frame(minHeight:36).contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(candidates.isEmpty)
            Toggle("Chỉ ảnh đã thả tim",isOn:$draft.loved)
            Toggle(isOn:$draft.notes){VStack(alignment:.leading,spacing:2){Text("Ngày đáng nhớ");Text("Giỗ, sinh nhật, kỷ niệm và lịch có ghi chú").font(.caption).foregroundStyle(.secondary)}}
            Toggle(isOn:$draft.letters){VStack(alignment:.leading,spacing:2){Text("Thư đã đến ngày mở");Text(letters.isEmpty ? "Năm này chưa có lá nào":"\(letters.count) lá. Thư còn niêm phong không vào sách.").font(.caption).foregroundStyle(.secondary)}}
        }.tile()
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                hero
                if let shelf=shelf {
                    HStack {
                        Text("Sách của năm").font(titleFace(20))
                        Spacer()
                        Picker("Năm",selection:$year){ForEach(shelf.years,id:\.self){Text(String($0)+" · "+lunarYearName($0)).tag($0)}}.tint(jadeText)
                    }
                    if chosen.isEmpty && notes.isEmpty && letters.isEmpty {
                        VStack(spacing:12) {
                            EmptyHint(art:"Frame",title:"Năm \(String(year)) chưa có gì để in",note:"Thêm ảnh vào Album Timeline, hoặc chọn năm khác ở trên.")
                            NavigationLink("Thêm ảnh"){AlbumTimeline()}.buttonStyle(SolidAction())
                        }.tile()
                    } else {
                        if pages.isEmpty {ProgressView().frame(maxWidth:.infinity,minHeight:300)} else {reader}
                        if let n=share {PrintProgress(title:"Đang dàn sách",share:n){job?.cancel()}}
                        else if let file=file {PrintResult(file:file,detail:"\(pages.count) trang"){viewing=file}}
                        else {Button("Tạo sách PDF",systemImage:"book.closed.fill"){export()}.buttonStyle(SolidAction()).disabled(pages.isEmpty).accessibilityIdentifier("book.export")}
                        if !status.isEmpty {Notice(status,warning:status != "Đã hủy.")}
                    }
                    words.disabled(share != nil);format.disabled(share != nil);content.disabled(share != nil)
                    Text("Số trang luôn chia hết cho 4 để đóng gáy. Trang thừa được để dòng kẻ cho bạn viết tay. Ảnh in ở độ phân giải đã lưu trong album.").font(.footnote).foregroundStyle(.secondary)
                } else {ProgressView().frame(maxWidth:.infinity,minHeight:240)}
            }.padding(16)
        }.paper().navigationTitle("Sách kỷ niệm").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
        .task {
            guard shelf==nil else{return}
            let found=await BookShelf.load(files,events:book.events)
            year=found.start
            if !sample {draft=BookDraft.load(year)} else {draft.owner="Nhà An và Lan"}
            shelf=found
        }
        .onChange(of:year){old,new in
            guard shelf != nil,!sample else{return}
            draft.save(old);draft=BookDraft.load(new);place=0
        }
        .task(id:Recipe(year:year,draft:draft,ready:shelf != nil)){await lay()}
        .onDisappear{if viewing==nil {job?.cancel()}}
        .sheet(item:$viewing){PrintViewer(file:$0)}
    }
}

private struct BookPhotoPicker:View {
    let photos:[BookPhoto]
    let pictures:PrintPictures
    @Binding var skipped:Set<String>
    private struct Thumb:View {
        let photo:BookPhoto
        let pictures:PrintPictures
        @State private var image:UIImage?
        var body:some View {
            Color.gray.opacity(0.15).aspectRatio(1,contentMode:.fit)
                .overlay{if let image=image {Image(uiImage:image).resizable().scaledToFill().allowsHitTesting(false)}}
                .clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
                .task(id:photo.key){
                    let key=photo.key,pictures=pictures
                    image=await Task.detached{pictures.preview(key,480)}.value
                }
        }
    }
    var body:some View {
        ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:3),spacing:7) {
                ForEach(photos){p in
                    let name=MemoryBook.name(p.key),off=skipped.contains(name)
                    Button {if !skipped.insert(name).inserted {skipped.remove(name)}} label:{
                        Thumb(photo:p,pictures:pictures).opacity(off ? 0.4:1)
                            .overlay(alignment:.topTrailing){
                                Image(systemName:off ? "circle":"checkmark.circle.fill").font(.title3).symbolRenderingMode(.palette)
                                    .foregroundStyle(.white,off ? Color.clear:vermilion).shadow(radius:2).padding(6)
                            }
                            .overlay(alignment:.bottomLeading){Text(shortDate(Day(p.day))).font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal,7).padding(.vertical,4).background(.black.opacity(0.45),in:Capsule()).padding(6)}
                    }.buttonStyle(.plain).accessibilityLabel("Ảnh "+Day(p.day).label).accessibilityAddTraits(off ? []:.isSelected)
                }
            }.padding(14)
        }.paper().navigationTitle("Chọn ảnh").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu {
                Button("Chọn hết"){skipped.subtract(photos.map{MemoryBook.name($0.key)})}
                Button("Bỏ hết"){skipped.formUnion(photos.map{MemoryBook.name($0.key)})}
            } label:{Image(systemName:"checklist")}.accessibilityLabel("Chọn nhanh")
        }
    }
}
