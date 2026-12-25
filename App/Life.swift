import SwiftUI
import PhotosUI
import Charts

enum LifeStats {
    static func completed(_ events:[Reminder])->[Int:Int] {
        var result:[Int:Int] = [:]
        for e in events {
            for id in Set(e.completed ?? []) where Day.range.contains(id) && id<=Day.today.id && e.occurs(Day(id)) {
                result[id,default:0]+=1
            }
        }
        return result
    }
    static func streak(_ counts:[Int:Int])->Int {
        var day = Day.today.id
        if counts[day] == nil { day-=1 }
        var n = 0
        while counts[day] != nil {n+=1;day-=1}
        return n
    }
    static func span(_ day:Day,_ mode:Int)->ClosedRange<Int> {
        if mode==0 {return (day.id-day.week)...(day.id-day.week+6)}
        if mode==1 {return day.first...(day.first+day.count-1)}
        let first = Day(day.first).shift(1-day.m)
        let last = first.shift(11)
        return first.id...(last.id+last.count-1)
    }
}

struct LifeGarden:View {
    @EnvironmentObject var b:Book
    @State private var period = 0
    @State private var focus = Day.today
    @AppStorage("birthdayDay") private var birth = Int.min
    @State private var date = Day.today.date
    var body:some View {
        let all = LifeStats.completed(b.events)
        let streak = LifeStats.streak(all)
        let total = all.values.reduce(0,+)
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                VStack(spacing:12) {
                    ZStack {
                        Circle().fill(.white.opacity(0.12)).frame(width:135,height:135)
                        Image(systemName:total<3 ? "leaf.fill" : (total<12 ? "tree.fill" : "tree.circle.fill"))
                            .font(.system(size:CGFloat(min(92,40+total*3)))).foregroundStyle(.mint,wheat)
                        ForEach(0..<min(10,total),id:\.self){i in
                            Circle().fill(wheat).frame(width:7,height:7).offset(y:-59).rotationEffect(.degrees(Double(i)*36))
                        }
                    }.animation(.spring,value:total)
                    Text(total<3 ? "Mầm non" : (total<12 ? "Cây đang lớn" : "Cây vững vàng")).font(titleFace(23))
                    Text("\(streak) ngày liên tiếp  ·  \(total) việc đã xong")
                    ProgressView(value:Double(total%10),total:10).tint(wheat)
                    Text("Hoàn thành \(10-total%10) việc nữa để đạt mốc tiếp theo").font(.caption)
                    HStack {
                        ForEach([1,7,30,100],id:\.self){ n in
                            VStack {Image(systemName:"medal.fill").font(.title);Text("\(n) việc").font(.caption)}
                                .foregroundStyle(total>=n ? wheat : Color.white.opacity(0.44)).frame(maxWidth:.infinity)
                        }
                    }
                }.foregroundStyle(.white).padding(18).background(pine,in:RoundedRectangle(cornerRadius:24))
                Text("Báo cáo tiến độ").font(titleFace(23))
                Picker("Khoảng thời gian",selection:$period){
                    Text("Tuần").tag(0);Text("Tháng").tag(1);Text("Năm").tag(2)
                }.pickerStyle(.segmented)
                DatePicker("Mốc báo cáo",selection:Binding(get:{focus.date},set:{focus=Day($0).safe}),in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
                LifeChart(focus:focus,period:period,counts:all,items:b.events)
                NavigationLink { DiaryPage() } label:{ ArtRow(art:"Journal",title:"Nhật ký một ảnh",subtitle:"Ghi lại cảm xúc và câu chuyện mỗi ngày").tile() }
                Text("Dấu mốc cuộc đời").font(titleFace(21))
                DatePicker("Ngày sinh dương lịch",selection:$date,in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
                Button("Lưu ngày sinh"){birth=Day(date).id}
                if Day.range.contains(birth),birth<=Day.today.id {
                    let days = Day.today.id-birth
                    let goal = (days/1000+1)*1000
                    Text("Bạn đã sống \(days) ngày").font(.headline)
                    Text("Mốc \(goal) ngày · "+Day(birth+goal).label)
                }
            }.padding()
        }.paper().navigationTitle("Khu vườn của tôi").onAppear {if Day.range.contains(birth){date=Day(birth).date}}
    }
}
private struct LifeChart:View {
    let focus:Day
    let period:Int
    let counts:[Int:Int]
    let items:[Reminder]
    var body:some View {
        let range = LifeStats.span(focus,period)
        let keys = Array(range).filter{Day.range.contains($0)}
        let totals = Dictionary(grouping:keys,by:{ period==2 ? Day($0).m : $0 })
        let done = keys.reduce(0){$0+(counts[$1] ?? 0)}
        let planned = keys.reduce(0){ n,i in n+items.filter{$0.occurs(Day(i))}.count }
        VStack(alignment:.leading) {
            Text("\(done)/\(planned) việc · "+Day(range.lowerBound).label+" – "+Day(range.upperBound).label).font(.footnote)
            Chart(totals.keys.sorted(),id:\.self){id in
                let sum = (totals[id] ?? []).reduce(0){$0+(counts[$1] ?? 0)}
                BarMark(x:.value("Mốc",String(period==2 ? id : Day(id).d)),y:.value("Đã xong",sum)).foregroundStyle(pine).cornerRadius(3)
            }.frame(height:156)
        }.tile()
    }
}

