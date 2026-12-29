import Foundation

typealias Tint=SIMD3<Double>

/// Light of the memory house at one height of the sun. Sky colours are as painted, rays are in linear light.
struct HomeLight:Equatable {
    var top:Tint,mid:Tint,edge:Tint
    var sky:Tint,low:Tint
    var sun:Tint
    var lamp:Double,lantern:Double,stars:Double,shine:Double

    static func paint(_ hex:Int)->Tint {Tint(Double((hex>>16)&255),Double((hex>>8)&255),Double(hex&255))/255}
    static func linear(_ hex:Int,_ power:Double)->Tint {
        ray(paint(hex))*power
    }
    private typealias Row=(height:Double,light:HomeLight)
    private static func row(_ height:Double,_ dome:(Int,Int,Int),_ sky:(Int,Double),_ low:(Int,Double),_ sun:(Int,Double),_ rest:(Double,Double,Double,Double))->Row {
        (height,HomeLight(top:paint(dome.0),mid:paint(dome.1),edge:paint(dome.2),sky:linear(sky.0,sky.1),low:linear(low.0,low.1),sun:linear(sun.0,sun.1),
                          lamp:rest.0,lantern:rest.1,stars:rest.2,shine:rest.3))
    }
    // Height of the sun in degrees, painted sky, open sky, light from the ground, sun or moon, then lamps, lanterns, stars, reflections.
    private static let rows:[Row]=[
        row(-18,(0x070F2B,0x122350,0x2A3F78),(0x5A78C8,0.24),(0x38508A,0.12),(0x9DB8FF,0.16),(1.10,1.30,1.00,0.22)),
        row(-8,(0x16255A,0x3B4488,0x9A6E95),(0x7A86D0,0.30),(0x8A6A9A,0.16),(0x9DB8FF,0.06),(1.05,1.20,0.50,0.25)),
        row(-2,(0x35508F,0x8F7FB0,0xF2A27A),(0x9A96D4,0.45),(0xD89070,0.26),(0xFF9A60,0.02),(0.90,1.00,0.08,0.32)),
        row(3,(0x4F7FC0,0xB5B0CC,0xFFC48A),(0xA9B4E0,0.62),(0xE2AC80,0.36),(0xFFB070,0.62),(0.50,0.30,0.00,0.42)),
        row(14,(0x4C92DA,0x93C4EC,0xE4EAE2),(0x9FC4FF,0.85),(0xE8C9A0,0.50),(0xFFE2B8,0.96),(0.38,0.00,0.00,0.55)),
        row(50,(0x3D86D6,0x86BFEF,0xD6E9F2),(0x9FC4FF,0.95),(0xE8C9A0,0.55),(0xFFF0D8,1.08),(0.35,0.00,0.00,0.60))]
    static func mix(_ a:HomeLight,_ b:HomeLight,_ k:Double)->HomeLight {
        func t(_ x:Tint,_ y:Tint)->Tint {x+(y-x)*k}
        func n(_ x:Double,_ y:Double)->Double {x+(y-x)*k}
        return HomeLight(top:t(a.top,b.top),mid:t(a.mid,b.mid),edge:t(a.edge,b.edge),sky:t(a.sky,b.sky),low:t(a.low,b.low),sun:t(a.sun,b.sun),
                         lamp:n(a.lamp,b.lamp),lantern:n(a.lantern,b.lantern),stars:n(a.stars,b.stars),shine:n(a.shine,b.shine))
    }
    static func at(_ height:Double)->HomeLight {
        guard height>rows[0].height else{return rows[0].light}
        for (a,b) in zip(rows,rows.dropFirst()) where height<=b.height {return mix(a.light,b.light,(height-a.height)/(b.height-a.height))}
        return rows[rows.count-1].light
    }
    /// The rice fields behind the garden, as painted.
    var field:Tint {
        let bright=min(1,max(0.10,pow((sky*Tint(0.3,0.5,0.2)).sum()/0.52,0.62)))
        let green=Tint(0.62,0.75,0.45)*bright
        return green*0.72+edge*(0.28*bright)
    }
    static func ray(_ c:Tint)->Tint {
        func one(_ v:Double)->Double {v<=0.04045 ? v/12.92:pow((v+0.055)/1.055,2.4)}
        return Tint(one(c.x),one(c.y),one(c.z))
    }
    /// Clouds hide the sun and the stars and turn the sky grey.
    func under(_ weather:HomeWeather)->HomeLight {
        var l=self
        let c=weather.cover
        func grey(_ x:Tint,_ much:Double,_ dim:Double)->Tint {
            let g=x.x*0.3+x.y*0.5+x.z*0.2
            return (x+(Tint(g*0.96,g*0.99,g*1.05)-x)*much)*dim
        }
        l.top=grey(top,0.80*c,1-0.12*c);l.mid=grey(mid,0.75*c,1-0.14*c);l.edge=grey(edge,0.70*c,1-0.12*c)
        l.sky=grey(sky,0.75*c,1-0.22*c);l.low=grey(low,0.70*c,1-0.18*c)
        l.sun=sun*(1-0.94*c)
        l.stars=stars*max(0,1-1.3*c)
        l.lamp=max(lamp,lamp+0.32*(c-0.5))
        return l
    }
}

