import SwiftUI
import PhotosUI
import ImageIO
import AVKit
import UniformTypeIdentifiers
import CoreTransferable

struct PickedClip:Transferable {
    let url:URL
    static var transferRepresentation:some TransferRepresentation {
        FileRepresentation(importedContentType:.movie){received in
            let ext=received.file.pathExtension.lowercased()
            let dest=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(["mov","mp4","m4v"].contains(ext) ? ext:"mov")
            try FileManager.default.copyItem(at:received.file,to:dest)
            return PickedClip(url:dest)
        }
    }
}


struct TreePhoto:Identifiable,Codable,Equatable,Sendable {
    var id=UUID()
    var day:Int
    var stamp=Date()
    var caption=""
    var favorite=false
    var journal=false
    /// Chosen for the family group.
    var family:Bool?
    var movieExtension:String?
    var duration:Double?
    var latitude:Double?
    var longitude:Double?
    var isMovie:Bool {movieExtension != nil}
    var lengthLabel:String {
        let total=max(1,Int((duration ?? 0).rounded()))
        return String(format:"%d:%02d",total/60,total%60)
    }
    var month:Int {let d=Day(day); return d.y*100+d.m}
}

enum AlbumImportIssue:Error {case duplicate}

actor AlbumFiles {
    let root:URL
    init(root:URL=URL.documentsDirectory.appendingPathComponent("AlbumTimeline",isDirectory:true)) {self.root=root}
    private func path(_ id:UUID,_ ext:String)->URL {
        root.appendingPathComponent(id.uuidString+"."+ext)
    }
    func update(_ photo:TreePhoto)throws {
        guard !photo.journal,Day.range.contains(photo.day) else{throw CocoaError(.fileWriteUnknown)}
        try JSONEncoder().encode(photo).write(to:path(photo.id,"json"),options:[.atomic,.completeFileProtection])
    }
    nonisolated func movieURL(_ photo:TreePhoto)->URL? {
        guard let ext=photo.movieExtension,["mov","mp4","m4v"].contains(ext) else{return nil}
        return root.appendingPathComponent(photo.id.uuidString+"."+ext)
    }
    @discardableResult func addMovie(_ url:URL,day:Int?=nil,checkAgainst:[TreePhoto]=[]) async throws ->TreePhoto {
        let asset=AVURLAsset(url:url)
        let playable=try await asset.load(.isPlayable)
        let tracks=try await asset.loadTracks(withMediaType:.video)
        let seconds=try await asset.load(.duration).seconds
        guard playable,!tracks.isEmpty,seconds.isFinite,seconds>0 else{throw CocoaError(.fileReadCorruptFile)}
        var stamp=Date()
        if let creation=try? await asset.load(.creationDate),let captured=try? await creation.load(.dateValue) {stamp=captured}
        var item=TreePhoto(day:day ?? min(Day.today.id,Day(stamp).safe.id),stamp:stamp)
        item.duration=seconds
        if let tags=try? await asset.load(.metadata),let point=tags.first(where:{$0.identifier == .quickTimeMetadataLocationISO6709}),let text=try? await point.load(.stringValue),
           let regex=try? NSRegularExpression(pattern:#"([+-]\d+\.\d+)([+-]\d+\.\d+)"#),let match=regex.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)),
           let lat=Double((text as NSString).substring(with:match.range(at:1))),let lon=Double((text as NSString).substring(with:match.range(at:2))),abs(lat)<=90,abs(lon)<=180 {
            item.latitude=lat;item.longitude=lon
        }
        item.movieExtension=url.pathExtension.lowercased()
        guard let dest=movieURL(item) else{throw CocoaError(.fileReadUnsupportedScheme)}
        let fm=FileManager.default
        for other in checkAgainst where other.isMovie && other.day==item.day {
            if let existing=movieURL(other),fm.contentsEqual(atPath:existing.path,andPath:url.path) {throw AlbumImportIssue.duplicate}
        }
        let generator=AVAssetImageGenerator(asset:asset)
        generator.appliesPreferredTrackTransform=true
        generator.maximumSize=CGSize(width:1000,height:1000)
        let time=CMTime(seconds:min(0.6,seconds*0.15),preferredTimescale:600)
        let (frame,_)=try await generator.image(at:time)
        guard let cover=UIImage(cgImage:frame).jpegData(compressionQuality:0.86) else{throw CocoaError(.fileReadCorruptFile)}
        try Task.checkCancellation()
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        let pic=path(item.id,"jpg")
        do {
            try fm.copyItem(at:url,to:dest)
            try fm.setAttributes([.protectionKey:FileProtectionType.complete],ofItemAtPath:dest.path)
            try cover.write(to:pic,options:[.atomic,.completeFileProtection])
            try update(item)
        } catch {
            try? fm.removeItem(at:dest)
            try? fm.removeItem(at:pic)
            throw error
        }
        return item
    }
    func remove(_ photo:TreePhoto)throws {
        guard !photo.journal else{throw CocoaError(.fileWriteUnknown)}
        let fm=FileManager.default
        if let video=movieURL(photo),fm.fileExists(atPath:video.path){try fm.removeItem(at:video)}
        let pic=path(photo.id,"jpg")
        if fm.fileExists(atPath:pic.path){try fm.removeItem(at:pic)}
        try fm.removeItem(at:path(photo.id,"json"))
    }
    func list()throws->([TreePhoto],Int) {
        let fm=FileManager.default
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        var items:[TreePhoto]=[]
        var skipped=0
        for file in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil) where file.pathExtension=="json" {
            guard let bytes=try? Data(contentsOf:file),let item=try? JSONDecoder().decode(TreePhoto.self,from:bytes),
                  Day.range.contains(item.day), !item.journal, file.lastPathComponent==item.id.uuidString+".json",
                  fm.fileExists(atPath:path(item.id,"jpg").path) else{skipped+=1;continue}
            if item.isMovie && !(movieURL(item).map{fm.fileExists(atPath:$0.path)} ?? false) {skipped+=1;continue}
            items.append(item)
        }
        return (items,skipped)
    }
    private func resized(_ src:CGImageSource,_ size:Int)throws->Data {
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:size]
        guard let image=CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary),
              let data=UIImage(cgImage:image).jpegData(compressionQuality:0.88) else{throw CocoaError(.fileReadCorruptFile)}
        return data
    }
    func display(_ photo:TreePhoto,large:Bool,pixels:Int=480)throws->Data {
        let data=try Data(contentsOf:path(photo.id,"jpg"),options:.mappedIfSafe)
        if large{return data}
        guard let src=CGImageSourceCreateWithData(data as CFData,nil) else{throw CocoaError(.fileReadCorruptFile)}
        return try resized(src,pixels)
    }
    @discardableResult func add(_ bytes:Data,day:Int?=nil,caption:String="",checkAgainst:[TreePhoto]=[])throws->TreePhoto {
        guard let src=CGImageSourceCreateWithData(bytes as CFData,nil) else{throw CocoaError(.fileReadCorruptFile)}
        var captured:Date?
        if let info=CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
           let exif=info[kCGImagePropertyExifDictionary] as? [CFString:Any],
           let value=exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let fmt=DateFormatter()
            fmt.locale=Locale(identifier:"en_US_POSIX")
            fmt.timeZone=zone
            fmt.dateFormat="yyyy:MM:dd HH:mm:ss"
            captured=fmt.date(from:value)
        }
        let stamp=captured ?? Date()
        var item=TreePhoto(day:day ?? min(Day.today.id,Day(stamp).safe.id),stamp:stamp,caption:caption)
        if let info=CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
           let gps=info[kCGImagePropertyGPSDictionary] as? [CFString:Any],
           let lat=gps[kCGImagePropertyGPSLatitude] as? Double,let lon=gps[kCGImagePropertyGPSLongitude] as? Double,
           abs(lat)<=90,abs(lon)<=180 {
            item.latitude=(gps[kCGImagePropertyGPSLatitudeRef] as? String)=="S" ? -lat:lat
            item.longitude=(gps[kCGImagePropertyGPSLongitudeRef] as? String)=="W" ? -lon:lon
        }
        let dest=path(item.id,"jpg")
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let jpg=try resized(src,2400)
        for other in checkAgainst where !other.isMovie && other.day==item.day {
            let url=path(other.id,"jpg")
            if let old=try? Data(contentsOf:url,options:.mappedIfSafe),old==jpg {throw AlbumImportIssue.duplicate}
        }
        try jpg.write(to:dest,options:[.atomic,.completeFileProtection])
        do {try update(item)} catch {try? FileManager.default.removeItem(at:dest);throw error}
        return item
    }
}

