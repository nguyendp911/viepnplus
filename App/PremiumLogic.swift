import Foundation

extension Reminder {
    var validPremiumFields:Bool {
        (-1_000_000_000_000...1_000_000_000_000).contains(money ?? 0)
            && (0...1440).contains(leaveBefore ?? 0)
            && LifePlanner.areas.indices.contains(lifeArea ?? 0)
            && Wallet.groups.indices.contains(spend ?? 0)
            && (0...2).contains(alarm ?? 0)
    }
}

struct WorkRequest:Identifiable {
    let id=UUID()
    var title:String
    var minutes:Int
    var urgent:Bool
    var deadline:Int
}
enum LifePlanner {
    static func pack(_ tasks:[WorkRequest],around events:[Reminder],from now:Date)->([Reminder],[String]) {
        let start=Day(now).safe
        var output=[Reminder](),missed=[String]()
        let time=vn.component(.hour,from:now)*60+vn.component(.minute,from:now)+5
        for t in tasks.sorted(by:{a,b in a.urgent==b.urgent ? a.deadline<b.deadline:a.urgent}) {
            var found=false
            if t.deadline>=start.id {
                for n in start.id...min(t.deadline,start.id+30) {
                    let plan=DayPlan(Day(n),events+output)
                    let earliest=n==start.id ? max(480,time):480
                    guard let slot=plan.slots(from:earliest,length:t.minutes,until:1200).first else{continue}
                    output.append(Reminder(start:n,title:t.title,hour:slot/60,minute:slot%60,duration:t.minutes,priority:t.urgent,category:7,lifeArea:0))
                    found=true;break
                }
            }
            if !found {missed.append(t.title)}
        }
        return (output,missed)
    }
    static let areas=["Công việc","Gia đình","Nghỉ ngơi","Khác"]
    static func summary(_ events:[Reminder],from first:Int)->[Int] {
        var total=[Int](repeating:0,count:4)
        for day in (first-1)...(first+6) {
            for e in events where e.money==nil && e.occurs(Day(day)){
                let start=(day-first)*1440+e.clock
                let index=e.lifeArea ?? (!e.familyName.isEmpty ? 1:e.shiftBatch != nil || e.category==7 ? 0:3)
                total[min(3,max(0,index))]+=max(0,min(7*1440,start+e.minutes)-max(0,start))
            }
        }
        return total
    }
    static let shifts=["Nghỉ","Sáng","Chiều","Đêm"]
    static func rotation(day:Int,pattern:[Int],hours:[Int],span:Int,length:Int,extra:Int)->[Reminder] {
        guard !pattern.isEmpty,hours.count==4 else{return []}
        let batch=UUID()
        var result=[Reminder]()
        for i in 0..<max(0,span) where Day.range.contains(day+i) {
            let index=pattern[i%pattern.count]
            guard index>0 && shifts.indices.contains(index) else{continue}
            result.append(Reminder(start:day+i,title:"Ca "+shifts[index].lowercased(),hour:hours[index],color:index,
               duration:min(1440,length*60+extra),category:3,shiftBatch:batch,lifeArea:0))
        }
        return result
    }
    static func korea(_ day:Day)->String? {
        let key=day.m*100+day.d
        let fixed=[101:"Năm mới",301:"Phong trào 1/3",505:"Tết Thiếu nhi",606:"Tưởng niệm",815:"Quang phục",1003:"Lập quốc",1009:"Ngày chữ Hàn",1225:"Giáng sinh"]
        if let name=fixed[key] {return name}
        // Major festival dates, distinct from the Vietnamese lunar calendar.
        return [20260217:"Seollal · 설날",20260524:"Phật đản",20260925:"Chuseok · 추석",
                20270207:"Seollal · 설날",20270513:"Phật đản",20270915:"Chuseok · 추석"][day.y*10000+key]
    }
    static func scan(_ raw:String,base:Day)->Reminder {
        let text=raw.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"vi_VN"))
        func groups(_ pattern:String)->[Int]? {
            guard let re=try? NSRegularExpression(pattern:pattern),
                  let hit=re.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)) else{return nil}
            return (1..<hit.numberOfRanges).map{i in
                guard let range=Range(hit.range(at:i),in:text) else{return 0}
                return Int(text[range]) ?? 0
            }
        }
        var d=base
        if let parts=groups(#"\b(\d{1,2})\s*(?:[/.\-]|thang)\s*(\d{1,2})\s*(?:[/.\-]|nam)\s*(\d{4}|\d{2})\b"#) {
            let y=parts[2]<100 ? 2000+parts[2]:parts[2]
            if let date=vn.date(from:DateComponents(year:y,month:parts[1],day:parts[0])),
               Day(date).m==parts[1],Day(date).d==parts[0],Day.range.contains(Day(date).id){d=Day(date)}
        }
        let clock=groups(#"\b([01]?\d|2[0-3])\s*(?:h|:|gio)\s*([0-5]\d)?\b"#) ?? [8,0]
        let title=raw.split(separator:"\n").first.map{String($0.prefix(80))} ?? ""
        return Reminder(start:d.id,title:title,note:String(raw.prefix(1800)),hour:clock[0],minute:clock[1])
    }
    static func weeks(_ birth:Day,_ reference:Day)->Int {max(0,(reference.id-birth.id)/7)}
}

struct CloudChange:Codable,Equatable {
    var id:UUID
    var stamp:Date
    var source:String
    var row:Reminder?
    static func merge(_ left:[Self],_ right:[Self])->[Self] {
        var byID=[UUID:Self]()
        for op in left+right {
            if let old=byID[op.id],old.stamp>op.stamp || (old.stamp==op.stamp && old.source>=op.source) {continue}
            byID[op.id]=op
        }
        return byID.values.sorted{$0.id.uuidString<$1.id.uuidString}
    }
}

struct WalletLine:Identifiable {
    let item:Reminder
    let day:Int
    var amount:Int {item.money ?? 0}
    var id:String {item.id.uuidString+String(day)}
}
enum Wallet {
    static let groups=["Khác","Nhà ở","Điện nước","Ăn uống","Đi lại","Học hành","Sức khỏe","Hiếu hỉ","Mua sắm"]
    static let icons=["ellipsis","house.fill","bolt.fill","fork.knife","car.fill","book.fill","cross.case.fill","gift.fill","bag.fill"]
    /// Every payment of the month, so that weekly and daily entries are counted each time.
    static func month(_ events:[Reminder],of day:Day)->[WalletLine] {
        let rows=events.filter{$0.money != nil}
        return (day.first..<day.first+day.count).flatMap{id in rows.filter{$0.occurs(Day(id))}.map{WalletLine(item:$0,day:id)}}
    }
    static func spent(_ lines:[WalletLine])->Int {-lines.map(\.amount).filter{$0<0}.reduce(0,+)}
    static func earned(_ lines:[WalletLine])->Int {lines.map(\.amount).filter{$0>0}.reduce(0,+)}
    static func byGroup(_ lines:[WalletLine])->[(group:Int,total:Int)] {
        var sum=[Int](repeating:0,count:groups.count)
        for line in lines where line.amount<0 {
            let g=line.item.spend ?? 0
            sum[groups.indices.contains(g) ? g:0]-=line.amount
        }
        return sum.indices.filter{sum[$0]>0}.map{($0,sum[$0])}.sorted{$0.1>$1.1}
    }
}
