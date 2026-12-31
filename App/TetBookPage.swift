import AVFoundation
import SwiftUI

/// Reads and writes the Tet book, a file of its own next to the calendar.
enum TetStorage {
    static let url=URL.documentsDirectory.appendingPathComponent("SoTet.json")
    static func load()throws->TetBook {
        guard FileManager.default.fileExists(atPath:url.path) else{return TetBook()}
        return try JSONDecoder().decode(TetBook.self,from:Data(contentsOf:url))
    }
    static func write(_ book:TetBook)throws {
        try JSONEncoder().encode(book).write(to:url,options:[.atomic,.completeFileProtection])
    }
}
@MainActor final class TetStore:ObservableObject {
    @Published private(set) var book=TetBook()
    @Published var problem=""
    /// A file that could not be read is never written over.
    private(set) var readable=false
    /// The sample of the screenshots stays in memory.
    private let sample:Bool
    init(sample:TetBook?=nil) {
        self.sample=sample != nil
        if let sample=sample {book=sample;readable=true} else {load()}
    }
    private func load() {
        do {book=try TetStorage.load();readable=true;problem=""}
        catch {readable=false;problem="Chưa đọc được sổ Tết. Dữ liệu gốc vẫn được giữ. Hãy mở lại trang này sau khi mở khóa máy."}
    }
    private func keep(_ next:TetBook)->Bool {
        guard next != book else{return true}
        guard next.valid else{problem="Số tiền chưa hợp lệ. Mỗi khoản tối đa 1 tỉ đồng.";return false}
        do {
            if !sample {try TetStorage.write(next)}
            book=next
            return true
        } catch {problem="Chưa lưu được sổ Tết. "+error.localizedDescription;return false}
    }
    /// Reads what changed in "Thu chi" and "Kế hoạch" since the last visit.
    func follow(_ calendar:Book) {
        if !readable {load()}
        guard readable,calendar.canSync,!sample else{return}
        _=keep(book.following(calendar.events))
    }
    /// Changes the book, then the calendar lines of the touched entries.
    @discardableResult func edit(_ ids:[UUID],_ calendar:Book,_ change:(inout TetBook)->Void)->Bool {
        guard readable else{load();return false}
        let old=book
        var next=book
        change(&next)
        guard keep(next) else{return false}
        let events=book.written(Set(ids),into:calendar.events,today:Day.today.id)
        guard events != calendar.events,!sample else{return true}
        if calendar.save(events) {return true}
        // Both files say the same, or neither changes.
        _=keep(old)
        return false
    }
}

func dong(_ n:Int)->String {n.formatted(.number.locale(Locale(identifier:"vi_VN")))+" đ"}
/// 1.250.000 becomes 1,25 tr so that three figures fit side by side.
func shortDong(_ n:Int)->String {
    func cut(_ v:Double)->String {v.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier:"vi_VN")))}
    return n>=1_000_000_000 ? cut(Double(n)/1_000_000_000)+" tỉ":n>=1_000_000 ? cut(Double(n)/1_000_000)+" tr":n>=1000 ? cut(Double(n)/1000)+"k":"\(n) đ"
}
/// Amount with dots between the thousands, and the usual envelope amounts one touch away.
struct DongField:View {
    let hint:String
    @Binding var value:Int
    var quick=[Int]()
    @State private var text=""
    private func tidy(_ n:Int)->String {n==0 ? "":n.formatted(.number.locale(Locale(identifier:"vi_VN")))}
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                TextField(hint,text:$text).keyboardType(.numberPad).font(.title2.bold()).monospacedDigit()
                    .onChange(of:text){_,typed in
                        let n=min(TetBook.most,Int(typed.filter(\.isNumber).prefix(12)) ?? 0)
                        if n != value {value=n}
                        if tidy(n) != typed {text=tidy(n)}
                    }
                Text("đ").font(.title3).foregroundStyle(Porcelain.quiet)
            }
            if !quick.isEmpty {
                FlowRow(gap:7) {
                    ForEach(quick,id:\.self){n in
                        Button {value=n} label:{
                            Text(shortDong(n)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(value==n ? Color.white:Porcelain.red)
                                .padding(.horizontal,13).frame(minHeight:34).keyFace(value==n,radius:17,tone:vermilion)
                        }.buttonStyle(PressDepth())
                    }
                }
            }
        }
        .onChange(of:value,initial:true){_,n in if tidy(n) != text {text=tidy(n)}}
    }
}