struct MemoryImage:View {
    let photo:TreePhoto
    let files:AlbumFiles
    var large=false
    @State private var image:UIImage?
    @State private var failed=false
    var body:some View {
        ZStack {
            if let image=image {
                Image(uiImage:image).resizable().aspectRatio(contentMode:large ? .fit:.fill)
            } else if failed {Image(systemName:"photo.badge.exclamationmark")}
            else {ProgressView()}
        }.overlay(alignment:.bottomLeading){
            if photo.isMovie {
                Label(photo.lengthLabel,systemImage:"play.fill").font(.caption2.bold()).foregroundStyle(.white)
                    .padding(4).background(.black.opacity(0.72),in:Capsule()).padding(4)
            }
        }.task(id:photo.id) {
            image=nil;failed=false
            let data=try? await files.display(photo,large:large)
            guard !Task.isCancelled else{return}
            image=data.flatMap{UIImage(data:$0)}
            failed=image==nil
        }
    }
}

private struct MemoryDay:Identifiable {
    let id:Int
    let cover:TreePhoto
    let photos:[TreePhoto]
    // Keep the order already chosen by the album filters.
    static func groups(_ sorted:[TreePhoto])->[Self] {
        var seen=Set<Int>()
        let grouped=Dictionary(grouping:sorted,by:\.day)
        return sorted.compactMap { photo -> Self? in
            guard seen.insert(photo.day).inserted,let day=grouped[photo.day] else{return nil}
            return Self(id:photo.day,cover:day.first(where:{$0.favorite}) ?? photo,photos:day)
        }
    }
}

