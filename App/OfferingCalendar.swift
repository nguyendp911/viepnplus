import SwiftUI

struct OfferingCalendar:View {
    @EnvironmentObject private var book:Book
    /// Ticks by offering, and lines the family adds to a kind of day.
    @AppStorage("rites.done") private var doneData=Data()
    @AppStorage("rites.extra") private var extraData=Data()
    @State private var opened:String?
    @State private var extra=""
    private var done:[String:Set<String>] {(try? JSONDecoder().decode([String:Set<String>].self,from:doneData)) ?? [:]}
    private var extras:[String:[String]] {(try? JSONDecoder().decode([String:[String]].self,from:extraData)) ?? [:]}
    /// Every mùng một shares one list, every rằm another; festivals and giỗ keep their own.
    private func kind(_ o:Offering)->String {o.items==Offering.monthly ? (o.rite==0 ? "Mùng một":"Rằm"):o.title}
    private func toggle(_ o:Offering,_ item:String) {
        var all=done.filter{key,_ in (Int(key.prefix{$0.isNumber || $0=="-"}) ?? 0)>=Day.today.id-7}
        var ticks=all[o.id] ?? []
        if !ticks.insert(item).inserted {ticks.remove(item)}
        all[o.id]=ticks
        doneData=(try? JSONEncoder().encode(all)) ?? doneData
    }
    private func change(_ o:Offering,_ edit:(inout [String])->Void) {
        var all=extras
        edit(&all[kind(o),default:[]])
        extraData=(try? JSONEncoder().encode(all)) ?? extraData
    }
    private func remind(_ o:Offering) {
        var r=Reminder(start:max(Day.today.id,o.day-1),title:"Chuẩn bị "+o.title,hour:18)
        r.note=(o.items+(extras[kind(o)] ?? [])).joined(separator:"\n")
        r.category=o.items==Offering.memorial ? 0:(o.rite==0 ? 5:4)
        book.edit=r
    }
    private func distance(_ o:Offering)->String {
        let n=o.day-Day.today.id
        return n==0 ? "Hôm nay":n==1 ? "Ngày mai":"còn \(n) ngày"
    }
    @ViewBuilder private func list(_ o:Offering)->some View {
        let mine=extras[kind(o)] ?? []
        let ticks=done[o.id] ?? []
        ForEach(o.items+mine.filter{!o.items.contains($0)},id:\.self){item in
            let on=ticks.contains(item)
            Button {toggle(o,item)} label:{
                HStack(spacing:12) {
                    Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title3).foregroundStyle(on ? jadeText:Porcelain.quiet)
                    Text(item).strikethrough(on).foregroundStyle(on ? Porcelain.quiet:Color.primary).multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
            .swipeActions {
                if mine.contains(item) {Button("Bỏ",role:.destructive){change(o){$0.removeAll{$0==item}}}}
            }
        }
        HStack {
            TextField("Thêm món nhà mình hay cúng",text:$extra)
            Button("Thêm",systemImage:"plus"){
                let text=extra.trimmingCharacters(in:.whitespaces)
                if !text.isEmpty && !(o.items+mine).contains(text) {change(o){$0.append(text)}}
                extra=""
            }.buttonStyle(RoundAction()).disabled(extra.trimmingCharacters(in:.whitespaces).isEmpty)
        }
        HStack {
            Button("Nhắc chuẩn bị",systemImage:"bell.badge"){remind(o)}.buttonStyle(SoftAction(wide:true))
            if let rite=o.rite {
                NavigationLink {RiteReader(r:Rite.all[rite],x:Day(o.day))} label:{Text("Văn khấn").font(.subheadline.weight(.semibold))}.fixedSize()
            }
        }
    }
    var body:some View {
        let days=Offering.upcoming(.today,days:120,events:book.events)
        let first=days.first
        SlabList {
            if let next=first {
                let total=Set(next.items+(extras[kind(next)] ?? [])).count
                let ready=min(total,(done[next.id] ?? []).count)
                ToolHero(next.art,next.title,"\(distance(next)) · \(weekdays[Day(next.day).week]), \(Day(next.day).label)"){
                    VStack(alignment:.leading,spacing:7) {
                        Text("Đã chuẩn bị \(ready)/\(total)").font(.subheadline.weight(.semibold))
                        ProgressView(value:Double(ready),total:Double(max(1,total))).tint(wheat)
                    }
                }.bareRow()
            }
            Section {DoorRow("TetRoll","Mâm cúng và đi chợ","Xếp mâm, ra danh sách cần mua"){TrayPage()}}
            ForEach(days){o in
                let open=(opened ?? first?.id)==o.id
                Section {
                    Button {withAnimation{opened=open ? "":o.id};extra=""} label:{
                        HStack(spacing:8) {
                            DateLine(day:Day(o.day),title:o.title,detail:"Âm "+Day(o.day).lunar)
                            Text(distance(o)).font(.caption.weight(.semibold)).foregroundStyle(o.day-Day.today.id<=2 ? Porcelain.red:jadeText)
                            Image(systemName:open ? "chevron.up":"chevron.down").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                        }
                    }.buttonStyle(.plain)
                    if open {list(o)}
                }
            }
            Section {} footer:{Text("Danh sách gợi ý theo nếp chung. Mỗi nhà, mỗi vùng có cách sắm lễ riêng, bạn thêm món của nhà mình ở từng ngày.")}
        }.paper().pageTitle("Lịch cúng").navigationBarTitleDisplayMode(.inline)
    }
}
