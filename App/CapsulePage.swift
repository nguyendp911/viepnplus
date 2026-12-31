import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The family time capsule: everybody writes, the file goes round, and every phone opens at the first minute of Tet.
struct CapsulePage:View {
    /// True while the page is in front, so that nothing else calls the family twice.
    @MainActor static var onScreen=false
    @ObservedObject private var store:CapsuleStore
    private let shift:TimeInterval
    private let given:Int?
    private let still:Double?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @AppStorage("motion") private var motion=true
    @AppStorage(CapsuleStore.nameKey) private var myName=""
    @State private var due=false
    @State private var lid=0.0
    @State private var fired:Date?
    @State private var shown=false
    @State private var writing:CapsuleDraft?
    @State private var parcel:CapsuleParcel?
    @State private var packing=false
    @State private var picking=false
    @State private var removing:CapsuleNote?
    @State private var problem=""

    init() {self.init(year:nil)}
    /// The other values are for the box of an earlier year and for the screenshots.
    init(year:Int?,store:CapsuleStore?=nil,shift:TimeInterval=0,still:Double?=nil) {
        given=year
        self.shift=shift
        self.still=still
        let box=store ?? .shared,now=Date().addingTimeInterval(shift)
        _store=ObservedObject(wrappedValue:box)
        // Right from the first frame, so that an opened box never flashes its lock.
        let season=year ?? CapsuleBox.season(now),passed=CapsuleBox.isOpen(season,now),open=passed && box.openedYears.contains(season)
        _due=State(initialValue:passed)
        _shown=State(initialValue:open)
        _lid=State(initialValue:open ? 1:0)
    }
    private func clock()->Date {Date().addingTimeInterval(shift)}
    private var year:Int {given ?? CapsuleBox.season(clock())}
    private var notes:[CapsuleNote] {store.list(year)}

    // MARK: Opening
    /// Waits for midnight while the page is in front.
    private func watch() async {
        let now=clock()
        guard let time=CapsuleBox.opening(year) else{return}
        if time>now {
            due=false;shown=false;lid=0
            // Checked again every hour, in case the clock of the phone is corrected.
            while !Task.isCancelled {
                let left=time.timeIntervalSince(clock())
                if left<=0 {break}
                do {try await Task.sleep(for:.seconds(min(3600,left+0.03)))} catch{return}
            }
            guard !Task.isCancelled else{return}
            due=true
            if !notes.isEmpty {await reveal()}
        } else {
            due=true
            if store.openedYears.contains(year) {lid=1;shown=true}
        }
    }
    private func reveal() async {
        guard fired==nil,!shown else{return}
        fired=Date()
        Feel.welcome()
        if motion && !reduce {
            let steps=CapsuleChest.frames*2
            for i in 1...steps {
                // Not cancelled half way: a box that began to open always ends open.
                try? await Task.sleep(for:.milliseconds(62))
                lid=Double(i)/Double(steps)
            }
        }
        lid=1
        store.open(year)
        withAnimation(.spring(duration:0.9)){shown=true}
    }

