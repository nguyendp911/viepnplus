import SwiftUI

// MARK: First guest of the year

struct FirstGuestPage:View {
    @EnvironmentObject private var book:Book
    @AppStorage("firstguest.born") private var savedBorn=0
    @AppStorage("firstguest.name") private var savedName=""
    @StateObject private var kin=KinStore()
    @State private var choosing=false
    @State private var inviting:Guest?
    private let sample:[Kin]?
    private let sampleBorn:Int?
    init(sample:[Kin]?=nil,born:Int?=nil) {self.sample=sample;sampleBorn=born}

    struct Guest:Identifiable {
        let person:Kin
        let match:FirstGuest
        var id:UUID {person.id}
    }
    private var born:Int {sampleBorn ?? savedBorn}
    private var host:String {sampleBorn==nil ? savedName:"ông Hùng"}
    private var people:[Kin] {(sample ?? kin.graph.people).filter{$0.memorial==nil && !$0.name.isEmpty && $0.birthday != nil}}
    private var year:Int {TetBook.season(.today)}
    private var first:Day {TetBook.first(year) ?? .today}
    /// People of the tree who can be asked, the best first.
    private var guests:[Guest] {
        var list=[Guest]()
        for p in people where p.name != host {
            guard let day=p.birthday else{continue}
            let y=Day(day).ly
            if year-y>=10 {list.append(Guest(person:p,match:FirstGuest(born:y,host:born,year:year)))}
        }
        list.sort{a,b in
            if a.match.level==b.match.level {return a.match.score>b.match.score}
            return a.match.level<b.match.level
        }
        return list
    }
    static func tone(_ level:Int)->Color? {[Porcelain.live,Porcelain.sea,Color.gray,vermilion][level]}
    static func clock(_ hour:Int)->String {hour==0 ? "Sau giao thừa":"\(hour*2-1)–\(hour*2+1) giờ"}

