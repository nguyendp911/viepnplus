import SwiftUI

struct AgendaProgress:View {
    let events:[Reminder]
    var body:some View {
        let today=Day.today
        let list=events.filter{$0.occurs(today)}
        let done=list.filter{$0.done(today)}.count
        let pending=list.filter{!$0.done(today)}.min{$0.clock<$1.clock}
        HStack(spacing:15){
            ZStack {
                Circle().stroke(.white.opacity(0.19),lineWidth:6)
                Circle().trim(from:0,to:CGFloat(done)/CGFloat(max(1,list.count)))
                    .stroke(wheat,style:StrokeStyle(lineWidth:6,lineCap:.round)).rotationEffect(.degrees(-90))
                if list.isEmpty {Image(systemName:"calendar").font(.title2)}
                else {Text("\(done)/\(list.count)").font(.headline).minimumScaleFactor(0.5).lineLimit(1)}
            }.frame(width:64,height:64)
            VStack(alignment:.leading,spacing:5){
                Text("HÔM NAY  ·  "+today.label).font(.caption.bold()).foregroundStyle(wheat)
                if let next=pending {
                    Text(next.title).font(titleFace(20)).lineLimit(2)
                    Text(planTime(next.clock)+"  ·  "+(next.familyName.isEmpty ? "Chưa hoàn thành":next.familyName)).font(.subheadline)
                } else {
                    Text(list.isEmpty ? "Hôm nay còn trống":"Đã xong việc hôm nay").font(titleFace(19))
                }
            }
            Spacer(minLength:0)
        }.padding(18).foregroundStyle(.white)
        .background(LinearGradient(colors:[pine,Color(red:0.07,green:0.39,blue:0.34)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:20))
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
        let complete=e.done(date)
        let detail=[date.label,planTime(e.clock),e.familyName,Reminder.modes[e.mode]].filter{!$0.isEmpty}.joined(separator:" · ")
        return Button {b.edit=e} label:{
            HStack(spacing:11) {
                PrintMark(e.art,42)
                VStack(alignment:.leading,spacing:4){
                    HStack {
                        if e.priority==true {Image(systemName:"star.fill").foregroundStyle(.orange).font(.caption)}
                        Text(e.title).font(.headline).strikethrough(complete).lineLimit(2)
                    }
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
                if complete {Image(systemName:"checkmark.circle.fill").foregroundStyle(.green)}
                else {Circle().fill(inks[e.color]).frame(width:8,height:8)}
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
        .swipeActions(edge:.leading) {
            if e.occurs(.today) {
                Button(e.done(.today) ? "Mở lại hôm nay":"Xong hôm nay"){toggle(e)}.tint(pine)
            }
        }
        .swipeActions(allowsFullSwipe:false) {
            Button("Xóa",role:.destructive){removing=e}
        }
    }
    var body:some View {
        let rows=PlanEntry.rows(b.events,today:.today,filter:filter,query:query)
        let open=rows.filter{$0.due != nil}
        let past=rows.filter{$0.due==nil}
        Section {
            Picker("Lọc kế hoạch",selection:$filter) {
                Text("Tất cả").tag(0)
                Text("Hôm nay").tag(1)
                Text("Ưu tiên").tag(2)
                Text("Gia đình").tag(3)
            }.pickerStyle(.segmented)
            if rows.isEmpty {
                if b.events.isEmpty {
                    ArtRow(art:"Bridge",title:"Chưa có sự kiện",subtitle:"Chạm dấu cộng để tạo lời nhắc đầu tiên.")
                } else {
                    Text("Không có lịch phù hợp. Thử đổi bộ lọc hoặc từ khóa.").foregroundStyle(.secondary)
                }
            }
            ForEach(open){entry in row(entry)}
        } header:{Text(filter==1 ? "Lịch hôm nay":"Kế hoạch đã lưu")}
        .confirmationDialog("Xóa sự kiện?",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),presenting:removing){item in
            Button(item.mode==0 ? "Xóa sự kiện":"Xóa toàn bộ lịch lặp",role:.destructive){b.save(b.events.filter{$0.id != item.id})}
            Button("Hủy",role:.cancel){}
        } message:{item in Text(item.title+(item.mode==0 ? "":" · Bao gồm tất cả các lần lặp."))}
        if !past.isEmpty {
            Section("Đã xong hoặc đã qua") {
                ForEach(past){entry in row(entry)}
            }
        }
    }
}