    // MARK: Picture on top
    private func tile(_ n:Int,_ unit:String)->some View {
        VStack(spacing:1) {
            Text(String(format:"%02d",n)).font(.system(size:31,weight:.semibold,design:.serif)).monospacedDigit().contentTransition(.numericText(countsDown:true))
            Text(unit).font(.caption2.weight(.semibold)).foregroundStyle(wheat)
        }
        .foregroundStyle(.white).frame(width:66,height:64)
        .background(.black.opacity(0.30),in:RoundedRectangle(cornerRadius:15,style:.continuous))
        .overlay(RoundedRectangle(cornerRadius:15,style:.continuous).strokeBorder(wheat.opacity(0.45),lineWidth:0.8))
    }
    private var countdown:some View {
        TimelineView(.periodic(from:.now,by:1)){tick in
            let left=CapsuleBox.left(year,tick.date.addingTimeInterval(shift))
            let final=left.days==0 && left.hours==0 && left.minutes==0 && left.seconds<=10
            ZStack {
                if final {
                    Text(String(left.seconds)).font(.system(size:88,weight:.bold,design:.serif)).monospacedDigit().foregroundStyle(wheat).contentTransition(.numericText(countsDown:true))
                        .shadow(color:.orange.opacity(0.8),radius:18)
                } else {
                    HStack(spacing:8) {tile(left.days,"ngày");tile(left.hours,"giờ");tile(left.minutes,"phút");tile(left.seconds,"giây")}
                }
            }
            .frame(height:78).animation(motion && !reduce ? .snappy:nil,value:left.seconds)
            .accessibilityElement(children:.ignore).accessibilityLabel("Còn \(left.days) ngày \(left.hours) giờ \(left.minutes) phút")
        }
    }
    private var date:String {
        guard let first=TetBook.first(year) else{return ""}
        return "Mở lúc 0 giờ mùng 1 Tết, \(first.label)"
    }
    private var hero:some View {
        ZStack(alignment:.bottom) {
            // Behind the lid when it is open
            RadialGradient(colors:[Color(red:1,green:0.72,blue:0.30).opacity(0.75*lid),.clear],center:.center,startRadius:0,endRadius:210)
                .frame(height:420).offset(y:-40).blendMode(.plusLighter)
            CapsuleChest(part:lid).frame(width:326,height:326).padding(.bottom,6)
                .accessibilityHidden(false).accessibilityElement().accessibilityLabel(lid==1 ? "Rương đã mở, bên trong là ảnh và thư":"Rương sơn son đang khóa")
            VStack(spacing:9) {
                Text("TẾT "+lunarYearName(year).uppercased()).font(.caption.bold()).tracking(1.6).foregroundStyle(wheat)
                Text(lid>0.5 ? "Chúc mừng năm mới":"Hộp thời gian gia đình").font(titleFace(27)).foregroundStyle(.white).multilineTextAlignment(.center)
                if !due {
                    countdown
                    Text(date).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.9))
                } else if lid==0 && fired==nil {
                    Text(notes.isEmpty ? "Hộp năm nay chưa có lời chúc nào.":"\(notes.count) phần quà đang chờ cả nhà.").font(.subheadline).foregroundStyle(.white.opacity(0.92))
                    if !notes.isEmpty {
                        Button {Task {await reveal()}} label:{
                            Label("Mở hộp",systemImage:"sparkles").font(.headline).foregroundStyle(capsuleInk).padding(.horizontal,30).frame(minHeight:50)
                                .background(LinearGradient(colors:[Color(red:1,green:0.90,blue:0.62),Color(red:0.95,green:0.70,blue:0.28)],startPoint:.top,endPoint:.bottom),in:Capsule())
                                .shadow(color:.orange.opacity(0.55),radius:14,y:4)
                        }.buttonStyle(PressDepth()).padding(.top,6).accessibilityIdentifier("capsule.open")
                    }
                }
            }
            .shadow(color:.black.opacity(0.45),radius:4,y:1)
            .padding(.top,24).padding(.horizontal,16).frame(maxHeight:.infinity,alignment:.top)
        }
        .frame(maxWidth:.infinity).frame(height:496)
        .background {
            GeometryReader {g in
                ZStack(alignment:.bottom) {
                    ForEach(["TetSky0","TetTown0","TetGround0"],id:\.self){name in
                        Image(name).resizable().scaledToFill().frame(width:g.size.width,height:g.size.height,alignment:.bottom)
                    }
                }
                Image("TetPeach").resizable().scaledToFit().frame(width:112).position(x:g.size.width-20,y:18)
                Image("TetPeach").resizable().scaledToFit().frame(width:112).scaleEffect(x:-1).position(x:20,y:18)
            }.accessibilityHidden(true).allowsHitTesting(false)
        }
        .overlay {
            if let still=still {CapsuleFireworks(start:.now,fixed:still)}
            else if let fired=fired {CapsuleFireworks(start:fired)}
        }
        .clipShape(RoundedRectangle(cornerRadius:28,style:.continuous))
        .slab(in:RoundedRectangle(cornerRadius:28,style:.continuous),tone:vermilion,depth:6)
    }

    // MARK: Before midnight
    private func detail(_ n:CapsuleNote)->String {
        [n.words.isEmpty ? "":"Lời chúc",n.photos.isEmpty ? "":"\(n.photos.count) ảnh"].filter{!$0.isEmpty}.joined(separator:" · ")
    }
    private func row(_ n:CapsuleNote)->some View {
        let own=store.isMine(n)
        return HStack(spacing:12) {
            Text(String(n.who.trimmingCharacters(in:.whitespaces).prefix(1)).uppercased()).font(titleFace(20)).foregroundStyle(wheat)
                .frame(width:44,height:44).background(LinearGradient(colors:[Color(red:0.78,green:0.13,blue:0.10),Color(red:0.50,green:0.04,blue:0.06)],startPoint:.top,endPoint:.bottom),in:Circle())
                .overlay(Circle().strokeBorder(wheat.opacity(0.7),lineWidth:1)).accessibilityHidden(true)
            VStack(alignment:.leading,spacing:3) {
                Text(n.who).font(.headline).lineLimit(1)
                Text(detail(n)).font(.subheadline).foregroundStyle(Porcelain.quiet)
            }
            Spacer(minLength:0)
            Menu {
                if own {
                    Button("Sửa",systemImage:"pencil"){writing=CapsuleDraft(note:n,own:n.who==myName)}
                    Button("Rút lại",systemImage:"arrow.uturn.backward",role:.destructive){removing=n}
                } else {
                    Button("Xóa khỏi máy này",systemImage:"trash",role:.destructive){removing=n}
                }
            } label:{
                Image(systemName:own ? "ellipsis":"lock.fill").font(.body.weight(.semibold)).foregroundStyle(jadeText).frame(width:44,height:44).contentShape(Rectangle())
            }.accessibilityLabel((own ? "Sửa hoặc rút lại phần của ":"Phần đang khóa của ")+n.who)
        }
    }
    private var inside:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Đã có trong hộp").font(titleFace(20))
                Spacer()
                if !notes.isEmpty {Chip("\(notes.count) phần",tone:vermilion)}
            }
            if notes.isEmpty {
                Text("Chưa có ai. Bạn viết trước một lời chúc nhé, rồi gửi hộp cho cả nhà cùng bỏ thêm vào.").font(.subheadline).foregroundStyle(Porcelain.quiet)
            } else {
                ForEach(notes){n in
                    row(n)
                    if n.id != notes.last?.id {Divider().padding(.leading,56)}
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading).tile(16)
    }
    private func send() {
        packing=true;problem=""
        let year=year
        Task {
            defer{packing=false}
            do {parcel=CapsuleParcel(url:try await store.pack(year,from:myName))}
            catch {problem=error.localizedDescription}
        }
    }
    private var mineReady:Bool {notes.contains{store.isMine($0)}}
    private var actions:some View {
        VStack(spacing:10) {
            if notes.isEmpty {
                Button("Viết lời chúc của bạn",systemImage:"square.and.pencil"){writing=CapsuleDraft(year:year,who:myName,own:true)}.buttonStyle(SolidAction()).accessibilityIdentifier("capsule.write")
            } else {
                Button {send()} label:{
                    if packing {ProgressView().tint(.white)} else {Label("Gửi hộp cho cả nhà",systemImage:"paperplane.fill")}
                }.buttonStyle(SolidAction()).disabled(packing).accessibilityIdentifier("capsule.send")
                if !mineReady {
                    Button("Viết lời chúc của bạn",systemImage:"square.and.pencil"){writing=CapsuleDraft(year:year,who:myName,own:true)}.buttonStyle(SoftAction(tone:vermilion,wide:true)).accessibilityIdentifier("capsule.write")
                }
            }
            HStack(spacing:9) {
                Button("Thêm hộ người nhà",systemImage:"person.badge.plus"){writing=CapsuleDraft(year:year,who:"",own:false)}.buttonStyle(SoftAction(wide:true))
                Button("Mở tệp nhận được",systemImage:"tray.and.arrow.down"){picking=true}.buttonStyle(SoftAction(wide:true))
            }
        }
    }
    private func step(_ n:Int,_ title:String,_ text:String)->some View {
        HStack(alignment:.top,spacing:11) {
            Text(String(n)).font(.footnote.bold()).foregroundStyle(.white).frame(width:24,height:24).background(vermilion,in:Circle())
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Porcelain.quiet).fixedSize(horizontal:false,vertical:true)
            }
        }.accessibilityElement(children:.combine)
    }
    private var guide:some View {
        VStack(alignment:.leading,spacing:15) {
            Text("Cả nhà cùng góp").font(titleFace(20))
            step(1,"Viết và gửi","Bấm Gửi hộp cho cả nhà rồi chọn nhóm Zalo của gia đình, Tin nhắn hoặc AirDrop.")
            step(2,"Người nhận chạm vào tệp","Chọn mở bằng ViePN Plus. Phần của mọi người tự gộp lại, gửi nhiều lần cũng không bị trùng.")
            step(3,"Ngày 30 gửi lần cuối","Một người đã nhận đủ gửi lại hộp cho nhóm, để máy nào cũng có đủ lời chúc trước giao thừa.")
            GroupHint()
            Text("Ai không dùng iPhone hoặc chưa cài ViePN thì gửi ảnh và lời chúc qua Zalo, bạn bấm Thêm hộ người nhà.").font(.footnote).foregroundStyle(Porcelain.quiet)
        }.frame(maxWidth:.infinity,alignment:.leading).tile(16)
    }

    // MARK: After midnight
    private var cards:some View {
        VStack(spacing:18) {
            ForEach(Array(notes.enumerated()),id:\.element.id){i,n in
                CapsuleCard(note:n,pictures:store.shelf.pictures(n),order:i){removing=n}
            }
        }
    }
    private var history:some View {
        let past=store.years.filter{$0 != year && CapsuleBox.isOpen($0,clock())}
        return VStack(alignment:.leading,spacing:4) {
            if given==nil && !past.isEmpty {
                Text("Hộp các năm trước").font(titleFace(20)).padding(.bottom,6)
                ForEach(past,id:\.self){y in
                    NavigationLink {CapsulePage(year:y,store:store,shift:shift)} label:{
                        HStack {
                            CapsuleChest(part:1).frame(width:52,height:52)
                            Text("Tết "+lunarYearName(y)).font(.headline)
                            Spacer()
                            Text("\(store.list(y).count) phần").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    @ViewBuilder private var messages:some View {
        if let item=store.arrival {
            HStack(alignment:.top,spacing:6) {
                Notice(item.title+". "+item.text,warning:item.warning)
                Button("Đóng",systemImage:"xmark"){store.arrival=nil}.buttonStyle(RoundAction())
            }
        }
        if !problem.isEmpty {Notice(problem,warning:true)}
    }
    var body:some View {
        ScrollView {
            VStack(spacing:18) {
                hero
                messages
                if shown {
                    cards
                    actions
                } else if !due || fired==nil {
                    actions
                    inside
                    guide
                }
                history
                Text(shown ? "Lời chúc đến muộn vẫn bỏ thêm vào hộp được.":"Hộp mở theo giờ Việt Nam trên đồng hồ của máy. Trước đó app chỉ cho xem ai đã góp. Tệp gửi đi không có mật khẩu, chỉ nên gửi cho người nhà.").font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity,alignment:.leading)
            }.padding(16)
        }
        .paper().navigationTitle("Hộp thời gian").navigationBarTitleDisplayMode(.inline)
        .task(id:phase){
            guard phase == .active else{return}
            await store.sweep()
            await watch()
        }
        .onAppear{Self.onScreen=true}
        .onDisappear{Self.onScreen=false;store.arrival=nil}
        .sheet(item:$writing){draft in CapsuleWriter(draft:draft,store:store)}
        .sheet(item:$parcel){p in CapsuleShare(url:p.url).presentationDetents([.medium,.large])}
        .fileImporter(isPresented:$picking,allowedContentTypes:[UTType(filenameExtension:CapsuleShelf.kind) ?? .data,.data]){result in
            switch result {
            case .success(let url):Task {await store.take(url)}
            case .failure(let error):problem=error.localizedDescription
            }
        }
        .confirmationDialog("Bỏ phần này khỏi hộp?",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),titleVisibility:.visible,presenting:removing){n in
            Button(store.isMine(n) ? "Rút lại":"Xóa khỏi máy này",role:.destructive){
                do {try store.remove(n)} catch {problem=error.localizedDescription}
            }
        } message:{n in
            Text(store.isMine(n) ? "Lời chúc và ảnh sẽ mất ở máy này. Máy khác cũng bỏ theo khi nhận hộp bạn gửi lần sau.":"Chỉ xóa ở máy này. Nếu có người gửi lại, phần này sẽ quay lại.")
        }
    }
}

private struct CapsuleParcel:Identifiable {
    let id=UUID()
    let url:URL
}
private struct CapsuleShare:UIViewControllerRepresentable {
    let url:URL
    func makeUIViewController(context:Context)->UIActivityViewController {UIActivityViewController(activityItems:[url],applicationActivities:nil)}
    func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}

/// One opened part: pictures to swipe through, the wish and a way to keep it.
private struct CapsuleCard:View {
    let note:CapsuleNote
    let pictures:[URL]
    let order:Int
    let remove:()->Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var page=0
    @State private var risen=false
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            if !pictures.isEmpty {
                TabView(selection:$page) {
                    ForEach(pictures.indices,id:\.self){i in
                        Color.clear.overlay{CapsulePhoto(url:pictures[i])}.clipped().tag(i).accessibilityLabel("Ảnh \(i+1) của "+note.who).accessibilityAddTraits(.isImage)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode:pictures.count>1 ? .always:.never))
                .aspectRatio(0.96,contentMode:.fit)
                .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
            }
            CapsuleWords(note:note)
            HStack {
                ShareLink(item:CapsuleKeepsake(note:note,pictures:pictures),preview:SharePreview("Lời chúc của "+note.who)){Label("Gửi thành ảnh",systemImage:"square.and.arrow.up")}.buttonStyle(SoftAction(tone:vermilion))
                Spacer()
                Button("Bỏ phần này",systemImage:"trash",action:remove).buttonStyle(RoundAction(tone:.red))
            }
        }.padding(18).modifier(CapsulePaper()).shadow(color:.black.opacity(0.10),radius:9,y:5)
            .opacity(risen ? 1:0).offset(y:risen || reduce ? 0:60)
            .onAppear {
                guard !risen else{return}
                // One after another, as if they were lifted out of the chest.
                withAnimation(reduce ? .linear(duration:0.2):.spring(duration:0.8).delay(0.25*Double(min(order,3)))){risen=true}
            }
    }
}

/// What the writing sheet starts from.
struct CapsuleDraft:Identifiable {
    let id=UUID()
    var note:CapsuleNote
    /// Whether the name is the owner's, to be remembered for next time.
    let own:Bool
    let old:Bool
    init(note:CapsuleNote,own:Bool) {self.note=note;self.own=own;old=true}
    init(year:Int,who:String,own:Bool) {note=CapsuleNote(year:year,who:who);self.own=own;old=false}
}
private struct CapsulePicture:Identifiable {
    let id:String
    let image:UIImage
    /// Nil for a picture that already lies in the box.
    let data:Data?
}
struct CapsuleWriter:View {
    let draft:CapsuleDraft
    let store:CapsuleStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(CapsuleStore.nameKey) private var myName=""
    @State private var who:String
    @State private var words:String
    @State private var pictures=[CapsulePicture]()
    @State private var picks=[PhotosPickerItem]()
    @State private var loading=false
    @State private var saving=false
    @State private var touched=false
    @State private var leaving=false
    @State private var problem=""
    private enum Field {case who,words}
    @FocusState private var typing:Field?
    init(draft:CapsuleDraft,store:CapsuleStore) {
        self.draft=draft
        self.store=store
        _who=State(initialValue:draft.note.who)
        _words=State(initialValue:draft.note.words)
        // Until the old pictures are read, saving would drop them.
        _loading=State(initialValue:!draft.note.photos.isEmpty)
    }
    private var changed:Bool {touched || who != draft.note.who || words != draft.note.words}
    private var ready:Bool {!loading && !saving && !who.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !(words.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && pictures.isEmpty)}
    /// Smaller, and without the place and camera details of the original.
    nonisolated private static func shrink(_ data:Data)->(UIImage,Data)? {
        guard let source=CGImageSourceCreateWithData(data as CFData,nil) else{return nil}
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:1800]
        guard let small=CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else{return nil}
        let image=UIImage(cgImage:small)
        guard let jpg=image.jpegData(compressionQuality:0.8) else{return nil}
        return (image,jpg)
    }
    private func add(_ list:[PhotosPickerItem]) {
        guard !list.isEmpty else{return}
        loading=true;problem=""
        Task {
            var failed=0
            for item in list where pictures.count<CapsuleNote.photoLimit {
                let raw=try? await item.loadTransferable(type:Data.self)
                if let raw=raw,let made=await Task.detached(priority:.userInitiated,operation:{Self.shrink(raw)}).value {
                    pictures.append(CapsulePicture(id:CapsuleNote.photoName(),image:made.0,data:made.1))
                    touched=true
                } else {failed+=1}
            }
            picks=[]
            loading=false
            if failed>0 {problem="\(failed) ảnh chưa đọc được. Nếu ảnh nằm trên iCloud, hãy mở ảnh một lần rồi chọn lại."}
        }
    }
    private func readOld() async {
        guard loading,pictures.isEmpty else{return}
        for name in draft.note.photos {
            let url=store.shelf.url(draft.note.file(name))
            if let image=await Task.detached(operation:{CapsulePhoto.read(url,600)}).value {pictures.append(CapsulePicture(id:name,image:image,data:nil))}
        }
        loading=false
    }
    private func save() {
        typing=nil;saving=true;problem=""
        var note=draft.note
        note.who=who.trimmingCharacters(in:.whitespacesAndNewlines)
        note.words=words.trimmingCharacters(in:.whitespacesAndNewlines)
        note.photos=pictures.map(\.id)
        note.edited=CapsuleNote.after(draft.old ? note.edited:.distantPast,Date())
        let fresh=Dictionary(pictures.compactMap{p in p.data.map{(p.id,$0)}},uniquingKeysWith:{a,_ in a})
        let done=note
        Task {
            defer{saving=false}
            do {
                try await store.put(done,pictures:fresh)
                if draft.own {myName=done.who}
                Feel.done()
                dismiss()
            } catch {problem=error.localizedDescription}
        }
    }
    var body:some View {
        NavigationStack {
            SlabForm {
                ToolHero("WorldLetter",draft.own ? "Lời chúc của bạn":"Thêm hộ người nhà",draft.own ? "Bỏ vào hộp, đến giao thừa cả nhà mới xem được.":"Chép lời chúc và ảnh mà ông bà, cô chú gửi cho bạn.").bareRow()
                Section {
                    TextField(draft.own ? "Cả nhà gọi bạn là gì? Ví dụ: Mẹ, Cậu Út":"Người gửi, ví dụ: Bà nội",text:$who).focused($typing,equals:.who).submitLabel(.next).onSubmit{typing = .words}.font(.headline).accessibilityIdentifier("capsule.who")
                        .onChange(of:who){_,t in if t.count>CapsuleNote.nameLimit {who=String(t.prefix(CapsuleNote.nameLimit))}}
                } header:{PartTitle("Người gửi")}
                Section {
                    TextField("Viết điều bạn muốn cả nhà đọc đầu tiên trong năm mới…",text:$words,axis:.vertical).lineLimit(5...14).font(.system(.body,design:.serif)).lineSpacing(5).focused($typing,equals:.words).accessibilityIdentifier("capsule.words")
                        .onChange(of:words){_,t in if t.count>CapsuleNote.wordLimit {words=String(t.prefix(CapsuleNote.wordLimit))}}
                    HStack {
                        Menu {
                            ForEach(TetStudio.wishes.indices,id:\.self){i in Button(TetStudio.wishes[i].0){words=TetStudio.wishes[i].1}}
                        } label:{Label("Gợi ý",systemImage:"text.quote")}
                        Spacer()
                        Text("\(words.count)/\(CapsuleNote.wordLimit)").font(.caption.monospacedDigit()).foregroundStyle(Porcelain.quiet)
                    }
                } header:{PartTitle("Lời chúc")}
                Section {
                    if !pictures.isEmpty {
                        LazyVGrid(columns:[GridItem(.flexible(),spacing:10),GridItem(.flexible(),spacing:10)],spacing:10) {
                            ForEach(pictures){p in
                                Color.clear.aspectRatio(1,contentMode:.fit).overlay{Image(uiImage:p.image).resizable().scaledToFill()}
                                    .clipShape(RoundedRectangle(cornerRadius:14,style:.continuous))
                                    .overlay(alignment:.topTrailing) {
                                        Button {pictures.removeAll{$0.id==p.id};touched=true} label:{
                                            Image(systemName:"xmark.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white,.black.opacity(0.6)).frame(width:44,height:44).contentShape(Rectangle())
                                        }.buttonStyle(.plain).accessibilityLabel("Bỏ ảnh")
                                    }
                            }
                        }.padding(.vertical,5)
                    }
                    if loading {ProgressView("Đang đọc ảnh")}
                    if pictures.count<CapsuleNote.photoLimit {
                        PhotosPicker(selection:$picks,maxSelectionCount:CapsuleNote.photoLimit-pictures.count,selectionBehavior:.ordered,matching:.images){
                            Label(pictures.isEmpty ? "Chọn ảnh":"Thêm ảnh",systemImage:"photo.on.rectangle.angled")
                        }.disabled(loading)
                    }
                } header:{PartTitle("Ảnh · \(pictures.count)/\(CapsuleNote.photoLimit)")} footer:{Text("Ảnh được thu nhỏ và bỏ thông tin vị trí trước khi vào hộp.")}
                if !problem.isEmpty {Notice(problem,warning:true).bareRow()}
                Section {
                    Button {save()} label:{
                        if saving {ProgressView().tint(.white)} else {Label("Bỏ vào hộp",systemImage:"shippingbox.fill")}
                    }.buttonStyle(SolidAction()).disabled(!ready).bareRow().accessibilityIdentifier("capsule.save")
                }
            }
            .paper().navigationTitle(draft.old ? "Sửa lời chúc":"Viết vào hộp").navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Hủy"){if changed {leaving=true} else {dismiss()}}}
                ToolbarItemGroup(placement:.keyboard){Spacer();Button("Xong"){typing=nil}}
            }
            .confirmationDialog("Bỏ những gì vừa viết?",isPresented:$leaving,titleVisibility:.visible){Button("Bỏ",role:.destructive){dismiss()}}
        }
        .interactiveDismissDisabled(changed || saving)
        .onChange(of:picks){_,list in add(list)}
        .task{await readOld()}
    }
}

