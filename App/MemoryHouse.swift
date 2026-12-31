import AVFoundation
import SceneKit
import SwiftUI
import UserNotifications

/// The clock of the house. It follows the real time, or a moment that somebody wants to look at.
struct HomeClock:Equatable {
    var shown:Date?
    private var since=Date()
    init(_ shown:Date?=nil) {self.shown=shown}
    func now(_ real:Date=Date())->Date {shown.map{$0.addingTimeInterval(real.timeIntervalSince(since))} ?? real}
}

/// A minute before midnight to a quarter past: the music of the new year, with a drum under every star.
@MainActor final class HomeSound:ObservableObject {
    /// The person whose voice is heard now.
    @Published private(set) var speaking:UUID?
    private var player:AVAudioPlayer?,music:AVAudioPlayer?
    private var composing:Task<Void,Never>?
    private var watch:Task<Void,Never>?
    /// By itself the house respects the silent switch. When somebody asks for the voice it is always heard.
    func speak(_ person:UUID,_ url:URL,asked:Bool) {
        hush()
        let session=AVAudioSession.sharedInstance()
        try? session.setCategory(asked ? .playback:.soloAmbient)
        try? session.setActive(true)
        guard let p=try? AVAudioPlayer(contentsOf:url),p.play() else{return}
        player=p;speaking=person
        watch=Task {[weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for:.milliseconds(300))
                guard let self=self,!Task.isCancelled else{return}
                if self.player?.isPlaying != true {self.hush();return}
            }
        }
    }
    func hush() {
        watch?.cancel();watch=nil
        guard player != nil else{return}
        player?.stop();player=nil;speaking=nil
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
    }
    private static let length=60.0
    /// Called every second: composes a minute ahead, starts at midnight and stops when the last star is out.
    func celebrate(_ after:Double) {
        guard Feel.sound,after > -75,after<HomeMoment.showLength else{end();return}
        if composing==nil {
            composing=Task {[weak self] in
                let url=await Task.detached(priority:.userInitiated){()->URL? in
                    let fm=FileManager.default,url=fm.temporaryDirectory.appendingPathComponent("Giao-thua-1.m4a")
                    if fm.fileExists(atPath:url.path) {return url}
                    let draft=fm.temporaryDirectory.appendingPathComponent("Nhac-"+UUID().uuidString+".m4a")
                    let booms=HomeFire.bursts(1.5,58).map{(time:$0.time,size:$0.reach/380)}
                    do {
                        try FilmMixer.write(FilmMusic.festive(seconds:60,bursts:booms),to:draft)
                        try? fm.moveItem(at:draft,to:url)
                        return url
                    } catch{try? fm.removeItem(at:draft);return nil}
                }.value
                guard let url=url,!Task.isCancelled else{return}
                let p=try? AVAudioPlayer(contentsOf:url)
                p?.numberOfLoops = -1
                p?.prepareToPlay()
                self?.music=p
            }
        }
        if after>=0,let p=music,!p.isPlaying {
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            try? AVAudioSession.sharedInstance().setActive(true)
            p.currentTime=after.truncatingRemainder(dividingBy:max(1,p.duration))
            p.play()
        }
    }
    func end() {
        composing?.cancel();composing=nil
        music?.stop();music=nil
    }
    func close() {hush();end()}
}

/// One call five minutes before the new year, so that the whole family is in the yard at midnight.
enum HomeCall {
    static let key="house.eve"
    private static let id="house-eve"
    static func set(_ on:Bool) async->Bool {
        let center=UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers:[id])
        guard on else{return true}
        guard (try? await center.requestAuthorization(options:[.sound,.alert]))==true else{return false}
        let time=Day.today.tetDay.date.addingTimeInterval(-300)
        guard time>Date() else{return true}
        let text=UNMutableNotificationContent()
        text.title="Còn 5 phút nữa là giao thừa"
        text.body="Mở Ngôi nhà ký ức để cả nhà cùng đếm ngược và xem pháo hoa."
        text.sound = .default
        text.userInfo=["url":"viepn://house"]
        var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:time)
        parts.timeZone=zone
        do {
            try await center.add(UNNotificationRequest(identifier:id,content:text,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
            return true
        } catch{return false}
    }
}

