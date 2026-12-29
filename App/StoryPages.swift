import SwiftUI
import UniformTypeIdentifiers

private let leaf=Color(red:1,green:0.985,blue:0.94)
private let brown=Color(red:0.20,green:0.15,blue:0.10)
private let brass=Color(red:0.80,green:0.60,blue:0.27)

func storyTime(_ n:Double)->String {
    let v=max(0,Int(n.rounded()))
    return v>=3600 ? String(format:"%d:%02d:%02d",v/3600,v/60%60,v%60):String(format:"%d:%02d",v/60,v%60)
}
private func storyLength(_ n:Double)->String {
    let m=Int((n/60).rounded())
    if n<60 {return "\(max(0,Int(n.rounded()))) giây"}
    return m<60 ? "\(m) phút":"\(m/60) giờ \(m%60) phút"
}

/// The bound cover of one person's stories. It is also the picture on the lock screen.
struct StoryCover:View {
    let person:Kin
    let call:String
    var side:CGFloat=130
    static let cloths:[(Color,Color)]=[
        (Color(red:0.62,green:0.17,blue:0.12),Color(red:0.36,green:0.07,blue:0.06)),
        (Color(red:0.08,green:0.36,blue:0.31),Color(red:0.03,green:0.18,blue:0.17)),
        (Color(red:0.17,green:0.24,blue:0.42),Color(red:0.07,green:0.10,blue:0.22)),
        (Color(red:0.50,green:0.31,blue:0.14),Color(red:0.28,green:0.15,blue:0.06))]
    private var cloth:(Color,Color) {
        var n=0
        for byte in person.id.uuidString.utf8 {n=(n*31+Int(byte))%9973}
        return Self.cloths[n%Self.cloths.count]
    }
    var body:some View {
        let shape=RoundedRectangle(cornerRadius:side*0.07,style:.continuous)
        ZStack {
            LinearGradient(colors:[cloth.0,cloth.1],startPoint:.topLeading,endPoint:.bottomTrailing)
            HStack(spacing:0) {
                LinearGradient(colors:[.black.opacity(0.34),.white.opacity(0.13),.black.opacity(0.16),.clear],startPoint:.leading,endPoint:.trailing).frame(width:side*0.10)
                Spacer(minLength:0)
            }
            RoundedRectangle(cornerRadius:side*0.045).stroke(brass.opacity(0.85),lineWidth:max(1,side*0.008)).padding(EdgeInsets(top:side*0.05,leading:side*0.12,bottom:side*0.05,trailing:side*0.05))
            VStack(spacing:side*0.035) {
                KinPortrait(person:person,size:side*0.42)
                Text("Chuyện "+call+" kể").font(titleFace(side*0.105)).foregroundStyle(wheat).lineLimit(1).minimumScaleFactor(0.6)
                Text(person.name).font(.system(size:side*0.075,weight:.medium,design:.serif)).foregroundStyle(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.6)
            }.padding(.leading,side*0.14).padding(.trailing,side*0.08)
        }
        .frame(width:side,height:side).clipShape(shape)
        .shadow(color:.black.opacity(0.28),radius:side*0.04,x:side*0.015,y:side*0.03)
        .accessibilityElement(children:.ignore).accessibilityLabel("Chuyện "+call+" kể, "+person.name)
    }
    @MainActor static func picture(_ person:Kin,_ call:String)->UIImage? {
        let r=ImageRenderer(content:StoryCover(person:person,call:call,side:560).padding(20).background(Color(red:0.93,green:0.89,blue:0.80)))
        r.scale=1
        return r.uiImage
    }
}

struct StoryStudioTicket:Identifiable {
    let id=UUID()
    let person:Kin
    let call:String
    let prompt:StoryBook.Prompt?
}

/// The front page: this week's question, the books, the reminder.
struct StoryHome:View {
    @StateObject private var kin:KinStore
    @ObservedObject private var store=StoryStore.shared
    @ObservedObject private var player=StoryPlayer.shared
    @AppStorage(StoryReminder.on) private var weekly=false
    @AppStorage(StoryReminder.weekday) private var weekday=6
    @AppStorage(StoryReminder.hour) private var hour=9
    @State private var selected:UUID?
    @State private var studio:StoryStudioTicket?
    @State private var writing=false
    @State private var words=""
    @State private var choosing=false
    @State private var draft:KinDraft?
    @State private var notice=""
    @MainActor init(kin:KinStore?=nil) {_kin=StateObject(wrappedValue:kin ?? KinStore())}
    private var graph:KinGraph {kin.graph}
    private var today:Int {Day.today.id}
    private var week:Int {StoryBook.week(today)}
    private var asked:[Kin] {store.book.asked(graph,today:today).compactMap{graph.byID[$0]}.filter{$0.memorial==nil}}
    private var person:Kin? {
        let id=selected ?? store.book.turn(graph,week:week)
        return asked.first{$0.id==id} ?? asked.first
    }
    /// Everybody with a book, the most recent first.
    private var books:[(person:Kin,clips:[StoryClip])] {
        let groups=Dictionary(grouping:store.clips,by:\.person)
        let list=groups.compactMap{id,clips in graph.byID[id].map{(person:$0,clips:clips)}}
        func last(_ clips:[StoryClip])->Double {clips.map(\.take.time).max() ?? 0}
        return list.sorted{a,b in last(a.clips)>last(b.clips)}
    }
    private func call(_ p:Kin)->String {store.book.call(p,graph,today:today)}
    private func remind() {Task {await StoryReminder.sync()}}

