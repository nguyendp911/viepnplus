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
    private var ready:Bool {!title.trimmingCharacters(in:.whitespaces).isEmpty}
    var body:some View {
        let plan=LifePlanner.pack(tasks,around:book.events,from:Date())
        SlabForm {
            ToolHero("WorldPlan","Xếp việc vào giờ trống","Ghi các việc cần làm, ViePN tìm giờ còn trống trước hạn.").bareRow()
            Section {
                TextField("Tên việc",text:$title).font(.title3)
                DatePicker("Hạn cuối",selection:$end,in:Day.today.date...Day(Day.today.id+30).date,displayedComponents:.date)
                Stepper(value:$minutes,in:15...360,step:15){LabeledContent("Thời lượng",value:"\(minutes) phút")}
                Toggle("Ưu tiên cao",isOn:$urgent)
                Button("Thêm vào hàng chờ"){
                    tasks.append(WorkRequest(title:title,minutes:minutes,urgent:urgent,deadline:Day(end).id))
                    title="";result=""
                }.buttonStyle(SolidAction()).disabled(!ready).cardRow()
            } header:{StepTitle(1,"Việc cần sắp xếp")}
            if !tasks.isEmpty {
                Section {
                    ForEach(tasks){t in
                        HStack(spacing:12) {
                            Image(systemName:t.urgent ? "star.fill":"circle.dotted").foregroundStyle(t.urgent ? Color.orange:Porcelain.quiet).frame(width:24)
                            VStack(alignment:.leading,spacing:2) {
                                Text(t.title).font(.headline)
                                Text("\(t.minutes) phút · Hạn "+Day(t.deadline).label).font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                        }
                    }.onDelete{tasks.remove(atOffsets:$0)}
                } header:{PartTitle("Hàng chờ")} footer:{Text("Ưu tiên trước, rồi đến hạn gần nhất. Vuốt sang trái để bỏ.")}
                Section {
                    ForEach(plan.0){row in
                        DateLine(day:Day(row.start),title:row.title,detail:weekdays[Day(row.start).week]+" · "+planTime(row.clock)+" – "+planTime((row.clock+row.minutes)%1440))
                    }
                    ForEach(Array(plan.1.enumerated()),id:\.offset){_,name in Notice("Chưa đủ giờ trống · "+name,warning:true).cardRow()}
                    Button("Lưu \(plan.0.count) việc vào Kế hoạch"){
                        if book.save(book.events+plan.0) {
                            var saved=plan.0
                            tasks.removeAll{ t in
                                guard let i=saved.firstIndex(where:{$0.title==t.title && $0.minutes==t.minutes && $0.priority==t.urgent}) else{return false}
                                saved.remove(at:i);return true
                            }
                            result="Đã lưu lịch đề xuất."
                        }
                    }.buttonStyle(SolidAction()).disabled(plan.0.isEmpty).cardRow()
                } header:{StepTitle(2,"Đề xuất từ 8 đến 20 giờ")}
            }
            if !result.isEmpty {Notice(result).bareRow()}
        }.paper().pageTitle("Xếp lịch tự động")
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
    static let tones:[Color]=[Color(red:0.55,green:0.60,blue:0.60),Color(red:0.93,green:0.58,blue:0.13),Color(red:0.10,green:0.56,blue:0.50),Color(red:0.33,green:0.31,blue:0.68)]
    /// One coloured cell per day, lined up under the weekday names.
    private func month(_ list:[Reminder],_ clashes:Set<Int>)->some View {
        let first=Day(start).id
        let blanks=Day(first).week
        let rows=Dictionary(list.map{($0.start,$0)},uniquingKeysWith:{a,_ in a})
        return VStack(spacing:9) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:4) {
                ForEach(0..<7,id:\.self){i in Text(i==6 ? "CN":"T\(i+2)").font(.caption2.bold()).foregroundStyle(Porcelain.quiet)}
                ForEach(0..<(blanks+span),id:\.self){i in
                    if i<blanks {Color.clear.frame(height:44)}
                    else {
                        let d=Day(first+i-blanks)
                        let kind=rows[d.id].map{min(3,max(0,$0.color))} ?? 0
                        VStack(spacing:1) {
                            Text(String(d.d)).font(.footnote.bold()).monospacedDigit()
                            Text(LifePlanner.shifts[kind]).font(.system(size:9,weight:.medium)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(kind==0 ? Porcelain.quiet:Color.white)
                        .frame(maxWidth:.infinity).frame(height:44)
                        .slab(in:RoundedRectangle(cornerRadius:10,style:.continuous),tone:kind==0 ? nil:Self.tones[kind],depth:2.5,soft:false)
                        .overlay(alignment:.topTrailing){
                            if clashes.contains(d.id) {Circle().fill(.white).frame(width:9,height:9).overlay(Circle().fill(vermilion).padding(1.5)).padding(3)}
                        }
                        .accessibilityElement(children:.ignore).accessibilityLabel(d.label+", "+LifePlanner.shifts[kind]+(clashes.contains(d.id) ? ", trùng lịch":""))
                    }
                }
            }
        }.padding(.vertical,6)
    }
    var body:some View {
        let all=LifePlanner.rotation(day:Day(start).id,pattern:pattern,hours:hours,span:span,length:length,extra:extra)
        let list=all.filter{row in !book.events.contains{$0.shiftBatch != nil && $0.start==row.start}}
        let clashes=list.filter{!DayPlan(Day($0.start),book.events).free($0.clock,$0.minutes)}
        SlabForm {
            ToolHero("Watch","Lịch làm việc theo ca","Ghép một chu kỳ, app tự trải ra nhiều tuần."){
                HStack(spacing:9) {
                    FigureTile(value:"\(list.count) ca",caption:"Sẽ thêm",icon:"calendar.badge.plus")
                    FigureTile(value:"\(list.reduce(0){$0+$1.minutes}/60) giờ",caption:"Giờ làm",icon:"clock.fill")
                }
            }.bareRow()
            Section {
                VStack(alignment:.leading,spacing:13) {
                    if pattern.isEmpty {Text("Chạm các nút bên dưới để ghép chu kỳ.").font(.subheadline).foregroundStyle(Porcelain.quiet)}
                    FlowRow {
                        ForEach(pattern.indices,id:\.self){i in
                            Text(LifePlanner.shifts[pattern[i]]).font(.footnote.bold()).foregroundStyle(.white)
                                .padding(.horizontal,11).padding(.vertical,8).slab(in:Capsule(),tone:Self.tones[pattern[i]],depth:3,soft:false)
                        }
                    }
                    HStack(spacing:7) {
                        ForEach(0..<4,id:\.self){i in
                            Button("+ "+LifePlanner.shifts[i]){pattern.append(i)}.buttonStyle(SoftAction(tone:Self.tones[i],wide:true)).disabled(pattern.count>=31)
                        }
                    }
                    HStack(spacing:7) {
                        Button("Bỏ ca cuối"){_=pattern.popLast()}.buttonStyle(SoftAction(wide:true)).disabled(pattern.isEmpty)
                        Button("Làm lại chu kỳ"){pattern=[]}.buttonStyle(SoftAction(wide:true)).disabled(pattern.isEmpty)
                    }
                }.padding(.vertical,6)
            } header:{StepTitle(1,"Chu kỳ ca")}
            Section {
                ForEach(1...3,id:\.self){i in
                    Stepper(value:$hours[i],in:0...23){
                        HStack(spacing:9) {Circle().fill(Self.tones[i]).frame(width:11,height:11);LabeledContent("Ca "+LifePlanner.shifts[i].lowercased(),value:"\(hours[i])h")}
                    }
                }
                Stepper(value:$length,in:1...12){LabeledContent("Mỗi ca",value:"\(length) giờ")}
                Stepper(value:$extra,in:0...300,step:30){LabeledContent("Tăng ca",value:"\(extra) phút")}
                DatePicker("Ngày bắt đầu",selection:$start,displayedComponents:.date)
                Stepper(value:$span,in:7...91,step:7){LabeledContent("Trải ra",value:"\(span/7) tuần")}
            } header:{StepTitle(2,"Giờ làm và thời gian")}
            Section {
                month(list,Set(clashes.map(\.start)))
                if all.count != list.count {Notice("Đã bỏ qua ngày có ca trong Kế hoạch.").cardRow()}
                if !clashes.isEmpty {Notice("\(clashes.count) ca trùng lịch hiện có, đánh dấu chấm đỏ.",warning:true).cardRow()}
                DisclosureGroup("Danh sách từng ca") {
                    ForEach(list){r in LabeledContent(weekdays[Day(r.start).week]+", "+shortDate(Day(r.start)),value:r.title+" · "+planTime(r.clock))}
                }
                Button("Lưu lịch ca"){confirm=true}.buttonStyle(SolidAction()).disabled(list.isEmpty).cardRow()
                if !status.isEmpty {Notice(status).cardRow()}
                if let id=undo {Button("Hoàn tác lần thêm vừa rồi"){if book.save(book.events.filter{$0.shiftBatch != id}) {undo=nil;status="Đã hoàn tác."}}}
            } header:{StepTitle(3,"Xem lại rồi lưu")}
        }.paper().pageTitle("Lịch ca xoay")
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
    @State private var group=0
    @State private var setting=false
    @State private var limitText=""
    @AppStorage("wallet.budget") private var budget=0
    private var value:Int {Int(amount.filter(\.isNumber)) ?? 0}
    private func vnd(_ n:Int)->String {n.formatted(.number.locale(Locale(identifier:"vi_VN")))+" đ"}
    private static let incomeTone=Porcelain.live
    private static let spendTone=Porcelain.red
    private func turn(_ n:Int){date=Day(date).safe.shift(n).date}
    private func chart(_ list:[WalletLine])->some View {
        Chart(list){r in
            BarMark(x:.value("Ngày",Day(r.day).d),y:.value("Số tiền",Double(r.amount)/1_000_000),width:8)
                .foregroundStyle(r.amount>0 ? Self.incomeTone:Self.spendTone).cornerRadius(3)
            RuleMark(y:.value("Mốc",0)).foregroundStyle(.secondary.opacity(0.45)).lineStyle(StrokeStyle(lineWidth:0.7))
        }
        .chartXScale(domain:0...Day(date).count+1)
        .chartXAxis {AxisMarks(values:[1,5,10,15,20,25,30]){AxisValueLabel()}}
        .chartYAxisLabel("triệu đồng")
        .frame(height:170).padding(.vertical,6)
        .accessibilityLabel("Biểu đồ thu chi theo ngày trong tháng")
    }
    private static let groupTones:[Color]=[Color(red:0.52,green:0.56,blue:0.58),Color(red:0.79,green:0.32,blue:0.20),Color(red:0.88,green:0.62,blue:0.12),Color(red:0.24,green:0.60,blue:0.36),
        Color(red:0.20,green:0.50,blue:0.72),Color(red:0.42,green:0.38,blue:0.74),Color(red:0.80,green:0.30,blue:0.46),Color(red:0.62,green:0.36,blue:0.60),Color(red:0.10,green:0.55,blue:0.55)]
    private func money(_ text:Binding<String>)->some View {
        HStack {
            TextField("Số tiền",text:text).keyboardType(.numberPad).font(.title3.bold()).monospacedDigit()
                .onChange(of:text.wrappedValue){_,typed in
                    let digits=String(typed.filter(\.isNumber).prefix(13))
                    let tidy=Int(digits).map{$0.formatted(.number.locale(Locale(identifier:"vi_VN")))} ?? ""
                    if tidy != typed {text.wrappedValue=tidy}
                }
            Text("đ").font(.title3).foregroundStyle(Porcelain.quiet)
        }
    }
    @ViewBuilder private func limits(_ spent:Int,_ before:Int)->some View {
        Section {
            if budget>0 {
                let share=Double(spent)/Double(budget),over=spent>budget
                VStack(alignment:.leading,spacing:8) {
                    HStack {
                        Text(over ? "Vượt "+vnd(spent-budget):"Còn "+vnd(budget-spent)).font(.headline).foregroundStyle(over ? Self.spendTone:Color.primary)
                        Spacer()
                        Text("\(Int((share*100).rounded()))%").font(.headline.monospacedDigit()).foregroundStyle(over ? Self.spendTone:jadeText)
                    }
                    ProgressView(value:min(1,share)).tint(over ? Self.spendTone:share>0.8 ? Color.orange:Self.incomeTone)
                    Text("Đã ghi "+vnd(spent)+" trên hạn mức "+vnd(budget)).font(.footnote).foregroundStyle(Porcelain.quiet)
                }.padding(.vertical,4)
            }
            if before>0 {
                let change=Int((Double(spent-before)/Double(before)*100).rounded())
                HStack(spacing:12) {
                    Image(systemName:change>0 ? "arrow.up.right":change<0 ? "arrow.down.right":"equal").font(.headline)
                        .foregroundStyle(change>0 ? Self.spendTone:Self.incomeTone).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:2) {
                        Text(change==0 ? "Chi bằng tháng trước":change>0 ? "Chi nhiều hơn tháng trước \(change)%":"Chi ít hơn tháng trước \(-change)%")
                            .foregroundStyle(change>0 ? Self.spendTone:Self.incomeTone)
                        Text("Tháng trước chi "+vnd(before)).font(.footnote).foregroundStyle(Porcelain.quiet)
                    }
                }.accessibilityElement(children:.combine)
            }
            Button(budget>0 ? "Đổi hạn mức":"Đặt hạn mức chi",systemImage:"gauge.with.dots.needle.67percent"){
                limitText=budget>0 ? budget.formatted(.number.locale(Locale(identifier:"vi_VN"))):"";setting=true
            }.buttonStyle(SoftAction(wide:true)).cardRow()
        } header:{PartTitle("Hạn mức tháng")}
    }
    @ViewBuilder private func groups(_ list:[(group:Int,total:Int)],_ spent:Int)->some View {
        if !list.isEmpty {
            Section {
                ForEach(list,id:\.group){row in
                    HStack(spacing:12) {
                        Image(systemName:Wallet.icons[row.group]).font(.subheadline).foregroundStyle(.white).frame(width:34,height:34).slab(in:RoundedRectangle(cornerRadius:10,style:.continuous),tone:Self.groupTones[row.group],depth:3,soft:false)
                        VStack(alignment:.leading,spacing:6) {
                            HStack {
                                Text(Wallet.groups[row.group]).font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(vnd(row.total)).font(.subheadline).monospacedDigit()
                            }
                            ProgressView(value:Double(row.total),total:Double(max(1,spent))).tint(Self.groupTones[row.group])
                        }
                    }.padding(.vertical,2).accessibilityElement(children:.combine)
                }
            } header:{PartTitle("Chi theo nhóm")}
        }
    }
    private func detail(_ r:WalletLine)->String {
        let cycle=r.item.mode>0 ? Reminder.modes[r.item.mode]:weekdays[Day(r.day).week]
        let kind=r.item.spend ?? 0
        guard r.amount<0,Wallet.groups.indices.contains(kind) else{return cycle}
        return Wallet.groups[kind]+" · "+cycle
    }
    private var limitSheet:some View {
        NavigationStack {
            SlabForm {
                Section {money($limitText)} footer:{Text("Dùng chung cho mọi tháng. Để trống nếu không muốn đặt hạn mức.")}
                Button("Lưu hạn mức"){budget=Int(limitText.filter(\.isNumber)) ?? 0;setting=false}.buttonStyle(SolidAction()).bareRow(10)
            }.paper().pageTitle("Hạn mức chi mỗi tháng").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){setting=false}}}
        }.presentationDetents([.medium])
    }
    var body:some View {
        let list=Wallet.month(book.events,of:Day(date))
        let received=Wallet.earned(list),paid = -Wallet.spent(list)
        let before=Wallet.spent(Wallet.month(book.events,of:Day(date).safe.shift(-1)))
        SlabForm {
            ToolHero("Gift","Tháng \(Day(date).m) · "+String(Day(date).y),"Dự kiến theo các khoản đã ghi."){
                VStack(alignment:.leading,spacing:12) {
                    VStack(alignment:.leading,spacing:2) {
                        Text("Chênh lệch").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                        Text((received+paid>0 ? "+":"")+vnd(received+paid)).font(titleFace(31)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                    }.accessibilityElement(children:.combine)
                    HStack(spacing:9) {
                        FigureTile(value:vnd(received),caption:"Thu",icon:"arrow.down.left",tone:Color(red:0.62,green:0.96,blue:0.76))
                        FigureTile(value:vnd(-paid),caption:"Chi",icon:"arrow.up.right",tone:Color(red:1,green:0.76,blue:0.64))
                    }
                    HStack {
                        Button("Tháng trước",systemImage:"chevron.left"){turn(-1)}.buttonStyle(RoundAction(tone:.white))
                        Spacer()
                        if Day(date).first != Day.today.first {Button("Tháng này"){date=Day.today.date}.buttonStyle(SoftAction(tone:.white))}
                        Spacer()
                        Button("Tháng sau",systemImage:"chevron.right"){turn(1)}.buttonStyle(RoundAction(tone:.white))
                    }
                }
            }.bareRow()
            limits(-paid,before)
            groups(Wallet.byGroup(list),-paid)
            Section {
                if list.isEmpty {EmptyHint(art:"Contract",title:"Chưa có khoản nào",note:"Ghi tiền nhà, tiền điện hoặc lương để xem cả tháng ở đây.")}
                else {
                    chart(list)
                    ForEach(list){r in
                        let n=r.amount
                        Button {edit=r.item} label:{
                            HStack(spacing:8) {
                                DateLine(day:Day(r.day),title:r.item.title,detail:detail(r))
                                Text((n>0 ? "+":"")+vnd(n)).font(.subheadline.bold()).monospacedDigit().foregroundStyle(n>0 ? Self.incomeTone:Self.spendTone).lineLimit(1).minimumScaleFactor(0.7)
                            }
                        }.buttonStyle(.plain)
                    }
                }
            } header:{PartTitle("Lịch thanh toán")}
            Section {
                SlabPicker("Loại",$income,[(false,"Chi"),(true,"Thu")])
                TextField("Tên khoản",text:$name)
                money($amount)
                if !income {
                    Picker("Nhóm",selection:$group){ForEach(Wallet.groups.indices,id:\.self){Text(Wallet.groups[$0]).tag($0)}}
                }
                DatePicker("Ngày",selection:$date,displayedComponents:.date)
                Toggle("Lặp hằng tháng",isOn:$repeatMonth)
                Button("Ghi lịch và nhắc lúc 8 giờ"){
                    var r=Reminder(start:Day(date).safe.id,title:name,mode:repeatMonth ? 3:0,category:7)
                    r.money=income ? value:-value
                    if !income {r.spend=group}
                    if book.save(book.events+[r]) {name="";amount=""}
                }.buttonStyle(SolidAction()).disabled(name.isEmpty || !(1...1_000_000_000_000).contains(value)).cardRow()
            } header:{PartTitle("Thêm khoản thu chi")}
        }.paper().pageTitle("Thu chi theo lịch").sheet(item:$edit){Editor(item:$0)}.sheet(isPresented:$setting){limitSheet}
    }
}

