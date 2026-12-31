import SwiftUI

struct AgendaProgress:View {
    let events:[Reminder]
    var body:some View {
        let today=Day.today
        let list=events.filter{$0.occurs(today)}
        let done=list.filter{$0.done(today)}.count
        let pending=list.filter{!$0.done(today)}.min{$0.clock<$1.clock}
        HeroSlab("Booking") {
            VStack(alignment:.leading,spacing:6){
                if let next=pending {
                    Text("Xong \(done) trên \(list.count) việc").font(.subheadline.weight(.semibold)).foregroundStyle(wheat)
                    Text(next.title).font(titleFace(21)).lineLimit(2)
                    Text(planTime(next.clock)+"  ·  "+(next.familyName.isEmpty ? "Việc kế tiếp":next.familyName)).font(.subheadline)
                } else {
                    Text(list.isEmpty ? "Hôm nay còn trống":"Đã xong \(done) việc hôm nay").font(titleFace(21))
                    Text(list.isEmpty ? "Chạm dấu cộng để thêm việc":"Phần còn lại của ngày là của bạn").font(.subheadline).foregroundStyle(wheat)
                }
                if !list.isEmpty {Groove(part:Double(done)/Double(list.count)).padding(.top,4)}
            }
        }.accessibilityElement(children:.combine)
    }
}

struct SavedAgenda:View {
    @EnvironmentObject private var b:Book
    @State private var filter=0
    @State private var removing:Reminder?
    let query:String
    private func toggle(_ event:Reminder) {
        var list=b.events
        guard let i=list.firstIndex(where:{$0.id==event.id}) else{return}
        var completed=Set(list[i].completed ?? [])
        let id=Day.today.id
        if !completed.insert(id).inserted {completed.remove(id)}
        list[i].completed=completed.sorted()
        b.save(list)
    }
    private func row(_ entry:PlanEntry)->some View {
        let e=entry.event
        let date=Day(entry.due ?? e.start)
        let complete=e.done(date),today=e.occurs(.today)
        let detail=[today ? "Hôm nay":weekdays[date.week],planTime(e.clock),e.familyName,Reminder.modes[e.mode]].filter{!$0.isEmpty}.joined(separator:" · ")
        return HStack(spacing:10) {
            if today {
                Button {toggle(e)} label:{DoneMedallion(done:e.done(.today))}.buttonStyle(.plain)
                    .accessibilityLabel(e.done(.today) ? "Mở lại hôm nay":"Xong hôm nay").frame(width:46)
            } else {DateBadge(day:date).opacity(complete ? 0.6:1)}
            Button {b.edit=e} label:{
                HStack(spacing:10) {
                    VStack(alignment:.leading,spacing:4){
                        HStack(spacing:5) {
                            if e.priority==true {Image(systemName:"star.fill").foregroundStyle(.orange).font(.caption).accessibilityLabel("Ưu tiên")}
                            Text(e.title).font(.headline).strikethrough(complete).foregroundStyle(complete ? Porcelain.quiet:Color.primary).lineLimit(2)
                        }
                        HStack(spacing:6) {
                            Circle().fill(inks[e.color]).frame(width:7,height:7)
                            Text(detail).font(.caption).foregroundStyle(Porcelain.quiet)
                        }
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                    PrintMark(e.art,46)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.tile(12)
        .contextMenu {
            if today {Button(e.done(.today) ? "Mở lại hôm nay":"Xong hôm nay",systemImage:"checkmark.circle"){toggle(e)}}
            Button("Xóa",systemImage:"trash",role:.destructive){removing=e}
        }
    }
    var body:some View {
        let rows=PlanEntry.rows(b.events,today:.today,filter:filter,query:query)
        let open=rows.filter{$0.due != nil}
        let past=rows.filter{$0.due==nil}
        VStack(alignment:.leading,spacing:11) {
            Text("Kế hoạch đã lưu").font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            // Nothing to filter yet.
            if !b.events.isEmpty {SlabPicker("Lọc kế hoạch",$filter,[(0,"Tất cả"),(1,"Hôm nay"),(2,"Ưu tiên"),(3,"Gia đình")])}
            if rows.isEmpty {
                if b.events.isEmpty {EmptyHint(art:"Journal",title:"Chưa có kế hoạch nào",note:"Lịch hẹn, ngày giỗ và sinh nhật bạn thêm sẽ nằm ở đây.").tile()}
                else {Notice("Không có lịch phù hợp. Thử đổi bộ lọc hoặc từ khóa.")}
            }
            LazyVStack(spacing:9){ForEach(open){entry in row(entry)}}
            if !rows.isEmpty {Text("Nhấn giữ một việc để xóa.").font(.footnote).foregroundStyle(Porcelain.quiet).padding(.leading,4)}
            if !past.isEmpty {
                Text("Đã xong hoặc đã qua").font(titleFace(18)).padding(.leading,4).padding(.top,6).accessibilityAddTraits(.isHeader)
                LazyVStack(spacing:9){ForEach(past){entry in row(entry)}}
            }
        }
        .confirmationDialog("Xóa sự kiện?",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),presenting:removing){item in
            Button(item.mode==0 ? "Xóa sự kiện":"Xóa toàn bộ lịch lặp",role:.destructive){b.save(b.events.filter{$0.id != item.id})}
            Button("Hủy",role:.cancel){}
        } message:{item in Text(item.title+(item.mode==0 ? "":" · Bao gồm tất cả các lần lặp."))}
    }
}
