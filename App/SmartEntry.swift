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
    @State private var shown:UIImage?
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
    private var picker:some View {
        PhotosPicker(selection:$selected,matching:.images){
            VStack(spacing:11) {
                if let image=shown {
                    Image(uiImage:image).resizable().scaledToFit().frame(maxHeight:230).clipShape(RoundedRectangle(cornerRadius:14))
                        .overlay {if busy {RoundedRectangle(cornerRadius:14).fill(.black.opacity(0.42)).overlay{ProgressView("Đang đọc ảnh").tint(.white).foregroundStyle(.white)}}}
                    Label("Chọn ảnh khác",systemImage:"photo.on.rectangle").font(.subheadline.weight(.semibold))
                } else {
                    Image(systemName:"doc.viewfinder").font(.system(size:44,weight:.light))
                    Text("Chọn ảnh để quét").font(.headline)
                    Text("Thiệp cưới, vé, hóa đơn hoặc thời khóa biểu").font(.subheadline).foregroundStyle(.secondary)
                    if busy {ProgressView("Đang đọc ảnh")}
                }
            }
            .foregroundStyle(jadeText).frame(maxWidth:.infinity).padding(.vertical,24).padding(.horizontal,14)
            .background(jadeText.opacity(0.07),in:RoundedRectangle(cornerRadius:20,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:20,style:.continuous).stroke(jadeText.opacity(0.5),style:StrokeStyle(lineWidth:1.5,dash:[7,6])))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(busy)
    }
    private var microphone:some View {
        VStack(spacing:4) {
            MicButton(active:voice.recording,label:voice.recording ? "Dừng nghe":"Đọc bằng tiếng Việt") {
                if voice.recording {voice.stop(cancel:false)} else {Task{await voice.begin()}}
            }.disabled(voice.preparing)
            Text(voice.recording ? "Đang nghe…":voice.preparing ? "Đang chuẩn bị…":"Chạm rồi nói").font(titleFace(20))
            Text(mode==0 ? "“Họp ngày mai lúc 9 giờ”":"Đọc tên cuộc hẹn cần sửa").font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity).padding(.bottom,10)
    }
    var body:some View {
        Form {
            if scan {
                ToolHero("Booking","Ảnh thành lịch hẹn","Đọc ngày, giờ trên ảnh ngay trên máy này.").bareRow()
                picker.bareRow()
            } else {
                ToolHero("WorldMic","Nói để tạo lịch","Đọc một câu tiếng Việt, xem lại rồi lưu.").bareRow()
                Section {
                    Picker("Lệnh",selection:$mode){Text("Tạo lịch").tag(0);Text("Tìm và sửa").tag(1)}.pickerStyle(.segmented)
                    microphone
                } footer:{Text("Nhận dạng ngay trên máy khi máy hỗ trợ. Nếu không, giọng nói có thể được Apple xử lý.")}
            }
            if !voice.notice.isEmpty {Notice(voice.notice,warning:true).bareRow()}
            Section {
                TextField(mode==0 ? "Họp ngày mai lúc 9 giờ":"Tên cuộc hẹn",text:$voice.result,axis:.vertical).lineLimit(2...8)
            } header:{PartTitle(scan ? "Chữ đọc được":"Nội dung")}
            if mode==0 && !voice.result.isEmpty {
                let row=scan ? LifePlanner.scan(voice.result,base:.today) : VietDraft.parse(voice.result,now:Date())
                if let e=row {
                    Section {
                        DateLine(day:Day(e.start),title:e.title,detail:weekdays[Day(e.start).week]+" · "+planTime(e.clock))
                        Button("Chỉnh sửa và lưu"){edit=e}.buttonStyle(SolidAction()).bareRow()
                    } header:{PartTitle("Kiểm tra trước khi lưu")} footer:{
                        if scan {Text("Đọc ngày và giờ đầu tiên. Nếu thiếu, dùng ngày hôm nay và 8 giờ.")}
                    }
                }else{Notice("Chưa thấy ngày giờ. Thử “Họp ngày mai lúc 9 giờ”.").bareRow()}
            }
            if mode==1 {
                Section {
                    if matches.isEmpty {EmptyHint(art:"Journal",title:"Không tìm thấy lịch",note:"Thử đọc hoặc gõ một phần tên cuộc hẹn.")}
                    ForEach(matches){e in
                        Button {edit=e} label:{DateLine(day:Day(e.next(Day.today.id) ?? e.start),title:e.title,detail:planTime(e.clock)+" · "+Reminder.modes[e.mode])}.buttonStyle(.plain)
                    }
                } header:{PartTitle("Chọn lịch để sửa")}
            }
        }.paper().navigationTitle(scan ? "Quét ảnh tạo lịch":"Trợ lý giọng nói")
            .sheet(item:$edit){Editor(item:$0)}
            .onChange(of:selected){_,item in
                guard let item=item else{return}
                Task {
                    busy=true;voice.notice="";voice.result=""
                    defer{busy=false}
                    do {
                        guard let data=try await item.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadUnknown)}
                        shown=UIImage(data:data)?.preparingThumbnail(of:CGSize(width:900,height:900))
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
    private func place(_ hint:String,_ icon:String,_ tone:Color,_ text:Binding<String>,_ found:MKMapItem?,_ first:Bool)->some View {
        VStack(alignment:.leading,spacing:7) {
            HStack(spacing:10) {
                Image(systemName:icon).foregroundStyle(tone).frame(width:24)
                TextField(hint,text:text).submitLabel(.search).onSubmit{if !text.wrappedValue.isEmpty && !busy {Task{await search(first)}}}
                Button(first ? "Tìm điểm đi":"Tìm điểm đến",systemImage:"magnifyingglass"){Task{await search(first)}}
                    .buttonStyle(RoundAction()).disabled(text.wrappedValue.isEmpty || busy)
            }
            if let found=found {
                Label(found.placemark.title ?? "",systemImage:"checkmark.circle.fill").font(.footnote).foregroundStyle(jadeText).padding(.leading,34)
            }
        }
    }
    @ViewBuilder private var result:some View {
        if var e=book.events.first(where:{$0.id==event}),let n=e.nextOpen(.today),travel>0 && travel<=1380 {
            let t=Day(n).date.addingTimeInterval(Double(e.clock-travel-buffer)*60)
            ToolHero("Swallow","Đi lúc "+planTime((e.clock-travel-buffer+1440)%1440),Day(t).label+" · Đến “"+e.title+"” lúc "+planTime(e.clock)){
                HStack(spacing:9) {
                    FigureTile(value:"\(travel) phút",caption:"Đi đường",icon:mode==0 ? "car.fill":"figure.walk")
                    FigureTile(value:"\(buffer) phút",caption:"Dự phòng",icon:"hourglass")
                }
            }.bareRow()
            if t<=Date(){Notice("Giờ khởi hành này đã qua.",warning:true).bareRow().padding(.vertical,6)}
            Button("Xem lại lời nhắc"){
                e.leaveBefore=travel+buffer
                edit=e
            }.buttonStyle(SolidAction()).bareRow().padding(.top,8)
        } else {
            Text("Chọn cuộc hẹn và nhập số phút đi đường để biết giờ khởi hành.").font(.subheadline).foregroundStyle(.secondary)
        }
    }
    var body:some View {
        Form {
            ToolHero("Car","Mấy giờ phải đi?","Tính ngược từ giờ hẹn, cộng thêm phút dự phòng.").bareRow()
            Section {
                Picker("Cuộc hẹn",selection:$event){
                    Text("Chọn cuộc hẹn").tag(UUID?.none)
                    ForEach(book.events.filter{$0.nextOpen(.today) != nil}){r in
                        Text(r.title+" · "+planTime(r.clock)).tag(Optional(r.id))
                    }
                }
            } header:{StepTitle(1,"Cuộc hẹn cần đến")}
            Section {
                place("Điểm đi","circle.circle.fill",jadeText,$from,start,true).onChange(of:from){_,_ in start=nil;travel=0}
                place("Điểm đến","mappin.circle.fill",vermilion,$to,end,false).onChange(of:to){_,_ in end=nil;travel=0}
                ForEach(matches.indices,id:\.self){i in
                    Button {if origin {start=matches[i]}else{end=matches[i]};matches=[]} label:{
                        HStack(spacing:10) {
                            Image(systemName:"mappin").foregroundStyle(vermilion).frame(width:24)
                            VStack(alignment:.leading,spacing:2) {
                                Text(matches[i].name ?? "Địa điểm").font(.subheadline.weight(.semibold))
                                Text(matches[i].placemark.title ?? "").font(.caption).foregroundStyle(.secondary)
                            }.multilineTextAlignment(.leading)
                            Spacer(minLength:0)
                            Text("Chọn").font(.caption.bold()).foregroundStyle(jadeText)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Picker("Di chuyển",selection:$mode){Text("Ô tô").tag(0);Text("Đi bộ").tag(1)}.pickerStyle(.segmented).onChange(of:mode){_,_ in travel=0}
                Button("Ước tính thời gian"){Task{await estimate()}}.buttonStyle(SoftAction(wide:true)).disabled(busy || start==nil || end==nil)
                if busy {ProgressView().frame(maxWidth:.infinity)}
                if !status.isEmpty {Notice(status,warning:true).bareRow()}
                Stepper(value:$travel,in:0...1380,step:5){LabeledContent("Đi đường",value:"\(travel) phút")}
                Stepper(value:$buffer,in:0...60,step:5){LabeledContent("Dự phòng",value:"\(buffer) phút")}
            } header:{StepTitle(2,"Đường đi")} footer:{Text("Tìm bằng Bản đồ Apple, hoặc nhập số phút bằng tay.")}
            Section {result} header:{StepTitle(3,"Giờ khởi hành")} footer:{Text("Lời nhắc giữ nguyên khi tình hình giao thông thay đổi.")}
        }.paper().navigationTitle("Giờ xuất phát").sheet(item:$edit){Editor(item:$0)}
    }
}
