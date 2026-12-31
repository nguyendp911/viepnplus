import SwiftUI
import Photos
import PhotosUI

enum PawWallpaper {
    static func pair(_ kind:Int)->[URL] {
        ["jpg","mov"].compactMap {Bundle.main.url(forResource:"PawWake\(kind)",withExtension:$0)}
    }
    static func read(_ kind:Int) async -> PHLivePhoto? {
        let files=pair(kind)
        return files.count==2 ? await load(files):nil
    }
    static func load(_ files:[URL]) async -> PHLivePhoto? {
        await withCheckedContinuation { result in
            PHLivePhoto.request(withResourceFileURLs:files,placeholderImage:nil,targetSize:.zero,contentMode:.aspectFit){photo,info in
                if (info[PHLivePhotoInfoIsDegradedKey] as? Bool)==true {return}
                result.resume(returning:photo)
            }
        }
    }
}
private struct PawPlayback:UIViewRepresentable {
    let photo:PHLivePhoto
    let replay:Int
    class Coordinator {var played = -1}
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeUIView(context:Context)->PHLivePhotoView {
        let view=PHLivePhotoView()
        view.contentMode = .scaleAspectFill
        view.isMuted=true
        view.livePhoto=photo
        return view
    }
    func updateUIView(_ view:PHLivePhotoView,context:Context){
        if context.coordinator.played != replay {
            context.coordinator.played=replay
            view.stopPlayback()
            if replay>0 {view.startPlayback(with:.full)}
        }
    }
    static func dismantleUIView(_ view:PHLivePhotoView,coordinator:Coordinator){view.stopPlayback()}
}

struct PawWallpaperPanel:View {
    let kind:Int
    @State private var preview:PHLivePhoto?
    @State private var notice=""
    @State private var replay=0
    @State private var saving=false
    @State private var saved=false
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Label("Hình nền khi bật màn hình",systemImage:"livephoto").font(.headline)
            HStack(spacing:14){
                if let preview=preview {
                    PawPlayback(photo:preview,replay:replay)
                        .frame(width:104,height:225).clipShape(RoundedRectangle(cornerRadius:16))
                }
                VStack(alignment:.leading,spacing:12){
                    Text("Bé chạy đến, nhảy lên rồi vẫy chào.").font(.subheadline)
                    Button {replay+=1} label:{Label("Phát thử",systemImage:"play.fill")}
                        .buttonStyle(SoftAction(wide:true)).disabled(preview==nil)
                    Button {Task {await save()}} label:{Text(saved ? "Đã lưu":(saving ? "Đang lưu…":"Lưu Live Photo"))}
                        .buttonStyle(SolidAction()).disabled(preview==nil || saving || saved)
                    if !notice.isEmpty {Text(notice).font(.caption)}
                }
            }
            Text("Cài đặt → Hình nền → Thêm hình nền mới → Ảnh. Chọn ảnh vừa lưu và bật nút Live Photo ở góc dưới bên trái. Nếu iOS báo không hỗ trợ chuyển động, ảnh này chỉ dùng được làm nền tĩnh trên máy bạn.").font(.footnote).foregroundStyle(Porcelain.quiet)
        }.task {
            preview=await PawWallpaper.read(kind)
            if preview==nil {notice="Máy không nhận được Live Photo của bé."}
        }
    }
    @MainActor private func save() async {
        guard !saving && !saved,preview != nil else{return}
        saving=true
        defer{saving=false}
        let files=PawWallpaper.pair(kind)
        guard files.count==2 else{return}
        let permission=await PHPhotoLibrary.requestAuthorization(for:.addOnly)
        guard permission == .authorized || permission == .limited else {
            notice="Cho phép ViePN Plus thêm ảnh trong Cài đặt để lưu."
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let req=PHAssetCreationRequest.forAsset()
                req.addResource(with:.photo,fileURL:files[0],options:nil)
                req.addResource(with:.pairedVideo,fileURL:files[1],options:nil)
            }
            saved=true
            notice="Đã lưu trong Ảnh."
        } catch {notice=error.localizedDescription}
    }
}
