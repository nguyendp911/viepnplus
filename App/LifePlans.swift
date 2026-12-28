import SwiftUI
import Charts

struct SmartPack:View {
    @EnvironmentObject var book:Book
    @State private var tasks=[WorkRequest]()
    @State private var title=""
    @State private var minutes=30
    @State private var urgent=false
    @State private var end=Day(Day.today.id+2).date
    @State private var result=""
    var body:some View {
        let plan=LifePlanner.pack(tasks,around:book.events,from:Date())
        Form {
            Section("Thêm việc cần sắp xếp") {
                TextField("Tên việc",text:$title)
                DatePicker("Hạn cuối",selection:$end,in:Day.today.date...Day(Day.today.id+30).date,displayedComponents:.date)
                Stepper("Thời lượng · \(minutes) phút",value:$minutes,in:15...360,step:15)
                Toggle("Ưu tiên cao",isOn:$urgent)
                Button("Thêm vào hàng chờ"){
                    tasks.append(WorkRequest(title:title,minutes:minutes,urgent:urgent,deadline:Day(end).id))
                    title="";result=""
                }.disabled(title.trimmingCharacters(in:.whitespaces).isEmpty)
            }
            Section("Ưu tiên rồi đến hạn gần nhất"){
                ForEach(tasks){t in
                    Text((t.urgent ? "★ ":"")+t.title+" · \(t.minutes) phút · "+Day(t.deadline).label)
                }.onDelete{tasks.remove(atOffsets:$0)}
            }
            if !tasks.isEmpty {
                Section("Đề xuất từ 8 đến 20 giờ"){
                    ForEach(plan.0){row in
                        LabeledContent(row.title,value:Day(row.start).label+" · "+planTime(row.clock))
                    }
                    ForEach(Array(plan.1.enumerated()),id:\.offset){_,name in Text("Chưa đủ giờ trống · "+name).foregroundStyle(.orange)}
                    Button("Lưu \(plan.0.count) việc vào Kế hoạch"){
                        if book.save(book.events+plan.0) {
                            var saved=plan.0
                            tasks.removeAll{ t in
                                guard let i=saved.firstIndex(where:{$0.title==t.title && $0.minutes==t.minutes && $0.priority==t.urgent}) else{return false}
                                saved.remove(at:i);return true
                            }
                            result="Đã lưu lịch đề xuất."
                        }
                    }.disabled(plan.0.isEmpty)
                }
            }
            if !result.isEmpty {Text(result)}
        }.navigationTitle("Xếp lịch tự động")
    }
}