/// Paper-cut card that opens the Tet pages from the menus.
struct TetDoor:View {
    var body:some View {
        let year=TetBook.season(.today)
        let left=(TetBook.first(year)?.id ?? Day.today.id)-Day.today.id
        VStack(spacing:10) {
            CapsuleDoor()
            NavigationLink {TetBookPage()} label:{
                TetBanner(scene:1,over:"TẾT "+lunarYearName(year).uppercased(),title:"Sổ lì xì, sắm Tết",note:left>0 ? "Còn \(left) ngày tới mùng một":"Chúc mừng năm mới")
            }.buttonStyle(PressDepth()).accessibilityIdentifier("tet.book")
            NavigationLink {TetStudio()} label:{
                TetBanner(scene:0,over:"VIDEO CÓ NHẠC",title:"Thiệp Tết động",note:"Ảnh nhà, ba bé, pháo hoa")
            }.buttonStyle(PressDepth()).accessibilityIdentifier("tet.card")
        }
    }
}
struct TetBanner:View {
    let scene:Int
    let over:String
    let title:String
    let note:String
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Text(over).font(.caption.bold()).tracking(1.2).foregroundStyle(wheat)
            Text(title).font(titleFace(23)).foregroundStyle(.white)
            Text(note).font(.subheadline).foregroundStyle(.white.opacity(0.92))
        }
        .shadow(color:.black.opacity(0.55),radius:3,y:1)
        .padding(.horizontal,17).padding(.vertical,15).frame(maxWidth:.infinity,minHeight:118,alignment:.leading)
        .background {
            GeometryReader {g in
                Image("TetBanner\(scene)").resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped()
            }.allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius:21,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:21,style:.continuous),tone:vermilion,depth:5).contentShape(Rectangle())
        .accessibilityElement(children:.combine)
    }
}

struct TetBookPage:View {
    @EnvironmentObject private var calendar:Book
    @Environment(\.scenePhase) private var phase
    @StateObject private var store:TetStore
    @State private var part:Int
    @State private var year=TetBook.season(.today)
    @State private var gift:Lixi?
    @State private var task:TetTask?
    @State private var family=false
    @State private var limit=false
    @State private var studio=false
    @State private var paid:TetTask?
    @State private var card:Lixi?
    @State private var showNotes:Bool
    init(part:Int=0,sample:TetBook?=nil,notes:Bool=false) {
        _part=State(initialValue:part)
        _store=StateObject(wrappedValue:TetStore(sample:sample))
        _showNotes=State(initialValue:notes)
    }
    private var book:TetBook {store.book}
    private var first:Day {TetBook.first(year) ?? .today}
    private var left:Int {first.id-Day.today.id}
    private static let green=Color(red:0.10,green:0.56,blue:0.42)

    // MARK: Changes
    private func pay(_ g:Lixi) {
        store.edit([g.id],calendar) {b in
            guard let i=b.gifts.firstIndex(where:{$0.id==g.id}) else{return}
            b.gifts[i].done.toggle()
            b.gifts[i].day=b.gifts[i].done ? Day.today.id:nil
        }
    }
    private func tick(_ t:TetTask) {
        store.edit([t.id],calendar) {b in
            guard let i=b.tasks.firstIndex(where:{$0.id==t.id}) else{return}
            b.tasks[i].done.toggle()
            b.tasks[i].day=b.tasks[i].done ? Day.today.id:nil
        }
        // Shopping without an amount asks once what it cost.
        if !t.done && t.group==1 && t.cost==0 {
            paid=store.book.tasks.first{$0.id==t.id}
        }
    }
    private func remindAll() {
        let open=book.tasks(year).filter{!$0.done && !$0.remind && first.id-$0.before>=Day.today.id}
        store.edit(open.map(\.id),calendar) {b in
            for t in open {if let i=b.tasks.firstIndex(where:{$0.id==t.id}) {b.tasks[i].remind=true}}
        }
    }
    private func switchWallet(_ on:Bool) {
        store.edit(book.gifts.filter{$0.year==year}.map(\.id)+book.tasks.filter{$0.year==year}.map(\.id),calendar) {$0.wallet=on}
    }

