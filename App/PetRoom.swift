import ActivityKit
import SwiftUI

struct PetRoom:View {
    @Environment(\.scenePhase) private var phase
    @State private var pet=PetHome.read(PetHome.selected)
    @State private var draft=""
    @State private var message=""
    @State private var busy=false
    @State private var until:Date?
    @State private var allowed=false
    @State private var showHelp=false
    @State private var outdoors=false
    @Environment(\.openURL) private var openURL
    @AppStorage("pet.walkMinutes") private var minutes=60
    private var embedded:Bool {
        guard let path=Bundle.main.builtInPlugInsURL else{return false}
        return FileManager.default.fileExists(atPath:path.appendingPathComponent("LichViet.appex").path)
    }
    private func refresh() {
        allowed=ActivityAuthorizationInfo().areActivitiesEnabled
        pet=PetHome.read(PetHome.selected)
        until=Activity<PetWalk>.activities.first(where:{$0.attributes.end>Date() && $0.activityState != .dismissed && $0.activityState != .ended})?.attributes.end
    }
    private func save(_ p:ViePet,select:Bool=false){
        guard !busy else{return}
        busy=true
        message=""
        pet=p
        if select {draft=p.name}
        Task {
            await PetHome.save(p,select:select)
            refresh()
            if select {draft=pet.name}
            busy=false
        }
    }
    private func tend(_ i:Int){
        var p=PetHome.read(pet.kind)
        guard p.care(i,Date()) else{return}
        save(p)
    }
    private func stroke() {
        guard !busy else{return}
        var p=PetHome.read(pet.kind)
        if p.stroke(Date()) {save(p)}
    }
    private func session(_ start:Bool){
        guard !busy else{return}
        busy=true
        message=""
        Task {
            defer{refresh();busy=false}
            for live in Activity<PetWalk>.activities {
                if !start || live.attributes.end<=Date() {
                    await live.end(nil,dismissalPolicy:.immediate)
                } else {return}
            }
            guard start else{return}
            guard embedded else{message="Cần cài bản ViePNPlus.ipa có tiện ích.";return}
            guard ActivityAuthorizationInfo().areActivitiesEnabled else{
                message="Hãy cho phép Hoạt động trực tiếp của ViePN Plus trong Cài đặt."
                return
            }
            let now=Date()
            let end=now.addingTimeInterval(Double(minutes)*60)
            let p=pet.at(now)
            let attrs=PetWalk(start:now,end:end)
            do {
                _ = try Activity<PetWalk>.request(attributes:attrs,content:ActivityContent(state:PetWalk.ContentState(pet:p),staleDate:PetHome.nextRefresh(p,end:end)),pushType:nil)
            } catch {message="Không thể bắt đầu phiên. "+error.localizedDescription}
        }
    }
    private func stat(_ title:String,_ score:Int,_ tint:Color)->some View {
        VStack(alignment:.leading,spacing:5){
            Text(title).font(.caption)
            Text(String(score)).bold().monospacedDigit()
            ProgressView(value:Double(score),total:100).tint(tint)
        }.frame(maxWidth:.infinity)
    }
    private func portrait(_ p:ViePet)->some View {
        VStack(spacing:8) {
            HStack {
                Text(p.name).font(titleFace(25)).lineLimit(1).accessibilityIdentifier("pet.nickname")
                Spacer()
                Label("Cấp \(p.level)",systemImage:"heart.fill").font(.subheadline.bold()).foregroundStyle(wheat)
            }
            BuddyStage(pet:p,play:{tend(1)},greet:{stroke()}).id(p.kind)
            if let end=p.nap {
                HStack {Text("Thức dậy sau");Text(end,style:.timer).monospacedDigit()}.font(.caption)
            }
            HStack(spacing:5) {
                ForEach(0..<10,id:\.self){ i in
                    Capsule().fill(i<p.points%10 ? wheat:Color.white.opacity(0.22)).frame(height:5)
                }
                Text("\(p.points%10)/10").font(.caption.bold()).foregroundStyle(wheat)
            }.accessibilityElement(children:.ignore).accessibilityLabel("Còn \(10-p.points%10) tim để lên cấp")
            HStack(spacing:18) {
                stat("Độ no",p.food,.orange)
                stat("Niềm vui",p.joy,.pink)
                stat("Năng lượng",p.energy,.mint)
            }
        }.foregroundStyle(.white).padding(16).background {
            let phase=AtelierData.phase(vn.component(.hour,from:Date()))
            Image(["TrangAn","Rice","HoiAn","Harbor"][phase]).resizable().scaledToFill().overlay(pine.opacity(phase==3 ? 0.60:0.38))
                .overlay(LinearGradient(stops:[.init(color:.clear,location:0.42),.init(color:pine.opacity(0.94),location:0.76)],startPoint:.top,endPoint:.bottom))
                .allowsHitTesting(false).accessibilityHidden(true)
        }.clipShape(RoundedRectangle(cornerRadius:24,style:.continuous)).jadeCard(24)
    }
    private func actions(_ p:ViePet,_ now:Date)->some View {
        HStack {
            ForEach(0..<3,id:\.self){i in
                Button {tend(i)}label:{
                    VStack(spacing:5){
                        Image(systemName:ViePet.icons[i]).font(.title3)
                        Text(ViePet.verbs[i]).font(.footnote.bold())
                        if let last=p.last[i],last.addingTimeInterval(1800)>now {
                            Text(last.addingTimeInterval(1800),style:.timer).monospacedDigit().font(.caption2)
                        }
                    }.frame(maxWidth:.infinity,minHeight:65).foregroundStyle(jadeText).slab(in:RoundedRectangle(cornerRadius:17,style:.continuous),depth:5)
                }.accessibilityIdentifier("pet.action.\(i)").disabled(!p.allowed(i,now) || busy)
            }
        }.buttonStyle(PressDepth())
    }
    private var choices:some View {
        HStack {
            ForEach(0..<3,id:\.self){i in
                Button {
                    let next=PetHome.read(i)
                    PetHome.persist(next,select:true)
                    save(next,select:true)
                } label:{
                    HStack(spacing:3){
                        PetPortrait(pet:pet.kind==i ? pet:ViePet(kind:i),side:30)
                        Text(ViePet.species[i]).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    }.frame(maxWidth:.infinity,minHeight:44)
                        .foregroundStyle(pet.kind==i ? Color.white:Color.primary).keyFace(pet.kind==i,radius:22).contentShape(Rectangle())
                }.accessibilityIdentifier("pet.kind.\(i)").disabled(busy)
            }
        }.buttonStyle(PressDepth())
    }
    private func walk(_ now:Date)->some View {
        VStack(alignment:.leading,spacing:12){
            Label("Đồng hành cùng "+pet.name,systemImage:"pawprint.fill").font(titleFace(20))
            HStack {
                Label("Màn hình khóa",systemImage:"lock.fill")
                Spacer()
                Text(!embedded ? "Bản Core":(allowed ? "Sẵn sàng":"Chưa cấp quyền"))
                    .font(.caption.bold()).foregroundStyle(embedded && allowed ? jadeText:Porcelain.red)
                    .padding(.horizontal,9).padding(.vertical,5).background((embedded && allowed ? jadeText:Porcelain.red).opacity(0.12),in:Capsule())
            }.font(.subheadline)
            PetStrip(pet:pet.at(now),now:now,end:until ?? now.addingTimeInterval(Double(minutes)*60))
                .background(PetStrip.background,in:RoundedRectangle(cornerRadius:24))
                .allowsHitTesting(false).accessibilityHidden(true)
            Text("Ngoài màn hình khóa và trên Dynamic Island, bé đổi dáng theo đồng hồ khi iOS cho phép. Mở phòng chơi để xem bé chạy nhảy liên tục.").font(.caption).foregroundStyle(Porcelain.quiet)
            if let until=until,until>now {
                HStack {
                    Label("Đang đồng hành",systemImage:"waveform")
                    Spacer()
                    Text(timerInterval:now...until,countsDown:true).monospacedDigit().multilineTextAlignment(.trailing)
                }.font(.subheadline.bold())
                Button("Kết thúc phiên",role:.destructive){session(false)}.buttonStyle(SoftAction(tone:.red,wide:true))
            } else if !embedded {
                Text("Cài bản ViePNPlus.ipa đầy đủ để có Dynamic Island và widget. Bạn vẫn chăm được bé trong app.").font(.footnote)
            } else if !allowed {
                Button("Mở Cài đặt để bật Hoạt động trực tiếp"){
                    if let url=URL(string:UIApplication.openSettingsURLString){openURL(url)}
                }
            } else {
                HStack {
                    Text("Thời lượng")
                    Spacer()
                    Picker("Thời lượng",selection:$minutes){
                        ForEach([15,30,60,120,240,480],id:\.self){i in
                            Text(i<60 ? "\(i) phút":"\(i/60) giờ").tag(i)
                        }
                    }.labelsHidden().pickerStyle(.menu)
                }
                Button {session(true)}label:{
                    Label("Bắt đầu đồng hành",systemImage:"play.fill")
                }.buttonStyle(SolidAction()).accessibilityIdentifier("pet.start")
            }
            if !message.isEmpty {Text(message).font(.footnote).foregroundStyle(Porcelain.red)}
            Divider()
            DisclosureGroup {PawWallpaperPanel(kind:pet.kind).id(pet.kind).padding(.vertical,8)} label:{Text("Live Photo của "+pet.name).font(.subheadline.weight(.semibold))}
            DisclosureGroup("Cách đưa bé ra màn hình khóa",isExpanded:$showHelp){
                VStack(alignment:.leading,spacing:10){
                    Text("1. Chọn thời lượng rồi bấm Bắt đầu đồng hành. Khóa iPhone để gặp bé.")
                    Text("2. Chạm vào thẻ hoặc Dynamic Island để mở app và chăm bé.")
                    Text("3. Để hiện ngoài phiên, nhấn giữ màn hình khóa → Tùy chỉnh → Thêm tiện ích → Thú cưng ViePN.")
                    if PetHome.shared==nil {
                        Text("Widget chưa đồng bộ. Khi ký lại, giữ tiện ích LichViet và cấp cùng App Group cho cả app và tiện ích.").fontWeight(.semibold).foregroundStyle(Porcelain.red)
                    }
                }.font(.footnote).padding(.top,8)
            }.font(.subheadline.weight(.semibold))
        }.disabled(busy).tile()
    }
    var body:some View {
        ScrollView {
            VStack(spacing:13) {
                choices.zIndex(2)
                TimelineView(.periodic(from:.now,by:15)){tick in
                let p=pet.at(max(tick.date,pet.touched))
                VStack(spacing:13) {
                    portrait(p)
                    OutdoorsDoor{outdoors=true}
                    actions(p,max(tick.date,pet.touched))
                    AuraPanel(pet:p)
                    AtelierWardrobe()
                    EvolutionPanel(pet:p)
                    HStack {
                        TextField("Tên thú cưng",text:$draft).textFieldStyle(WellField())
                            .onChange(of:draft){_,v in if v.count>14 {draft=String(v.prefix(14))}}
                        Button("Đổi tên"){
                            var copy=pet
                            copy.nickname=draft.trimmingCharacters(in:.whitespacesAndNewlines)
                            draft=copy.name
                            save(copy)
                        }.buttonStyle(SoftAction()).disabled(busy || draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || draft==pet.name)
                    }
                    walk(tick.date)
                    Text("\(p.points%10)/10 tim để lên cấp tiếp theo. Mỗi lần chăm được 1 tim. Có thể vuốt ve và ném bóng nhiều lần. Mỗi hoạt động nhận thưởng cách nhau 30 phút. Bé ngủ 30 phút để hồi đầy năng lượng. Chơi cần 10 điểm no và 15 năng lượng.")
                        .font(.footnote).foregroundStyle(Porcelain.quiet)
                }
                }
            }.pageEdge()
        }.paper().pageTitle("Thú cưng").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented:$outdoors){PetOutdoors()}
        .onAppear {
            refresh()
            draft=pet.name
            if PetHome.store.data(forKey:"pet.v1.\(pet.kind)")==nil {PetHome.persist(pet)}
        }
        .onChange(of:phase){_,value in if value == .active {refresh()}}
        .onReceive(NotificationCenter.default.publisher(for:UserDefaults.didChangeNotification)){_ in
            guard !busy else{return}
            let p=PetHome.read(PetHome.selected)
            if p != pet {pet=p}
        }
        .onReceive(Timer.publish(every:15,on:.main,in:.common).autoconnect()){_ in
            if phase == .active && !busy && until != nil {refresh()}
        }
        .task(id:until) {
            guard let target=until else{return}
            do {try await Task.sleep(for:.seconds(max(0,target.timeIntervalSinceNow)))} catch{return}
            if !Task.isCancelled && until==target {session(false)}
        }
    }
}