/// Reads the album, the family tree, the letters and the weather for the house.
@MainActor final class HomeShelf:ObservableObject {
    @Published private(set) var things=HomeThings()
    @Published private(set) var people=[Kin]()
    @Published private(set) var sky:SkyCache?
    @Published private(set) var loaded=false
    static let read="house.letters"
    private static func faces(_ list:[Kin])->[HomeThings.Face] {
        list.map{HomeThings.Face(id:$0.id,name:$0.name.isEmpty ? "Người thân":$0.name,image:$0.portrait.flatMap(UIImage.init(data:)))}
    }
    func load(_ day:Day,files:AlbumFiles=AlbumFiles(),sample:[Kin]?=nil) async {
        if let sample=sample {people=sample} else {people=(try? KinStorage.load())?.people ?? []}
        var t=HomeThings()
        // Those with a portrait hang first, the others follow in the order of the tree.
        t.faces=Self.faces(Array((people.filter{$0.portrait != nil}+people.filter{$0.portrait==nil}).prefix(12)))
        let rite=HomeRite(people,day),due=rite.today+rite.tomorrow
        let gone=people.filter{p in p.memorial.map{$0<day.id} ?? false}
        t.remembered=Self.faces(due.isEmpty ? Array(gone.prefix(3)):Array(due.compactMap{id in people.first{$0.id==id}}.prefix(3)))
        t.letters=waiting()
        if let list=try? await files.list().0 {
            // Loved pictures first, then the newest ones.
            let order=list.filter(\.favorite).sorted{$0.stamp>$1.stamp}+list.filter{!$0.favorite}.sorted{$0.stamp>$1.stamp}
            for photo in order.prefix(6) {
                if let data=try? await files.display(photo,large:false,pixels:512),let image=UIImage(data:data) {t.photos.append(HomePrint.plain(image))}
            }
        }
        guard !Task.isCancelled else{return}
        things=t
        loaded=true
    }
    private func waiting()->Int {
        let seen=Set(UserDefaults.standard.stringArray(forKey:Self.read) ?? [])
        return SealedNote.opened().filter{!seen.contains($0.id.uuidString)}.count
    }
    /// The flag of the letter box goes down once somebody has gone to look.
    func collected() {
        UserDefaults.standard.set(SealedNote.opened().map(\.id.uuidString),forKey:Self.read)
        things.letters=0
    }
    func weather() async {
        let d=UserDefaults.standard,city=d.integer(forKey:"city")
        let place=(d.data(forKey:"weather.place")).flatMap{try? JSONDecoder().decode(WeatherPlace.self,from:$0)} ?? WeatherPlace.all[city==1 ? 2:city==2 ? 1:0]
        sky=SkyCache.load(place)
        if let old=sky,Date().timeIntervalSince(old.time)<900 {return}
        guard let url=WeekSky.address(place),let (bytes,_)=try? await URLSession.shared.data(for:URLRequest(url:url,timeoutInterval:12)),
              let week=try? JSONDecoder().decode(WeekSky.self,from:bytes),!Task.isCancelled else{return}
        let fresh=SkyCache(place:place,time:Date(),sky:week)
        sky=fresh
        d.set(try? JSONEncoder().encode(fresh),forKey:SkyCache.key)
    }
    private static func minutes(_ list:[String?]?)->Int? {
        guard let text=list?.first.flatMap({$0}) else{return nil}
        let parts=text.suffix(5).split(separator:":").compactMap{Int($0)}
        return parts.count==2 ? parts[0]*60+parts[1]:nil
    }
    var dawn:Int {Self.minutes(sky?.sky.daily.sunrise) ?? 360}
    var dusk:Int {Self.minutes(sky?.sky.daily.sunset) ?? 1080}
}

