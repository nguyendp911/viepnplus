import SwiftUI
import AVFoundation

@MainActor private final class KoreanReader:NSObject,ObservableObject,AVSpeechSynthesizerDelegate {
    @Published private(set) var speaking:String?
    @Published var missing=false
    private let speech=AVSpeechSynthesizer()
    private var current:ObjectIdentifier?
    override init() {
        super.init()
        speech.usesApplicationAudioSession=false
        speech.delegate=self
    }
    func play(_ phrase:KoreanPhrase,slow:Bool) {
        let same=speaking==phrase.id
        stop()
        guard !same else{return}
        guard let voice=AVSpeechSynthesisVoice(language:"ko-KR"),voice.language.hasPrefix("ko") else{missing=true;return}
        let utterance=AVSpeechUtterance(string:phrase.hangul)
        utterance.voice=voice
        utterance.rate=AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.70:1)
        current=ObjectIdentifier(utterance)
        speaking=phrase.id
        speech.speak(utterance)
    }
    func stop(){
        current=nil
        speaking=nil
        speech.stopSpeaking(at:.immediate)
    }
    nonisolated private func ended(_ item:AVSpeechUtterance) {
        let id=ObjectIdentifier(item)
        Task { @MainActor [weak self] in
            guard let self=self,self.current==id else{return}
            self.current=nil
            self.speaking=nil
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didFinish utterance:AVSpeechUtterance){ended(utterance)}
    nonisolated func speechSynthesizer(_ synthesizer:AVSpeechSynthesizer,didCancel utterance:AVSpeechUtterance){ended(utterance)}
}

private struct KoreanText:View {
    let phrase:KoreanPhrase
    var onDark=true
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Text(phrase.hangul).font(.title3.weight(.semibold))
                .foregroundStyle(onDark ? Color.white:Color.primary)
                .environment(\.locale,Locale(identifier:"ko_KR"))
                .accessibilityIdentifier("korean.hangul")
            Text(phrase.reading).font(.footnote.italic())
                .foregroundStyle(onDark ? wheat:Color.secondary)
            Text(phrase.translation).font(.subheadline)
                .foregroundStyle(onDark ? .white.opacity(0.96):Color.primary)
        }.frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
    }
}

private struct KoreanPlay:View {
    @ObservedObject var reader:KoreanReader
    let phrase:KoreanPhrase
    let slow:Bool
    var body:some View {
        let active=reader.speaking==phrase.id
        Button {reader.play(phrase,slow:slow)} label:{
            Image(systemName:active ? "stop.fill":"speaker.wave.2.fill")
                .font(.body.bold()).foregroundStyle(pine).frame(width:43,height:43)
                .background(wheat,in:Circle()).contentShape(Circle())
        }.buttonStyle(.plain).accessibilityLabel(active ? "Dừng đọc":"Nghe tiếng Hàn")
         .accessibilityIdentifier("korean.play")
    }
}

private struct KoreanVoiceNotice:ViewModifier {
    @ObservedObject var reader:KoreanReader
    func body(content:Content)->some View {
        content.alert("Thiếu giọng đọc tiếng Hàn",isPresented:$reader.missing){
            Button("Đóng",role:.cancel){}
        }message:{
            Text("Hãy tải giọng tiếng Hàn trong phần giọng đọc của Trợ năng trên iPhone rồi thử lại.")
        }
    }
}

