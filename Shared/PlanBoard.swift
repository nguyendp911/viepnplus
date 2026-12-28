import Foundation

/// The calendar as the "Lịch & việc" widget sees it: two weeks of rows, copied out of the app.
struct PlanRow:Codable,Equatable,Identifiable {
    let event:UUID
    let day:Int
    let minute:Int
    let title:String
    let task:Bool
    var done:Bool
    var id:String {PlanBoard.key(event,day)}
    var time:Date {Day(day).date.addingTimeInterval(Double(minute)*60)}
    var clock:String {String(format:"%d:%02d",minute/60,minute%60)}
}
struct PlanBoard:Codable,Equatable {
    static let span=14
    static let limit=160
    var rows=[PlanRow]()
    /// The last day these rows cover. Later days are unknown, not empty.
    var until=0

    static func key(_ event:UUID,_ day:Int)->String {event.uuidString+"|"+String(day)}
    static func make(_ events:[Reminder],from today:Day,names:Bool)->PlanBoard {
        var rows=[PlanRow]()
        var last=today.id+span-1
        for id in today.id...(today.id+span-1) where Day.range.contains(id) {
            let day=Day(id)
            let list=events.filter{$0.occurs(day)}.sorted{($0.clock,$0.id.uuidString)<($1.clock,$1.id.uuidString)}
            if !rows.isEmpty && rows.count+list.count>limit {last=id-1;break}
            for e in list.prefix(limit) {
                let task=e.category==7
                let title=names && !e.title.isEmpty ? String(e.title.prefix(64)):(task ? "Nhắc việc":"Lịch cá nhân")
                rows.append(PlanRow(event:e.id,day:id,minute:e.clock,title:title,task:task,done:e.done(day)))
            }
        }
        return PlanBoard(rows:rows,until:last)
    }
    func on(_ day:Day)->[PlanRow] {rows.filter{$0.day==day.id}}
    /// Today's rows that fit in a widget: open ones first in time order, starting with the next one, then what is already finished.
    func today(_ now:Date,_ count:Int)->[PlanRow] {
        let list=on(Day(now))
        guard list.count>count else{return list}
        let open=list.filter{!$0.done}
        let chosen=Set((open+list.filter(\.done).reversed()).prefix(count).map(\.id))
        return list.filter{chosen.contains($0.id)}
    }
    func upcoming(_ now:Date)->[PlanRow] {rows.filter{!$0.done && $0.time>=now}.sorted{$0.time<$1.time}}
    mutating func flip(_ id:String)->Bool? {
        guard let i=rows.firstIndex(where:{$0.id==id}) else{return nil}
        rows[i].done.toggle()
        return rows[i].done
    }
    /// Ticks made on the widget, carried into the real calendar when the app next runs.
    static func apply(_ taps:[String:Bool],to events:[Reminder])->[Reminder] {
        var list=events
        for (key,done) in taps {
            let parts=key.split(separator:"|")
            guard parts.count==2,let id=UUID(uuidString:String(parts[0])),let day=Int(parts[1]),Day.range.contains(day),
                  let i=list.firstIndex(where:{$0.id==id}),list[i].occurs(Day(day)) else{continue}
            var finished=Set(list[i].completed ?? [])
            if done {finished.insert(day)} else {finished.remove(day)}
            let sorted=finished.sorted()
            if sorted != (list[i].completed ?? []) {list[i].completed=sorted}
        }
        return list
    }
    /// Moments when the widget has something new to show.
    func ticks(_ now:Date)->[Date] {
        let first=Day(now).id
        var dates:Set<Date>=[now]
        for n in 1...3 {dates.insert(Day(first+n).date)}
        for row in rows where row.day<=first+1 && row.time>now {dates.insert(row.time.addingTimeInterval(1))}
        return Array(dates.sorted().prefix(40))
    }
}
extension PlanBoard {
    /// Example rows for the widget gallery.
    static func sample(_ now:Date)->PlanBoard {
        let today=Day(now).id
        func row(_ d:Int,_ m:Int,_ t:String,_ task:Bool,_ done:Bool=false)->PlanRow {
            PlanRow(event:UUID(),day:today+d,minute:m,title:t,task:task,done:done)
        }
        return PlanBoard(rows:[row(0,480,"Tưới cây ban công",true,true),row(0,630,"Họp nhóm thiết kế",false),row(0,900,"Đón con ở trường",true),row(0,1200,"Gọi điện cho mẹ",true),
                               row(1,540,"Khám răng định kỳ",false),row(3,1110,"Sinh nhật bà ngoại",false),row(6,480,"Đóng tiền điện",true)],until:today+span-1)
    }
}
