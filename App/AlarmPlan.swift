import Foundation

/// Which alarms the phone should hold right now. Kept apart from AlarmKit so it can be tested anywhere.
struct AlarmSlot:Equatable {
    let id:UUID
    let event:UUID
    let day:Int
    let time:Date
    let title:String
    let eve:Bool
}
enum AlarmPlan {
    /// The evening before rings at 19:00, when there is still time to shop and cook.
    static let eveHour=19
    /// The system does not say how many alarms an app may hold, so only the nearest ones are set.
    static let limit=30
    private static let ahead=[1,7,4,3,2,3,2]

    /// The same alarm always gets the same code, so nothing is set twice; a new hour or title gives a new one.
    static func code(_ text:String)->UUID {
        func hash(_ seed:UInt64)->UInt64 {text.utf8.reduce(seed){($0^UInt64($1))&*0x100000001b3}}
        let a=hash(0xcbf29ce484222325),b=hash(0x9e3779b97f4a7c15)
        var bytes=(0..<8).map{UInt8(truncatingIfNeeded:a>>($0*8))}+(0..<8).map{UInt8(truncatingIfNeeded:b>>($0*8))}
        bytes[6]=bytes[6]&0x0f|0x50;bytes[8]=bytes[8]&0x3f|0x80
        return UUID(uuid:(bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
    }
    static func slots(_ events:[Reminder],now:Date,hide:Bool,limit:Int=limit)->[AlarmSlot] {
        var all=[AlarmSlot]()
        for e in events {
            guard let level=e.alarm,level>0 else{continue}
            var from=Day(now).id
            for _ in 0..<ahead[min(max(0,e.mode),6)]+1 {
                guard let day=e.nextOpen(Day(from)) else{break}
                func add(_ time:Date,_ eve:Bool) {
                    guard time>now else{return}
                    let name=hide ? "Nhắc lịch":e.title
                    let title=eve ? "Mai: "+name:name
                    all.append(AlarmSlot(id:code("\(e.id)|\(Int(time.timeIntervalSince1970))|\(title)"),event:e.id,day:day,time:time,title:title,eve:eve))
                }
                add(Day(day).date.addingTimeInterval(Double(e.clock*60)),false)
                if level==2 {add(Day(day-1).date.addingTimeInterval(Double(eveHour*3600)),true)}
                if e.mode==0 {break}
                from=day+1
            }
        }
        return Array(all.sorted{$0.time==$1.time ? $0.id.uuidString<$1.id.uuidString:$0.time<$1.time}.prefix(limit))
    }
    /// Alarms to cancel and to add. One that is ringing or was put off by the person is left alone.
    static func change(held:[UUID],busy:Set<UUID>,wanted:[AlarmSlot])->(cancel:[UUID],add:[AlarmSlot]) {
        let want=Set(wanted.map(\.id)),have=Set(held)
        return (held.filter{!want.contains($0) && !busy.contains($0)},wanted.filter{!have.contains($0.id)})
    }
    /// Phones without real alarms get three notifications instead, five minutes apart.
    static let nudges=[0,-5,-10]
}
