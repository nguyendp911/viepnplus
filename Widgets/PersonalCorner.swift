import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

struct IslandClock:Widget {
    var body:some WidgetConfiguration {
        ActivityConfiguration(for:CountdownAttributes.self) { c in
            LiveCountdown(title:c.attributes.title,begin:c.attributes.begin,end:c.state.end,over:c.isStale || c.state.end<=Date())
                .activityBackgroundTint(LiveCountdown.base).activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string:"viepn://agenda/list"))
        } dynamicIsland: { c in
            let begin=c.attributes.begin,end=max(begin,c.state.end)
            let over=c.isStale || end<=Date()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName:over ? "bell.badge.fill":"calendar.badge.clock").font(.title2).foregroundStyle(Sheen.gold).padding(.leading,4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(c.attributes.title).font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(end,style:.time).font(.subheadline.bold()).foregroundStyle(.secondary).padding(.trailing,4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing:8) {
                        if over {Text("Đến giờ").font(.system(size:30,weight:.bold,design:.rounded)).foregroundStyle(Sheen.gold)}
                        else {
                            Text(timerInterval:begin...end,countsDown:true).font(.system(size:34,weight:.bold,design:.rounded)).monospacedDigit()
                                .multilineTextAlignment(.center).foregroundStyle(Sheen.gold)
                        }
                        LiveBar(begin:begin,end:end,over:over).frame(height:6)
                    }.padding(.horizontal,6)
                }
            } compactLeading: {
                Image(systemName:"calendar.badge.clock").foregroundStyle(Sheen.gold)
            } compactTrailing: {
                if over {Text("Đến giờ").font(.caption2.bold()).foregroundStyle(Sheen.gold)}
                else {Text(timerInterval:begin...end,countsDown:true).font(.caption.bold()).monospacedDigit().multilineTextAlignment(.trailing).frame(width:60).foregroundStyle(Sheen.gold)}
            } minimal: {
                if over {Image(systemName:"bell.badge.fill").foregroundStyle(Sheen.gold)}
                else {
                    ProgressView(timerInterval:begin...end,countsDown:false) {EmptyView()} currentValueLabel: {Image(systemName:"calendar").font(.caption2)}
                        .progressViewStyle(.circular).tint(Sheen.gold)
                }
            }.keylineTint(Sheen.gold).widgetURL(URL(string:"viepn://agenda/list"))
        }
    }
}
enum PersonalMode:String,AppEnum {
    case bronze,lunar,moon,photo,love,year,todo,habit
    static var typeDisplayRepresentation:TypeDisplayRepresentation = "Góc riêng"
    static var caseDisplayRepresentations:[Self:DisplayRepresentation] = [.bronze:"Đồng hồ Đông Sơn",.lunar:"Lịch âm nền ghép",.moon:"Pha trăng",.photo:"Ảnh gia đình",.love:"Ngày yêu",.year:"Tiến độ năm",.todo:"Việc cần làm",.habit:"Thói quen"]
}
struct PersonalChoice:WidgetConfigurationIntent {
    static var title:LocalizedStringResource = "Góc riêng"
    @Parameter(title:"Nội dung",default:.bronze) var mode:PersonalMode
    @Parameter(title:"Tên việc hoặc kỷ niệm") var name:String?
    @Parameter(title:"Ngày hẹn hoặc ngày bắt đầu") var target:Date?
}
struct PersonalTick:TimelineEntry { let date:Date; let choice:PersonalChoice }
struct PersonalProvider:AppIntentTimelineProvider {
    func placeholder(in context:Context)->PersonalTick {PersonalTick(date:Date(),choice:PersonalChoice())}
    func snapshot(for configuration:PersonalChoice,in context:Context) async ->PersonalTick {PersonalTick(date:Date(),choice:configuration)}
    func timeline(for configuration:PersonalChoice,in context:Context) async ->Timeline<PersonalTick> {
        let now=Date()
        let first=vn.dateInterval(of:.minute,for:now)?.start ?? now
        let dates=configuration.mode == .bronze ? (0..<60).map{first.addingTimeInterval(Double($0)*60)} : [now,Day(Day(now).id+1).date]
        return Timeline(entries:dates.map{PersonalTick(date:$0,choice:configuration)},policy:.atEnd)
    }
}
struct TickPersonal:AppIntent {
    static var title:LocalizedStringResource="Đánh dấu trên widget"
    @Parameter(title:"Khóa việc") var key:String
    init(){}
    init(_ value:String){key=value}
    func perform() async throws ->some IntentResult {
        let d=UserDefaults.standard
        if key.hasPrefix("vp.check.") {d.set(!d.bool(forKey:key),forKey:key)}
        WidgetCenter.shared.reloadTimelines(ofKind:"PersonalCorner")
        return .result()
    }
}
struct PersonalCorner:Widget {
    var body:some WidgetConfiguration {
        AppIntentConfiguration(kind:"PersonalCorner",intent:PersonalChoice.self,provider:PersonalProvider()){entry in
            PersonalCard(entry:entry)
        }.configurationDisplayName("Góc riêng").description("Chạm giữ để chọn một trong tám mẫu.").supportedFamilies([.systemSmall,.systemMedium])
    }
}
private struct PersonalCard:View {
    let entry:PersonalTick
    var day:Day{Day(entry.date)}
    var option:PersonalChoice{entry.choice}
    func image(_ key:String)->UIImage? {
        guard let dir=WidgetFiles.folder else{return nil}
        return UIImage(contentsOfFile:dir.appendingPathComponent(key).path)
    }
    var body:some View {
        content.foregroundStyle(.white).containerBackground(for:.widget){
            if option.mode == .lunar,let photo=image("wall"){Image(uiImage:photo).resizable().scaledToFill()}
            else if option.mode == .photo,let photo=image("photo"){Image(uiImage:photo).resizable().scaledToFill()}
            else { LinearGradient(colors:[Color(red:0.05,green:0.31,blue:0.30),.black],startPoint:.topLeading,endPoint:.bottomTrailing) }
        }
    }
    @ViewBuilder var content:some View {
        switch option.mode {
        case .bronze:
            ZStack {
                Image("Bronze").resizable().scaledToFit().opacity(0.56)
                let m=vn.component(.minute,from:entry.date)
                let h=vn.component(.hour,from:entry.date)%12
                ForEach(0..<12,id:\.self){i in Capsule().frame(width:2,height:6).offset(y:-50).rotationEffect(.degrees(Double(i)*30))}
                Capsule().fill(.white).frame(width:4,height:32).offset(y:-16).rotationEffect(.degrees(Double(h)*30+Double(m)/2))
                Capsule().fill(.yellow).frame(width:2,height:44).offset(y:-22).rotationEffect(.degrees(Double(m)*6))
                Circle().fill(.orange).frame(width:8,height:8)
            }.frame(width:112,height:112)
        case .moon:
            VStack{PhaseGlobe(day:day).frame(width:80,height:80);Text("Âm "+day.lunar)}
        case .lunar:
            VStack{Text(day.lunar).font(.largeTitle.bold());Text(day.name);Text(day.term).font(.caption)}.shadow(radius:3)
        case .photo:
            if image("photo")==nil {Text("Chọn ảnh trong Cá nhân → Widget & trực tiếp").font(.footnote)}else{Color.clear}
        case .year:
            let start=Day(day.first).shift(1-day.m)
            let last=start.shift(11)
            let p=Double(day.id-start.id+1)/Double(last.id+last.count-start.id)
            VStack {Text(String(day.y));Text(p,format:.percent.precision(.fractionLength(1))).font(.title.bold());ProgressView(value:p).tint(.yellow)}
        case .love:
            VStack {
                Image(systemName:"heart.fill").foregroundStyle(.pink)
                Text(option.name ?? "Ngày yêu").lineLimit(1)
                if let date=option.target {
                    let diff=Day(date).id-day.id
                    Text(diff>0 ? "Còn \(diff) ngày" : "\(abs(diff)) ngày").font(.headline)
                }else{Text("Chọn ngày trong Sửa tiện ích").font(.caption)}
            }
        case .todo,.habit:
            let habit=option.mode == .habit
            let label=option.name ?? (habit ? "Uống nước" : "Việc hôm nay")
            let key="vp.check."+option.mode.rawValue+label+"."
            let today=key+String(day.id)
            VStack {
                Button(intent:TickPersonal(today)){Image(systemName:UserDefaults.standard.bool(forKey:today) ? "checkmark.circle.fill" : "circle").font(.title)}.buttonStyle(.plain)
                Text(label).lineLimit(2)
                if habit {
                    HStack(spacing:5) {
                        ForEach(0..<7,id:\.self){i in
                            Circle().fill(UserDefaults.standard.bool(forKey:key+String(day.id-6+i)) ? Color.mint : Color.white.opacity(0.25)).frame(width:10,height:10)
                        }
                    }
                }
            }
        }
    }
}