private struct MemoryBranch:View {
    let rank:Int
    let flowers:Int
    let variety:Int
    let count:Int
    let expanded:Bool
    let item:TreePhoto
    let left:Bool
    let files:AlbumFiles
    let effect:Int
    private var picture:some View {
        Color.clear.frame(maxWidth:.infinity).frame(height:166)
            .overlay{MemoryImage(photo:item,files:files)}
            .clipShape(RoundedRectangle(cornerRadius:15))
            .overlay(alignment:.bottomTrailing){
                if count>1 {
                    Label("\(count) mục",systemImage:"photo.stack.fill")
                        .font(.caption.bold()).foregroundStyle(.white).padding(7)
                        .background(.black.opacity(0.68),in:Capsule()).padding(7)
                }
            }
            .padding(5).background(.white,in:RoundedRectangle(cornerRadius:20))
            .background {
                if count>1 {
                    RoundedRectangle(cornerRadius:20).fill(wheat).rotationEffect(.degrees(left ? 7:-7))
                }
            }
            .shadow(color:.black.opacity(0.14),radius:6,y:4)
            .rotationEffect(.degrees(left ? -3:3))
            .scrollTransition(.interactive,axis:.vertical){ view,phase in
                view.scaleEffect(effect==0 || phase.isIdentity ? 1:0.86)
                    .opacity(effect==0 || phase.isIdentity ? 1:0.66)
                    .offset(x:effect==0 || phase.isIdentity ? 0:(left ? -14:14))
            }
    }
    private var label:some View {
        let d=Day(item.day)
        return VStack(alignment:left ? .leading:.trailing,spacing:5) {
            Text(weekdays[d.week]).font(.caption.bold()).foregroundStyle(.secondary)
            Text("\(d.d) tháng \(d.m)").font(.system(.title3,design:.serif).bold()).foregroundStyle(jadeText)
            if !item.caption.isEmpty {Text(item.caption).font(.subheadline).lineLimit(3)}
            if count>1 {Label(expanded ? "Thu gọn":"Xem cả ngày",systemImage:expanded ? "chevron.up":"chevron.down").font(.caption.bold()).foregroundStyle(jadeText)}

            if item.favorite {Image(systemName:"heart.fill").foregroundStyle(vermilion)}
        }.multilineTextAlignment(left ? .leading:.trailing).frame(maxWidth:.infinity,alignment:left ? .leading:.trailing)
    }
    var body:some View {
        HStack(spacing:0) {
            if left {picture.padding(.vertical,12)} else {label}
            Color.clear.frame(width:60)
                .overlay {
                    VineTrail(rank:rank,seed:item.day,left:left,flowers:flowers,variety:variety,effect:effect)
                }
                .accessibilityHidden(true)
            if left {label} else {picture.padding(.vertical,12)}
        }.fixedSize(horizontal:false,vertical:true).contentShape(Rectangle())
    }
}

private struct MemoryDetail:View {
    @Environment(\.dismiss) var dismiss
    @State var item:TreePhoto
    let files:AlbumFiles
    let changed:()->Void
    @State private var deleting=false
    @State private var busy=false
    @State private var errorText=""
    @State private var enlarged=false
    private func finish(_ remove:Bool) {
        busy=true
        Task {
            defer{busy=false}
            do {
                if remove {try await files.remove(item)} else {try await files.update(item)}
                changed()
                dismiss()
            } catch {errorText=error.localizedDescription}
        }
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if let url=files.movieURL(item) {
                        AlbumPlayer(url:url).frame(height:315).clipShape(RoundedRectangle(cornerRadius:16))
                    } else {
                    Button {enlarged=true} label:{
                        MemoryImage(photo:item,files:files,large:true).frame(maxWidth:.infinity).frame(height:315)
                            .background(.black,in:RoundedRectangle(cornerRadius:16))
                    }.accessibilityLabel("Xem toàn màn hình")
                    }
                    Group {
                        DatePicker("Ngày kỷ niệm",selection:Binding(get:{Day(item.day).date},set:{item.day=Day($0).safe.id}),in:Day(Day.range.lowerBound).date...Day.today.date,displayedComponents:.date).environment(\.timeZone,zone)
                        TextField("Viết vài dòng về khoảnh khắc này",text:$item.caption,axis:.vertical)
                            .lineLimit(2...5).textFieldStyle(.roundedBorder)
                            .onChange(of:item.caption){_,s in if s.count>180 {item.caption=String(s.prefix(180))}}
                        Toggle("Yêu thích",isOn:$item.favorite).tint(pine)
                        GroupPhotoToggle(item:$item,files:files)
                        Button("Xóa khỏi album",role:.destructive){deleting=true}
                    }
                    Text(errorText).foregroundStyle(.red)
                }.padding().disabled(busy)
            }.navigationTitle("Kỷ niệm").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}.disabled(busy)}
                ToolbarItemGroup(placement:.confirmationAction) {
                    Button("Lưu"){finish(false)}.disabled(busy)
                }
            }
            .confirmationDialog("Chỉ xóa bản sao trong ViePN. Bản gốc trên iPhone vẫn được giữ.",isPresented:$deleting,titleVisibility:.visible){
                Button("Xóa bản sao",role:.destructive){finish(true)}
            }
            .fullScreenCover(isPresented:$enlarged){
                ZStack(alignment:.topTrailing){
                    Color.black.ignoresSafeArea()
                    MemoryZoom(photo:item,files:files)
                    Button("Đóng"){enlarged=false}.accessibilityIdentifier("album.closeLarge").buttonStyle(.borderedProminent).padding()
                }
            }
        }
    }
}