struct WeekReview:View {
    @EnvironmentObject var book:Book
    @State private var week=0
    private static let tones:[Color]=[Color(red:0.10,green:0.56,blue:0.50),Color(red:0.86,green:0.34,blue:0.20),Color(red:0.93,green:0.66,blue:0.20),Color(red:0.42,green:0.42,blue:0.72)]
    private static let icons=["briefcase.fill","house.fill","leaf.fill","square.grid.2x2.fill"]
    private func length(_ n:Int)->String {n<60 ? "\(n) phút":n%60==0 ? "\(n/60) giờ":"\(n/60) giờ \(n%60) phút"}
    var body:some View {
        let first=Day.today.id-Day.today.week+week*7
        let values=LifePlanner.summary(book.events,from:first)
        let total=values.reduce(0,+)
        let count=book.events.flatMap{$0.completed ?? []}.filter{(first..<first+7).contains($0)}.count
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("DeskBonsai",week==0 ? "Tuần này":week == -1 ? "Tuần trước":week==1 ? "Tuần sau":"Tuần "+shortDate(Day(first)),Day(first).label+" – "+Day(first+6).label){
                    VStack(spacing:12) {
                        HStack(spacing:9) {
                            FigureTile(value:length(total),caption:"Đã lên lịch",icon:"clock.fill")
                            FigureTile(value:"\(count) việc",caption:"Hoàn thành",icon:"checkmark.circle.fill")
                        }
                        HStack {
                            Button("Tuần trước",systemImage:"chevron.left"){week-=1}.buttonStyle(RoundAction(tone:.white))
                            Spacer()
                            if week != 0 {Button("Về tuần này"){week=0}.buttonStyle(SoftAction(tone:.white))}
                            Spacer()
                            Button("Tuần sau",systemImage:"chevron.right"){week+=1}.buttonStyle(RoundAction(tone:.white))
                        }
                    }
                }
                if total>0 {
                    VStack(spacing:18) {
                        Chart(Array(values.indices),id:\.self){i in
                            SectorMark(angle:.value("Phút",values[i]),innerRadius:.ratio(0.68),angularInset:2)
                                .cornerRadius(5).foregroundStyle(Self.tones[i])
                        }
                        .frame(height:210).accessibilityLabel("Tỉ lệ thời gian theo nhóm")
                        .overlay {
                            VStack(spacing:1) {
                                Text(String(format:"%.1f",Double(total)/60)).font(titleFace(34)).monospacedDigit()
                                Text("giờ").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }.accessibilityHidden(true)
                        }
                        ForEach(0..<4,id:\.self){i in
                            HStack(spacing:12) {
                                Image(systemName:Self.icons[i]).font(.footnote).foregroundStyle(.white).frame(width:32,height:32).slab(in:RoundedRectangle(cornerRadius:10,style:.continuous),tone:Self.tones[i],depth:3,soft:false)
                                VStack(spacing:6) {
                                    HStack {
                                        Text(LifePlanner.areas[i]).font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text(length(values[i])).font(.subheadline).monospacedDigit().foregroundStyle(Porcelain.quiet)
                                    }
                                    ProgressView(value:Double(values[i]),total:Double(total)).tint(Self.tones[i])
                                }
                            }.accessibilityElement(children:.combine)
                        }
                    }.tile(18)
                } else {
                    EmptyHint(art:"Journal",title:"Tuần này còn trống",note:"Thêm lịch trong Kế hoạch để thấy thời gian chia cho công việc, gia đình và nghỉ ngơi.").tile()
                }
                Text("Tính từ thời lượng đã lên lịch. Các cuộc hẹn trùng nhau được tính riêng. Mở chi tiết lịch để chọn nhóm.").font(.footnote).foregroundStyle(Porcelain.quiet).padding(.horizontal,4)
            }.pageEdge()
        }.paper().pageTitle("Một tuần của bạn")
    }
}

