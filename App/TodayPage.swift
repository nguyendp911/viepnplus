import SwiftUI

// The page of today, read from top to bottom: which day, what to do, what the sky does, what comes next.
// Doors to the bigger features live in Khám phá and Cá nhân, so nothing here competes with the day itself.

/// Every card of the page: one heading, at most one action beside it, then the content.
struct TodayCard<Content:View,Action:View>:View {
    let title:String
    let content:Content
    let action:Action
    init(_ title:String,@ViewBuilder content:()->Content,@ViewBuilder action:()->Action) {
        self.title=title;self.content=content();self.action=action()
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(title).font(titleFace(21)).accessibilityAddTraits(.isHeader)
                Spacer(minLength:8)
                action
            }.frame(minHeight:32)
            content
        }.frame(maxWidth:.infinity,alignment:.leading).tile(16)
    }
}
extension TodayCard where Action==EmptyView {
    init(_ title:String,@ViewBuilder content:()->Content) {self.init(title,content:content){EmptyView()}}
}

struct Today:View {
    @EnvironmentObject var b:Book
    @AppStorage("motion") private var motion = true
    @AppStorage("todayPaper") private var paperView = true
    @AppStorage("lunarBinding") private var paperTheme = 0
    @AppStorage("posterShade") private var paperShade = 0.68
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var choosing = false
    @State private var showPictures = false
    @State private var gallery = false
    @State private var studio = false
    private var x:Day { b.day }
    private var moving:Bool { motion && !reduce }

    var body:some View {
        VStack(spacing:0) {
            header.padding(.horizontal,17).padding(.top,5).padding(.bottom,7)
            ScrollView {
                VStack(spacing:13) {
                    week
                    sheet
                    shortcuts
                    Workday(day:x,brief:true)
                    SkyCard(day:x)
                    Moments(day:x)
                    LuckyClock(day:x)
                    StoryNudge()
                    DailyCard(day:x)
                }.padding(.horizontal,17).padding(.bottom,24)
            }
        }.paper().toolbar(.hidden,for:.navigationBar)
        .confirmationDialog("Hình nền và màn hình khóa",isPresented:$showPictures,titleVisibility:.visible) {
            Button("Màn hình khóa"){studio = true}
            Button(paperView ? "Hiện lịch phong cảnh" : "Hiện tờ lịch âm"){paperView.toggle()}
            Button("Đổi tranh"){paperView = false; gallery = true}
            Button("Hủy",role:.cancel) {}
        }
        .sheet(isPresented:$choosing) {
            DatePicker("Chọn ngày",selection:Binding(get:{x.date},set:{b.day = Day($0).safe;choosing = false}),in:Day(-25567).date...Day(47846).date,displayedComponents:.date).datePickerStyle(.graphical).padding().presentationDetents([.medium,.large])
        }
        .sheet(isPresented:$studio){NavigationStack{LockStudio(selected:x,events:b.events).toolbar{ToolbarItem(placement:.cancellationAction){Button("Đóng"){studio = false}}}}}
        .sheet(isPresented:$gallery){NavigationStack{Gallery()}}
    }