struct AlbumTimeline:View {
    @State private var files=AlbumFiles()
    @State private var items:[TreePhoto]=[]
    @State private var picks:[PhotosPickerItem]=[]
    @State private var selected:TreePhoto?
    @State private var care=TreeCare()
    @State private var careDay=Day.today.id
    @Environment(\.scenePhase) private var scene
    private func tend(_ task:Int?=nil) {
        let day=Day.today.id
        var next=care
        if !showcase,let saved=UserDefaults.standard.data(forKey:"timeline.care.v1"){
            guard let decoded=try? JSONDecoder().decode(TreeCare.self,from:saved) else {
                warning="Không đọc được tiến độ chăm cây."
                return
            }
            next=decoded
        }
        next.visit(day)
        if let task=task {next.finish(task,on:day)}
        careDay=day
        care=next
        if !showcase,let bytes=try? JSONEncoder().encode(next) {
            UserDefaults.standard.set(bytes,forKey:"timeline.care.v1")
            AtelierSync.tree(next)
        }
    }
    @State private var hearts=false
    @State private var descending=true
    @State private var year=0
    @State private var busy=true
    @State private var message=""
    @State private var warning=""
    @State private var progress=""
    @State private var query=""
    @State private var expandedDay:Int?
    @State private var reel:MemoryReel?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("albumBranchEffect") private var effect=1
    private var activeEffect:Int {reduced || reel != nil || selected != nil ? 0:effect}
    private var vinePreview:Bool {
        #if targetEnvironment(simulator)
        return showcase && ["26","27"].contains(ProcessInfo.processInfo.environment["PREVIEW_TAB"] ?? "")
        #else
        return false
        #endif
    }
    var showcase=false
    init(showcase:Bool=false){self.showcase=showcase}
    private var visible:[TreePhoto] {
        items.filter { p in
            (!hearts || p.favorite) && (year==0 || Day(p.day).y==year) &&
            (query.isEmpty || p.caption.localizedStandardContains(query) || Day(p.day).label.contains(query))
        }.sorted { a,b in
            if a.day==b.day {return descending ? a.stamp>b.stamp : a.stamp<b.stamp}
            return descending ? a.day>b.day : a.day<b.day
        }
    }
    private func refresh() async {
        busy=true
        defer{busy=false}
        do {
            let (list,missing)=try await files.list()
            items=list
            if !showcase {await AtelierSync.album(list,files:files)}
            if !list.contains(where:{Day($0.day).y==year}) {year=0}
            warning=missing==0 ? "":"Không đọc được \(missing) mục."
        } catch {warning=error.localizedDescription}
    }
    private func insert(_ batch:[PhotosPickerItem]) async {
        busy=true
        var count=0
        var duplicates=0
        var existing=items
        for (i,p) in batch.enumerated() {
            progress="Đang thêm \(i+1)/\(batch.count)"
            do {
                let new:TreePhoto
                if p.supportedContentTypes.contains(where:{$0.conforms(to:.movie)}) && !p.supportedContentTypes.contains(where:{$0.conforms(to:.image)}) {
                    guard let clip=try await p.loadTransferable(type:PickedClip.self) else{continue}
                    defer{try? FileManager.default.removeItem(at:clip.url)}
                    new=try await files.addMovie(clip.url,checkAgainst:existing)
                } else {
                    guard let bytes=try await p.loadTransferable(type:Data.self) else{continue}
                    new=try await files.add(bytes,checkAgainst:existing)
                }
                existing.append(new)
                count+=1
            } catch AlbumImportIssue.duplicate {duplicates+=1}
            catch {continue}
        }
        picks=[]
        progress=""
        message="Đã thêm \(count) mục."
        if duplicates>0 {message+=" Đã bỏ qua \(duplicates) mục trùng cùng ngày."}
        if count+duplicates<batch.count {message+=" Không đọc được \(batch.count-count-duplicates) mục."}
        year=0;hearts=false;query="";descending=true
        await refresh()
    }
    private var controls:some View {
        VStack(spacing:12) {
            HStack {
                Menu {
                    Picker("Năm",selection:$year){
                        Text("Mọi năm").tag(0)
                        ForEach(Set(items.map{Day($0.day).y}).sorted(by:>),id:\.self){n in Text(String(n)).tag(n)}
                    }
                    Toggle("Chỉ mục yêu thích",isOn:$hearts)
                    Toggle("Mới nhất trước",isOn:$descending)
                } label:{Label(year==0 ? "Mọi năm":String(year),systemImage:"slider.horizontal.3")}
                Spacer()
                PhotosPicker(selection:$picks,maxSelectionCount:20,matching:.any(of:[.images,.videos]),preferredItemEncoding:.current){
                    Label("Thêm ảnh, video",systemImage:"plus")
                }.buttonStyle(.borderedProminent).tint(pine)
            }.disabled(busy)
            if busy {ProgressView(progress)}
            if !message.isEmpty {Text(message).font(.footnote)}
            if !warning.isEmpty {Text(warning).foregroundStyle(.red)}
            if !items.isEmpty {
                TextField("Tìm chú thích hoặc ngày",text:$query).textFieldStyle(.roundedBorder)
            }
            if hearts || year != 0 || !query.isEmpty {
                Button("Xóa bộ lọc") {year=0;hearts=false;query=""}.disabled(busy)
            }
        }
    }
    private func highlights(_ list:[TreePhoto])->some View {
        let past=MemoryReel.anniversary(list,on:.today)
        return VStack(spacing:10) {
            HStack {
                Button {
                    reel=MemoryReel(title:"Dòng kỷ niệm",photos:list)
                } label:{Label("Trình chiếu",systemImage:"play.circle.fill").font(.headline)}
                .accessibilityIdentifier("album.play")
                Spacer()
                Button {
                    reel=MemoryReel(title:"Ngẫu nhiên",photos:Array(list.shuffled().prefix(12)))
                } label:{Image(systemName:"shuffle").frame(width:42,height:44)}
                .accessibilityLabel("Xem ngẫu nhiên tối đa 12 mục")
                Menu {
                    Picker("Hiệu ứng cây",selection:$effect) {
                        Text("Hoa nở").tag(1)
                        Text("Cánh hoa bay").tag(3)
                        Text("Đom đóm").tag(2)
                        Text("Tắt").tag(0)
                    }
                    if reduced {Text("Giảm chuyển động đang bật trên iPhone.")}
                } label:{Image(systemName:"wand.and.stars").frame(width:42,height:44)}
                .accessibilityLabel("Hiệu ứng cây")
            }.padding(.horizontal,14).padding(.vertical,4).foregroundStyle(.white).background(pine,in:RoundedRectangle(cornerRadius:18))
            if let first=past.first {
                Button {reel=MemoryReel(title:"Ngày này năm xưa",photos:past)} label:{
                    HStack {
                        Color.clear.frame(width:54,height:54).overlay{MemoryImage(photo:first,files:files)}.clipShape(RoundedRectangle(cornerRadius:10))
                        VStack(alignment:.leading) {
                            Text("Ngày này năm xưa").font(.headline)
                            Text("\(past.count) mục · "+Day(first.day).label).font(.caption)
                        }
                        Spacer()
                        Image(systemName:"clock.arrow.circlepath")
                    }.padding(9).background(wheat.opacity(0.25),in:RoundedRectangle(cornerRadius:16))
                }.accessibilityIdentifier("album.past")
            }
        }.buttonStyle(.plain).disabled(busy)
    }
    private func dayGrid(_ group:MemoryDay)->some View {
        VStack(spacing:12) {
            Button {
                reel=MemoryReel(title:Day(group.id).label,photos:group.photos)
            } label:{Label("Trình chiếu \(group.photos.count) mục",systemImage:"play.circle.fill")}
            .buttonStyle(.borderedProminent).tint(pine).accessibilityIdentifier("album.dayPlay")
            LazyVGrid(columns:[GridItem(.adaptive(minimum:88),spacing:8)],spacing:8){
                ForEach(group.photos){ photo in
                    Button {selected=photo} label:{
                        Color.clear.aspectRatio(1,contentMode:.fit)
                            .overlay{MemoryImage(photo:photo,files:files)}
                            .clipShape(RoundedRectangle(cornerRadius:12))
                            .overlay(alignment:.bottomTrailing){
                                if photo.favorite {
                                    Image(systemName:"heart.fill")
                                        .foregroundStyle(.white).font(.caption).padding(6)
                                        .background(.black.opacity(0.55),in:Circle()).padding(4)
                                }
                            }
                    }.buttonStyle(.plain)
                    .accessibilityLabel(photo.caption.isEmpty ? "Kỷ niệm "+Day(photo.day).label:photo.caption)
                    .accessibilityIdentifier("album.dayPhoto")
                }
            }
        }.padding(12).background(pine.opacity(0.08),in:RoundedRectangle(cornerRadius:18))
        .disabled(busy)
    }
    private func branch(_ group:MemoryDay,rank:Int,left:Bool,flowers:Int)->some View {
        let open=group.photos.count>1 && expandedDay==group.id
        return VStack(spacing:0) {
            Button {
                if group.photos.count==1 {selected=group.cover}
                else {
                    withAnimation(activeEffect==0 ? nil:.easeInOut(duration:0.25)) {
                        expandedDay=open ? nil:group.id
                    }
                }
            } label:{
                MemoryBranch(rank:rank,flowers:flowers,variety:care.species,count:group.photos.count,expanded:open,item:group.cover,left:left,files:files,effect:activeEffect)
            }.buttonStyle(.plain).disabled(busy)
            .accessibilityLabel(Day(group.id).label+" · \(group.photos.count) mục · "+group.cover.caption)
            .accessibilityHint(group.photos.count==1 ? "Xem kỷ niệm":(open ? "Thu gọn":"Mở nhóm kỷ niệm"))
            .accessibilityIdentifier(group.photos.count>1 ? "album.group":"album.photo")
            if open {
                dayGrid(group)
                    .overlay(RoundedRectangle(cornerRadius:18).stroke(pine.opacity(0.17)))
                    .overlay(alignment:.top){
                        Image("TreeTip2").resizable().scaledToFit().frame(width:24,height:24)
                            .rotationEffect(.degrees(180)).offset(y:-11)
                            .accessibilityHidden(true).allowsHitTesting(false)
                    }
                    .overlay(alignment:.bottom){
                        Image("TreeTip1").resizable().scaledToFit().frame(width:24,height:24)
                            .offset(y:11).accessibilityHidden(true).allowsHitTesting(false)
                    }
            }
        }
    }
    private func tree(_ list:[TreePhoto])->some View {
        let days=MemoryDay.groups(list)
        let total=care.blooms
        let ranks=Dictionary(uniqueKeysWithValues:days.enumerated().map{($0.element.id,$0.offset)})
        let grouped=Dictionary(grouping:days,by:{$0.cover.month})
        let months=grouped.keys.sorted(by:{descending ? $0>$1:$0<$1})
        return LazyVStack(spacing:0) {
            Text("\(list.count) mục · \(days.count) ngày").font(.caption.bold()).padding(.bottom,8)
            ForEach(months,id:\.self){ month in
                VineMonth(month:month)
                ForEach(Array((grouped[month] ?? []).enumerated()),id:\.element.id){ i,group in
                    let rank=ranks[group.id] ?? 0
                    let quantity=total/days.count + (rank < total%days.count ? 1:0)
                    branch(group,rank:rank,left:i.isMultiple(of:2),flowers:min(5,quantity)).id(group.id)
                }
            }
            Image("TreeTip2").resizable().scaledToFit().frame(width:30,height:30)
                .rotationEffect(.degrees(180)).offset(y:-4).accessibilityHidden(true)
        }
    }
    var body:some View {
        let list=visible
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing:16) {
                if !vinePreview {
                MemoryCanopy(photos:list,files:files,care:care,today:careDay,motion:activeEffect != 0,action:{tend($0)})
                NavigationLink {
                    OrbitTree(photos:list,files:files,care:care,motion:activeEffect != 0)
                } label:{
                    HStack {PrintMark("DeskBonsai",46);Text("Xoay cây kỷ niệm 3D").font(.headline);Spacer();Image(systemName:"rotate.3d")}
                        .foregroundStyle(.white).padding(11).background(pine,in:RoundedRectangle(cornerRadius:17))
                }.buttonStyle(.plain).accessibilityIdentifier("album.orbit")
                controls
                if !list.isEmpty {highlights(list)}
                HStack {
                    NavigationLink {MemoryAtlas()} label:{AlbumDoor(title:"Bản đồ",icon:"globe.asia.australia.fill")}
                    NavigationLink {MemoryFilm()} label:{AlbumDoor(title:"Dựng phim",icon:"film.fill")}
                }.buttonStyle(PressDepth())
                }
                if list.isEmpty && !busy {
                    ContentUnavailableView(items.isEmpty ? "Cây kỷ niệm":"Không có ảnh phù hợp",systemImage:"tree.fill",description:Text(items.isEmpty ? "Thêm ảnh hoặc video để cây có thêm nhánh kỷ niệm.":"Thử đổi năm hoặc xóa bộ lọc."))
                } else {tree(list)}
                Text("Ảnh (tối đa 2.400 px) và video được sao chép vào máy. Nếu thiếu ngày chụp, ứng dụng dùng ngày thêm. Chạm để xem hoặc sửa ngày.").font(.footnote).foregroundStyle(.secondary)
            }.padding()
        }.scrollDismissesKeyboard(.interactively)
        .onChange(of:expandedDay){_,id in
            if let id=id {proxy.scrollTo(id,anchor:.top)}
        }
        }.paper()
        .navigationTitle("Album Timeline").navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item:$reel){show in MemoryShow(reel:show,files:files,motion:!reduced && effect != 0)}
        .sheet(item:$selected){p in MemoryDetail(item:p,files:files){Task{await refresh()}}}
        .onReceive(NotificationCenter.default.publisher(for:.familyArrived)){n in if !showcase,!busy,n.object as? String=="anh" {Task{await refresh()}}}
        .task {
            #if targetEnvironment(simulator)
            if showcase && items.isEmpty {await demo()}
            #endif
            await refresh()
        }
        .onAppear{tend()}
        .onChange(of:scene){_,value in if value == .active {tend()} }
        .task(id:scene){
            guard scene == .active else{return}
            while !Task.isCancelled {
                let delay=max(1,Day(Day.today.id+1).date.timeIntervalSinceNow+0.2)
                do {try await Task.sleep(for:.seconds(delay))} catch{return}
                if !Task.isCancelled {tend()}
            }
        }
        .onChange(of:picks){_,batch in if !batch.isEmpty {Task{await insert(batch)}}}
    }
}