private struct HomeScreen:UIViewRepresentable {
    let stage:HomeStage
    let active:Bool,still:Bool
    func makeUIView(context:Context)->SCNView {stage.view}
    func updateUIView(_ v:SCNView,context:Context) {stage.run(active,still:still)}
}

/// The memory house. It lives by the family's own calendar.
struct MemoryHouse:View {
    /// While the house is open it leads the family through midnight itself.
    @MainActor static var onScreen=false
    /// Samples for the pictures of the automatic check.
    struct Sample {
        var moment:Date?
        var weather:Int?
        var place=HomePlace.yard
        var people:[Kin]?
        var files:AlbumFiles?
        var letters=0
        var altar:String?
    }
    var sample:Sample?
    @StateObject private var stage:HomeStage
    @StateObject private var shelf=HomeShelf()
    @StateObject private var sound=HomeSound()
    @ObservedObject private var box=CapsuleStore.shared
    @State private var led=false
    @State private var clock:HomeClock
    @State private var now:Date
    @State private var open:HomePlace?
    @State private var visible=true
    @State private var incense=false
    @State private var visited=false
    @State private var note=""
    @State private var picking=false
    @AppStorage(AltarPicture.key) private var altar=""
    @AppStorage(HomeCall.key) private var call=false
    @AppStorage("motion") private var motion=true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    init(sample:Sample?=nil) {
        self.sample=sample
        let c=HomeClock(sample?.moment)
        _clock=State(initialValue:c)
        _now=State(initialValue:c.now())
        let near=HomeMoment(c.now()).newYear
        _stage=StateObject(wrappedValue:HomeStage(awake:sample != nil || (near > -3600 && near<3600)))
    }
    private var still:Bool {reduced || !motion}
    private var active:Bool {visible && phase == .active && open==nil}
    private var moment:HomeMoment {HomeMoment(now,dawn:shelf.dawn,dusk:shelf.dusk)}
    private var weather:HomeWeather {
        if let code=sample?.weather {return HomeWeather(code)}
        // A moment of another day has no forecast, so its sky stays friendly.
        return clock.shown==nil ? HomeWeather(shelf.sky?.sky.current.weather_code):HomeWeather(1)
    }
    private var rite:HomeRite {HomeRite(shelf.people,moment.day)}
    private var letters:Int {max(shelf.things.letters,sample?.letters ?? 0)}
    private var names:[UUID:String] {Dictionary(shelf.people.map{($0.id,$0.name)},uniquingKeysWith:{a,_ in a})}
    private var places:[HomePlace] {HomePlace.allCases.filter{$0 == .yard || HomeDoors.has($0)}}

    private func tell() {
        stage.live(moment,weather,rite:rite.lit || incense,letters:letters)
    }
    private func fill() {
        var things=shelf.things
        things.icon=AltarPicture.image(sample?.altar ?? altar)
        stage.fill(things)
    }
    private func show(_ date:Date?) {
        clock=HomeClock(date)
        now=clock.now()
        sound.end()
        stage.go(.yard)
        tell()
    }
    private func eve() {
        let year=moment.day.tetDay
        show(year.date.addingTimeInterval(-12))
        Feel.tick()
    }
    /// The same evening of the lunar year for another hour of today.
    private func hour(_ h:Double) {show(moment.day.date.addingTimeInterval(h*3600))}
    private func voice(_ asked:Bool) {
        guard let person=shelf.things.remembered.first(where:{HomeDoors.voice($0.id) != nil}),let url=HomeDoors.voice(person.id) else{return}
        sound.speak(person.id,url,asked:asked)
    }
    private func enter(_ place:HomePlace) {
        if place == .letters {shelf.collected()}
        open=place
    }

