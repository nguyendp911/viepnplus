import SwiftUI
import PhotosUI

/// Family pictures behind the lock screen calendar, one for each day in turn. They stay on this phone.
enum LockPhotos {
    static let key="posterPhotos"
    static let most=12
    static var folder:URL {URL.applicationSupportDirectory.appendingPathComponent("LockPhotos",isDirectory:true)}
    private static let memory:NSCache<NSURL,UIImage> = {let c=NSCache<NSURL,UIImage>();c.countLimit=3;return c}()
    static func files()->[URL] {
        ((try? FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)) ?? [])
            .filter{$0.pathExtension=="jpg"}.sorted{$0.lastPathComponent<$1.lastPathComponent}
    }
    static func pick(_ day:Day)->UIImage? {
        let list=files()
        guard !list.isEmpty else{return nil}
        let url=list[((day.id%list.count)+list.count)%list.count]
        if let kept=memory.object(forKey:url as NSURL) {return kept}
        guard let photo=UIImage(contentsOfFile:url.path) else{return nil}
        memory.setObject(photo,forKey:url as NSURL)
        return photo
    }
    static func add(_ data:Data) throws {
        guard let photo=UIImage(data:data),let small=photo.preparingThumbnail(of:fit(photo.size,2400)),let jpeg=small.jpegData(compressionQuality:0.86) else{throw CocoaError(.fileReadCorruptFile)}
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let name=String(format:"%.0f-",Date().timeIntervalSince1970*1000)+String(UUID().uuidString.prefix(4))+".jpg"
        // The nightly shortcut may run while the phone is locked.
        try jpeg.write(to:folder.appendingPathComponent(name),options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
    }
    static func remove(_ url:URL) {
        memory.removeObject(forKey:url as NSURL)
        try? FileManager.default.removeItem(at:url)
    }
    static func fit(_ size:CGSize,_ longest:CGFloat)->CGSize {
        let k=min(1,longest/max(1,max(size.width,size.height)))
        return CGSize(width:max(1,size.width*k),height:max(1,size.height*k))
    }
}
/// The row in the lock screen studio where the pictures are chosen.
struct LockPhotoRow:View {
    @AppStorage(LockPhotos.key) private var on=false
    @State private var files=[URL]()
    @State private var picked=[PhotosPickerItem]()
    @State private var busy=false
    @State private var status=""
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Toggle(isOn:$on) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Ảnh của gia đình").font(.headline)
                    Text(files.isEmpty ? "Chọn tối đa \(LockPhotos.most) ảnh, mỗi ngày một ảnh":"\(files.count) ảnh, mỗi ngày đổi một ảnh").font(.footnote).foregroundStyle(.secondary)
                }
            }.disabled(files.isEmpty).accessibilityIdentifier("lock.photos")
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:9) {
                    if files.count<LockPhotos.most {
                        PhotosPicker(selection:$picked,maxSelectionCount:LockPhotos.most-files.count,matching:.images) {
                            Image(systemName:busy ? "hourglass":"plus").font(.title3.weight(.semibold)).foregroundStyle(jadeText)
                                .frame(width:58,height:92).background(jadeText.opacity(0.11),in:RoundedRectangle(cornerRadius:12,style:.continuous))
                        }.disabled(busy).accessibilityLabel("Thêm ảnh")
                    }
                    ForEach(files,id:\.self) {url in Leaf(url:url) {
                        LockPhotos.remove(url)
                        files=LockPhotos.files()
                        if files.isEmpty {on=false}
                    }}
                }.padding(.vertical,2)
            }
            if !status.isEmpty {Notice(status,warning:true)}
        }.tile()
        .onAppear {files=LockPhotos.files();if files.isEmpty {on=false}}
        .onChange(of:picked) {_,list in
            guard !list.isEmpty else{return}
            Task {await take(list)}
        }
    }
    private func take(_ list:[PhotosPickerItem]) async {
        busy=true
        var missed=0
        for item in list {
            if let data=try? await item.loadTransferable(type:Data.self),(try? LockPhotos.add(data)) != nil {continue}
            missed+=1
        }
        picked=[]
        files=LockPhotos.files()
        if !files.isEmpty {on=true}
        status=missed>0 ? "Không đọc được \(missed) ảnh.":""
        busy=false
    }
    private struct Leaf:View {
        let url:URL
        let remove:()->Void
        @State private var small:UIImage?
        var body:some View {
            ZStack(alignment:.topTrailing) {
                Color.gray.opacity(0.18).overlay {if let small=small {Image(uiImage:small).resizable().scaledToFill()}}
                    .frame(width:58,height:92).clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
                Button(action:remove) {
                    Image(systemName:"xmark.circle.fill").font(.title3).symbolRenderingMode(.palette).foregroundStyle(.white,.black.opacity(0.6)).frame(width:34,height:34)
                }.buttonStyle(.plain).accessibilityLabel("Bỏ ảnh")
            }.task {
                guard let photo=UIImage(contentsOfFile:url.path) else{return}
                small=await photo.byPreparingThumbnail(ofSize:LockPhotos.fit(photo.size,360))
            }
        }
    }
}