    private var hero:some View {
        let total=store.clips.map(\.seconds).reduce(0,+)
        return ToolHero("Folk0","Chuyện ông bà kể","Mỗi tuần một câu hỏi. Ghi lại câu trả lời, app ghép thành sách nói cho con cháu."){
            if !store.clips.isEmpty {
                HStack(spacing:9) {
                    FigureTile(value:"\(store.clips.count)",caption:"Chuyện đã kể",icon:"waveform")
                    FigureTile(value:storyLength(total),caption:"Để dành",icon:"clock.fill")
                }
            }
        }
    }
    private var faces:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:12) {
                ForEach(asked){p in
                    let on=p.id==person?.id
                    Button {selected=p.id;Feel.tick()} label:{
                        VStack(spacing:5) {
                            KinPortrait(person:p,size:56,current:on)
                                .overlay(alignment:.bottomTrailing) {
                                    if store.book.told(p.id,in:week) {
                                        Image(systemName:"checkmark.circle.fill").font(.system(size:18)).foregroundStyle(.white,jadeText).background(Circle().fill(.white).padding(2))
                                    }
                                }
                            Text(StoryAsk.fill("{x}",call(p))).font(.footnote.weight(on ? .bold:.medium)).foregroundStyle(on ? jadeText:Color.secondary).lineLimit(1)
                        }.frame(minWidth:66).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(p.name).accessibilityAddTraits(on ? .isSelected:[])
                }
                Button {choosing=true} label:{
                    VStack(spacing:5) {
                        Image(systemName:"person.badge.plus").font(.title3).foregroundStyle(jadeText).frame(width:60,height:60).background(jadeText.opacity(0.12),in:Circle())
                        Text("Người kể").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                    }.frame(minWidth:66).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("story.tellers")
            }.padding(.horizontal,2).padding(.vertical,3)
        }
    }
    @ViewBuilder private func question(_ p:Kin)->some View {
        let prompt=store.book.prompt(p,graph,week:week)
        let done=store.book.told(p.id,in:week)
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(done ? "Tuần này đã kể, hỏi thêm nhé":"Câu hỏi tuần này").font(.subheadline.weight(.bold)).foregroundStyle(vermilion)
                Spacer(minLength:0)
                if let q=prompt {
                    Label(StoryAsk.chapters[q.chapter],systemImage:StoryAsk.icons[q.chapter]).font(.caption.weight(.semibold)).foregroundStyle(brown.opacity(0.7)).lineLimit(1)
                }
            }
            if let q=prompt {
                Text(q.ask).font(titleFace(25)).lineSpacing(5).foregroundStyle(brown).fixedSize(horizontal:false,vertical:true).accessibilityIdentifier("story.question")
                HStack(alignment:.top,spacing:8) {
                    Image(systemName:"arrow.turn.down.right").font(.caption.bold()).foregroundStyle(brass).padding(.top,3)
                    Text(q.hint).font(.subheadline).foregroundStyle(brown.opacity(0.75)).fixedSize(horizontal:false,vertical:true)
                }
            } else {
                Text("Đã hỏi hết 70 câu rồi. Viết câu của riêng nhà mình, hoặc cứ để "+call(p)+" kể tự do.").font(titleFace(20)).foregroundStyle(brown)
            }
            Button {studio=StoryStudioTicket(person:p,call:call(p),prompt:prompt)} label:{
                Label("Ghi lời "+call(p)+" kể",systemImage:"mic.fill")
            }.buttonStyle(SolidAction()).accessibilityIdentifier("story.record").disabled(!store.ready)
            HStack(spacing:8) {
                if let q=prompt {
                    Button("Câu khác") {
                        store.change{b in b.pass(p.id,q.key,week:week)}
                        Feel.page();remind()
                    }.buttonStyle(SoftAction(tone:Color(red:0.05,green:0.37,blue:0.32),wide:true)).accessibilityIdentifier("story.other")
                }
                Button("Tự viết câu") {words="";writing=true}.buttonStyle(SoftAction(tone:Color(red:0.05,green:0.37,blue:0.32),wide:true)).accessibilityIdentifier("story.write")
                Button("Kể tự do") {studio=StoryStudioTicket(person:p,call:call(p),prompt:nil)}.buttonStyle(SoftAction(tone:Color(red:0.05,green:0.37,blue:0.32),wide:true))
            }
        }
        .padding(18).frame(maxWidth:.infinity,alignment:.leading)
        .background {
            RoundedRectangle(cornerRadius:24,style:.continuous).fill(leaf)
                .overlay(alignment:.bottomTrailing) {PrintMark("Teapot",120).opacity(0.10).padding(8)}
                .overlay(RoundedRectangle(cornerRadius:24,style:.continuous).stroke(brass.opacity(0.45),lineWidth:1))
                .shadow(color:.black.opacity(0.08),radius:8,y:4)
        }
        .environment(\.colorScheme,.light)
    }
    private var shelf:some View {
        VStack(alignment:.leading,spacing:12) {
            PartTitle("Tủ sách nói")
            if books.isEmpty {
                EmptyHint(art:"Journal",title:"Cuốn đầu tiên đang chờ",note:"Kể xong câu đầu là có ngay một cuốn sách mang tên người kể.").tile()
            } else {
                LazyVGrid(columns:[GridItem(.flexible(),spacing:14),GridItem(.flexible(),spacing:14)],spacing:18) {
                    ForEach(books,id:\.person.id){row in
                        NavigationLink {StoryListen(person:row.person.id,kin:kin)} label:{
                            VStack(spacing:9) {
                                StoryCover(person:row.person,call:call(row.person),side:146)
                                Text("\(row.clips.count) chuyện · "+storyLength(row.clips.map(\.seconds).reduce(0,+))).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                            }.frame(maxWidth:.infinity).contentShape(Rectangle())
                        }.buttonStyle(PressDepth()).accessibilityIdentifier("story.book")
                    }
                }
            }
        }
    }
    private var reminder:some View {
        VStack(alignment:.leading,spacing:12) {
            Toggle(isOn:$weekly) {
                VStack(alignment:.leading,spacing:3) {
                    Text("Nhắc hỏi mỗi tuần").font(.headline)
                    Text("Gửi sẵn câu hỏi, lần lượt từng người.").font(.footnote).foregroundStyle(.secondary)
                }
            }.accessibilityIdentifier("story.weekly")
            if weekly {
                HStack {
                    Picker("Ngày",selection:$weekday){ForEach(0..<7,id:\.self){Text(weekdays[$0]).tag($0)}}
                    Spacer()
                    Picker("Giờ",selection:$hour){ForEach(6..<22,id:\.self){Text("\($0) giờ").tag($0)}}
                }.pickerStyle(.menu).tint(jadeText)
            }
            if !notice.isEmpty {Notice(notice,warning:true)}
        }.tile()
        .onChange(of:weekly) {_,on in
            Task {
                let good=await StoryReminder.sync(ask:on)
                if !good {weekly=false;notice="Chưa được phép gửi thông báo. Mở Cài đặt → ViePN Plus → Thông báo để bật."}
                else if on {notice=""}
            }
        }
        .onChange(of:weekday){_,_ in remind()}
        .onChange(of:hour){_,_ in remind()}
    }
    @ViewBuilder private var welcome:some View {
        VStack(spacing:14) {
            EmptyHint(art:"MemoryTree",title:"Ai sẽ kể chuyện?",note:"Thêm ông bà, cha mẹ vào Gia phả. Mỗi người sẽ có câu hỏi và cuốn sách nói của riêng mình.")
            Button("Thêm người kể",systemImage:"person.badge.plus") {draft=KinDraft()}.buttonStyle(SolidAction()).disabled(!kin.loaded)
        }.tile(18)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                hero
                if !store.problem.isEmpty {Notice(store.problem,warning:!store.ready).onTapGesture{store.problem=""}}
                if !kin.problem.isEmpty {Notice(kin.problem,warning:true)}
                if !kin.loaded {
                    if kin.problem.isEmpty {ProgressView().frame(maxWidth:.infinity).padding(30)}
                } else if graph.people.isEmpty {welcome} else {
                    faces
                    if let p=person {question(p)}
                    else {
                        VStack(spacing:12) {
                            Text("Chọn người sẽ kể chuyện cho cả nhà.").foregroundStyle(.secondary)
                            Button("Chọn người kể",systemImage:"person.2.fill"){choosing=true}.buttonStyle(SolidAction())
                        }.tile()
                    }
                    shelf
                    if !asked.isEmpty {reminder}
                }
                Text("Bản ghi chỉ nằm trên máy này. Nhớ tạo bản sao trong Cá nhân → Sao lưu toàn bộ.").font(.footnote).foregroundStyle(.secondary).padding(.horizontal,4)
            }.padding(16)
        }.paper().navigationTitle("Chuyện ông bà kể").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge:.bottom) {if player.current != nil {StoryMiniBar()}}
        .task {await kin.load();await store.load();remind()}
        .fullScreenCover(item:$studio,onDismiss:remind) {StoryStudio(ticket:$0)}
        .sheet(isPresented:$choosing,onDismiss:remind) {StoryTellers(graph:graph)}
        .sheet(item:$draft) {KinEditor(store:kin,draft:$0)}
        .alert("Câu hỏi của gia đình",isPresented:$writing,presenting:person) {p in
            TextField("Con trâu nhà mình tên gì?",text:$words)
            Button("Thêm") {
                let text=String(words.trimmingCharacters(in:.whitespacesAndNewlines).prefix(200))
                guard !text.isEmpty else{return}
                store.change{b in b.own.removeAll{$0.person==p.id};b.own.append(.init(person:p.id,ask:text))}
                remind()
            }
            Button("Hủy",role:.cancel){}
        } message:{p in Text("Hỏi "+call(p)+" điều cả nhà vẫn tò mò.")}
    }
}

