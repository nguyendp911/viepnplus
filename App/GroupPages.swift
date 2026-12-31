import AVFoundation
import CoreImage.CIFilterBuiltins
import SwiftUI

private func ago(_ date:Date?)->String {
    guard let date=date else{return "Chưa lần nào"}
    let s=max(0,Int(Date().timeIntervalSince(date)))
    if s<90 {return "Vừa xong"}
    if s<3600 {return "\(s/60) phút trước"}
    if s<86400 {return "\(s/3600) giờ trước"}
    return "\(s/86400) ngày trước"
}

/// The row that leads here from the lists of tools.
struct GroupDoor:View {
    @ObservedObject private var group=FamilyGroup.shared
    var body:some View {
        NavigationLink {GroupPage().toolbar(.visible,for:.navigationBar)} label:{
            HStack(spacing:8) {
                ArtRow(art:"Rings",title:"Nhóm gia đình",subtitle:group.linked ? "\(max(1,group.members.count)) người · cập nhật "+ago(group.last).lowercased():"Nối máy cả nhà: gia phả, ngày giỗ, ảnh, lời kể")
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
            }.contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier("group.open")
    }
}
/// Under the guide of the time capsule.
struct GroupHint:View {
    @ObservedObject private var group=FamilyGroup.shared
    var body:some View {
        if group.linked {
            Notice("Máy này đang trong Nhóm gia đình, lời chúc của cả nhóm tự về hộp. Chỉ cần gửi tệp cho người chưa vào nhóm.")
        } else {
            NavigationLink {GroupPage()} label:{Label("Không muốn gửi tệp? Nối máy cả nhà",systemImage:"person.2.wave.2.fill")}.buttonStyle(SoftAction(wide:true))
        }
    }
}
/// In the details of one day.
struct GroupDayToggle:View {
    @Binding var item:Reminder
    @ObservedObject private var group=FamilyGroup.shared
    var body:some View {
        if group.linked && FamilyGroup.shares("lich") {
            Section {
                Toggle("Chia sẻ với gia đình",isOn:Binding(get:{GroupDay.shared(item)},set:{item.family=$0})).accessibilityIdentifier("group.day")
            } header:{PartTitle("Nhóm gia đình")} footer:{Text("Cả nhóm thấy tên, ngày, ghi chú và ảnh. Thông báo, báo thức và số tiền vẫn riêng trên máy bạn. Tắt mục bạn đã gửi thì mục đó cũng rời khỏi máy người nhà.")}
        }
    }
}
/// In the details of one memory.
struct GroupPhotoToggle:View {
    @Binding var item:TreePhoto
    let files:AlbumFiles
    @ObservedObject private var group=FamilyGroup.shared
    private var heavy:Bool {
        guard let url=files.movieURL(item) else{return false}
        return ((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0)>GroupPhotoSource.limit
    }
    var body:some View {
        if group.linked {
            Toggle("Chia sẻ với gia đình",isOn:Binding(get:{item.family==true},set:{item.family=$0 ? true:nil})).disabled(heavy)
            if heavy {Text("Video dài quá 100 MB chưa chia sẻ được.").font(.footnote).foregroundStyle(Porcelain.quiet)}
        }
    }
}

struct GroupPage:View {
    @ObservedObject private var group:FamilyGroup
    private let sample:KinGraph?
    @State private var tree=KinGraph.empty
    @State private var scanning=false
    @State private var found:GroupLink?
    @State private var pasting=false
    @State private var typed=""
    @State private var making=false
    @State private var inviting=false
    @State private var choosing=false
    @State private var naming=false
    @State private var name=""
    @State private var removing:GroupMember?
    @State private var leaving=false
    @State private var closing=false
    @State private var working=false
    @State private var problem=""
    init(group:FamilyGroup?=nil,sample:KinGraph?=nil) {
        _group=ObservedObject(wrappedValue:group ?? .shared)
        self.sample=sample
    }
    private var mine:Kin? {group.people[group.me]?.kin.flatMap{tree.byID[$0]}}
    private func act(_ work:@escaping () async throws->Void) {
        working=true;problem=""
        Task {
            defer{working=false}
            do {try await work()} catch {problem=error.localizedDescription}
        }
    }

