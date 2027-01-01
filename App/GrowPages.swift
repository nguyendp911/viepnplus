import Charts
import PhotosUI
import SwiftUI

// MARK: Papers that run out

/// Opens only for the owner of the phone, and closes again as soon as the app leaves the screen.
struct PaperCabinet:View {
    @EnvironmentObject private var book:Book
    @Environment(\.scenePhase) private var phase
    @StateObject private var store:ShelfStore<PaperBook>
    @State private var open:Bool
    @State private var asking=false
    @State private var note=""
    @State private var editing:HomePaper?
    private let sample:Bool
    init(sample:PaperBook?=nil) {
        _store=StateObject(wrappedValue:ShelfStore(sample))
        _open=State(initialValue:sample != nil)
        self.sample=sample != nil
    }
    private func unlock() async {
        guard !open,!asking else{return}
        asking=true;note=""
        defer{asking=false}
        do {open=try await OwnerCheck.identify();if open {store.load()}}
        catch {note="Chưa mở được tủ. Máy cần đặt mật mã hoặc Face ID."}
    }
    private static func tone(_ state:Int)->Color {[Porcelain.red,Porcelain.amber,Porcelain.live,Porcelain.quiet][state]}
    private func card(_ p:HomePaper)->some View {
        let today=Day.today.id,state=p.state(today),kind=HomePaper.kinds[p.kind]
        return Button {editing=p} label:{
            HStack(spacing:13) {
                Image(systemName:kind.icon).font(.title3.weight(.semibold)).foregroundStyle(.white).frame(width:48,height:48).keyFace(true,radius:15,tone:jade)
                VStack(alignment:.leading,spacing:3) {
                    HStack(alignment:.firstTextBaseline,spacing:8) {
                        Text(kind.name).font(.headline).foregroundStyle(.primary)
                        Spacer(minLength:0)
                        Chip(p.left(today),tone:Self.tone(state)).fixedSize()
                    }
                    if !p.owner.isEmpty {Text(p.owner).font(.subheadline).foregroundStyle(Porcelain.quiet)}
                    Text(p.expires.map{"Hết hạn "+Day($0).label} ?? "Không ghi hạn").font(.subheadline).foregroundStyle(Porcelain.quiet)
                }.multilineTextAlignment(.leading)
            }.tile(15)
        }.buttonStyle(PressDepth()).accessibilityIdentifier("paper.row")
    }
    private func group(_ title:String,_ list:[HomePaper])->some View {
        VStack(alignment:.leading,spacing:12) {
            Text(title).font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            ForEach(list){card($0)}
        }
    }
    private var locked:some View {
        VStack(spacing:16) {
            PrintMark("Archive",130)
            Text("Tủ đang khóa").font(titleFace(25))
            Text("Giấy tờ chỉ mở bằng Face ID hoặc mật mã của máy.").foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)
            if !note.isEmpty {Notice(note,warning:true)}
            Button("Mở tủ",systemImage:"faceid"){Task{await unlock()}}.buttonStyle(SolidAction()).disabled(asking)
        }.padding(26).frame(maxWidth:.infinity).tile(8).pageEdge()
    }
    private var shelves:some View {
        let today=Day.today.id,list=store.value.sorted
        let urgent=list.filter{$0.state(today)<2},rest=list.filter{$0.state(today)>=2}
        return VStack(alignment:.leading,spacing:20) {
            ToolHero("Archive","Tủ giấy tờ","Nhắc trước khi hộ chiếu, đăng kiểm, bảo hiểm hết hạn.") {
                HStack(spacing:9) {
                    FigureTile(value:String(list.count),caption:"Giấy tờ",icon:"doc.fill")
                    FigureTile(value:String(urgent.count),caption:"Cần lo ngay",icon:"exclamationmark.circle.fill")
                }
            }
            if !store.problem.isEmpty {Notice(store.problem,warning:true)}
            if !book.error.isEmpty {Notice(book.error,warning:true)}
            Button("Thêm giấy tờ",systemImage:"plus"){editing=HomePaper(lead:HomePaper.kinds[0].lead)}.buttonStyle(SolidAction()).disabled(!store.readable).accessibilityIdentifier("paper.new")
            if list.isEmpty {EmptyHint(art:"Contract",title:"Tủ còn trống",note:"Bắt đầu với tờ sắp hết hạn nhất, thường là đăng kiểm hoặc bảo hiểm xe.").tile()}
            if !urgent.isEmpty {group("Cần lo ngay",urgent)}
            if !rest.isEmpty {group(urgent.isEmpty ? "Trong tủ":"Còn hạn",rest)}
            Text("Ảnh giấy tờ nằm trong vùng lưu riêng của máy và trong bản sao lưu bạn tự tạo. Hãy giữ bản sao lưu ở nơi an toàn.").font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity).multilineTextAlignment(.center)
        }.pageEdge()
    }
    var body:some View {
        ScrollView {if open {shelves} else {locked}}.paper().pageTitle("Tủ giấy tờ")
            .task {await unlock()}
            .onChange(of:phase){_,now in if now == .background && !sample {editing=nil;open=false}}
            .sheet(item:$editing){p in PaperEditor(store:store,paper:p).environmentObject(book)}
    }
}
struct PaperEditor:View {
    @ObservedObject var store:ShelfStore<PaperBook>
    @EnvironmentObject private var book:Book
    @Environment(\.dismiss) private var dismiss
    private let old:[UUID]
    private let known:Bool
    @State private var paper:HomePaper
    @State private var ends:Bool
    @State private var deleting=false
    init(store:ShelfStore<PaperBook>,paper:HomePaper) {
        self.store=store;old=paper.photos
        known=store.value.papers.contains{$0.id==paper.id}
        _paper=State(initialValue:paper)
        _ends=State(initialValue:!store.value.papers.contains{$0.id==paper.id} || paper.expires != nil)
    }
    private var leads:[Int] {Array(Set([7,14,30,60,90,180,210]+[paper.lead])).sorted()}
    private static func words(_ n:Int)->String {n<30 ? "\(n) ngày":n%30==0 ? "\(n/30) tháng":"\(n) ngày"}
    /// The line in the plan follows the paper.
    private func plan(_ id:UUID) {
        let next=store.value.written(id,into:book.events,today:Day.today.id)
        if next != book.events {book.save(next)}
    }
    private func save() {
        var p=paper
        p.owner=String(p.owner.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80));p.note=String(p.note.prefix(2000))
        p.expires=ends ? (p.expires ?? Day.today.id+365):nil
        let ok=store.edit{b in if let i=b.papers.firstIndex(where:{$0.id==p.id}) {b.papers[i]=p} else {b.papers.append(p)}}
        guard ok else{return}
        HomeFiles.remove(old.filter{!p.photos.contains($0)})
        plan(p.id);Feel.done();dismiss()
    }
    private func leave() {HomeFiles.remove(paper.photos.filter{!old.contains($0)});dismiss()}
    var body:some View {
        let kind=HomePaper.kinds[paper.kind]
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Loại giấy tờ",note:kind.advice) {
                        FlowRow(gap:8) {
                            ForEach(HomePaper.kinds.indices,id:\.self){i in
                                Button {
                                    if paper.lead==HomePaper.kinds[paper.kind].lead {paper.lead=HomePaper.kinds[i].lead}
                                    paper.kind=i;Feel.tick()
                                } label:{
                                    Label(HomePaper.kinds[i].name,systemImage:HomePaper.kinds[i].icon).font(.subheadline.weight(.semibold)).foregroundStyle(paper.kind==i ? Color.white:Color.primary)
                                        .padding(.horizontal,12).frame(minHeight:38).keyFace(paper.kind==i,radius:19)
                                }.buttonStyle(PressDepth()).accessibilityAddTraits(paper.kind==i ? .isSelected:[])
                            }
                        }
                        TextField("Của ai, hoặc biển số xe",text:$paper.owner).accessibilityIdentifier("paper.owner")
                    }
                    SlabSection("Thời hạn") {
                        Toggle("Có ngày hết hạn",isOn:$ends)
                        if ends {
                            DatePicker("Hết hạn",selection:Binding(get:{Day(paper.expires ?? Day.today.id+365).date},set:{paper.expires=Day($0).id}),displayedComponents:.date)
                            Toggle("Nhắc trong Kế hoạch",isOn:$paper.remind)
                            if paper.remind {
                                HStack {
                                    Text("Nhắc trước")
                                    Spacer()
                                    Picker("Nhắc trước",selection:$paper.lead){ForEach(leads,id:\.self){Text(Self.words($0)).tag($0)}}.labelsHidden()
                                }
                            }
                        }
                    }
                    SlabSection("Ảnh chụp",note:"Chỉ nên chụp khi thật cần. Ảnh được khóa cùng với tủ.") {HomePictures(ids:$paper.photos,limit:HomePaper.photoLimit,title:"giấy tờ")}
                    SlabSection("Ghi chú") {TextField("Nơi cất bản gốc, nơi gia hạn",text:$paper.note,axis:.vertical).lineLimit(2...6)}
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    Button("Lưu",action:save).buttonStyle(SolidAction()).accessibilityIdentifier("paper.save")
                    if known {Button("Xóa giấy tờ này",systemImage:"trash",role:.destructive){deleting=true}.buttonStyle(SoftAction(tone:.red,wide:true))}
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(known ? kind.name:"Giấy tờ mới")
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy",action:leave)}}
            .confirmationDialog("Xóa giấy tờ này cùng ảnh và lời nhắc?",isPresented:$deleting,titleVisibility:.visible) {
                Button("Xóa",role:.destructive) {
                    guard store.edit({$0.papers.removeAll{$0.id==paper.id}}) else{return}
                    HomeFiles.remove(Array(Set(old+paper.photos)));plan(paper.id);dismiss()
                }
            }
        }.interactiveDismissDisabled()
    }
}

