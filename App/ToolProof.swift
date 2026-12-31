#if targetEnvironment(simulator)
import SwiftUI

/// Every everyday tool with a small sample calendar, opened by PREVIEW_TAB for screenshots.
/// The sample lives in memory only and is never written to disk.
struct ToolProof:View {
    let page:Int
    @StateObject private var book=Book()
    static let pages=Array(50..<82)+[180,181,182,183,184,185]
    private static func sample()->[Reminder] {
        let today=Day.today.id
        func row(_ offset:Int,_ title:String,_ hour:Int,_ minutes:Int,_ area:Int,_ category:Int,mode:Int=0,money:Int? = nil,member:String? = nil,alerts:[Int]=[0])->Reminder {
            Reminder(start:today+offset,title:title,mode:mode,hour:hour,alerts:alerts,duration:minutes,member:member,countdown:member != nil,category:category,money:money,lifeArea:area)
        }
        var done=row(0,"Đi bộ buổi sáng",6,45,2,7)
        done.completed=[today]
        return [done,
                row(0,"Họp nhóm thiết kế",9,90,0,3),row(1,"Khám răng cho bé",15,60,1,3),row(2,"Viết báo cáo",10,240,0,7),
                row(1,"Ăn tối cùng nhà ngoại",18,150,1,6),row(3,"Cà phê với bạn cũ",16,120,3,3),
                row(4,"Tiền điện",8,30,3,7,mode:3,money:-845_000),row(-6,"Tiền nhà",8,30,3,7,mode:3,money:-6_500_000),
                row(-3,"Lương tháng",8,30,3,7,mode:3,money:18_200_000),row(6,"Học phí của bé",8,30,3,7,money:-3_200_000),
                row(9,"Giỗ ông nội",9,180,1,0,mode:6,member:"Ông nội"),row(17,"Sinh nhật mẹ",18,120,1,1,mode:4,member:"Mẹ")]
    }
    @ViewBuilder private var content:some View {
        switch page {
        case 50:CalendarWallet()
        case 51:WeekReview()
        case 52:ShiftPlanner()
        case 53:FuturePost()
        case 54:FamilyVoices()
        case 55:MemoryFilm()
        case 56:MemoryAtlas()
        case 57:SmartEntry(scan:true)
        case 58:SmartEntry(scan:false)
        case 59:Departure()
        case 60:SmartPack()
        case 61:VietHelper()
        case 62:SentenceEntry()
        case 63:DayFinder(start:.today)
        case 64:LeaveFinder(start:.today)
        case 65:CompareDates(start:.today)
        case 66:Detail(x:.today)
        case 67:Holidays(year:Day.today.y)
        case 68:Heritage()
        case 69:FamilyBoard()
        case 70:LifeWeeks()
        case 71:Editor(item:book.events.last ?? Reminder(start:Day.today.id))
        case 72:DeviceSafety()
        case 73:CalendarExchange()
        case 74:IslandPanel()
        case 75:Tools(only:0)
        case 76:Tools(only:1)
        case 77:Tools(only:6)
        case 78:Tools(only:7)
        case 79:Tools(only:3)
        case 80:FullBackup()
        case 180:CalendarPage()
        case 181:CalendarPage(span:.week)
        case 182:CalendarPage(span:.year)
        case 183:EffectSettings()
        case 184:Today()
        case 185:Events()
        default:OfferingCalendar()
        }
    }
    var body:some View {
        content.navigationBarTitleDisplayMode(.inline).environmentObject(book)
            .onAppear {if book.events.count<5 {book.events=Self.sample()}}
    }
}
#endif