/// Who is asked, and how the family calls them.
private struct StoryTellers:View {
    let graph:KinGraph
    @ObservedObject private var store=StoryStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var chosen=[UUID]()
    @State private var names=[UUID:String]()
    private var living:[Kin] {
        graph.people.filter{$0.memorial==nil}.sorted{a,b in
            let left=(graph.levels[a.id] ?? 1,a.birthday ?? Int.max),right=(graph.levels[b.id] ?? 1,b.birthday ?? Int.max)
            return left<right
        }
    }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(living){p in
                        let on=chosen.contains(p.id)
                        VStack(alignment:.leading,spacing:8) {
                            Toggle(isOn:Binding(get:{on},set:{v in if v {chosen.append(p.id)} else {chosen.removeAll{$0==p.id}}})) {
                                HStack(spacing:11) {
                                    KinPortrait(person:p,size:40)
                                    Text(p.name).font(.headline)
                                }
                            }
                            if on {
                                HStack {
                                    Text("Gọi là").font(.subheadline).foregroundStyle(.secondary)
                                    TextField("ông, bà, ngoại, bác Hai…",text:Binding(get:{names[p.id] ?? ""},set:{names[p.id]=$0})).textInputAutocapitalization(.never)
                                }.padding(.leading,51)
                            }
                        }
                    }
                } footer:{Text("Câu hỏi sẽ dùng cách gọi này, ví dụ “Hồi nhỏ ngoại hay chơi trò gì nhất?”. Người đã khuất không có trong danh sách, bản ghi cũ của họ vẫn nằm trong Tủ sách nói.")}
            }.paper().navigationTitle("Người kể chuyện").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}
                ToolbarItem(placement:.confirmationAction){
                    Button("Xong") {
                        let ok=store.change {b in
                            b.tellers=living.map(\.id).filter(chosen.contains)
                            for p in living {
                                let word=(names[p.id] ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
                                b.setCall(p.id,word==StoryBook.address(p,graph,today:Day.today.id) ? "":word)
                            }
                        }
                        if ok {dismiss()}
                    }.disabled(!store.ready)
                }
            }
            .onAppear {
                guard names.isEmpty else{return}
                let today=Day.today.id
                chosen=store.book.asked(graph,today:today)
                for p in living {names[p.id]=store.book.call(p,graph,today:today)}
            }
        }
    }
}

