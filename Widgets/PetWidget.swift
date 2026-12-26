import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

private let petURL=URL(string:"viepn://pet")
private struct PetHello:View {
    let pet:ViePet
    let side:CGFloat
    var body:some View {
        Button(intent:PetCareIntent(3,pet.kind)) {
            PetPortrait(pet:pet,side:side).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(pet.asleep).accessibilityLabel("Vuốt ve "+pet.name)
    }
}
private struct PetControls:View {
    let pet:ViePet
    let now:Date
    var live=false
    var body:some View {
        HStack(spacing:7) {
            ForEach(0..<3,id:\.self){i in
                Button(intent:PetCareIntent(i,pet.kind)){
                    Image(systemName:ViePet.icons[i]).font(.body.bold()).frame(width:32,height:32)
                        .background(.primary.opacity(0.12),in:Circle())
                }.buttonStyle(.plain).disabled(!live && !pet.allowed(i,now))
                .accessibilityLabel(ViePet.verbs[i])
            }
        }
    }
}

private struct PetStrip:View {
    let pet:ViePet
    let now:Date
    let end:Date
    var body:some View {
        HStack(spacing:8){
            PetHello(pet:pet,side:54)
            VStack(alignment:.leading,spacing:3){
                Text(pet.name+" · Cấp \(pet.level)").font(.headline)
                Text(pet.reply).font(.caption)
                Text(timerInterval:now...max(now,end),countsDown:true).monospacedDigit().font(.caption.bold())
            }.lineLimit(1).minimumScaleFactor(0.72)
            Spacer(minLength:0)
            PetControls(pet:pet,now:now,live:true)
        }.padding(12)
    }
}

struct PetLiveWidget:Widget {
    var body:some WidgetConfiguration {
        ActivityConfiguration(for:PetWalk.self){context in
            let now=Date()
            if now>=context.attributes.end {
                Label("Đã kết thúc chuyến đi",systemImage:"pawprint.fill").padding().widgetURL(petURL)
            } else {
                PetStrip(pet:context.state.pet.at(now),now:now,end:context.attributes.end)
                    .widgetURL(petURL).activityBackgroundTint(Color(red:0.03,green:0.21,blue:0.20))
                    .activitySystemActionForegroundColor(.white).foregroundStyle(.white)
            }
        } dynamicIsland:{context in
            let now=Date()
            let pet=context.state.pet.at(now)
            let end=context.attributes.end
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading){PetHello(pet:pet,side:46)}
                DynamicIslandExpandedRegion(.center){
                    VStack(spacing:2){
                        Text(pet.name+" · Cấp \(pet.level)").font(.headline).lineLimit(1)
                        Text(now<end ? pet.reply:"Đã về nhà").font(.caption).lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing){
                    Text(timerInterval:now...max(end,now),countsDown:true).monospacedDigit().font(.caption).frame(width:62)
                }
                DynamicIslandExpandedRegion(.bottom){
                    if now<end {
                        HStack {
                            Label("\(pet.food)",systemImage:"fork.knife").foregroundStyle(.orange)
                            Label("\(pet.energy)",systemImage:"bolt.fill").foregroundStyle(.mint)
                            Spacer()
                            PetControls(pet:pet,now:now,live:true)
                        }.font(.caption.bold()).padding(.horizontal,8)
                    }
                }
            } compactLeading:{PetPortrait(pet:pet,side:23)}
              compactTrailing:{Text(timerInterval:now...max(end,now),countsDown:true).font(.caption2.monospacedDigit()).frame(width:48).foregroundStyle(.mint)}
              minimal:{PetPortrait(pet:pet,side:22)}
              .widgetURL(petURL).keylineTint(.mint)
        }
    }
}

private struct BuddyEntry:TimelineEntry {
    let date:Date
    let pet:ViePet
    var available=true
}
private struct BuddyProvider:TimelineProvider {
    func placeholder(in context:Context)->BuddyEntry {BuddyEntry(date:Date(),pet:ViePet(kind:0))}
    func getSnapshot(in context:Context,completion:@escaping (BuddyEntry)->Void) {
        completion(BuddyEntry(date:Date(),pet:PetHome.read(PetHome.selected).at(Date()),available:context.isPreview || PetHome.shared != nil))
    }
    func getTimeline(in context:Context,completion:@escaping (Timeline<BuddyEntry>)->Void) {
        let start=Date()
        let pet=PetHome.read(PetHome.selected)
        let available=PetHome.shared != nil
        var dates=Set((0...12).map{start.addingTimeInterval(Double($0)*1800)})
        for value in pet.last.values {
            let ready=value.addingTimeInterval(1800)
            if ready>start {dates.insert(ready)}
        }
        let entries=dates.sorted().map{BuddyEntry(date:$0,pet:pet.at($0),available:available)}
        completion(Timeline(entries:entries,policy:.atEnd))
    }
}
private struct BuddyTile:View {
    @Environment(\.widgetFamily) private var family
    let entry:BuddyEntry
    var body:some View {
        let p=entry.pet
        Group {
            if !entry.available {
                Label("Mở ViePN",systemImage:"pawprint.fill").font(.caption)
            } else if family == .accessoryCircular {
                ZStack {AccessoryWidgetBackground();PetPortrait(pet:p,side:44)}
            } else if family == .accessoryRectangular {
                HStack {
                    PetHello(pet:p,side:43)
                    VStack(alignment:.leading){
                        Text(p.name).bold()
                        Text("Cấp \(p.level)").font(.caption)
                        Text(p.reply).font(.caption2)
                    }.lineLimit(1).minimumScaleFactor(0.72)
                }
            } else {
                VStack(spacing:2){
                    Text(p.name+" · Cấp \(p.level)").font(.caption.bold()).lineLimit(1)
                    PetHello(pet:p,side:57)
                    Text(p.reply).font(.caption2).lineLimit(1)
                    PetControls(pet:p,now:entry.date)
                }
            }
        }.widgetURL(petURL).containerBackground(for:.widget){
            if family == .systemSmall {Color(red:0.06,green:0.26,blue:0.23)}
            else {Color.clear}
        }
        .foregroundStyle(family == .systemSmall ? Color.white:Color.primary)
    }
}
struct PetDeskWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:PetHome.widget,provider:BuddyProvider()){BuddyTile(entry:$0)}
            .configurationDisplayName("Thú cưng ViePN")
            .description("Theo dõi bé trên màn hình khóa và chăm bé ở màn hình chính.")
            .supportedFamilies([.systemSmall,.accessoryCircular,.accessoryRectangular])
    }
}