    // MARK: Before
    private func step(_ n:Int,_ title:String,_ text:String)->some View {
        HStack(alignment:.top,spacing:11) {
            Text(String(n)).font(.footnote.bold()).foregroundStyle(.white).frame(width:24,height:24).background(vermilion,in:Circle())
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(Porcelain.quiet).fixedSize(horizontal:false,vertical:true)
            }
        }.accessibilityElement(children:.combine)
    }
    @ViewBuilder private var before:some View {
        ToolHero("Rings","Cả nhà chung một nhóm","Gia phả, ngày giỗ, lời chúc, lời kể và ảnh bạn chọn tự hiện trên máy của người nhà.").bareRow()
        if !group.trouble.isEmpty {Notice(group.trouble,warning:true).bareRow()}
        Section {
            Button("Quét mã mời",systemImage:"qrcode.viewfinder"){scanning=true}.buttonStyle(SolidAction()).cardRow().accessibilityIdentifier("group.scan")
            Button("Dán liên kết mời",systemImage:"doc.on.clipboard"){typed="";pasting=true}.buttonStyle(SoftAction(wide:true)).cardRow().accessibilityIdentifier("group.paste")
        } header:{PartTitle("Có người mời bạn")}
        Section {
            VStack(alignment:.leading,spacing:15) {
                step(1,"Một người tạo nhóm","Người tạo là chủ nhóm, mời và quản lý mọi người ngay trong app.")
                step(2,"Mời người nhà","Cho quét mã QR, hoặc gửi liên kết qua Zalo. Mã có hạn ba ngày.")
                step(3,"Chọn mình trong gia phả","Từ đó lời chúc, lời kể ghi rõ là của ai.")
            }.padding(.vertical,6)
            Button("Tạo nhóm mới",systemImage:"plus"){making=true}.buttonStyle(SoftAction(tone:vermilion,wide:true)).cardRow().accessibilityIdentifier("group.make")
        } header:{PartTitle("Bắt đầu một nhóm")} footer:{Text("Mọi thứ được khóa trên máy bạn trước khi gửi đi. Máy chủ và người quản lý hosting không đọc được, chỉ máy trong nhóm mở được.")}
    }

