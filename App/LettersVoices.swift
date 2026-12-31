import SwiftUI
import PhotosUI
import AVFoundation
import UserNotifications

struct SealedNote:Codable,Identifiable {
    var id=UUID()
    var who:String
    var body:String
    var release:Date
    var movie=false
    var attachment:String?
    static var folder:URL {URL.applicationSupportDirectory.appendingPathComponent("Letters",isDirectory:true)}
    var file:URL {Self.folder.appendingPathComponent(id.uuidString+".json")}
    /// Letters whose day has come. The others stay sealed and are never read by the memory book.
    static func opened(_ now:Date=Date())->[SealedNote] {
        let files=(try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? []
        return files.filter{$0.pathExtension=="json"}.compactMap{try? JSONDecoder().decode(SealedNote.self,from:Data(contentsOf:$0))}.filter{$0.release<=now}
    }
    var media:URL? {
        guard let ext=attachment,["jpg","mov","mp4","m4v"].contains(ext) else{return nil}
        return Self.folder.appendingPathComponent(id.uuidString+"."+ext)
    }
}
struct FuturePost:View {
    @State private var name=""
    @State private var letter=""
    @State private var date=Day(Day.today.id+365).date
    @State private var items=[SealedNote]()
    @State private var picture:PhotosPickerItem?
    @State private var status=""
    @State private var working=false
    @State private var opened:SealedNote?
    @State private var remove:SealedNote?
    private func refresh(){
        do {
            try FileManager.default.createDirectory(at:SealedNote.folder,withIntermediateDirectories:true)
            let urls=try FileManager.default.contentsOfDirectory(at:SealedNote.folder,includingPropertiesForKeys:nil)
            items=urls.filter{$0.pathExtension=="json"}.compactMap{url in
                guard let data=try? Data(contentsOf:url) else{return nil}
                return try? JSONDecoder().decode(SealedNote.self,from:data)
            }.sorted{$0.release<$1.release}
        } catch{status=error.localizedDescription}
    }
    private func seal() async {
        working=true;defer{working=false}
        var entry=SealedNote(who:name.isEmpty ? "Chính mình":name,body:letter,release:date)
        let fs=FileManager.default
        do {
            if let pic=picture {
                entry.movie=pic.supportedContentTypes.contains{$0.conforms(to:.movie)}
                if entry.movie {
                    guard let clip=try await pic.loadTransferable(type:PickedClip.self) else{throw CocoaError(.fileReadCorruptFile)}
                    defer{try? fs.removeItem(at:clip.url)}
                    entry.attachment=clip.url.pathExtension
                    guard let target=entry.media else{throw CocoaError(.fileReadUnsupportedScheme)}
                    try fs.copyItem(at:clip.url,to:target)
                    try fs.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:target.path)
                } else {
                    entry.attachment="jpg"
                    guard let data=try await pic.loadTransferable(type:Data.self),let image=UIImage(data:data),
                          let jpg=image.preparingThumbnail(of:CGSize(width:2048,height:2048))?.jpegData(compressionQuality:0.87),
                          let target=entry.media else{throw CocoaError(.fileReadCorruptFile)}
                    try jpg.write(to:target,options:[.atomic,.completeFileProtection])
                }
            }
            try JSONEncoder().encode(entry).write(to:entry.file,options:[.atomic,.completeFileProtection])
        } catch {
            if let url=entry.media {try? fs.removeItem(at:url)}
            status=error.localizedDescription;return
        }
        letter="";name="";picture=nil;refresh()
        status="Thư đã niêm phong trên thiết bị này."
        let center=UNUserNotificationCenter.current()
        do {
            guard try await center.requestAuthorization(options:[.sound,.alert]) else {status+=" Chưa bật thông báo.";return}
            let note=UNMutableNotificationContent()
            note.title="Thư tương lai";note.body="Đã đến ngày mở một bức thư.";note.sound = .default
            var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:entry.release)
            parts.timeZone=zone
            try await center.add(UNNotificationRequest(identifier:"letter-"+entry.id.uuidString,content:note,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
        }catch{status+=" Chưa đặt được thông báo."}
    }
    /// After a restore the letters are back but iOS has no alert for them.
    static func remindAll() async {
        let center=UNUserNotificationCenter.current()
        let files=(try? FileManager.default.contentsOfDirectory(at:SealedNote.folder,includingPropertiesForKeys:nil)) ?? []
        let coming=files.filter{$0.pathExtension=="json"}.compactMap{try? JSONDecoder().decode(SealedNote.self,from:Data(contentsOf:$0))}.filter{$0.release>Date()}.sorted{$0.release<$1.release}
        guard !coming.isEmpty,(try? await center.requestAuthorization(options:[.sound,.alert]))==true else{return}
        let known=Set(await center.pendingNotificationRequests().map(\.identifier))
        for entry in coming.prefix(20) where !known.contains("letter-"+entry.id.uuidString) {
            let note=UNMutableNotificationContent()
            note.title="Thư tương lai";note.body="Đã đến ngày mở một bức thư.";note.sound = .default
            var parts=vn.dateComponents([.year,.month,.day,.hour,.minute],from:entry.release)
            parts.timeZone=zone
            try? await center.add(UNNotificationRequest(identifier:"letter-"+entry.id.uuidString,content:note,trigger:UNCalendarNotificationTrigger(dateMatching:parts,repeats:false)))
        }
    }
    private func wait(_ item:SealedNote,_ now:Date)->String {
        if item.release<=now {return "Đã đến ngày · Chạm để mở"}
        let days=Day(item.release).id-Day(now).id
        return days>0 ? "Còn \(days) ngày":"Mở hôm nay lúc "+item.release.formatted(date:.omitted,time:.shortened)
    }
    private func envelope(_ item:SealedNote,_ now:Date)->some View {
        let due=item.release<=now
        return HStack(spacing:12) {
            Button {
                if item.release<=Date(){opened=item}
            } label:{
                HStack(spacing:13) {
                    ZStack(alignment:.bottomTrailing) {
                        PrintMark("WorldLetter",58).saturation(due ? 1:0.55)
                        Image(systemName:due ? "envelope.open.fill":"lock.fill").font(.caption2.bold()).foregroundStyle(.white)
                            .frame(width:23,height:23).background(due ? vermilion:pine,in:Circle())
                    }
                    VStack(alignment:.leading,spacing:3) {
                        Text("Gửi "+item.who).font(.headline).foregroundStyle(.primary)
                        Text(wait(item,now)).font(.subheadline.weight(.medium)).foregroundStyle(due ? Porcelain.red:jadeText)
                        Text(Day(item.release).label+(item.media==nil ? "":item.movie ? " · Có video":" · Có ảnh")).font(.caption).foregroundStyle(Porcelain.quiet)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).disabled(!due)
            Button("Xóa thư",systemImage:"trash"){remove=item}.buttonStyle(RoundAction(tone:.red))
        }.padding(.vertical,5)
    }
    var body:some View {
        SlabForm {
            ToolHero("WorldLetter","Gửi đến tương lai","Viết hôm nay, niêm phong, đến ngày hẹn mới mở được.").bareRow()
            Section {
                if items.isEmpty {
                    EmptyHint(art:"Pouch",title:"Hòm thư đang trống",note:"Viết cho con lúc tròn 18 tuổi, cho người thương, hay cho chính bạn năm sau.")
                } else {
                    TimelineView(.periodic(from:.now,by:15)){tick in
                        VStack(spacing:4) {
                            ForEach(items){item in
                                envelope(item,tick.date)
                                if item.id != items.last?.id {Divider().padding(.leading,71)}
                            }
                        }
                    }
                }
            } header:{PartTitle("Hòm thư")}
            Section {
                TextField("Người nhận hoặc để trống cho mình",text:$name)
                TextField("Lời nhắn",text:$letter,axis:.vertical).lineLimit(5...12).font(.system(.body,design:.serif)).lineSpacing(5)
                PhotosPicker(selection:$picture,matching:.any(of:[.images,.videos])){
                    Label(picture==nil ? "Đính kèm ảnh hoặc video":"Đã đính kèm · Đổi tệp",systemImage:picture==nil ? "paperclip":"checkmark.circle.fill")
                }
                if picture != nil {Button("Bỏ tệp đính kèm",role:.destructive){picture=nil}}
                DatePicker("Ngày mở",selection:$date)
                Button {Task{await seal()}} label:{
                    if working {ProgressView().tint(.white)} else {Label("Niêm phong",systemImage:"seal.fill")}
                }.buttonStyle(SolidAction()).disabled(date<=Date() || letter.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty).cardRow()
                if !status.isEmpty {Notice(status).cardRow()}
            } header:{PartTitle("Viết thư mới")} footer:{Text("Thư nằm trên máy này và mở theo đồng hồ thiết bị. Đến hẹn, bạn mở và tự chia sẻ cho người nhận.")}
                .disabled(working)
        }.paper().navigationTitle("Thư tương lai").onAppear{refresh()}
            .confirmationDialog("Xóa thư và tệp kèm?",isPresented:Binding(get:{remove != nil},set:{if !$0 {remove=nil}}),presenting:remove){item in
                Button("Xóa",role:.destructive){
                    do {
                        try FileManager.default.removeItem(at:item.file)
                        if let url=item.media {try? FileManager.default.removeItem(at:url)}
                        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["letter-"+item.id.uuidString])
                        refresh()
                    }catch{status=error.localizedDescription}
                }
            }
            .sheet(item:$opened){item in
                NavigationStack {
                    ScrollView {
                        VStack(alignment:.leading,spacing:18){
                            HStack {
                                Text("Gửi "+item.who).font(titleFace(27))
                                Spacer(minLength:0)
                                PrintMark("WorldLetter",64)
                            }
                            Text(item.body).font(.system(.title3,design:.serif)).lineSpacing(8).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                            if let url=item.media {
                                Group {
                                    if item.movie {AlbumPlayer(url:url).frame(height:360)}
                                    else if let img=UIImage(contentsOfFile:url.path){Image(uiImage:img).resizable().scaledToFit()}
                                }.clipShape(RoundedRectangle(cornerRadius:18))
                                ShareLink(item:url){Label("Chia sẻ tệp đính kèm",systemImage:"paperclip")}.buttonStyle(SoftAction(wide:true))
                            }
                            Text("Mở ngày "+Day(item.release).label).font(.caption).foregroundStyle(Porcelain.quiet)
                            ShareLink(item:item.body){Label("Chia sẻ lời nhắn",systemImage:"square.and.arrow.up")}.buttonStyle(SolidAction())
                        }.padding(22)
                    }.paper().toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){opened=nil}}}
                }
            }
    }
}

