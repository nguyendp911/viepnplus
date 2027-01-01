import Foundation

/// A colour kept as numbers, so styles can be mixed, and checked for contrast without a screen.
struct Tone:Equatable {
    var r:Double,g:Double,b:Double,a:Double
    /// Takes away what lies below instead of painting. Only for one-colour widgets.
    var cut=false
    init(_ rgb:Int,_ alpha:Double=1) {
        r=Double((rgb>>16)&255)/255
        g=Double((rgb>>8)&255)/255
        b=Double(rgb&255)/255
        a=alpha
    }
    static let white=Tone(0xFFFFFF),black=Tone(0)
    static let hole:Tone={var t=Tone(0);t.cut=true;return t}()
    func mix(_ o:Tone,_ t:Double)->Tone {
        var x=self
        x.r+=(o.r-r)*t
        x.g+=(o.g-g)*t
        x.b+=(o.b-b)*t
        return x
    }
    func fade(_ k:Double)->Tone {var x=self;x.a*=k;return x}
    /// This colour as it looks lying on another one.
    func over(_ o:Tone)->Tone {
        var x=o.mix(self,a)
        x.a=1
        return x
    }
    var light:Double {
        func line(_ v:Double)->Double {v<=0.04045 ? v/12.92:pow((v+0.055)/1.055,2.4)}
        return 0.2126*line(r)+0.7152*line(g)+0.0722*line(b)
    }
    static func contrast(_ x:Tone,_ y:Tone)->Double {
        let p=x.light+0.05,q=y.light+0.05
        return max(p,q)/min(p,q)
    }
}

enum CraftPattern {case wave,fret,ring,sun,grain,orb,grid,dot,hill,star,plain,bloom,stripe,bubble,dune,cross,weave}
enum CraftLetters {case serif,round,sans}

/// Everything a style is made of. A face has three tones: lit, front and shaded.
struct CraftSkin {
    var ground:[Tone]
    var glow:Tone
    var pattern:CraftPattern
    var face:[Tone]
    var ink:Tone
    /// Lettering on the upright sides, where glass is much thinner than on top.
    var side:Tone
    var on:Tone
    var accent:[Tone]
    var accentInk:Tone
    var trim:Tone
    var red:Tone
    /// The small line above the date.
    var label:Tone
    var letters=CraftLetters.serif
    var line:Tone?
    var mix:[[Tone]]=[]
    var glass:Bool {face[0].a<1}
    func tile(_ i:Int)->[Tone] {mix.isEmpty ? face:mix[((i%mix.count)+mix.count)%mix.count]}
    /// Without its ground, on a black stand or on a photo, a style writes in white.
    var bare:CraftSkin {
        var s=self
        s.on = .white
        s.label=Tone(0xFFE3A6)
        return s
    }
    /// Tinted home screens and the lock screen give one colour only: depth becomes strength.
    static let mono=CraftSkin(ground:[.black,.black],glow:.white,pattern:.plain,face:[Tone(0xFFFFFF,0.38),Tone(0xFFFFFF,0.25),Tone(0xFFFFFF,0.15)],
                              ink:.white,side:.white,on:.white,accent:[.white,Tone(0xFFFFFF,0.84),Tone(0xFFFFFF,0.64)],accentInk:.hole,trim:.white,red:.white,label:.white,letters:.round)
}