/// Banner in the menus, next to the other Tet pages.
struct CapsuleDoor:View {
    var body:some View {
        let year=CapsuleBox.season(Date())
        let open=CapsuleBox.isOpen(year,Date())
        NavigationLink {CapsulePage()} label:{
            TetBanner(scene:2,over:"CẢ NHÀ CÙNG MỞ",title:"Hộp thời gian",note:open ? "Lời chúc đầu năm của gia đình":"Khóa đến giao thừa")
                .overlay(alignment:.trailing){CapsuleChest(part:open ? 1:0).frame(width:128,height:128).padding(.trailing,8).offset(y:open ? 0:-12).allowsHitTesting(false)}
                .clipShape(RoundedRectangle(cornerRadius:21,style:.continuous))
        }.buttonStyle(PressDepth()).accessibilityIdentifier("tet.capsule")
    }
}

#if targetEnvironment(simulator)
/// Pages 130 to 138 of the screenshot run. The samples live in the temporary folder.
struct CapsuleProof:View {
    let page:Int
    static let pages=130..<139
    @State private var store:CapsuleStore?
    @State private var shift=0.0
    @State private var note="Đang chạy"
    private static func sample(_ full:Bool)->CapsuleStore {
        let shelf=CapsuleShelf(folder:FileManager.default.temporaryDirectory.appendingPathComponent("hop-"+UUID().uuidString))
        let year=CapsuleBox.season(Date())
        func picture(_ name:String)->Data {UIImage(named:name)!.preparingThumbnail(of:CGSize(width:1200,height:900))!.jpegData(compressionQuality:0.8)!}
        let rows:[(String,String,[String])]=[
            ("Bà nội","Bà chúc các con các cháu mạnh khỏe, chăm ngoan. Tết này bà gói bánh chưng đợi cả nhà về đông đủ.",["HoiAn","Rice"]),
            ("Mẹ","Một năm nữa trôi qua, mẹ vui nhất là tối nào nhà mình cũng ăn cơm cùng nhau.",["TrangAn"]),
            ("Bé Na","Con chúc ông bà sống lâu trăm tuổi, con chúc Bắp không cắn dép nữa ạ!",[]),
            ("Cậu Út","",["TetNight","HoiAn","Rice"])]
        for (i,r) in (full ? rows:[]).enumerated() {
            let names=r.2.map{_ in CapsuleNote.photoName()}
            let n=CapsuleNote(year:year,who:r.0,words:r.1,photos:names,edited:Date(timeIntervalSince1970:Double(1000+i)))
            try! shelf.write(n,adding:Dictionary(uniqueKeysWithValues:zip(names,r.2.map(picture))))
        }
        return CapsuleStore(shelf,keeps:false)
    }
    /// Sends a box from one folder to another through the Inbox, as Zalo does, and paints the shared pictures.
    private func check() async {
        let busy=URL.documentsDirectory.appendingPathComponent("ProofBusy")
        try? Data("1".utf8).write(to:busy)
        defer{try? FileManager.default.removeItem(at:busy)}
        do {
            let sender=Self.sample(true),year=CapsuleBox.season(Date()),shared=CapsuleStore.shared
            let file=try await sender.pack(year,from:"Bà nội")
            let inbox=URL.documentsDirectory.appendingPathComponent("Inbox")
            try FileManager.default.createDirectory(at:inbox,withIntermediateDirectories:true)
            let landed=inbox.appendingPathComponent(file.lastPathComponent)
            try? FileManager.default.removeItem(at:landed)
            try FileManager.default.copyItem(at:file,to:landed)
            await shared.sweep()
            let ids=Set(sender.notes.map(\.id))
            guard ids.isSubset(of:Set(shared.notes.map(\.id))),!FileManager.default.fileExists(atPath:landed.path),shared.arrival?.warning==false else{throw BackupPack.Problem("Hộp nhận không đủ. "+(shared.arrival?.text ?? ""))}
            guard UTType(filenameExtension:CapsuleShelf.kind)?.identifier=="vn.nguyendp911.viepnplus.hop" else{throw BackupPack.Problem("iOS chưa biết loại tệp")}
            for (i,n) in sender.list(year).enumerated() where i != 1 {
                try CapsuleKeepsake(note:n,pictures:sender.shelf.pictures(n)).jpeg().write(to:URL.documentsDirectory.appendingPathComponent("Proof-Hop-\(i).jpg"))
            }
            for n in shared.notes where ids.contains(n.id) {try shared.remove(n)}
            shared.arrival=nil
            note="Hộp qua Inbox đủ \(ids.count) phần, loại tệp và ảnh gửi đi đều đúng"
        } catch {note="Lỗi: "+error.localizedDescription}
        try? Data(note.utf8).write(to:URL.documentsDirectory.appendingPathComponent("TetFilm.txt"))
    }
    var body:some View {
        Group {
            if let store=store {
                switch page {
                case 130,131:CapsulePage(year:nil,store:store)
                case 132:CapsulePage(year:CapsuleBox.season(Date()),store:store,shift:shift)
                case 133:CapsulePage(year:CapsuleBox.season(Date()),store:store,shift:shift,still:3.4)
                case 134:CapsuleWriter(draft:CapsuleDraft(note:store.notes[0],own:true),store:store)
                case 135:ScrollView {VStack(spacing:16){TetDoor()}.padding()}.paper().navigationTitle("Tết")
                case 137:CapsulePage(year:nil,store:store).defaultScrollAnchor(.bottom)
                case 138:CapsulePage(year:CapsuleBox.season(Date()),store:store,shift:shift).defaultScrollAnchor(.bottom)
                default:Text(note).font(titleFace(22)).multilineTextAlignment(.center).padding()
                }
            } else {ProgressView()}
        }
        .task {
            guard store==nil else{return}
            let made=Self.sample(page != 131),year=CapsuleBox.season(Date()),left=CapsuleBox.opening(year)!.timeIntervalSinceNow
            // 132 passes midnight eight seconds after it appears and must open by itself; 133 is a box opened before.
            if page==132 {shift=left-8}
            if page==133 || page==138 {shift=left+3600;made.open(year)}
            store=made
            if page==136 {await check()}
        }
    }
}
#endif
