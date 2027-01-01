import CoreTransferable
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The private folder of the family books: funds, graves, papers, children, trays. One JSON each, pictures beside them.
enum HomeFiles {
    /// Changed only by the screenshot pages, which keep their samples in a temporary folder.
    nonisolated(unsafe) static var home=URL.applicationSupportDirectory.appendingPathComponent("NepNha",isDirectory:true)
    static func picture(_ id:UUID)->URL {home.appendingPathComponent(id.uuidString+".jpg")}
    private static func ready()throws {
        try FileManager.default.createDirectory(at:home,withIntermediateDirectories:true,attributes:[.protectionKey:FileProtectionType.complete])
    }
    static func read<Value:ShelfValue>(_ type:Value.Type,from url:URL?=nil)throws->Value {
        let file=url ?? home.appendingPathComponent(Value.file)
        guard FileManager.default.fileExists(atPath:file.path) else{return Value()}
        let value=try JSONDecoder().decode(Value.self,from:Data(contentsOf:file))
        guard value.valid else{throw CocoaError(.fileReadCorruptFile)}
        return value
    }
    static func write<Value:ShelfValue>(_ value:Value)throws {
        try ready()
        try JSONEncoder().encode(value).write(to:home.appendingPathComponent(Value.file),options:[.atomic,.completeFileProtection])
    }
    /// Joins what a backup holds to what the phone has.
    static func join<Value:ShelfValue>(_ type:Value.Type,_ url:URL)throws {
        try write(read(type).adding(read(type,from:url)))
    }
    static func small(_ source:CGImageSource,_ most:Int)->UIImage? {
        let options:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:most]
        return CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary).map{UIImage(cgImage:$0)}
    }
    static func keep(_ data:Data,most:Int=2000)throws->UUID {
        guard let source=CGImageSourceCreateWithData(data as CFData,nil),let jpeg=small(source,most)?.jpegData(compressionQuality:0.84) else{throw CocoaError(.fileReadCorruptFile)}
        try ready()
        let id=UUID()
        try jpeg.write(to:picture(id),options:[.atomic,.completeFileProtection])
        return id
    }
    static func remove(_ ids:[UUID]) {for id in ids {try? FileManager.default.removeItem(at:picture(id))}}
    static func image(_ id:UUID,_ most:Int)->UIImage? {
        CGImageSourceCreateWithURL(picture(id) as CFURL,nil).flatMap{small($0,most)}
    }
}

/// Reads and writes one of the books. A file that could not be read is never written over.
@MainActor final class ShelfStore<Value:ShelfValue>:ObservableObject {
    @Published private(set) var value=Value()
    @Published var problem=""
    private(set) var readable=false
    /// The sample of the screenshots stays in memory.
    private let sample:Bool
    init(_ given:Value?=nil) {
        sample=given != nil
        if let given=given {value=given;readable=true} else {load()}
    }
    func load() {
        guard !sample else{return}
        do {value=try HomeFiles.read(Value.self);readable=true;problem=""}
        catch {readable=false;problem="Chưa đọc được dữ liệu. Bản gốc vẫn được giữ. Hãy mở lại trang này sau khi mở khóa máy."}
    }
    @discardableResult func edit(_ change:(inout Value)->Void)->Bool {
        if !readable {load()}
        guard readable else{return false}
        var next=value
        change(&next)
        guard next != value else{return true}
        guard next.valid else{problem="Có số liệu chưa hợp lệ, hãy xem lại.";return false}
        do {
            if !sample {try HomeFiles.write(next)}
            value=next;problem=""
            return true
        } catch {problem="Chưa lưu được. "+error.localizedDescription;return false}
    }
}