#if targetEnvironment(simulator)
extension AlbumTimeline {
    @MainActor func demo() async {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let temp=AlbumFiles(root:dir)
        files=temp
        do {
            if vinePreview {
                let base=Day.today.first+24
                for i in 0..<4 {
                    let name="ClimbingVine"+String(i)
                    guard let image=UIImage(named:name),image.size.height>3*image.size.width else{
                        fatalError("Missing or invalid vine artwork")
                    }
                    let file=UIImage(named:i.isMultiple(of:2) ? "Brocade":"Harbor")!
                    var sample=try await temp.add(file.jpegData(compressionQuality:0.85)!,day:base-i,caption:i==1 ? "Bến đêm":"")
                    sample.favorite=i==1
                    try await temp.update(sample)
                }
                try await temp.add(UIImage(named:"Harbor")!.jpegData(compressionQuality:0.85)!,day:base)
                for i in 1...7 {care.visit(careDay-i)}
                if ProcessInfo.processInfo.environment["PREVIEW_TAB"]=="27" {expandedDay=base}
                try Data([1]).write(to:URL.documentsDirectory.appendingPathComponent("VineReady"+(ProcessInfo.processInfo.environment["PREVIEW_TAB"] ?? "")))
                return
            }
            let rice=UIImage(named:"Brocade")!.jpegData(compressionQuality:0.85)!
            let sea=UIImage(named:"Harbor")!.jpegData(compressionQuality:0.85)!
            var a=try await temp.add(rice,day:Day.today.id-1,caption:"Mùa vàng trên núi")
            a.favorite=true
            a.day=Day.today.id
            try await temp.update(a)
            let loaded=try await temp.list()
            precondition(loaded.0 == [a])
            do {
                _=try await temp.add(rice,day:a.day,checkAgainst:loaded.0)
                fatalError("Duplicate photo accepted")
            } catch AlbumImportIssue.duplicate {}
            let thumb=try await temp.display(a,large:false)
            precondition(UIImage(data:thumb) != nil)
            let small=try await temp.display(a,large:false,pixels:128)
            let image=UIImage(data:small)!
            precondition(max(image.size.width,image.size.height)<=128)
            let discarded=try await temp.add(sea)
            try await temp.remove(discarded)
            let after=try await temp.list()
            precondition(after.0.count==1 && after.0.first==a)
            var evening=try await temp.add(sea,day:Day.today.id,caption:"Bến đêm")
            evening.stamp=a.stamp.addingTimeInterval(-60)
            try await temp.update(evening)
            let pairs=MemoryDay.groups([evening,a])
            precondition(pairs.count==1 && pairs.first?.cover.id==a.id && pairs.first?.photos==[evening,a])
            evening.day-=1
            precondition(MemoryDay.groups([evening,a]).count==2)
            try await temp.add(rice,day:Day.today.id-40,caption:"Đường về bản")
            let last=Day(vn.date(byAdding:.year,value:-4,to:Day.today.date)!)
            let old=try await temp.add(sea,day:last.id,caption:"Chuyến đi ngày ấy")
            precondition(MemoryReel.anniversary([a,old],on:.today)==[old])
            precondition(MemoryReel.anniversary([a],on:.today).isEmpty)
            let source=Bundle.main.url(forResource:"PawWake0",withExtension:"mov")!
            var clip=try await temp.addMovie(source,day:a.day)
            let stored=temp.movieURL(clip)!
            let poster=try await temp.display(clip,large:false)
            precondition(clip.isMovie && clip.duration!>1 && UIImage(data:poster) != nil)
            clip.caption="Video thử"
            try await temp.update(clip)
            let mixed=try await temp.list()
            precondition(mixed.0.contains(clip) && MemoryDay.groups(mixed.0).count==3)
            do {
                try await temp.addMovie(source,day:a.day,checkAgainst:mixed.0)
                fatalError("Duplicate movie")
            } catch AlbumImportIssue.duplicate {}
            try await temp.remove(clip)
            precondition(!FileManager.default.fileExists(atPath:stored.path) && FileManager.default.fileExists(atPath:source.path))
            let result=try await temp.list()
            precondition(result.0.count==4 && result.1==0)
            precondition(MemoryDay.groups(result.0).count==3)
            try Data("ok".utf8).write(to:URL.documentsDirectory.appendingPathComponent("AlbumReady"))
        } catch {fatalError("Album test failed \(error)")}
    }
}
#endif