struct KoreanDaily:View {
    let day:Day
    var onDark=true
    @StateObject private var reader=KoreanReader()
    @AppStorage("korean.slow") private var slow=false
    @AppStorage("korean.favorites") private var favorites=""
    @State private var showing=false
    @Environment(\.scenePhase) private var phase
    private var accent:Color {onDark ? wheat:jadeText}
    private var plain:Color {onDark ? .white:.primary}
    private var saved:Set<String> {Set(favorites.split(separator:"\n").map(String.init))}
    private func toggle(_ phrase:KoreanPhrase){
        var items=saved
        if !items.insert(phrase.id).inserted {items.remove(phrase.id)}
        favorites=items.sorted().joined(separator:"\n")
    }
    var body:some View {
        let phrase=KoreanPhrase.forDay(day)
        let marked=saved.contains(phrase.id)
        VStack(alignment:.leading,spacing:0) {
            if onDark {Rectangle().fill(.white.opacity(0.22)).frame(height:1)}
            HStack(spacing:0) {
                Button {reader.stop();showing=true} label:{
                    HStack(spacing:6){
                        Image(systemName:"book.fill")
                        Text("Tiếng Hàn").bold()
                        Text("· "+phrase.topic).lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName:"chevron.right").font(.caption2.bold())
                    }.frame(minHeight:42).contentShape(Rectangle())
                }.foregroundStyle(accent).accessibilityIdentifier("korean.library")
                Spacer(minLength:0)
                Button {reader.stop();slow.toggle()} label:{
                    Text(slow ? "0,7×":"1×").font(.caption.monospacedDigit().bold())
                        .frame(minWidth:41,minHeight:25).background(plain.opacity(onDark ? 0.14:0.08),in:Capsule())
                        .frame(minWidth:46,minHeight:42).contentShape(Rectangle())
                }.accessibilityLabel(slow ? "Nghe chậm":"Tốc độ thường")
                .accessibilityIdentifier("korean.speed")
                Button {toggle(phrase)} label:{
                    Image(systemName:marked ? "bookmark.fill":"bookmark")
                        .font(.body).foregroundStyle(marked ? accent:plain)
                        .frame(width:38,height:42).contentShape(Rectangle())
                }.accessibilityLabel(marked ? "Bỏ lưu câu":"Lưu câu")
                 .accessibilityIdentifier("korean.bookmark")
            }.font(.caption).buttonStyle(.plain)
            HStack(alignment:.center,spacing:10){
                KoreanText(phrase:phrase,onDark:onDark)
                KoreanPlay(reader:reader,phrase:phrase,slow:slow)
            }
        }
        .onChange(of:day.id){_,_ in reader.stop()}
        .onChange(of:phase){_,p in if p != .active {reader.stop()}}
        .onDisappear{reader.stop()}
        .modifier(KoreanVoiceNotice(reader:reader))
        .sheet(isPresented:$showing){
            KoreanReview(day:day,raw:$favorites,slow:$slow)
        }
    }
}

struct KoreanReview:View {
    let day:Day
    @Binding var raw:String
    @Binding var slow:Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @StateObject private var reader=KoreanReader()
    @State private var filter=0
    @State private var query=""
    var body:some View {
        let marked=Set(raw.split(separator:"\n").map(String.init))
        let recent=(0..<14).map{KoreanPhrase.forDay(Day(day.id-$0))}
        let list=(filter==0 ? recent:KoreanPhrase.all).filter{
            (filter != 1 || marked.contains($0.id)) && $0.matches(query)
        }
        NavigationStack {
            VStack(spacing:8){
                Picker("Danh sách",selection:$filter){
                    Text("14 ngày").tag(0)
                    Text("Đã lưu").tag(1)
                    Text("Tất cả").tag(2)
                }.pickerStyle(.segmented).padding(.horizontal)
                Toggle("Nghe chậm",isOn:$slow).font(.subheadline).padding(.horizontal).tint(pine)
                List {
                    if list.isEmpty {
                        ContentUnavailableView("Chưa có câu phù hợp",systemImage:"bookmark",description:Text("Chạm dấu trang để lưu câu muốn ôn lại."))
                    }
                    ForEach(list){item in
                        let saved=marked.contains(item.id)
                        VStack(alignment:.leading,spacing:4){
                            HStack {
                                Text(item.topic).font(.caption.bold()).foregroundStyle(.secondary)
                                Spacer()
                                Button {
                                    var next=marked
                                    if saved {next.remove(item.id)} else {next.insert(item.id)}
                                    raw=next.sorted().joined(separator:"\n")
                                } label:{
                                    Image(systemName:saved ? "bookmark.fill":"bookmark")
                                        .frame(width:43,height:40).contentShape(Rectangle())
                                }.buttonStyle(.plain).foregroundStyle(vermilion)
                                .accessibilityLabel(saved ? "Bỏ lưu câu":"Lưu câu")
                            }
                            HStack(spacing:8){
                                KoreanText(phrase:item,onDark:false)
                                KoreanPlay(reader:reader,phrase:item,slow:slow)
                            }
                        }.padding(.bottom,6)
                    }
                }.listStyle(.plain)
            }.navigationTitle("Tiếng Hàn mỗi ngày").navigationBarTitleDisplayMode(.inline)
            .toolbar{Button("Đóng"){dismiss()}}
            .searchable(text:$query,prompt:"Tiếng Hàn, phiên âm, nghĩa tiếng Việt")
            .onChange(of:slow){_,_ in reader.stop()}
            .onChange(of:filter){_,_ in reader.stop()}
            .onChange(of:phase){_,value in if value != .active {reader.stop()}}
            .onDisappear{reader.stop()}
            .modifier(KoreanVoiceNotice(reader:reader))
        }
    }
}
