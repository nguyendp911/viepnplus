import Foundation

extension Reminder {
    var minutes:Int { min(1440,max(1,duration ?? 30)) }
    var clock:Int { hour*60+minute }
    var familyName:String { (member ?? "").trimmingCharacters(in:.whitespacesAndNewlines) }
    func done(_ day:Day)->Bool { completed?.contains(day.id) == true }
    func nextOpen(_ day:Day)->Int? {
        var n = day.id
        while n <= Day.range.upperBound, let d = next(n), Day.range.contains(d) {
            if !done(Day(d)) { return d }
            n = d+1
        }
        return nil
    }
}
func planTime(_ minutes:Int)->String {
    String(format:"%02d:%02d",minutes/60,minutes%60)
}
struct DayPlan {
    let day:Day
    let items:[Reminder]
    let spans:[Range<Int>]
    let clashes:Set<UUID>
    init(_ day:Day,_ events:[Reminder]) {
        self.day = day
        items = events.filter{$0.occurs(day)}.sorted{$0.clock < $1.clock}
        var busy:[(UUID,Range<Int>)] = []
        for delta in -1...1 where Day.range.contains(day.id+delta) {
            let date = Day(day.id+delta)
            for item in events where !item.done(date) && item.occurs(date) {
                let start = item.clock+delta*1440
                if start+item.minutes <= 0 {continue}
                busy.append((item.id,start..<(start+item.minutes)))
            }
        }
        var ids = Set<UUID>()
        busy.sort{$0.1.lowerBound < $1.1.lowerBound}
        for (i,left) in busy.enumerated() where left.1.lowerBound < 1440 {
            for right in busy.dropFirst(i+1) {
                if right.1.lowerBound >= left.1.upperBound { break }
                if right.1.lowerBound < 1440 { ids.insert(right.0) }
                if left.1.lowerBound >= 0 { ids.insert(left.0) }
            }
        }
        clashes = ids
        spans = busy.map{$0.1}
    }
    func free(_ start:Int,_ length:Int)->Bool {
        !spans.contains{$0.overlaps(start..<(start+length))}
    }
    func slots(from:Int,length:Int,until:Int = 1260)->[Int] {
        let first = ((max(0,from)+14)/15)*15
        var result:[Int] = []
        var i = first
        while i+length <= until {
            if free(i,length) { result.append(i); i += max(length,30) }
            else { i += 15 }
        }
        return result
    }
}
/// Paid public holidays for people who rest on Saturday and Sunday, with the days off in lieu.
/// Sources: Labour Code article 112 as amended in November 2026 (27/7 from 2027, 24/11 from 2026)
/// and the Ministry of Home Affairs notice of October 2026 for Tết and National Day 2027.
enum PublicHoliday {
    /// First and last day of the Tết break, counted from mùng một, where the government has announced it.
    private static let announced=[2027:-2...4]
    static func confirmed(_ year:Int)->Bool {announced[year] != nil}
    static func offs(_ year:Int)->[Int:String] {
        func solar(_ m:Int,_ d:Int)->Int? {
            vn.date(from:DateComponents(year:year,month:m,day:d)).map{Day($0).id}
        }
        var named:[Int:String] = [:]
        for (m,d,name) in [(1,1,"Tết Dương lịch"),(4,30,"Ngày Thống nhất"),(5,1,"Quốc tế Lao động"),(9,2,"Quốc khánh")] {
            if let id=solar(m,d) {named[id]=name}
        }
        if year>=2027,let id=solar(7,27) {named[id]="Thương binh Liệt sĩ"}
        if year>=2026,let id=solar(11,24) {named[id]="Ngày Văn hóa Việt Nam"}
        if let ancestors=Day.from(year,3,10,false) {named[ancestors.id]="Giỗ Tổ Hùng Vương"}
        if let national=solar(9,2) {
            // The second day of National Day goes to the side that makes the longer break.
            func length(_ extra:Int)->Int {
                func free(_ id:Int)->Bool {id==national || id==extra || Day(id).week>=5}
                var low=national,high=national
                while free(low-1) {low-=1}
                while free(high+1) {high+=1}
                return high-low
            }
            named[length(national-1)>length(national+1) ? national-1:national+1]="Quốc khánh"
        }
        let tet=Day.from(year,1,1,false)?.id
        if let tet=tet {
            for n in announced[year] ?? -1...3 where named[tet+n]==nil {named[tet+n]="Tết Nguyên đán"}
        }
        for id in named.keys.sorted() where Day(id).week>=5 {
            // The announced Tết break already includes its days in lieu.
            if named[id]=="Tết Nguyên đán" && announced[year] != nil {continue}
            var next=id+1
            while Day(next).week>=5 || named[next] != nil {next+=1}
            named[next]="Nghỉ bù "+(named[id] ?? "")
        }
        return named.filter{Day.range.contains($0.key)}
    }
}
struct LeavePlan:Identifiable {
    let id:Int
    let end:Int
    let leave:[Int]
    var total:Int {end-id+1}
    static func suggestions(_ day:Day,budget:Int)->[Self] {
        let limit = min(day.id+365,Day.range.upperBound)
        let holidays = PublicHoliday.offs(day.y).merging(PublicHoliday.offs(Day(limit).y)){a,_ in a}
        let off = Set((day.id...limit).filter{Day($0).week>=5 || holidays[$0] != nil})
        var options:[Self] = []
        for start in day.id...limit {
            var days:[Int] = []
            var end = start
            while end <= limit {
                if !off.contains(end) {
                    if days.count == budget { break }
                    days.append(end)
                }
                end += 1
            }
            if end-start >= 3 { options.append(Self(id:start,end:end-1,leave:days)) }
        }
        var picks:[Self] = []
        for p in options.sorted(by:{a,b in
            if a.total != b.total { return a.total > b.total }
            if a.leave.count != b.leave.count {return a.leave.count < b.leave.count}
            return a.id < b.id
        }) {
            if !picks.contains(where:{($0.id...$0.end).overlaps(p.id...p.end)}) {picks.append(p)}
            if picks.count == 5 {break}
        }
        return picks
    }
}

