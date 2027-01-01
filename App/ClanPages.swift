import CoreLocation
import MapKit
import SwiftUI

/// How much of something is there, sunk into an ivory card.
struct PartBar:View {
    let part:Double
    var body:some View {
        GeometryReader {g in
            ZStack(alignment:.leading) {
                Capsule().fill(Porcelain.well.shadow(.inner(color:.black.opacity(0.22),radius:2,y:1.5)))
                if part>0 {Capsule().fill(LinearGradient(colors:[Porcelain.live.opacity(0.82),Porcelain.live],startPoint:.top,endPoint:.bottom)).frame(width:max(10,g.size.width*min(1,part)))}
            }
        }.frame(height:10).accessibilityHidden(true)
    }
}

// MARK: The purse of the clan

struct ClanFunds:View {
    @StateObject private var store:ShelfStore<ClanBook>
    @State private var making=false
    init(sample:ClanBook?=nil) {_store=StateObject(wrappedValue:ShelfStore(sample))}
    /// The nearest end first, then the newest.
    private static func ordered(_ funds:[ClanFund])->[ClanFund] {
        funds.sorted{a,b in
            let x=a.due ?? Int.max,y=b.due ?? Int.max
            return x==y ? a.made>b.made:x<y
        }
    }
    private func card(_ f:ClanFund)->some View {
        NavigationLink {FundPage(store:store,id:f.id)} label:{
            VStack(alignment:.leading,spacing:11) {
                HStack(spacing:13) {
                    PrintMark(ClanFund.art[f.kind],56)
                    VStack(alignment:.leading,spacing:3) {
                        Text(f.name).font(.headline).foregroundStyle(.primary).multilineTextAlignment(.leading)
                        Text(f.due.map{"Hạn \(Day($0).label) · \(daysAway($0))"} ?? ClanFund.kinds[f.kind]).font(.subheadline).foregroundStyle(Porcelain.quiet)
                    }
                    Spacer(minLength:4)
                    Image(systemName:"chevron.right").font(.footnote.bold()).foregroundStyle(Porcelain.quiet)
                }
                PartBar(part:f.part)
                HStack {
                    Text("Đã thu \(shortDong(f.collected))")
                    Spacer()
                    Text(f.members.isEmpty ? "Chưa có ai":f.waiting==0 ? "Đã đủ":"Còn \(shortDong(f.waiting))").fontWeight(.semibold).foregroundStyle(f.waiting==0 && !f.members.isEmpty ? Porcelain.live:Porcelain.ink(jadeText))
                }.font(.subheadline).monospacedDigit().foregroundStyle(Porcelain.quiet)
            }.tile(16)
        }.buttonStyle(PressDepth())
    }
    var body:some View {
        let funds=Self.ordered(store.value.funds)
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                ToolHero("Pouch","Quỹ họ","Ai đã góp, ai còn thiếu, đã chi gì. Gửi cả họ xem bằng một bảng.") {
                    HStack(spacing:9) {
                        FigureTile(value:shortDong(funds.map(\.collected).reduce(0,+)),caption:"Đã thu",icon:"tray.and.arrow.down.fill")
                        FigureTile(value:shortDong(funds.map(\.waiting).reduce(0,+)),caption:"Còn chờ góp",icon:"hourglass")
                    }
                }
                if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                Button("Lập quỹ mới",systemImage:"plus"){making=true}.buttonStyle(SolidAction()).disabled(!store.readable).accessibilityIdentifier("fund.new")
                if funds.isEmpty {EmptyHint(art:"Ancestor",title:"Chưa có quỹ nào",note:"Lập một quỹ cho giỗ họ, góp Tết hay sửa nhà thờ, rồi thêm người góp từ gia phả.").tile()}
                ForEach(funds){card($0)}
                Text("ViePN chỉ ghi sổ, không giữ và không chuyển tiền.").font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity).multilineTextAlignment(.center)
            }.pageEdge()
        }.paper().pageTitle("Quỹ họ")
        .sheet(isPresented:$making){FundEditor(store:store,old:nil)}
    }
}
private struct FundEditor:View {
    @ObservedObject var store:ShelfStore<ClanBook>
    let old:ClanFund?
    @Environment(\.dismiss) private var dismiss
    @State private var fund:ClanFund
    @State private var hasDue:Bool
    init(store:ShelfStore<ClanBook>,old:ClanFund?) {
        self.store=store;self.old=old
        let today=Day.today
        _fund=State(initialValue:old ?? ClanFund(name:"Giỗ họ "+String(today.y),kind:0,due:today.id+30,made:today.id))
        _hasDue=State(initialValue:old==nil || old?.due != nil)
    }
    private func save() {
        var f=fund
        f.name=String(f.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
        if !hasDue {f.due=nil}
        let ok=store.edit{b in
            if let i=b.funds.firstIndex(where:{$0.id==f.id}) {
                // Only the head of the book is edited here.
                b.funds[i].name=f.name;b.funds[i].kind=f.kind;b.funds[i].share=f.share;b.funds[i].due=f.due;b.funds[i].how=f.how
            } else {b.funds.append(f)}
        }
        if ok {dismiss()}
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Quỹ cho việc gì") {
                        TextField("Tên quỹ",text:$fund.name).accessibilityIdentifier("fund.name")
                        FlowRow(gap:8) {
                            ForEach(ClanFund.kinds.indices,id:\.self){i in
                                Button {
                                    // A name nobody touched follows the kind.
                                    if ClanFund.kinds.contains(where:{fund.name==$0+" "+String(Day.today.y)}) {fund.name=ClanFund.kinds[i]+" "+String(Day.today.y)}
                                    fund.kind=i;Feel.tick()
                                } label:{
                                    Text(ClanFund.kinds[i]).font(.subheadline.weight(.semibold)).foregroundStyle(fund.kind==i ? Color.white:Color.primary).padding(.horizontal,13).frame(minHeight:38).keyFace(fund.kind==i,radius:19)
                                }.buttonStyle(PressDepth()).accessibilityAddTraits(fund.kind==i ? .isSelected:[])
                            }
                        }
                    }
                    SlabSection("Mức góp một suất",note:"Mỗi nhà có thể góp nhiều suất, chỉnh riêng ở từng người.") {
                        DongField(hint:"Số tiền",value:$fund.share,quick:[200_000,300_000,500_000,1_000_000,2_000_000])
                    }
                    SlabSection("Hạn góp") {
                        Toggle("Có ngày hạn",isOn:$hasDue)
                        if hasDue {
                            DatePicker("Ngày",selection:Binding(get:{Day(fund.due ?? Day.today.id+30).date},set:{fund.due=Day($0).id}),displayedComponents:.date)
                            Text("Âm lịch \(Day(fund.due ?? Day.today.id+30).lunar)").font(.subheadline).foregroundStyle(Porcelain.quiet)
                        }
                    }
                    SlabSection("Cách góp",note:"Viết sao cho cả họ hiểu, ví dụ đưa cho ai. Dòng này nằm trong bảng gửi đi.") {
                        TextField("Gửi bác trưởng họ",text:Binding(get:{fund.how ?? ""},set:{fund.how=$0.isEmpty ? nil:String($0.prefix(300))}),axis:.vertical).lineLimit(2...5)
                    }
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    Button(old==nil ? "Lập quỹ":"Lưu",action:save).buttonStyle(SolidAction()).disabled(fund.name.trimmingCharacters(in:.whitespaces).isEmpty || fund.share==0).accessibilityIdentifier("fund.save")
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(old==nil ? "Quỹ mới":"Sửa quỹ")
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }
    }
}
struct FundPage:View {
    @ObservedObject var store:ShelfStore<ClanBook>
    let id:UUID
    @EnvironmentObject private var book:Book
    @Environment(\.dismiss) private var dismiss
    private enum Panel:Identifiable {
        case edit,people,member(FundMember),cost
        var id:String {switch self {case .edit:return "edit";case .people:return "people";case .cost:return "cost";case .member(let m):return m.id.uuidString}}
    }
    @State private var panel:Panel?
    @State private var deleting=false
    private var fund:ClanFund? {store.value.funds.first{$0.id==id}}
    private func change(_ edit:(inout ClanFund)->Void) {
        store.edit{b in if let i=b.funds.firstIndex(where:{$0.id==id}) {edit(&b.funds[i])}}
    }
    private func words(_ m:FundMember,_ f:ClanFund)->String {
        if f.done(m) {
            guard let day=m.paidOn else{return "Đã góp"}
            return "Đã góp "+Day(day).label
        }
        if m.paid>0 {return "Còn "+dong(f.missing(m))}
        return m.shares>1 ? "\(m.shares) suất, chưa góp":"Chưa góp"
    }
    private func member(_ m:FundMember,_ f:ClanFund)->some View {
        let done=f.done(m)
        return Button {panel = .member(m)} label:{
            HStack(spacing:12) {
                Image(systemName:done ? "checkmark.circle.fill":m.paid>0 ? "circle.lefthalf.filled":"circle").font(.title2).foregroundStyle(done ? Porcelain.live:Porcelain.quiet)
                VStack(alignment:.leading,spacing:2) {
                    Text(m.name).font(.headline).foregroundStyle(.primary)
                    Text(words(m,f)).font(.subheadline).foregroundStyle(Porcelain.quiet)
                }
                Spacer(minLength:6)
                Text(shortDong(done ? m.paid:f.owed(m))).font(.headline).monospacedDigit().foregroundStyle(done ? Porcelain.live:jadeText)
            }.frame(minHeight:42).contentShape(Rectangle())
        }.buttonStyle(.plain).contextMenu {
            if !done {Button("Đã góp đủ",systemImage:"checkmark"){pay(m,f)}}
            Button("Bỏ khỏi quỹ",systemImage:"trash",role:.destructive){change{$0.members.removeAll{$0.id==m.id}}}
        }.accessibilityIdentifier("fund.member")
    }
    private func pay(_ m:FundMember,_ f:ClanFund) {
        change{x in if let i=x.members.firstIndex(where:{$0.id==m.id}) {x.members[i].paid=f.owed(m);x.members[i].paidOn=Day.today.id}}
        Feel.done()
    }
    private func picture(_ f:ClanFund)->SheetPicture {SheetPicture{try SheetPicture.jpeg(FundSheet(fund:f).frame(width:390),scale:2.5)}}
    var body:some View {
        ScrollView {
            if let f=fund {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:14) {
                        HStack(spacing:14) {
                            PrintMark(ClanFund.art[f.kind],70)
                            VStack(alignment:.leading,spacing:4) {
                                Text(f.name).font(titleFace(24))
                                Text(f.due.map{"Hạn \(Day($0).label), \(daysAway($0))"} ?? ClanFund.kinds[f.kind]).font(.subheadline).opacity(0.88)
                            }
                            Spacer(minLength:0)
                        }
                        Groove(part:f.part)
                        HStack(alignment:.firstTextBaseline) {
                            Text(dong(f.collected)).font(.title3.bold())
                            Spacer()
                            Text("trên "+dong(f.goal)).font(.subheadline).opacity(0.88)
                        }.monospacedDigit()
                        HStack(spacing:9) {
                            FigureTile(value:"\(f.members.filter(f.done).count)/\(f.members.count)",caption:"Người đã góp",icon:"person.2.fill")
                            FigureTile(value:shortDong(f.left),caption:"Còn trong quỹ",icon:"bag.fill")
                        }
                    }.foregroundStyle(.white).padding(18).jadeCard(24)
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    SlabSection("Người góp",note:f.members.isEmpty ? "":"Chạm một người để ghi tiền. Nhấn giữ để đánh dấu đã góp đủ.") {
                        ForEach(f.sorted){m in member(m,f);Divider()}
                        Button("Thêm người góp",systemImage:"person.badge.plus"){panel = .people}.buttonStyle(SoftAction(wide:true)).accessibilityIdentifier("fund.people")
                    }
                    SlabSection("Khoản chi") {
                        ForEach(f.costs.sorted{$0.day>$1.day}){c in
                            HStack {
                                VStack(alignment:.leading,spacing:2) {
                                    Text(c.title).font(.headline)
                                    Text(Day(c.day).label).font(.subheadline).foregroundStyle(Porcelain.quiet)
                                }
                                Spacer(minLength:6)
                                Text("−"+shortDong(c.amount)).font(.headline).monospacedDigit().foregroundStyle(Porcelain.red)
                            }.contentShape(Rectangle()).contextMenu{Button("Xóa khoản chi",systemImage:"trash",role:.destructive){change{$0.costs.removeAll{$0.id==c.id}}}}
                            Divider()
                        }
                        Button("Ghi khoản chi",systemImage:"minus.circle"){panel = .cost}.buttonStyle(SoftAction(wide:true))
                    }
                    VStack(spacing:11) {
                        ShareLink(item:picture(f),preview:SharePreview(f.name)){Label("Gửi bảng cho cả họ",systemImage:"paperplane.fill")}.buttonStyle(SolidAction()).accessibilityIdentifier("fund.send")
                        HStack(spacing:10) {
                            ShareLink(item:f.message()){Label("Gửi dạng chữ",systemImage:"text.alignleft")}.buttonStyle(SoftAction(wide:true))
                            if let due=f.due,due>=Day.today.id {
                                Button("Nhắc trước hạn",systemImage:"bell.badge"){book.edit=Reminder(start:max(Day.today.id,due-3),title:"Nhắc góp: "+f.name,hour:8,alerts:[0],category:7)}.buttonStyle(SoftAction(wide:true))
                            }
                        }
                        Button("Lập quỹ như thế này cho lần sau",systemImage:"arrow.triangle.2.circlepath"){
                            if store.edit({$0.funds.append(f.again(Day.today.id))}) {Feel.done();dismiss()}
                        }.buttonStyle(SoftAction(wide:true)).disabled(f.members.isEmpty)
                    }
                }.pageEdge()
            }
        }.paper().pageTitle("Quỹ họ")
        .toolbar {
            ToolbarItem(placement:.primaryAction) {
                Menu {
                    Button("Sửa quỹ",systemImage:"pencil"){panel = .edit}
                    Button("Xóa quỹ",systemImage:"trash",role:.destructive){deleting=true}
                } label:{Label("Tùy chọn",systemImage:"ellipsis.circle")}
            }
        }
        .confirmationDialog("Xóa quỹ này cùng danh sách góp?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Xóa quỹ",role:.destructive){if store.edit({$0.funds.removeAll{$0.id==id}}) {dismiss()}}
        }
        .sheet(item:$panel) {p in
            switch p {
            case .edit:if let f=fund {FundEditor(store:store,old:f)}
            case .people:FundPeople(known:fund?.members ?? []){list in change{$0.members+=list}}
            case .member(let m):
                if let f=fund {
                    MemberEditor(fund:f,member:m){next in change{x in if let i=x.members.firstIndex(where:{$0.id==next.id}) {x.members[i]=next}}}
                }
            case .cost:CostEditor{c in change{$0.costs.append(c)}}
            }
        }
    }
}
struct FundPeople:View {
    let known:[FundMember]
    let add:([FundMember])->Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var kin=KinStore()
    @State private var chosen=Set<UUID>()
    @State private var typed=""
    @State private var extra=[String]()
    private var people:[Kin] {
        let ids=Set(known.compactMap(\.kin)),now=Day.today.y
        var list=[Kin]()
        for p in kin.graph.people where p.memorial==nil && !p.name.isEmpty && !ids.contains(p.id) {
            if let day=p.birthday,now-Day(day).y<16 {continue}
            list.append(p)
        }
        return list
    }
    private func keep() {
        let text=String(typed.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
        typed=""
        if !text.isEmpty && !extra.contains(text) {extra.append(text)}
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Ghi tên") {
                        HStack(spacing:9) {
                            TextField("Nhà bác Cả",text:$typed).submitLabel(.done).onSubmit(keep).accessibilityIdentifier("fund.typed")
                            Button("Thêm",systemImage:"plus",action:keep).buttonStyle(RoundAction(solid:true)).disabled(typed.trimmingCharacters(in:.whitespaces).isEmpty).accessibilityIdentifier("fund.typed.add")
                        }
                        if !extra.isEmpty {
                            FlowRow(gap:8) {
                                ForEach(extra,id:\.self){n in
                                    Button {extra.removeAll{$0==n}} label:{
                                        HStack(spacing:6) {Text(n);Image(systemName:"xmark").font(.caption.bold())}.font(.subheadline.weight(.semibold)).foregroundStyle(.white).padding(.horizontal,12).frame(minHeight:36).keyFace(true,radius:18)
                                    }.buttonStyle(PressDepth()).accessibilityLabel("Bỏ "+n)
                                }
                            }
                        }
                    }
                    if !people.isEmpty {
                        SlabSection("Từ gia phả") {
                            ForEach(people){p in
                                Button {if !chosen.insert(p.id).inserted {chosen.remove(p.id)};Feel.tick()} label:{
                                    HStack(spacing:12) {
                                        KinPortrait(person:p,size:40)
                                        Text(p.name).font(.headline).foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName:chosen.contains(p.id) ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(chosen.contains(p.id) ? Porcelain.live:Porcelain.quiet)
                                    }.contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityAddTraits(chosen.contains(p.id) ? .isSelected:[])
                                if p.id != people.last?.id {Divider()}
                            }
                        }
                    }
                    Button(chosen.isEmpty && extra.isEmpty ? "Thêm người góp":"Thêm \(chosen.count+extra.count) người") {
                        var list=[FundMember]()
                        for p in people where chosen.contains(p.id) {list.append(FundMember(name:String(p.name.prefix(80)),kin:p.id))}
                        for name in extra {list.append(FundMember(name:name))}
                        add(list)
                        dismiss()
                    }.buttonStyle(SolidAction()).disabled(chosen.isEmpty && extra.isEmpty).accessibilityIdentifier("fund.people.save")
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Người góp")
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }.task{await kin.load()}
    }
}
struct MemberEditor:View {
    let fund:ClanFund
    @State var member:FundMember
    let save:(FundMember)->Void
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        let owed=fund.owed(member)
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Phần góp") {
                        TextField("Tên",text:$member.name)
                        Stepper(value:$member.shares,in:1...50) {LabeledContent("Số suất",value:"\(member.shares) · \(shortDong(owed))")}
                    }
                    SlabSection("Đã góp") {
                        DongField(hint:"Số tiền",value:$member.paid,quick:owed>1 ? [owed,owed/2]:[])
                        if member.paid>0 {
                            DatePicker("Ngày góp",selection:Binding(get:{Day(member.paidOn ?? Day.today.id).date},set:{member.paidOn=Day($0).id}),in:...Date(),displayedComponents:.date)
                        }
                    }
                    Button("Lưu") {
                        var m=member
                        m.name=String(m.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
                        m.paidOn=m.paid>0 ? (m.paidOn ?? Day.today.id):nil
                        save(m);dismiss()
                    }.buttonStyle(SolidAction()).disabled(member.name.trimmingCharacters(in:.whitespaces).isEmpty).accessibilityIdentifier("fund.member.save")
                    if fund.missing(member)>0 {
                        ShareLink(item:fund.nudge(member)){Label("Nhắn lời nhắc nhẹ",systemImage:"paperplane")}.buttonStyle(SoftAction(wide:true))
                    }
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(member.name.isEmpty ? "Người góp":member.name)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }
    }
}
private struct CostEditor:View {
    let save:(FundCost)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var cost=FundCost(day:Day.today.id)
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Chi cho việc gì") {
                        TextField("Mua lễ, đặt cỗ",text:$cost.title)
                        DongField(hint:"Số tiền",value:$cost.amount)
                        DatePicker("Ngày",selection:Binding(get:{Day(cost.day).date},set:{cost.day=Day($0).id}),displayedComponents:.date)
                    }
                    Button("Lưu khoản chi") {cost.title=String(cost.title.prefix(80));save(cost);dismiss()}.buttonStyle(SolidAction()).disabled(cost.amount==0 || cost.title.trimmingCharacters(in:.whitespaces).isEmpty)
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Khoản chi").toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }.presentationDetents([.medium,.large])
    }
}
/// The table of the fund as a picture.
struct FundSheet:View {
    let fund:ClanFund
    private let line=Color(red:0.80,green:0.72,blue:0.58)
    private func state(_ m:FundMember)->String {
        if fund.done(m) {return dong(m.paid)}
        return m.paid>0 ? "còn "+dong(fund.missing(m)):"chưa góp"
    }
    private func row(_ a:String,_ b:String,_ tone:Color = .black)->some View {
        HStack(alignment:.firstTextBaseline) {Text(a);Spacer(minLength:12);Text(b).fontWeight(.semibold).monospacedDigit().foregroundStyle(tone)}.font(.system(size:15)).padding(.vertical,7)
    }
    var body:some View {
        let green=Color(red:0.05,green:0.42,blue:0.36),red=Color(red:0.70,green:0.13,blue:0.12)
        VStack(alignment:.leading,spacing:0) {
            VStack(spacing:5) {
                Text(fund.name).font(.system(size:25,weight:.bold,design:.serif)).multilineTextAlignment(.center)
                if let d=fund.due {Text("Hạn góp \(Day(d).label), âm \(Day(d).lunar)").font(.system(size:14)).opacity(0.9)}
                Text("\(dong(fund.share)) một suất").font(.system(size:14)).opacity(0.9)
            }.foregroundStyle(.white).frame(maxWidth:.infinity).padding(.vertical,20).padding(.horizontal,16).background(green)
            VStack(alignment:.leading,spacing:0) {
                ForEach(fund.sorted.reversed()){m in
                    row(m.shares>1 ? "\(m.name) (\(m.shares) suất)":m.name,state(m),fund.done(m) ? green:red)
                    line.opacity(0.5).frame(height:0.7)
                }
                if !fund.costs.isEmpty {
                    Text("Đã chi").font(.system(size:16,weight:.bold,design:.serif)).padding(.top,16).padding(.bottom,2)
                    ForEach(fund.costs.sorted{$0.day<$1.day}){c in row(c.title,dong(c.amount));line.opacity(0.5).frame(height:0.7)}
                }
                VStack(spacing:0) {
                    row("Đã thu",dong(fund.collected),green)
                    if fund.spent>0 {row("Đã chi",dong(fund.spent),red)}
                    row("Còn trong quỹ",dong(fund.left))
                    if fund.waiting>0 {row("Còn chờ góp",dong(fund.waiting),red)}
                }.padding(.horizontal,14).padding(.vertical,5).background(Color.white,in:RoundedRectangle(cornerRadius:13)).padding(.top,16)
                if let how=fund.how,!how.isEmpty {Text("Cách góp: "+how).font(.system(size:14)).padding(.top,14)}
                Text("Cập nhật \(Day.today.label)").font(.system(size:12)).foregroundStyle(.black.opacity(0.55)).padding(.top,14)
            }.foregroundStyle(.black).padding(18)
        }.background(Color(red:0.985,green:0.962,blue:0.915))
    }
}