    // MARK: Inside
    private func relation(_ p:Kin?)->String {
        guard let p=p,let mine=mine,p.id != mine.id else{return ""}
        let path=tree.route(mine,p)
        return path.count>1 && path.count<5 ? tree.summary(path):""
    }
    private func row(_ m:GroupMember)->some View {
        let person=group.people[m.id],kin=person?.kin.flatMap{tree.byID[$0]},own=m.id==group.me
        let detail=[own ? "Bạn":relation(kin),m.boss ? "Chủ nhóm":"",own ? "":ago(Date(timeIntervalSince1970:m.seen))].filter{!$0.isEmpty}
        return HStack(spacing:12) {
            KinPortrait(person:kin ?? Kin(name:group.name(m.id)),size:46,current:own)
            VStack(alignment:.leading,spacing:3) {
                Text(group.name(m.id)).font(.headline).lineLimit(1)
                Text(detail.joined(separator:" · ")).font(.subheadline).foregroundStyle(Porcelain.quiet).lineLimit(1)
            }
            Spacer(minLength:0)
            if own {
                Button("Đổi tên",systemImage:"pencil"){name=group.name(m.id);naming=true}.buttonStyle(RoundAction())
            } else if group.pass?.boss==true {
                Menu {Button("Mời ra khỏi nhóm",systemImage:"person.fill.xmark",role:.destructive){removing=m}} label:{
                    Image(systemName:"ellipsis").font(.body.weight(.semibold)).foregroundStyle(jadeText).frame(width:44,height:44).contentShape(Rectangle())
                }.accessibilityLabel("Tùy chọn cho "+group.name(m.id))
            }
        }
    }
    private func icon(_ kind:String)->String {
        ["gp":"tree.fill","lich":"calendar","hop":"gift.fill","ke":"waveform","anh":"photo.fill"][kind] ?? "person.fill.badge.plus"
    }
    private var used:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Đã dùng trên máy chủ").font(.subheadline)
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount:Int64(group.bytes),countStyle:.file)+" / "+ByteCountFormatter.string(fromByteCount:Int64(group.limit),countStyle:.binary)).font(.subheadline.monospacedDigit()).foregroundStyle(Porcelain.quiet)
            }
            ProgressView(value:min(1,group.bytes/max(1,group.limit))).tint(group.bytes>group.limit*0.9 ? .red:jadeText)
        }.padding(.vertical,4)
    }
    @ViewBuilder private var inside:some View {
        ToolHero("Rings","Nhóm gia đình",GroupLink.host(group.pass?.server ?? "")) {
            HStack(spacing:9) {
                FigureTile(value:"\(max(1,group.members.count)) người",caption:"Trong nhóm",icon:"person.2.fill")
                FigureTile(value:group.busy ? "Đang chạy":ago(group.last),caption:"Cập nhật",icon:"arrow.triangle.2.circlepath")
            }
        }.bareRow()
        if !group.trouble.isEmpty {Notice(group.trouble,warning:true).bareRow()}
        Section {
            ForEach(group.members){row($0)}
            if mine==nil && !tree.people.isEmpty {
                Button("Chọn mình trong gia phả",systemImage:"person.crop.circle.badge.questionmark"){choosing=true}.buttonStyle(SoftAction(tone:vermilion,wide:true)).cardRow().accessibilityIdentifier("group.me")
            }
            Button("Mời người nhà",systemImage:"qrcode"){inviting=true}.buttonStyle(SolidAction()).cardRow().accessibilityIdentifier("group.invite")
        } header:{PartTitle("Người trong nhóm")}
        if !group.news.isEmpty {
            Section {
                ForEach(group.news.prefix(6)){n in
                    HStack(spacing:12) {
                        Image(systemName:icon(n.kind)).foregroundStyle(jadeText).frame(width:28).accessibilityHidden(true)
                        VStack(alignment:.leading,spacing:2) {
                            Text(group.name(n.author)).fontWeight(.semibold)+Text(" "+n.words)
                            Text(ago(n.at)).font(.caption).foregroundStyle(Porcelain.quiet)
                        }.font(.subheadline)
                    }.accessibilityElement(children:.combine)
                }
            } header:{PartTitle("Mới từ gia đình")}
        }
        Section {
            NavigationLink {GroupPhotoPicker()} label:{ArtRow(art:"Frame",title:"Chọn ảnh chia sẻ",subtitle:"Chỉ ảnh bạn chọn mới gửi cho cả nhà")}.accessibilityIdentifier("group.photos")
            ForEach(FamilyGroup.kinds){GroupKindToggle(kind:$0)}
        } header:{PartTitle("Máy này chia sẻ")} footer:{Text("Tắt một mục thì máy này ngừng gửi và nhận mục đó, những gì đã có vẫn giữ nguyên.")}
        Section {
            if group.limit>0 {used}
            if group.pass?.boss==false {Button("Nhận quyền chủ nhóm",systemImage:"key.fill"){making=true}.buttonStyle(SoftAction(wide:true)).cardRow()}
            Button("Rời nhóm",systemImage:"rectangle.portrait.and.arrow.right",role:.destructive){leaving=true}.buttonStyle(SoftAction(tone:vermilion,wide:true)).cardRow().accessibilityIdentifier("group.leave")
            if group.pass?.boss==true {Button("Đóng nhóm và xóa khỏi máy chủ",systemImage:"trash",role:.destructive){closing=true}.buttonStyle(SoftAction(tone:vermilion,wide:true)).cardRow()}
        } header:{PartTitle("Máy chủ")} footer:{Text("Thông báo có thể tới trễ vì iPhone tự chọn lúc kiểm tra. Mở ứng dụng thì tin mới về ngay.")}
    }
    var body:some View {
        SlabForm {
            if !problem.isEmpty {Notice(problem,warning:true).bareRow()}
            if group.linked {inside} else {before}
        }
        .paper().navigationTitle("Nhóm gia đình").navigationBarTitleDisplayMode(.inline).disabled(working)
        .refreshable {await group.sync()}
        .task {await load()}
        .onReceive(NotificationCenter.default.publisher(for:.familyArrived)){n in if n.object as? String=="gp" {Task {await load()}}}
        .fullScreenCover(isPresented:$scanning,onDismiss:{
            // The question comes up only after the camera is gone.
            if let link=found {found=nil;group.pending=GroupOffer(link:link)}
        }){GroupScanner{found=$0;scanning=false}}
        .sheet(isPresented:$making){GroupEntry(link:nil)}
        .sheet(isPresented:$inviting){GroupInvite(group:group)}
        .sheet(isPresented:$choosing){
            NavigationStack {
                KinChooser(people:tree.people,title:"Bạn là ai?"){p in Task {await group.rename(group.name(group.me),kin:p.id)}}
                    .toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){choosing=false}}}
            }
        }
        .alert("Dán liên kết mời",isPresented:$pasting){
            TextField("https://…",text:$typed)
            Button("Tiếp tục"){if !group.open(typed) {problem="Đây không phải liên kết mời vào nhóm. Hãy chép lại cả tin nhắn có liên kết."}}
            Button("Hủy",role:.cancel){}
        }
        .alert("Tên của bạn trong nhóm",isPresented:$naming){
            TextField("Ví dụ: Mẹ Hà",text:$name)
            Button("Lưu"){Task {await group.rename(name,kin:group.people[group.me]?.kin)}}
            if !tree.people.isEmpty {Button("Chọn lại trong gia phả"){choosing=true}}
            Button("Hủy",role:.cancel){}
        }
        .confirmationDialog("Mời "+(removing.map{group.name($0.id)} ?? "")+" ra khỏi nhóm? Máy đó không nhận thêm gì nữa, những gì đã nhận vẫn còn trên máy họ.",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),titleVisibility:.visible,presenting:removing){m in
            Button("Mời ra khỏi nhóm",role:.destructive){act{try await group.kick(m.id)}}
        }
        .confirmationDialog("Rời nhóm? Dữ liệu trên máy này vẫn còn. Muốn vào lại cần một mã mời mới.",isPresented:$leaving,titleVisibility:.visible){
            Button("Rời nhóm",role:.destructive){act{try await group.leave(closing:false)}}
        }
        .confirmationDialog("Đóng nhóm cho tất cả mọi người? Máy chủ xóa hết dữ liệu chung. Máy của từng người vẫn giữ những gì đã nhận.",isPresented:$closing,titleVisibility:.visible){
            Button("Đóng nhóm",role:.destructive){act{try await group.leave(closing:true)}}
        }
    }
    private func load() async {
        if let sample=sample {tree=sample;return}
        if let graph=try? await Task.detached(operation:{try KinStorage.load()}).value {tree=graph}
    }
}
private struct GroupKindToggle:View {
    let kind:FamilyGroup.Kind
    @AppStorage private var on:Bool
    init(kind:FamilyGroup.Kind) {
        self.kind=kind
        _on=AppStorage(wrappedValue:true,FamilyGroup.shareKey(kind.id))
    }
    var body:some View {
        Toggle(isOn:$on){ArtRow(art:kind.art,title:kind.title,subtitle:kind.note)}
            .onChange(of:on){_,_ in FamilyGroup.shared.nudge()}
    }
}

