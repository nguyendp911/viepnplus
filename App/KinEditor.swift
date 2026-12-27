import SwiftUI
import PhotosUI

struct KinDraft:Identifiable {
    let id=UUID()
    var person=Kin()
    var anchor:Kin?
    var role:KinRole = .child
}
struct KinPortrait:View {
    let person:Kin
    var size:CGFloat=48
    var current=false
    private var initials:String {
        let words=person.name.split(whereSeparator:{$0.isWhitespace}).suffix(2)
        return words.isEmpty ? "?" : words.compactMap{$0.first.map(String.init)}.joined().uppercased()
    }
    var body:some View {
        let tint=person.gender == .male ? pine:(person.gender == .female ? Color(red:0.64,green:0.25,blue:0.22):.indigo)
        ZStack {
            if let data=person.portrait,let photo=UIImage(data:data) {
                Image(uiImage:photo).resizable().scaledToFill()
            } else if let animal=person.emblem,zodiacArt.indices.contains(animal) {
                Color(red:1,green:0.96,blue:0.84)
                PrintMark(zodiacArt[animal],size*0.83)
            } else {
                LinearGradient(colors:[tint.opacity(0.75),tint],startPoint:.topLeading,endPoint:.bottomTrailing)
                Text(initials).font(titleFace(size*0.36)).foregroundStyle(.white)
            }
        }.frame(width:size,height:size).clipShape(Circle())
            .overlay(Circle().stroke(.white.opacity(0.93),lineWidth:2))
            .padding(2).overlay(Circle().stroke(current ? Color(red:0.86,green:0.58,blue:0.16):tint.opacity(0.2),lineWidth:current ? 2:1))
            .shadow(color:pineshadow,radius:3,y:2).accessibilityHidden(true)
    }
    private var pineshadow:Color {pine.opacity(0.13)}
}

struct KinRow:View {
    let person:Kin
    var subtitle:String=""
    var body:some View {
        HStack(spacing:12){
            KinPortrait(person:person,size:43)
            VStack(alignment:.leading,spacing:3){
                Text(person.name).font(.subheadline.bold()).foregroundStyle(.primary)
                let line=[subtitle,person.years,person.nickname ?? ""].filter{!$0.isEmpty}.joined(separator:" · ")
                if !line.isEmpty {Text(line).font(.caption).foregroundStyle(.secondary)}
            }
            Spacer(minLength:0)
            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
        }.contentShape(Rectangle())
    }
}

struct KinChooser:View {
    let people:[Kin]
    let title:String
    let choose:(Kin)->Void
    @State private var query=""
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        let matches=people.filter{$0.matches(query)}
        List(matches){p in
            Button {dismiss();choose(p)} label:{KinRow(person:p,subtitle:p.origin ?? "")}
                .buttonStyle(.plain)
        }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .searchable(text:$query,prompt:"Tên, tên gọi hoặc quê quán")
        .overlay {if matches.isEmpty {ContentUnavailableView.search(text:query)}}
    }
}