private struct MemoryReel:Identifiable {
    let id=UUID()
    let title:String
    let photos:[TreePhoto]
    static func anniversary(_ items:[TreePhoto],on today:Day)->[TreePhoto] {
        items.filter {
            let d=Day($0.day)
            return d.y<today.y && d.m==today.m && d.d==today.d
        }
    }
}

struct AlbumPlayer:View {
    let url:URL
    var slideshow=false
    var playing=false
    var finish:()->Void={}
    @State private var player=AVPlayer()
    @State private var failed=false
    @Environment(\.scenePhase) private var scene
    var body:some View {
        ZStack {
            Color.black
            if failed {
                Text("Không phát được video").foregroundStyle(.white)
            } else {
                VideoPlayer(player:player).allowsHitTesting(!slideshow)
            }
        }
        .onAppear {
            player.replaceCurrentItem(with:AVPlayerItem(url:url))
            player.isMuted=slideshow
            if slideshow && playing && scene == .active {player.play()}
        }
        .onChange(of:playing){_,value in
            if value && scene == .active {player.play()} else {player.pause()}
        }
        .onChange(of:scene){_,value in
            if value != .active {player.pause()}
            else if slideshow && playing {player.play()}
        }
        .onReceive(NotificationCenter.default.publisher(for:.AVPlayerItemDidPlayToEndTime)){note in
            guard let item=note.object as? AVPlayerItem,item===player.currentItem else{return}
            if slideshow {finish()} else {player.seek(to:.zero)}
        }
        .onReceive(NotificationCenter.default.publisher(for:.AVPlayerItemFailedToPlayToEndTime)){note in
            guard let item=note.object as? AVPlayerItem,item===player.currentItem else{return}
            failed=true
            if slideshow {finish()}
        }
        .onDisappear {player.pause();player.replaceCurrentItem(with:nil)}
    }
}