struct ShiftPlanner:View {
    @EnvironmentObject var book:Book
    @State private var start=Day.today.date
    @State private var pattern=[1,1,2,2,3,3,0,0]
    @State private var hours=[0,6,14,22]
    @State private var length=8
    @State private var extra=0
    @State private var span=28
    @State private var status=""
    @State private var undo:UUID?
    @State private var confirm=false
    var body:some View {
        let all=LifePlanner.rotation(day:Day(start).id,pattern:pattern,hours:hours,span:span,length:length,extra:extra)
        let list=all.filter{row in !book.events.contains{$0.shiftBatch != nil && $0.start==row.start}}
        let clashes=list.filter{!DayPlan(Day($0.start),book.events).free($0.clock,$0.minutes)}
        Form {
            Section("Chạm để ghép chu kỳ ca") {
                Text(pattern.map{LifePlanner.shifts[$0]}.joined(separator:" → ")).font(.headline)
                HStack {ForEach(0..<4,id:\.self){i in Button(LifePlanner.shifts[i]){pattern.append(i)}.disabled(pattern.count>=31)}}.buttonStyle(.bordered)
                Button("Bỏ ca cuối"){_=pattern.popLast()}.disabled(pattern.isEmpty)
                Button("Làm lại chu kỳ"){pattern=[]}
                ForEach(1...3,id:\.self){i in Stepper("Ca "+LifePlanner.shifts[i]+" · \(hours[i])h",value:$hours[i],in:0...23)}
                Stepper("Ca dài \(length) giờ",value:$length,in:1...12)
                Stepper("Tăng ca \(extra) phút",value:$extra,in:0...300,step:30)
                DatePicker("Ngày bắt đầu",selection:$start,displayedComponents:.date)
                Stepper("Lập lịch \(span) ngày",value:$span,in:7...91,step:7)
            }
            Section("Xem lại · \(list.count) ca mới") {
                if all.count != list.count {Text("Đã bỏ qua ngày có ca trong Kế hoạch.")}
                if !clashes.isEmpty {Text("\(clashes.count) ca trùng lịch hiện có.").foregroundStyle(.orange)}
                ForEach(list){r in
                    HStack {Text(Day(r.start).label);Spacer();Text(r.title+" · "+planTime(r.clock))}
                }
                Button("Lưu lịch ca"){confirm=true}.disabled(list.isEmpty)
                if !status.isEmpty {Text(status)}
                if let id=undo {Button("Hoàn tác lần thêm vừa rồi"){if book.save(book.events.filter{$0.shiftBatch != id}) {undo=nil;status="Đã hoàn tác."}}}
            }
        }.navigationTitle("Lịch ca xoay")
            .confirmationDialog("Thêm \(list.count) ca, gồm \(clashes.count) ca trùng lịch?",isPresented:$confirm,titleVisibility:.visible){
                Button("Thêm vào Kế hoạch"){
                    if book.save(book.events+list){status="Đã thêm \(list.count) ca.";undo=list.first?.shiftBatch}
                }
            }
    }
}

struct CalendarWallet:View {
    @EnvironmentObject var book:Book
    @State private var date=Day.today.date
    @State private var name=""
    @State private var amount=""
    @State private var income=false
    @State private var repeatMonth=false
    @State private var edit:Reminder?
    private var value:Int {Int(amount.filter(\.isNumber)) ?? 0}
    private func vnd(_ n:Int)->String {n.formatted(.number.locale(Locale(identifier:"vi_VN")))+" đ"}
    private var rows:[Reminder] {
        let first=Day(date).first
        return book.events.filter{$0.money != nil && ($0.next(first) ?? Int.max)<first+Day(date).count}
            .sorted{($0.next(first) ?? 0)<($1.next(first) ?? 0)}
    }
    var body:some View {
        let list=rows
        let received=list.compactMap(\.money).filter{$0>0}.reduce(0,+)
        let paid=list.compactMap(\.money).filter{$0<0}.reduce(0,+)
        Form {
            Section("Dự kiến tháng \(Day(date).m)") {
                DatePicker("Ngày",selection:$date,displayedComponents:.date)
                LabeledContent("Thu",value:vnd(received))
                LabeledContent("Chi",value:vnd(paid))
                LabeledContent("Chênh lệch",value:vnd(received+paid)).bold()
            }
            Section("Thêm khoản thu chi") {
                Picker("Loại",selection:$income){Text("Chi").tag(false);Text("Thu").tag(true)}.pickerStyle(.segmented)
                TextField("Tên khoản",text:$name)
                TextField("Số tiền VND",text:$amount).keyboardType(.numberPad)
                Toggle("Lặp hằng tháng",isOn:$repeatMonth)
                Button("Ghi lịch và nhắc lúc 8 giờ"){
                    var r=Reminder(start:Day(date).safe.id,title:name,mode:repeatMonth ? 3:0,category:7)
                    r.money=income ? value:-value
                    if book.save(book.events+[r]) {name="";amount=""}
                }.disabled(name.isEmpty || !(1...1_000_000_000_000).contains(value))
            }
            Section("Lịch thanh toán") {
                ForEach(list){r in
                    Button {edit=r} label:{
                        LabeledContent("\(Day(r.next(Day(date).first) ?? r.start).d) · "+r.title,value:vnd(r.money ?? 0))
                    }
                }
            }
        }.navigationTitle("Thu chi theo lịch").sheet(item:$edit){Editor(item:$0)}
    }
}

