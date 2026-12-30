import SwiftUI
import WidgetKit
import ActivityKit
import UserNotifications

/// The eleven Premium widgets, each shown the way it sits under the clock.
struct LockWidgets:View {
    @State private var face=LockFace.age
    @AppStorage("guideYear") private var year=0
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// Until the first touch the card shows one widget after the other.
    @State private var touring=true
    @State private var air:LockFilm? = LockFilm.season(.today)
    var now=Date()
    private var facts:LockFacts {
        var f=LockFacts.sample(Day(now),face)
        if (1900...2100).contains(year) {f.birth=year}
        f.air=air
        return f
    }
    private func preview(_ kind:LockFace)->some View {
        HStack(spacing:16) {
            LockPro(face:kind,now:now,family:.accessoryRectangular,facts:facts).frame(width:172,height:72)
            LockPro(face:kind,now:now,family:.accessoryCircular,facts:facts).frame(width:68,height:68)
        }.allowsHitTesting(false)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("Crescent","Widget khóa Premium","Mười một mẫu biết chuyển động, ngay dưới đồng hồ.")
                VStack(spacing:12) {
                    Text("09:41").font(.system(size:62,weight:.semibold,design:.rounded)).accessibilityHidden(true)
                    preview(face).id(face).transition(.opacity)
                    Text(face.guide).font(.subheadline).multilineTextAlignment(.center).opacity(0.86).frame(minHeight:42)
                }.padding(18).frame(maxWidth:.infinity).foregroundStyle(.white)
                    .background {
                        ZStack {
                            LinearGradient(colors:[pine,Color(red:0.03,green:0.12,blue:0.20)],startPoint:.topLeading,endPoint:.bottomTrailing)
                            LockAir(motion:.stars)
                        }.clipShape(RoundedRectangle(cornerRadius:26,style:.continuous))
                    }
                FlowRow(gap:8) {
                    ForEach(LockFace.allCases) {k in
                        Button {touring=false;face=k} label:{
                            Text(k.title).font(.subheadline.weight(.semibold)).padding(.horizontal,13).frame(height:40)
                                .foregroundStyle(k==face ? Color.white:Color.primary).background(k==face ? pine:Color.secondary.opacity(0.12),in:Capsule())
                        }.buttonStyle(.plain).accessibilityAddTraits(k==face ? .isSelected:[]).accessibilityIdentifier("lock.face."+k.rawValue)
                    }
                }
                VStack(alignment:.leading,spacing:11) {
                    Text("Chuyển động").font(titleFace(19))
                    Picker("Cảnh sau chữ",selection:$air) {
                        Text("Hoa rơi").tag(Optional(LockFilm.petals))
                        Text("Sao").tag(Optional(LockFilm.stars))
                        Text("Mưa").tag(Optional(LockFilm.rain))
                        Text("Đom đóm").tag(Optional(LockFilm.flies))
                        Text("Tắt").tag(nil as LockFilm?)
                    }.pickerStyle(.segmented)
                    Text("Hình trên widget đổi mỗi giây một lần, kể cả khi app đã đóng. Khi màn hình luôn bật mờ đi, hình đứng yên để đỡ pin.").font(.footnote).foregroundStyle(.secondary)
                }.tile(16)
                VStack(alignment:.leading,spacing:11) {
                    Text("Cách thêm").font(titleFace(19))
                    step(1,"Nhấn giữ màn hình khóa, chọn Tùy chỉnh.")
                    step(2,"Chạm vùng tiện ích dưới đồng hồ, tìm ViePN Plus rồi thêm Khóa Premium.")
                    step(3,"Chạm lại vào tiện ích để chọn Nội dung và Chuyển động.")
                    Text("Bản xem thử dùng dữ liệu mẫu. Uống nước và Thói quen có thể cần Face ID nhận ra bạn trước khi đếm.").font(.footnote).foregroundStyle(.secondary)
                }.tile(16)
                if PetHome.shared==nil {
                    Notice("Bản này được ký không có App Group, nên Ngày nhớ chưa hiện được và số ly trên widget đếm riêng với app.",warning:true)
                }
                VStack(alignment:.leading,spacing:11) {
                    Text("Nút ở góc màn hình khóa").font(titleFace(19))
                    corner("target","Tập trung","Đếm ngược 25 phút")
                    corner("flame.fill","Tuần hương","Đếm 45 phút từ lúc thắp hương")
                    corner("drop.fill","Uống nước","Thêm một ly")
                    corner("house.fill","Ngôi nhà ký ức","Vào thẳng nhà và bàn thờ")
                    Text("Cần iOS 18. Trong Tùy chỉnh, chạm dấu trừ ở nút đèn pin hoặc máy ảnh rồi tìm ViePN Plus.").font(.footnote).foregroundStyle(.secondary)
                }.tile(16)
            }.padding(16)
        }.paper().navigationTitle("Widget khóa").navigationBarTitleDisplayMode(.inline)
            .task(id:touring) {
                while touring && !reduce {
                    do {try await Task.sleep(for:.seconds(3.2))} catch {return}
                    let all=LockFace.allCases
                    let next=((all.firstIndex(of:face) ?? 0)+1)%all.count
                    withAnimation(.easeInOut(duration:0.5)) {face=all[next]}
                }
            }
    }
    private func step(_ n:Int,_ text:String)->some View {
        HStack(alignment:.firstTextBaseline,spacing:10) {
            Text(String(n)).font(.footnote.bold()).foregroundStyle(jadeText).frame(width:24,height:24).background(jadeText.opacity(0.12),in:Circle())
            Text(text).font(.subheadline).fixedSize(horizontal:false,vertical:true)
        }
    }
    private func corner(_ icon:String,_ title:String,_ note:String)->some View {
        HStack(spacing:12) {
            Image(systemName:icon).font(.headline).foregroundStyle(.white).frame(width:42,height:42).background(pine,in:Circle())
            VStack(alignment:.leading,spacing:1) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(note).font(.footnote).foregroundStyle(.secondary)
            }
        }.accessibilityElement(children:.combine)
    }
}