struct SeoulCalendar:View {
    @State private var date=Date()
    private var kr:Calendar {var c=vn;c.timeZone=TimeZone(identifier:"Asia/Seoul") ?? zone;return c}
    private func clock(_ place:String,_ c:Calendar,_ note:String)->some View {
        let d=c.dateComponents([.day,.month,.hour,.minute],from:date)
        return VStack(alignment:.leading,spacing:3) {
            Text(place).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.82))
            Text(String(format:"%02d:%02d",d.hour ?? 0,d.minute ?? 0)).font(titleFace(30)).monospacedDigit()
            Text("\(d.day ?? 1)/\(d.month ?? 1) · "+note).font(.caption).foregroundStyle(wheat).lineLimit(2,reservesSpace:true)
        }.padding(12).frame(maxWidth:.infinity,alignment:.leading).background(RoundedRectangle(cornerRadius:15,style:.continuous).fill(Color.black.opacity(0.2).shadow(.inner(color:.black.opacity(0.4),radius:2.5,y:2))))
            .accessibilityElement(children:.combine)
    }
    var body:some View {
        let day=Day(date).safe
        let local=Day(date.addingTimeInterval(Double(kr.timeZone.secondsFromGMT(for:date)-zone.secondsFromGMT(for:date)))).safe
        let list=(0..<75).map{Day(local.id+$0)}.filter{LifePlanner.korea($0) != nil || !$0.holiday.isEmpty}
        ScrollView {
            VStack(alignment:.leading,spacing:15) {
                ToolHero("DeskKorean","Hai miền giờ","Hàn Quốc sớm hơn Việt Nam 2 giờ."){
                    HStack(spacing:9) {
                        clock("Việt Nam",vn,day.holiday.isEmpty ? "Âm "+day.lunar:day.holiday)
                        clock("Hàn Quốc",kr,LifePlanner.korea(local) ?? "Seoul")
                    }
                }
                VStack(spacing:10) {
                    DatePicker("Giờ Việt Nam",selection:$date)
                    Button("Về bây giờ"){date=Date()}.buttonStyle(SoftAction(wide:true))
                }.tile()
                KoreanDaily(day:day).padding().jadeCard(20)
                Text("Ngày đáng nhớ").font(titleFace(20))
                ForEach(list){d in
                    let names=(d.holiday.isEmpty ? []:["Việt Nam · "+d.holiday])+(LifePlanner.korea(d).map{["Hàn Quốc · "+$0]} ?? [])
                    DateLine(day:d,title:names.first ?? "",detail:names.count>1 ? names[1]:weekdays[d.week]).tile(12)
                }
                Text("Lịch Hàn có các lễ dương lịch chính và ba lễ âm năm 2026–2027. Không bao gồm ngày nghỉ bù.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }.pageEdge()
        }.paper().pageTitle("Việt Nam · Hàn Quốc")
    }
}
