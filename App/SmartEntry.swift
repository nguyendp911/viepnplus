import SwiftUI
import Vision
import Speech
import PhotosUI
import MapKit
import AVFoundation

@MainActor final class ListenVN:ObservableObject {
    @Published var result=""
    @Published var notice=""
    @Published var recording=false
    @Published var preparing=false
    private let engine=AVAudioEngine()
    private var audio:SFSpeechAudioBufferRecognitionRequest?
    private var worker:SFSpeechRecognitionTask?
    private var generation=UUID()
    func stop(cancel:Bool=true) {
        if recording {engine.stop();engine.inputNode.removeTap(onBus:0)}
        recording=false;preparing=false
        audio?.endAudio();audio=nil
        if cancel {generation=UUID();worker?.cancel();worker=nil}
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
    }
    func begin() async {
        guard !preparing && !recording else{return}
        stop()
        let id=UUID();generation=id
        preparing=true;notice=""
        defer{preparing=false}
        let permission=await withCheckedContinuation{c in SFSpeechRecognizer.requestAuthorization{c.resume(returning:$0)}}
        guard permission == .authorized,await AVAudioApplication.requestRecordPermission() else {notice="Cần quyền micro và nhận dạng giọng nói. Bạn vẫn có thể gõ lệnh.";return}
        guard generation==id,let service=SFSpeechRecognizer(locale:Locale(identifier:"vi-VN")),service.isAvailable else {notice="Chưa có dịch vụ nhận dạng tiếng Việt.";return}
        do {
            let session=AVAudioSession.sharedInstance()
            try session.setCategory(.record,mode:.measurement);try session.setActive(true)
            let request=SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults=true
            if service.supportsOnDeviceRecognition {request.requiresOnDeviceRecognition=true}
            audio=request
            let node=engine.inputNode,format=engine.inputNode.outputFormat(forBus:0)
            guard format.channelCount>0 && format.sampleRate>0 else{throw CocoaError(.fileReadUnknown)}
            node.installTap(onBus:0,bufferSize:1024,format:format){buffer,_ in request.append(buffer)}
            recording=true
            engine.prepare();try engine.start()
            worker=service.recognitionTask(with:request){[weak self] response,error in
                let value=response?.bestTranscription.formattedString
                let ended=response?.isFinal==true || error != nil
                Task {@MainActor in
                    guard let self=self,self.generation==id else{return}
                    if let value=value {self.result=value}
                    if ended {
                        if error != nil && self.recording {self.notice="Đã dừng nhận dạng. Kiểm tra lại nội dung."}
                        self.stop()
                    }
                }
            }
        } catch {stop();notice=error.localizedDescription}
    }
}
struct SmartEntry:View {
    let scan:Bool
    @EnvironmentObject var book:Book
    @StateObject private var voice=ListenVN()
    @State private var selected:PhotosPickerItem?
    @State private var busy=false
    @State private var mode=0
    @State private var edit:Reminder?
    private func read(_ data:Data) async throws ->String {
        try await Task.detached(priority:.userInitiated){
            let r=VNRecognizeTextRequest()
            r.recognitionLevel = .accurate
            r.usesLanguageCorrection=true
            let available=try r.supportedRecognitionLanguages()
            let languages=["vi-VN","en-US","ko-KR"].filter{available.contains($0)}
            if !languages.isEmpty {r.recognitionLanguages=languages}
            try VNImageRequestHandler(data:data,options:[:]).perform([r])
            return (r.results ?? []).compactMap{$0.topCandidates(1).first?.string}.joined(separator:"\n")
        }.value
    }
    private var matches:[Reminder] {
        let q=voice.result.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
        return book.events.filter{e in q.isEmpty || e.title.localizedCaseInsensitiveContains(q) || q.localizedCaseInsensitiveContains(e.title)}
    }
    var body:some View {
        Form {
            if scan {
                Section("Thiệp, vé, hóa đơn hoặc thời khóa biểu") {
                    PhotosPicker(selection:$selected,matching:.images){Label("Chọn ảnh để quét",systemImage:"doc.viewfinder")}.disabled(busy)
                    if busy {ProgressView("Đang đọc ảnh")}
                }
            } else {
                Picker("Lệnh",selection:$mode){Text("Tạo lịch").tag(0);Text("Tìm và sửa").tag(1)}.pickerStyle(.segmented)
                Section {
                    Button {
                        if voice.recording {voice.stop(cancel:false)} else {Task{await voice.begin()}}
                    } label:{Label(voice.recording ? "Dừng nghe":"Đọc bằng tiếng Việt",systemImage:voice.recording ? "stop.circle.fill":"mic.fill")}
                        .disabled(voice.preparing)
                    Text("Dùng nhận dạng trên máy khi được hỗ trợ. Nếu không, giọng nói có thể được Apple xử lý.").font(.caption)
                }
            }
            if !voice.notice.isEmpty {Text(voice.notice).foregroundStyle(.orange)}
            TextField(mode==0 ? "Họp ngày mai lúc 9 giờ":"Tên cuộc hẹn",text:$voice.result,axis:.vertical).lineLimit(2...8)
            if mode==0 && !voice.result.isEmpty {
                let row=scan ? LifePlanner.scan(voice.result,base:.today) : VietDraft.parse(voice.result,now:Date())
                if let e=row {
                    Section("Kiểm tra trước khi lưu"){
                        Text(e.title).bold()
                        Text(Day(e.start).label+" · "+planTime(e.clock))
                        if scan {Text("Đọc ngày và giờ đầu tiên. Nếu thiếu, dùng ngày hôm nay và 8 giờ làm mặc định.").font(.footnote)}
                        Button("Chỉnh sửa và lưu"){edit=e}
                    }
                }else{Text("Thử nói “Họp ngày mai lúc 9 giờ”.")}
            }
            if mode==1 {
                Section("Chọn lịch để sửa"){
                    if matches.isEmpty {Text("Không tìm thấy lịch phù hợp.")}
                    ForEach(matches){e in
                        Button(e.title+" · "+Day(e.start).label){edit=e}
                    }
                }
            }
        }.navigationTitle(scan ? "Quét ảnh tạo lịch":"Trợ lý giọng nói")
            .sheet(item:$edit){Editor(item:$0)}
            .onChange(of:selected){_,item in
                guard let item=item else{return}
                Task {
                    busy=true;voice.notice="";voice.result=""
                    defer{busy=false}
                    do {
                        guard let data=try await item.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadUnknown)}
                        voice.result=try await read(data)
                        if voice.result.isEmpty {voice.notice="Không tìm được chữ trong ảnh này."}
                    }catch {voice.notice=error.localizedDescription}
                }
            }.onDisappear{voice.stop()}
    }
}

