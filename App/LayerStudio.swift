import SwiftUI
import PhotosUI
import Photos
import Vision
import CoreImage

struct LayerStudio:View {
    @State private var work=StudioWork.preset(0)
    @State private var baseline:StudioWork?
    @State private var draftBlocked=false
    @State private var discard=false
    @Environment(\.scenePhase) private var scene
    private var draftURL:URL {URL.documentsDirectory.appendingPathComponent("StudioDraft.json")}
    private func resumeDraft() {
        guard baseline==nil else{return}
        baseline=work
        guard FileManager.default.fileExists(atPath:draftURL.path) else{return}
        do {
            let value=try JSONDecoder().decode(StudioWork.self,from:Data(contentsOf:draftURL))
            guard PrivateArchive(studio:[value]).valid() else{throw CocoaError(.fileReadCorruptFile)}
            work=value
            baseline=value
            color=value.backdrop<300 ? value.backdrop/15:0
        } catch {
            draftBlocked=true
            result="Chưa mở được bản nháp. Tự lưu tạm dừng để giữ nguyên tệp cũ. Bạn vẫn có thể lưu mẫu bằng nút trái tim."
        }
    }
    private func saveDraft(){
        guard let old=baseline,!draftBlocked,work != old else{return}
        do {
            guard PrivateArchive(studio:[work]).valid() else{throw CocoaError(.fileWriteUnknown)}
            try JSONEncoder().encode(work).write(to:draftURL,options:[.atomic,.completeFileProtection])
            baseline=work
        } catch {result="Chưa lưu được bản nháp. "+error.localizedDescription}
    }
    private func emptyDraft(){
        do {
            if FileManager.default.fileExists(atPath:draftURL.path){try FileManager.default.removeItem(at:draftURL)}
            let blank=StudioWork.preset(0)
            baseline=blank;work=blank;past=[];future=[];selected=nil;draftBlocked=false
            color=0;caption="";tab=0
        }catch{result=error.localizedDescription}
    }
    @State private var selected:UUID?
    @State private var past:[StudioWork]=[]
    @State private var future:[StudioWork]=[]
    @State private var saved:[StudioWork]=[]
    @State private var tab=0
    @State private var color=0
    @State private var glyphMode=false
    @State private var finish=0
    @State private var group=0
    @State private var caption=""
    @State private var topic=0
    @State private var face=0
    @State private var style=0
    @State private var photo:PhotosPickerItem?
    @State private var cut=true
    @State private var busy=false
    @State private var result=""
    @State private var person=""
    @State private var birth=Date()
    @State private var pendingDelete:UUID?
    private let file=URL.documentsDirectory.appendingPathComponent("BoSuuTap-2.json")
    private var index:Int? {work.layers.firstIndex{$0.id==selected}}
    private var ratio:CGFloat {
        let rect=UIScreen.main.bounds
        return min(rect.height,rect.width)/max(rect.height,rect.width)
    }
    private func commit(_ next:StudioWork) {
        guard next != work else{return}
        past=Array((past+[work]).suffix(24));future=[];work=next
    }
    private func change(_ f:(inout StudioWork)->Void) {
        var copy=work;f(&copy);commit(copy)
    }
    private func add(_ layer:StudioLayer) {
        guard work.layers.count<16 else {result="Mỗi thiết kế chứa tối đa 16 lớp.";return}
        change{$0.layers.append(layer)};selected=layer.id
    }
    private func store(_ list:[StudioWork]) {
        do {
            guard try PrivateArchive.works()==saved else {
                result="Bộ sưu tập đã thay đổi. Hãy mở lại Studio trước khi lưu."
                return
            }
            guard PrivateArchive(studio:list).valid() else {throw CocoaError(.fileWriteUnknown)}
            try JSONEncoder().encode(list).write(to:file,options:[.atomic,.completeFileProtection])
            saved=list;result="Đã cập nhật bộ sưu tập trên máy."
        }catch{result=error.localizedDescription}
    }
    var body:some View {
        VStack(spacing:7) {
            StudioPage(work:work,active:selected,change:{layer in
                selected=layer.id
                if let i=work.layers.firstIndex(where:{$0.id==layer.id}){change{$0.layers[i]=layer}}
            }).aspectRatio(ratio,contentMode:.fit).frame(height:UIScreen.main.bounds.height*0.36).clipShape(RoundedRectangle(cornerRadius:16))
            HStack {
                Button("Hoàn tác",systemImage:"arrow.uturn.backward"){
                    if let last=past.popLast(){future.append(work);work=last;selected=nil}
                }.disabled(past.isEmpty)
                Button("Làm lại",systemImage:"arrow.uturn.forward"){
                    if let next=future.popLast(){past.append(work);work=next;selected=nil}
                }.disabled(future.isEmpty)
                Spacer()
                Button("Lưu mẫu",systemImage:"heart"){var copy=work;copy.id=UUID();store([copy]+saved)}
                Button("Xuất",systemImage:"square.and.arrow.down"){Task{await export()}}.disabled(busy)
            }.buttonStyle(.bordered).labelStyle(.iconOnly)
            Picker("Công cụ",selection:$tab) {
                ForEach(Array(["Mẫu","Nền","Chữ","Hình","Lớp","Đã lưu"].enumerated()),id:\.offset){r in Text(r.element).tag(r.offset)}
            }.pickerStyle(.segmented)
            if busy {ProgressView()}
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    switch tab {
                    case 0:templates
                    case 1:backgrounds
                    case 2:words
                    case 3:pictures
                    case 4:layers
                    default:favorites
                    }
                }.padding(.vertical,8).frame(maxWidth:.infinity,alignment:.leading)
            }.id(tab).scrollDismissesKeyboard(.interactively)
        }.padding(.horizontal).paper().navigationTitle("Studio nhiều lớp").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.topBarTrailing){
                Menu {
                    Text(draftBlocked ? "Tự lưu đã tạm dừng":"Tự lưu bản nháp trên máy")
                    Button("Bỏ bản nháp",role:.destructive){discard=true}
                } label:{Image(systemName:"ellipsis.circle").accessibilityLabel("Bản nháp")}
            }
        }
        .confirmationDialog("Bỏ bản nháp hiện tại? Các mẫu trong Đã lưu vẫn được giữ.",isPresented:$discard,titleVisibility:.visible){
            Button("Bỏ bản nháp",role:.destructive){emptyDraft()}
        }
        .task(id:work){
            do {try await Task.sleep(for:.milliseconds(900))} catch{return}
            if !Task.isCancelled {saveDraft()}
        }
        .onDisappear{saveDraft()}
        .onChange(of:scene){_,p in if p != .active {saveDraft()}}
        .onAppear{
            resumeDraft()
            if FileManager.default.fileExists(atPath:file.path) {
                do {saved=try PrivateArchive.works()}
                catch{result=error.localizedDescription}
            }
        }
        .alert("Studio",isPresented:Binding(get:{!result.isEmpty},set:{_ in result=""})){Button("Đóng") {}}message:{Text(result)}
    }
    private let grid=Array(repeating:GridItem(.flexible(),spacing:9),count:3)
    private var templates:some View {
        VStack(alignment:.leading) {
            Text("Tạo theo tuổi").font(.headline)
            TextField("Tên của bạn",text:$person).textFieldStyle(.roundedBorder)
            DatePicker("Ngày sinh",selection:$birth,in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date)
            Button("Tạo mẫu "+Day(birth).yearName) {
                let d=Day(birth)
                var copy=StudioWork.preset((d.ly-4)%12+(d.m%10)*12)
                copy.layers[1].words=String(person.prefix(25))+" · "+d.yearName
                copy.layers.append(StudioLayer(words:d.label,font:6,effect:1,y:0.57,size:0.46))
                commit(copy);selected=nil
            }.buttonStyle(.borderedProminent)
            Text("12 con giáp · 120 phối cảnh").font(.headline)
            LazyVGrid(columns:grid) {
                ForEach(0..<120,id:\.self){i in
                    Button {commit(StudioWork.preset(i));selected=nil} label:{
                        StudioPage(work:StudioWork.preset(i)).allowsHitTesting(false).aspectRatio(ratio,contentMode:.fit).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(animals[i%12]+" \(i/12+1)")
                }
            }
        }
    }
    private var backgrounds:some View {
        VStack(alignment:.leading){
            DatePicker("Ngày trên lịch",selection:Binding(get:{Day(work.day).date},set:{date in change{$0.day=Day(date).safe.id}}),in:Day(Day.range.lowerBound).date...Day(Day.range.upperBound).date,displayedComponents:.date)
            Picker("Khung lịch",selection:Binding(get:{work.frame},set:{n in change{$0.frame=n}})){
                Text("Không khung").tag(0)
                ForEach(1...30,id:\.self){i in Text("Khung \(i)").tag(i)}
            }
            Text("Tranh Việt · Bản gốc").font(.headline)
            HStack(spacing:12) {
                ForEach(PaperScene.originals.indices,id:\.self) { i in
                    Button {change{$0.backdrop=300+i}} label:{
                        VStack {
                            StudioBackground(index:300+i).frame(height:190).clipShape(RoundedRectangle(cornerRadius:14))
                                .overlay(RoundedRectangle(cornerRadius:14).stroke(work.backdrop==300+i ? Color.accentColor : .clear,lineWidth:3))
                            Text(PaperScene.originals[i].0).font(.caption.bold())
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Text("15 chủ đề × 20 bảng màu").font(.headline)
            ScrollView(.horizontal,showsIndicators:false){
                HStack {
                    ForEach(0..<20,id:\.self){ n in
                        Button {color=n;change{$0.backdrop=n*15+$0.backdrop%15}} label:{
                            Circle().fill(Color(hue:Double(n)/20,saturation:0.7,brightness:0.85)).frame(width:32,height:32)
                                .overlay(Circle().stroke(work.backdrop<300 && color==n ? Color.primary : .clear,lineWidth:2))
                        }.accessibilityLabel("Màu \(n+1)")
                    }
                }.padding(3)
            }
            LazyVGrid(columns:grid){
                ForEach(0..<15,id:\.self){i in
                    Button {change{$0.backdrop=color*15+i}}label:{StudioBackground(index:color*15+i).frame(height:146).clipShape(RoundedRectangle(cornerRadius:12))}
                }
            }
        }
    }
    private var words:some View {
        VStack(alignment:.leading) {
            TextField("Lời nhắn",text:$caption,axis:.vertical).textFieldStyle(.roundedBorder)
            Picker("Chất liệu",selection:$style){
                ForEach(Wordshelf.styles.indices,id:\.self){i in Text(Wordshelf.styles[i]).tag(i)}
            }
            ScrollView(.horizontal){
                LazyHStack {
                    ForEach(0..<50,id:\.self){i in
                        Button {face=i}label:{Text("Việt \(i+1)").font(Wordshelf.font(i,18)).padding(8).background(face==i ? wheat.opacity(0.5):Color.clear,in:Capsule())}
                    }
                }.frame(height:48)
            }
            HStack {
                Button("Thêm chữ"){add(StudioLayer(words:String(caption.prefix(96)),font:face,effect:style,y:0.52,size:0.8))}.disabled(caption.isEmpty)
                if let i=index, !work.layers[i].words.isEmpty {
                    Button("Sửa lớp đã chọn"){change{$0.layers[i].words=String(caption.prefix(96));$0.layers[i].font=face;$0.layers[i].effect=style}}.disabled(caption.isEmpty)
                }
            }.buttonStyle(.bordered)
            Picker("1.000 câu ghép · chọn mở đầu",selection:$topic){
                ForEach(Wordshelf.start.indices,id:\.self){i in Text(Wordshelf.start[i]).tag(i)}
            }
            ForEach(Wordshelf.end,id:\.self){tail in
                let line=Wordshelf.start[topic]+", "+tail
                Button(line){caption=line}.padding(.vertical,4)
            }
        }
    }
    private var pictures:some View {
        VStack(alignment:.leading) {
            Toggle("Tách nền chủ thể trên máy",isOn:$cut)
            PhotosPicker("Chọn ảnh cá nhân",selection:$photo,matching:.images).onChange(of:photo){_,p in
                guard let p else{return}
                let extract=cut
                Task{
                    busy=true;defer{busy=false;photo=nil}
                    do{
                        guard let data=try await p.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadCorruptFile)}
                        let bytes=try await Task.detached(priority:.userInitiated){try subjectPNG(data,extract)}.value
                        add(StudioLayer(photo:bytes,size:0.58))
                    }catch{result="Không xử lý được ảnh. Thử ảnh khác hoặc tắt tách nền. "+error.localizedDescription}
                }
            }.disabled(busy)
            Picker("Loại hình",selection:$glyphMode){Text("Sticker 3D").tag(false);Text("628 emoji").tag(true)}.pickerStyle(.segmented)
            if glyphMode {
                EmojiPanel {symbol in add(StudioLayer(glyph:symbol))}
            } else {
            Text("84 hình × 7 kiểu viền").font(.headline)
            Picker("Chủ đề",selection:$group){
                ForEach(PosterStickers.groups.indices,id:\.self){i in Text(PosterStickers.groups[i]).tag(i)}
            }
            Picker("Nền sticker",selection:$finish){
                ForEach(0..<7,id:\.self){i in Text(i==0 ? "Gốc" : "\(i)").tag(i)}
            }.pickerStyle(.segmented)
            LazyVGrid(columns:grid) {
                ForEach(PosterStickers.items.indices.filter{PosterStickers.items[$0].group==group},id:\.self){ i in
                    Button {add(StudioLayer(art:i,finish:finish))} label:{LayerArt(layer:StudioLayer(art:i,finish:finish),width:76)}
                        .accessibilityLabel(PosterStickers.items[i].title)
                }
            }
            }
        }
    }
    private func layerName(_ row:StudioLayer)->String {
        if let glyph=row.glyph {return "Emoji "+glyph}
        if row.photo != nil {return "Ảnh cá nhân"}
        return row.words.isEmpty ? PosterStickers.items[row.art].title : row.words
    }
    private var layers:some View {
        VStack(alignment:.leading) {
            Text("Kéo để di chuyển. Chụm và xoay hai ngón tay trên lớp.").font(.footnote)
            ForEach(work.layers.reversed()){ row in
                Button {selected=row.id} label:{
                    HStack {LayerArt(layer:row,width:42);Text(layerName(row)).lineLimit(1);Spacer();if row.id==selected{Image(systemName:"checkmark")}}
                }.padding(5)
            }
            if let i=index {
                HStack {
                    Button("Lên trên"){change{w in let a=w.layers.remove(at:i);w.layers.append(a)}}
                    Button("Xóa lớp",role:.destructive){change{$0.layers.remove(at:i)};selected=nil}
                    if !work.layers[i].words.isEmpty {
                        Button("Sửa chữ"){let a=work.layers[i];caption=a.words;style=a.effect;face=a.font;tab=2}
                    }
                }.buttonStyle(.bordered)
            }
        }
    }
    private var favorites:some View {
        VStack {
            if saved.isEmpty {Text("Chạm trái tim để lưu một thiết kế.")}
            LazyVGrid(columns:grid){
                ForEach(saved){item in
                    VStack {
                        Button {commit(item);selected=nil}label:{StudioPage(work:item).allowsHitTesting(false).aspectRatio(ratio,contentMode:.fit).contentShape(Rectangle())}
                        Button("Xóa mẫu",role:.destructive){pendingDelete=item.id}
                    }
                }
            }
        }.confirmationDialog("Xóa mẫu đã lưu?",isPresented:Binding(get:{pendingDelete != nil},set:{if !$0 {pendingDelete=nil}}),presenting:pendingDelete){id in
            Button("Xóa",role:.destructive){store(saved.filter{$0.id != id})}
        }
    }
    @MainActor private func export() async {
        let snapshot=work
        busy=true;defer{busy=false}
        let p=await PHPhotoLibrary.requestAuthorization(for:.addOnly)
        guard p == .authorized || p == .limited else {result="Hãy cấp quyền thêm ảnh.";return}
        let renderer=ImageRenderer(content:StudioPage(work:snapshot).frame(width:430,height:430/ratio))
        renderer.scale=3
        guard let image=renderer.uiImage else {result="Không thể dựng ảnh.";return}
        do{try await PHPhotoLibrary.shared().performChanges{_=PHAssetChangeRequest.creationRequestForAsset(from:image)};result="Đã lưu vào Ảnh."}
        catch{result=error.localizedDescription}
    }
}

private func subjectPNG(_ data:Data,_ cut:Bool)throws->Data {
    guard let image=UIImage(data:data)?.preparingThumbnail(of:CGSize(width:1600,height:1600)) else{throw CocoaError(.fileReadCorruptFile)}
    let format=UIGraphicsImageRendererFormat();format.scale=1
    let flat=UIGraphicsImageRenderer(size:image.size,format:format).image{_ in image.draw(at:.zero)}
    if !cut,let bytes=flat.pngData(){return bytes}
    guard let cg=flat.cgImage else{throw CocoaError(.fileReadCorruptFile)}
    let request=VNGenerateForegroundInstanceMaskRequest()
    let handler=VNImageRequestHandler(cgImage:cg,options:[:])
    try handler.perform([request])
    guard let mask=request.results?.first else{throw CocoaError(.fileReadUnknown)}
    let pix=try mask.generateMaskedImage(ofInstances:mask.allInstances,from:handler,croppedToInstancesExtent:true)
    let ci=CIImage(cvPixelBuffer:pix)
    guard let out=CIContext().createCGImage(ci,from:ci.extent),let bytes=UIImage(cgImage:out).pngData() else{throw CocoaError(.fileWriteUnknown)}
    return bytes
}
