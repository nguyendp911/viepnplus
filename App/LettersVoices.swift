import SwiftUI
import PhotosUI
import AVFoundation
import UserNotifications

private struct SealedNote:Codable,Identifiable {
    var id=UUID()
    var who:String
    var body:String
    var release:Date
    var movie=false
    var attachment:String?
    static var folder:URL {URL.applicationSupportDirectory.appendingPathComponent("Letters",isDirectory:true)}
    var file:URL {Self.folder.appendingPathComponent(id.uuidString+".json")}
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
    var body:some View {
        Form {
            Section("Gửi đến tương lai"){
                TextField("Người nhận hoặc để trống cho mình",text:$name)
                TextField("Lời nhắn",text:$letter,axis:.vertical).lineLimit(3...12)
                PhotosPicker(selection:$picture,matching:.any(of:[.images,.videos])){
                    Label(picture==nil ? "Đính kèm ảnh hoặc video":"Đổi tệp đính kèm",systemImage:"paperclip")
                }
                if picture != nil {Button("Bỏ tệp đính kèm"){picture=nil}}
                DatePicker("Thời điểm mở",selection:$date)
                Text("Ứng dụng giữ thư trên máy theo đồng hồ thiết bị. Đến hẹn, bạn mở và tự chia sẻ thư cho người nhận.").font(.caption)
                Button("Niêm phong"){Task{await seal()}}.disabled(date<=Date() || letter.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                if working {ProgressView()}
                if !status.isEmpty {Text(status)}
            }.disabled(working)
            Section("Hòm thư"){
                TimelineView(.periodic(from:.now,by:15)){tick in
                    VStack {
                        ForEach(items){item in
                            HStack {
                                Button {
                                    if item.release<=Date(){opened=item}
                                }label:{
                                    Label(item.who+" · "+item.release.formatted(date:.numeric,time:.shortened),systemImage:item.release<=tick.date ? "envelope.open":"lock.fill")
                                }.disabled(item.release>tick.date)
                                Spacer()
                                Button {remove=item}label:{Image(systemName:"trash")}
                            }.buttonStyle(.borderless).padding(.vertical,6)
                        }
                    }
                }
            }
        }.navigationTitle("Thư tương lai").onAppear{refresh()}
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
                ScrollView {
                    VStack(spacing:18){
                        Text("Gửi "+item.who).font(titleFace(25));Text(item.body)
                        ShareLink(item:item.body)
                        if let url=item.media {
                            if item.movie {AlbumPlayer(url:url).frame(height:360)}
                            else if let img=UIImage(contentsOfFile:url.path){Image(uiImage:img).resizable().scaledToFit()}
                            ShareLink(item:url)
                        }
                        Button("Đóng"){opened=nil}
                    }.padding()
                }
            }
    }
}

@MainActor private final class FamilyRecorder:ObservableObject {
    private var recorder:AVAudioRecorder?
    private var player:AVAudioPlayer?
    @Published var active=false
    @Published var error=""
    func record(_ url:URL) async {
        guard await AVAudioApplication.requestRecordPermission() else{error="Hãy cấp quyền micro để ghi lời kể.";return}
        do {
            stop()
            let session=AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,mode:.default,options:.defaultToSpeaker)
            try session.setActive(true)
            let r=try AVAudioRecorder(url:url,settings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:44100,AVNumberOfChannelsKey:1,AVEncoderAudioQualityKey:AVAudioQuality.high.rawValue])
            guard r.record() else{throw CocoaError(.fileWriteUnknown)}
            recorder=r;active=true
        }catch{self.error=error.localizedDescription;stop()}
    }
    func play(_ url:URL){
        stop()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            player=try AVAudioPlayer(contentsOf:url)
            player?.play()
        }catch{self.error=error.localizedDescription}
    }
    func stop(){
        recorder?.stop();recorder=nil
        player?.stop();player=nil
        active=false
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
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
    @State private var status=""
    private var folder:URL {URL.applicationSupportDirectory.appendingPathComponent("Voices",isDirectory:true)}
    private func refresh(){
        guard let id=selected else{return}
        audio.stop()
        biography=store.graph.byID[id]?.notes ?? ""
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
            clips=try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil).filter{$0.lastPathComponent.hasPrefix(id.uuidString+"-") && $0.pathExtension=="m4a"}.sorted{$0.lastPathComponent>$1.lastPathComponent}
        }catch{status=error.localizedDescription}
    }
    var body:some View {
        Form {
            if store.graph.people.isEmpty {NavigationLink("Thêm người thân vào Gia phả"){Lineage()}}
            else {
                Picker("Thành viên",selection:$selected){
                    ForEach(store.graph.people){p in Text(p.name).tag(Optional(p.id))}
                }.disabled(audio.active || working)
                if var p=selected.flatMap({store.graph.byID[$0]}) {
                    if let bytes=p.portrait,let image=UIImage(data:bytes) {
                        Image(uiImage:image).resizable().scaledToFit().frame(maxHeight:160)
                    }
                    TextField("Tiểu sử và những câu chuyện",text:$biography,axis:.vertical).lineLimit(4...14)
                    Button("Lưu tiểu sử"){
                        p.notes=biography
                        Task {
                            do {
                                try await store.save(store.graph.people.map{$0.id==p.id ? p:$0},show:p.id)
                                status="Đã lưu vào Gia phả."
                            }catch{status=error.localizedDescription}
                        }
                    }
                    Button(audio.active ? "Dừng và lưu bản ghi":"Ghi lời kể"){
                        if audio.active {audio.stop();refresh()}
                        else {
                            working=true
                            let url=folder.appendingPathComponent(p.id.uuidString+"-"+String(Int(Date().timeIntervalSince1970))+".m4a")
                            Task {await audio.record(url);working=false}
                        }
                    }.disabled(working)
                    if !audio.error.isEmpty {Text(audio.error)}
                    if !status.isEmpty {Text(status)}
                    Section("Bản ghi trên thiết bị") {
                        ForEach(clips,id:\.self){file in
                            HStack {
                                Button {audio.play(file)} label:{
                                    let t=file.deletingPathExtension().lastPathComponent.split(separator:"-").last
                                    Label(Date(timeIntervalSince1970:Double(String(t ?? "0")) ?? 0).formatted(date:.numeric,time:.shortened),systemImage:"play.circle")
                                }
                                Spacer()
                                ShareLink(item:file){Image(systemName:"square.and.arrow.up")}
                                Button {pending=file} label:{Image(systemName:"trash")}
                            }.buttonStyle(.borderless).disabled(audio.active)
                        }
                        Button("Dừng nghe"){audio.stop()}.disabled(audio.active)
                    }
                }
            }
        }.navigationTitle("Gia phả biết kể chuyện")
            .task{await store.load();selected=member ?? store.active?.id;refresh()}
            .onChange(of:selected){_,_ in refresh()}
            .onChange(of:phase){_,p in if p == .background {audio.stop();refresh()}}
            .onDisappear{audio.stop()}
            .confirmationDialog("Xóa bản ghi âm?",isPresented:Binding(get:{pending != nil},set:{if !$0 {pending=nil}}),presenting:pending){url in
                Button("Xóa",role:.destructive){audio.stop();do{try FileManager.default.removeItem(at:url);refresh()}catch{status=error.localizedDescription}}
            }
    }
}
