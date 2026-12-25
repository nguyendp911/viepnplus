import SwiftUI
import UniformTypeIdentifiers
struct Kin:Codable,Identifiable {
    var id=UUID()
    var name=""
    var parent:UUID?
    var birthday:Int?
    var memorial:Int?
}
struct Lineage:View {
    @AppStorage("kinData") var raw=Data()
    @EnvironmentObject var b:Book
    @State private var edit:Kin?
    @State private var importing=false
    @State private var exporting=false
    @State private var pending:[Kin]=[]
    var people:[Kin] {(try? JSONDecoder().decode([Kin].self,from:raw)) ?? []}
    private func depth(_ who:Kin)->Int {
        var visited:Set<UUID>=[who.id]
        var id=who.parent
        while let key=id,visited.insert(key).inserted {id=people.first{$0.id==key}?.parent}
        return visited.count-1
    }
    func save(_ array:[Kin]) {
        do{raw=try JSONEncoder().encode(array)}catch{b.error=error.localizedDescription}
    }
    var body:some View {
        List {
            Button("Thêm thành viên"){edit=Kin()}
            ForEach(people.sorted{depth($0)<depth($1)}){ p in
                Section("Đời \(depth(p)+1)") {
                    Button {
                        edit=p
                    }label:{
                        VStack(alignment:.leading) {
                            Text(p.name).font(.headline)
                            if let parent=people.first(where:{$0.id==p.parent}) { Text("Con của "+parent.name) }
                        }
                    }
                    if let day=p.birthday { reminder(p,day,false) }
                    if let day=p.memorial { reminder(p,day,true) }
                }
            }
            Section("Trao đổi gia phả") {
                Button("Xuất gia phả vào Tệp"){exporting=true}.disabled(people.isEmpty)
                Button("Nhập từ Tệp hoặc iCloud Drive"){importing=true}
                Text("Đồng bộ thủ công theo mã thành viên. Khi nhập, bản trong tệp được ưu tiên nếu trùng mã. Chỉ chia sẻ với người tin cậy.").font(.footnote)
            }
        }.navigationTitle("Gia phả")
        .sheet(item:$edit){p in
            KinEditor(person:p,people:people){record in
                let others = people.filter{$0.id != p.id}
                if let next=record {save(others+[next])}
                else {save(others.map{var a=$0;if a.parent==p.id {a.parent=nil};return a})}
            }
        }
        .fileExporter(isPresented:$exporting,document:KinFile(bytes:raw),contentType:.json,defaultFilename:"GiaPha"){result in
            if case .failure(let error)=result {b.error=error.localizedDescription}
        }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]){result in
            do{
                let url=try result.get()
                let ok=url.startAccessingSecurityScopedResource()
                defer{if ok{url.stopAccessingSecurityScopedResource()}}
                let a=try JSONDecoder().decode([Kin].self,from:Data(contentsOf:url))
                guard !a.isEmpty,a.count<1500,Set(a.map{$0.id}).count==a.count,
                      a.allSatisfy({p in [p.birthday,p.memorial].compactMap{$0}.allSatisfy{Day.range.contains($0)}})
                else {throw CocoaError(.fileReadCorruptFile)}
                let merged=people.filter{p in !a.contains{$0.id==p.id}}+a
                let index=Dictionary(uniqueKeysWithValues:merged.map{($0.id,$0)})
                for p in merged {
                    var seen:Set<UUID>=[p.id]
                    var id=p.parent
                    while let key=id {
                        guard seen.insert(key).inserted,let parent=index[key] else{throw CocoaError(.fileReadCorruptFile)}
                        id=parent.parent
                    }
                }
                pending=merged
            }catch{b.error=error.localizedDescription}
        }.confirmationDialog("Gộp thành \(pending.count) người và cập nhật mã trùng?",isPresented:Binding(get:{!pending.isEmpty},set:{if !$0{pending=[]}}),titleVisibility:.visible){
            Button("Gộp gia phả"){if !pending.isEmpty {save(pending)}}
        }
    }
    func reminder(_ p:Kin,_ day:Int,_ lunar:Bool)->some View {
        Button {
            var draft=Reminder(start:day,title:(lunar ? "Giỗ " : "Sinh nhật ")+p.name,mode:lunar ? 6 : 4,category:lunar ? 0 : 1)
            draft.member=p.name;draft.alerts=[0,3,7];b.edit=draft
        }label:{Label(lunar ? "Giỗ · "+Day(day).lunar+" âm" : "Sinh · "+Day(day).label,systemImage:"bell.badge")}
    }
}
private struct KinEditor:View {
    @State var person:Kin
    let people:[Kin]
    let finish:(Kin?)->Void
    @Environment(\.dismiss) var dismiss
    @State private var remove=false
    func allowed(_ p:Kin)->Bool {
        var id:UUID?=p.id
        while let k=id {if k==person.id{return false};id=people.first{$0.id==k}?.parent}
        return true
    }
    func field(_ name:String,_ key:WritableKeyPath<Kin,Int?>)->some View {
        Group {
            Toggle(name,isOn:Binding(get:{person[keyPath:key] != nil},set:{person[keyPath:key]=$0 ? Day.today.id : nil}))
            if let d=person[keyPath:key] {
                DatePicker("Dương lịch",selection:Binding(get:{Day(d).date},set:{person[keyPath:key]=Day($0).safe.id}),in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
                Text("Âm lịch "+Day(d).lunar+" năm "+Day(d).yearName)
            }
        }
    }
    var body:some View {
        NavigationStack {
            Form {
                TextField("Họ tên",text:$person.name)
                Picker("Cha hoặc mẹ",selection:$person.parent){
                    Text("Gốc nhánh").tag(nil as UUID?)
                    ForEach(people.filter(allowed)){p in Text(p.name).tag(Optional(p.id))}
                }
                field("Ngày sinh",\.birthday)
                field("Ngày mất",\.memorial)
                Button("Lưu"){finish(person);dismiss()}.disabled(person.name.trimmingCharacters(in:.whitespaces).isEmpty)
                if people.contains(where:{$0.id==person.id}) {Button("Xóa",role:.destructive){remove=true}}
            }.navigationTitle("Thành viên").confirmationDialog("Xóa khỏi gia phả? Lịch đã tạo vẫn được giữ.",isPresented:$remove,titleVisibility:.visible){
                Button("Xóa thành viên",role:.destructive){finish(nil);dismiss()}
            }
        }
    }
}
private struct KinFile:FileDocument {
    static var readableContentTypes:[UTType]{[.json]}
    var bytes:Data
    init(bytes:Data){self.bytes=bytes}
    init(configuration:ReadConfiguration)throws{bytes=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:bytes)}
}