/// What falls from the sky, read from the code of the weather service.
struct HomeWeather:Equatable {
    var cover=0.12,rain=0.0,snow=0.0,fog=0.0
    var storm=false
    init(_ code:Int?) {
        guard let code=code else{return}
        switch code {
        case 0:cover=0
        case 1:cover=0.18
        case 2:cover=0.42
        case 3:cover=0.86
        case 45...48:cover=0.80;fog=1
        case 51...57:cover=0.88;rain=0.30
        case 61,66:cover=0.92;rain=0.50
        case 63:cover=0.95;rain=0.72
        case 65,67:cover=1;rain=1
        case 71...77,85,86:cover=0.90;snow=0.8
        case 80:cover=0.80;rain=0.60
        case 81,82:cover=0.95;rain=1
        case 95...99:cover=1;rain=1;storm=true
        default:cover=0.5
        }
    }
}

/// Everything the calendar says about the house at one moment.
struct HomeMoment {
    let time:Date
    let day:Day
    /// Minutes since midnight, with parts of a minute.
    let clock:Double
    let dawn:Double,dusk:Double
    init(_ time:Date,dawn:Int=360,dusk:Int=1080) {
        self.time=time
        day=Day(time)
        clock=time.timeIntervalSince(day.date)/60
        self.dawn=Double(min(600,max(240,dawn)))
        self.dusk=Double(min(1260,max(900,dusk)))
    }
    /// How far the day or the night has come, 0 to 1.
    private var turn:(day:Bool,part:Double) {
        if clock>=dawn && clock<=dusk {return (true,(clock-dawn)/(dusk-dawn))}
        let night=1440-dusk+dawn
        return (false,(clock>dusk ? clock-dusk:clock+1440-dusk)/night)
    }
    /// Height of the sun in degrees.
    var height:Double {
        let t=turn
        return (t.day ? 62:-40)*sin(Double.pi*t.part)
    }
    /// Where the light comes from. The house looks south, so the morning sun stands on its right.
    var sun:Tint {
        let t=turn
        let a=Double.pi*t.part
        let v=t.day ? Tint(cos(a)*0.9,0.24+0.95*sin(a),0.80):Tint(0.45,1.1,0.70)
        return v/(v*v).sum().squareRoot()
    }
    var light:HomeLight {HomeLight.at(height)}
    /// Path of the moon over the roof: 0 when it rises, 1 when it sets, nothing while it is down.
    var moon:Double? {
        // A new moon goes with the sun, a full moon crosses the sky at midnight.
        let transit=720+1440*day.phase/(2*Double.pi)
        var u=(clock-transit)/1440
        u-=u.rounded()
        let part=u*2+0.5
        return (0...1).contains(part) && day.ld>1 ? part:nil
    }
    /// Share of the peach and apricot flowers that are open: none a month before Tết, all of them on the first day.
    var bloom:Double {
        if day.lm==1 && !day.leap {
            return day.ld<=9 ? 1:max(0,1-Double(day.ld-9)/16)
        }
        guard day.tet<=35 else{return 0}
        let u=1-(Double(day.tet)-clock/1440)/35
        return min(1,max(0,u))*min(1,max(0,u))*0.96+0.04
    }
    /// From the day the Kitchen Gods leave to the seventh of the first month.
    var festive:Bool {(day.lm==12 && day.ld>=23 && day.tet<=8) || (day.lm==1 && !day.leap && day.ld<=7)}
    /// The big pot of cakes cooks through the two nights before the last day of the year.
    var cooking:Bool {
        let n=day.tet
        return ((n==3 || n==2) && clock>=960) || ((n==2 || n==1) && clock<480)
    }
    /// Seconds after the new year began, negative while it is still coming.
    var newYear:Double {
        let start=day.lm==1 && day.ld==1 && !day.leap ? day.date:day.tetDay.date
        return time.timeIntervalSince(start)
    }
    static let showLength=900.0
    var fireworks:Bool {newYear > -1 && newYear<Self.showLength}
    /// Incense on the first and the fifteenth, and through the days of Tết.
    var worship:Bool {day.ld==1 || day.ld==15 || day.tet==1 || (day.lm==1 && !day.leap && day.ld<=3)}
    var season:Int {((day.termID+3)%24)/6}
}

