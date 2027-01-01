import SwiftUI

enum LifeTool:Int,CaseIterable,Identifiable {
    case scan,voice,plan,route,review,atlas,film,letters,home,stories,island,evolve,themes,weeks,rare,shift,cash,korea,cloud,privacy,lockWidgets,lockTimers,lockHabits,lockWall,craftWidgets,lockLibrary,guest,tray,luck,fund,graves,familyYear,papers,children
    var id:Int {rawValue}
    /// Place in the headings of the Premium page.
    var section:Int {
        switch self {
        case .guest,.tray,.luck:return 6
        case .fund,.graves,.familyYear,.papers,.children:return 5
        default:return min(4,id/5)
        }
    }
    var title:String {["Quét ảnh tạo lịch","Trợ lý giọng nói","Xếp lịch tự động","Nhắc giờ xuất phát","Báo cáo tuần","Địa cầu ký ức","Phim kỷ niệm","Thư tương lai","Nhà gia đình 3D","Chuyện ông bà kể","Thế giới thu nhỏ","Pet tiến hóa","Chủ đề đồng bộ","Dòng đời","Báu vật bốn mùa","Lịch ca xoay","Thu chi theo lịch","Việt Nam · Hàn Quốc","Đồng bộ iCloud","Khóa ứng dụng","Widget khóa Premium","Hẹn giờ màn hình khóa","Uống nước, thói quen","Hình nền chuyển động","Widget khối 3D","Kho hình nền","Xông đất","Mâm cúng và đi chợ","Hái lộc đầu năm","Quỹ họ","Bản đồ mộ phần","Năm của nhà mình","Tủ giấy tờ","Con lớn khôn"][id]}
    var art:String {["Booking","WorldMic","WorldPlan","Car","DeskBonsai","WorldGlobe","WorldCinema","WorldLetter","AtHouse","Folk0","WorldIsland","VieBuddy0","Palette","AtSand","WorldDragon","Watch","Gift","DeskKorean","Backup","WorldLotus","Crescent","Watch","Tea","Frame","Tiles","Palette","House","TetRoll","Decal9","Pouch","Censer","Medal","Contract","Kite"][id]}
    @ViewBuilder @MainActor var page:some View {
        switch self {
        case .scan:SmartEntry(scan:true)
        case .voice:SmartEntry(scan:false)
        case .plan:SmartPack()
        case .route:Departure()
        case .review:WeekReview()
        case .atlas:MemoryAtlas()
        case .film:MemoryFilm()
        case .letters:FuturePost()
        case .home:LivingWorld(house:true)
        case .stories:StoryHome()
        case .island:LivingWorld()
        case .evolve:PetRoom()
        case .themes:WorldThemes()
        case .weeks:LifeWeeks()
        case .rare:Treasury()
        case .shift:ShiftPlanner()
        case .cash:CalendarWallet()
        case .korea:SeoulCalendar()
        case .cloud,.privacy:DeviceSafety()
        case .lockWidgets:LockWidgets()
        case .lockTimers:LockTimers()
        case .lockHabits:LockHabits()
        case .lockWall:LockWall()
        case .craftWidgets:WidgetGallery(day:.today)
        case .lockLibrary:LockLibrary()
        case .guest:FirstGuestPage()
        case .tray:TrayPage()
        case .luck:LuckTree()
        case .fund:ClanFunds()
        case .graves:GraveMap()
        case .familyYear:FamilyYear()
        case .papers:PaperCabinet()
        case .children:ChildrenPage()
        }
    }
}
struct PremiumHome:View {
    @State private var query=""
    private let sections=["Trợ lý và thời gian","Ký ức gia đình","Thế giới của bạn","Tiện ích hằng ngày","Màn hình khóa và widget","Việc họ và cả năm","Đón Tết"]
    private func group(_ index:Int)->[LifeTool] {
        // The library has a door of its own above the keys.
        LifeTool.allCases.filter{$0.section==index && (query.isEmpty ? $0 != .lockLibrary:$0.title.localizedStandardContains(query))}
    }
    private func key<Face:View>(_ tool:LifeTool,@ViewBuilder _ face:()->Face)->some View {
        NavigationLink {Later{tool.page}.navigationBarTitleDisplayMode(.inline)} label:{face()}
            .buttonStyle(PressDepth()).accessibilityIdentifier("life."+String(tool.id))
    }
    @ViewBuilder private func part(_ section:Int)->some View {
        let entries=group(section)
        if !entries.isEmpty {
            Text(sections[section]).font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            if section==4 && query.isEmpty {LibraryDoor()}
            if section==6 && query.isEmpty {TetDoor()}
            let even=entries.count/2*2
            LazyVGrid(columns:[GridItem(.flexible(),spacing:13),GridItem(.flexible())],spacing:15) {
                ForEach(entries.prefix(even)){tool in key(tool) {ArtKey(tool.title,art:tool.art,size:72)}}
            }
            // An odd one takes the whole line, so no hole is left beside it.
            if let last=entries.dropFirst(even).first {
                key(last) {
                    HStack(spacing:8) {
                        ArtRow(art:last.art,title:last.title)
                        Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                    }.tile(12)
                }
            }
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if query.isEmpty {
                    HouseDoor()
                    NavigationLink {LivingWorld()} label:{
                        HeroSlab("WorldIsland") {
                            VStack(alignment:.leading,spacing:6) {
                                Text("THẾ GIỚI 3D").font(.caption.bold()).tracking(1.2).foregroundStyle(wheat)
                                Text("Đảo của bạn").font(titleFace(25))
                                Text("Dạo quanh đảo và nhà mình").font(.subheadline).foregroundStyle(.white.opacity(0.92))
                            }
                        }
                    }.buttonStyle(PressDepth()).accessibilityIdentifier("premium.island")
                }
                part(4)
                part(6)
                if !query.isEmpty && ["Sổ lì xì sắm Tết","Thiệp Tết","Hộp thời gian gia đình"].contains(where:{$0.localizedCaseInsensitiveContains(query)}) {TetDoor()}
                part(5)
                ForEach(0..<4,id:\.self){part($0)}
                if !query.isEmpty && sections.indices.allSatisfy({group($0).isEmpty}) {EmptyHint(art:"Compass",title:"Không thấy tính năng nào",note:"Thử một từ khác, ví dụ: khóa, phim, ca.").tile()}
            }.pageEdge()
        }.paper().pageTitle("ViePN Premium").navigationBarTitleDisplayMode(.inline)
            .searchBar("Tìm trong \(LifeTool.allCases.count) tính năng",$query)
    }
}