enum CraftStyle:Int,CaseIterable,Identifiable {
    /// Wallpapers keep these numbers, so new styles go to the end.
    case porcelain,lacquer,jade,cobalt,wood,bronze,crystal,neon,clay,paper,indigo,ink,sakura,cafe,ocean,sunset,mint,graphite
    var id:Int {rawValue}
    var title:String {["Sứ ngà","Sơn son","Ngọc bích","Men lam","Gỗ khảm trai","Đồng Đông Sơn","Pha lê","Đèn neon","Đất nặn","Giấy xếp","Trăng chàm","Mực tàu",
                       "Anh đào","Cà phê","Biển xanh","Hoàng hôn","Bạc hà","Than chì"][rawValue]}
    /// Dark lettering on a bright ground.
    var bright:Bool {[.porcelain,.cobalt,.clay,.paper,.ink,.sakura,.cafe,.mint].contains(self)}
    private static func tones(_ x:[Int])->[Tone] {x.map{Tone($0)}}
    private static func make(_ ground:[Int],_ glow:Int,_ pattern:CraftPattern,_ face:[Int],_ ink:Int,_ on:Int,_ accent:[Int],_ accentInk:Int,_ trim:Int,_ red:Int,_ label:Int,_ letters:CraftLetters = .serif)->CraftSkin {
        CraftSkin(ground:tones(ground),glow:Tone(glow),pattern:pattern,face:tones(face),ink:Tone(ink),side:Tone(ink),on:Tone(on),accent:tones(accent),accentInk:Tone(accentInk),
                  trim:Tone(trim),red:Tone(red),label:Tone(label),letters:letters)
    }
    private static let skins:[CraftSkin]={
        var crystal=make([0x5B3FD0,0x0C7A8A],0xFF9BD2,.orb,[0xFFFFFF,0xFFFFFF,0xFFFFFF],0x2C1D82,0xFFFFFF,[0xFFFFFF,0xD9DCFF,0xB2B8F5],0x4531B5,0xFFFFFF,0x9E1650,0xFFFFFF,.round)
        crystal.face=[Tone(0xFFFFFF,0.70),Tone(0xFFFFFF,0.24),Tone(0xFFFFFF,0.15)]
        crystal.side = .white
        crystal.line=Tone(0xFFFFFF,0.6)
        var neon=make([0x17123B,0x05050F],0xB026FF,.grid,[0x262452,0x1A183C,0x121029],0x8CF6FF,0xE9FBFF,[0xD42A8E,0xA81A6E,0x7C1254],0xFFFFFF,0x35E6FF,0xFF8AD0,0x35E6FF,.round)
        neon.line=Tone(0x35E6FF,0.69)
        var clay=make([0xFFF0E2,0xFFCBD0],0xFFFFFF,.dot,[0xFFFFFF,0xFFE1DA,0xF6BFBE],0x522737,0x5E2C3E,[0xCF3A52,0xB52C43,0x962236],0xFFFFFF,0xFFB74A,0xB3203A,0x9C4A24,.round)
        clay.mix=[[0xFFC2A1,0xF09A74,0xD67C58],[0xFFDF8A,0xEFBC4C,0xD29D2F],[0xB5E8C1,0x83CB95,0x62AD77],[0xA9D6FA,0x79B2E3,0x5A93C7],[0xD7C0F7,0xB196DF,0x9379C6]].map(tones)
        return [
            make([0xF8F3E6,0xDDD0B4],0xFFFFFF,.wave,[0xFFFEF9,0xEFE5CF,0xD9CAA9],0x143A35,0x1D4A43,[0x1C826C,0x147361,0x0D5548],0xFFFFFF,0xC29A4E,0xB02D20,0x7A5A1E),
            make([0xA81D17,0x3E060A],0xFF7A4D,.fret,[0xC22E22,0x9D1C17,0x74100F],0xFFEBBE,0xFFE9B5,[0xFFE08A,0xD59A35,0xA56C1C],0x5E0E0B,0xF2C363,0xFFFFFF,0xFFD27A),
            make([0x12705E,0x04231F],0x7FF0CB,.ring,[0x1F7E67,0x176A58,0x0D5949],0xF4FFF8,0xEFFFF7,[0xFFF1C4,0xDDBB6C,0xAE8A3C],0x0B3F35,0xF0D08A,0xFFE0B0,0xF0D08A),
            make([0xF7FAFD,0xC9D8EA],0xFFFFFF,.wave,[0xFFFFFF,0xDFE8F4,0xBACBE2],0x1B3F98,0x1A3A8A,[0x3A6BDB,0x1F479F,0x143273],0xFFFFFF,0x3A6BDB,0xB52A23,0x2C58C4),
            make([0x4A2616,0x170904],0xC98350,.grain,[0x8E5230,0x6E3A20,0x4C2512],0xFFF1DF,0xFBEBD8,[0xF4FBF7,0xC5D7D8,0x94AEB4],0x4A2616,0xE9D3B5,0xFFD3B8,0xE9D3B5),
            make([0x2C3B35,0x0B1310],0xC79A55,.sun,[0xE0B670,0xB98B4B,0x7F5A28],0x2A1906,0xF3DDB4,[0x287C69,0x226656,0x1A5144],0xFFFFFF,0xF1CE8C,0x7A150C,0xF1CE8C),
            crystal,neon,clay,
            make([0xFFE9C2,0xF2A766],0xFFF8E3,.hill,[0xFFF9EC,0xF2DDB9,0xDEBF90],0x7A2F1C,0x6E2715,[0xC5432A,0xAE3721,0x932B19],0xFFFFFF,0xD98A3D,0xB23320,0x8A3D12),
            make([0x2A3C82,0x070B24],0x8FA9FF,.star,[0x4A63BC,0x2C3F86,0x1D2B61],0xF2F5FF,0xF0F3FF,[0xFFEDB4,0xE2B553,0xB08430],0x1D2B61,0xFFE29A,0xFFD6C6,0xFFE29A),
            make([0xFAFAF7,0xDEDDD6],0xFFFFFF,.plain,[0xFFFFFF,0xE4E3DD,0xC6C5BD],0x1A1A1A,0x161616,[0x3A3A3A,0x1C1C1C,0x0C0C0C],0xFFFFFF,0xC8261B,0xB51F15,0xB51F15,.sans),
            make([0xFFF4F6,0xF6C6D3],0xFFFFFF,.bloom,[0xFFFFFF,0xFBE2E8,0xEBBBC9],0x6B2340,0x6B2340,[0xCF5480,0xB93C68,0x962A51],0xFFFFFF,0xD98AA5,0xC0263C,0xA33560),
            make([0xF2E6D6,0xCBAA86],0xFFFFFF,.stripe,[0xFFF9F0,0xEBDAC3,0xD0B592],0x4A2B18,0x4A2B18,[0x7A4A2C,0x5F3820,0x452614],0xFFF4E4,0xB98A55,0xB03A1E,0x80501F,.round),
            make([0x0E6A86,0x03203A],0x7FE8FF,.bubble,[0x1F7C98,0x16657E,0x0E4C61],0xFFFFFF,0xEFFBFF,[0xFFC0A6,0xF29475,0xC96B4D],0x5A1D0C,0x9BE9F5,0xFFD3C2,0xA9EEF8,.round),
            make([0x7C2F66,0x26103F],0xFF9A5A,.dune,[0xA8456F,0x8B355F,0x67244A],0xFFF3E6,0xFFF1E4,[0xFFD892,0xF5AB52,0xC97E2E],0x4A1638,0xFFC27A,0xFFD0BF,0xFFCB88),
            make([0xEFFBF5,0xBDE6D4],0xFFFFFF,.cross,[0xFFFFFF,0xDDF3E9,0xB4DDCB],0x0F4A3B,0x0F4A3B,[0xDE5B3F,0xC4452B,0xA1331D],0xFFFFFF,0x58B894,0xB5351F,0x1F6E58,.round),
            make([0x2F3339,0x0B0C0E],0x8F9AA8,.weave,[0x4B515A,0x353A41,0x22262B],0xF5F7F9,0xF2F4F6,[0xFFB366,0xF08A2C,0xC2660F],0x2A1400,0x9AA4B0,0xFFB59C,0xFFB366,.sans)
        ]
    }()
    var skin:CraftSkin {Self.skins[rawValue]}
    /// Red for the weeks before Tết, then one style for each season.
    static func season(_ d:Day)->CraftStyle {
        if d.tet<=30 || (d.lm==1 && d.ld<=7) {return .lacquer}
        return [CraftStyle.jade,.cobalt,.paper,.indigo][["Xuân","Hạ","Thu","Đông"].firstIndex(of:d.seasonName) ?? 0]
    }
    static func daily(_ d:Day)->CraftStyle {allCases[((d.id%allCases.count)+allCases.count)%allCases.count]}
}

