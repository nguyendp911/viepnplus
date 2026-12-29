import Foundation

/// A question for an elder. {x} is how the family calls that person.
struct StoryAsk:Identifiable,Hashable {
    let key:String
    let chapter:Int
    let title:String
    let ask:String
    /// What to ask next when the first answer is short.
    let hint:String
    /// Months of the lunar year in which this question comes first.
    var season:[Int]=[]
    /// Only for people who have children in the family tree.
    var parent=false
    var id:String {key}
    func text(_ name:String)->String {Self.fill(ask,name)}
    func more(_ name:String)->String {Self.fill(hint,name)}
    static func fill(_ raw:String,_ name:String)->String {
        let line=raw.replacingOccurrences(of:"{x}",with:name)
        return line.prefix(1).uppercased()+line.dropFirst()
    }

    static let chapters=["Tuổi thơ","Quê nhà","Trường lớp, bạn bè","Thương nhau","Nghề và làm ăn","Nuôi con","Bếp nhà","Tết và nếp nhà","Những ngày khó","Lời để lại","Chuyện kể thêm"]
    static let icons=["figure.and.child.holdinghands","house.fill","book.fill","heart.fill","hammer.fill","figure.2.and.child.holdinghands","fork.knife","sparkles","cloud.rain.fill","quote.bubble.fill","waveform"]
    static let loose=10
    private static func row(_ chapter:Int,_ list:[(String,String,String)],parent:Bool=false,season:[Int:[Int]]=[:])->[StoryAsk] {
        list.enumerated().map{i,q in StoryAsk(key:"\(chapter).\(i)",chapter:chapter,title:q.0,ask:q.1,hint:q.2,season:season[i] ?? [],parent:parent)}
    }
    // Keys are saved with every recording: add new questions at the end of a chapter, never in between.
    static let all:[StoryAsk]=[
        row(0,[
            ("Trò chơi hồi nhỏ","Hồi nhỏ {x} hay chơi trò gì nhất, chơi với những ai?","Đồ chơi {x} tự làm hay được ai cho?"),
            ("Kỷ niệm sớm nhất","Chuyện xa nhất trong đời mà {x} còn nhớ là chuyện gì?","Lúc đó {x} mấy tuổi, đang ở đâu?"),
            ("Tên gọi của mình","Ai đặt tên cho {x}, và tên đó có ý nghĩa gì?","Ở nhà {x} còn được gọi bằng tên nào khác không?"),
            ("Cha mẹ của {x}","Cha mẹ của {x} là người như thế nào?","Câu nào các cụ hay nói mà {x} nhớ đến giờ?"),
            ("Bị đòn vì nghịch","Hồi nhỏ {x} nghịch nhất là vụ gì, có bị đòn không?","Ai là người đứng ra bênh {x}?"),
            ("Một ngày của đứa trẻ","Một ngày hồi {x} mười tuổi bắt đầu và kết thúc ra sao?","{x} phải phụ việc gì trong nhà?"),
            ("Trung thu ngày xưa","Trung thu hồi {x} còn nhỏ có gì vui?","Lồng đèn hồi đó làm bằng gì?")
        ],season:[6:[8]]),
        row(1,[
            ("Ngôi nhà đầu tiên","Ngôi nhà hồi nhỏ của {x} trông như thế nào?","Từ cửa bước vào thì thấy gì trước tiên?"),
            ("Làng quê ngày ấy","Quê mình hồi {x} còn trẻ khác bây giờ ra sao?","Chỗ nào ở quê {x} nhớ nhất?"),
            ("Con đường, con sông","Có con đường, dòng sông hay gốc cây nào gắn với tuổi trẻ của {x}?","Ở đó đã có chuyện gì?"),
            ("Phiên chợ quê","Phiên chợ quê ngày xưa bán những gì, {x} thích nhất hàng nào?","Hồi đó một đồng mua được gì?"),
            ("Hàng xóm cũ","Hàng xóm nào ngày trước {x} quý nhất?","Bây giờ gia đình họ ở đâu?"),
            ("Lần đầu xa quê","Lần đầu {x} đi xa khỏi quê là đi đâu, vì việc gì?","Lúc lên đường ai tiễn {x}?"),
            ("Gốc gác họ mình","{x} nghe kể họ mình từ đâu tới, ai là người lập nghiệp đầu tiên?","Trong họ có ai được nhắc đến nhiều nhất?")
        ]),
        row(2,[
            ("Ngày đi học","Hồi đi học {x} đi bằng gì, trường lớp ra sao?","Trong cặp của {x} hồi đó có gì?"),
            ("Người thầy khó quên","Thầy cô nào {x} nhớ nhất, vì sao?","Thầy cô từng nói gì với {x}?"),
            ("Bạn thân thời trẻ","Người bạn thân nhất thời trẻ của {x} là ai?","Hai người quen nhau thế nào, giờ còn gặp không?"),
            ("Ước mơ hồi đó","Hồi mười tám, đôi mươi {x} mơ làm nghề gì?","Điều gì khiến {x} đi con đường khác?"),
            ("Bài hát, câu thơ","{x} còn thuộc bài hát hay câu thơ nào hồi trẻ không, đọc cho cả nhà nghe với?","{x} học được từ ai?"),
            ("Chiếc xe đầu tiên","Chiếc xe đầu tiên của {x} là xe gì, mua thế nào?","Lần đi xa nhất với nó là đi đâu?"),
            ("Bộ quần áo đẹp nhất","Bộ quần áo {x} quý nhất thời trẻ là bộ nào?","{x} mặc nó vào dịp gì?")
        ]),
        row(3,[
            ("Lần đầu gặp nhau","{x} gặp người bạn đời của mình lần đầu ở đâu?","Ấn tượng đầu tiên là gì?"),
            ("Ai ngỏ lời trước","Ngày ấy ai ngỏ lời trước, ngỏ thế nào?","Hai bên gia đình nói gì?"),
            ("Ngày cưới","Đám cưới của {x} ngày ấy ra sao?","Cỗ có món gì, ai đến dự?"),
            ("Bữa cơm đầu chung nhà","Những ngày đầu về ở chung nhà có gì lạ, có gì buồn cười?","Ai nấu bữa cơm đầu tiên?"),
            ("Lần giận nhau","Lần giận nhau lớn nhất là vì chuyện gì, làm hòa thế nào?","Ai là người nhường trước?"),
            ("Món quà nhớ mãi","Món quà nào người ấy tặng mà {x} nhớ mãi?","Bây giờ nó còn không?"),
            ("Bí quyết bên nhau","Theo {x}, điều gì giữ hai người ở với nhau lâu dài?","{x} muốn dặn gì cho đứa sắp cưới?")
        ],parent:true),
        row(4,[
            ("Đồng tiền đầu tiên","Đồng tiền đầu tiên {x} tự kiếm được là từ việc gì?","{x} đã tiêu nó vào đâu?"),
            ("Nghề của {x}","{x} đến với nghề của mình như thế nào?","Việc khó nhất của nghề là gì?"),
            ("Một ngày đi làm","Một ngày đi làm hồi đó của {x} ra sao?","Bữa trưa ăn gì, với ai?"),
            ("Lần tự hào nhất","Trong công việc, lần nào {x} thấy tự hào nhất?","Ai biết chuyện đó đầu tiên?"),
            ("Người giúp mình","Ai từng giúp {x} lúc làm ăn khó khăn?","{x} đã cảm ơn người đó thế nào?"),
            ("Lần làm hỏng việc","{x} từng làm hỏng việc gì mà giờ kể lại thấy buồn cười?","Sau đó {x} rút ra điều gì?"),
            ("Món đồ gắn với nghề","Có món đồ nghề nào {x} giữ đến giờ không?","Nó đã theo {x} bao nhiêu năm?")
        ]),
        row(5,[
            ("Ngày con chào đời","Ngày đứa con đầu lòng chào đời, {x} nhớ nhất điều gì?","Ai là người bế bé đầu tiên?"),
            ("Đặt tên cho con","Tên của các con được đặt như thế nào?","Có tên nào suýt nữa được chọn không?"),
            ("Hồi các con còn nhỏ","Các con của {x} hồi nhỏ mỗi đứa một tính ra sao?","Đứa nào hay làm {x} cười nhất?"),
            ("Đêm con ốm","Có đêm nào con ốm mà {x} nhớ mãi không?","Lúc đó {x} đã xoay xở thế nào?"),
            ("Lần phạt con","Có lần nào phạt con xong {x} thấy thương không?","Bây giờ nghĩ lại {x} có làm khác đi không?"),
            ("Ngày con rời nhà","Ngày con đi học xa hoặc lập gia đình, {x} thấy thế nào?","{x} đã dặn con câu gì?"),
            ("Lúc lên chức","Lần đầu bế cháu, {x} thấy thế nào?","Cháu giống ai nhất nhà?")
        ],parent:true),
        row(6,[
            ("Món tủ của {x}","Món nào {x} nấu mà cả nhà ai cũng khen, nấu thế nào?","Bí quyết nằm ở bước nào?"),
            ("Món ngày bé","Món nào hồi nhỏ {x} thèm nhất mà ít khi được ăn?","Ai là người nấu món đó?"),
            ("Bữa cơm nhà ngày xưa","Mâm cơm nhà mình ngày xưa thường có gì?","Ai ngồi đầu nồi xới cơm?"),
            ("Món của người đã khuất","Có món nào phải tay cụ nấu mới đúng vị không?","{x} còn nhớ cách nấu không?"),
            ("Mẹo bếp truyền tay","Có mẹo bếp núc nào {x} muốn truyền lại cho con cháu?","{x} học mẹo đó từ ai?"),
            ("Bữa ăn nhớ đời","Bữa ăn nào trong đời {x} nhớ nhất?","Hôm đó là dịp gì?"),
            ("Quà vặt ngày xưa","Quà vặt ngày xưa có những gì, {x} mê món nào?","Tiền mua quà ở đâu ra?")
        ]),
        row(7,[
            ("Tết ngày xưa","Tết hồi {x} còn nhỏ khác bây giờ thế nào?","Sáng mùng một cả nhà làm gì trước tiên?"),
            ("Nồi bánh chưng, bánh tét","Đêm canh nồi bánh ngày xưa có gì vui?","Ai là người gói đẹp nhất nhà?"),
            ("Lì xì đầu tiên","{x} còn nhớ phong bao lì xì nào hồi nhỏ không?","{x} đã làm gì với tiền đó?"),
            ("Cái Tết nhớ nhất","Cái Tết nào trong đời {x} nhớ nhất, vì sao?","Năm đó nhà mình có những ai?"),
            ("Nếp nhà mình","Nếp nào của nhà mình {x} mong con cháu giữ?","Nếp đó có từ đời ai?"),
            ("Ngày giỗ trong nhà","Ngày giỗ lớn nhất trong nhà là giỗ ai, ngày xưa làm thế nào?","{x} nhớ gì nhất về người đó?"),
            ("Nhớ người đã khuất","Rằm tháng bảy, {x} nhớ đến ai nhiều nhất?","{x} muốn con cháu biết gì về người ấy?")
        ],season:[0:[12,1],1:[12],2:[1],3:[12,1],6:[7]]),
        row(8,[
            ("Thời thiếu thốn","Thời khó khăn nhất nhà mình đã sống ra sao?","Có gì ăn thay cơm không?"),
            ("Mùa bão lũ","{x} đã trải qua trận bão hay trận lũ nào lớn?","Cả nhà đã lo cho nhau thế nào?"),
            ("Những năm loạn lạc","Những năm loạn lạc {x} đang ở đâu, làm gì?","Nếu không muốn nhắc lại, {x} kể một điều tốt đẹp gặp trong những năm đó nhé?"),
            ("Lần ốm nặng","{x} từng có lần ốm nặng nào không, ai chăm {x}?","Khỏi bệnh {x} muốn làm gì đầu tiên?"),
            ("Quyết định khó nhất","Quyết định khó nhất đời {x} là gì?","Nếu được chọn lại, {x} có chọn vậy không?"),
            ("Lòng tốt của người lạ","Có người lạ nào từng tốt với {x} mà {x} nhớ mãi?","{x} có gặp lại người đó không?"),
            ("Vượt qua nỗi buồn","Lúc buồn nhất, điều gì giúp {x} đứng dậy?","{x} sẽ nói gì với đứa cháu đang buồn?")
        ]),
        row(9,[
            ("Điều tự hào nhất","Nhìn lại, điều gì làm {x} tự hào nhất?","Có ai biết điều đó chưa?"),
            ("Lời dặn con cháu","{x} muốn dặn con cháu điều gì?","Điều nào {x} thấy quan trọng nhất?"),
            ("Lời cảm ơn","Có ai mà {x} muốn nói lời cảm ơn không?","Nếu người ấy đang nghe, {x} sẽ nói gì?"),
            ("Điều còn muốn làm","Bây giờ {x} còn muốn làm điều gì, đi đâu?","Cả nhà có thể giúp gì để {x} làm được?"),
            ("Kỷ vật trong nhà","Món đồ nào trong nhà có câu chuyện mà ít người biết?","{x} muốn để lại nó cho ai?"),
            ("Gửi cháu hai mươi năm sau","{x} muốn nói gì với cháu của hai mươi năm sau?","{x} mong lúc đó cháu là người thế nào?"),
            ("Một ngày hạnh phúc","Nếu được sống lại một ngày, {x} chọn ngày nào?","Hôm đó có những ai bên cạnh {x}?")
        ])
    ].flatMap{$0}
    static let byKey=Dictionary(uniqueKeysWithValues:all.map{($0.key,$0)})
}