/// The recording room: one question in large letters, one button.
struct StoryStudio:View {
    let ticket:StoryStudioTicket
    @StateObject private var tape=StoryRecorder()
    @ObservedObject private var store=StoryStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var kept:StoryTake?
    @State private var leaving=false
    @State private var redo=false
    @State private var pose=false
    #if targetEnvironment(simulator)
    init(ticket:StoryStudioTicket,pose:Bool=false) {self.ticket=ticket;_pose=State(initialValue:pose)}
    #else
    init(ticket:StoryStudioTicket) {self.ticket=ticket}
    #endif
    private var live:Bool {tape.state == .recording || tape.state == .paused}
    private var bars:some View {
        HStack(spacing:3.5) {
            ForEach(tape.levels.indices,id:\.self){i in
                Capsule().fill(wheat.opacity(0.35+0.65*tape.levels[i])).frame(width:4,height:5+50*tape.levels[i])
            }
        }.frame(height:58).accessibilityHidden(true)
    }
    private var page:some View {
        VStack(spacing:18) {
            KinPortrait(person:ticket.person,size:84,current:true)
            if let q=ticket.prompt {
                Text(q.ask).font(titleFace(30)).lineSpacing(6).multilineTextAlignment(.center).minimumScaleFactor(0.6)
                Text(q.hint).font(.title3).foregroundStyle(wheat).multilineTextAlignment(.center)
            } else {
                Text("Mời "+ticket.call+" kể").font(titleFace(32)).multilineTextAlignment(.center)
                Text("Chuyện gì cũng được, cứ thong thả.").font(.title3).foregroundStyle(wheat).multilineTextAlignment(.center)
            }
        }.padding(.horizontal,24)
    }
    private var controls:some View {
        VStack(spacing:8) {
            if live || tape.state == .saving {
                bars
                Text(storyTime(tape.clock)).font(titleFace(38)).monospacedDigit().accessibilityLabel("Đã ghi "+storyLength(tape.clock))
            }
            if !tape.problem.isEmpty {
                Text(tape.problem).font(.subheadline).multilineTextAlignment(.center).padding(12)
                    .background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:14)).padding(.horizontal,24)
            }
            if tape.state == .saving {
                ProgressView().tint(.white).frame(height:120)
                Text("Đang cất vào sách…").foregroundStyle(wheat)
            } else {
                HStack(spacing:18) {
                    Color.clear.frame(width:78,height:78)
                    MicButton(active:tape.state == .recording,label:live ? "Xong, cất bản ghi":"Bắt đầu ghi") {
                        if live {finish()} else {Task {await tape.start(ticket.person.id,ticket.prompt)}}
                    }.accessibilityIdentifier("story.mic")
                    if live {
                        Button {if tape.state == .paused {tape.resume()} else {tape.pause()}} label:{
                            VStack(spacing:4) {
                                Image(systemName:tape.state == .paused ? "record.circle":"pause.fill").font(.title2).frame(width:56,height:56).background(.white.opacity(0.16),in:Circle())
                                Text(tape.state == .paused ? "Ghi tiếp":"Tạm dừng").font(.caption.weight(.semibold))
                            }.frame(width:78).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    } else {Color.clear.frame(width:78,height:78)}
                }
                Text(tape.state == .recording ? "Đang ghi. Chạm nút đỏ khi kể xong.":tape.state == .paused ? "Đang tạm dừng. Chạm micro để cất bản ghi.":"Đặt máy gần người kể rồi chạm micro.").font(.subheadline).foregroundStyle(wheat).multilineTextAlignment(.center)
            }
        }
    }
    private func finish() {
        Task {
            if let take=await tape.stop() {Feel.done();kept=take}
        }
    }
    var body:some View {
        NavigationStack {
            Group {
                if let take=kept {
                    StoryEditor(take:take,fresh:true,again:{redo=true},close:{dismiss()})
                } else {
                    GeometryReader {g in
                        ScrollView {
                            VStack(spacing:24) {
                                Spacer(minLength:10)
                                page
                                Spacer(minLength:10)
                                controls
                            }.padding(.vertical,18).frame(maxWidth:.infinity,minHeight:g.size.height)
                        }.scrollBounceBehavior(.basedOnSize)
                    }
                    .foregroundStyle(.white)
                    .background {
                        LinearGradient(colors:[pine,Color(red:0.03,green:0.11,blue:0.17)],startPoint:.top,endPoint:.bottom)
                            .overlay(alignment:.top) {Circle().fill(RadialGradient(colors:[wheat.opacity(0.26),.clear],center:.center,startRadius:0,endRadius:230)).frame(width:460,height:460).offset(y:-90)}
                            .ignoresSafeArea()
                    }
                    .toolbar {
                        ToolbarItem(placement:.cancellationAction) {
                            Button("Đóng") {if live {leaving=true} else {dismiss()}}.foregroundStyle(.white).disabled(tape.state == .saving)
                        }
                    }.toolbarColorScheme(.dark,for:.navigationBar)
                }
            }.navigationBarTitleDisplayMode(.inline)
        }
        .confirmationDialog("Đang ghi dở. Cất phần đã ghi chứ?",isPresented:$leaving,titleVisibility:.visible) {
            Button("Cất bản ghi"){finish()}
            Button("Bỏ bản ghi này",role:.destructive){tape.cancel();dismiss()}
            Button("Ghi tiếp",role:.cancel){}
        }
        .confirmationDialog("Xóa bản vừa ghi để ghi lại?",isPresented:$redo,titleVisibility:.visible) {
            Button("Xóa và ghi lại",role:.destructive) {
                if let take=kept,let clip=store.clips.first(where:{$0.id==take.file}) {store.remove(clip)}
                kept=nil
            }
        }
        #if targetEnvironment(simulator)
        .onAppear {if pose {tape.pose(83)}}
        #endif
    }
}