@MainActor private final class FamilyRecorder:ObservableObject {
    private var recorder:AVAudioRecorder?
    private var player:AVAudioPlayer?
    @Published var active=false
    @Published var error=""
    /// Seconds on the clock, the last loudness samples and the clip that is being played.
    @Published var clock=0.0
    @Published var length=0.0
    @Published var levels=[Double](repeating:0,count:36)
    @Published var playing:URL?
    private var pulse:Task<Void,Never>?
    private func watch() {
        pulse?.cancel()
        pulse=Task {[weak self] in
            while !Task.isCancelled {
                self?.sample()
                try? await Task.sleep(for:.milliseconds(90))
            }
        }
    }
    private func sample() {
        if let r=recorder {
            r.updateMeters()
            clock=r.currentTime
            levels.removeFirst()
            levels.append(min(1,max(0,Double(r.averagePower(forChannel:0)+50)/45)))
        } else if let p=player {
            if p.isPlaying {clock=p.currentTime} else {stop()}
        }
    }
    func record(_ url:URL) async {
        guard await AVAudioApplication.requestRecordPermission() else{error="Hãy cấp quyền micro để ghi lời kể.";return}
        do {
            stop()
            StoryPlayer.shared.pause()
            let session=AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,mode:.default,options:.defaultToSpeaker)
            try session.setActive(true)
            let r=try AVAudioRecorder(url:url,settings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:44100,AVNumberOfChannelsKey:1,AVEncoderAudioQualityKey:AVAudioQuality.high.rawValue])
            r.isMeteringEnabled=true
            guard r.record() else{throw CocoaError(.fileWriteUnknown)}
            recorder=r;active=true;error=""
            levels=[Double](repeating:0,count:levels.count)
            watch()
        }catch{self.error=error.localizedDescription;stop()}
    }
    func play(_ url:URL){
        stop()
        StoryPlayer.shared.pause()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            let p=try AVAudioPlayer(contentsOf:url)
            guard p.play() else{throw CocoaError(.fileReadUnknown)}
            player=p;length=p.duration;playing=url
            watch()
        }catch{self.error=error.localizedDescription}
    }
    func stop(){
        pulse?.cancel();pulse=nil
        playing=nil;clock=0;length=0
        recorder?.stop();recorder=nil
        player?.stop();player=nil
        active=false
        if !StoryPlayer.shared.playing {try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)}
    }
}