// MARK: A child grows

struct ChildrenPage:View {
    @StateObject private var store:ShelfStore<ChildBook>
    @State private var editing:HomeChild?
    init(sample:ChildBook?=nil) {_store=StateObject(wrappedValue:ShelfStore(sample))}
    private func card(_ c:HomeChild)->some View {
        NavigationLink {ChildPage(store:store,id:c.id)} label:{
            HStack(spacing:14) {
                if let p=c.photos.max(by:{$0.day<$1.day}) {HomePicture(id:p.id,pixels:260).frame(width:74,height:74).clipShape(Circle()).slab(in:Circle(),depth:3.5,soft:false)}
                else {PrintMark(c.girl ? "Folk6":"Folk7",78)}
                VStack(alignment:.leading,spacing:4) {
                    Text(c.name).font(titleFace(22)).foregroundStyle(.primary)
                    Text(c.age(Day.today.id)).font(.subheadline).foregroundStyle(Porcelain.quiet)
                    HStack(spacing:6) {
                        if let h=c.latest(\.height) {Chip(ChildPage.number(h.value)+" cm")}
                        if let w=c.latest(\.weight) {Chip(ChildPage.number(w.value)+" kg")}
                    }
                }
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.footnote.bold()).foregroundStyle(Porcelain.quiet)
            }.tile(16)
        }.buttonStyle(PressDepth()).accessibilityIdentifier("child.open")
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                ToolHero("Folk8","Con lớn khôn","Chiều cao, cân nặng, những lần đầu tiên và mỗi tháng một tấm ảnh.")
                if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                ForEach(store.value.children){card($0)}
                if store.value.children.isEmpty {EmptyHint(art:"Kite",title:"Bé nhà mình tên gì?",note:"Thêm bé cùng ngày sinh để bắt đầu cuốn sổ lớn khôn.").tile()}
                Button("Thêm bé",systemImage:"plus"){editing=HomeChild(birthday:Day.today.id)}.buttonStyle(SolidAction()).disabled(!store.readable).accessibilityIdentifier("child.new")
            }.pageEdge()
        }.paper().pageTitle("Con lớn khôn")
        .sheet(item:$editing){ChildEditor(store:store,child:$0)}
    }
}
private struct ChildEditor:View {
    @ObservedObject var store:ShelfStore<ChildBook>
    @State var child:HomeChild
    @StateObject private var kin=KinStore()
    @State private var choosing=false
    @Environment(\.dismiss) private var dismiss
    private var young:[Kin] {
        let now=Day.today.y
        return kin.graph.people.filter{k in
            guard k.memorial==nil,!k.name.isEmpty,let day=k.birthday else{return false}
            return now-Day(day).y<=18
        }
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Bé nhà mình") {
                        TextField("Tên bé",text:$child.name).accessibilityIdentifier("child.name")
                        if !young.isEmpty {Button("Chọn từ gia phả",systemImage:"person.3.fill"){choosing=true}.buttonStyle(SoftAction(wide:true))}
                        SlabPicker("Bé trai hay bé gái",$child.girl,[(false,"Bé trai"),(true,"Bé gái")])
                        DatePicker("Ngày sinh",selection:Binding(get:{Day(child.birthday).date},set:{child.birthday=Day($0).id}),in:...Date(),displayedComponents:.date)
                        Text("Âm lịch \(Day(child.birthday).lunar), tuổi \(lunarYearName(Day(child.birthday).ly))").font(.subheadline).foregroundStyle(Porcelain.quiet)
                    }
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    Button("Lưu") {
                        var c=child
                        c.name=String(c.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(60))
                        let ok=store.edit{b in
                            if let i=b.children.firstIndex(where:{$0.id==c.id}) {b.children[i].name=c.name;b.children[i].girl=c.girl;b.children[i].birthday=c.birthday;b.children[i].kin=c.kin}
                            else {b.children.append(c)}
                        }
                        if ok {dismiss()}
                    }.buttonStyle(SolidAction()).disabled(child.name.trimmingCharacters(in:.whitespaces).isEmpty).accessibilityIdentifier("child.save")
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(child.name.isEmpty ? "Thêm bé":child.name)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
            .sheet(isPresented:$choosing){KinSheet(title:"Chọn bé",people:young){k in
                child.name=String(k.name.prefix(60));child.kin=k.id
                if let d=k.birthday {child.birthday=d}
                if k.gender == .female {child.girl=true} else if k.gender == .male {child.girl=false}
            }}
        }.task{await kin.load()}
    }
}
struct ChildPage:View {
    @ObservedObject var store:ShelfStore<ChildBook>
    let id:UUID
    @Environment(\.dismiss) private var dismiss
    private enum Panel:Identifiable {
        case edit,measure,mark(ChildMark),photo(ChildPhoto)
        var id:String {switch self {case .edit:return "edit";case .measure:return "measure";case .mark(let m):return m.id.uuidString;case .photo(let p):return p.id.uuidString}}
    }
    @State private var tall=true
    @State private var panel:Panel?
    @State private var pick:PhotosPickerItem?
    @State private var busy=false
    @State private var problem=""
    @State private var deleting=false
    private var child:HomeChild? {store.value.children.first{$0.id==id}}
    static func number(_ x:Double)->String {x.formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier:"vi_VN")))}
    @discardableResult private func change(_ edit:(inout HomeChild)->Void)->Bool {
        store.edit{b in if let i=b.children.firstIndex(where:{$0.id==id}) {edit(&b.children[i])}}
    }
    /// Months under five years, whole years after that.
    private static func ticks(_ end:Double,_ years:Bool)->[Double] {
        let step=years ? max(12,(end/72).rounded(.up)*12):end<=12 ? 2:end<=24 ? 4:end<=36 ? 6:12
        return Array(stride(from:0,through:end,by:step))
    }
    /// Only the heights or weights that are on the chart: from zero the line would lie flat.
    private static func range(_ values:[Double],step:Double)->ClosedRange<Double> {
        let low=((values.min() ?? 0)/step).rounded(.down)*step
        let high=((values.max() ?? step)/step).rounded(.up)*step
        return max(0,low)...max(low+step,high)
    }
    private struct Dot:Identifiable {
        let id:UUID
        let month:Double
        let value:Double
    }
    private static func size(_ m:ChildMeasure)->String {
        var parts=[String]()
        if let h=m.height {parts.append(number(h)+" cm")}
        if let w=m.weight {parts.append(number(w)+" kg")}
        return parts.joined(separator:" · ")
    }
    private func dots(_ c:HomeChild)->[Dot] {
        var list=[Dot]()
        for m in c.measures.sorted(by:{$0.day<$1.day}) where m.day>=c.birthday {
            guard let v=tall ? m.height:m.weight else{continue}
            list.append(Dot(id:m.id,month:Double(m.day-c.birthday)/30.4375,value:v))
        }
        return list
    }
    @ViewBuilder private func chart(_ c:HomeChild)->some View {
        let list=dots(c),last=list.last?.month ?? 0
        let years=Int(last)/12+1,end=min(60,max(12,years*12))
        let band=GrowthChart.line(girl:c.girl,height:tall).filter{$0.month<=end}
        let shown=last>60 ? list:list.filter{$0.month<=60}
        VStack(alignment:.leading,spacing:12) {
            SlabPicker("Số đo",$tall,[(true,"Chiều cao"),(false,"Cân nặng")])
            if list.isEmpty {
                Text("Ghi số đo đầu tiên để thấy đường lớn của bé.").font(.subheadline).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity,minHeight:90).multilineTextAlignment(.center)
            } else {
                Chart {
                    if last<=60 {
                        ForEach(band){p in AreaMark(x:.value("Tháng",Double(p.month)),yStart:.value("Thấp",p.low),yEnd:.value("Cao",p.high)).foregroundStyle(Porcelain.live.opacity(0.16))}
                        ForEach(band){p in LineMark(x:.value("Tháng",Double(p.month)),y:.value("Giữa",p.middle),series:.value("Đường","WHO")).foregroundStyle(Porcelain.live.opacity(0.7)).lineStyle(StrokeStyle(lineWidth:1.5,dash:[5,4]))}
                    }
                    ForEach(shown){d in LineMark(x:.value("Tháng",d.month),y:.value("Bé",d.value),series:.value("Đường","Bé")).foregroundStyle(Porcelain.red).lineStyle(StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round))}
                    ForEach(shown){d in PointMark(x:.value("Tháng",d.month),y:.value("Bé",d.value)).foregroundStyle(Porcelain.red).symbolSize(44)}
                }
                .chartYScale(domain:Self.range((last<=60 ? band.flatMap{[$0.low,$0.high]}:[])+shown.map(\.value),step:tall ? 10:2))
                .chartXScale(domain:0...Double(last>60 ? Int(last)+6:end))
                .chartXAxis {
                    AxisMarks(values:Self.ticks(last>60 ? last+6:Double(end),last>60)){v in
                        AxisGridLine().foregroundStyle(Porcelain.quiet.opacity(0.2))
                        AxisValueLabel{if let m=v.as(Double.self) {Text(last>60 ? "\(Int(m)/12)":"\(Int(m))")}}
                    }
                }
                .chartYAxis {AxisMarks(position:.leading){_ in AxisGridLine().foregroundStyle(Porcelain.quiet.opacity(0.2));AxisValueLabel()}}
                .frame(height:225)
                .accessibilityLabel((tall ? "Chiều cao":"Cân nặng")+" của bé theo tháng tuổi")
                HStack(spacing:14) {
                    Label("Bé",systemImage:"circle.fill").foregroundStyle(Porcelain.red)
                    if last<=60 {Label("Khoảng thường gặp",systemImage:"square.fill").foregroundStyle(Porcelain.live)}
                    Spacer()
                    Text((last>60 ? "Năm tuổi":"Tháng tuổi")+" · "+(tall ? "cm":"kg")).foregroundStyle(Porcelain.quiet)
                }.font(.caption.weight(.semibold)).labelStyle(TightLabel())
                if let d=list.last,let words=GrowthChart.words(d.value,month:d.month,girl:c.girl,height:tall) {Notice(words+".")}
                Text("Khoảng thường gặp theo chuẩn tăng trưởng của WHO cho trẻ dưới 5 tuổi. Chỉ để tham khảo, không thay lời bác sĩ.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            Button("Ghi số đo",systemImage:"ruler"){panel = .measure}.buttonStyle(SolidAction()).accessibilityIdentifier("child.measure")
        }.tile(16)
    }
    private struct TightLabel:LabelStyle {
        func makeBody(configuration:Configuration)->some View {HStack(spacing:5){configuration.icon.font(.system(size:9));configuration.title}}
    }
    private func keep(_ item:PhotosPickerItem) {
        busy=true;problem=""
        Task {
            defer{busy=false;pick=nil}
            do {
                guard let data=try await item.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadUnknown)}
                let file=try await Task.detached(priority:.userInitiated){try HomeFiles.keep(data)}.value
                if !change({$0.photos.append(ChildPhoto(id:file,day:Day.today.id))}) {HomeFiles.remove([file])}
            } catch {problem="Chưa đọc được ảnh này. Hãy thử ảnh khác."}
        }
    }
    private func gallery(_ c:HomeChild)->some View {
        SlabSection("Mỗi tháng một ảnh",note:c.photos.isEmpty ? "":"Chạm ảnh để sửa ngày hoặc xóa.") {
            if !c.photos.isEmpty {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:13) {
                    ForEach(c.photos.sorted{$0.day>$1.day}){p in
                        Button {panel = .photo(p)} label:{
                            VStack(spacing:5) {
                                HomeThumb(id:p.id,ratio:0.85)
                                Text(c.age(p.day)).font(.caption.weight(.semibold)).foregroundStyle(Porcelain.quiet).lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }.buttonStyle(PressDepth())
                    }
                }
            }
            if !problem.isEmpty {Notice(problem,warning:true)}
            PhotosPicker(selection:$pick,matching:.images){Label(busy ? "Đang thêm…":"Thêm ảnh tháng này",systemImage:"camera.fill")}.buttonStyle(SoftAction(wide:true)).disabled(busy)
        }
    }
    private func marks(_ c:HomeChild)->some View {
        let used=Set(c.marks.map(\.title)),ideas=ChildMark.ideas.filter{!used.contains($0)}.prefix(5)
        return SlabSection("Những lần đầu tiên") {
            ForEach(c.marks.sorted{$0.day>$1.day}){m in
                Button {panel = .mark(m)} label:{
                    HStack(spacing:12) {
                        if let p=m.photo {HomeThumb(id:p,radius:12).frame(width:52)} else {PrintMark("Medal",50)}
                        VStack(alignment:.leading,spacing:2) {
                            Text(m.title).font(.headline).foregroundStyle(.primary)
                            Text("\(Day(m.day).label) · \(c.age(m.day))").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            if !m.note.isEmpty {Text(m.note).font(.subheadline).foregroundStyle(Porcelain.quiet).lineLimit(2)}
                        }.multilineTextAlignment(.leading)
                        Spacer(minLength:0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
                Divider()
            }
            FlowRow(gap:8) {
                ForEach(ideas,id:\.self){t in
                    Button {panel = .mark(ChildMark(day:Day.today.id,title:t))} label:{
                        HStack(spacing:6) {Image(systemName:"plus").font(.caption.bold());Text(t).font(.subheadline.weight(.semibold))}.foregroundStyle(jadeText).padding(.horizontal,12).frame(minHeight:36).keyFace(false,radius:18)
                    }.buttonStyle(PressDepth())
                }
            }
            Button("Ghi một cột mốc khác",systemImage:"flag.fill"){panel = .mark(ChildMark(day:Day.today.id,title:""))}.buttonStyle(SoftAction(wide:true))
        }
    }
    private func stat(_ c:HomeChild,_ title:String,_ unit:String,_ key:KeyPath<ChildMeasure,Double?>)->some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).font(.caption.weight(.semibold)).opacity(0.85)
            Text(c.latest(key).map{Self.number($0.value)+" "+unit} ?? "Chưa đo").font(.title3.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            if let g=c.gain(key) {Text((g>=0 ? "+":"−")+Self.number(abs(g))+" \(unit) so với lần trước").font(.caption).opacity(0.85).lineLimit(2).minimumScaleFactor(0.8)}
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(.white.opacity(0.14),in:RoundedRectangle(cornerRadius:15,style:.continuous))
    }
    var body:some View {
        ScrollView {
            if let c=child {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:14) {
                        HStack(spacing:14) {
                            if let p=c.photos.max(by:{$0.day<$1.day}) {HomePicture(id:p.id,pixels:320).frame(width:86,height:86).clipShape(Circle()).overlay(Circle().strokeBorder(.white.opacity(0.85),lineWidth:3))}
                            else {PrintMark(c.girl ? "Folk6":"Folk7",88)}
                            VStack(alignment:.leading,spacing:4) {
                                Text(c.name).font(titleFace(27))
                                Text(c.age(Day.today.id)).font(.headline)
                                Text("Sinh \(Day(c.birthday).label), tuổi \(lunarYearName(Day(c.birthday).ly))").font(.subheadline).opacity(0.88)
                            }
                            Spacer(minLength:0)
                        }
                        HStack(alignment:.top,spacing:9) {stat(c,"Chiều cao","cm",\.height);stat(c,"Cân nặng","kg",\.weight)}
                    }.foregroundStyle(.white).padding(17).jadeCard(24)
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    chart(c)
                    gallery(c)
                    marks(c)
                    if !c.measures.isEmpty {
                        SlabSection("Các lần đo",note:"Nhấn giữ một dòng để xóa.") {
                            ForEach(c.measures.sorted{$0.day>$1.day}.prefix(12)){m in
                                HStack {
                                    Text(Day(m.day).label).foregroundStyle(Porcelain.quiet)
                                    Spacer()
                                    Text(Self.size(m)).fontWeight(.semibold).monospacedDigit()
                                }.font(.subheadline).frame(minHeight:30).contentShape(Rectangle())
                                    .contextMenu{Button("Xóa lần đo này",systemImage:"trash",role:.destructive){change{$0.measures.removeAll{$0.id==m.id}}}}
                            }
                        }
                    }
                }.pageEdge()
            }
        }.paper().pageTitle(child?.name ?? "")
        .toolbar {
            ToolbarItem(placement:.primaryAction) {
                Menu {
                    Button("Sửa thông tin bé",systemImage:"pencil"){panel = .edit}
                    Button("Xóa cuốn sổ này",systemImage:"trash",role:.destructive){deleting=true}
                } label:{Label("Tùy chọn",systemImage:"ellipsis.circle")}
            }
        }
        .onChange(of:pick){_,item in if let item=item {keep(item)}}
        .confirmationDialog("Xóa cuốn sổ của bé cùng mọi số đo, cột mốc và ảnh trong mục này?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Xóa cuốn sổ",role:.destructive) {
                let files=child?.files ?? []
                if store.edit({$0.children.removeAll{$0.id==id}}) {HomeFiles.remove(files);dismiss()}
            }
        }
        .sheet(item:$panel){p in
            switch p {
            case .edit:if let c=child {ChildEditor(store:store,child:c)}
            case .measure:MeasureEditor(birthday:child?.birthday ?? Day.today.id){m in change{$0.measures.append(m)}}
            case .mark(let m):
                MarkEditor(mark:m,known:child?.marks.contains{$0.id==m.id} ?? false){next in
                    change{c in
                        c.marks.removeAll{$0.id==m.id}
                        if let next=next {c.marks.append(next)}
                    }
                }
            case .photo(let p):
                ChildPhotoEditor(photo:p){next in
                    let ok=change{c in
                        c.photos.removeAll{$0.id==p.id}
                        if let next=next {c.photos.append(next)}
                    }
                    if ok && next==nil {HomeFiles.remove([p.id])}
                }
            }
        }
    }
}
struct MeasureEditor:View {
    let birthday:Int
    let save:(ChildMeasure)->Bool
    @Environment(\.dismiss) private var dismiss
    @State private var day=Day.today.id
    @State private var height=""
    @State private var weight=""
    private func value(_ s:String,_ span:ClosedRange<Double>)->Double? {
        Double(s.replacingOccurrences(of:",",with:".")).flatMap{span.contains($0) ? $0:nil}
    }
    private var h:Double? {value(height,20...230)}
    private var w:Double? {value(weight,0.5...250)}
    private var ready:Bool {(h != nil || w != nil) && (height.isEmpty || h != nil) && (weight.isEmpty || w != nil)}
    private func field(_ title:String,_ unit:String,_ text:Binding<String>,_ key:String)->some View {
        HStack(spacing:10) {
            Text(title).frame(width:92,alignment:.leading)
            TextField("0",text:text).keyboardType(.decimalPad).font(.title3.bold()).monospacedDigit().accessibilityLabel(title).accessibilityIdentifier(key)
            Text(unit).foregroundStyle(Porcelain.quiet).frame(width:28,alignment:.leading)
        }
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Số đo",note:"Có thể chỉ ghi một trong hai.") {
                        field("Chiều cao","cm",$height,"measure.height")
                        field("Cân nặng","kg",$weight,"measure.weight")
                        DatePicker("Ngày đo",selection:Binding(get:{Day(day).date},set:{day=Day($0).id}),in:Day(min(birthday,Day.today.id)).date...Date(),displayedComponents:.date)
                    }
                    if !ready && !(height+weight).isEmpty {Notice("Số đo chưa hợp lý, hãy xem lại đơn vị cm và kg.",warning:true)}
                    Button("Lưu số đo"){if save(ChildMeasure(day:day,height:h,weight:w)) {Feel.done();dismiss()}}.buttonStyle(SolidAction()).disabled(!ready).accessibilityIdentifier("measure.save")
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Ghi số đo").toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }.presentationDetents([.medium,.large])
    }
}
private struct MarkEditor:View {
    @State var mark:ChildMark
    let known:Bool
    /// Nothing takes the mark away.
    let save:(ChildMark?)->Bool
    private let old:UUID?
    @Environment(\.dismiss) private var dismiss
    init(mark:ChildMark,known:Bool,save:@escaping (ChildMark?)->Bool) {_mark=State(initialValue:mark);self.known=known;self.save=save;old=mark.photo}
    private var photos:Binding<[UUID]> {Binding(get:{mark.photo.map{[$0]} ?? []},set:{mark.photo=$0.first})}
    private func leave() {
        if let p=mark.photo,p != old {HomeFiles.remove([p])}
        dismiss()
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Cột mốc") {
                        TextField("Bé vừa làm được gì",text:$mark.title)
                        DatePicker("Ngày",selection:Binding(get:{Day(mark.day).date},set:{mark.day=Day($0).id}),in:...Date(),displayedComponents:.date)
                        TextField("Kể thêm một chút",text:$mark.note,axis:.vertical).lineLimit(2...6)
                    }
                    SlabSection("Ảnh") {HomePictures(ids:photos,limit:1,title:"cột mốc")}
                    Button("Lưu") {
                        var m=mark
                        m.title=String(m.title.trimmingCharacters(in:.whitespacesAndNewlines).prefix(120));m.note=String(m.note.prefix(2000))
                        guard save(m) else{return}
                        if let o=old,o != m.photo {HomeFiles.remove([o])}
                        Feel.done();dismiss()
                    }.buttonStyle(SolidAction()).disabled(mark.title.trimmingCharacters(in:.whitespaces).isEmpty)
                    if known {
                        Button("Xóa cột mốc",systemImage:"trash",role:.destructive) {
                            if save(nil) {HomeFiles.remove([old,mark.photo].compactMap{$0});dismiss()}
                        }.buttonStyle(SoftAction(tone:.red,wide:true))
                    }
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(known ? "Sửa cột mốc":"Cột mốc mới").toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy",action:leave)}}
        }.interactiveDismissDisabled()
    }
}
private struct ChildPhotoEditor:View {
    @State var photo:ChildPhoto
    let save:(ChildPhoto?)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var deleting=false
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    HomePicture(id:photo.id,pixels:1600,whole:true).frame(maxWidth:.infinity).frame(height:400).clipShape(RoundedRectangle(cornerRadius:18,style:.continuous))
                    DatePicker("Ngày chụp",selection:Binding(get:{Day(photo.day).date},set:{photo.day=Day($0).id}),in:...Date(),displayedComponents:.date).tile(15)
                    Button("Xong"){save(photo);dismiss()}.buttonStyle(SolidAction())
                    HStack(spacing:10) {
                        ShareLink(item:HomeFiles.picture(photo.id)){Label("Gửi ảnh",systemImage:"paperplane")}.buttonStyle(SoftAction(wide:true))
                        Button("Xóa ảnh",systemImage:"trash",role:.destructive){deleting=true}.buttonStyle(SoftAction(tone:.red,wide:true))
                    }
                }.pageEdge()
            }.paper().pageTitle("Ảnh của bé").toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
            .confirmationDialog("Xóa ảnh này khỏi cuốn sổ?",isPresented:$deleting,titleVisibility:.visible){Button("Xóa ảnh",role:.destructive){save(nil);dismiss()}}
        }
    }
}