enum CraftForm:String,CaseIterable,Identifiable {
    /// Wallpapers keep the place of a form, so new ones go to the end.
    case plain,cubes,stairs,dial,flip,keys,sign,count,year,hours,bloc,moon,road,book,terms,shelf
    /// Order in the galleries.
    static let newest:[CraftForm]=[.moon,.road,.book,.terms,.shelf]+allCases.prefix(11)
    var id:String {rawValue}
    var index:Int {Self.allCases.firstIndex(of:self) ?? 0}
    var title:String {["Tháng khối nổi","Khối xếp","Tuần bậc thang","Vòng âm lịch","Lịch lật","Phím tháng","Con giáp","Đếm ngày","Năm mười hai khối","Vành giờ","Lịch bloc",
                       "Trăng khối","Đường tháng","Sổ mở","Vòng tiết khí","Kệ ngày"][index]}
    var note:String {
        ["Cả tháng là một sân gạch, hôm nay nhô cao.","Hai khối số trên bệ tháng, mặt trên có thứ và ngày âm.","Bảy ngày trong tuần, bậc cao nhất là hôm nay.","Ba mươi hạt quanh trăng, hạt lớn là ngày âm hôm nay.",
         "Bảng số lật kiểu nhà ga: ngày, tháng và ngày âm.","Lịch tháng bằng phím nổi, cỡ lớn có cả ngày âm.","Con giáp của ngày đứng trên bệ.","Đếm ngược tới Tết hoặc một ngày bạn chọn.",
         "Mười hai tháng, tháng đã qua thì đầy, tháng này cao nhất.","Mười hai giờ trong ngày, giờ hoàng đạo nổi màu.","Quyển lịch bloc đứng trên bàn.",
         "Mặt trăng đêm nay đặt trên bệ, sáng đúng tuổi trăng.","Ba mươi mốt ô đường đi, con giáp của ngày đứng ở ô hôm nay.","Trang trái ngày dương, trang phải ngày âm, can chi và tiết khí.","Hai mươi bốn tiết khí xếp vòng, kèm số ngày tới tiết sau.","Khối số, sách và hoa theo mùa trên hai tầng kệ."][index]
    }
    /// The style a new widget wears, so that the iPhone gallery shows them all differently.
    var natural:CraftStyle {[.porcelain,.cobalt,.paper,.indigo,.neon,.bronze,.clay,.lacquer,.crystal,.jade,.wood,.graphite,.mint,.cafe,.sakura,.sunset][index]}
    var hourly:Bool {self == .hours}
}