/// Starts timers that count down on the lock screen and in the Dynamic Island.
struct LockTimers:View {
    @State private var running=[Activity<LockTimerAttributes>]()
    @State private var problem=""
    @State private var busy=false
    private let columns=[GridItem(.flexible(),spacing:12),GridItem(.flexible(),spacing:12)]
    private func reload() {running=Activity<LockTimerAttributes>.activities.filter{$0.activityState == .active || $0.activityState == .stale}}
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("Watch","Hẹn giờ trên màn hình khóa","Tạm dừng, thêm 5 phút hoặc dừng mà không cần mở app.")
                if !running.isEmpty {
                    Text("Đang chạy").font(titleFace(22))
                    TimelineView(.periodic(from:.now,by:1)) {tick in
                        VStack(spacing:12) {ForEach(running,id:\.id) {row($0,tick.date)}}
                    }
                }
                Text("Bắt đầu").font(titleFace(22))
                LazyVGrid(columns:columns,spacing:12) {
                    ForEach(TimerPreset.all) {p in
                        Button {start(p.id)} label:{
                            VStack(alignment:.leading,spacing:10) {
                                Image(systemName:p.icon).font(.title3.weight(.semibold)).foregroundStyle(.white).frame(width:42,height:42).background(pine,in:Circle())
                                VStack(alignment:.leading,spacing:1) {
                                    Text(p.title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                                    Text(p.length).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading).tile()
                        }.buttonStyle(PressDepth()).disabled(busy).accessibilityIdentifier("lock.timer.\(p.id)")
                    }
                }
                if !problem.isEmpty {Notice(problem,warning:true)}
                Text("Bật thông báo để máy báo chuông khi hết giờ. iOS giữ một lượt đếm tối đa 8 giờ.").font(.footnote).foregroundStyle(.secondary)
            }.padding(16)
        }.paper().navigationTitle("Hẹn giờ").navigationBarTitleDisplayMode(.inline)
            .task {
                await LockTimer.sweep()
                reload()
                for await _ in Activity<LockTimerAttributes>.activityUpdates {reload()}
            }
    }
    private func start(_ id:Int) {
        Feel.tick()
        busy=true
        Task {
            _=try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound])
            do {try await LockTimer.start(id);problem=""} catch {problem=error.localizedDescription}
            reload()
            busy=false
        }
    }
    private func row(_ live:Activity<LockTimerAttributes>,_ now:Date)->some View {
        let clock=live.content.state.clock,plan=live.attributes.plan,over=clock.over(now)
        return HStack(spacing:12) {
            Image(systemName:over ? "bell.badge.fill":plan.icon).font(.title3.weight(.semibold)).foregroundStyle(jadeText).frame(width:34)
            VStack(alignment:.leading,spacing:2) {
                Text(plan.title).font(.headline)
                TimerDigits(clock:clock,over:over,align:.leading).font(.subheadline).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity,alignment:.leading)
            if !over {
                Button {act {await LockTimer.change(live.id) {if $0.paused {$0.resume(Date())} else {$0.pause(Date())}}}} label:{
                    Label(clock.paused ? "Tiếp tục":"Tạm dừng",systemImage:clock.paused ? "play.fill":"pause.fill")
                }.buttonStyle(RoundAction())
            }
            Button {act {await LockTimer.stop(live.id)}} label:{Label("Dừng",systemImage:"stop.fill")}.buttonStyle(RoundAction(tone:.red))
        }.tile()
    }
    private func act(_ work:@escaping ()async->Void) {
        Task {await work();reload()}
    }
}