struct KinEditor:View {
    @ObservedObject var store:KinStore
    let draft:KinDraft
    @State private var record:Kin
    @State private var role:KinRole
    @State private var existing:Kin?
    @State private var useExisting=false
    @State private var deleting=false
    @State private var pick:PhotosPickerItem?
    @State private var loadingPhoto=false
    @State private var errorText=""
    @Environment(\.dismiss) private var dismiss
    init(store:KinStore,draft:KinDraft){
        self.store=store;self.draft=draft
        _record=State(initialValue:draft.person)
        _role=State(initialValue:draft.role)
    }
    private var editing:Bool {store.graph.byID[record.id] != nil}
    private var peers:[Kin] {store.graph.people.filter{$0.id != draft.anchor?.id}}
    private var valid:Bool {
        if useExisting {return existing != nil}
        return !record.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
    }
    private func commit(_ remove:Bool=false) {
        Task {
            do {
                var p=record
                p.name=p.name.trimmingCharacters(in:.whitespacesAndNewlines)
                let rows:[Kin]
                var target:UUID?=p.id
                if remove {
                    rows=store.graph.removing(p.id)
                    target=store.graph.direct(p).first?.id
                } else if let origin=draft.anchor {
                    guard !useExisting || existing != nil else{return}
                    rows=try store.graph.joining(origin,useExisting ? existing ?? p:p,role)
                    target=origin.id
                } else {rows=store.graph.changing(p)}
                try await store.save(rows,show:target)
                dismiss()
            } catch {errorText=error.localizedDescription}
        }
    }
    private func field(_ name:String,_ key:WritableKeyPath<Kin,Int?>)->some View {
        Group {
            Toggle(name,isOn:Binding(get:{record[keyPath:key] != nil},set:{record[keyPath:key]=$0 ? Day.today.id:nil}))
            if let d=record[keyPath:key] {
                DatePicker("Dương lịch",selection:Binding(get:{Day(d).date},set:{record[keyPath:key]=Day($0).safe.id}),in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
                Text("Âm lịch "+Day(d).lunar+" năm "+Day(d).yearName).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
    private func string(_ key:WritableKeyPath<Kin,String?>)->Binding<String> {
        Binding(get:{record[keyPath:key] ?? ""},set:{record[keyPath:key]=$0.isEmpty ? nil:$0})
    }
    private var portrait:some View {
        VStack(spacing:10){
            KinPortrait(person:record,size:94,current:true)
            PhotosPicker(selection:$pick,matching:.images){
                Label(loadingPhoto ? "Đang xử lý…":(record.portrait==nil ? "Thêm ảnh chân dung":"Đổi ảnh"),systemImage:"camera.fill")
                    .font(.subheadline.bold())
            }.disabled(loadingPhoto)
            HStack(spacing:18) {
                Menu {
                    ForEach(0..<12,id:\.self){i in
                        Button(animals[i]){record.emblem=i;record.portrait=nil}
                    }
                } label:{Label("Con giáp",systemImage:"pawprint")}
                if record.portrait != nil || record.emblem != nil {
                    Button("Gỡ ảnh",role:.destructive){record.emblem=nil;record.portrait=nil}
                }
            }.font(.footnote).disabled(loadingPhoto)
        }.frame(maxWidth:.infinity).buttonStyle(.borderless)
    }
    @ViewBuilder private var relationship:some View {
        if let origin=draft.anchor {
            Section {
                Picker("Quan hệ",selection:$role){
                    ForEach(KinRole.allCases,id:\.self){r in Text(r.rawValue).tag(r)}
                }.accessibilityIdentifier("kin.role")
                if !peers.isEmpty {
                    Picker("Hồ sơ",selection:$useExisting){
                        Text("Tạo mới").tag(false)
                        Text("Đã có").tag(true)
                    }.pickerStyle(.segmented)
                }
                if useExisting {
                    NavigationLink {
                        KinChooser(people:peers,title:"Chọn người thân"){existing=$0}
                    } label:{
                        if let p=existing {HStack{KinPortrait(person:p,size:34);Text(p.name)}}
                        else {Label("Chọn từ gia phả",systemImage:"person.crop.circle.badge.checkmark")}
                    }
                }
            } header:{Text("Người này là ai của "+origin.name+"?")}
            footer:{Text("Chỉ liên kết người đã chọn. Bạn có thể thêm cha hoặc mẹ còn lại từ hồ sơ của con.")}
        }
    }
    var body:some View {
        NavigationStack {
            Form {
                relationship
                if !useExisting {
                    Section {
                        portrait
                        TextField("Họ và tên",text:$record.name).accessibilityIdentifier("kin.name")
                        TextField("Tên thường gọi",text:string(\.nickname))
                        Picker("Giới tính",selection:Binding(get:{record.gender},set:{record.sex=$0})){
                            ForEach(KinSex.allCases,id:\.self){s in Text(s.rawValue).tag(s)}
                        }
                        TextField("Quê quán",text:string(\.origin))
                    }
                    Section("Ngày kỷ niệm"){
                        field("Ngày sinh",\.birthday)
                        field("Ngày mất",\.memorial)
                    }
                    Section("Chuyện gia đình"){
                        TextField("Kỷ niệm, nghề nghiệp, lời nhắn…",text:string(\.notes),axis:.vertical).lineLimit(2...8)
                    }
                    if editing {Button("Xóa thành viên",role:.destructive){deleting=true}}
                }
            }.navigationTitle(editing ? "Sửa hồ sơ":(draft.anchor==nil ? "Thêm thành viên":"Thêm người thân")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}.disabled(store.busy)}
                ToolbarItem(placement:.confirmationAction){
                    Button("Lưu"){commit()}.disabled(!valid || store.busy || loadingPhoto).accessibilityIdentifier("kin.save")
                }
            }.disabled(store.busy).interactiveDismissDisabled(store.busy)
            .confirmationDialog("Xóa hồ sơ và các liên kết của người này? Những người khác và lịch đã tạo vẫn được giữ.",isPresented:$deleting,titleVisibility:.visible){
                Button("Xóa thành viên",role:.destructive){commit(true)}
            }
            .alert("Chưa thể lưu",isPresented:Binding(get:{!errorText.isEmpty},set:{if !$0 {errorText=""}})){
                Button("Đóng",role:.cancel){}
            }message:{Text(errorText)}
            .task(id:pick){
                guard let item=pick else{return}
                loadingPhoto=true
                defer{loadingPhoto=false;pick=nil}
                do {
                    guard let bytes=try await item.loadTransferable(type:Data.self) else{throw KinProblem("Ảnh chưa sẵn sàng.")}
                    let photo=try await Task.detached(priority:.userInitiated){try KinStorage.portrait(bytes)}.value
                    if !Task.isCancelled {record.portrait=photo;record.emblem=nil}
                } catch {if !Task.isCancelled {errorText=error.localizedDescription}}
            }
        }
    }
}