/// Name, notes and choices of one recording.
struct StoryEditor:View {
    @State var take:StoryTake
    var fresh=false
    var again:(()->Void)?
    let close:()->Void
    private static let alone="gia đình"
    @ObservedObject private var store=StoryStore.shared
    @ObservedObject private var player=StoryPlayer.shared
    private var clip:StoryClip? {store.clips.first{$0.id==take.file}}
    private func save() {
        var next=take
        next.title=String(take.title.trimmingCharacters(in:.whitespacesAndNewlines).prefix(80))
        next.note=String(take.note.prefix(4000))
        let was=store.book.takes.first{$0.file==take.file}?.keepsake ?? false
        store.problem=""
        store.update(next)
        if let clip=clip,was || next.keepsake {store.mark(clip,next.keepsake)}
        if player.name==Self.alone {player.halt()}
        Task {await StoryReminder.sync()}
        if store.problem.isEmpty {close()}
    }
    var body:some View {
        Form {
            if fresh {
                ToolHero("Journal","Đã cất vào sách",storyLength(take.seconds)+". Đặt tên để con cháu dễ tìm.").bareRow()
            }
            if !store.problem.isEmpty {Notice(store.problem,warning:true).bareRow()}
            Section {
                if !take.ask.isEmpty {Text(take.ask).font(.system(.body,design:.serif)).italic().foregroundStyle(.secondary)}
                TextField(take.ask.isEmpty ? "Tên câu chuyện":"Tên câu chuyện, ví dụ Con trâu đầu đời",text:$take.title)
                if let clip=clip {
                    let on=player.current?.id==clip.id && player.playing
                    Button {
                        if player.current?.id==clip.id {player.toggle()} else {player.play([clip],name:Self.alone,cover:nil,intro:false)}
                    } label:{Label(on ? "Tạm dừng · "+storyTime(player.clock):"Nghe lại · "+storyTime(take.seconds),systemImage:on ? "pause.fill":"play.fill")}
                }
            } header:{PartTitle("Câu chuyện")}
            Section {
                TextField("Ai có mặt, chuyện xảy ra ở đâu, tên người được nhắc đến…",text:$take.note,axis:.vertical).lineLimit(4...12).font(.system(.body,design:.serif)).lineSpacing(4)
            } header:{PartTitle("Ghi chú cho con cháu")}
            Section {
                Toggle("Phát vào ngày giỗ",isOn:$take.keepsake)
                Toggle("Có trong sách nói",isOn:Binding(get:{!take.hidden},set:{take.hidden = !$0}))
            } footer:{Text("Mỗi người có một bản ghi được chọn cho ngày giỗ. Chưa chọn thì app dùng bản mới nhất.")}
            Section {
                Button("Lưu"){save()}.buttonStyle(SolidAction()).cardRow().accessibilityIdentifier("story.save")
                if let again=again {Button("Ghi lại từ đầu"){player.halt();again()}.buttonStyle(SoftAction(tone:.red,wide:true)).cardRow()}
            }
        }.paper().navigationTitle(fresh ? "Kể xong":"Sửa bản ghi").navigationBarTitleDisplayMode(.inline)
        .toolbar {if !fresh {ToolbarItem(placement:.cancellationAction){Button("Hủy"){close()}}}}
    }
}