    private var header:some View {
        let current = x == Day.today
        return HStack(spacing:6) {
            Button {choosing = true} label:{
                VStack(alignment:.leading,spacing:1) {
                    HStack(spacing:7) {
                        Text(current ? "Hôm nay":weekdays[x.week]).font(titleFace(28)).foregroundStyle(jadeText)
                        Image(systemName:"chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
                    }
                    Text(current ? weekdays[x.week]+", "+x.label:x.label).font(.subheadline).foregroundStyle(.secondary)
                }.lineLimit(1).minimumScaleFactor(0.7).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint("Chọn ngày khác")
            Spacer(minLength:4)
            if !current {Button("Về hôm nay"){b.day = .today}.buttonStyle(SoftAction()).fixedSize()}
            Button("Hình nền và màn hình khóa",systemImage:"photo.on.rectangle"){showPictures = true}
                .buttonStyle(RoundAction()).accessibilityIdentifier("home.photos")
            Button {b.edit = Reminder(start:x.id)} label:{
                Image(systemName:"plus").font(.body.bold()).foregroundStyle(.white)
                    .frame(width:38,height:38).background(vermilion,in:Circle())
                    .frame(width:44,height:44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Thêm sự kiện").accessibilityIdentifier("home.add")
        }
    }
    /// The sheet turns day by day, so the strip above it turns week by week.
    private var week:some View {
        DateStrip(x:x).contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:45).onEnded{v in
                guard abs(v.translation.width)>abs(v.translation.height)*2 else{return}
                withAnimation(moving ? .snappy:nil){b.day = Day(x.id+(v.translation.width<0 ? 7:-7)).safe}
            })
    }
    @ViewBuilder private var sheet:some View {
        NavigationLink {Detail(x:x).toolbar(.visible,for:.navigationBar)} label:{
            if paperView {TearSheet(day:x,theme:paperTheme,shade:paperShade)}
            else {SceneCard(x:x)}
        }.buttonStyle(.plain).contentShape(Rectangle())
        // The paper sheet prints the feast itself; the landscape has no room for it.
        if !paperView,let art=x.festival {ArtRow(art:art,title:x.holiday,subtitle:"Âm lịch "+x.lunar).tile()}
    }
    private var shortcuts:some View {
        HStack(alignment:.top,spacing:0) {
            shortcut("Nhập nhanh","home.sentence"){SentenceEntry()} icon:{symbol("text.bubble.fill")}
            shortcut("Gia đình","home.family"){
                FamilyBoard().toolbar {
                    ToolbarItem(placement:.topBarTrailing){
                        NavigationLink {Lineage()} label:{Label("Gia phả",systemImage:"tree.fill")}.accessibilityIdentifier("family.lineage")
                    }
                }
            } icon:{symbol("person.2.fill")}
            shortcut("Hỏi ViePN","home.ask"){VietHelper()} icon:{symbol("sparkles")}
            shortcut("Thú cưng","home.pet"){PetRoom()} icon:{TodayCompanion(animated:moving)}
        }.tile(8)
    }
    private func symbol(_ name:String)->some View {
        Image(systemName:name).font(.title3).foregroundStyle(jadeText)
    }
    private func shortcut<Page:View,Icon:View>(_ title:String,_ id:String,@ViewBuilder page:()->Page,@ViewBuilder icon:()->Icon)->some View {
        NavigationLink(destination:page().toolbar(.visible,for:.navigationBar)) {
            VStack(spacing:4) {
                icon().frame(width:40,height:40)
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth:.infinity,minHeight:62).contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier(id)
    }
}

/// Weather, moon and sun of the day in one row of three.
struct SkyCard:View {
    @AppStorage("city") private var city = 0
    @State private var sky:LocalSky?
    @State private var asked = false
    @Environment(\.dynamicTypeSize) private var type
    let day:Day
    private var current:Bool { day == Day.today }
    private var place:String { cities.indices.contains(city) ? cities[city]:cities[0] }
    private var night:Bool { SkyWords.night(vn.component(.hour,from:Date())) }
    var body:some View {
        let layout=type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment:.leading,spacing:12)):AnyLayout(HStackLayout(alignment:.top,spacing:8))
        TodayCard("Trời và trăng") {
            RiverBanner(day:day,sky:current ? sky:nil)
            layout {
                if current {weather} else {season}
                moon
                if current {sun}
            }
            if current && sky != nil {
                Link("Dự báo: Open-Meteo",destination:URL(string:"https://open-meteo.com/")!).font(.caption2).foregroundStyle(.secondary)
            }
        } action:{
            if current {
                Menu {
                    Picker("Thành phố",selection:$city){ForEach(cities.indices,id:\.self){Text(cities[$0]).tag($0)}}
                } label:{
                    HStack(spacing:4) {
                        Text(place)
                        Image(systemName:"chevron.down").font(.caption2.bold())
                    }.font(.subheadline.weight(.medium)).foregroundStyle(jadeText).frame(minHeight:32).contentShape(Rectangle())
                }.accessibilityLabel("Thành phố").accessibilityValue(place)
            }
        }
        .task(id:"\(city)-\(day.id)") {
            sky=nil
            asked=false
            guard current else{return}
            let report=await LocalSky.read(city)
            if !Task.isCancelled {sky=report;asked=true}
        }
    }
    @ViewBuilder private var weather:some View {
        if let now=sky?.current {
            figure(String(format:"%.0f°C",now.temperature_2m),SkyWords.words(now.weather_code)+String(format:", ẩm %.0f%%",now.relative_humidity_2m)){
                Image(systemName:SkyWords.symbol(now.weather_code,night:night)).font(.title3).foregroundStyle(jadeText)
            }
        } else {
            figure("–",asked ? "Chưa có dự báo":"Đang tải"){Image(systemName:"cloud").font(.title3).foregroundStyle(.secondary)}
        }
    }
    private var season:some View {
        figure(day.term,"Tiết khí"){Image(systemName:"leaf.fill").font(.title3).foregroundStyle(jadeText)}
    }
    private var moon:some View {
        figure("Ngày \(day.ld) âm","Trăng ước tính"){PhaseGlobe(day:day).frame(width:26,height:26)}
    }
    private var sun:some View {
        figure(sky.map{planTime($0.dawn)+"–"+planTime($0.dusk)} ?? "–","Mọc và lặn"){
            Image(systemName:"sunrise.fill").font(.title3).foregroundStyle(jadeText)
        }
    }
    private func figure<Icon:View>(_ value:String,_ caption:String,@ViewBuilder icon:()->Icon)->some View {
        VStack(alignment:.leading,spacing:3) {
            icon().frame(height:28,alignment:.leading)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading).accessibilityElement(children:.combine)
    }
}

/// A phrase to learn and a saying to close the page.
struct DailyCard:View {
    let day:Day
    var body:some View {
        TodayCard("Mỗi ngày một câu") {
            KoreanDaily(day:day,onDark:false)
            Divider()
            VStack(alignment:.leading,spacing:4) {
                Text("Tục ngữ").font(.caption.bold()).foregroundStyle(jadeText)
                Text(proverbs[(day.id+70000)%proverbs.count]).font(.system(.body,design:.serif)).italic()
                    .fixedSize(horizontal:false,vertical:true)
            }.accessibilityElement(children:.combine)
        }
    }
}