/// What is known about one recording. The sound itself is Voices/<person>-<second>.m4a.
struct StoryTake:Codable,Equatable,Identifiable {
    var file:String
    var person:UUID
    /// Key of the question, or "own" for one the family wrote. Nothing when the elder just talked.
    var key:String?
    /// The words of the question as they were read out.
    var ask=""
    var title=""
    var note=""
    var seconds=0.0
    /// Left out of the audio book, still kept.
    var hidden=false
    /// Played on the day of remembrance.
    var keepsake=false
    var id:String {file}
    init(file:String,person:UUID,key:String?=nil,ask:String="",title:String="",seconds:Double=0) {
        self.file=file;self.person=person;self.key=key;self.ask=ask;self.title=title;self.seconds=seconds
    }
    private enum Keys:String,CodingKey {case file,person,key,ask,title,note,seconds,hidden,keepsake}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:Keys.self)
        file=try c.decode(String.self,forKey:.file)
        person=try c.decode(UUID.self,forKey:.person)
        key=try c.decodeIfPresent(String.self,forKey:.key)
        ask=try c.decodeIfPresent(String.self,forKey:.ask) ?? ""
        title=try c.decodeIfPresent(String.self,forKey:.title) ?? ""
        note=try c.decodeIfPresent(String.self,forKey:.note) ?? ""
        seconds=try c.decodeIfPresent(Double.self,forKey:.seconds) ?? 0
        hidden=try c.decodeIfPresent(Bool.self,forKey:.hidden) ?? false
        keepsake=try c.decodeIfPresent(Bool.self,forKey:.keepsake) ?? false
        guard let owner=Self.owner(file),owner==person,seconds.isFinite,seconds>=0 else{throw CocoaError(.coderInvalidValue)}
    }
    static func name(_ person:UUID,_ time:Int)->String {person.uuidString+"-"+String(time)+".m4a"}
    /// The person a file belongs to, or nothing when it is not one of ours.
    static func owner(_ file:String)->UUID? {
        guard file.hasSuffix(".m4a"),file.count>41,let id=UUID(uuidString:String(file.prefix(36))) else{return nil}
        let rest=file.dropFirst(36).dropLast(4)
        guard rest.first=="-",rest.count>1,rest.dropFirst().allSatisfy({$0.isASCII && $0.isNumber}) else{return nil}
        return id
    }
    var time:Double {Double(file.dropFirst(37).dropLast(4)) ?? 0}
    var date:Date {Date(timeIntervalSince1970:time)}
    var day:Int {Day(date).id}
    var question:StoryAsk? {key.flatMap{StoryAsk.byKey[$0]}}
    var chapter:Int {question?.chapter ?? StoryAsk.loose}
    var shown:String {
        if !title.isEmpty {return title}
        return ask.isEmpty ? "Lời kể ngày "+Day(day).label:ask
    }
}