/// The question before joining or making a group: where, under which name, and what will be shared.
struct GroupEntry:View {
    /// Nothing means a new group, or the owner taking the role back.
    let link:GroupLink?
    @ObservedObject private var group=FamilyGroup.shared
    @Environment(\.dismiss) private var dismiss
    @AppStorage(CapsuleStore.nameKey) private var known=""
    @State private var name=""
    @State private var server=GroupLink.home
    @State private var code=""
    /// Only when the server already has an owner and this phone does not know the code.
    @State private var asking=false
    @State private var working=false
    @State private var problem=""
    private var making:Bool {if case .invite?=link {return false};return true}
    private var claiming:Bool {making && group.linked}
    private var typed:String? {
        let plain=code.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        return plain.count==32 ? plain:nil
    }
    private var ready:Bool {
        if working || (!claiming && name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) {return false}
        return link != nil || ((claiming || GroupLink.server(server) != nil) && (!asking || typed != nil))
    }
    private var place:String {
        switch link {
        case .owner(let s,_)?:return GroupLink.host(s)
        case .invite(let s,_,_)?:return GroupLink.host(s)
        case nil:return ""
        }
    }
    private var title:String {claiming ? "Nhận quyền chủ nhóm":making ? "Tạo nhóm gia đình":"Vào nhóm gia đình"}
    private func go() {
        working=true;problem=""
        Task {
            defer{working=false}
            do {
                if let link=link {try await group.accept(link,name:name)}
                else if claiming {try await group.claim(typed)}
                else if let server=GroupLink.server(server) {try await group.create(server,code:typed,name:name)}
                Feel.done()
                dismiss()
            } catch {
                if link==nil,error as? GroupTrouble == .owner {asking=true}
                problem=error.localizedDescription
            }
        }
    }
    var body:some View {
        NavigationStack {
            SlabForm {
                ToolHero("Rings",title,claiming ? "Dành cho người giữ hosting khi đổi máy hoặc cài lại app.":making ? "Bạn sẽ là chủ nhóm, mời và quản lý mọi người ngay trong app.":"Dữ liệu chung nằm tại "+place+".").bareRow()
                if !problem.isEmpty {Notice(problem,warning:true).bareRow()}
                if asking {
                    Section {
                        TextField("Mã chủ",text:$code).textInputAutocapitalization(.never).autocorrectionDisabled().font(.body.monospaced()).accessibilityIdentifier("group.code")
                    } header:{PartTitle("Mã chủ của máy chủ")} footer:{Text("Chỉ cần khi đổi máy hoặc cài lại app. Mã gồm 32 chữ và số, ở dòng owner trong tệp config.php trên hosting.")}
                }
                if !claiming {
                    Section {
                        TextField("Ví dụ: Mẹ Hà, Minh An",text:$name).textContentType(.name).accessibilityIdentifier("group.name")
                    } header:{PartTitle("Người nhà gọi bạn là")}
                    Section {
                        ForEach(FamilyGroup.kinds){GroupKindToggle(kind:$0)}
                    } header:{PartTitle("Chia sẻ với cả nhóm")} footer:{Text("Ảnh trong album không tự gửi đi, bạn chọn từng ảnh sau. Nếu hai máy đã có gia phả riêng, người trùng tên và ngày sinh được ghép làm một, không ai bị xóa.")}
                }
                if link==nil && !claiming {
                    Section {
                        TextField("Địa chỉ máy chủ",text:$server).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("group.server")
                    } header:{PartTitle("Máy chủ của gia đình")}
                }
                Button {go()} label:{if working {ProgressView().tint(.white)} else {Text(claiming ? "Nhận quyền":making ? "Tạo nhóm":"Vào nhóm")}}
                    .buttonStyle(SolidAction()).disabled(!ready).bareRow(8).accessibilityIdentifier("group.go")
            }
            .paper().navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}.disabled(working)}}
            .interactiveDismissDisabled(working)
            .onAppear{if name.isEmpty {name=known}}
        }
    }
}