/// One moment, with everything the shapes write on themselves.
struct CraftFacts {
    let day:Day
    /// Nothing on a picture that hangs all day: it must not claim to know the hour.
    let hour:Int?
    let d:Int,m:Int,y:Int,week:Int,count:Int,blanks:Int
    let ld:Int,lm:Int,leap:Bool
    /// The lunar day under each day of the month.
    let lunar:[Int]
    let event:String
    let left:Int
    init(_ day:Day,hour:Int?=nil,event:String="",target:Day?=nil) {
        self.day=day
        self.hour=hour
        d=day.d
        m=day.m
        y=day.y
        week=day.week
        count=day.count
        let first=day.first
        blanks=Day(first).week
        ld=day.ld
        lm=day.lm
        leap=day.leap
        lunar=(0..<count).map{Day(first+$0).safe.ld}
        // A date that has passed is counted to its next anniversary.
        let next=target.flatMap{Reminder(start:$0.id,mode:$0.id<day.id ? 4:0).next(day.id)}
        left=next.map{$0-day.id} ?? day.tet
        let name=event.trimmingCharacters(in:.whitespacesAndNewlines)
        self.event=next==nil ? "Tết":name.isEmpty ? "ngày hẹn":name
    }
    var weekday:String {weekdays[week]}
    static let short=["T2","T3","T4","T5","T6","T7","CN"]
    /// 23/11, and 6N for a leap sixth month.
    var lunarShort:String {"\(ld)/\(lm)"+(leap ? "N":"")}
    var lunarMonth:String {(lm==1 ? "GIÊNG":lm==12 ? "CHẠP":String(lm))+(leap ? " NHUẬN":"")}
    /// The two-hour period the clock is in.
    var period:Int {hour.map{(($0+1)/2)%12} ?? -1}
    static func span(_ period:Int)->String {"\((period*2+23)%24)–\((period*2+1)%24) giờ"}
    /// Digits of the countdown, or one word on the day itself.
    var tiles:[String] {left==0 ? ["Hôm nay"]:String(left).map(String.init)}
    var caption:String {left==0 ? (event=="Tết" ? "Chúc mừng năm mới":"là "+event):"ngày nữa tới "+event}
    /// Good periods still ahead today, two at most. Without a clock, the first two after dawn.
    var soon:String {
        let list=day.hours.filter{$0>=(hour==nil ? 3:period)}
        return (list.isEmpty ? Array(day.hours.prefix(2)):Array(list.prefix(2))).map{animals[$0]}.joined(separator:", ")
    }
    /// Days of the week around today, each with its lunar day.
    var row:[(day:Int,lunar:Int)] {(0..<7).map{let x=Day(day.id-week+$0).safe;return (x.d,x.ld)}}
    /// Days to the next full or new moon.
    var moonNote:String {
        if ld==15 {return "Hôm nay rằm"}
        if ld==1 {return "Hôm nay mùng một"}
        if ld<15 {return "Rằm sau \(15-ld) ngày"}
        for k in 1...31 where Day(day.id+k).safe.ld==1 {return "Mùng 1 sau \(k) ngày"}
        return ""
    }
    var elapsed:Int {day.id-Day.first(y)+1}
    /// Square of the winding road: seven along, one step down, seven back.
    static func step(_ d:Int)->(across:Int,down:Int) {
        let n=d-1,band=n/8,k=n%8,back=band%2==1
        if k==7 {return (back ? 0:6,band*2+1)}
        return (back ? 6-k:k,band*2)
    }
    /// A picture for the shelf: the feast of the day, or a flower of the season.
    var bloom:String {
        if let art=day.festival {return art}
        return ["Rose","WorldLotus","Tea","DeskBonsai"][day.quarter]
    }
    func spoken(_ form:CraftForm)->String {
        let date="\(weekday), \(d) tháng \(m) năm \(y). Âm lịch \(day.lunar)"
        switch form {
        case .count:return left==0 ? "Hôm nay "+(event=="Tết" ? "là Tết":caption):"Còn \(left) "+caption
        case .hours:return (hour==nil ? "Ngày \(d) tháng \(m). ":"Giờ \(animals[period]), \(Self.span(period)). ")+"Giờ hoàng đạo: "+day.hours.map{animals[$0]}.joined(separator:", ")
        case .sign:return "Ngày \(day.name). "+date
        case .moon:return day.moonName+". "+moonNote+". "+date
        case .terms:return "Tiết \(day.term), còn \(day.nextTerm.days) ngày tới \(day.nextTerm.name). "+date
        default:return date
        }
    }
}
extension Day {
    /// 0 spring to 3 winter, by the sun.
    var quarter:Int {((termID+3)%24)/6}
    /// The solar term after this one.
    var nextTerm:(name:String,days:Int) {
        let now=termID
        for k in 1...18 {
            let d=Day(id+k).safe
            if d.termID != now {return (d.term,k)}
        }
        return (term,0)
    }
    /// Which day of its solar term this is, from 1.
    var termDay:Int {
        let now=termID
        for k in 1...18 where Day(id-k).safe.termID != now {return k}
        return 1
    }
    /// The first of January.
    static func first(_ year:Int)->Int {
        var c=DateComponents()
        c.year=year
        c.month=1
        c.day=1
        return Day(vn.date(from:c)!).id
    }
}