    private var owner:some View {
        SlabSection("Gia chủ") {
            HStack(spacing:12) {
                PrintMark(born>0 ? zodiacArt[YearMatch.branch(born)]:"House",54)
                VStack(alignment:.leading,spacing:3) {
                    Text(born>0 ? (host.isEmpty ? "Tuổi "+lunarYearName(born):host):"Chưa chọn gia chủ").font(.headline)
                    Text(born>0 ? "\(lunarYearName(born)) \(String(born)) · mệnh "+YearMatch.elementNames[YearMatch.element(born)]:"Cần năm sinh âm lịch để xem tuổi hợp.").font(.subheadline).foregroundStyle(Porcelain.quiet)
                }
                Spacer(minLength:0)
            }
            HStack(spacing:10) {
                Button("Từ gia phả",systemImage:"person.3.fill"){choosing=true}.buttonStyle(SoftAction(wide:true)).accessibilityIdentifier("guest.family")
                Menu {
                    Picker("Năm sinh âm lịch",selection:Binding(get:{savedBorn},set:{savedBorn=$0;savedName=""})) {
                        ForEach(Array((1930...(Day.today.y-15)).reversed()),id:\.self){y in Text("\(String(y)) · \(lunarYearName(y))").tag(y)}
                    }
                } label:{Label("Năm sinh",systemImage:"calendar")}.buttonStyle(SoftAction(wide:true)).accessibilityIdentifier("guest.year")
            }
        }
    }
    private func row(_ g:Guest)->some View {
        let y=g.match.born
        return VStack(alignment:.leading,spacing:11) {
            HStack(spacing:12) {
                KinPortrait(person:g.person,size:46)
                VStack(alignment:.leading,spacing:3) {
                    Text(g.person.name).font(.headline)
                    Text("\(lunarYearName(y)) · \(year-y+1) tuổi mụ").font(.subheadline).foregroundStyle(Porcelain.quiet)
                }
                Spacer(minLength:4)
                Chip(FirstGuest.levels[g.match.level],tone:Self.tone(g.match.level))
            }
            if !g.match.notes.isEmpty {
                VStack(alignment:.leading,spacing:5) {
                    ForEach(g.match.notes.prefix(3),id:\.self){n in
                        Label {Text(n.text)} icon:{Image(systemName:n.side>0 ? "plus.circle.fill":"minus.circle.fill").foregroundStyle(n.side>0 ? Porcelain.live:Porcelain.red)}
                            .font(.subheadline)
                    }
                }
            }
            if g.match.level<3 {
                Button("Mời xông đất",systemImage:"paperplane.fill"){inviting=g}.buttonStyle(SoftAction(wide:true))
            }
        }.tile(15)
    }
    private var ages:some View {
        let best=FirstGuest.best(host:born,year:year,count:9)
        return VStack(alignment:.leading,spacing:12) {
            Text("Tuổi hợp nhất năm nay").font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:11),count:3),spacing:14) {
                ForEach(best,id:\.born){g in
                    VStack(spacing:4) {
                        PrintMark(zodiacArt[YearMatch.branch(g.born)],56)
                        Text(lunarYearName(g.born)).font(.subheadline.weight(.semibold))
                        Text(String(g.born)).font(.caption).monospacedDigit().foregroundStyle(Porcelain.quiet)
                    }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth:.infinity).padding(.vertical,11).padding(.horizontal,4)
                        .background(RoundedRectangle(cornerRadius:17,style:.continuous).fill(Porcelain.well.opacity(0.6)))
                        .accessibilityElement(children:.combine)
                }
            }
        }
    }
    var body:some View {
        let list=guests,hours=FirstGuest.hours(first)
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                ToolHero(zodiacArt[YearMatch.branch(year)],"Tết "+lunarYearName(year),"Mùng một là \(weekdays[first.week].lowercased()), \(first.label), \(daysAway(first.id)).") {
                    HStack(spacing:9) {
                        FigureTile(value:YearMatch.elementNames[YearMatch.element(year)],caption:"Mệnh năm",icon:"circle.hexagongrid.fill")
                        FigureTile(value:String(list.filter{$0.match.level<2}.count),caption:"Người nhà hợp tuổi",icon:"person.2.fill")
                    }
                }
                owner
                if born>0 {
                    if list.isEmpty {
                        EmptyHint(art:"MemoryTree",title:"Gia phả chưa có ai để xem",note:"Thêm người thân cùng ngày sinh trong Gia phả, ViePN sẽ xếp ai hợp tuổi nhất.").tile()
                    } else {
                        VStack(alignment:.leading,spacing:12) {
                            Text("Trong nhà mình").font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
                            ForEach(list){row($0)}
                        }
                    }
                    ages
                }
                SlabSection("Giờ đẹp sáng mùng một",note:"Theo quan niệm dân gian, chỉ để tham khảo cho vui. Người vui vẻ, được cả nhà quý là người xông đất tốt nhất.") {
                    ForEach(hours,id:\.self){h in
                        HStack {
                            Text("Giờ "+animals[h]).font(.headline)
                            Spacer()
                            Text(Self.clock(h)).monospacedDigit().foregroundStyle(jadeText).fontWeight(.semibold)
                        }.font(.subheadline)
                        if h != hours.last {Divider()}
                    }
                }
            }.pageEdge()
        }.paper().pageTitle("Xông đất")
        .task {if sample==nil {await kin.load()}}
        .sheet(isPresented:$choosing) {
            KinSheet(title:"Chọn gia chủ",people:people){p in
                guard let day=p.birthday else{return}
                savedBorn=Day(day).ly;savedName=p.name
            }
        }
        .sheet(item:$inviting){g in GuestInvite(guest:g,host:host,first:first,hours:hours).environmentObject(book)}
    }
}
struct GuestInvite:View {
    let guest:FirstGuestPage.Guest
    let host:String
    let first:Day
    let hours:[Int]
    @EnvironmentObject private var book:Book
    @Environment(\.dismiss) private var dismiss
    @State private var hour=0
    @State private var text=""
    @State private var noted=false
    private func words()->String {
        let when=hour==0 ? "ngay sau giao thừa, mùng một Tết \(lunarYearName(first.ly)) (\(first.label))"
            :"sáng mùng một Tết \(lunarYearName(first.ly)), \(weekdays[first.week].lowercased()) ngày \(first.label), giờ \(animals[hour]) từ \(hour*2-1) đến \(hour*2+1) giờ"
        let home=host.isEmpty ? "nhà mình":"nhà "+host
        return "Chào \(guest.person.name)! Năm nay \(home) muốn mời \(guest.person.name) sang xông đất \(when). Chúc cả nhà năm mới mạnh khỏe, an vui."
    }
    private func note() {
        var r=Reminder(start:first.id,title:guest.person.name+" xông đất",hour:max(0,hour*2-1),alerts:[0],category:3)
        r.note=text
        if book.save(book.events+[r]) {noted=true;Feel.done()}
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    SlabSection("Giờ sang") {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:9),count:3),spacing:9) {
                            ForEach(hours,id:\.self){h in
                                Button {hour=h;text=words();Feel.tick()} label:{
                                    VStack(spacing:2) {
                                        Text(animals[h]).font(.headline)
                                        Text(FirstGuestPage.clock(h)).font(.caption).opacity(0.85)
                                    }.lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(hour==h ? Color.white:Color.primary)
                                        .padding(.horizontal,4).frame(maxWidth:.infinity,minHeight:52).keyFace(hour==h)
                                }.buttonStyle(PressDepth()).accessibilityAddTraits(hour==h ? .isSelected:[])
                            }
                        }
                    }
                    SlabSection("Lời mời") {
                        TextField("Lời mời",text:$text,axis:.vertical).lineLimit(4...10).accessibilityIdentifier("guest.words")
                    }
                    ShareLink(item:text){Label("Gửi lời mời",systemImage:"paperplane.fill")}.buttonStyle(SolidAction()).accessibilityIdentifier("guest.send")
                    Button(noted ? "Đã ghi vào Kế hoạch":"Ghi vào Kế hoạch",systemImage:noted ? "checkmark":"bell.badge"){note()}.buttonStyle(SoftAction(wide:true)).disabled(noted)
                    if !book.error.isEmpty && !noted {Notice(book.error,warning:true)}
                }.pageEdge()
            }.paper().pageTitle("Mời "+guest.person.name)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}}}
        }.onAppear {
            if text.isEmpty {hour=hours.first{$0>=3} ?? hours.first ?? 0;text=words()}
        }
    }
}