    // MARK: Words over the picture
    private var line:String {
        let m=moment
        if m.newYear<0 && m.newYear > -3600 {
            let left=Int((-m.newYear).rounded(.up))
            return String(format:"Còn %02d:%02d nữa là giao thừa",left/60,left%60)
        }
        return HomeWords.line(m,rite:rite,names:names,letters:letters,weather:weather,degrees:clock.shown==nil ? shelf.sky.map{Int($0.sky.current.temperature_2m.rounded())}:nil)
    }
    private var heading:some View {
        VStack(spacing:4) {
            Text("Ngôi nhà ký ức").font(titleFace(27)).accessibilityAddTraits(.isHeader).accessibilityIdentifier("house.title")
            Text(line).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(.white.opacity(0.95)).multilineTextAlignment(.center).accessibilityIdentifier("house.line")
            if clock.shown != nil && sample==nil {
                Button("Về lúc này"){show(nil)}.font(.footnote.bold()).padding(.horizontal,14).frame(minHeight:36).floating(.black.opacity(0.35),in:Capsule()).padding(.top,4).accessibilityIdentifier("house.now")
            }
        }.foregroundStyle(.white).shadow(color:.black.opacity(0.55),radius:5,y:1).padding(.horizontal,24)
    }
    @ViewBuilder private var countdown:some View {
        let t=moment.newYear
        if t > -10.5 && t<0 {
            let left=max(1,Int((-t).rounded(.up)))
            Text(String(left)).font(.system(size:150,weight:.bold,design:.serif)).monospacedDigit()
                .foregroundStyle(LinearGradient(colors:[Color(red:1,green:0.95,blue:0.72),wheat],startPoint:.top,endPoint:.bottom))
                .shadow(color:.black.opacity(0.5),radius:10,y:3).id(left).transition(still ? .opacity:.scale(scale:1.5).combined(with:.opacity))
                .accessibilityLabel("Còn \(left) giây")
        } else if t>=0 && t<14 {
            VStack(spacing:2) {
                Text("Chúc mừng năm mới").font(titleFace(38)).multilineTextAlignment(.center)
                Text(lunarYearName(moment.day.ly)+" "+String(moment.day.ly)).font(titleFace(22)).foregroundStyle(wheat)
            }.foregroundStyle(Color(red:1,green:0.93,blue:0.66)).shadow(color:.black.opacity(0.7),radius:8,y:2).padding(.horizontal,20)
                .transition(still ? .opacity:.scale(scale:0.7).combined(with:.opacity))
        }
    }
    private struct Card {var title:String;var text:String;var action:String}
    private func card(_ place:HomePlace)->Card {
        let t=shelf.things
        switch place {
        case .altar:
            let due=(rite.today+rite.tomorrow).compactMap{names[$0]}
            if !due.isEmpty {return Card(title:(rite.today.isEmpty ? "Ngày mai giỗ ":"Hôm nay giỗ ")+due.prefix(2).joined(separator:", "),text:"Đèn và hương đã thắp. Cả nhà mình đang nhớ về người thân.",action:"Lịch cúng")}
            if t.remembered.isEmpty {return Card(title:"Bàn thờ gia tiên",text:"Thêm ngày mất vào gia phả, bàn thờ sẽ tự lên đèn đúng ngày giỗ âm lịch.",action:"Lịch cúng")}
            return Card(title:"Bàn thờ gia tiên",text:t.remembered.map(\.name).joined(separator:", "),action:"Lịch cúng")
        case .photos:return t.photos.isEmpty ? Card(title:"Khung còn trống",text:"Thêm ảnh vào album, sáu tấm bạn thích nhất sẽ treo ở đây.",action:"Mở album"):Card(title:"Ảnh trên tường",text:"Ảnh yêu thích treo trước, rồi tới ảnh mới nhất.",action:"Mở album")
        case .letters:return letters>0 ? Card(title:letters==1 ? "Bạn có một lá thư":"Bạn có \(letters) lá thư",text:"Thư gửi từ ngày trước đã đến ngày mở.",action:"Mở thư"):Card(title:"Hòm thư tương lai",text:"Viết cho ngày mai. Đến ngày, lá cờ trên hòm thư sẽ bật lên.",action:"Viết thư")
        case .tree:return shelf.people.isEmpty ? Card(title:"Cây gia phả",text:"Thêm người đầu tiên, tấm thẻ của họ sẽ treo lên cành.",action:"Mở gia phả"):Card(title:"Cây gia phả",text:"\(shelf.people.count) người trong nhà mình.",action:"Mở gia phả")
        case .stories:return Card(title:"Chuyện ông bà",text:"Giọng kể của ông bà, cha mẹ, giữ lại cho con cháu nghe.",action:"Nghe chuyện")
        case .chest:
            let year=CapsuleBox.season(now),n=box.list(year).count
            if n==0 {return Card(title:"Rương thời gian",text:"Mỗi người gửi ảnh và lời chúc, cả nhà cùng mở đúng giao thừa.",action:"Gửi lời chúc")}
            return CapsuleBox.isOpen(year,now) ? Card(title:"Rương đã mở được",text:"\(n) lời chúc của cả nhà đang chờ bên trong.",action:"Mở rương"):Card(title:"Rương thời gian",text:"\(n) lời chúc đã cất. Rương mở đúng 0 giờ đêm giao thừa.",action:"Xem rương")
        case .yard:return Card(title:"",text:"",action:"")
        }
    }
    private func panel(_ place:HomePlace)->some View {
        let c=card(place)
        return VStack(alignment:.leading,spacing:12) {
            VStack(alignment:.leading,spacing:4) {
                Text(c.title).font(titleFace(21)).fixedSize(horizontal:false,vertical:true).accessibilityIdentifier("house.card")
                Text(c.text).font(.subheadline).foregroundStyle(.white.opacity(0.88)).lineLimit(3).fixedSize(horizontal:false,vertical:true)
            }
            if place == .altar {
                HStack(spacing:8) {
                    if !(rite.lit || moment.worship || incense) {
                        Button {incense=true;tell();Feel.done()} label:{Label("Thắp hương",systemImage:"flame")}.accessibilityIdentifier("house.incense")
                    }
                    if let person=shelf.things.remembered.first(where:{HomeDoors.voice($0.id) != nil}) {
                        Button {if sound.speaking != nil {sound.hush()} else {voice(true)}} label:{
                            Label(sound.speaking != nil ? "Dừng":"Nghe giọng "+(person.name.split(separator:" ").last.map(String.init) ?? person.name),systemImage:sound.speaking != nil ? "stop.fill":"waveform")
                        }.accessibilityIdentifier("house.voice")
                    }
                }.buttonStyle(SoftAction(tone:wheat,wide:true))
            }
            HStack(spacing:8) {
                if place == .altar {
                    Button {picking=true} label:{Label("Tranh thờ",systemImage:"photo.artframe")}.buttonStyle(SoftAction(tone:wheat,wide:true)).accessibilityIdentifier("house.picture")
                }
                Button(c.action){enter(place)}.buttonStyle(SolidAction()).accessibilityIdentifier("house.open")
            }
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(.white)
            .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:24,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:24,style:.continuous).stroke(.white.opacity(0.18),lineWidth:0.8))
            .padding(.horizontal,14)
    }
    private var chips:some View {
        ScrollViewReader {scroll in
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:8) {
                    ForEach(places){p in
                        let on=stage.place==p
                        Button {Feel.tick();go(p)} label:{
                            HStack(spacing:6) {
                                Image(systemName:p.icon).font(.footnote)
                                Text(p.title).font(.subheadline.weight(.semibold))
                                if p == .letters && letters>0 {Text(String(letters)).font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal,6).padding(.vertical,2).background(vermilion,in:Capsule())}
                            }.padding(.horizontal,14).frame(minHeight:44).foregroundStyle(on ? Color(red:0.12,green:0.14,blue:0.12):.white)
                                .background {if on {Capsule().fill(wheat)} else {Capsule().fill(.black.opacity(0.42))}}
                                .overlay(Capsule().stroke(.white.opacity(on ? 0:0.22),lineWidth:0.8)).contentShape(Capsule())
                        }.buttonStyle(PressDepth()).id(p).accessibilityAddTraits(on ? .isSelected:[]).accessibilityIdentifier("house.place.\(p.rawValue)")
                    }
                }.padding(.horizontal,14)
            }.onChange(of:stage.place){_,p in withAnimation(still ? nil:.smooth(duration:0.4)){scroll.scrollTo(p,anchor:.center)}}
        }
    }
    private func go(_ p:HomePlace) {
        if p != .altar {sound.hush()}
        withAnimation(still ? nil:.smooth(duration:0.45)){stage.go(p)}
    }
    private var menu:some View {
        Menu {
            Button("Xem trước giao thừa",systemImage:"sparkles"){eve()}
            Menu("Xem giờ khác hôm nay") {
                Button("Sáng sớm"){hour(Double(shelf.dawn)/60+0.35)}
                Button("Giữa trưa"){hour(11.5)}
                Button("Hoàng hôn"){hour(Double(shelf.dusk)/60-0.05)}
                Button("Đêm"){hour(21)}
            }
            Toggle("Nhắc trước giao thừa 5 phút",isOn:$call)
        } label:{Image(systemName:"ellipsis.circle").accessibilityLabel("Tùy chọn")}.tint(.white).accessibilityIdentifier("house.menu")
    }
    var body:some View {
        ZStack {
            HomeSky(stage:stage,moment:moment,weather:weather,still:still,active:active){real in HomeMoment(clock.now(real)).newYear}
            HomeScreen(stage:stage,active:active,still:still).opacity(stage.ready ? 1:0).accessibilityLabel("Căn nhà Việt 3D. Chọn từng góc nhà ở hàng nút phía dưới.")
            HomeAir(moment:moment,weather:weather,still:still,active:active)
            LinearGradient(stops:[.init(color:.black.opacity(0.26),location:0),.init(color:.clear,location:0.22),.init(color:.clear,location:0.74),.init(color:.black.opacity(0.46),location:1)],startPoint:.top,endPoint:.bottom).allowsHitTesting(false)
        }.ignoresSafeArea()
        .overlay(alignment:.top){heading.padding(.top,2)}
        .overlay(alignment:.center){countdown.offset(y:-150).animation(still ? nil:.snappy(duration:0.35),value:Int(moment.newYear.rounded(.down))).allowsHitTesting(false)}
        .overlay {
            if stage.failed {EmptyHint(art:"AtHouse",title:"Chưa mở được căn nhà",note:"Hãy cài lại bản mới nhất đè lên bản cũ.").foregroundStyle(.white)}
            else if !stage.ready {ProgressView().tint(.white).controlSize(.large)}
        }
        .overlay(alignment:.bottom){
            VStack(spacing:12) {
                if !note.isEmpty {Text(note).font(.footnote.weight(.semibold)).foregroundStyle(.white).padding(.horizontal,14).padding(.vertical,8).background(.black.opacity(0.6),in:Capsule())}
                if stage.place != .yard {panel(stage.place).transition(still ? .opacity:.move(edge:.bottom).combined(with:.opacity))}
                chips
            }.padding(.bottom,10)
        }
        .environment(\.colorScheme,.dark).dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .navigationTitle("").navigationBarTitleDisplayMode(.inline).toolbarBackground(.hidden,for:.navigationBar).toolbarColorScheme(.dark,for:.navigationBar)
        .withoutDock()
        .toolbar {ToolbarItem(placement:.topBarTrailing){menu}}
        .navigationDestination(item:$open){HomeDoors.page($0).toolbar(.visible,for:.navigationBar)}
        .task {
            stage.opened={enter($0)}
            stage.arrived={if $0 == .altar && rite.lit {voice(false)}}
            stage.flashing={[clock=$clock] real in HomeFire.flash(HomeMoment(clock.wrappedValue.now(real)).newYear)}
            await stage.build()
            await shelf.load(moment.day,files:sample?.files ?? AlbumFiles(),sample:sample?.people)
            fill()
            tell()
            if let p=sample?.place,p != .yard {go(p)}
            if sample==nil {await shelf.weather();tell()}
            // On a memorial day the house itself leads the visitor to the altar, after the companions have said hello.
            if rite.lit && !visited && sample==nil {
                visited=true
                try? await Task.sleep(for:.seconds(4.5))
                if stage.place == .yard && !Task.isCancelled && open==nil {go(.altar)}
            }
        }
        .task(id:active) {
            guard active else{return}
            while !Task.isCancelled {
                now=clock.now()
                tell()
                sound.celebrate(moment.newYear)
                // After the first volleys the chest with the wishes of the family can be opened.
                if clock.shown==nil,!led,moment.newYear>45,moment.newYear<HomeMoment.showLength,stage.place == .yard {
                    let year=CapsuleBox.season(now)
                    if !box.list(year).isEmpty,!box.openedYears.contains(year) {led=true;go(.chest)}
                }
                // Wakes exactly on the second, so that the count and the fireworks meet at midnight.
                let part=now.timeIntervalSinceReferenceDate
                try? await Task.sleep(for:.seconds(1.002-(part-floor(part))))
            }
        }
        .onChange(of:moment.day.id){_,_ in Task {await shelf.load(moment.day,files:sample?.files ?? AlbumFiles(),sample:sample?.people);fill();tell()}}
        .onChange(of:open){_,p in
            guard p==nil else{return}
            // Something may have changed on the page that was open.
            Task {await shelf.load(moment.day,files:sample?.files ?? AlbumFiles(),sample:sample?.people);fill();tell()}
        }
        .onChange(of:call){_,on in
            Task {
                let done=await HomeCall.set(on)
                if !done {call=false}
                note=done ? (on ? "Sẽ gọi bạn lúc 23:55 đêm giao thừa":"Đã tắt nhắc giao thừa"):"Hãy cho phép thông báo trong Cài đặt iPhone"
                try? await Task.sleep(for:.seconds(3))
                note=""
            }
        }
        .onChange(of:altar){_,_ in fill()}
        // Half a sheet, so the altar changes in sight above it.
        .sheet(isPresented:$picking){NavigationStack{AltarPicker()}.presentationDetents([.medium,.large]).presentationBackgroundInteraction(.enabled(upThrough:.medium))}
        .onAppear {visible=true;Self.onScreen=true}
        .onDisappear {visible=false;Self.onScreen=false;sound.close();stage.run(false,still:true)}
    }
}