/// Who is remembered today. The evening before counts as well, as many families begin then.
struct HomeRite:Equatable {
    var today=[UUID]()
    var tomorrow=[UUID]()
    init(_ people:[Kin],_ day:Day) {
        func due(_ d:Day)->[UUID] {
            people.filter{p in p.memorial.map{Reminder(start:$0,mode:6).occurs(d) && $0<d.id} ?? false}.map(\.id)
        }
        today=due(day)
        tomorrow=due(Day(day.id+1))
    }
    var lit:Bool {!today.isEmpty || !tomorrow.isEmpty}
    var first:UUID? {today.first ?? tomorrow.first}
}

/// Fireworks over the roof. The same second always gives the same picture, so it can run for a quarter of an hour without a list.
enum HomeFire {
    static let gap=0.58
    static func bursts(_ t:Double)->[TetShow.Burst] {
        guard t > -1,t<HomeMoment.showLength+3 else{return []}
        let from=max(0,Int((t-3)/gap)),to=Int((t+1)/gap)+1
        return (from...max(from,to)).compactMap{k in
            // A breath every twelve seconds, and one great volley in front of it.
            let beat=k%20
            guard beat != 18 && beat != 19 else{return nil}
            let volley=k<5 || beat>14
            let time=volley ? Double(k)*gap*(k<5 ? 0.6:1):Double(k)*gap+0.32*TetShow.noise(k,1)
            guard time<HomeMoment.showLength else{return nil}
            let x=130+820*TetShow.noise(k,2),y=70+400*TetShow.noise(k,3)
            return TetShow.Burst(time:time,x:x,y:y,reach:(volley ? 250:180)+90*TetShow.noise(k,4),kind:Int(3*TetShow.noise(k,5))%3,tone:Int(6*TetShow.noise(k,6))%6,seed:k+1)
        }
    }
    /// Every burst between two seconds, for the drums of the music.
    static func bursts(_ from:Double,_ to:Double)->[TetShow.Burst] {
        var list=[TetShow.Burst](),seen=Set<Int>()
        for t in stride(from:from,through:to,by:1) {
            for b in bursts(t) where b.time>=from && b.time<=to && seen.insert(b.seed).inserted {list.append(b)}
        }
        return list.sorted{$0.time<$1.time}
    }
    /// Light that the open stars throw on the house.
    static func flash(_ t:Double)->Tint {
        bursts(t).reduce(Tint(repeating:0)){sum,b in
            let u=t-b.time
            guard u>=0 else{return sum}
            let c=TetShow.tones[b.tone]
            return sum+Tint(c.0,c.1,c.2)*(0.42*exp(-2.6*u))
        }
    }
}

/// One line under the title: the most important thing about today.
enum HomeWords {
    static func line(_ m:HomeMoment,rite:HomeRite,names:[UUID:String],letters:Int,weather:HomeWeather,degrees:Int?)->String {
        if m.fireworks {return "Chúc mừng năm mới "+lunarYearName(m.day.ly)}
        if let id=rite.today.first,let name=names[id] {return rite.today.count>1 ? "Hôm nay giỗ \(name) và \(rite.today.count-1) người nữa":"Hôm nay là ngày giỗ \(name)"}
        if m.newYear<0 && m.newYear > -86_400 {return "Tối nay là giao thừa"}
        if let id=rite.tomorrow.first,let name=names[id] {return "Ngày mai là ngày giỗ \(name)"}
        if letters>0 {return letters==1 ? "Có một lá thư đã đến ngày mở":"Có \(letters) lá thư đã đến ngày mở"}
        if m.cooking {return "Nồi bánh chưng đang sôi ngoài sân"}
        if m.day.lm==1 && !m.day.leap && m.day.ld<=7 {return "Mùng \(m.day.ld) Tết "+lunarYearName(m.day.ly)}
        if m.day.tet<=40 {return "Còn \(m.day.tet) ngày nữa là Tết"}
        if m.day.ld==15 {return "Rằm tháng \(m.day.lm), trăng tròn"}
        if m.day.ld==1 {return "Mùng một tháng \(m.day.lm)"}
        let sky=weather.storm ? "Trời đang dông":weather.rain>0 ? "Ngoài sân đang mưa":weather.fog>0 ? "Sương phủ quanh nhà":nil
        if let sky=sky {return sky}
        return "Âm lịch \(m.day.lunar)"+(degrees.map{" · \($0)°C"} ?? "")
    }
}
