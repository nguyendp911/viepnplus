#if targetEnvironment(simulator)
import AVFoundation
import SwiftUI

/// Pages 140 to 145: the stories of the elders with samples in a temporary folder, for screenshots.
struct StoryProof:View {
    let page:Int
    static let pages=140..<150
    @StateObject private var kin=KinStore()
    @State private var note=""
    init(page:Int) {
        self.page=page
        StoryShelf.home=FileManager.default.temporaryDirectory.appendingPathComponent("ChuyenMau",isDirectory:true)
    }
    private static func tone(_ seconds:Double,_ url:URL)throws {
        let rate=Double(FilmMusic.rate)
        let turn:Double=2*Double.pi*220/rate
        var wave=[Float](repeating:0,count:Int(seconds*rate))
        for i in wave.indices {
            let angle:Double=turn*Double(i)
            wave[i]=Float(sin(angle))*0.3
        }
        try FilmMixer.write(wave,to:url)
    }
    private func fill() throws {
        let fm=FileManager.default
        try? fm.removeItem(at:StoryShelf.home)
        try fm.createDirectory(at:StoryShelf.voices,withIntermediateDirectories:true)
        let sample=fm.temporaryDirectory.appendingPathComponent("mau.m4a")
        try? fm.removeItem(at:sample)
        try Self.tone(1.5,sample)
        let ong=kin.graph.people[1],ba=kin.graph.people[2]
        var book=StoryBook()
        let rows:[(Kin,String?,Double,String)]=[(ba,"0.0",312,"Có mặt cả nhà, bé Vy ngồi trong lòng bà."),(ba,"1.0",428,""),(ba,"3.2",655,"Đám cưới năm 1988 ở Hội An."),(ba,"7.0",274,""),(ba,nil,96,""),(ong,"0.4",187,""),(ong,"4.0",366,"")]
        for (i,row) in rows.enumerated() {
            let file=StoryTake.name(row.0.id,Int(Date().timeIntervalSince1970)-86_400*(12+7*i))
            try fm.copyItem(at:sample,to:StoryShelf.voices.appendingPathComponent(file))
            let q=row.1.flatMap{StoryAsk.byKey[$0]}
            var take=StoryTake(file:file,person:row.0.id,key:row.1,ask:q?.text(row.0.id==ba.id ? "bà":"ông") ?? "",title:q.map{StoryAsk.fill($0.title,"bà")} ?? "",seconds:row.2)
            take.note=row.3
            take.keepsake=row.1=="7.0"
            book.takes.append(take)
        }
        try StoryShelf.write(book)
    }
    private struct Wrong:Error {let text:String}
    private func need(_ ok:Bool,_ text:String)throws {if !ok {throw Wrong(text:text)}}
    /// What happens to a recording when the app dies, and what the finished file holds.
    private func check() async->String {
        do {
            let fm=FileManager.default,ba=kin.graph.people[2],store=StoryStore.shared
            try? fm.removeItem(at:StoryShelf.home)
            let whole=fm.temporaryDirectory.appendingPathComponent("tho.aac")
            try? fm.removeItem(at:whole)
            try Self.tone(20,whole)
            let bytes=try Data(contentsOf:whole)
            let prompt=StoryBook().prompt(ba,kin.graph,week:StoryBook.week(Day.today.id))
            let draft=StoryDraft(person:ba.id,prompt:prompt)
            try draft.begin()
            try bytes.prefix(bytes.count*6/10).write(to:draft.sound)
            await store.load()
            try need(store.clips.count==1,"Không cứu được bản ghi dở: "+store.problem)
            let saved=store.clips[0]
            try need(saved.take.key==prompt?.key && saved.seconds>10 && saved.seconds<13.5,"Bản cứu dài \(saved.seconds) giây")
            try need(StoryDraft.left().isEmpty,"Bản nháp còn sót")
            let old=fm.temporaryDirectory.appendingPathComponent("Ghi âm cũ.m4a")
            try? fm.removeItem(at:old)
            try Self.tone(4,old)
            let added=try await store.bring(old,for:ba.id)
            try need(added.title=="Ghi âm cũ" && store.clips(of:ba.id).count==2,"Không nhập được tệp cũ")
            try need(StoryShelf.keepsake(of:ba.id) != nil,"Không có bản ngày giỗ")
            store.mark(saved,true)
            try need(StoryShelf.keepsake(of:ba.id)?.id==saved.id,"Sai bản ngày giỗ")
            let cover=StoryCover.picture(ba,"bà")
            try need(cover != nil,"Không vẽ được bìa")
            let list=store.clips(of:ba.id)
            let file=try await StoryExport.make(list,name:"bà",cover:cover,reads:true){_ in}
            let asset=AVURLAsset(url:file)
            let length=try await asset.load(.duration).seconds,sum=list.map(\.seconds).reduce(0,+)
            try need(length>sum+4,"Sách nói chỉ dài \(length) giây")
            let meta=try await asset.load(.commonMetadata)
            let title=try await AVMetadataItem.metadataItems(from:meta,filteredByIdentifier:.commonIdentifierTitle).first?.load(.stringValue)
            try need(title=="Chuyện bà kể","Tệp thiếu tên")
            let spoken=await StoryVoice.file(prompt?.ask ?? "") != nil
            store.remove(list[0])
            try need(store.clips.count==1,"Không xóa được")
            return String(format:"Xong. Cứu bản dở %.1f giây, sách nói %.1f giây, giọng đọc câu hỏi: ",saved.seconds,length)+(spoken ? "có":"máy này không có")
        } catch let e as Wrong {return "Lỗi: "+e.text}
        catch {return "Lỗi: \(error)"}
    }
    @ViewBuilder private var content:some View {
        if !kin.loaded {ProgressView()} else {
            let ba=kin.graph.people[2]
            switch page {
            case 140,145:StoryHome(kin:kin)
            case 141:StoryListen(person:ba.id,kin:kin)
            case 142:StoryStudio(ticket:StoryStudioTicket(person:ba,call:"bà",prompt:StoryBook().prompt(ba,kin.graph,week:StoryBook.week(Day.today.id))),pose:true)
            case 143:
                if let take=StoryStore.shared.clips.first(where:{$0.take.key=="3.2"})?.take {StoryEditor(take:take,fresh:true,again:{},close:{})} else {ProgressView()}
            default:Text(note).padding()
            }
        }
    }
    var body:some View {
        content.task {
            guard !kin.loaded else{return}
            let busy=URL.documentsDirectory.appendingPathComponent("ProofBusy")
            if page==144 {try? Data("1".utf8).write(to:busy)}
            defer{try? FileManager.default.removeItem(at:busy)}
            kin.preview()
            if page==144 {
                note=await check()
                try? Data(note.utf8).write(to:URL.documentsDirectory.appendingPathComponent("StoryReport.txt"))
                return
            }
            if page != 145 {
                do {try fill()} catch {note=error.localizedDescription}
            } else {try? FileManager.default.removeItem(at:StoryShelf.home)}
            await StoryStore.shared.load()
            if page==141,let clip=StoryStore.shared.clips(of:kin.graph.people[2].id).first {
                StoryPlayer.shared.play([clip],name:"bà",cover:nil,intro:false)
                StoryPlayer.shared.pause()
            }
        }
    }
}
#endif