enum VietDraft {
    static func parse(_ input:String,now:Date)->Reminder? {
        let original = input.trimmingCharacters(in:.whitespacesAndNewlines)
        var s = original.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"vi_VN")).replacingOccurrences(of:"đ",with:"d")
        while let last = s.last, ".,!?".contains(last) {s.removeLast()}
        let today = Day(now)
        var hh = 8, mm = 0
        func cut(_ pattern:String)->[String]? {
            guard let regex = try? NSRegularExpression(pattern:pattern),let m = regex.firstMatch(in:s,range:NSRange(s.startIndex...,in:s)),let range = Range(m.range,in:s) else {return nil}
            let groups = (1..<m.numberOfRanges).map{ i -> String in
                guard let r = Range(m.range(at:i),in:s) else {return ""}
                return String(s[r])
            }
            s = String(s[..<range.lowerBound]).trimmingCharacters(in:.whitespaces)
            return groups
        }
        var length:Int?, early:Int?
        for _ in 0..<2 {
            if let g=cut(#"\s+nhac truoc (\d+) phut$"#) {
                guard early==nil,let m=Int(g[0]),[5,15,30,60].contains(m) else{return nil}
                early=m
            } else if let g=cut(#"\s+trong (\d+) (gio|phut)$"#) {
                guard length==nil,let m=Int(g[0]),(1...1440).contains(m) else{return nil}
                let minutes=m*(g[1]=="gio" ? 60:1)
                guard minutes<=1440 else{return nil}
                length=minutes
            }
        }
        var relative:Day?
        if let g=cut(#"\s+sau (\d+) (gio|phut)$"#) {
            guard let m=Int(g[0]),(1...10080).contains(m) else{return nil}
            let delta=m*(g[1]=="gio" ? 60:1)
            guard delta<=10080,(early ?? 0)<delta else{return nil}
            let target=now.addingTimeInterval(Double(delta*60))
            relative=Day(target)
            hh=vn.component(.hour,from:target)
            mm=vn.component(.minute,from:target)
        } else if let time = cut(#"\s+(?:luc\s+|vao\s+)?(\d{1,2})\s*(?:gio|h|:)\s*(\d{1,2})?\s*(?:phut)?\s*(sang|chieu|toi)?$"#) {
            hh = Int(time[0]) ?? 99
            mm = Int(time[1]) ?? 0
            if ["chieu","toi"].contains(time[2]) && hh < 12 {hh += 12}
            if time[2]=="sang" && hh==12 {hh = 0}
        } else if let time = cut(#"\s+luc\s+(\d{1,2})$"#) {hh = Int(time[0]) ?? 99}
        guard hh<24,mm<60 else { return nil }
        let passed = hh*60+mm <= vn.component(.hour,from:now)*60+vn.component(.minute,from:now)
        var date = today, mode = 0
        func exact(_ year:Int,_ month:Int,_ day:Int)->Day? {
            guard (1900...2100).contains(year),(1...12).contains(month),(1...31).contains(day),
                let raw = vn.date(from:DateComponents(year:year,month:month,day:day)) else {return nil}
            let value = Day(raw)
            return value.m == month && value.d == day ? value : nil
        }
        if let relative=relative {date=relative}
        else if let g=cut(#"\s+(?:vao\s+)?(?:ngay\s+)?(mung 1|mong 1|ram)\s+(?:hang|moi)\s+thang(?: am)?$"#) {
            let lunarDay=g[0]=="ram" ? 15:1
            guard let id=(today.id...min(today.id+32,Day.range.upperBound)).first(where:{
                ($0 != today.id || !passed) && Day($0).ld==lunarDay
            }) else{return nil}
            date=Day(id)
            mode=5
        } else if let g = cut(#"\s+(?:vao\s+)?ngay\s+(\d{1,2})\s+(?:hang|moi)\s+thang$"#),let d = Int(g[0]) {
            mode = 3
            guard let match = (0...12).compactMap({ i -> Day? in
                let month = today.shift(i)
                return exact(month.y,month.m,d)
            }).first(where:{ $0.id > today.id || ($0 == today && !passed) }) else {return nil}
            date = match
        } else if let g = cut(#"\s+(?:vao\s+)?(?:ngay\s+)?(\d{1,2})/(\d{1,2})(?:/(\d{4}))?$"#), let d=Int(g[0]),let m=Int(g[1]) {
            let y = Int(g[2]) ?? today.y
            guard let target = exact(y,m,d) else {return nil}
            date = target
            if g[2].isEmpty && (target.id < today.id || (target==today && passed)) {
                guard let next = exact(y+1,m,d) else {return nil}
                date = next
            }
        } else if cut(#"\s+(?:vao\s+)?(?:ngay\s+)?mai$"#) != nil {date = Day(today.id+1)}
        else if cut(#"\s+hom nay$"#) != nil {date = today}
        else if cut(#"\s+(?:hang|moi)\s+ngay$"#) != nil {mode = 1; date = Day(today.id+(passed ? 1:0))}
        else if let g = cut(#"\s+(thu (?:[2-7]|hai|ba|tu|nam|sau|bay)|chu nhat)(?:\s+(hang tuan|moi tuan))?$"#) {
            let week = ["thu hai","thu ba","thu tu","thu nam","thu sau","thu bay","chu nhat"].firstIndex(of:g[0]) ?? ((Int(g[0].suffix(1)) ?? 2)-2)
            var delta = (week-today.week+7)%7
            if delta==0 && passed { delta = 7 }
            date = Day(today.id+delta)
            mode = g[1].isEmpty ? 0 : 2
        } else {return nil}
        let prefix = ["nhac toi ","nhac minh ","nhac "].first(where:{s.hasPrefix($0)}) ?? ""
        let title = String(original.prefix(s.count).dropFirst(prefix.count)).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty,Day.range.contains(date.id) else {return nil}
        var item = Reminder(start:date.id,title:title,mode:mode,hour:hh,minute:mm)
        item.category = 7
        item.duration=length
        item.leadMinutes=early
        return item
    }
}

struct ScheduleAdvice {
    var checked = 0
    var conflicts:[Day] = []
    var alternatives:[Int] = []
    init(_ draft:Reminder, events:[Reminder], now:Date) {
        let today=Day(now)
        let first=max(today.id,draft.start)
        let last=min(first+62,Day.range.upperBound)
        guard first<=last else{return}
        let others=events.filter{$0.id != draft.id}
        var plans:[DayPlan]=[]
        for id in first...last {
            let date=Day(id)
            if draft.occurs(date) && !draft.done(date) {
                let plan=DayPlan(date,others)
                plans.append(plan)
                if !plan.free(draft.clock,draft.minutes) {conflicts.append(date)}
                if draft.mode==0 || plans.count==5 {break}
            }
        }
        checked=plans.count
        guard !conflicts.isEmpty else{return}
        let current=vn.component(.hour,from:now)*60+vn.component(.minute,from:now)
        let lower=plans.first?.day==today ? max(420,current+1):420
        let options=stride(from:lower+((15-lower%15)%15),through:1320-draft.minutes,by:15)
        let available=options.filter{ t in plans.allSatisfy{$0.free(t,draft.minutes)} }
        alternatives=Array(available.sorted{ abs($0-draft.clock)<abs($1-draft.clock) }.prefix(3)).sorted()
    }
}


struct PlanEntry:Identifiable {
    var id:UUID {event.id}
    let event:Reminder
    let due:Int?
    static func rows(_ events:[Reminder],today:Day,filter:Int,query:String)->[Self] {
        let text=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return events.compactMap { e -> Self? in
            if filter==1 && !e.occurs(today) {return nil}
            if filter==2 && e.priority != true {return nil}
            if filter==3 && e.familyName.isEmpty {return nil}
            let next=filter==1 ? today.id:e.nextOpen(today)
            if !text.isEmpty {
                let keys=[e.title,e.note,e.familyName,Day(e.start).label,Day(next ?? e.start).label]
                guard keys.contains(where:{$0.localizedStandardContains(text)}) else{return nil}
            }
            return Self(event:e,due:next)
        }.sorted { lhs,rhs in
            if lhs.due != rhs.due {return (lhs.due ?? Int.max)<(rhs.due ?? Int.max)}
            if lhs.due==nil && lhs.event.start != rhs.event.start {return lhs.event.start>rhs.event.start}
            if lhs.event.clock != rhs.event.clock {return lhs.event.clock<rhs.event.clock}
            return lhs.event.title.localizedStandardCompare(rhs.event.title) == .orderedAscending
        }
    }
}

/// Chooses which alerts to hand to iOS, which keeps only 64 per app.
struct AlertSlot {
    let time:Date
    let item:UUID
    let day:Int
    /// Giỗ, birthdays and other yearly dates must never be crowded out by daily chores.
    let vital:Bool
}
enum AlertQueue {
    /// Returns the chosen positions in time order, and the time of the first alert that did not fit.
    static func pick(_ slots:[AlertSlot],limit:Int)->(chosen:[Int],missed:Date?) {
        let order=slots.indices.sorted{slots[$0].time==slots[$1].time ? $0<$1:slots[$0].time<slots[$1].time}
        guard order.count>limit else{return (order,nil)}
        var chosen=Set<Int>()
        var firstDay:[UUID:Int]=[:]
        for i in order {firstDay[slots[i].item]=min(firstDay[slots[i].item] ?? Int.max,slots[i].day)}
        for i in order where slots[i].vital && slots[i].day==firstDay[slots[i].item] && chosen.count<limit*2/3 {chosen.insert(i)}
        var seen=Set(chosen.map{slots[$0].item})
        for i in order where chosen.count<limit && seen.insert(slots[i].item).inserted {chosen.insert(i)}
        for i in order where chosen.count<limit {chosen.insert(i)}
        return (order.filter(chosen.contains),order.first{!chosen.contains($0)}.map{slots[$0].time})
    }
}