struct StoryBook:Codable,Equatable {
    struct Own:Codable,Equatable,Identifiable {
        var id=UUID()
        var person:UUID
        var ask:String
    }
    struct Pass:Codable,Equatable {
        var person:UUID
        var key:String
        var week:Int
    }
    struct Call:Codable,Equatable {
        var person:UUID
        var name:String
    }
    var takes=[StoryTake]()
    var own=[Own]()
    var passes=[Pass]()
    var calls=[Call]()
    /// Who is asked in turn. Nothing means the app proposes the elders.
    var tellers:[UUID]?

    init(){}
    private enum Keys:String,CodingKey {case takes,own,passes,calls,tellers}
    init(from decoder:Decoder)throws {
        let c=try decoder.container(keyedBy:Keys.self)
        takes=try c.decodeIfPresent([StoryTake].self,forKey:.takes) ?? []
        own=try c.decodeIfPresent([Own].self,forKey:.own) ?? []
        passes=try c.decodeIfPresent([Pass].self,forKey:.passes) ?? []
        calls=try c.decodeIfPresent([Call].self,forKey:.calls) ?? []
        tellers=try c.decodeIfPresent([UUID].self,forKey:.tellers)
        guard Set(takes.map(\.file)).count==takes.count else{throw CocoaError(.coderInvalidValue)}
    }