    // MARK: Top
    private var hero:some View {
        let spent=book.given(year)+book.shopping(year,done:true)
        let cap=book.limits[year] ?? 0
        return VStack(alignment:.leading,spacing:13) {
            VStack(alignment:.leading,spacing:3) {
                Text("TẾT "+lunarYearName(year).uppercased()).font(.caption.bold()).tracking(1.4).foregroundStyle(wheat)
                if left>0 {
                    HStack(alignment:.firstTextBaseline,spacing:6) {
                        Text("Còn").font(.headline);Text(String(left)).font(titleFace(42)).monospacedDigit();Text("ngày").font(.headline)
                    }
                } else {Text(left > -15 ? "Mùng \(1-left) Tết":"Tết đã qua").font(titleFace(32)).padding(.vertical,5)}
                Text("Mùng một là "+weekdays[first.week].lowercased()+", "+first.label).font(.subheadline)
            }.shadow(color:.black.opacity(0.6),radius:3,y:1)
            Spacer(minLength:26)
            HStack(spacing:8) {
                tile(shortDong(spent),"Đã chi","arrow.up.right")
                tile(shortDong(book.waiting(year)+book.shopping(year,done:false)),"Dự tính thêm","hourglass")
                tile(shortDong(book.received(year)),"Được mừng","gift.fill")
            }
            if cap>0 {
                VStack(alignment:.leading,spacing:5) {
                    HStack {
                        Text(spent>cap ? "Vượt "+dong(spent-cap):"Còn "+dong(cap-spent)).fontWeight(.semibold)
                        Spacer()
                        Text("Ngân sách "+shortDong(cap))
                    }.font(.footnote)
                    ProgressView(value:min(1,Double(spent)/Double(cap))).tint(spent>cap ? .orange:wheat)
                }
            }
        }
        .foregroundStyle(.white).padding(17).frame(maxWidth:.infinity,minHeight:250,alignment:.leading)
        .background {
            GeometryReader {g in
                Image("TetBanner1").resizable().scaledToFill().frame(width:g.size.width,height:g.size.height).clipped()
                    .overlay(LinearGradient(colors:[.clear,Color(red:0.25,green:0.01,blue:0.02).opacity(0.72)],startPoint:.center,endPoint:.bottom))
            }.allowsHitTesting(false)
        }
        .clipShape(RoundedRectangle(cornerRadius:24,style:.continuous)).slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:vermilion,depth:5)
    }
    private func tile(_ value:String,_ caption:String,_ icon:String)->some View {
        VStack(alignment:.leading,spacing:4) {
            Label(caption,systemImage:icon).labelStyle(.titleOnly).font(.caption.weight(.semibold)).foregroundStyle(wheat).lineLimit(1).minimumScaleFactor(0.75)
            Text(value).font(titleFace(19)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }.padding(.horizontal,11).padding(.vertical,9).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color(red:0.28,green:0.01,blue:0.02).opacity(0.62),in:RoundedRectangle(cornerRadius:14,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).stroke(wheat.opacity(0.35),lineWidth:0.8))
            .accessibilityElement(children:.combine)
    }

    // MARK: Envelopes
    private func envelope(_ g:Lixi)->some View {
        HStack(spacing:12) {
            if !g.received {
                Button {pay(g)} label:{
                    Image(systemName:g.done ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(g.done ? Self.green:Porcelain.quiet).frame(width:34,height:44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(g.done ? "Bỏ đánh dấu đã mừng "+g.name:"Đánh dấu đã mừng "+g.name)
            } else {
                Image(systemName:"gift.fill").foregroundStyle(Porcelain.red).frame(width:34,height:44)
            }
            Button {gift=g} label:{
                HStack {
                    VStack(alignment:.leading,spacing:3) {
                        Text(g.name).font(.headline).foregroundStyle(.primary)
                        Text(detail(g)).font(.subheadline).foregroundStyle(Porcelain.quiet)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:6)
                    Text(g.amount==0 ? "Chưa ghi":dong(g.amount)).font(.subheadline.bold()).monospacedDigit()
                        .foregroundStyle(g.amount==0 ? Porcelain.quiet:g.received ? Self.green:Porcelain.red).lineLimit(1).minimumScaleFactor(0.7)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .swipeActions {
            Button("Xóa",role:.destructive){store.edit([g.id],calendar){$0.gifts.removeAll{$0.id==g.id}}}
            if !g.received {Button("Gửi thiệp"){card=g}.tint(.orange)}
        }
    }
    private func detail(_ g:Lixi)->String {
        if g.received {
            let child=(g.child ?? "").isEmpty ? "":"Mừng "+(g.child ?? "")
            // Whether the family has already returned the kindness.
            let back=book.gifts.first{$0.year==g.year && !$0.received && $0.name.compare(g.name,options:[.caseInsensitive])==ComparisonResult.orderedSame}
            let reply=back==nil ? "Chưa có trong sổ mừng":back?.done==true ? "Đã mừng lại":"Sẽ mừng lại"
            return [child,reply].filter{!$0.isEmpty}.joined(separator:" · ")
        }
        var parts=[Lixi.groups[g.group]]
        if let old=book.before(g.name,g.year,received:false) {parts.append("Năm \(old.year): "+shortDong(old.amount))}
        else if g.done,let d=g.day {parts.append("Đã mừng "+shortDate(Day(d)))}
        return parts.joined(separator:" · ")
    }
    @ViewBuilder private var envelopes:some View {
        let mine=book.gifts(year,received:false),theirs=book.gifts(year,received:true)
        let carry=book.carried(to:year)
        Section {
            if mine.isEmpty {
                EmptyHint(art:"Decal9",title:"Chưa có ai trong sổ",note:"Ghi tên các cháu, ông bà và số tiền muốn mừng. Tới Tết chỉ cần chạm để đánh dấu.").listRowSeparator(.hidden)
            }
            ForEach(mine){envelope($0)}
            Button("Thêm người mừng",systemImage:"plus"){gift=Lixi(year:year,amount:100_000)}.buttonStyle(SolidAction()).bareRow(10).accessibilityIdentifier("tet.addGift")
            HStack(spacing:9) {
                Button("Từ gia phả",systemImage:"person.3"){family=true}.buttonStyle(SoftAction(wide:true))
                if !carry.isEmpty {
                    Button("Như năm trước (\(carry.count))",systemImage:"clock.arrow.circlepath"){store.edit([],calendar){$0.gifts+=carry}}.buttonStyle(SoftAction(tone:vermilion,wide:true))
                }
            }.bareRow(9)
        } header:{PartTitle("Mình mừng")} footer:{
            if !mine.isEmpty {Text("Đã mừng \(mine.filter(\.done).count)/\(mine.count) bao, \(dong(book.given(year))). Vuốt sang trái để gửi thiệp hoặc xóa.")}
        }
        let waiting=mine.filter{!$0.done && $0.amount>0}
        if !waiting.isEmpty {
            Section {
                DisclosureGroup(isExpanded:$showNotes) {
                    let need=TetBook.change(waiting.map(\.amount))
                    ForEach(need.notes,id:\.note){row in
                        HStack(spacing:13) {
                            Banknote(value:row.note)
                            Spacer()
                            Text("\(row.count) tờ").font(.headline).monospacedDigit()
                        }.padding(.vertical,2).accessibilityElement(children:.combine)
                    }
                    if need.rest>0 {Text("Còn lẻ "+dong(need.rest)+".").font(.footnote).foregroundStyle(Porcelain.quiet)}
                } label:{
                    HStack(spacing:12) {
                        PrintMark("Pouch",40)
                        VStack(alignment:.leading,spacing:2) {
                            Text("Đổi tiền mới").font(.headline)
                            Text("\(waiting.count) bao chưa mừng, \(dong(waiting.map(\.amount).reduce(0,+)))").font(.subheadline).foregroundStyle(Porcelain.quiet)
                        }
                    }
                }.tint(vermilion)
            } footer:{Text("Số tờ ít nhất để chia đủ từng bao.")}
        }
        Section {
            ForEach(theirs){envelope($0)}
            Button("Ghi tiền được mừng",systemImage:"plus"){gift=Lixi(year:year,amount:0,received:true,done:true,day:Day.today.id)}.buttonStyle(SoftAction(tone:Self.green,wide:true)).bareRow(theirs.isEmpty ? 0:9)
        } header:{PartTitle("Nhà mình được mừng")} footer:{Text("Ghi lại ai mừng để nhớ đáp lễ.")}
    }

    // MARK: Things to do
    private func due(_ t:TetTask)->String {
        let day=Day(first.id-t.before),n=day.id-Day.today.id
        if t.done {
            let when=t.day.map{"Xong "+shortDate(Day($0))} ?? "Xong"
            return t.cost>0 ? when+" · "+dong(t.cost):when
        }
        let when:String
        if n<0 {when="Trễ \(-n) ngày"}
        else if n==0 {when="Hôm nay"}
        else if n==1 {when="Ngày mai"}
        else {
            let moon=day.lm==12 ? "\(day.ld) tháng Chạp":"âm "+day.lunar
            when=shortDate(day)+", "+moon
        }
        return t.cost>0 ? when+" · dự tính "+shortDong(t.cost):when
    }
    private static func tone(_ group:Int)->Color {
        switch group {case 0:return pine;case 1:return vermilion;case 2:return .orange;default:return .indigo}
    }
    private func chore(_ t:TetTask)->some View {
        let late = !t.done && first.id-t.before<Day.today.id
        return HStack(spacing:12) {
            Button {tick(t)} label:{
                Image(systemName:t.done ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(t.done ? Self.green:Porcelain.quiet).frame(width:34,height:44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel((t.done ? "Bỏ đánh dấu xong ":"Đánh dấu xong ")+t.title)
            Button {task=t} label:{
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:3) {
                        Text(t.title).font(.body.weight(.medium)).strikethrough(t.done).foregroundStyle(t.done ? Porcelain.quiet:Color.primary)
                        Text(due(t)).font(.subheadline).foregroundStyle(late ? Porcelain.red:Porcelain.quiet)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:4)
                    if t.remind && !t.done {Image(systemName:"bell.fill").font(.footnote).foregroundStyle(jadeText).accessibilityLabel("Có nhắc")}
                    Image(systemName:TetTask.icons[t.group]).font(.footnote).foregroundStyle(.white).frame(width:28,height:28)
                        .background(Self.tone(t.group).opacity(t.done ? 0.4:0.9),in:RoundedRectangle(cornerRadius:8)).accessibilityLabel(TetTask.groups[t.group])
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.swipeActions {Button("Xóa",role:.destructive){store.edit([t.id],calendar){$0.tasks.removeAll{$0.id==t.id}}}}
    }
    private func stages(_ open:[TetTask])->[(String,[TetTask])] {
        var late=[TetTask](),week=[TetTask](),early=[TetTask](),last=[TetTask]()
        for t in open {
            let n=first.id-t.before-Day.today.id
            if n<0 {late.append(t)} else if n<7 {week.append(t)} else if t.before>8 {early.append(t)} else {last.append(t)}
        }
        return [("Đã trễ",late),("Tuần này",week),("Trước ông Công ông Táo",early),("Tuần cuối năm",last)]
    }
    @ViewBuilder private var chores:some View {
        let all=book.tasks(year)
        let open=all.filter{!$0.done},done=all.filter(\.done)
        let now=Day.today.id
        let weeks=stages(open)
        Section {
            if all.isEmpty {
                EmptyHint(art:"Tet",title:"Chưa có việc nào",note:"Dùng danh sách mẫu gồm dọn nhà, mua sắm, cúng lễ và quà, rồi sửa theo nếp nhà mình.").listRowSeparator(.hidden)
                Button("Dùng danh sách mẫu"){store.edit([],calendar){$0.tasks+=TetBook.starter(year,today:Day.today.id)}}.buttonStyle(SolidAction()).bareRow(6).accessibilityIdentifier("tet.starter")
            } else {
                VStack(alignment:.leading,spacing:7) {
                    HStack {Text("Đã xong \(done.count)/\(all.count) việc").font(.headline);Spacer();Text("\(done.count*100/max(1,all.count))%").font(.headline.monospacedDigit()).foregroundStyle(jadeText)}
                    ProgressView(value:Double(done.count),total:Double(max(1,all.count))).tint(vermilion)
                }.padding(.vertical,5)
            }
        }.listSectionSpacing(8)
        Section {
            HStack(spacing:9) {
                Button("Thêm việc",systemImage:"plus"){task=TetTask(year:year,before:min(7,max(1,left)))}.buttonStyle(SoftAction(tone:vermilion,wide:true))
                if open.contains(where:{!$0.remind && first.id-$0.before>=now}) {
                    Button("Nhắc tất cả",systemImage:"bell.badge"){remindAll()}.buttonStyle(SoftAction(wide:true))
                }
            }.bareRow(9)
        }
        ForEach(weeks.indices,id:\.self){i in
            if !weeks[i].1.isEmpty {Section {ForEach(weeks[i].1){chore($0)}} header:{PartTitle(weeks[i].0)}}
        }
        if !done.isEmpty {Section {ForEach(done){chore($0)}} header:{PartTitle("Đã xong")}}
    }
    private var options:some View {
        Section {
            Toggle("Ghi vào Thu chi",isOn:Binding(get:{book.wallet},set:{switchWallet($0)}))
            Button {limit=true} label:{LabeledContent("Ngân sách Tết",value:(book.limits[year] ?? 0)>0 ? dong(book.limits[year] ?? 0):"Chưa đặt").foregroundStyle(.primary)}
            NavigationLink {CalendarWallet()} label:{Text("Mở Thu chi theo lịch")}
            if Set(book.years+[TetBook.season(.today)]).count>1 {
                Picker("Xem Tết",selection:$year) {
                    ForEach(Set(book.years+[TetBook.season(.today)]).sorted(by:>),id:\.self){Text(lunarYearName($0)+" "+String($0)).tag($0)}
                }
            }
        } header:{PartTitle("Sổ Tết")} footer:{Text("Khi bật, bao đã mừng, tiền được mừng và món đã mua có giá sẽ hiện trong Thu chi. Sửa số tiền ở bên nào cũng được.")}
    }
    var body:some View {
        SlabList {
            hero.bareRow()
            if !store.problem.isEmpty {Notice(store.problem,warning:true).bareRow(8)}
            SlabPicker("Phần",$part,[(0,"Lì xì"),(1,"Sắm Tết")]).bareRow(4)
            if part==0 {envelopes} else {chores}
            Section {
                Button {studio=true} label:{TetBanner(scene:0,over:"VIDEO CÓ NHẠC",title:"Làm thiệp Tết",note:"Gửi Zalo cho cả nhà")}.buttonStyle(PressDepth()).bareRow()
            }
            options
        }
        .paper().navigationTitle("Sổ Tết").navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented:$studio){TetStudio()}
        .onAppear {store.follow(calendar)}
        .onChange(of:phase){_,p in if p == .active {store.follow(calendar)}}
        .sheet(item:$gift){g in GiftSheet(gift:g,isNew:!book.gifts.contains{$0.id==g.id},book:book){saved in
            store.edit([saved.id],calendar){b in b.gifts.removeAll{$0.id==saved.id};b.gifts.append(saved)}
        }}
        .sheet(item:$task){t in TaskSheet(task:t,isNew:!book.tasks.contains{$0.id==t.id}){saved in
            store.edit([saved.id],calendar){b in b.tasks.removeAll{$0.id==saved.id};b.tasks.append(saved)}
        }}
        .sheet(item:$paid){t in AmountSheet(title:t.title,note:"Món này hết bao nhiêu? Bỏ qua nếu không cần ghi.",value:0,quick:[100_000,200_000,500_000,1_000_000,2_000_000]){n in
            store.edit([t.id],calendar){b in if let i=b.tasks.firstIndex(where:{$0.id==t.id}) {b.tasks[i].cost=n}}
        }}
        .sheet(isPresented:$limit){AmountSheet(title:"Ngân sách Tết",note:"Tính cả lì xì và sắm Tết. Để trống nếu không muốn đặt.",value:book.limits[year] ?? 0,quick:[5_000_000,10_000_000,15_000_000,20_000_000,30_000_000]){n in
            store.edit([],calendar){$0.limits[year]=n>0 ? n:nil}
        }}
        .sheet(isPresented:$family){KinPicker(known:Set(book.gifts(year,received:false).map{$0.name.lowercased()})){names in
            store.edit([],calendar){$0.gifts+=names.map{Lixi(year:year,name:$0.0,group:$0.1,amount:$0.1==1 ? 500_000:100_000)}}
        }}
        .navigationDestination(item:$card){g in TetStudio(recipient:g.name)}
    }
}

/// A note in the colour people know it by. Drawn as a plain slip, not as money.
private struct Banknote:View {
    let value:Int
    private var tone:Color {
        switch value {
        case 500_000:return Color(red:0.15,green:0.52,blue:0.66)
        case 200_000:return Color(red:0.76,green:0.36,blue:0.24)
        case 100_000:return Color(red:0.22,green:0.56,blue:0.36)
        case 50_000:return Color(red:0.72,green:0.35,blue:0.50)
        case 20_000:return Color(red:0.20,green:0.42,blue:0.70)
        case 10_000:return Color(red:0.66,green:0.55,blue:0.16)
        default:return Color(red:0.50,green:0.48,blue:0.46)
        }
    }
    var body:some View {
        Text(dong(value)).font(.subheadline.bold()).monospacedDigit().foregroundStyle(.white)
            .frame(width:118,height:44)
            .background(LinearGradient(colors:[tone.opacity(0.85),tone],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:8,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:6,style:.continuous).stroke(.white.opacity(0.45),lineWidth:1).padding(3))
    }
}
struct GiftSheet:View {
    @State var gift:Lixi
    let isNew:Bool
    let book:TetBook
    let save:(Lixi)->Bool
    @Environment(\.dismiss) private var dismiss
    @FocusState private var naming:Bool
    private var name:String {gift.name.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var day:Binding<Date> {Binding(get:{Day(gift.day ?? Day.today.id).date},set:{gift.day=Day($0).safe.id})}
    var body:some View {
        NavigationStack {
            SlabForm {
                Section {
                    TextField(gift.received ? "Ai mừng?":"Mừng ai?",text:$gift.name).font(titleFace(22)).focused($naming).accessibilityIdentifier("tet.name")
                    if gift.received {TextField("Mừng bé nào? (không bắt buộc)",text:Binding(get:{gift.child ?? ""},set:{gift.child=$0.isEmpty ? nil:$0}))}
                    if let old=book.before(gift.name,gift.year,received:gift.received) {
                        Button("Năm \(String(old.year)) là "+dong(old.amount)+". Dùng lại"){gift.amount=old.amount}.buttonStyle(SoftAction(tone:.orange,wide:true)).cardRow()
                    }
                }
                Section {
                    DongField(hint:"Số tiền",value:$gift.amount,quick:[20_000,50_000,100_000,200_000,500_000,1_000_000])
                } header:{PartTitle("Số tiền")}
                if !gift.received {
                    Section {
                        Picker("Nhóm",selection:$gift.group){ForEach(Lixi.groups.indices,id:\.self){Label(Lixi.groups[$0],systemImage:Lixi.icons[$0]).tag($0)}}
                        Toggle("Đã mừng",isOn:Binding(get:{gift.done},set:{gift.done=$0;gift.day=$0 ? Day.today.id:nil}))
                    }
                }
                if gift.done {Section {DatePicker("Ngày",selection:day,displayedComponents:.date)}}
                Button("Lưu"){
                    gift.name=name
                    if save(gift) {dismiss()}
                }.buttonStyle(SolidAction()).disabled(name.isEmpty || (gift.received && gift.amount==0)).bareRow(4).accessibilityIdentifier("tet.save")
            }.paper().navigationTitle(isNew ? (gift.received ? "Tiền được mừng":"Thêm bao lì xì"):"Sửa").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
            .onAppear{if isNew {naming=true}}
        }.presentationDetents([.large])
    }
}
struct TaskSheet:View {
    @State var task:TetTask
    let isNew:Bool
    let save:(TetTask)->Bool
    @Environment(\.dismiss) private var dismiss
    private var first:Int {TetBook.first(task.year)?.id ?? Day.today.id}
    private var name:String {task.title.trimmingCharacters(in:.whitespacesAndNewlines)}
    var body:some View {
        NavigationStack {
            SlabForm {
                Section {
                    TextField("Việc cần làm",text:$task.title,axis:.vertical).font(titleFace(22))
                    Picker("Nhóm",selection:$task.group){ForEach(TetTask.groups.indices,id:\.self){Label(TetTask.groups[$0],systemImage:TetTask.icons[$0]).tag($0)}}
                }
                Section {
                    DatePicker("Ngày làm",selection:Binding(get:{Day(first-task.before).date},set:{task.before=min(120,max(0,first-Day($0).id))}),in:Day(first-120).date...Day(first).date,displayedComponents:.date)
                    LabeledContent("Âm lịch",value:Day(first-task.before).lunar)
                    Toggle("Nhắc trong Kế hoạch",isOn:$task.remind).disabled(task.done)
                } footer:{Text("Nhắc lúc 8 giờ sáng ngày làm.")}
                Section {
                    DongField(hint:task.done ? "Đã chi":"Dự tính",value:$task.cost)
                } header:{PartTitle(task.done ? "Đã chi":"Dự tính")} footer:{Text("Khi việc được đánh dấu xong, số tiền này vào Thu chi, nhóm "+Wallet.groups[task.spend]+".")}
                Button("Lưu"){task.title=name;if save(task) {dismiss()}}.buttonStyle(SolidAction()).disabled(name.isEmpty).bareRow(4)
            }.paper().navigationTitle(isNew ? "Thêm việc":"Sửa việc").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }
    }
}
struct AmountSheet:View {
    let title:String
    let note:String
    @State var value:Int
    let quick:[Int]
    let save:(Int)->Bool
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            SlabForm {
                Section {DongField(hint:"Số tiền",value:$value,quick:quick)} footer:{Text(note)}
                Button("Lưu"){if save(value) {dismiss()}}.buttonStyle(SolidAction()).bareRow(4)
            }.paper().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Bỏ qua"){dismiss()}}}
        }.presentationDetents([.medium,.large])
    }
}
/// Living relatives from the family tree, children first.
private struct KinPicker:View {
    let known:Set<String>
    let add:([(String,Int)])->Bool
    @Environment(\.dismiss) private var dismiss
    @State private var people=[Kin]()
    @State private var chosen=Set<UUID>()
    @State private var loaded=false
    private func age(_ k:Kin)->Int? {k.birthday.map{Day.today.y-Day($0).y}}
    private func group(_ k:Kin)->Int {let a=age(k) ?? 30;return a<=18 ? 0:a>=58 ? 1:2}
    var body:some View {
        NavigationStack {
            SlabList {
                if loaded && people.isEmpty {EmptyHint(art:"MemoryTree",title:"Không còn ai để thêm",note:"Thêm người thân trong Cá nhân, mục Gia phả, rồi quay lại đây.").listRowSeparator(.hidden)}
                ForEach(people){k in
                    let on=chosen.contains(k.id)
                    Button {if !chosen.insert(k.id).inserted {chosen.remove(k.id)}} label:{
                        HStack(spacing:12) {
                            Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(on ? jadeText:Porcelain.quiet)
                            VStack(alignment:.leading,spacing:2) {
                                Text(k.name).font(.headline).foregroundStyle(.primary)
                                Text(age(k).map{"\($0) tuổi · "+Lixi.groups[group(k)]} ?? Lixi.groups[group(k)]).font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                            Spacer()
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
                }
            }.paper().navigationTitle("Chọn từ gia phả").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}
                ToolbarItem(placement:.confirmationAction){Button("Thêm \(chosen.count)"){if add(people.filter{chosen.contains($0.id)}.map{($0.name,group($0))}) {dismiss()}}.disabled(chosen.isEmpty)}
            }
            .task {
                let list=(try? KinStorage.load().people) ?? []
                people=list.filter{$0.memorial==nil && !$0.name.isEmpty && !known.contains($0.name.lowercased())}.sorted{(age($0) ?? 200)<(age($1) ?? 200)}
                loaded=true
            }
        }
    }
}

#if targetEnvironment(simulator)
/// Pages 82 to 86 of the screenshot run.
struct TetProof:View {
    let page:Int
    static let pages=82..<87
    static var sample:TetBook {
        let year=TetBook.season(.today),now=Day.today.id
        var b=TetBook()
        let rows:[(String,Int,Int,Bool)]=[("Bé Na",0,200_000,true),("Bé Tôm",0,200_000,false),("Cu Bin nhà cô Hoa",0,100_000,false),("Ông bà nội",1,1_000_000,false),("Bà ngoại",1,1_000_000,true),("Bác Hai",2,500_000,false),("Con chị Lan tầng 5",3,50_000,false)]
        b.gifts=rows.map{Lixi(year:year,name:$0.0,group:$0.1,amount:$0.2,done:$0.3,day:$0.3 ? now:nil)}
        b.gifts.append(Lixi(year:year-1,name:"Bé Tôm",amount:100_000,done:true,day:now-320))
        b.gifts.append(Lixi(year:year,name:"Bác Hai",amount:300_000,received:true,child:"bé Na",done:true,day:now))
        b.tasks=TetBook.starter(year)
        for i in [1,3] where b.tasks.indices.contains(i) {b.tasks[i].done=true;b.tasks[i].day=now;b.tasks[i].cost=120_000*i}
        if b.tasks.count>6 {b.tasks[6].cost=1_400_000;b.tasks[6].remind=true}
        b.limits[year]=12_000_000
        return b
    }
    var body:some View {
        switch page {
        case 82:TetBookPage(part:0,sample:Self.sample,notes:true)
        case 83:TetBookPage(part:1,sample:Self.sample)
        case 84:ScrollView {VStack(spacing:16){TetDoor()}.padding()}.paper().navigationTitle("Tết")
        case 85:TetStudio(recipient:"nhà bác Hai")
        default:TetFilmProof()
        }
    }
}
/// Leaves still pictures of every scene, then a small film, in Documents.
private struct TetFilmProof:View {
    @State private var note="Đang vẽ"
    private static func photo(_ w:Int,_ h:Int,_ name:String)->UIImage {
        UIGraphicsImageRenderer(size:CGSize(width:w,height:h)).image{c in
            UIColor(red:0.75,green:0.86,blue:0.9,alpha:1).setFill();c.fill(CGRect(x:0,y:0,width:w,height:h))
            if let art=UIImage(named:name) {
                let k=max(CGFloat(w)/art.size.width,CGFloat(h)/art.size.height)
                art.draw(in:CGRect(x:(CGFloat(w)-art.size.width*k)/2,y:(CGFloat(h)-art.size.height*k)/2,width:art.size.width*k,height:art.size.height*k))
            }
        }
    }
    var body:some View {
        Text(note).font(titleFace(24)).multilineTextAlignment(.center).padding().task {
            let busy=URL.documentsDirectory.appendingPathComponent("ProofBusy")
            try? Data("1".utf8).write(to:busy)
            defer{try? FileManager.default.removeItem(at:busy)}
            let photos=[Self.photo(1200,800,"HoiAn"),Self.photo(800,900,"TrangAn")]
            let result=await Task.detached(priority:.userInitiated){()->String in
                do {
                    for scene in 0..<3 {
                        var card=TetCard(scene:scene,title:scene,wish:TetStudio.wishes[scene].1,to:scene==1 ? "ông bà ngoại":"",from:"Gia đình Minh Anh",photos:photos)
                        if scene==2 {card.photos=[];card.pets=[0,1]}
                        let show=card.show
                        for (n,t) in [1.25,2.9,scene==2 ? 4.0:5.4,show.finale+2.62].enumerated() {
                            let image=try TetFilm.still(card,at:t,wide:540,tall:960)
                            try image.jpegData(compressionQuality:0.8)?.write(to:URL.documentsDirectory.appendingPathComponent("Proof-Thiep-\(scene)-\(n).jpg"))
                        }
                    }
                    let film=try await TetFilm.make(TetCard(wish:"Bình an",photos:[]),size:.small){_ in}
                    let asset=AVURLAsset(url:film)
                    let length=try await asset.load(.duration).seconds
                    let sound=try await asset.loadTracks(withMediaType:.audio).count,picture=try await asset.loadTracks(withMediaType:.video).count
                    guard sound==1,picture==1,abs(length-TetShow(photos:0).length)<0.2 else{return "Phim sai: \(sound) \(picture) \(length)"}
                    return String(format:"Phim đủ hình và tiếng, %.1f giây",length)
                } catch {return "Lỗi: "+error.localizedDescription}
            }.value
            note=result
            try? Data(result.utf8).write(to:URL.documentsDirectory.appendingPathComponent("TetFilm.txt"))
        }
    }
}
#endif