/// A picture of the private folder, read small and off the main thread.
struct HomePicture:View {
    let id:UUID
    var pixels=600
    var whole=false
    @State private var image:UIImage?
    @State private var missing=false
    var body:some View {
        ZStack {
            if let image=image {Image(uiImage:image).resizable().aspectRatio(contentMode:whole ? .fit:.fill)}
            else if missing {Image(systemName:"photo").font(.title2).foregroundStyle(Porcelain.quiet)}
            else {Porcelain.well}
        }.task(id:id) {
            let key=id,most=pixels
            let found=await Task.detached(priority:.userInitiated){HomeFiles.image(key,most)}.value
            guard !Task.isCancelled else{return}
            image=found;missing=found==nil
        }
    }
}
/// Square picture with round corners, as large as its column.
struct HomeThumb:View {
    let id:UUID
    var ratio:CGFloat=1
    var radius:CGFloat=14
    var body:some View {
        Color.clear.aspectRatio(ratio,contentMode:.fit).overlay {HomePicture(id:id).allowsHitTesting(false)}
            .clipShape(RoundedRectangle(cornerRadius:radius,style:.continuous))
            .slab(in:RoundedRectangle(cornerRadius:radius,style:.continuous),depth:3.5,soft:false).contentShape(Rectangle())
    }
}
/// One picture, as large as the phone.
struct PictureLook:View {
    let id:UUID
    let title:String
    var remove:(()->Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var asking=false
    var body:some View {
        NavigationStack {
            HomePicture(id:id,pixels:2000,whole:true).frame(maxWidth:.infinity,maxHeight:.infinity).padding(10)
                .paper().pageTitle(title)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}}
                    ToolbarItem(placement:.primaryAction){ShareLink(item:HomeFiles.picture(id)){Label("Gửi ảnh",systemImage:"square.and.arrow.up")}}
                    if remove != nil {ToolbarItem(placement:.destructiveAction){Button("Xóa ảnh",systemImage:"trash",role:.destructive){asking=true}}}
                }
                .confirmationDialog("Xóa ảnh này? Ảnh gốc trong thư viện của máy vẫn còn.",isPresented:$asking,titleVisibility:.visible) {
                    Button("Xóa ảnh",role:.destructive){remove?();dismiss()}
                }
        }
    }
}
/// Row of pictures of one entry with a key to add more.
struct HomePictures:View {
    @Binding var ids:[UUID]
    let limit:Int
    let title:String
    @State private var picks=[PhotosPickerItem]()
    @State private var open:UUID?
    @State private var busy=false
    @State private var problem=""
    /// Files are only thrown away by the page that saves the entry.
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10) {
                ForEach(ids,id:\.self){id in
                    Button {open=id} label:{HomeThumb(id:id)}.buttonStyle(PressDepth()).accessibilityLabel("Xem ảnh của "+title)
                }
                if ids.count<limit {
                    PhotosPicker(selection:$picks,maxSelectionCount:limit-ids.count,matching:.images) {
                        Color.clear.aspectRatio(1,contentMode:.fit).overlay {
                            if busy {ProgressView()} else {
                                VStack(spacing:5) {Image(systemName:"photo.badge.plus").font(.title2);Text("Thêm ảnh").font(.footnote.weight(.semibold))}.foregroundStyle(jadeText)
                            }
                        }.slab(in:RoundedRectangle(cornerRadius:14,style:.continuous),depth:3.5,soft:false).contentShape(Rectangle())
                    }.buttonStyle(PressDepth()).disabled(busy)
                }
            }
            if !problem.isEmpty {Notice(problem,warning:true)}
        }
        .onChange(of:picks){_,list in
            guard !list.isEmpty else{return}
            busy=true;problem=""
            Task {
                defer{busy=false;picks=[]}
                for item in list {
                    do {
                        guard let data=try await item.loadTransferable(type:Data.self) else{throw CocoaError(.fileReadUnknown)}
                        let id=try await Task.detached(priority:.userInitiated){try HomeFiles.keep(data)}.value
                        if ids.count<limit {ids.append(id)}
                    } catch {problem="Có ảnh chưa đọc được. Hãy thử ảnh khác."}
                }
            }
        }
        .sheet(item:Binding(get:{open.map(PictureID.init)},set:{open=$0?.id})){p in PictureLook(id:p.id,title:title){ids.removeAll{$0==p.id}}}
    }
}
struct PictureID:Identifiable {
    let id:UUID
    init(_ id:UUID){self.id=id}
}

/// A view turned into a picture when somebody really sends it.
struct SheetPicture:Transferable {
    let make:@MainActor @Sendable ()throws->Data
    static var transferRepresentation:some TransferRepresentation {
        DataRepresentation(exportedContentType:.jpeg){item in try await item.make()}.suggestedFileName("ViePN.jpg")
    }
    @MainActor static func jpeg<Page:View>(_ page:Page,scale:CGFloat=3)throws->Data {
        let renderer=ImageRenderer(content:page.environment(\.colorScheme,.light))
        renderer.scale=scale
        renderer.isOpaque=true
        guard let data=renderer.uiImage?.jpegData(compressionQuality:0.9) else{throw CocoaError(.fileWriteUnknown)}
        return data
    }
}
/// Somebody of the family tree, chosen in a sheet.
struct KinSheet:View {
    let title:String
    let people:[Kin]
    let choose:(Kin)->Void
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            Group {
                if people.isEmpty {
                    ScrollView {EmptyHint(art:"MemoryTree",title:"Chưa có ai để chọn",note:"Thêm người thân trong Khám phá, mục Gia phả, rồi quay lại đây.").tile().pageEdge()}.paper().pageTitle(title)
                } else {KinChooser(people:people,title:title,choose:choose)}
            }.toolbar{ToolbarItem(placement:.cancellationAction){Button("Hủy"){dismiss()}}}
        }
    }
}
/// A line with a round tick in front.
struct TickLine:View {
    let title:String
    var note=""
    let on:Bool
    let tap:()->Void
    var body:some View {
        Button {tap();Feel.tick()} label:{
            HStack(spacing:12) {
                Image(systemName:on ? "checkmark.circle.fill":"circle").font(.title2).foregroundStyle(on ? Porcelain.live:Porcelain.quiet)
                Text(title).strikethrough(on).foregroundStyle(on ? Porcelain.quiet:Color.primary).multilineTextAlignment(.leading)
                Spacer(minLength:6)
                if !note.isEmpty {Text(note).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(on ? Porcelain.quiet:jadeText)}
            }.frame(minHeight:34).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
    }
}
/// "còn 36 ngày", "hôm nay".
func daysAway(_ id:Int)->String {
    let n=id-Day.today.id
    return n==0 ? "hôm nay":n==1 ? "ngày mai":n>0 ? "còn \(n) ngày":n == -1 ? "hôm qua":"\(-n) ngày trước"
}