/// The audio book of one person.
struct StoryListen:View {
    let person:UUID
    @StateObject private var kin:KinStore
    @ObservedObject private var store=StoryStore.shared
    @ObservedObject private var player=StoryPlayer.shared
    @AppStorage("story.read") private var reads=true
    @State private var editing:StoryTake?
    @State private var removing:StoryClip?
    @State private var studio:StoryStudioTicket?
    @State private var importing=false
    @State private var bringing=false
    @State private var job:Task<Void,Never>?
    @State private var share=0.0
    @State private var file:URL?
    @State private var notice=""
    @State private var warning=false
    @MainActor init(person:UUID,kin:KinStore?=nil) {
        self.person=person
        _kin=StateObject(wrappedValue:kin ?? KinStore())
    }
    private var p:Kin? {kin.graph.byID[person]}
    private var call:String {p.map{store.book.call($0,kin.graph,today:Day.today.id)} ?? "người thân"}
    private var clips:[StoryClip] {
        let mine=store.clips(of:person)
        let rows=Dictionary(mine.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        return StoryBook.ordered(mine.map(\.take)).compactMap{rows[$0.file]}
    }
    private var told:[StoryClip] {clips.filter{!$0.take.hidden}}
    private var chapters:[(id:Int,clips:[StoryClip])] {
        let groups=Dictionary(grouping:clips){$0.take.chapter}
        return groups.keys.sorted().map{(id:$0,clips:groups[$0] ?? [])}
    }
    private var mine:Bool {player.current?.person==person}
    private func say(_ text:String,_ bad:Bool=false) {notice=text;warning=bad}
    private func play(_ from:String?) {
        guard let p=p else{return}
        let list=told.contains{$0.id==from} || from==nil ? told:clips
        player.play(list,from:from,name:call,cover:StoryCover.picture(p,call))
    }
    private func export() {
        guard let p=p,job==nil else{return}
        share=0;say("")
        job=Task {
            defer{job=nil}
            do {file=try await StoryExport.make(told,name:call,cover:StoryCover.picture(p,call),reads:reads){share=$0}}
            catch is CancellationError {say("Đã hủy.")}
            catch {say("Chưa ghép được sách nói. "+error.localizedDescription,true)}
        }
    }
    private func top(_ p:Kin)->some View {
        VStack(spacing:15) {
            StoryCover(person:p,call:call,side:200)
            VStack(spacing:4) {
                Text(p.name).font(titleFace(24)).multilineTextAlignment(.center)
                Text(told.isEmpty ? "Chưa có chuyện nào":"\(told.count) chuyện · "+storyLength(told.map(\.seconds).reduce(0,+))).font(.subheadline).foregroundStyle(.secondary)
            }
            if !told.isEmpty {
                Button {if mine {player.toggle()} else {play(nil)}} label:{
                    Label(mine && player.playing ? "Tạm dừng":mine ? "Nghe tiếp":"Nghe từ đầu",systemImage:mine && player.playing ? "pause.fill":"play.fill")
                }.buttonStyle(SolidAction()).accessibilityIdentifier("story.play")
            }
        }.frame(maxWidth:.infinity).padding(.vertical,8)
    }
    private func row(_ clip:StoryClip)->some View {
        let on=player.current?.id==clip.id
        return HStack(spacing:11) {
            Button {if on {player.toggle()} else {play(clip.id)}} label:{
                HStack(spacing:12) {
                    Image(systemName:on && player.playing ? "waveform":"play.fill").font(.body.weight(.semibold)).foregroundStyle(on ? .white:jadeText)
                        .frame(width:40,height:40).background(on ? vermilion:jadeText.opacity(0.12),in:Circle())
                    VStack(alignment:.leading,spacing:3) {
                        Text(clip.title).font(.headline).foregroundStyle(.primary).lineLimit(2)
                        Text(storyTime(clip.seconds)+" · "+Day(clip.take.day).label).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        if !clip.take.note.isEmpty {Text(clip.take.note).font(.footnote).foregroundStyle(.secondary).lineLimit(2)}
                        if clip.take.keepsake || clip.take.hidden {
                            FlowRow {
                                if clip.take.keepsake {Chip("Phát ngày giỗ",tone:vermilion)}
                                if clip.take.hidden {Chip("Ngoài sách nói",tone:.gray)}
                            }
                        }
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Menu {
                Button("Sửa tên, ghi chú",systemImage:"pencil"){editing=clip.take}
                Button(clip.take.keepsake ? "Bỏ chọn cho ngày giỗ":"Phát vào ngày giỗ",systemImage:"flame"){store.mark(clip,!clip.take.keepsake)}
                ShareLink(item:clip.url){Label("Gửi bản ghi",systemImage:"square.and.arrow.up")}
                Button("Xóa bản ghi",systemImage:"trash",role:.destructive){removing=clip}
            } label:{Image(systemName:"ellipsis.circle").font(.title3).foregroundStyle(.secondary).frame(width:40,height:44)}
                .accessibilityLabel("Tùy chọn cho "+clip.title)
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if let p=p {
                    top(p)
                    if !notice.isEmpty {Notice(notice,warning:warning)}
                    if !player.problem.isEmpty {Notice(player.problem,warning:true).onTapGesture{player.problem=""}}
                    ForEach(chapters,id:\.id){part in
                        VStack(alignment:.leading,spacing:11) {
                            Label {PartTitle(StoryAsk.chapters[part.id])} icon:{Image(systemName:StoryAsk.icons[part.id]).foregroundStyle(vermilion)}
                            VStack(spacing:11) {
                                ForEach(part.clips){clip in
                                    row(clip)
                                    if clip.id != part.clips.last?.id {Divider().padding(.leading,52)}
                                }
                            }.tile()
                        }
                    }
                    VStack(alignment:.leading,spacing:12) {
                        if p.memorial==nil {
                            Button("Ghi thêm chuyện",systemImage:"mic.fill") {
                                studio=StoryStudioTicket(person:p,call:call,prompt:store.book.prompt(p,kin.graph,week:StoryBook.week(Day.today.id)))
                            }.buttonStyle(SoftAction(wide:true)).disabled(!store.ready)
                        }
                        Button(bringing ? "Đang đưa vào sách…":"Thêm bản ghi có sẵn",systemImage:"square.and.arrow.down"){importing=true}.buttonStyle(SoftAction(wide:true)).disabled(bringing || !store.ready)
                        if !told.isEmpty {
                            Toggle(isOn:$reads) {
                                VStack(alignment:.leading,spacing:3) {
                                    Text("Đọc câu hỏi trước mỗi chuyện")
                                    Text(StoryVoice.available ? "Dùng giọng tiếng Việt của iPhone.":"Máy chưa có giọng tiếng Việt. Tải trong Cài đặt → Trợ năng → Nội dung được đọc.").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            if job != nil {
                                ProgressView(value:min(1,max(0,share))) {Text("Đang ghép sách nói").font(.subheadline)}.tint(vermilion)
                                Button("Hủy"){job?.cancel()}.buttonStyle(SoftAction(tone:.red,wide:true))
                            } else {
                                Button("Ghép thành một tệp để gửi",systemImage:"square.and.arrow.up.on.square"){export()}.buttonStyle(SolidAction()).accessibilityIdentifier("story.export")
                            }
                        }
                    }.tile()
                } else if kin.loaded {
                    EmptyHint(art:"MemoryTree",title:"Không còn trong Gia phả",note:"Người này đã được gỡ khỏi Gia phả. Bản ghi vẫn nằm trên máy.").tile()
                } else {ProgressView().frame(maxWidth:.infinity).padding(40)}
            }.padding(16)
        }.paper().navigationTitle("Sách nói").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge:.bottom) {if player.current != nil {StoryMiniBar()}}
        .task {
            if !kin.loaded {await kin.load()}
            if !store.ready || store.clips.isEmpty {await store.load()}
        }
        .onDisappear {job?.cancel()}
        .sheet(item:$editing) {take in NavigationStack {StoryEditor(take:take,close:{editing=nil})}}
        .sheet(isPresented:Binding(get:{file != nil},set:{if !$0 {file=nil}})) {
            if let file=file,let p=p {StoryGift(file:file,person:p,call:call,seconds:told.map(\.seconds).reduce(0,+))}
        }
        .fullScreenCover(item:$studio) {StoryStudio(ticket:$0)}
        .fileImporter(isPresented:$importing,allowedContentTypes:[.audio],allowsMultipleSelection:true) {result in
            switch result {
            case .failure(let e):say(e.localizedDescription,true)
            case .success(let urls):
                bringing=true
                Task {
                    defer{bringing=false}
                    var n=0
                    do {
                        for url in urls {_=try await store.bring(url,for:person);n+=1}
                        say("Đã thêm \(n) bản ghi vào sách.")
                    } catch {say((n>0 ? "Đã thêm \(n) bản ghi. ":"")+"Có tệp không đọc được. "+error.localizedDescription,true)}
                }
            }
        }
        .confirmationDialog("Xóa hẳn bản ghi này? Không lấy lại được.",isPresented:Binding(get:{removing != nil},set:{if !$0 {removing=nil}}),titleVisibility:.visible,presenting:removing) {clip in
            Button("Xóa bản ghi",role:.destructive){player.forget(clip.id);store.remove(clip)}
        }
    }
}

/// The finished file.
private struct StoryGift:View {
    let file:URL
    let person:Kin
    let call:String
    let seconds:Double
    @Environment(\.dismiss) private var dismiss
    private var weight:String {
        let n=(try? file.resourceValues(forKeys:[.fileSizeKey]))?.fileSize ?? 0
        return ByteCountFormatter.string(fromByteCount:Int64(n),countStyle:.file)
    }
    var body:some View {
        VStack(spacing:16) {
            StoryCover(person:person,call:call,side:150).padding(.top,26)
            Text("Sách nói đã sẵn sàng").font(titleFace(23))
            Text("Một tệp âm thanh "+weight+", nghe được trên mọi máy.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            ShareLink(item:file){Label("Gửi cho cả nhà",systemImage:"square.and.arrow.up")}.buttonStyle(SolidAction())
            Button("Để sau"){dismiss()}.buttonStyle(SoftAction(wide:true))
        }.padding(20).frame(maxWidth:.infinity,maxHeight:.infinity).paper().presentationDetents([.medium,.large])
    }
}

/// Stays at the bottom while something is playing.
struct StoryMiniBar:View {
    @ObservedObject private var player=StoryPlayer.shared
    @State private var drag:Double?
    private func icon(_ name:String,_ label:String,_ size:CGFloat=19,_ act:@escaping ()->Void)->some View {
        Button(action:act) {Image(systemName:name).font(.system(size:size,weight:.semibold)).frame(width:44,height:44).contentShape(Rectangle())}
            .buttonStyle(.plain).accessibilityLabel(label)
    }
    var body:some View {
        if let clip=player.current {
            VStack(spacing:4) {
                HStack(spacing:8) {
                    VStack(alignment:.leading,spacing:2) {
                        Text(clip.title).font(.subheadline.bold()).lineLimit(1)
                        Text(player.asking && !clip.take.ask.isEmpty ? "Đang đọc câu hỏi":"Chuyện "+player.name+" kể · \(player.at+1)/\(player.list.count)").font(.caption).foregroundStyle(wheat).lineLimit(1)
                    }
                    Spacer(minLength:0)
                    Button(player.speed==1 ? "1x":player.speed==1.25 ? "1,25x":"1,5x") {
                        player.setSpeed(player.speed==1 ? 1.25:player.speed==1.25 ? 1.5:1)
                    }.font(.footnote.bold()).buttonStyle(.plain).frame(minWidth:44,minHeight:44).accessibilityLabel("Tốc độ nghe")
                    icon("xmark","Đóng trình nghe",15){player.halt()}
                }
                HStack(spacing:9) {
                    Text(storyTime(drag ?? player.clock))
                    Slider(value:Binding(get:{drag ?? min(player.clock,clip.seconds)},set:{drag=$0}),in:0...max(1,clip.seconds)) {on in
                        if !on,let t=drag {player.seek(t);drag=nil}
                    }.tint(wheat).disabled(player.asking).accessibilityLabel("Vị trí")
                    Text(storyTime(clip.seconds))
                }.font(.caption).monospacedDigit()
                HStack(spacing:14) {
                    icon("backward.end.fill","Chuyện trước"){player.jump(-1)}.disabled(player.at==0)
                    icon("gobackward.15","Lùi 15 giây",22){player.seek(player.clock-15)}
                    icon(player.playing ? "pause.circle.fill":"play.circle.fill",player.playing ? "Tạm dừng":"Nghe",42){player.toggle()}
                    icon("goforward.15","Tới 15 giây",22){player.seek(player.clock+15)}
                    icon("forward.end.fill","Chuyện sau"){player.jump(1)}.disabled(player.at+1>=player.list.count)
                }
            }
            .padding(.horizontal,15).padding(.vertical,9).foregroundStyle(.white)
            .background(LinearGradient(colors:[pine,Color(red:0.03,green:0.13,blue:0.18)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:24,style:.continuous))
            .shadow(color:.black.opacity(0.25),radius:10,y:4).padding(.horizontal,12).padding(.bottom,6)
        }
    }
}

/// A row that leads to the front page from the lists of tools.
struct StoryDoor:View {
    var body:some View {
        NavigationLink {StoryHome()} label:{ArtRow(art:"Folk0",title:"Chuyện ông bà kể",subtitle:"Mỗi tuần một câu hỏi, ghép thành sách nói")}.accessibilityIdentifier("story.open")
    }
}
/// In the profile of the family tree.
struct StoryKinLink:View {
    let person:Kin
    @State private var count=0
    var body:some View {
        NavigationLink {StoryListen(person:person.id)} label:{
            Label(count>0 ? "Sách nói · \(count) chuyện":"Sách nói",systemImage:"headphones")
        }.task(id:person.id){count=StoryShelf.files().filter{StoryTake.owner($0)==person.id}.count}
    }
}
/// The question of the week on the page of today, until it has been told.
struct StoryNudge:View {
    @State private var line:(call:String,ask:String)?
    @ObservedObject private var store=StoryStore.shared
    private func look() async {
        let found=await Task.detached(priority:.utility) {()->(String,String)? in
            guard let graph=try? KinStorage.load(),!graph.people.isEmpty,let book=try? StoryShelf.read() else{return nil}
            let today=Day.today.id,week=StoryBook.week(today)
            guard let id=book.turn(graph,week:week),!book.told(id,in:week),let p=graph.byID[id],let q=book.prompt(p,graph,week:week) else{return nil}
            return (book.call(p,graph,today:today),q.ask)
        }.value
        line=found.map{(call:$0.0,ask:$0.1)}
    }
    var body:some View {
        VStack(spacing:0) {
            if let line=line {
                NavigationLink {StoryHome().toolbar(.visible,for:.navigationBar)} label:{
                    HStack(spacing:12) {
                        PrintMark("Folk0",54)
                        VStack(alignment:.leading,spacing:4) {
                            Text("Tuần này hỏi "+line.call).font(.caption.bold()).foregroundStyle(vermilion)
                            Text(line.ask).font(.system(.subheadline,design:.serif).weight(.semibold)).foregroundStyle(brown).multilineTextAlignment(.leading).lineLimit(3)
                        }
                        Spacer(minLength:0)
                        Image(systemName:"mic.fill").foregroundStyle(.white).frame(width:40,height:40).background(pine,in:Circle())
                    }.padding(13).background(leaf,in:RoundedRectangle(cornerRadius:20,style:.continuous))
                        .overlay(RoundedRectangle(cornerRadius:20,style:.continuous).stroke(brass.opacity(0.4),lineWidth:1))
                }.buttonStyle(.plain).accessibilityIdentifier("home.story")
            }
        }
        // Nothing to ask leaves no gap in the page.
        .padding(.bottom,line==nil ? -13:0)
        .task(id:store.book){await look()}
    }
}