#if targetEnvironment(simulator)
struct PetProof:View {
    let now=Date()
    var body:some View {
        VStack(spacing:12){
            ForEach(0..<3,id:\.self){i in
                PetStrip(pet:ViePet(kind:i),now:now,end:now.addingTimeInterval(3600))
                    .background(PetStrip.background,in:RoundedRectangle(cornerRadius:24))
                HStack(spacing:15) {
                    PawSeconds(pet:ViePet(kind:i),side:23,now:now,end:now.addingTimeInterval(3600))
                    Text(timerInterval:now...now.addingTimeInterval(3600),countsDown:true).font(.caption.monospacedDigit()).foregroundStyle(.mint).frame(width:55)
                }.padding(6).background(.black,in:Capsule())
                HStack(spacing:2) {
                    ForEach(0..<6,id:\.self){j in
                        Image("Pal3D\(i)_\(j)").resizable().scaledToFit()
                    }
                }
            }
        }.padding().task {
            for i in 0..<3 {
                precondition(UIFont(name:"ViePaw"+String(i),size:62) != nil)
                guard await PawWallpaper.read(i) != nil else{return}
            }
            let directory=URL.documentsDirectory
            for n in 0...2 {
                try? await Task.sleep(for:.seconds(2))
                try? Data([1]).write(to:directory.appendingPathComponent("PawReady"+String(n)))
                for _ in 0..<120 {
                    if FileManager.default.fileExists(atPath:directory.appendingPathComponent("PawNext"+String(n)).path){break}
                    try? await Task.sleep(for:.milliseconds(250))
                }
            }
        }
    }
}
#endif