/// Glasses of water and habits, the same counts as on the lock screen.
struct LockHabits:View {
    @Environment(\.scenePhase) private var phase
    @State private var counts=LockStore.counts
    @State private var goal=LockStore.goal
    @State private var fresh=""
    private var day:Day {.today}
    private var cups:Int {counts.cups[day.id] ?? 0}
    private func edit(_ change:(inout LockCounts)->Void) {
        Feel.tick()
        LockStore.edit(change)
        counts=LockStore.counts
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("Tea","Uống nước và thói quen","Đếm tại đây hoặc chạm widget trên màn hình khóa.")
                VStack(alignment:.leading,spacing:14) {
                    HStack(alignment:.firstTextBaseline) {
                        Text("Nước hôm nay").font(titleFace(20))
                        Spacer()
                        Text("\(cups)/\(goal) ly").font(.title3.bold().monospacedDigit()).foregroundStyle(jadeText).accessibilityIdentifier("lock.cups")
                    }
                    ProgressView(value:min(1,Double(cups)/Double(goal))).tint(jadeText)
                    HStack(spacing:10) {
                        Button {edit{$0.drink(1,on:day.id)}} label:{Label("Thêm một ly",systemImage:"drop.fill")}.buttonStyle(SolidAction()).accessibilityIdentifier("lock.drink")
                        Button {edit{$0.drink(-1,on:day.id)}} label:{Label("Bớt một ly",systemImage:"minus")}.buttonStyle(RoundAction()).disabled(cups==0)
                    }
                    Stepper("Mục tiêu \(goal) ly mỗi ngày",value:$goal,in:4...16).onChange(of:goal) {_,n in LockStore.setGoal(n)}
                    HStack(spacing:0) {
                        ForEach(0..<7,id:\.self) {i in
                            let d=Day(day.id-6+i),n=counts.cups[d.id] ?? 0
                            VStack(spacing:5) {
                                ZStack(alignment:.bottom) {
                                    Capsule().fill(jadeText.opacity(0.13))
                                    Capsule().fill(jadeText).frame(height:58*min(1,CGFloat(n)/CGFloat(goal)))
                                }.frame(width:14,height:58)
                                Text(d.week==6 ? "CN":"T\(d.week+2)").font(.caption2.weight(d.id==day.id ? .bold:.regular)).foregroundStyle(.secondary)
                            }.frame(maxWidth:.infinity).accessibilityElement(children:.ignore).accessibilityLabel("\(weekdays[d.week]), \(n) ly")
                        }
                    }
                }.tile(16)
                VStack(alignment:.leading,spacing:12) {
                    Text("Thói quen").font(titleFace(20))
                    ForEach(counts.habits.keys.sorted(),id:\.self) {name in
                        let done=counts.done(name,on:day.id)
                        Button {edit{$0.tick(name,on:day.id)}} label:{
                            HStack(spacing:12) {
                                Image(systemName:done ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(jadeText)
                                Text(name).font(.headline).foregroundStyle(.primary)
                                Spacer(minLength:0)
                                Text("\(counts.streak(name,on:day.id)) ngày liền").font(.subheadline).foregroundStyle(.secondary)
                            }.frame(minHeight:44).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(done ? .isSelected:[])
                    }
                    HStack(spacing:10) {
                        TextField("Ví dụ: Đi bộ",text:$fresh).textFieldStyle(.roundedBorder).submitLabel(.done).onSubmit(add)
                        Button("Đánh dấu",action:add).buttonStyle(SoftAction()).disabled(fresh.trimmingCharacters(in:.whitespaces).isEmpty)
                    }
                    Text("Trên widget, chọn Thói quen và ghi đúng tên này ở ô Chữ hiển thị.").font(.footnote).foregroundStyle(.secondary)
                }.tile(16)
            }.padding(16)
        }.paper().navigationTitle("Nước và thói quen").navigationBarTitleDisplayMode(.inline)
            .onChange(of:phase) {_,p in if p == .active {counts=LockStore.counts;goal=LockStore.goal}}
    }
    private func add() {
        let name=LockCounts.key(fresh)
        guard !fresh.trimmingCharacters(in:.whitespaces).isEmpty else{return}
        if !counts.done(name,on:day.id) {edit{$0.tick(name,on:day.id)}}
        fresh=""
    }
}
/// The wallpaper studio with the user's own calendar, for the layouts that need it.
struct LockWall:View {
    @EnvironmentObject private var b:Book
    var body:some View {LockStudio(selected:.today,events:b.events)}
}