struct Departure:View {
    @EnvironmentObject var book:Book
    @State private var from=""
    @State private var to=""
    @State private var start:MKMapItem?
    @State private var end:MKMapItem?
    @State private var matches=[MKMapItem]()
    @State private var origin=true
    @State private var travel=0
    @State private var buffer=10
    @State private var mode=0
    @State private var edit:Reminder?
    @State private var event:UUID?
    @State private var status=""
    @State private var busy=false
    private func search(_ first:Bool) async {
        busy=true;defer{busy=false}
        origin=first;matches=[];travel=0;status=""
        let req=MKLocalSearch.Request()
        req.naturalLanguageQuery=first ? from:to
        do {
            let response=try await MKLocalSearch(request:req).start()
            matches=Array(response.mapItems.prefix(6))
            if matches.isEmpty {status="Không tìm thấy địa điểm."}
        }catch{status=error.localizedDescription}
    }
    private func estimate() async {
        guard let start=start,let end=end else{return}
        busy=true;travel=0;status="";defer{busy=false}
        let req=MKDirections.Request()
        req.source=start;req.destination=end;req.transportType=mode==0 ? .automobile:.walking
        do {
            let reply=try await MKDirections(request:req).calculateETA()
            travel=Int(ceil(reply.expectedTravelTime/60))
            if travel>1380 {status="Hành trình quá dài. Hãy tạo lời nhắc riêng."}
        }catch{status="Chưa lấy được tuyến từ Bản đồ Apple. Có thể nhập số phút thủ công."}
    }
    var body:some View {
        Form {
            Section("Chọn lịch cần đi"){
                Picker("Cuộc hẹn",selection:$event){
                    Text("Chọn cuộc hẹn").tag(UUID?.none)
                    ForEach(book.events.filter{$0.nextOpen(.today) != nil}){r in
                        Text(r.title+" · "+planTime(r.clock)).tag(Optional(r.id))
                    }
                }
            }
            Section("Tìm bằng Bản đồ Apple"){
                TextField("Điểm đi",text:$from).onChange(of:from){_,_ in start=nil;travel=0}
                Button("Tìm điểm đi"){Task{await search(true)}}.disabled(from.isEmpty || busy)
                if let start=start {Text(start.placemark.title ?? "").font(.footnote)}
                TextField("Điểm đến",text:$to).onChange(of:to){_,_ in end=nil;travel=0}
                Button("Tìm điểm đến"){Task{await search(false)}}.disabled(to.isEmpty || busy)
                if let end=end {Text(end.placemark.title ?? "").font(.footnote)}
                ForEach(matches.indices,id:\.self){i in
                    Button(matches[i].placemark.title ?? "Chọn"){if origin {start=matches[i]}else{end=matches[i]};matches=[]}
                }
                Picker("Di chuyển",selection:$mode){Text("Ô tô").tag(0);Text("Đi bộ").tag(1)}.pickerStyle(.segmented).onChange(of:mode){_,_ in travel=0}
                Button("Ước tính thời gian"){Task{await estimate()}}.disabled(busy || start==nil || end==nil)
                if busy {ProgressView()}
                if !status.isEmpty {Text(status)}
            }
            Section("Giờ khởi hành cố định") {
                Stepper("Đi đường · \(travel) phút",value:$travel,in:0...1380,step:5)
                Stepper("Dự phòng · \(buffer) phút",value:$buffer,in:0...60,step:5)
                if var e=book.events.first(where:{$0.id==event}),let n=e.nextOpen(.today),travel>0 && travel<=1380 {
                    let t=Day(n).date.addingTimeInterval(Double(e.clock-travel-buffer)*60)
                    Text("Xuất phát "+Day(t).label+" · "+planTime((e.clock-travel-buffer+1440)%1440)).bold()
                    if t<=Date(){Text("Giờ khởi hành này đã qua.").foregroundStyle(.orange)}
                    Button("Xem lại lời nhắc"){
                        e.leaveBefore=travel+buffer
                        edit=e
                    }
                }
                Text("Dùng thời gian ước tính lúc tra cứu. Lời nhắc giữ nguyên khi tình hình giao thông thay đổi.").font(.caption)
            }
        }.navigationTitle("Giờ xuất phát").sheet(item:$edit){Editor(item:$0)}
    }
}