/// Which page waits behind each corner of the house.
enum HomeDoors {
    static func has(_ p:HomePlace)->Bool {true}
    @ViewBuilder @MainActor static func page(_ p:HomePlace)->some View {
        switch p {
        case .altar:OfferingCalendar()
        case .photos:AlbumTimeline()
        case .letters:FuturePost()
        case .tree:Lineage()
        case .stories:StoryHome()
        case .chest:CapsulePage()
        case .yard:EmptyView()
        }
    }
    @MainActor static func voice(_ person:UUID)->URL? {StoryShelf.keepsake(of:person)?.url}
}

/// The card that leads to the house, dressed for the hour.
struct HouseDoor:View {
    var body:some View {
        let m=HomeMoment(Date()),l=m.light
        func c(_ t:Tint)->Color {Color(red:t.x,green:t.y,blue:t.z)}
        return NavigationLink {MemoryHouse()} label:{
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:6) {
                    Text("NGÔI NHÀ KÝ ỨC").font(.caption.bold()).tracking(1.2).foregroundStyle(wheat)
                    Text("Về nhà thôi").font(titleFace(25))
                    Text(m.day.tet<=40 ? "Còn \(m.day.tet) ngày nữa là Tết":"Nhà mình, đúng ngày hôm nay").font(.subheadline).foregroundStyle(.white.opacity(0.92))
                }.shadow(color:.black.opacity(0.5),radius:3,y:1)
                Spacer(minLength:0)
                PrintMark("AtHouse",96)
            }.padding(17).foregroundStyle(.white)
                .background {
                    LinearGradient(colors:[c(l.top*0.62),c(l.mid*0.55),c(l.edge*0.55)],startPoint:.top,endPoint:.bottom).overlay(pine.opacity(0.35)).clipShape(RoundedRectangle(cornerRadius:24,style:.continuous))
                }.slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:c(l.mid*0.4),depth:6).contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier("house.door")
    }
}