/// QR code and link for one more phone.
struct GroupInvite:View {
    let group:FamilyGroup
    var ready:(link:GroupLink,until:Date)?
    @Environment(\.dismiss) private var dismiss
    @State private var made:(link:GroupLink,until:Date)?
    @State private var picture:UIImage?
    @State private var problem=""
    @State private var note=""
    static func draw(_ text:String)->UIImage? {
        let filter=CIFilter.qrCodeGenerator()
        filter.message=Data(text.utf8);filter.correctionLevel="M"
        guard let small=filter.outputImage?.transformed(by:CGAffineTransform(scaleX:12,y:12)),let image=CIContext().createCGImage(small,from:small.extent) else{return nil}
        return UIImage(cgImage:image)
    }
    private func make() async {
        problem="";note=""
        do {
            let new:(link:GroupLink,until:Date)
            if let ready=ready {new=ready} else {new=try await group.invite()}
            picture=Self.draw(new.link.web)
            made=new
        } catch {problem=error.localizedDescription}
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    Text("Mời người nhà").font(titleFace(27))
                    Text("Trên máy người nhà, mở ViePN Plus, vào Nhóm gia đình rồi quét mã này. Camera của iPhone cũng quét được.")
                        .font(.subheadline).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)
                    ZStack {
                        RoundedRectangle(cornerRadius:26,style:.continuous).fill(.white)
                        if let picture=picture {
                            Image(uiImage:picture).interpolation(.none).resizable().scaledToFit().padding(20).accessibilityLabel("Mã QR mời vào nhóm").accessibilityIdentifier("group.qr")
                        } else if problem.isEmpty {ProgressView().tint(.black)}
                        else {Image(systemName:"wifi.exclamationmark").font(.largeTitle).foregroundStyle(.gray)}
                    }.frame(width:290,height:290).shadow(color:.black.opacity(0.14),radius:14,y:6)
                    if !problem.isEmpty {
                        Notice(problem,warning:true)
                        Button("Thử lại"){Task {await make()}}.buttonStyle(SoftAction(wide:true))
                    }
                    if !note.isEmpty {Notice(note)}
                    if let made=made {
                        Text("Dùng được đến "+Day(made.until).label+", tối đa 30 máy.").font(.subheadline.weight(.medium))
                        ShareLink(item:"Mời cả nhà vào nhóm gia đình trên ViePN Plus: "+made.link.web){Label("Gửi liên kết qua Zalo, Tin nhắn",systemImage:"square.and.arrow.up")}.buttonStyle(SolidAction())
                        Button("Hủy mọi mã đã mời",role:.destructive){
                            Task {do {try await group.uninvite();picture=nil;self.made=nil;note="Đã hủy. Các mã và liên kết cũ không dùng được nữa.";problem=""} catch {problem=error.localizedDescription}}
                        }.buttonStyle(SoftAction(tone:.red,wide:true))
                        Text("Ai có mã đều vào được nhóm và xem được dữ liệu chung. Chỉ gửi cho người nhà.").font(.footnote).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)
                    } else if !note.isEmpty {
                        Button("Tạo mã mới"){Task {await make()}}.buttonStyle(SolidAction())
                    }
                }.pageEdge()
            }.paper().navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button("Xong"){dismiss()}}}
            .task {await make()}
        }
    }
}