/// The faces that sit under the clock, in one colour.
enum CraftStrip:String,CaseIterable,Identifiable {
    case week,bloc,cubes,ring,flip,count,month,stairs,hours,year,day,moon
    var id:String {rawValue}
    var index:Int {Self.allCases.firstIndex(of:self) ?? 0}
    var title:String {["Tuần phím nổi","Lịch bloc","Khối xếp","Vòng trăng","Lịch lật","Đếm ngày","Tháng thu nhỏ","Tuần bậc thang","Giờ hoàng đạo","Mười hai tháng","Ngày còn lại","Trăng đêm nay"][index]}
    /// Changes with the clock, not only at midnight.
    var hourly:Bool {self == .hours || self == .day}
}

/// A lock screen that is ready to use: a ground, a layout and the shelves it belongs to.
struct LockPreset:Identifiable,Equatable {
    enum Shelf:Int,CaseIterable,Identifiable {
        case all,craft,tet,night,bright,quiet,fresh
        var id:Int {rawValue}
        var title:String {["Tất cả","Lịch 3D","Đón Tết","Tông tối","Tông sáng","Không lịch","Mới"][rawValue]}
        static let order:[Shelf]=[.all,.fresh,.craft,.night,.bright,.quiet,.tet]
    }
    let id:Int
    let name:String
    let art:Int
    let mode:Int
    let shelves:Set<Shelf>
    func on(_ shelf:Shelf)->Bool {shelf == .all || shelves.contains(shelf)}
    /// Grounds and layouts of the 3D styles start here, after everything saved by older versions.
    static let ground=100,layout=15
    static func form(_ mode:Int)->CraftForm? {
        let i=mode-layout
        return CraftForm.allCases.indices.contains(i) ? CraftForm.allCases[i]:nil
    }
    static func style(_ art:Int)->CraftStyle? {CraftStyle(rawValue:art-ground)}
    private static let craft:[(String,CraftForm,CraftStyle)]=[
        ("Sân gạch son",.plain,.lacquer),("Khối men lam",.cubes,.cobalt),("Bậc nắng chiều",.stairs,.paper),("Vòng trăng chàm",.dial,.indigo),
        ("Lịch lật sứ",.flip,.porcelain),("Phím đồng cổ",.keys,.bronze),("Linh vật đất nặn",.sign,.clay),("Đếm Tết neon",.count,.neon),
        ("Năm pha lê",.year,.crystal),("Vành giờ ngọc",.hours,.jade),("Lịch bloc gỗ",.bloc,.wood),("Lịch mực tàu",.bloc,.ink),
        ("Đón Tết son vàng",.count,.lacquer),("Khối neon",.cubes,.neon),("Bậc kẹo màu",.stairs,.clay),("Mặt trống đồng",.dial,.bronze),
        ("Lịch lật son",.flip,.lacquer),("Phím men lam",.keys,.cobalt),("Linh vật ngọc",.sign,.jade),("Sân sứ ngà",.plain,.porcelain),
        ("Năm trong đêm",.year,.indigo),("Vành giờ mực",.hours,.ink),("Lịch bloc sứ",.bloc,.porcelain),("Sân neon",.plain,.neon),
        ("Khối gỗ trai",.cubes,.wood),("Lịch lật pha lê",.flip,.crystal),("Phím kẹo",.keys,.clay),("Linh vật son vàng",.sign,.lacquer),
        ("Bậc ngọc",.stairs,.jade),("Vòng trăng sứ",.dial,.porcelain),("Năm kẹo màu",.year,.clay),("Đếm Tết giấy xếp",.count,.paper),
        ("Vành giờ chàm",.hours,.indigo),("Khối mực tàu",.cubes,.ink),("Phím sơn son",.keys,.lacquer),("Lịch bloc chàm",.bloc,.indigo)
    ]
    /// The second set: everyday looks for every season.
    private static let later:[(String,CraftForm,CraftStyle)]=[
        ("Trăng trên biển",.moon,.ocean),("Đường tháng bạc hà",.road,.mint),("Sổ tay cà phê",.book,.cafe),("Vòng mùa anh đào",.terms,.sakura),
        ("Kệ hoàng hôn",.shelf,.sunset),("Trăng than chì",.moon,.graphite),("Đường tháng đêm chàm",.road,.indigo),("Sổ son vàng",.book,.lacquer),
        ("Vòng mùa ngọc",.terms,.jade),("Kệ gỗ trai",.shelf,.wood),("Trăng hoàng hôn",.moon,.sunset),("Đường tháng than chì",.road,.graphite),
        ("Sổ men lam",.book,.cobalt),("Vòng mùa kẹo",.terms,.clay),("Kệ sứ ngà",.shelf,.porcelain),("Khối anh đào",.cubes,.sakura),
        ("Phím cà phê",.keys,.cafe),("Sân biển xanh",.plain,.ocean),("Lịch lật than chì",.flip,.graphite),("Bậc hoàng hôn",.stairs,.sunset),
        ("Lịch bloc bạc hà",.bloc,.mint),("Linh vật anh đào",.sign,.sakura),("Năm biển xanh",.year,.ocean),("Vành giờ cà phê",.hours,.cafe),
        ("Vòng trăng bạc hà",.dial,.mint),("Trăng pha lê",.moon,.crystal),("Đường tháng cà phê",.road,.cafe),("Sổ neon",.book,.neon),
        ("Vòng mùa đồng cổ",.terms,.bronze),("Kệ giấy xếp",.shelf,.paper)
    ]
    /// Paintings of the app with the older layouts.
    private static let classic:[(String,Int,Int,Set<Shelf>)]=[
        ("Trăng vàng",10,10,[.night]),("Phố đêm",18,13,[.night]),("Xuân đỏ",4,5,[.tet]),("Én về",5,1,[.bright]),("Sen ngọc",7,8,[.night]),("Diều bay",16,12,[.bright])
    ]
    static let all:[LockPreset]={
        var list=[LockPreset]()
        for (name,form,style) in craft {
            var on:Set<Shelf>=[.craft,style.bright ? .bright:.night]
            if form == .count || style == .lacquer {on.insert(.tet)}
            list.append(LockPreset(id:list.count,name:name,art:ground+style.rawValue,mode:layout+form.index,shelves:on))
        }
        for (name,art,mode,on) in classic {list.append(LockPreset(id:list.count,name:name,art:art,mode:mode,shelves:on))}
        for (name,form,style) in later {
            var on:Set<Shelf>=[.craft,.fresh,style.bright ? .bright:.night]
            if style == .lacquer {on.insert(.tet)}
            list.append(LockPreset(id:list.count,name:name,art:ground+style.rawValue,mode:layout+form.index,shelves:on))
        }
        for style in CraftStyle.allCases {
            list.append(LockPreset(id:list.count,name:"Nền "+style.title.lowercased(),art:ground+style.rawValue,mode:0,shelves:[.quiet,style.bright ? .bright:.night]))
        }
        return list
    }()
}