private struct MemoryShow:View {
    let reel:MemoryReel
    let files:AlbumFiles
    let motion:Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @State private var index=0
    #if targetEnvironment(simulator)
    @State private var paused=ProcessInfo.processInfo.environment["TEST_PAUSED_REEL"]=="1"
    #else
    @State private var paused=false
    #endif
    @State private var ended=false
    @AppStorage("timelineSeconds") private var seconds=5
    @State private var replay=0
    private var current:TreePhoto {reel.photos[index]}
    private func step(_ by:Int) {
        let next=index+by
        guard reel.photos.indices.contains(next) else{return}
        ended=false
        index=next
    }
    private var playback:some View {
        HStack(spacing:28) {
            Button("Mục trước",systemImage:"backward.fill"){step(-1)}.disabled(index==0)
            Button {
                if ended {index=0;ended=false;paused=false;replay+=1}
                else {paused.toggle()}
            } label:{
                Image(systemName:ended ? "arrow.counterclockwise" : (paused ? "play.fill":"pause.fill"))
                    .frame(width:58,height:58).background(.white.opacity(0.16),in:Circle())
            }.accessibilityLabel(ended ? "Xem lại":(paused ? "Tiếp tục":"Tạm dừng"))
            .accessibilityIdentifier("reel.play")
            Button("Mục tiếp",systemImage:"forward.fill"){step(1)}
                .disabled(index+1==reel.photos.count).accessibilityIdentifier("reel.next")
        }.font(.title2).labelStyle(.iconOnly).buttonStyle(.plain)
    }
    var body:some View {
        let day=Day(current.day)
        VStack(spacing:14) {
            HStack {
                Button("Đóng",systemImage:"xmark.circle.fill"){dismiss()}.labelStyle(.iconOnly).font(.title2).accessibilityIdentifier("reel.close")
                Spacer()
                Text(reel.title).font(.headline)
                Spacer()
                Menu {
                    Picker("Thời gian mỗi ảnh",selection:$seconds){
                        ForEach([3,5,8,12],id:\.self){s in Text("\(s) giây").tag(s)}
                    }
                } label:{Text("\(seconds)s").bold().padding(10).background(.white.opacity(0.14),in:Capsule())}
            }
            ProgressView(value:Double(index+1),total:Double(reel.photos.count)).tint(wheat)
            ZStack {
                if let url=files.movieURL(current) {
                    let clipID=current.id
                    AlbumPlayer(url:url,slideshow:true,playing:!paused && !ended){
                        guard current.id==clipID else{return}
                        if index+1<reel.photos.count {step(1)} else {ended=true}
                    }.id(clipID.uuidString+String(replay))
                } else {
                    MemoryImage(photo:current,files:files,large:true)
                        .id(current.id).transition(motion ? .opacity:.identity)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .animation(motion ? .easeInOut(duration:0.55):nil,value:index)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:30).onEnded{g in
                if abs(g.translation.width)>abs(g.translation.height) {step(g.translation.width<0 ? 1:-1)}
            })
            VStack(spacing:6){
                Text(day.label+"  ·  \(index+1)/\(reel.photos.count)").font(.subheadline.bold()).foregroundStyle(wheat)
                if !current.caption.isEmpty {Text(current.caption).font(.system(.title3,design:.serif)).lineLimit(3).multilineTextAlignment(.center)}
            }
            playback
        }.padding().foregroundStyle(.white)
        .background(LinearGradient(colors:[pine,.black,.black,pine.opacity(0.85)],startPoint:.top,endPoint:.bottom).background(.black).ignoresSafeArea())
        .task(id:"\(index)-\(paused)-\(ended)-\(seconds)-\(scene == .active)") {
            guard !current.isMovie,!paused,!ended,scene == .active else{return}
            var interval=max(1,seconds)
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["TEST_PAUSED_REEL"]=="1" {interval=300}
            #endif
            do {try await Task.sleep(for:.seconds(interval))} catch {return}
            guard !Task.isCancelled else{return}
            if index+1<reel.photos.count {step(1)} else {ended=true}
        }
    }
}

