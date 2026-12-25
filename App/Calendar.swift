import SwiftUI
let cols = Array(repeating:GridItem(.flexible(),spacing:3),count:7)
struct DayBar:View {
    @EnvironmentObject var b:Book
    let step:Int
    func move(_ n:Int) {
        withAnimation { b.day = step==0 ? Day(b.day.id+n).safe : step==7 ? Day(b.day.id+7*n).safe : b.day.shift(n*step) }
    }
    var body:some View {
        HStack {
            Button("Trước",systemImage:"chevron.left"){move(-1)}.labelStyle(.iconOnly).frame(width:44,height:44)
            Spacer()
            DatePicker("Chọn ngày",selection:Binding(get:{b.day.date},set:{b.day = Day($0).safe}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date).labelsHidden()
            Spacer()
            Button("Sau",systemImage:"chevron.right"){move(1)}.labelStyle(.iconOnly).frame(width:44,height:44)
        }
    }
}
struct Today:View {
    @EnvironmentObject var b:Book
    @AppStorage("ink") var ink = 0
    @AppStorage("wall") var wall = Data()
    var x:Day { b.day }
    var body:some View {
        ScrollView {
            VStack(spacing:14) {
                DayBar(step:0)
                ZStack(alignment:.bottomLeading) {
                    Color.clear.frame(height:270).background {
                        if let photo = UIImage(data:wall) { Image(uiImage:photo).resizable().scaledToFill() }
                        else { Image("TrangAn").resizable().scaledToFill() }
                    }.clipped()
                    LinearGradient(colors:[.clear,.black.opacity(0.78)],startPoint:.center,endPoint:.bottom)
                    VStack(alignment:.leading,spacing:2) {
                        Text(weekdays[x.week].uppercased()).font(.caption.bold()).tracking(2)
                        Text("\(x.d)").font(.system(size:76,weight:.bold,design:.serif))
                        Text("Tháng \(x.m) · \(String(x.y))").font(.headline)
                    }.foregroundStyle(Color(red:0.13,green:0.24,blue:0.2)).padding(15).background(Color(white:0.99).opacity(0.85),in:RoundedRectangle(cornerRadius:18)).padding().frame(maxHeight:.infinity,alignment:.topLeading)
                    HStack {
                        VStack(alignment:.leading) {
                            Text("ÂM LỊCH").font(.caption.bold()).tracking(2)
                            Text(x.lunar+" · "+x.yearName).font(.title2.bold())
                        }
                        Spacer()
                        Text(x.term).font(.headline)
                    }.padding().foregroundStyle(.white)
                }.frame(height:270).clipShape(RoundedRectangle(cornerRadius:26))
                if !x.holiday.isEmpty { Text(x.holiday).bold().foregroundStyle(inks[ink]) }
                HStack {
                    ForEach([["Ngày",x.name],["Tháng",x.monthName],["Năm",x.yearName]],id:\.self) { pair in
                        VStack { Text(pair[0]).font(.caption).foregroundStyle(.secondary);Text(pair[1]).bold() }.frame(maxWidth:.infinity)
                    }
                }.padding(.vertical).background(inks[ink].opacity(0.09),in:RoundedRectangle(cornerRadius:18))
                ForEach(b.events.filter{$0.occurs(x)}) { e in
                    Button { b.edit = e } label:{ Label(e.title,systemImage:"bell.fill").foregroundStyle(inks[e.color]).frame(maxWidth:.infinity,alignment:.leading) }
                }
                HStack {
                    Text("Giờ hoàng đạo").font(.title3.bold())
                    Spacer()
                    Text(x.lucky ? "Ngày hoàng đạo" : "Ngày hắc đạo").font(.caption)
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3)) {
                    ForEach(x.hours,id:\.self) { h in
                        VStack { Text(animals[h]).bold();Text("\((2*h+23)%24)h – \(2*h+1)h").font(.caption) }
                            .frame(maxWidth:.infinity).padding(.vertical,10).background(.thinMaterial,in:RoundedRectangle(cornerRadius:15))
                    }
                }
                NavigationLink { Detail(x:x) } label:{ Label("Xem lịch vạn niên",systemImage:"book.closed").frame(maxWidth:.infinity) }.buttonStyle(.borderedProminent)
                Text(x.tet==0 ? "Chúc mừng năm mới!" : "Còn \(x.tet) ngày đến Tết").font(.headline)
                Text(proverbs[(x.id+70000)%proverbs.count]).font(.system(.body,design:.serif)).italic().multilineTextAlignment(.center)
            }.padding(.horizontal).padding(.bottom,24)
        }.navigationTitle("Lịch Việt").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.topBarLeading){Button("Hôm nay"){b.day = .today}}
            ToolbarItem(placement:.topBarTrailing){Button("Tạo sự kiện",systemImage:"plus.circle.fill"){b.edit = Reminder(start:x.id)}}
        }.simultaneousGesture(DragGesture(minimumDistance:45).onEnded{ v in
            if abs(v.translation.width)>abs(v.translation.height)*2 { b.day = Day(x.id+(v.translation.width<0 ? 1 : -1)).safe }
        })
    }
}
struct CalendarPage:View {
    @EnvironmentObject var b:Book
    @State var mode = 1
    var x:Day { b.day }
    var start:Int { mode==0 ? x.id-x.week : x.first-Day(x.first).week }
    var body:some View {
        ScrollView {
            VStack(spacing:12) {
                Picker("Kiểu lịch",selection:$mode){Text("Tuần").tag(0);Text("Tháng").tag(1);Text("Năm").tag(2)}.pickerStyle(.segmented)
                DayBar(step:[7,1,12][mode])
                if mode==2 {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3)) {
                        ForEach(1...12,id:\.self) { m in
                            Button { b.day = Day(x.first).shift(m-x.m); mode = 1 } label:{
                                VStack { Text("Tháng \(m)").bold();Text(Day(x.first).shift(m-x.m).monthName).font(.caption) }.frame(maxWidth:.infinity,minHeight:72)
                            }.buttonStyle(.bordered)
                        }
                    }
                } else {
                    LazyVGrid(columns:cols,spacing:6) {
                        ForEach(["T2","T3","T4","T5","T6","T7","CN"],id:\.self){Text($0).font(.caption.bold())}
                        ForEach(start..<(start+(mode==0 ? 7 : 42)),id:\.self) { i in
                            let a = Day(i)
                            Button { b.day = a } label:{
                                VStack(spacing:3) {
                                    Text("\(a.d)").font(.headline)
                                    Text(a.ld==1 ? a.lunar : String(a.ld)).font(.caption2).lineLimit(1).minimumScaleFactor(0.45)
                                    Circle().fill(b.events.contains{$0.occurs(a)} ? Color.orange : Color.clear).frame(width:5,height:5)
                                }.frame(maxWidth:.infinity,minHeight:54)
                                .foregroundStyle(a==x ? Color.white : a.week==6 || !a.holiday.isEmpty ? Color.red : Color.primary)
                                .background(a==x ? Color.accentColor : Color.clear,in:RoundedRectangle(cornerRadius:12))
                                .overlay(RoundedRectangle(cornerRadius:12).stroke(a==Day.today ? Color.orange : .clear))
                            }.disabled(!Day.range.contains(i)).opacity(mode==1 && a.m != x.m ? 0.35 : 1)
                        }
                    }
                    Divider()
                    Text("\(weekdays[x.week]), \(x.label)").font(.title3.bold())
                    Text("Âm \(x.lunar) · \(x.name) · \(x.term)")
                    Text(x.holiday)
                    ForEach(b.events.filter{$0.occurs(x)}){ e in Button(e.title){b.edit = e} }
                    HStack { Button("Chi tiết"){b.open(x)};Button("Thêm sự kiện"){b.edit = Reminder(start:x.id)} }.buttonStyle(.bordered)
                }
            }.padding()
        }.navigationTitle("Lịch Việt").toolbar { Button("Hôm nay"){ b.day = .today } }
        .simultaneousGesture(DragGesture(minimumDistance:45).onEnded{ v in
            if abs(v.translation.width)>abs(v.translation.height)*2 {
                let n = v.translation.width<0 ? 1 : -1
                b.day = mode==0 ? Day(x.id+7*n).safe : x.shift(mode==1 ? n : 12*n)
            }
        })
    }
}