// MARK: Where the family rests

/// The exact place of the phone, asked for only when somebody stands at the grave.
@MainActor final class SpotFinder:NSObject,ObservableObject,CLLocationManagerDelegate {
    @Published var busy=false
    @Published var problem=""
    @Published var found:CLLocation?
    private lazy var manager:CLLocationManager={
        let m=CLLocationManager()
        m.desiredAccuracy=kCLLocationAccuracyBest
        m.delegate=self
        return m
    }()
    func start() {
        problem="";found=nil
        switch manager.authorizationStatus {
        case .notDetermined:busy=true;manager.requestWhenInUseAuthorization()
        case .denied,.restricted:problem="ViePN chưa được dùng vị trí. Bật trong Cài đặt iPhone, hoặc kéo bản đồ tới đúng chỗ."
        default:busy=true;manager.requestLocation()
        }
    }
    private func permission(_ status:CLAuthorizationStatus) {
        guard busy,status != .notDetermined else{return}
        if status == .denied || status == .restricted {busy=false;problem="Bạn chưa cho phép dùng vị trí. Hãy kéo bản đồ tới đúng chỗ."}
        else {manager.requestLocation()}
    }
    private func arrived(_ place:CLLocation) {
        busy=false;found=place
        if place.horizontalAccuracy>60 {problem="Vị trí có thể lệch khoảng \(Int(place.horizontalAccuracy)) m. Hãy kéo bản đồ cho đúng chỗ."}
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager:CLLocationManager) {
        let status=manager.authorizationStatus
        Task {@MainActor in self.permission(status)}
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]) {
        guard let last=locations.last else{return}
        Task {@MainActor in self.arrived(last)}
    }
    nonisolated func locationManager(_ manager:CLLocationManager,didFailWithError error:Error) {
        Task {@MainActor in self.busy=false;self.problem="Chưa lấy được vị trí. Hãy ra chỗ thoáng và thử lại."}
    }
}
private extension Grave {
    var coordinate:CLLocationCoordinate2D? {
        guard let a=latitude,let b=longitude else{return nil}
        return CLLocationCoordinate2D(latitude:a,longitude:b)
    }
}
private struct GravePin:View {
    var body:some View {
        VStack(spacing:-3) {
            PrintMark("Censer",32).padding(5).background(Circle().fill(Color(red:0.99,green:0.97,blue:0.92))).overlay(Circle().strokeBorder(Porcelain.live,lineWidth:2.5))
            Image(systemName:"arrowtriangle.down.fill").font(.system(size:13)).foregroundStyle(Porcelain.live)
        }.shadow(color:.black.opacity(0.3),radius:3,y:2)
    }
}
struct GraveMap:View {
    @EnvironmentObject private var book:Book
    @StateObject private var store:ShelfStore<GraveBook>
    @StateObject private var kin=KinStore()
    @State private var editing:Grave?
    @State private var camera=MapCameraPosition.automatic
    @State private var gone:Grave?
    private let sample:[Kin]?
    init(sample:GraveBook?=nil,people:[Kin]?=nil) {_store=StateObject(wrappedValue:ShelfStore(sample));self.sample=people}
    private var people:[Kin] {(sample ?? kin.graph.people).filter{$0.memorial != nil && !$0.name.isEmpty}}
    /// All the pins with room around them for their names.
    private static func around(_ graves:[Grave])->MapCameraPosition {
        let spots=graves.compactMap(\.coordinate)
        guard let first=spots.first else{return .automatic}
        var south=first.latitude,north=first.latitude,west=first.longitude,east=first.longitude
        for c in spots {
            south=min(south,c.latitude);north=max(north,c.latitude)
            west=min(west,c.longitude);east=max(east,c.longitude)
        }
        let center=CLLocationCoordinate2D(latitude:(south+north)/2,longitude:(west+east)/2)
        let tall=min(170,max(0.0022,(north-south)*2.3)),wide=min(350,max(0.0022,(east-west)*1.9))
        return .region(MKCoordinateRegion(center:center,span:MKCoordinateSpan(latitudeDelta:tall,longitudeDelta:wide)))
    }
    private func go(_ g:Grave) {
        guard let c=g.coordinate else{return}
        let item=MKMapItem(placemark:MKPlacemark(coordinate:c))
        item.name="Mộ phần "+g.name
        item.openInMaps(launchOptions:[MKLaunchOptionsDirectionsModeKey:MKLaunchOptionsDirectionsModeDriving])
    }
    private func card(_ g:Grave)->some View {
        VStack(alignment:.leading,spacing:12) {
            Button {editing=g} label:{
                HStack(spacing:13) {
                    if let photo=g.photos.first {HomeThumb(id:photo,radius:13).frame(width:62)}
                    else if let p=people.first(where:{$0.id==g.kin}) {KinPortrait(person:p,size:58)}
                    else {PrintMark("Ancestor",60)}
                    VStack(alignment:.leading,spacing:3) {
                        Text(g.name).font(.headline).foregroundStyle(.primary)
                        Text(g.spot.isEmpty ? "Chưa ghi nơi an nghỉ":[g.place,g.plot].filter{!$0.isEmpty}.joined(separator:"\n")).font(.subheadline).foregroundStyle(Porcelain.quiet).lineLimit(2)
                        if let v=g.visited {Text("Thăm lần cuối "+Day(v).label).font(.footnote).foregroundStyle(Porcelain.quiet)}
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                    Image(systemName:"chevron.right").font(.footnote.bold()).foregroundStyle(Porcelain.quiet)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("grave.open")
            HStack(spacing:9) {
                if g.pinned {Button("Chỉ đường",systemImage:"arrow.triangle.turn.up.right.diamond.fill"){go(g)}.buttonStyle(SoftAction(wide:true))}
                else {Button("Ghim vị trí",systemImage:"mappin.and.ellipse"){editing=g}.buttonStyle(SoftAction(wide:true))}
                ShareLink(item:g.message){Label("Gửi",systemImage:"paperplane")}.buttonStyle(SoftAction(wide:true))
                Button("Hôm nay đã thăm",systemImage:"checkmark"){store.edit{b in if let i=b.graves.firstIndex(where:{$0.id==g.id}) {b.graves[i].visited=Day.today.id}};Feel.done()}
                    .buttonStyle(RoundAction(solid:g.visited==Day.today.id))
            }
        }.tile(15).contextMenu{Button("Xóa mộ phần này",systemImage:"trash",role:.destructive){gone=g}}
    }
    var body:some View {
        let graves=store.value.graves,pinned=graves.filter(\.pinned)
        let known=Set(graves.compactMap(\.kin)),open=people.filter{!known.contains($0.id)}
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                if pinned.isEmpty {
                    ToolHero("Censer","Bản đồ mộ phần","Ghim nơi an nghỉ của từng người, kèm ảnh bia và lối vào, để con cháu sau này vẫn tìm được.")
                } else {
                    Map(position:$camera) {
                        ForEach(pinned){g in if let c=g.coordinate {Annotation(g.name,coordinate:c,anchor:.bottom){GravePin().onTapGesture{editing=g}}}}
                    }.mapStyle(.hybrid).mapControls{MapCompass()}.frame(height:300)
                        .onChange(of:pinned.flatMap{[$0.latitude ?? 0,$0.longitude ?? 0]},initial:true){_,_ in camera=Self.around(pinned)}
                        .clipShape(RoundedRectangle(cornerRadius:22,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:22,style:.continuous))
                        .accessibilityLabel("Bản đồ \(pinned.count) mộ phần")
                }
                if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                Button("Thêm mộ phần",systemImage:"plus"){editing=Grave()}.buttonStyle(SolidAction()).disabled(!store.readable).accessibilityIdentifier("grave.new")
                ForEach(graves){card($0)}
                if !open.isEmpty {
                    SlabSection("Chưa ghi nơi an nghỉ",note:"Những người có ngày giỗ trong gia phả.") {
                        ForEach(open){p in
                            Button {editing=Grave(name:String(p.name.prefix(80)),kin:p.id)} label:{
                                HStack(spacing:12) {
                                    KinPortrait(person:p,size:42)
                                    Text(p.name).font(.headline).foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName:"plus.circle.fill").font(.title2).foregroundStyle(Porcelain.live)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            if p.id != open.last?.id {Divider()}
                        }
                    }
                }
                SlabSection("Dịp đi thăm mộ") {
                    let seasons=GraveBook.seasons(.today)
                    ForEach(seasons,id:\.title){s in
                        HStack(spacing:12) {
                            DateBadge(day:s.day)
                            VStack(alignment:.leading,spacing:2) {
                                Text(s.title).font(.headline)
                                Text("Âm \(s.day.lunar) · \(daysAway(s.day.id))").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                            Spacer(minLength:4)
                            Button("Nhắc",systemImage:"bell.badge"){book.edit=Reminder(start:max(Day.today.id,s.day.id-7),title:"Chuẩn bị đi thăm mộ",note:"\(s.title) ngày \(s.day.label)",hour:8,alerts:[0],category:7)}.buttonStyle(RoundAction())
                        }
                        if s.title != seasons.last?.title {Divider()}
                    }
                }
                Text("Vị trí và ảnh chỉ lưu trên máy này và trong bản sao lưu của bạn.").font(.footnote).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity).multilineTextAlignment(.center)
            }.pageEdge()
        }.paper().pageTitle("Bản đồ mộ phần")
        .task{if sample==nil {await kin.load()}}
        .onChange(of:pinned.map(\.id)){camera = .automatic}
        .sheet(item:$editing){g in GraveEditor(store:store,grave:g,people:people)}
        .confirmationDialog("Xóa mộ phần của \(gone?.name ?? "") cùng ảnh trong mục này?",isPresented:Binding(get:{gone != nil},set:{if !$0 {gone=nil}}),titleVisibility:.visible,presenting:gone) {g in
            Button("Xóa",role:.destructive){if store.edit({$0.graves.removeAll{$0.id==g.id}}) {HomeFiles.remove(g.photos)}}
        }
    }
}
struct GraveEditor:View {
    @ObservedObject var store:ShelfStore<GraveBook>
    let old:[UUID]
    let people:[Kin]
    @State private var grave:Grave
    @State private var choosing=false
    @State private var visited:Bool
    @Environment(\.dismiss) private var dismiss
    init(store:ShelfStore<GraveBook>,grave:Grave,people:[Kin]) {
        self.store=store;self.people=people;old=grave.photos
        _grave=State(initialValue:grave);_visited=State(initialValue:grave.visited != nil)
    }
    private func save() {
        var g=grave
        g.name=String(g.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
        g.place=String(g.place.prefix(160));g.plot=String(g.plot.prefix(120));g.hint=String(g.hint.prefix(600))
        g.visited=visited ? (g.visited ?? Day.today.id):nil
        let ok=store.edit{b in if let i=b.graves.firstIndex(where:{$0.id==g.id}) {b.graves[i]=g} else {b.graves.append(g)}}
        if ok {HomeFiles.remove(old.filter{!g.photos.contains($0)});Feel.done();dismiss()}
    }
    private func leave() {HomeFiles.remove(grave.photos.filter{!old.contains($0)});dismiss()}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    SlabSection("Người đã khuất") {
                        TextField("Họ tên",text:$grave.name).accessibilityIdentifier("grave.name")
                        if !people.isEmpty {Button("Chọn từ gia phả",systemImage:"person.3.fill"){choosing=true}.buttonStyle(SoftAction(wide:true))}
                    }
                    SlabSection("Nơi an nghỉ") {
                        TextField("Nghĩa trang, làng xã",text:$grave.place,axis:.vertical).lineLimit(1...3).accessibilityIdentifier("grave.place")
                        TextField("Khu, hàng, số mộ",text:$grave.plot)
                        TextField("Lối vào, dấu dễ nhận",text:$grave.hint,axis:.vertical).lineLimit(2...6)
                    }
                    SlabSection("Vị trí trên bản đồ") {
                        if let c=grave.coordinate {
                            Map(initialPosition:.region(MKCoordinateRegion(center:c,latitudinalMeters:500,longitudinalMeters:500)),interactionModes:[]) {
                                Annotation("",coordinate:c,anchor:.bottom){GravePin()}
                            }.id("\(c.latitude),\(c.longitude)").frame(height:170).clipShape(RoundedRectangle(cornerRadius:15,style:.continuous)).allowsHitTesting(false)
                        }
                        NavigationLink {
                            SpotPicker(start:grave.coordinate,words:grave.place){c in grave.latitude=c.latitude;grave.longitude=c.longitude}
                        } label:{Label(grave.pinned ? "Chỉnh vị trí":"Ghim vị trí",systemImage:"mappin.and.ellipse")}.buttonStyle(SoftAction(wide:true)).accessibilityIdentifier("grave.pin")
                    }
                    SlabSection("Ảnh bia, lối vào") {HomePictures(ids:$grave.photos,limit:Grave.photoLimit,title:"mộ phần")}
                    SlabSection("Lần thăm gần nhất") {
                        Toggle("Ghi ngày thăm",isOn:$visited)
                        if visited {DatePicker("Ngày",selection:Binding(get:{Day(grave.visited ?? Day.today.id).date},set:{grave.visited=Day($0).id}),in:...Date(),displayedComponents:.date)}
                    }
                    if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                    Button("Lưu",action:save).buttonStyle(SolidAction()).disabled(grave.name.trimmingCharacters(in:.whitespaces).isEmpty).accessibilityIdentifier("grave.save")
                }.pageEdge()
            }.scrollDismissesKeyboard(.interactively).paper().pageTitle(grave.name.isEmpty ? "Mộ phần":grave.name)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy",action:leave)}}
            .sheet(isPresented:$choosing){KinSheet(title:"Người đã khuất",people:people){p in grave.name=String(p.name.prefix(80));grave.kin=p.id}}
        }.interactiveDismissDisabled()
    }
}
/// The map moves under a pin that stays in the middle.
struct SpotPicker:View {
    let start:CLLocationCoordinate2D?
    let choose:(CLLocationCoordinate2D)->Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var finder=SpotFinder()
    @State private var camera:MapCameraPosition
    @State private var center:CLLocationCoordinate2D
    @State private var words:String
    @State private var photo=false
    @State private var note=""
    @State private var searching=false
    init(start:CLLocationCoordinate2D?,words:String,choose:@escaping (CLLocationCoordinate2D)->Void) {
        self.start=start;self.choose=choose
        let c=start ?? CLLocationCoordinate2D(latitude:16.2,longitude:107.0)
        _center=State(initialValue:c);_words=State(initialValue:words)
        _camera=State(initialValue:.region(MKCoordinateRegion(center:c,latitudinalMeters:start==nil ? 1_700_000:400,longitudinalMeters:start==nil ? 1_100_000:400)))
        _photo=State(initialValue:start != nil)
    }
    private func near(_ c:CLLocationCoordinate2D,_ meters:Double) {
        center=c
        camera = .region(MKCoordinateRegion(center:c,latitudinalMeters:meters,longitudinalMeters:meters))
    }
    private func search() {
        let text=words.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty,!searching else{return}
        searching=true;note=""
        Task {
            defer{searching=false}
            let request=MKLocalSearch.Request()
            request.naturalLanguageQuery=text
            request.region=MKCoordinateRegion(center:CLLocationCoordinate2D(latitude:16.2,longitude:107.0),latitudinalMeters:1_900_000,longitudinalMeters:1_200_000)
            if let item=try? await MKLocalSearch(request:request).start().mapItems.first {near(item.placemark.coordinate,900)}
            else {note="Không thấy nơi này. Thử tên xã, huyện gần đó."}
        }
    }
    var body:some View {
        VStack(spacing:0) {
            VStack(spacing:9) {
                HStack(spacing:9) {
                    TextField("Tìm nghĩa trang, xã, huyện",text:$words).textFieldStyle(WellField()).submitLabel(.search).onSubmit(search)
                    Button("Tìm",systemImage:"magnifyingglass",action:search).buttonStyle(RoundAction(solid:true)).disabled(searching)
                }
                if !note.isEmpty {Notice(note,warning:true)}
                if !finder.problem.isEmpty {Notice(finder.problem,warning:true)}
            }.padding(.horizontal,16).padding(.vertical,10)
            Map(position:$camera).mapStyle(photo ? .hybrid:.standard).mapControls{MapCompass();MapScaleView()}
                .onMapCameraChange(frequency:.onEnd){x in center=x.region.center}
                // The tip of the pin, not its middle, marks the place.
                .overlay {GravePin().alignmentGuide(VerticalAlignment.center){$0[.bottom]}.allowsHitTesting(false)}
                .clipped()
            VStack(spacing:10) {
                HStack(spacing:10) {
                    Button(finder.busy ? "Đang tìm…":"Chỗ tôi đang đứng",systemImage:"location.fill"){finder.start()}.buttonStyle(SoftAction(wide:true)).disabled(finder.busy)
                    Button(photo ? "Bản đồ":"Vệ tinh",systemImage:photo ? "map":"globe.asia.australia.fill"){photo.toggle()}.buttonStyle(SoftAction(wide:true))
                }
                Button("Ghim chỗ này"){choose(center);Feel.done();dismiss()}.buttonStyle(SolidAction()).accessibilityIdentifier("grave.spot")
            }.padding(.horizontal,16).padding(.top,12).padding(.bottom,8)
        }
            .paper().pageTitle("Kéo bản đồ tới mộ").withoutDock()
            .onChange(of:finder.found){_,place in if let place=place {photo=true;near(place.coordinate,160)}}
    }
}