#if targetEnvironment(simulator)
/// Sample pages for the screenshots, opened by PREVIEW_TAB.
struct LockProof:View {
    static let pages=170..<178
    let page:Int
    private static var events:[Reminder] {
        let t=Day.today.id
        return [Reminder(start:t+9,title:"Giỗ ông nội",mode:6,category:0),Reminder(start:t+17,title:"Sinh nhật mẹ",mode:4,category:1),Reminder(start:t+40,title:"Kỷ niệm ngày cưới",mode:4,category:2)]
    }
    private static func photo()->UIImage {UIImage(named:"HoiAn") ?? UIImage()}
    private var morning:Date {Day.today.date.addingTimeInterval(34860)}
    var body:some View {
        switch page {
        case 170:LockWidgets(now:morning)
        case 171:faces
        case 172:timers
        case 173:walls
        case 174:LockHabits()
        case 175:LockTimers()
        case 176:NavigationStack{LockStudio(selected:.today)}
        default:LiveProof()
        }
    }
    private var faces:some View {
        VStack(spacing:9) {
            ForEach(LockFace.allCases) {k in
                HStack(spacing:22) {
                    LockPro(face:k,now:morning,family:.accessoryRectangular,facts:.sample(.today,k)).frame(width:172,height:58)
                    LockPro(face:k,now:morning,family:.accessoryCircular,facts:.sample(.today,k)).frame(width:58,height:58)
                }
            }
        }.foregroundStyle(.white).frame(maxWidth:.infinity,maxHeight:.infinity).background(pine)
    }
    private var timers:some View {
        let now=Date()
        var held=TimerClock(begin:now.addingTimeInterval(-900),end:now.addingTimeInterval(1800))
        held.pause(now)
        let list:[(Int,TimerClock,Bool)]=[(0,TimerClock(begin:now.addingTimeInterval(-300),end:now.addingTimeInterval(1200)),false),(2,held,false),
                                          (7,TimerClock(begin:now.addingTimeInterval(-7200),end:now.addingTimeInterval(21600)),false),(3,TimerClock(begin:now.addingTimeInterval(-240),end:now),true)]
        return VStack(spacing:14) {
            ForEach(list.indices,id:\.self) {i in
                LockTimerCard(plan:TimerPreset.all[list[i].0],clock:list[i].1,id:"x",over:list[i].2)
                    .background(LiveCountdown.base,in:RoundedRectangle(cornerRadius:23,style:.continuous))
            }
        }.padding(14).frame(maxHeight:.infinity).background(Color.gray.opacity(0.4))
    }
    private var walls:some View {
        let base=CGSize(width:430,height:932),k=0.43
        let specs=[PosterSpec(art:10,mode:12,height:0.36),PosterSpec(art:4,mode:13),PosterSpec(art:5,mode:14,agenda:Self.events,hideTitles:false),PosterSpec(art:0,mode:11,photo:Self.photo())]
        return LazyVGrid(columns:[GridItem(.fixed(186)),GridItem(.fixed(186))],spacing:6) {
            ForEach(specs.indices,id:\.self) {i in
                Poster(x:.today,spec:specs[i],size:base).scaleEffect(k).frame(width:base.width*k,height:base.height*k).clipShape(RoundedRectangle(cornerRadius:16))
            }
        }
    }
}
#endif
