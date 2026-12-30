import SwiftUI

struct PremiumDoor:View {
    var body:some View {
        NavigationLink {PremiumHome().toolbar(.visible,for:.navigationBar)}label:{
            HStack(spacing:12) {
                PrintMark("WorldIsland",74)
                VStack(alignment:.leading,spacing:4){
                    Text("ViePN Premium").font(titleFace(22))
                    Text("Màn hình khóa · Đảo 3D · Ký ức").font(.subheadline).foregroundStyle(wheat)
                }
                Spacer()
                Image(systemName:"chevron.right")
            }.padding(13).foregroundStyle(.white)
                .background(LinearGradient(colors:[pine,Color(red:0.02,green:0.12,blue:0.17)],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:20))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("premium.open")
    }
}
enum LifeTool:Int,CaseIterable,Identifiable {
    case scan,voice,plan,route,review,atlas,film,letters,home,stories,island,evolve,themes,weeks,rare,shift,cash,korea,cloud,privacy,lockWidgets,lockTimers,lockHabits,lockWall
    var id:Int {rawValue}
    var title:String {["Quét ảnh tạo lịch","Trợ lý giọng nói","Xếp lịch tự động","Nhắc giờ xuất phát","Báo cáo tuần","Địa cầu ký ức","Phim kỷ niệm","Thư tương lai","Nhà gia đình 3D","Chuyện ông bà kể","Thế giới thu nhỏ","Pet tiến hóa","Chủ đề đồng bộ","Dòng đời","Báu vật bốn mùa","Lịch ca xoay","Thu chi theo lịch","Việt Nam · Hàn Quốc","Đồng bộ iCloud","Khóa ứng dụng","Widget khóa Premium","Hẹn giờ trên màn hình khóa","Uống nước và thói quen","Hình nền tự đổi mỗi ngày"][id]}
    var art:String {["Booking","WorldMic","WorldPlan","Car","DeskBonsai","WorldGlobe","WorldCinema","WorldLetter","AtHouse","Folk0","WorldIsland","VieBuddy0","Palette","AtSand","WorldDragon","Watch","Gift","DeskKorean","Backup","WorldLotus","Crescent","Watch","Tea","Frame"][id]}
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
        }
    }
}
struct PremiumHome:View {
    @State private var query=""
    private let sections=["Trợ lý và thời gian","Ký ức gia đình","Thế giới của bạn","Tiện ích hằng ngày","Màn hình khóa"]
    /// The lock screen comes first.
    private let order=[4,0,1,2,3]
    private func group(_ index:Int)->[LifeTool] {
        LifeTool.allCases.filter{$0.id/5==index && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query))}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                if query.isEmpty {
                    HouseDoor()
                    NavigationLink {LivingWorld()} label:{
                        HStack(spacing:2) {
                            VStack(alignment:.leading,spacing:8) {
                                Text("VIEPN  ·  3.0").font(.caption.bold()).tracking(1.5).foregroundStyle(wheat)
                                Text("Đảo của bạn").font(titleFace(26)).lineLimit(2)
                                Label("Vào thế giới 3D",systemImage:"arrow.up.right").font(.footnote.bold())
                            }
                            Spacer(minLength:0)
                            PrintMark("WorldIsland",143)
                        }.padding(17).foregroundStyle(.white)
                            .background(LinearGradient(colors:[pine,Color(red:0.03,green:0.12,blue:0.22)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:25))
                    }.buttonStyle(.plain).accessibilityIdentifier("premium.island")
                }
                if query.isEmpty || ["Sổ lì xì sắm Tết","Thiệp Tết","Hộp thời gian gia đình"].contains(where:{$0.localizedCaseInsensitiveContains(query)}) {
                    Text("Đón Tết").font(titleFace(22))
                    TetDoor()
                }
                ForEach(order,id:\.self){section in
                    let entries=group(section)
                    if !entries.isEmpty {
                        Text(sections[section]).font(titleFace(22))
                        VStack(spacing:0) {
                            ForEach(entries){tool in
                                NavigationLink {tool.page.navigationBarTitleDisplayMode(.inline)} label:{
                                    HStack(spacing:12){
                                        PrintMark(tool.art,47)
                                        Text(tool.title).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                                    }.frame(minHeight:60).contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityIdentifier("life."+String(tool.id))
                                if entries.last != tool {Divider().padding(.leading,59)}
                            }
                        }.tile(12)
                    }
                }
                if !query.isEmpty && sections.indices.allSatisfy({group($0).isEmpty}) {ContentUnavailableView.search(text:query)}
            }.padding(16)
        }.paper().navigationTitle("ViePN Premium").navigationBarTitleDisplayMode(.inline)
            .searchable(text:$query,prompt:"Tìm trong \(LifeTool.allCases.count) tính năng")
    }
}