// MARK: Tray of offerings

/// A round tray seen from above, every dish on its own plate. Nothing on it moves.
private struct RoundTray:View {
    let dishes:[Dish]
    let extra:[String]
    private static let most=12
    private struct Plate {
        let name:String
        let art:String?
        /// The picture brings its own plate.
        var served=false
    }
    private var plates:[Plate] {
        let own=dishes.map{d->Plate in
            let served=UIImage(named:d.picture) != nil
            return Plate(name:d.name,art:served ? d.picture:d.older,served:served)
        }
        return Array((own+extra.map{Plate(name:$0,art:nil)}).prefix(Self.most))
    }
    @ViewBuilder private func plate(_ p:Plate,_ size:CGFloat)->some View {
        if p.served,let art=p.art {
            AtelierPrint(name:art).frame(width:size*1.1,height:size*1.1).shadow(color:.black.opacity(0.34),radius:3,y:4)
        } else {drawn(p,size)}
    }
    private func drawn(_ p:Plate,_ size:CGFloat)->some View {
        ZStack {
            Circle().strokeBorder(Color(red:0.18,green:0.36,blue:0.62).opacity(0.55),lineWidth:1.6).padding(size*0.07)
            if let art=p.art {PrintMark(art,size*0.86)}
            else {
                Text(p.name).font(.system(size:size*0.165,weight:.semibold,design:.serif)).multilineTextAlignment(.center)
                    .foregroundStyle(Color(red:0.14,green:0.28,blue:0.46)).lineLimit(3).minimumScaleFactor(0.7).padding(size*0.13)
            }
        }
        .frame(width:size,height:size)
        .background(Circle().fill(RadialGradient(colors:[.white,Color(red:0.95,green:0.93,blue:0.87)],center:.center,startRadius:size*0.1,endRadius:size*0.5)))
        .overlay(Circle().strokeBorder(.white.opacity(0.9),lineWidth:1))
        .background(Circle().fill(Color(red:0.62,green:0.53,blue:0.38)).offset(y:size*0.045))
        .shadow(color:.black.opacity(0.32),radius:3,y:4)
    }
    var body:some View {
        GeometryReader {g in
            let side=min(g.size.width,g.size.height),list=plates
            let inner=list.count<=1 ? list.count:list.count<=8 ? 1:list.count<=10 ? 2:3
            let outer=list.count-inner,part:CGFloat=list.count<=8 ? 0.235:0.205,size=side*part
            let middle=CGPoint(x:g.size.width/2,y:side/2)
            ZStack {
                Circle().fill(LinearGradient(colors:[Color(red:0.93,green:0.71,blue:0.36),Color(red:0.66,green:0.40,blue:0.14)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .overlay(Circle().strokeBorder(LinearGradient(colors:[Color(red:1,green:0.93,blue:0.70),Color(red:0.48,green:0.27,blue:0.08)],startPoint:.top,endPoint:.bottom),lineWidth:side*0.022))
                    .overlay(Circle().strokeBorder(Color(red:0.45,green:0.24,blue:0.07).opacity(0.45),lineWidth:1).padding(side*0.05))
                    .overlay(Circle().fill(.black.opacity(0.10)).padding(side*0.055).blur(radius:3))
                    .background(Circle().fill(Color(red:0.36,green:0.19,blue:0.05)).offset(y:9))
                    .shadow(color:.black.opacity(0.28),radius:9,y:13)
                    .frame(width:side,height:side).position(middle)
                ForEach(list.indices,id:\.self){i in
                    let mid=i<inner,count=mid ? inner:outer,place=mid ? i:i-inner
                    let turn=Double(place)/Double(max(1,count)),angle:Double=(turn*2-0.5)*Double.pi
                    let ring:CGFloat=mid ? (inner==1 ? 0:inner==2 ? 0.115:0.125):0.355
                    let across=side*ring*CGFloat(cos(angle)),down=side*ring*CGFloat(sin(angle))
                    plate(list[i],size).position(x:middle.x+across,y:middle.y+down)
                }
            }
        }.aspectRatio(1,contentMode:.fit).padding(.bottom,16)
            .accessibilityElement(children:.ignore).accessibilityLabel("Mâm gồm "+plates.map(\.name).joined(separator:", "))
    }
}
struct TrayPage:View {
    @EnvironmentObject private var book:Book
    @StateObject private var store:ShelfStore<TrayBook>
    @State private var feast:Feast
    @State private var extra=""
    @State private var all=false
    init(sample:TrayBook?=nil,feast:Feast = .yearEnd) {
        _store=StateObject(wrappedValue:ShelfStore(sample))
        _feast=State(initialValue:feast)
    }
    private var plan:TrayPlan {store.value.plan(feast)}
    private func change(_ edit:(inout TrayPlan)->Void) {
        store.edit{b in
            var p=b.plan(feast)
            edit(&p)
            // A tick goes away together with what it stood for.
            let names=Set(p.shopping.map(\.name))
            p.bought=p.bought.filter(names.contains)
            b.plans[feast.rawValue]=p
        }
    }
    private func toggle(_ dish:Dish) {
        change{p in if let i=p.dishes.firstIndex(of:dish.id) {p.dishes.remove(at:i)} else {p.dishes.append(dish.id)}}
        Feel.tick()
    }
    private func add() {
        let text=String(extra.trimmingCharacters(in:.whitespacesAndNewlines).prefix(60))
        extra=""
        guard !text.isEmpty,!plan.shopping.contains(where:{$0.name.localizedCaseInsensitiveCompare(text)==ComparisonResult.orderedSame}) else{return}
        change{$0.extra.append(text)}
    }
    private func key(_ dish:Dish,_ on:Bool)->some View {
        Button {toggle(dish)} label:{
            HStack(spacing:6) {
                Image(systemName:on ? "checkmark":"plus").font(.caption.bold())
                if let art=UIImage(named:dish.picture) != nil ? dish.picture:dish.older {AtelierPrint(name:art).frame(width:26,height:26).accessibilityHidden(true)}
                Text(dish.name).font(.subheadline.weight(.semibold))
            }.foregroundStyle(on ? Color.white:Color.primary).padding(.horizontal,12).frame(minHeight:38).keyFace(on,radius:19)
        }.buttonStyle(PressDepth()).accessibilityAddTraits(on ? .isSelected:[]).accessibilityIdentifier("dish."+dish.id)
    }
    @ViewBuilder private func market(_ next:(day:Day,title:String)?)->some View {
        let lines=plan.shopping,title=next?.title ?? feast.title
        VStack(alignment:.leading,spacing:12) {
            HStack(alignment:.firstTextBaseline) {
                Text("Đi chợ").font(titleFace(21)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(plan.left==0 ? "Đã đủ":"Còn \(plan.left) món").font(.subheadline.weight(.semibold)).foregroundStyle(plan.left==0 ? Porcelain.live:Porcelain.quiet)
            }.padding(.horizontal,4)
            ForEach(Need.aisles.indices,id:\.self){aisle in
                let part=lines.filter{$0.aisle==aisle}
                if !part.isEmpty {
                    VStack(alignment:.leading,spacing:9) {
                        Label(Need.aisles[aisle],systemImage:Need.icons[aisle]).font(.subheadline.bold()).foregroundStyle(jadeText)
                        ForEach(part){line in
                            TickLine(title:line.name,note:line.amount,on:plan.bought.contains(line.name)) {
                                change{p in if !p.bought.insert(line.name).inserted {p.bought.remove(line.name)}}
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).tile(15)
                }
            }
            HStack(spacing:10) {
                ShareLink(item:plan.message(title)){Label("Gửi danh sách",systemImage:"paperplane.fill")}.buttonStyle(SoftAction(wide:true))
                Button("Nhắc đi chợ",systemImage:"bell.badge") {
                    var r=Reminder(start:max(Day.today.id,(next?.day.id ?? Day.today.id+1)-1),title:"Đi chợ: "+title,hour:7,alerts:[0],category:7)
                    r.note=plan.message(title)
                    book.edit=r
                }.buttonStyle(SoftAction(wide:true))
            }
        }
    }
    var body:some View {
        let now=plan,next=feast.next(.today,events:book.events)
        let chosen=now.dishes.compactMap{Dish.byID[$0]}
        let others=Dish.all.filter{d in !now.dishes.contains(d.id) && (feast != .plain || d.plain)}
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                HStack(spacing:8) {
                    ForEach(Feast.allCases){f in
                        Button {feast=f;all=false;Feel.tick()} label:{ArtKey(["Ông Táo","Tất niên","Giao thừa","Ngày giỗ","Mâm chay"][f.rawValue],art:f.art,size:46,chosen:feast==f)}
                            .buttonStyle(PressDepth()).accessibilityAddTraits(feast==f ? .isSelected:[]).accessibilityIdentifier("feast.\(f.rawValue)")
                    }
                }
                VStack(spacing:3) {
                    Text(next?.title ?? feast.title).font(titleFace(25)).multilineTextAlignment(.center)
                    if let next=next {Text("\(weekdays[next.day.week]), \(next.day.label) · âm \(next.day.lunar) · \(daysAway(next.day.id))").font(.subheadline).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)}
                    else if feast == .memorial {Text("Chưa có ngày giỗ nào trong Lịch.").font(.subheadline).foregroundStyle(Porcelain.quiet)}
                }.frame(maxWidth:.infinity).accessibilityElement(children:.combine)
                if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                RoundTray(dishes:chosen,extra:now.extra).padding(.horizontal,8)
                SlabSection("Nhà mình") {
                    Stepper(value:Binding(get:{plan.people},set:{n in change{$0.people=n}}),in:2...TrayPlan.most) {
                        LabeledContent("Số người ăn",value:"\(now.people) người")
                    }.accessibilityIdentifier("tray.people")
                    if feast.regional {
                        SlabPicker("Kiểu mâm",Binding(get:{plan.south},set:{south in change{$0.south=south;$0.dishes=feast.start(south:south)}}),[(false,"Mâm Bắc"),(true,"Mâm Nam")])
                    }
                }
                SlabSection("Món trên mâm",note:"Gợi ý theo nếp chung, mỗi nhà mỗi khác. Chạm để bỏ bớt hoặc thêm vào.") {
                    FlowRow(gap:8) {ForEach(chosen){key($0,true)}}
                    if !now.extra.isEmpty {
                        FlowRow(gap:8) {
                            ForEach(now.extra,id:\.self){name in
                                Button {change{$0.extra.removeAll{$0==name}}} label:{
                                    HStack(spacing:6) {Image(systemName:"xmark").font(.caption.bold());Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)}
                                        .foregroundStyle(Color.white).padding(.horizontal,12).frame(minHeight:38).keyFace(true,radius:19)
                                }.buttonStyle(PressDepth()).accessibilityLabel("Bỏ "+name)
                            }
                        }
                    }
                    if all {FlowRow(gap:8) {ForEach(others){key($0,false)}}}
                    Button(all ? "Thu gọn":"Thêm món khác",systemImage:all ? "chevron.up":"plus"){all.toggle()}.buttonStyle(SoftAction(wide:true)).accessibilityIdentifier("tray.more")
                    HStack(spacing:9) {
                        TextField("Món riêng của nhà mình",text:$extra).submitLabel(.done).onSubmit(add)
                        Button("Thêm",systemImage:"plus",action:add).buttonStyle(RoundAction(solid:true)).disabled(extra.trimmingCharacters(in:.whitespaces).isEmpty)
                    }
                }
                market(next)
                DoorRow("Scroll","Văn khấn",Rite.all[feast.rite].title){RiteReader(r:Rite.all[feast.rite],x:next?.day ?? .today)}.tile(13)
            }.pageEdge()
        }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Mâm cúng và đi chợ")
    }
}

// MARK: Picking a lucky wish

/// The wish on red paper, on the page and as the picture that is sent.
private struct WishCard:View {
    let wish:LuckyWish
    let name:String
    let year:Int
    private let gold=Color(red:1,green:0.86,blue:0.55)
    var body:some View {
        VStack(spacing:13) {
            // Beside the blossoms, never under them.
            VStack(alignment:.leading,spacing:4) {Text("LỘC ĐẦU NĂM");Text(lunarYearName(year).uppercased())}
                .font(.system(size:13,weight:.bold)).tracking(1.6).foregroundStyle(gold)
                .padding(.top,30).padding(.leading,10).frame(maxWidth:.infinity,minHeight:104,alignment:.topLeading)
            Text(wish.word).font(.system(size:66,weight:.bold,design:.serif)).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.6).shadow(color:.black.opacity(0.35),radius:2,y:2)
            VStack(spacing:5) {ForEach(wish.lines,id:\.self){Text($0)}}
                .font(.system(size:17,weight:.medium,design:.serif)).multilineTextAlignment(.center).foregroundStyle(.white)
            Rectangle().fill(gold.opacity(0.6)).frame(width:54,height:1)
            Text("Tặng "+name).font(.system(size:18,weight:.semibold,design:.serif)).foregroundStyle(.white)
        }
        .padding(.horizontal,18).padding(.bottom,26).frame(maxWidth:.infinity)
        .background(alignment:.topTrailing) {Image("TetApricot").resizable().scaledToFit().frame(width:178).offset(x:5,y:-5)}
        .background(LinearGradient(colors:[Color(red:0.76,green:0.11,blue:0.11),Color(red:0.50,green:0.03,blue:0.06)],startPoint:.top,endPoint:.bottom))
        .overlay(RoundedRectangle(cornerRadius:16,style:.continuous).strokeBorder(gold.opacity(0.65),lineWidth:1.2).padding(9))
        .clipShape(RoundedRectangle(cornerRadius:24,style:.continuous))
        .accessibilityElement(children:.combine)
    }
}
struct WishSheet:View {
    let pick:LuckyPick
    @Environment(\.dismiss) private var dismiss
    private var picture:SheetPicture {
        let p=pick
        return SheetPicture{try SheetPicture.jpeg(WishCard(wish:LuckyWish.all[p.wish],name:p.name,year:p.year).frame(width:360).padding(18).background(Color(red:0.95,green:0.91,blue:0.83)))}
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:20) {
                    WishCard(wish:LuckyWish.all[pick.wish],name:pick.name,year:pick.year)
                        .slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:vermilion,depth:6).accessibilityIdentifier("luck.card")
                    ShareLink(item:picture,preview:SharePreview("Lộc đầu năm của "+pick.name)){Label("Gửi thành ảnh",systemImage:"paperplane.fill")}.buttonStyle(SolidAction()).accessibilityIdentifier("luck.send")
                    Text("Lời chúc hái được ngẫu nhiên, để cả nhà cùng vui đầu năm.").font(.footnote).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.center)
                }.pageEdge()
            }.paper().pageTitle("Lộc của "+pick.name)
            .toolbar{ToolbarItem(placement:.confirmationAction){Button("Xong"){dismiss()}}}
        }
    }
}
struct LuckTree:View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("motion") private var motion=true
    @StateObject private var store:ShelfStore<LuckBook>
    @StateObject private var kin=KinStore()
    @State private var name=""
    @State private var taken=Set<Int>()
    @State private var pulled:Int?
    @State private var shown:LuckyPick?
    @FocusState private var typing:Bool
    private let sample:Bool
    init(sample:LuckBook?=nil) {
        _store=StateObject(wrappedValue:ShelfStore(sample))
        self.sample=sample != nil
        _name=State(initialValue:sample==nil ? "":"Bé Na")
    }
    private var year:Int {TetBook.season(.today)}
    private var who:String {String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(60))}
    /// Where each thread leaves the blossoms, in widths of the picture, and where its bag hangs, in heights.
    private static let places:[(x:CGFloat,from:CGFloat,bag:CGFloat)]=[(0.13,0.32,0.47),(0.39,0.36,0.51),(0.66,0.32,0.46),(0.90,0.07,0.29),(0.26,0.28,0.71),(0.525,0.25,0.74),(0.78,0.13,0.65)]
    private var names:[String] {
        let known=Set(store.value.of(year).map{$0.name.lowercased()})
        let family=kin.graph.people.filter{$0.memorial==nil && !$0.name.isEmpty}.map(\.name)
        let all=sample ? ["Ông nội","Mẹ Hà","Bé Tôm"]:family
        return Array(all.filter{!known.contains($0.lowercased())}.prefix(12))
    }
    private func pull(_ i:Int) {
        guard pulled==nil else{return}
        typing=false
        guard !who.isEmpty else{typing=true;return}
        // One wish for everyone and every year: the second try shows the first one again.
        if let old=store.value.pick(who,year) {shown=old;return}
        guard let wish=store.value.open(year).randomElement() else{return}
        let pick=LuckyPick(year:year,name:who,wish:wish.id,day:Day.today.id)
        guard store.edit({$0.picks.append(pick)}) else{return}
        Feel.pop()
        withAnimation(motion && !reduce ? .easeIn(duration:0.45):nil) {pulled=i}
        Task {
            try? await Task.sleep(for:.milliseconds(motion && !reduce ? 460:60))
            shown=pick;taken.insert(i);pulled=nil;name=""
            if taken.count==Self.places.count {taken=[]}
            Feel.done()
        }
    }
    private var tree:some View {
        GeometryReader {g in
            let w=g.size.width,h=g.size.height
            ZStack {
                ForEach(Self.places.indices,id:\.self){i in
                    if !taken.contains(i) {
                        let p=Self.places[i],down=pulled==i
                        let size=w*0.185,top=w*p.from,low=h*p.bag
                        let thread=max(20,low-top+size*0.10)
                        Rectangle().fill(Color(red:1,green:0.86,blue:0.55).opacity(down ? 0:0.9)).frame(width:1.4,height:thread)
                            .position(x:w*p.x,y:top+thread/2).allowsHitTesting(false)
                        Button {pull(i)} label:{PrintMark(i%3==1 ? "Decal9":"Pouch",size).contentShape(Rectangle())}.buttonStyle(.plain)
                            .scaleEffect(down ? 1.5:1).opacity(down ? 0:1)
                            .position(x:w*p.x,y:low+size/2+(down ? h*0.12:0))
                            .accessibilityLabel("Túi lộc \(i+1)").accessibilityIdentifier("luck.bag.\(i)")
                    }
                }
                // Over the threads, so that each one comes out of the blossoms.
                Image("TetApricot").resizable().scaledToFit().frame(width:w*1.06).position(x:w*0.50,y:w*0.38).allowsHitTesting(false)
            }
        }
        .frame(height:430).frame(maxWidth:.infinity)
        .background(LinearGradient(colors:[Color(red:0.66,green:0.10,blue:0.10),Color(red:0.42,green:0.03,blue:0.07)],startPoint:.top,endPoint:.bottom))
        .clipShape(RoundedRectangle(cornerRadius:26,style:.continuous))
        .slab(in:RoundedRectangle(cornerRadius:26,style:.continuous),tone:vermilion,depth:6)
    }
    var body:some View {
        let mine=store.value.of(year).sorted{$0.day>$1.day}
        ScrollView {
            VStack(alignment:.leading,spacing:19) {
                VStack(alignment:.leading,spacing:11) {
                    Text("Ai hái lộc?").font(titleFace(21))
                    TextField("Tên người hái",text:$name).focused($typing).submitLabel(.done).accessibilityIdentifier("luck.name")
                    if !names.isEmpty {
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack(spacing:8) {
                                ForEach(names,id:\.self){n in
                                    Button {name=n;typing=false;Feel.tick()} label:{
                                        Text(n).font(.subheadline.weight(.semibold)).foregroundStyle(who==n ? Color.white:jadeText).padding(.horizontal,13).frame(minHeight:36).keyFace(who==n,radius:18)
                                    }.buttonStyle(PressDepth())
                                }
                            }.padding(.horizontal,2).padding(.bottom,2)
                        }
                    }
                }.tile(15)
                if !store.problem.isEmpty {Notice(store.problem,warning:true)}
                tree
                Text(who.isEmpty ? "Ghi tên rồi chạm một túi lộc trên cành.":"Mời \(who) chạm một túi lộc trên cành.").font(.subheadline).foregroundStyle(Porcelain.quiet).frame(maxWidth:.infinity).multilineTextAlignment(.center)
                if !mine.isEmpty {
                    SlabSection("Lộc Tết "+lunarYearName(year),note:"Mỗi người hái một lần mỗi năm. Nhấn giữ một dòng để bỏ và hái lại.") {
                        ForEach(mine){p in
                            Button {shown=p} label:{
                                HStack(spacing:12) {
                                    PrintMark("Pouch",38)
                                    Text(p.name).font(.headline).foregroundStyle(.primary)
                                    Spacer(minLength:6)
                                    Text(LuckyWish.all[p.wish].word).font(titleFace(19)).foregroundStyle(Porcelain.red)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).contextMenu{Button("Bỏ lộc này",systemImage:"trash",role:.destructive){store.edit{$0.picks.removeAll{$0.id==p.id}}}}
                            if p.id != mine.last?.id {Divider()}
                        }
                    }
                }
            }.pageEdge()
        }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Hái lộc đầu năm")
        .task {if !sample {await kin.load()}}
        .sheet(item:$shown){WishSheet(pick:$0)}
    }
}
