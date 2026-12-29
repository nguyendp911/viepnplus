import SwiftUI
import UniformTypeIdentifiers

struct Lineage:View {
    @EnvironmentObject private var b:Book
    @StateObject private var store=KinStore()
    @State private var draft:KinDraft?
    @State private var mode=0
    @State private var query=""
    @State private var exporting=false
    @State private var importing=false
    @State private var pending:KinGraph?
    @State private var confirmMerge=false
    @State private var disconnect:Kin?
    @State private var route:Kin?
    @State private var file=KinFile(bytes:Data())
    var showcase=false
    private var graph:KinGraph {store.graph}
    private func select(_ person:Kin){
        store.select(person.id)
        mode=0
        query=""
    }
    private var banner:some View {
        HStack(spacing:10){
            VStack(alignment:.leading,spacing:6) {
                Text(graph.people.isEmpty ? "Cội nguồn":(store.active?.name ?? "Gia phả"))
                    .font(titleFace(23)).foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.7)
                Text(graph.people.isEmpty ? "Lưu lại những câu chuyện của gia đình.":"\(graph.people.count) thành viên  ·  \(graph.generations) thế hệ")
                    .font(.subheadline.weight(.medium)).foregroundStyle(wheat)
            }
            Spacer(minLength:0)
            if !graph.people.isEmpty {
                NavigationLink {
                    KinChooser(people:graph.people,title:"Tìm thành viên"){select($0)}
                } label:{
                    Image(systemName:"magnifyingglass").font(.headline).foregroundStyle(.white).frame(width:44,height:44)
                        .floating(.black.opacity(0.25),in:Circle())
                }.accessibilityLabel("Tìm thành viên")
            }
        }.padding(17).frame(minHeight:99).background {
            GeometryReader{g in
                Image(landscapes[0]).resizable().scaledToFill()
                    .frame(width:g.size.width,height:g.size.height).clipped()
                    .overlay(LinearGradient(colors:[pine.opacity(0.96),pine.opacity(0.73),pine.opacity(0.17)],startPoint:.leading,endPoint:.trailing))
            }
        }.clipShape(RoundedRectangle(cornerRadius:23,style:.continuous))
    }
    private var empty:some View {
        VStack(spacing:15) {
            Image("MemoryTree").resizable().scaledToFit().frame(height:175).accessibilityHidden(true)
            Text("Bắt đầu từ bạn").font(titleFace(24))
            Text("Thêm chân dung và ngày sinh của bạn trước. Sau đó nối cha mẹ, anh chị em, bạn đời và con vào cùng một nhánh.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal,6)
            Button {draft=KinDraft()} label:{
                Label("Thêm thành viên",systemImage:"person.badge.plus").font(.headline).frame(maxWidth:.infinity,minHeight:36)
            }.buttonStyle(.borderedProminent).tint(pine).accessibilityIdentifier("kin.first")
            Button {importing=true} label:{Label("Nhập gia phả đã lưu",systemImage:"folder")}.font(.subheadline)
        }.padding(.vertical,17).tile(18)
    }
    private var directory:some View {
        let matches=graph.people.filter{$0.matches(query)}
        let groups=Dictionary(grouping:matches){graph.levels[$0.id] ?? 1}
        return LazyVStack(alignment:.leading,spacing:10) {
            TextField("Tìm theo tên hoặc quê quán",text:$query).textFieldStyle(.roundedBorder)
            if matches.isEmpty {Text("Không tìm thấy thành viên.").foregroundStyle(.secondary)}
            ForEach(groups.keys.sorted(),id:\.self){level in
                let rows=graph.sorted((groups[level] ?? []).map(\.id))
                Text("Đời \(level) · \(rows.count) người").font(titleFace(19)).padding(.top,6)
                ForEach(rows){p in
                    Button {select(p)} label:{KinRow(person:p,subtitle:p.origin ?? "").tile(11)}
                        .buttonStyle(.plain).accessibilityIdentifier("kin.member")
                }
            }
        }
    }
    private func profile(_ p:Kin)->some View {
        VStack(alignment:.leading,spacing:12) {
            HStack{
                Text("Hồ sơ").font(titleFace(20))
                Spacer()
                if let name=p.nickname,!name.isEmpty {Text(name).font(.subheadline).foregroundStyle(.secondary)}
            }
            if let place=p.origin,!place.isEmpty {Label(place,systemImage:"mappin.and.ellipse").font(.subheadline)}
            if !showcase {
                StoryKinLink(person:p)
                NavigationLink {FamilyVoices(member:p.id)} label:{Label("Tiểu sử và lời kể",systemImage:"waveform")}
            }
            if let day=p.birthday {reminder(p,day,false)}
            if let day=p.memorial {reminder(p,day,true)}
            if let notes=p.notes,!notes.isEmpty {Text(notes).font(.subheadline).lineSpacing(3)}
            if p.birthday==nil && p.memorial==nil && (p.notes ?? "").isEmpty {
                Button("Bổ sung ngày sinh hoặc câu chuyện"){draft=KinDraft(person:p)}.font(.subheadline)
            }
        }.frame(maxWidth:.infinity,alignment:.leading).tile()
    }
    private func relatives(_ p:Kin)->some View {
        let rows=graph.direct(p)
        return VStack(alignment:.leading,spacing:10){
            Text("Mối quan hệ").font(titleFace(20))
            ForEach(rows){q in
                Divider()
                HStack(spacing:6){
                    Button {select(q)} label:{
                        KinRow(person:q,subtitle:graph.relation(from:p,to:q))
                    }.buttonStyle(.plain)
                    Menu {
                        Button("Xem nhánh"){select(q)}
                        Button("Sửa hồ sơ"){draft=KinDraft(person:q)}
                        if let edge=p.parents.first(where:{$0.id==q.id}) {
                            Menu("Đổi vai trò cha mẹ") {
                                ForEach(KinRole.allCases.filter{$0.isParent},id:\.self){role in
                                    Button(role.rawValue){
                                        var changed=p
                                        changed.parents=p.parents.map{$0==edge ? KinParent(id:q.id,role:role):$0}
                                        Task {
                                            do {try await store.save(graph.changing(changed),show:p.id)}
                                            catch {store.problem=error.localizedDescription}
                                        }
                                    }
                                }
                            }
                        }
                        Button("Gỡ liên kết",role:.destructive){disconnect=q}
                    } label:{
                        Image(systemName:"ellipsis.circle").font(.title3).frame(width:40,height:44)
                    }.accessibilityLabel("Tùy chọn cho "+q.name)
                }
            }
            Text("Anh chị em có chung cha hoặc mẹ được hiển thị tự động. Gỡ liên kết không xóa hồ sơ.").font(.caption).foregroundStyle(.secondary)
        }.tile()
    }
    private func branch(_ p:Kin)->some View {
        VStack(spacing:12) {
            KinBranch(graph:graph,member:p,choose:select,edit:{draft=KinDraft(person:p)},add:{draft=KinDraft(anchor:p)}).id(p.id)
            if graph.people.count>1 {
                NavigationLink {
                    KinChooser(people:graph.people.filter{$0.id != p.id},title:"Xem quan hệ với ai?"){person in route=person}
                } label:{
                    HStack {
                        Image(systemName:"point.3.connected.trianglepath.dotted")
                        Text("Tra quan hệ họ hàng").font(.subheadline.bold())
                        Spacer()
                        Image(systemName:"chevron.right").font(.caption)
                    }.tile(15)
                }.buttonStyle(.plain).accessibilityIdentifier("kin.trace")
            }
            NavigationLink {TreePrint(graph:graph,focus:p)} label:{
                HStack {
                    Image(systemName:"printer.fill")
                    Text("In gia phả treo tường").font(.subheadline.bold())
                    Spacer()
                    Image(systemName:"chevron.right").font(.caption)
                }.tile(15)
            }.buttonStyle(.plain).accessibilityIdentifier("kin.print")
            profile(p)
            if !graph.direct(p).isEmpty {relatives(p)}
        }
    }
    private func reminder(_ p:Kin,_ day:Int,_ lunar:Bool)->some View {
        Button {
            var item=Reminder(start:day,title:(lunar ? "Giỗ " : "Sinh nhật ")+p.name,mode:lunar ? 6:4,category:lunar ? 0:1)
            item.member=p.name;item.alerts=[0,3,7];b.edit=item
        } label:{
            HStack(spacing:10){
                Image(systemName:lunar ? "leaf.fill":"birthday.cake.fill").foregroundStyle(vermilion).frame(width:28)
                VStack(alignment:.leading,spacing:3){
                    Text((lunar ? "Ngày mất · ":"Ngày sinh · ")+Day(day).label).font(.subheadline.bold())
                    Text("Âm "+Day(day).lunar+" · "+Day(day).yearName).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName:"bell.badge").foregroundStyle(vermilion)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityHint(lunar ? "Tạo lịch giỗ âm lịch":"Nhắc sinh nhật hằng năm")
    }
    private func export(_ photos:Bool) {
        let original=graph.people
        store.busy=true
        Task {
            defer{store.busy=false}
            do {
                let data=try await Task.detached(priority:.userInitiated){
                    try JSONEncoder().encode(original.map{p in
                        var copy=p
                        if !photos {copy.portrait=nil}
                        return copy
                    })
                }.value
                file=KinFile(bytes:data)
                exporting=true
            }catch{store.problem=error.localizedDescription}
        }
    }
    private func read(_ result:Result<URL,Error>){
        guard case .success(let url)=result else{
            if case .failure(let error)=result,(error as NSError).code != NSUserCancelledError {store.problem=error.localizedDescription}
            return
        }
        let current=graph
        store.busy=true
        Task {
            defer{store.busy=false}
            do {
                pending=try await Task.detached(priority:.userInitiated){try KinStorage.imported(url,into:current)}.value
                confirmMerge=true
            } catch {store.problem=error.localizedDescription}
        }
    }
    private var actions:some View {
        Menu {
            Button {importing=true}label:{Label("Nhập gia phả",systemImage:"folder")}
            if !graph.people.isEmpty {
                NavigationLink {TreePrint(graph:graph,focus:store.active)} label:{Label("In gia phả khổ lớn",systemImage:"printer")}
                Button {export(false)}label:{Label("Xuất không kèm ảnh",systemImage:"square.and.arrow.up")}
                Button {export(true)}label:{Label("Xuất kèm chân dung",systemImage:"person.crop.square")}
            }
        }label:{Image(systemName:"ellipsis.circle")}.accessibilityLabel("Nhập hoặc xuất gia phả")
    }
    private var contents:some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing:12) {
                    banner.id("kin.top")
                    if !store.loaded {
                        if store.busy {ProgressView()}
                        else {Button("Đọc lại gia phả"){Task{await store.load()}}}
                    } else if let p=store.active {
                        Picker("Chế độ",selection:$mode){
                            Text("Sơ đồ").tag(0)
                            Text("Danh sách").tag(1)
                        }.pickerStyle(.segmented)
                        if mode==0 {branch(p)} else {directory}
                    } else {empty}
                }.padding(.horizontal,14).padding(.vertical,10)
            }.scrollDismissesKeyboard(.interactively)
            .onChange(of:store.focus){_,_ in proxy.scrollTo("kin.top",anchor:.top)}
            .onChange(of:mode){_,_ in proxy.scrollTo("kin.top",anchor:.top)}
        }.paper().navigationTitle("Gia phả").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement:.topBarTrailing) {
                actions.disabled(!store.loaded || store.busy)
                Button {draft=KinDraft()} label:{Image(systemName:"plus.circle.fill")}
                    .accessibilityLabel("Thêm thành viên").accessibilityIdentifier("kin.new").disabled(!store.loaded || store.busy)
            }
        }
    }
    var body:some View {
        contents.disabled(store.busy)
        .task{
            #if targetEnvironment(simulator)
            if showcase && !store.loaded {store.preview();return}
            #endif
            await store.load()
        }
        .sheet(item:$draft){form in KinEditor(store:store,draft:form)}
        .sheet(item:$route){target in
            if let source=store.active {KinRoute(graph:graph,source:source,target:target,select:select)}
        }
        .alert("Gia phả",isPresented:Binding(get:{!store.problem.isEmpty},set:{if !$0 {store.problem=""}})){
            Button("Đóng",role:.cancel){}
        }message:{Text(store.problem)}
        .fileExporter(isPresented:$exporting,document:file,contentType:.json,defaultFilename:"GiaPha"){result in
            if case .failure(let error)=result {store.problem=error.localizedDescription}
            file=KinFile(bytes:Data())
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json],onCompletion:read)
        .confirmationDialog("Gộp thành \(pending?.people.count ?? 0) người? Hồ sơ trùng mã sẽ được cập nhật từ tệp.",isPresented:$confirmMerge,titleVisibility:.visible){
            Button("Gộp gia phả"){
                guard let rows=pending?.people else{return}
                pending=nil
                Task {
                    do {try await store.save(rows,show:store.focus)}
                    catch {store.problem=error.localizedDescription}
                }
            }
            Button("Hủy",role:.cancel){pending=nil}
        }
        .confirmationDialog("Gỡ liên kết với "+(disconnect?.name ?? "")+"?",isPresented:Binding(get:{disconnect != nil},set:{if !$0 {disconnect=nil}}),titleVisibility:.visible,presenting:disconnect){target in
            Button("Gỡ liên kết",role:.destructive){
                guard let source=store.active else{return}
                Task {
                    do {try await store.save(graph.unlink(source,target),show:source.id)}
                    catch {store.problem=error.localizedDescription}
                }
            }
        }
    }
}