struct FamilyVoices:View {
    var member:UUID?
    @StateObject private var store=KinStore()
    @StateObject private var audio=FamilyRecorder()
    @Environment(\.scenePhase) private var phase
    @State private var selected:UUID?
    @State private var clips=[URL]()
    @State private var pending:URL?
    @State private var working=false
    @State private var biography=""
    /// Names given in the audio book.
    @State private var titles=[String:String]()
    @State private var status=""
    private var folder:URL {URL.applicationSupportDirectory.appendingPathComponent("Voices",isDirectory:true)}
    private func refresh(){
        guard let id=selected else{return}
        audio.stop()
        biography=store.graph.byID[id]?.notes ?? ""
        titles=Dictionary(((try? StoryShelf.read())?.takes ?? []).map{($0.file,$0.shown)},uniquingKeysWith:{a,_ in a})
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
            clips=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasPrefix(id.uuidString+"-") && $0.pathExtension=="m4a"}.sorted{$0.lastPathComponent>$1.lastPathComponent}
        }catch{status=error.localizedDescription}
    }
    private func time(_ n:Double)->String {let v=max(0,Int(n));return String(format:"%d:%02d",v/60,v%60)}
    private func stamp(_ file:URL)->Date {
        let t=file.deletingPathExtension().lastPathComponent.split(separator:"-").last
        return Date(timeIntervalSince1970:Double(String(t ?? "0")) ?? 0)
    }
    @ViewBuilder private func portrait(_ p:Kin)->some View {
        if let bytes=p.portrait,let image=UIImage(data:bytes) {Image(uiImage:image).resizable().scaledToFill()}
        else {ZStack {Color.white.opacity(0.14);Image(systemName:"person.fill").font(.system(size:44)).foregroundStyle(wheat)}}
    }
    private func studio(_ p:Kin)->some View {
        VStack(spacing:6) {
            MicButton(active:audio.active,label:audio.active ? "Dừng và lưu bản ghi":"Ghi lời kể") {
                if audio.active {audio.stop();refresh()}
                else {
                    working=true
                    let url=folder.appendingPathComponent(p.id.uuidString+"-"+String(Int(Date().timeIntervalSince1970))+".m4a")
                    Task {await audio.record(url);working=false}
                }
            }.disabled(working)
            if audio.active {
                HStack(spacing:3) {
                    ForEach(audio.levels.indices,id:\.self){i in
                        Capsule().fill(vermilion.opacity(0.45+0.55*audio.levels[i])).frame(width:4,height:5+37*audio.levels[i])
                    }
                }.frame(height:44).accessibilityHidden(true)
                Text(time(audio.clock)).font(titleFace(30)).monospacedDigit()
                Text("Đang ghi · Chạm để dừng và lưu").font(.subheadline).foregroundStyle(Porcelain.quiet)
            } else {
                Text("Ghi lời kể").font(titleFace(20))
                Text("Hỏi ông bà một câu rồi bấm micro.").font(.subheadline).foregroundStyle(Porcelain.quiet)
            }
        }.frame(maxWidth:.infinity).padding(.bottom,10)
    }
    private func tape(_ file:URL)->some View {
        let on=audio.playing==file
        return HStack(spacing:10) {
            Button(on ? "Dừng nghe":"Nghe bản ghi",systemImage:on ? "stop.fill":"play.fill"){
                if on {audio.stop()} else {audio.play(file)}
            }.buttonStyle(RoundAction(tone:on ? vermilion:nil))
            VStack(alignment:.leading,spacing:5) {
                if let name=titles[file.lastPathComponent] {Text(name).font(.subheadline.weight(.semibold)).lineLimit(2)}
                Text(stamp(file).formatted(date:.abbreviated,time:.shortened)).font(titles[file.lastPathComponent]==nil ? .subheadline.weight(.semibold):.caption)
                if on {
                    ProgressView(value:min(audio.clock,max(0.1,audio.length)),total:max(0.1,audio.length)).tint(vermilion)
                    Text(time(audio.clock)+" / "+time(audio.length)).font(.caption).monospacedDigit().foregroundStyle(Porcelain.quiet)
                }
            }
            Spacer(minLength:0)
            ShareLink(item:file){Label("Chia sẻ",systemImage:"square.and.arrow.up")}.buttonStyle(RoundAction())
            Button("Xóa bản ghi",systemImage:"trash"){pending=file}.buttonStyle(RoundAction(tone:.red))
        }.disabled(audio.active)
    }
    var body:some View {
        SlabForm {
            if store.graph.people.isEmpty {
                ToolHero("Folk0","Giữ lại giọng nói gia đình","Ghi chuyện kể của ông bà, cha mẹ theo từng người.").bareRow()
                Section {
                    EmptyHint(art:"MemoryTree",title:"Chưa có người thân",note:"Thêm một người vào Gia phả rồi quay lại để ghi chuyện của họ.")
                    NavigationLink("Thêm người thân vào Gia phả"){Lineage()}
                }
            } else {
                if var p=selected.flatMap({store.graph.byID[$0]}) {
                    ToolHero("Folk0",p.name,clips.isEmpty ? "Chưa có bản ghi nào.":"\(clips.count) bản ghi trên máy này."){
                        portrait(p).frame(width:104,height:104).clipShape(Circle()).overlay(Circle().stroke(wheat.opacity(0.8),lineWidth:2)).frame(maxWidth:.infinity)
                    }.bareRow()
                    Section {
                        Picker("Người kể",selection:$selected){
                            ForEach(store.graph.people){p in Text(p.name).tag(Optional(p.id))}
                        }.disabled(audio.active || working)
                        studio(p)
                        if !audio.error.isEmpty {Notice(audio.error,warning:true).cardRow()}
                    }
                    Section {
                        if clips.isEmpty {Text("Bản ghi đầu tiên sẽ nằm ở đây.").foregroundStyle(Porcelain.quiet)}
                        ForEach(clips,id:\.self){file in tape(file)}
                    } header:{PartTitle("Bản ghi trên thiết bị")}
                    Section {
                        TextField("Quê quán, nghề nghiệp, những chuyện hay kể…",text:$biography,axis:.vertical).lineLimit(4...14).font(.system(.body,design:.serif)).lineSpacing(4)
                        Button("Lưu tiểu sử"){
                            p.notes=biography
                            Task {
                                do {
                                    try await store.save(store.graph.people.map{$0.id==p.id ? p:$0},show:p.id)
                                    status="Đã lưu vào Gia phả."
                                }catch{status=error.localizedDescription}
                            }
                        }.buttonStyle(SolidAction()).cardRow()
                        if !status.isEmpty {Notice(status).cardRow()}
                    } header:{PartTitle("Tiểu sử và những câu chuyện")}
                } else {
                    Picker("Người kể",selection:$selected){
                        ForEach(store.graph.people){p in Text(p.name).tag(Optional(p.id))}
                    }
                }
            }
        }.paper().navigationTitle("Gia phả biết kể chuyện")
            .task{await store.load();selected=member ?? store.active?.id;refresh()}
            .onChange(of:selected){_,_ in refresh()}
            .onChange(of:phase){_,p in if p == .background {audio.stop();refresh()}}
            .onDisappear{audio.stop()}
            .confirmationDialog("Xóa bản ghi âm?",isPresented:Binding(get:{pending != nil},set:{if !$0 {pending=nil}}),presenting:pending){url in
                Button("Xóa",role:.destructive){
                    audio.stop()
                    do {
                        try FileManager.default.removeItem(at:url)
                        refresh()
                        // The question may be asked again.
                        Task {
                            await StoryStore.shared.load()
                            StoryPlayer.shared.forget(url.lastPathComponent)
                            StoryStore.shared.change{b in b.takes.removeAll{$0.file==url.lastPathComponent}}
                        }
                    } catch{status=error.localizedDescription}
                }
            }
    }
}