struct WeekReview:View {
    @EnvironmentObject var book:Book
    @State private var week=0
    var body:some View {
        let first=Day.today.id-Day.today.week+week*7
        let values=LifePlanner.summary(book.events,from:first)
        let total=values.reduce(0,+)
        let count=book.events.flatMap{$0.completed ?? []}.filter{(first..<first+7).contains($0)}.count
        List {
            HStack {Button("Trước"){week-=1};Spacer();Button("Tuần này"){week=0};Spacer();Button("Sau"){week+=1}}.buttonStyle(.bordered)
            Text(Day(first).label+" – "+Day(first+6).label).font(titleFace(19))
            if total>0 {
                Chart(Array(values.indices),id:\.self){i in
                    SectorMark(angle:.value("Phút",values[i]),innerRadius:.ratio(0.62),angularInset:2)
                        .foregroundStyle(by:.value("Nhóm",LifePlanner.areas[i]))
                }.frame(height:218)
            }
            ForEach(0..<4,id:\.self){i in LabeledContent(LifePlanner.areas[i],value:"\(values[i]/60) giờ \(values[i]%60) phút")}
            LabeledContent("Đã hoàn thành",value:"\(count) việc")
            Text("Tính từ thời lượng đã lên lịch. Các cuộc hẹn trùng nhau được tính riêng. Mở chi tiết lịch để chọn nhóm.").font(.footnote)
        }.navigationTitle("Một tuần của bạn")
    }
}

struct SeoulCalendar:View {
    @State private var date=Date()
    private var kr:Calendar {var c=vn;c.timeZone=TimeZone(identifier:"Asia/Seoul") ?? zone;return c}
    private func stamp(_ c:Calendar)->String {
        let d=c.dateComponents([.day,.month,.year,.hour,.minute],from:date)
        return String(format:"%02d:%02d · %02d/%02d/%d",d.hour ?? 0,d.minute ?? 0,d.day ?? 1,d.month ?? 1,d.year ?? 0)
    }
    var body:some View {
        let day=Day(date).safe
        let local=Day(date.addingTimeInterval(Double(kr.timeZone.secondsFromGMT(for:date)-zone.secondsFromGMT(for:date)))).safe
        let list=(0..<75).map{Day(local.id+$0)}.filter{LifePlanner.korea($0) != nil || !$0.holiday.isEmpty}
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                DatePicker("Giờ Việt Nam",selection:$date)
                Button("Bây giờ"){date=Date()}
                HStack {PrintMark("DeskKarst",67);VStack(alignment:.leading){Text(stamp(vn)).bold();Text(day.holiday.isEmpty ? "Âm "+day.lunar:day.holiday)}}
                HStack {PrintMark("DeskKorean",67);VStack(alignment:.leading){Text(stamp(kr)).bold();Text(LifePlanner.korea(local) ?? "Seoul · Hàn Quốc")}}
                KoreanDaily(day:day).padding().background(pine,in:RoundedRectangle(cornerRadius:20))
                Text("Ngày đáng nhớ").font(titleFace(20))
                ForEach(list){d in
                    VStack(alignment:.leading) {
                        Text(d.label).font(.caption.bold())
                        if !d.holiday.isEmpty {Text("Việt Nam · "+d.holiday)}
                        if let event=LifePlanner.korea(d){Text("Hàn Quốc · "+event)}
                    }.frame(maxWidth:.infinity,alignment:.leading).tile()
                }
                Text("Lịch Hàn có các lễ dương lịch chính và ba lễ âm năm 2026–2027. Không bao gồm ngày nghỉ bù.").font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }.paper().navigationTitle("Việt Nam · Hàn Quốc")
    }
}