private struct MemoryZoom:View {
    let photo:TreePhoto
    let files:AlbumFiles
    @State private var scale:CGFloat=1
    @State private var offset:CGSize = .zero
    @GestureState private var pinch:CGFloat=1
    @GestureState private var drag:CGSize = .zero
    private func limit(_ point:CGSize,_ zoom:CGFloat,_ size:CGSize)->CGSize {
        let x=size.width*(zoom-1)/2
        let y=size.height*(zoom-1)/2
        return CGSize(width:min(x,max(-x,point.width)),height:min(y,max(-y,point.height)))
    }
    var body:some View {
        GeometryReader { g in
            let factor=min(5,max(1,scale*pinch))
            let shift=CGSize(width:offset.width+drag.width,height:offset.height+drag.height)
            MemoryImage(photo:photo,files:files,large:true)
                .frame(width:g.size.width,height:g.size.height)
                .scaleEffect(factor).offset(limit(shift,factor,g.size))
                .contentShape(Rectangle())
                .gesture(MagnifyGesture().updating($pinch){v,s,_ in s=v.magnification}.onEnded{v in
                    scale=min(5,max(1,scale*v.magnification))
                    offset=limit(offset,scale,g.size)
                })
                .simultaneousGesture(DragGesture().updating($drag){v,s,_ in s=v.translation}.onEnded{v in
                    offset=limit(CGSize(width:offset.width+v.translation.width,height:offset.height+v.translation.height),scale,g.size)
                })
                .onTapGesture(count:2){scale=scale>1 ? 1:2.5;offset = .zero}
        }.clipped()
    }
}

private struct AlbumDoor:View {
    let title:String
    let icon:String
    var body:some View {
        Label(title,systemImage:icon).font(.subheadline.bold()).foregroundStyle(jadeText)
            .frame(maxWidth:.infinity,minHeight:48)
            .background(wheat.opacity(0.28),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(jadeText.opacity(0.22),lineWidth:0.8))
            .contentShape(Rectangle())
    }
}