/// Which pictures of the album the family may see.
struct GroupPhotoPicker:View {
    var files=AlbumFiles()
    @State private var items=[TreePhoto]()
    @State private var chosen=Set<UUID>()
    @State private var loaded=false
    @State private var saving=false
    @State private var problem=""
    @Environment(\.dismiss) private var dismiss
    private var before:Set<UUID> {Set(items.filter{$0.family==true}.map(\.id))}
    private func load() async {
        do {
            items=try await files.list().0.sorted{a,b in a.day==b.day ? a.stamp>b.stamp:a.day>b.day}
            chosen=before
        } catch {problem=error.localizedDescription}
        loaded=true
    }
    private func heavy(_ p:TreePhoto)->Bool {
        guard let url=files.movieURL(p) else{return false}
        return ((try? url.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0)>GroupPhotoSource.limit
    }
    private func save() {
        saving=true
        let old=before
        Task {
            defer{saving=false}
            do {
                for var p in items where chosen.contains(p.id) != old.contains(p.id) {
                    p.family=chosen.contains(p.id) ? true:nil
                    try await files.update(p)
                }
                FamilyGroup.shared.nudge()
                dismiss()
            } catch {problem=error.localizedDescription}
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Chạm để chọn. Ảnh có dấu tích sẽ hiện trong album của cả nhà, kèm ngày và lời ghi. Nơi chụp không được gửi đi.").font(.subheadline).foregroundStyle(Porcelain.quiet)
                if !problem.isEmpty {Notice(problem,warning:true)}
                if loaded && items.isEmpty {EmptyHint(art:"Frame",title:"Album chưa có ảnh",note:"Thêm ảnh trong Album Timeline rồi quay lại đây.")}
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:3),spacing:6) {
                    ForEach(items){p in
                        let on=chosen.contains(p.id)
                        Button {
                            if on {chosen.remove(p.id)} else if heavy(p) {problem="Video này dài quá 100 MB, chưa chia sẻ được."} else {chosen.insert(p.id)}
                        } label:{
                            Color.clear.aspectRatio(1,contentMode:.fit).overlay{MemoryImage(photo:p,files:files)}.clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
                                .overlay{if on {RoundedRectangle(cornerRadius:12,style:.continuous).strokeBorder(vermilion,lineWidth:3)}}
                                .overlay(alignment:.topTrailing){
                                    Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white,on ? vermilion:.white.opacity(0.7)).shadow(radius:2).padding(6)
                                }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(p.caption.isEmpty ? "Ảnh ngày "+Day(p.day).label:p.caption).accessibilityAddTraits(on ? .isSelected:[])
                    }
                }
            }.pageEdge()
        }.paper().navigationTitle(chosen.isEmpty ? "Chọn ảnh chia sẻ":"Đã chọn \(chosen.count)").navigationBarTitleDisplayMode(.inline)
        .toolbar{ToolbarItem(placement:.confirmationAction){Button("Lưu"){save()}.disabled(saving || chosen==before)}}
        .task {if !loaded {await load()}}
    }
}

