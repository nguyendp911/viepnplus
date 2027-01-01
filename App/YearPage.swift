import Photos
import SwiftUI

/// The year of the family: what happened, and a short film of its pictures.
struct FamilyYear:View {
    @EnvironmentObject private var book:Book
    @State private var year:Int
    @State private var items=[TreePhoto]()
    @State private var stories=[StoryClip]()
    @State private var story:YearStory?
    @State private var loaded=false
    @State private var home="Nhà mình"
    @State private var movie:URL?
    @State private var busy=false
    @State private var progress=0.0
    @State private var note=""
    @State private var task:Task<Void,Never>?
    private let files:AlbumFiles
    /// Until spring the year that just ended is the one people look back on.
    init(files:AlbumFiles=AlbumFiles()) {
        self.files=files
        let d=Day.today
        _year=State(initialValue:d.m<=3 ? d.y-1:d.y)
    }
    private var span:ClosedRange<Int> {YearStory.bounds(year)}
    private var told:[StoryClip] {stories.filter{span.contains(Day($0.date).id)}}
    private var years:[Int] {
        let now=Day.today.y
        var all:Set<Int>=[now,now-1,year]
        for item in items {all.insert(Day(item.day).y)}
        return all.filter{$0<=now}.sorted(by:>)
    }
    private var chosen:[TreePhoto] {
        let byID=Dictionary(items.map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        return (story?.chosen ?? []).compactMap{byID[$0.id]}
    }
    private func build() {
        story=YearStory(year:year,shots:items.map{YearStory.Shot(id:$0.id,day:$0.day,liked:$0.favorite,captioned:!$0.caption.isEmpty)},events:book.events)
    }
    private func drop() {
        if let old=movie {try? FileManager.default.removeItem(at:old)}
        movie=nil
    }
    private func run() {
        guard let story=story,!chosen.isEmpty else{return}
        let list=chosen,seconds=FilmMusic.pace(scenes:list.count+2,voice:nil),title=home.trimmingCharacters(in:.whitespaces).isEmpty ? "Nhà mình":home
        busy=true;progress=0;note="";drop()
        let first=YearCard(top:title,main:String(year),bottom:"Một năm của nhà mình").picture
        let last=YearCard(top:"Năm \(String(year))",main:"Cảm ơn",bottom:"\(story.photos) tấm ảnh, \(story.days.count) ngày nhớ, \(told.count) câu chuyện").picture
        task=Task {
            defer{busy=false}
            do {
                let silent=try await MovieWriter().make(list,files:files,title:title+" "+String(year),seconds:seconds,opening:first,closing:last){progress=$0*0.92}
                defer{try? FileManager.default.removeItem(at:silent)}
                let url=try await Task.detached(priority:.userInitiated){try await FilmMixer.add(.music,to:silent)}.value
                if Task.isCancelled {try? FileManager.default.removeItem(at:url);return}
                movie=url;note="Phim đã xong. Hãy lưu hoặc gửi trước khi rời trang.";Feel.done()
            } catch {note=Task.isCancelled ? "Đã hủy.":"Không dựng được phim. "+error.localizedDescription}
        }
    }
    private func save(_ url:URL) async {
        guard await PHPhotoLibrary.requestAuthorization(for:.addOnly) == .authorized else{note="Chưa được phép lưu vào Ảnh.";return}
        do {
            try await PHPhotoLibrary.shared().performChanges{PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL:url)}
            note="Đã lưu phim vào Ảnh."
        } catch {note=error.localizedDescription}
    }
    private func months(_ s:YearStory)->some View {
        let top=max(1,s.counts.max() ?? 1)
        return SlabSection("Ảnh theo tháng",note:s.busiest.map{"Tháng \($0) nhiều ảnh nhất, \(s.counts[$0-1]) tấm."} ?? "Chưa có ảnh nào trong năm này.") {
            HStack(alignment:.bottom,spacing:6) {
                ForEach(0..<12,id:\.self){i in
                    VStack(spacing:6) {
                        RoundedRectangle(cornerRadius:5,style:.continuous)
                            .fill(s.counts[i]==0 ? AnyShapeStyle(Porcelain.well):AnyShapeStyle(LinearGradient(colors:[Porcelain.live.opacity(0.8),Porcelain.live],startPoint:.top,endPoint:.bottom)))
                            .frame(height:max(7,96*CGFloat(s.counts[i])/CGFloat(top)))
                        Text(String(i+1)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Porcelain.quiet)
                    }.frame(maxWidth:.infinity).accessibilityElement(children:.ignore).accessibilityLabel("Tháng \(i+1), \(s.counts[i]) ảnh")
                }
            }.frame(height:122,alignment:.bottom)
        }
    }
    private func film(_ s:YearStory)->some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Phim của năm").font(titleFace(21))
            if let url=movie {
                AlbumPlayer(url:url).frame(height:430).id(url).clipShape(RoundedRectangle(cornerRadius:18,style:.continuous))
                Button("Lưu vào Ảnh"){Task{await save(url)}}.buttonStyle(SolidAction())
                ShareLink(item:url){Label("Gửi phim cho cả nhà",systemImage:"paperplane.fill")}.buttonStyle(SoftAction(wide:true))
            }
            if s.chosen.isEmpty {
                EmptyHint(art:"WorldCinema",title:"Chưa có ảnh để dựng phim",note:"Thêm ảnh của năm \(String(year)) vào Album, ưu tiên những tấm có chú thích.")
                NavigationLink("Mở Album"){AlbumTimeline()}.buttonStyle(SolidAction())
            } else {
                if movie==nil {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:4),spacing:8) {
                        ForEach(chosen){p in
                            Color.clear.aspectRatio(0.8,contentMode:.fit).overlay {MemoryImage(photo:p,files:files).allowsHitTesting(false)}
                                .clipShape(RoundedRectangle(cornerRadius:11,style:.continuous))
                                .overlay(alignment:.bottomLeading){Text("T\(Day(p.day).m)").font(.caption2.bold()).foregroundStyle(.white).padding(.horizontal,6).padding(.vertical,3).background(.black.opacity(0.5),in:Capsule()).padding(4)}
                                .accessibilityLabel("Ảnh ngày "+Day(p.day).label)
                        }
                    }
                }
                TextField("Tên gia đình",text:$home).accessibilityIdentifier("year.home").disabled(busy)
                if busy {
                    HStack {Text("Đang dựng phim").font(.headline);Spacer();Text("\(Int(progress*100))%").font(.headline).monospacedDigit()}
                    PartBar(part:progress)
                    Button("Hủy"){task?.cancel()}.buttonStyle(SoftAction(tone:.red,wide:true))
                } else {
                    Button(movie==nil ? "Dựng phim":"Dựng lại",systemImage:"film.fill",action:run).buttonStyle(SolidAction()).accessibilityIdentifier("year.film")
                }
                Text("ViePN chia đều các tháng, chọn trước ảnh bạn yêu thích hoặc có chú thích, rồi ghép với nhạc đàn tranh.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
            if !note.isEmpty {Notice(note)}
        }.tile(16)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                ToolHero("WorldCinema","Năm \(String(year)) của nhà mình","Nhìn lại một năm qua ảnh, ngày nhớ và chuyện ông bà kể.") {
                    HStack(spacing:9) {
                        FigureTile(value:String(story?.photos ?? 0),caption:"Tấm ảnh",icon:"photo.fill")
                        FigureTile(value:String(story?.days.count ?? 0),caption:"Ngày nhớ",icon:"heart.fill")
                        FigureTile(value:String(told.count),caption:"Chuyện kể",icon:"waveform")
                    }
                }
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(years,id:\.self){y in
                            Button {task?.cancel();drop();note="";year=y;Feel.tick()} label:{
                                Text(String(y)).font(.headline).monospacedDigit().foregroundStyle(year==y ? Color.white:jadeText).padding(.horizontal,16).frame(minHeight:38).keyFace(year==y,radius:19)
                            }.buttonStyle(PressDepth()).accessibilityAddTraits(year==y ? .isSelected:[])
                        }
                    }.padding(.horizontal,2).padding(.bottom,3)
                }
                if let s=story,loaded {
                    film(s)
                    months(s)
                    if !s.days.isEmpty {
                        SlabSection("Ngày nhớ trong năm") {
                            ForEach(Array(s.days.prefix(12).enumerated()),id:\.offset){i,d in
                                DateLine(day:Day(d.day),title:d.title,detail:weekdays[Day(d.day).week]+", âm "+Day(d.day).lunar)
                                if i<min(12,s.days.count)-1 {Divider()}
                            }
                        }
                    }
                    if s.done>0 {
                        HStack(spacing:13) {
                            PrintMark("Medal",56)
                            VStack(alignment:.leading,spacing:3) {
                                Text("\(s.done) việc đã xong").font(titleFace(20))
                                Text("Đánh dấu trong Kế hoạch suốt năm \(String(year)).").font(.subheadline).foregroundStyle(Porcelain.quiet)
                            }
                            Spacer(minLength:0)
                        }.tile(15)
                    }
                    if !told.isEmpty {
                        SlabSection("Chuyện đã kể") {
                            ForEach(told.prefix(8)){c in
                                HStack {
                                    Label(c.title,systemImage:"waveform").lineLimit(1)
                                    Spacer(minLength:8)
                                    Text(String(format:"%d:%02d",Int(c.seconds)/60,Int(c.seconds)%60)).monospacedDigit().foregroundStyle(Porcelain.quiet)
                                }.font(.subheadline).frame(minHeight:30)
                            }
                        }
                    }
                } else {ProgressView().frame(maxWidth:.infinity,minHeight:160)}
            }.pageEdge()
        }.scrollDismissesKeyboard(.interactively).paper().pageTitle("Năm của nhà mình")
        .task {
            do {items=try await files.list().0} catch {note="Chưa đọc được Album. "+error.localizedDescription}
            if let shelf=try? StoryShelf.read() {stories=StoryShelf.all(shelf)}
            build();loaded=true
        }
        .onChange(of:year){build()}
        .onChange(of:book.events){build()}
        .onDisappear {task?.cancel()}
    }
}
/// First and last picture of the film.
struct YearCard:View {
    let top:String
    let main:String
    let bottom:String
    private let gold=Color(red:1,green:0.86,blue:0.56)
    var body:some View {
        VStack(spacing:14) {
            Text(top).font(.system(size:22,weight:.semibold,design:.serif)).foregroundStyle(.white)
            Text(main).font(.system(size:84,weight:.bold,design:.serif)).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.5)
            Rectangle().fill(gold.opacity(0.6)).frame(width:60,height:1.2)
            Text(bottom).font(.system(size:17,weight:.medium,design:.serif)).foregroundStyle(.white.opacity(0.92))
        }.multilineTextAlignment(.center).padding(30).frame(width:360,height:640)
            .background(alignment:.topTrailing) {Image("TetApricot").resizable().scaledToFit().frame(width:300).offset(x:6,y:-4)}
            .background(LinearGradient(colors:[Color(red:0.05,green:0.33,blue:0.30),Color(red:0.02,green:0.14,blue:0.15)],startPoint:.top,endPoint:.bottom)).clipped()
    }
    @MainActor var picture:UIImage? {
        let r=ImageRenderer(content:self)
        r.scale=2
        return r.uiImage
    }
}