    // MARK: People
    /// Weeks begin on Monday.
    static func week(_ day:Int)->Int {(day+70003)/7}
    static func monday(_ week:Int)->Int {week*7-70003}
    /// The elders who are still with the family: those with grandchildren or over 55, else the parents.
    static func proposed(_ graph:KinGraph,today:Int)->[UUID] {
        let living=graph.people.filter{$0.memorial==nil}
        func old(_ p:Kin)->Bool {p.birthday.map{today-$0>=55*365} ?? false}
        func grand(_ p:Kin)->Bool {(graph.children[p.id] ?? []).contains{!(graph.children[$0] ?? []).isEmpty}}
        var list=living.filter{old($0) || grand($0)}
        if list.isEmpty {list=living.filter{!(graph.children[$0.id] ?? []).isEmpty}}
        return list.sorted{a,b in
            let left=(graph.levels[a.id] ?? 1,a.birthday ?? 0,a.id.uuidString),right=(graph.levels[b.id] ?? 1,b.birthday ?? 0,b.id.uuidString)
            return left<right
        }.map(\.id)
    }
    func asked(_ graph:KinGraph,today:Int)->[UUID] {
        guard let chosen=tellers else{return Self.proposed(graph,today:today)}
        return chosen.filter{graph.byID[$0] != nil}
    }
    static func address(_ p:Kin,_ graph:KinGraph,today:Int)->String {
        let below=graph.children[p.id] ?? []
        let grand=below.contains{!(graph.children[$0] ?? []).isEmpty} || (p.birthday.map{today-$0>=60*365} ?? false)
        switch p.gender {
        case .male where grand:return "ông"
        case .female where grand:return "bà"
        case .male where !below.isEmpty:return "ba"
        case .female where !below.isEmpty:return "mẹ"
        default:
            let known=(p.nickname ?? "").trimmingCharacters(in:.whitespaces)
            return known.isEmpty ? p.name.split(separator:" ").last.map(String.init) ?? p.name:known
        }
    }
    func call(_ p:Kin,_ graph:KinGraph,today:Int)->String {
        calls.last{$0.person==p.id}?.name ?? Self.address(p,graph,today:today)
    }
    mutating func setCall(_ person:UUID,_ name:String) {
        calls.removeAll{$0.person==person}
        let clean=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(24))
        if !clean.isEmpty {calls.append(Call(person:person,name:clean))}
    }

    // MARK: The question of the week
    struct Prompt:Equatable {
        var key:String
        var chapter:Int
        var title:String
        var ask:String
        var hint:String
    }
    func told(_ person:UUID,in week:Int)->Bool {takes.contains{$0.person==person && Self.week($0.day)==week}}
    private static func rank(_ person:UUID,_ key:String)->UInt64 {
        // The same everywhere and at every launch, unlike the hash of the language.
        (person.uuidString+key).utf8.reduce(0xcbf2_9ce4_8422_2325){($0^UInt64($1)) &* 0x100_0000_01b3}
    }
    /// The same question all week, a new one on Monday. Telling a story or asking for another moves to the next.
    func prompt(_ p:Kin,_ graph:KinGraph,week:Int)->Prompt? {
        let day=min(Day.range.upperBound,max(Day.range.lowerBound,Self.monday(week)))
        let name=call(p,graph,today:day)
        if let mine=own.first(where:{$0.person==p.id}) {
            return Prompt(key:"own",chapter:StoryAsk.loose,title:"Câu hỏi của gia đình",ask:mine.ask,hint:"Cứ để người kể nói hết, đừng vội hỏi câu khác.")
        }
        let used=Set(takes.filter{$0.person==p.id}.compactMap(\.key))
        let resting=Set(passes.filter{$0.person==p.id && week-$0.week<26}.map(\.key))
        let parent = !(graph.children[p.id] ?? []).isEmpty
        let fresh=StoryAsk.all.filter{!used.contains($0.key) && (!$0.parent || parent)}
        var open=fresh.filter{!resting.contains($0.key)}
        if open.isEmpty {open=fresh}
        guard !open.isEmpty else{return nil}
        let step=week+passes.filter{$0.person==p.id && $0.week==week}.count+takes.filter{$0.person==p.id && Self.week($0.day)==week}.count
        func turn(_ list:[StoryAsk],_ n:Int)->StoryAsk {
            list.sorted{Self.rank(p.id,$0.key)<Self.rank(p.id,$1.key)}[n%list.count]
        }
        let month=Day(day+3).lm
        let now=open.filter{$0.season.contains(month)}
        let pick:StoryAsk
        if !now.isEmpty {pick=turn(now,step)} else {
            let rest=open.filter{$0.season.isEmpty}
            let list=rest.isEmpty ? open:rest
            let chapters=Set(list.map(\.chapter)).sorted()
            let chapter=chapters[step%chapters.count]
            pick=turn(list.filter{$0.chapter==chapter},step/max(1,chapters.count))
        }
        return Prompt(key:pick.key,chapter:pick.chapter,title:StoryAsk.fill(pick.title,name),ask:pick.text(name),hint:pick.more(name))
    }
    mutating func pass(_ person:UUID,_ key:String,week:Int) {
        if key=="own" {
            if let i=own.firstIndex(where:{$0.person==person}) {own.remove(at:i)}
            return
        }
        passes.removeAll{($0.person==person && $0.key==key) || week-$0.week>=26}
        passes.append(Pass(person:person,key:key,week:week))
    }
    mutating func add(_ take:StoryTake) {
        takes.removeAll{$0.file==take.file}
        takes.append(take)
        // A question written by the family is asked once.
        if take.key=="own",let i=own.firstIndex(where:{$0.person==take.person && $0.ask==take.ask}) {own.remove(at:i)}
    }
    mutating func mark(_ file:String,_ on:Bool) {
        guard let person=takes.first(where:{$0.file==file})?.person else{return}
        for i in takes.indices where takes[i].person==person {takes[i].keepsake=on && takes[i].file==file}
    }

    // MARK: Reading
    /// Every sound file on the phone, with what is known about it. Files without a line are older recordings.
    func shelf(_ files:[String])->[StoryTake] {
        let known=Dictionary(takes.map{($0.file,$0)},uniquingKeysWith:{a,_ in a})
        return files.compactMap{f in StoryTake.owner(f).map{known[f] ?? StoryTake(file:f,person:$0)}}
    }
    /// The order of the audio book: through life, then in the order they were told.
    static func ordered(_ list:[StoryTake])->[StoryTake] {
        let place=Dictionary(uniqueKeysWithValues:StoryAsk.all.enumerated().map{($0.element.key,$0.offset)})
        return list.sorted{a,b in
            let left=(a.chapter,place[a.key ?? ""] ?? 0,a.time,a.file),right=(b.chapter,place[b.key ?? ""] ?? 0,b.time,b.file)
            return left<right
        }
    }
    static func keepsake(_ list:[StoryTake])->StoryTake? {
        list.first(where:\.keepsake) ?? list.filter{!$0.hidden}.max{$0.time<$1.time}
    }

    // MARK: The weekly reminder
    struct Nudge:Equatable {
        var time:Date
        var person:UUID
        var name:String
        var ask:String
    }
    /// The person whose turn it is.
    func turn(_ graph:KinGraph,week:Int)->UUID? {
        let list=asked(graph,today:Self.monday(week)).filter{graph.byID[$0]?.memorial==nil}
        return list.isEmpty ? nil:list[week%list.count]
    }
    func nudges(_ graph:KinGraph,now:Date,weekday:Int,hour:Int,count:Int=6)->[Nudge] {
        let first=Self.week(Day(now).id)
        var list=[Nudge]()
        for w in first..<first+count+1 where list.count<count {
            let day=Self.monday(w)+min(6,max(0,weekday))
            guard Day.range.contains(day) else{break}
            let time=Day(day).date.addingTimeInterval(Double(min(23,max(0,hour))*3600))
            guard time>now,let id=turn(graph,week:w),let p=graph.byID[id],!told(id,in:w),let q=prompt(p,graph,week:w) else{continue}
            list.append(Nudge(time:time,person:id,name:call(p,graph,today:day),ask:q.ask))
        }
        return list
    }
    /// Used by a restore: only adds what is missing.
    func adding(_ other:StoryBook)->StoryBook {
        var book=self
        let files=Set(takes.map(\.file)),asks=Set(own.map(\.id)),named=Set(calls.map(\.person)),marked=Set(takes.filter(\.keepsake).map(\.person))
        book.takes+=other.takes.filter{!files.contains($0.file)}.map{t in
            var t=t
            if marked.contains(t.person) {t.keepsake=false}
            return t
        }
        book.own+=other.own.filter{!asks.contains($0.id)}
        book.calls+=other.calls.filter{!named.contains($0.person)}
        book.passes+=other.passes.filter{p in !passes.contains{$0.person==p.person && $0.key==p.key}}
        if book.tellers==nil {book.tellers=other.tellers}
        return book
    }
}
