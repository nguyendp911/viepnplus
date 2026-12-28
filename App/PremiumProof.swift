#if targetEnvironment(simulator)
import SwiftUI
import AVFoundation

struct FilmProof:View {
    @State private var url:URL?
    @State private var issue=""
    var body:some View {
        VStack {
            if let url=url {AlbumPlayer(url:url,slideshow:true,playing:true)}
            else {ProgressView();Text(issue)}
        }.task{
            let folder=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            let files=AlbumFiles(root:folder)
            do {
                let data=UIImage(named:"Brocade")!.jpegData(compressionQuality:0.85)!
                let pic=try await files.add(data,caption:"Mùa vàng")
                let video=try await files.addMovie(Bundle.main.url(forResource:"PawWake0",withExtension:"mov")!)
                let silent=try await MovieWriter().make([pic,video],files:files,title:"Kỷ niệm của tôi"){_ in}
                let path=try await FilmMixer.add(.music,to:silent)
                let heard=try await AVURLAsset(url:path).loadTracks(withMediaType:.audio)
                guard let tune=heard.first,try await tune.load(.timeRange).duration.seconds>3.8 else{throw CocoaError(.fileReadCorruptFile)}
                let asset=AVURLAsset(url:path)
                let duration=try await asset.load(.duration).seconds
                let tracks=try await asset.loadTracks(withMediaType:.video)
                guard duration>3.9,let track=tracks.first else{throw CocoaError(.fileReadUnknown)}
                let size=try await track.load(.naturalSize)
                precondition(size.width==720 && size.height==1280)
                let frame=AVAssetImageGenerator(asset:asset)
                _=try await frame.image(at:CMTime(seconds:2.5,preferredTimescale:600))
                url=path
                try FileManager.default.copyItem(at:path,to:URL.documentsDirectory.appendingPathComponent("ViePN-Movie.mp4"))
                try Data([1]).write(to:URL.documentsDirectory.appendingPathComponent("FilmOK"))
            } catch {
                issue=error.localizedDescription
                try? Data(issue.utf8).write(to:URL.documentsDirectory.appendingPathComponent("FilmError"))
            }
        }
    }
}
struct VillageProof:View {
    var body:some View {
        let folks=(0..<4).map{AtelierPerson(id:UUID(),name:"Người thân",face:$0+3)}
        VillageScene(house:true,people:folks,night:false,wet:false,festival:false,score:0,flowers:0,pet:0,art:nil,running:true,walk:false,choose:{_ in})
            .frame(height:420).background(pine)
    }
}
#endif