/// The camera, looking only for an invitation.
struct GroupScanner:View {
    let found:(GroupLink)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var state=0
    @State private var hint=""
    var body:some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if state==1 {
                GroupCamera{text in
                    if let link=GroupLink.read(text) {Feel.done();found(link)} else {hint="Mã này không phải mã mời vào nhóm."}
                }.ignoresSafeArea()
                RoundedRectangle(cornerRadius:30,style:.continuous).stroke(wheat,lineWidth:3).frame(width:255,height:255).accessibilityHidden(true)
            } else if state==2 {
                VStack(spacing:14) {
                    Image(systemName:"camera.fill").font(.largeTitle)
                    Text("Chưa có quyền dùng camera").font(titleFace(22))
                    Text("Bật Camera cho ViePN Plus trong Cài đặt, hoặc quay lại và dán liên kết mời.").font(.subheadline).multilineTextAlignment(.center)
                    Button("Mở Cài đặt"){if let url=URL(string:UIApplication.openSettingsURLString) {UIApplication.shared.open(url)}}.buttonStyle(SoftAction())
                }.foregroundStyle(.white).padding(30)
            }
            VStack {
                HStack {
                    Spacer()
                    Button {dismiss()} label:{Image(systemName:"xmark").font(.headline).foregroundStyle(.white).frame(width:44,height:44).floating(.black.opacity(0.4),in:Circle())}.accessibilityLabel("Đóng")
                }
                Spacer()
                if state==1 {
                    Text(hint.isEmpty ? "Đưa mã QR mời vào khung":hint).font(.headline).foregroundStyle(.white).padding(.horizontal,18).padding(.vertical,11).background(.black.opacity(0.6),in:Capsule())
                }
            }.padding(18)
        }.task {state=await AVCaptureDevice.requestAccess(for:.video) ? 1:2}
    }
}
private struct GroupCamera:UIViewRepresentable {
    let read:(String)->Void
    final class Preview:UIView {
        override class var layerClass:AnyClass {AVCaptureVideoPreviewLayer.self}
        var layerView:AVCaptureVideoPreviewLayer? {layer as? AVCaptureVideoPreviewLayer}
    }
    final class Eye:NSObject,AVCaptureMetadataOutputObjectsDelegate {
        let session=AVCaptureSession()
        let line=DispatchQueue(label:"vn.nguyendp911.viepnplus.quet")
        var read:(String)->Void
        private var last=""
        init(_ read:@escaping (String)->Void) {self.read=read}
        func start() {
            guard let camera=AVCaptureDevice.default(for:.video),let input=try? AVCaptureDeviceInput(device:camera),session.canAddInput(input) else{return}
            session.addInput(input)
            let output=AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else{return}
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self,queue:.main)
            if output.availableMetadataObjectTypes.contains(.qr) {output.metadataObjectTypes=[.qr]}
            let session=session
            line.async{session.startRunning()}
        }
        func stop() {
            let session=session
            line.async{session.stopRunning()}
        }
        func metadataOutput(_ output:AVCaptureMetadataOutput,didOutput objects:[AVMetadataObject],from connection:AVCaptureConnection) {
            guard let text=(objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue,text != last else{return}
            last=text
            read(text)
        }
    }
    func makeCoordinator()->Eye {Eye(read)}
    func makeUIView(context:Context)->Preview {
        let v=Preview()
        v.layerView?.session=context.coordinator.session
        v.layerView?.videoGravity = .resizeAspectFill
        context.coordinator.start()
        return v
    }
    func updateUIView(_ view:Preview,context:Context) {context.coordinator.read=read}
    static func dismantleUIView(_ view:Preview,coordinator:Eye) {coordinator.stop()}
}
