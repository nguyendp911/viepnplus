import AppIntents

/// Answers for Siri, Spotlight and the Shortcuts app. They read the built-in almanac and need no network.
struct LunarDateIntent:AppIntent {
    static var title:LocalizedStringResource="Hôm nay âm lịch ngày mấy"
    static var description=IntentDescription("Đọc ngày âm lịch, can chi và ngày lễ.")
    @Parameter(title:"Ngày dương lịch") var date:Date?
    static var parameterSummary:some ParameterSummary {Summary("Xem ngày âm của \(\.$date)")}
    func perform() async throws->some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let day=Day(date ?? Date()).safe
        let lead=date==nil ? "Hôm nay":"Ngày \(day.d) tháng \(day.m)"
        let month=day.lm==1 ? "Giêng":day.lm==12 ? "Chạp":String(day.lm)
        let number=day.ld<=10 ? "mùng \(day.ld)":"ngày \(day.ld)"
        let leap=day.leap ? " nhuận":""
        var text="\(lead) là \(number) tháng \(month)\(leap) năm \(day.yearName), ngày \(day.name)."
        if !day.holiday.isEmpty {text+=" "+day.holiday+"."}
        return .result(value:text,dialog:IntentDialog(stringLiteral:text))
    }
}
struct NextOfferingIntent:AppIntent {
    static var title:LocalizedStringResource="Bao giờ đến rằm, mùng một"
    static var description=IntentDescription("Cho biết ngày rằm và mùng một sắp tới.")
    func perform() async throws->some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let today=Day.today
        func next(_ n:Int)->Day? {(today.id..<today.id+32).map{Day($0)}.first{$0.ld==n}}
        func say(_ name:String,_ d:Day?)->String {
            guard let d=d else{return ""}
            let gap=d.id-today.id
            if gap==0 {return "\(name) là hôm nay. "}
            if gap==1 {return "\(name) là ngày mai. "}
            return "\(name) còn \(gap) ngày, vào \(weekdays[d.week].lowercased()) \(d.d)/\(d.m). "
        }
        let full=next(15),new=next(1)
        let first=say("Rằm",full),second=say("Mùng một",new)
        let sooner=(full?.id ?? 0)<(new?.id ?? 0)
        let text=(sooner ? first+second:second+first).trimmingCharacters(in:.whitespaces)
        return .result(value:text,dialog:IntentDialog(stringLiteral:text))
    }
}
struct TetIntent:AppIntent {
    static var title:LocalizedStringResource="Còn bao nhiêu ngày nữa đến Tết"
    static var description=IntentDescription("Đếm ngày đến mùng một Tết Nguyên đán.")
    func perform() async throws->some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let today=Day.today,left=today.tet
        let date=Day(today.id+left).label
        let text=left==0 ? "Hôm nay là mùng một Tết. Chúc mừng năm mới!":"Còn \(left) ngày nữa đến Tết, mùng một là ngày \(date)."
        return .result(value:left,dialog:IntentDialog(stringLiteral:text))
    }
}
struct ViePNShortcuts:AppShortcutsProvider {
    static var appShortcuts:[AppShortcut] {
        AppShortcut(intent:LunarDateIntent(),phrases:[
            "Hôm nay âm lịch ngày mấy \(.applicationName)",
            "Xem ngày âm trong \(.applicationName)",
            "Lunar date in \(.applicationName)"],shortTitle:"Ngày âm hôm nay",systemImageName:"moon.stars.fill")
        AppShortcut(intent:NextOfferingIntent(),phrases:[
            "Bao giờ đến rằm \(.applicationName)",
            "Next full moon in \(.applicationName)"],shortTitle:"Rằm và mùng một",systemImageName:"moonphase.full.moon")
        AppShortcut(intent:TetIntent(),phrases:[
            "Còn bao nhiêu ngày đến Tết \(.applicationName)",
            "Days until Tet in \(.applicationName)"],shortTitle:"Đếm ngày đến Tết",systemImageName:"party.popper.fill")
    }
}