private struct DiaryNote:Codable {
    var mood = "Bình yên"
    var words = ""
    var photo:Data?
}
struct DiaryPage:View {
    @State private var day = Day.today
    @State private var entry = DiaryNote()
    @State private var picture:PhotosPickerItem?
    @State private var message = ""
    private func url(_ d:Day)->URL { URL.documentsDirectory.appendingPathComponent("NhatKy-\(d.id).json") }
    private func loadEntry(_ d:Day) {
        entry = DiaryNote();message = "";picture = nil
        guard FileManager.default.fileExists(atPath:url(d).path) else{return}
        do {entry = try JSONDecoder().decode(DiaryNote.self,from:Data(contentsOf:url(d)))}
        catch {message=error.localizedDescription}
    }
    private func save(_ note:DiaryNote,_ d:Day) {
        do {try JSONEncoder().encode(note).write(to:url(d),options:[.atomic,.completeFileProtection]);message="Đã lưu trên máy"}
        catch {message=error.localizedDescription}
    }
    var body:some View {
        Form {
            DatePicker("Ngày",selection:Binding(get:{day.date},set:{day=Day($0).safe}),in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
            Picker("Cảm xúc",selection:$entry.mood) {
                ForEach(["Vui","Bình yên","Hào hứng","Mệt","Buồn","Lo lắng"],id:\.self){Text($0).tag($0)}
            }
            TextField("Hôm nay của bạn thế nào?",text:$entry.words,axis:.vertical).lineLimit(4...12)
            if let data = entry.photo,let image = UIImage(data:data){
                Image(uiImage:image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius:16))
                Button("Bỏ ảnh"){entry.photo=nil}
            }
            PhotosPicker("Chọn một ảnh",selection:$picture,matching:.images).onChange(of:picture){_,p in
                let selected = day
                Task {
                    if let raw = try? await p?.loadTransferable(type:Data.self),let im=UIImage(data:raw),selected==day,p==picture {
                        entry.photo=im.preparingThumbnail(of:CGSize(width:1280,height:1280))?.jpegData(compressionQuality:0.82)
                    }
                }
            }
            Button("Lưu nhật ký"){save(entry,day)}
            Text(message).font(.footnote)
        }.navigationTitle("Nhật ký").onChange(of:day,initial:true){_,d in loadEntry(d)}
    }
}

struct VietHelper:View {
    @EnvironmentObject var b:Book
    @State private var text = ""
    private let questions = ["Tháng này tôi rảnh ngày nào?","Còn bao nhiêu ngày nữa đến Tết?","Tuần này đã hoàn thành bao nhiêu việc?","Tìm ngày về quê","Nhắc tôi đóng tiền điện ngày 15 hằng tháng lúc 8 giờ"]
    var key:String {text.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"vi_VN")).replacingOccurrences(of:"đ",with:"d")}
    var body:some View {
        let day = Day.today
        List {
            Section("Hỏi về lịch ViePN") {
                TextField("Hôm nay tôi có lịch gì?",text:$text,axis:.vertical)
                if let draft = VietDraft.parse(text,now:Date()) {
                    Button("Xem và lưu · "+draft.title+" · "+Day(draft.start).label+" "+planTime(draft.clock)){b.edit=draft}
                } else if key.contains("tet") {
                    Text("Còn \(day.tet) ngày đến Tết · "+Day(day.id+day.tet).label)
                } else if key.contains("xong") || key.contains("hoan thanh") {
                    let mode = key.contains("nam nay") ? 2 : (key.contains("thang") ? 1 : 0)
                    let counts = LifeStats.completed(b.events)
                    let count = LifeStats.span(day,mode).reduce(0){$0+(counts[$1] ?? 0)}
                    Text("Bạn đã hoàn thành \(count) việc trong "+["tuần","tháng","năm"][mode]+" này.")
                } else if key.contains("ranh") || key.contains("trong lich") {
                    let dates = (day.id..<(day.first+day.count)).filter{DayPlan(Day($0),b.events).free(0,1440)}
                    Text(dates.isEmpty ? "Các ngày còn lại trong tháng đều có lịch." : "Ngày trống trong tháng · "+dates.map{String(Day($0).d)}.joined(separator:", "))
                } else if key.contains("ve que") || key.contains("ngay tot") || key.contains("cuoi hoi") || key.contains("du lich") || key.contains("khai truong") {
                    let goal = key.contains("ve que") ? 3 : (key.contains("du lich") ? 2 : (key.contains("khai truong") ? 1 : 0))
                    NavigationLink("Tìm ngày theo lịch cá nhân"){DayFinder(start:day,initialGoal:goal)}
                } else if key.contains("lich") || key.contains("hom nay") || key.contains("ngay mai") {
                    Workday(day:Day(day.id+(key.contains("mai") ? 1 : 0))).buttonStyle(.borderless)
                } else if !text.isEmpty {Text("Mình chưa nhận ra câu này. Hãy thử một mẫu bên dưới.")}
            }
            Section("Gợi ý · xử lý theo mẫu trên máy") {
                ForEach(questions,id:\.self){ q in Button(q){text=q} }
            }
        }.navigationTitle("Trợ lý ViePN")
    }
}
