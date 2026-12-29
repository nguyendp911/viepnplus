import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// Lays out the whole family on one large sheet for printing. Nothing here draws or reads files.

enum TreePaper:Int,CaseIterable {
    case auto,a3,a2,a1,a0,roll
    var title:String {["Tự chọn","A3","A2","A1","A0","Cuộn dài"][rawValue]}
    /// Short and long side in millimetres.
    var sides:(CGFloat,CGFloat) {[(297,420),(297,420),(420,594),(594,841),(841,1189),(841,1189)][rawValue]}
}
enum TreeStyle:Int,CaseIterable {
    case scroll,jade,plain
    var title:String {["Giấy điệp","Ngọc bích","Nền trắng"][rawValue]}
    var note:String {["Đỏ son và vàng","Xanh sẫm, chữ vàng","Tiết kiệm mực"][rawValue]}
    var paper:Ink {[Ink(0xf8eed6),Ink(0x0b3b36),Ink(0xffffff)][rawValue]}
    var edge:Ink {[Ink(0xf0dfb8),Ink(0x072a28),Ink(0xffffff)][rawValue]}
    var title1:Ink {[Ink(0xa8260f),Ink(0xffe19c),Ink(0x8f2412)][rawValue]}
    var line:Ink {[Ink(0xb0803a),Ink(0xd9b46a),Ink(0x8a7350)][rawValue]}
    var text:Ink {[Ink(0x2a1f14),Ink(0x22302c),Ink(0x1c1c1c)][rawValue]}
    var soft:Ink {[Ink(0x7a6446),Ink(0x5f6f68),Ink(0x666666)][rawValue]}
    /// Words written straight on the paper.
    var onPaper:Ink {[Ink(0x6a4a22),Ink(0xe9d9ae),Ink(0x555555)][rawValue]}
    var card:Ink {[Ink(0xfffdf6),Ink(0xfbf7ec),Ink(0xffffff)][rawValue]}
    var banner:Ink {[Ink(0xa8260f),Ink(0x7c1f10),Ink(0x8f2412)][rawValue]}
}
struct TreeOptions:Equatable {
    var title=""
    var style=TreeStyle.scroll
    var paper=TreePaper.auto
    var portraits=true
    /// Prints the lunar day of each death anniversary.
    var memorials=true
    var couplet=true
}

struct TreePlan {
    struct Card {
        let person:Kin
        var x:CGFloat
        var y:CGFloat
        let blood:Bool
    }
    /// One person, or a couple side by side, or a block of brothers and sisters without families of their own.
    private struct Unit {
        var people:[UUID] {rows.flatMap{$0}}
        var rows:[[UUID]]
        var block=false
        var level=0
        var width:CGFloat
        var height:CGFloat
        var x:CGFloat=0
    }
    private struct Edge {
        let from:Int
        let to:Int
        /// Where the line leaves the parents and meets the child, from the middle of each unit.
        let out:CGFloat
        let into:CGFloat
        let role:Int
    }
    let graph:KinGraph
    let options:TreeOptions
    let measure:PrintMeasure
    private(set) var cards=[Card]()
    /// Size of the tree itself, before it is scaled to the paper.
    private(set) var extent=CGSize.zero
    private(set) var bands=[(name:Int,y:CGFloat,height:CGFloat)]()
    /// Light panels behind blocks of brothers and sisters.
    private var panels=[CGRect]()
    private var links=[(trace:Trace,role:Int,start:[CGPoint])]()
    private var weddings=[(CGPoint,CGPoint)]()

    // Everything below is in units where a name is written at 11 points.
    static let cardWidth:CGFloat=104,pairGap:CGFloat=16,near:CGFloat=16,far:CGFloat=38,levelGap:CGFloat=52,rowGap:CGFloat=14
    private let nameStyle=PrintType(size:11,weight:1)
    private let lineStyle=PrintType(size:8.2,serif:false)
    private var portrait:CGFloat {options.portraits ? 46:0}

    static func lines(_ p:Kin,memorials:Bool)->[String] {
        var out=[String]()
        if let name=p.nickname,!name.isEmpty {out.append("“"+name+"”")}
        if !p.years.isEmpty {out.append(p.years)}
        if memorials,let end=p.memorial {let d=Day(end);out.append("Giỗ \(d.ld)/\(d.lm) âm")}
        return out
    }
    private func height(_ p:Kin)->CGFloat {
        let w=Self.cardWidth-12
        var h:CGFloat=8+measure(p.name,nameStyle,w).height
        for line in Self.lines(p,memorials:options.memorials) {h+=1.5+measure(line,lineStyle,w).height}
        return h+8+(options.portraits ? portrait*0.55:0)
    }
    /// Space above a card taken by the top half of its portrait.
    private var rise:CGFloat {portrait*0.45}

    init(_ whole:KinGraph,options:TreeOptions,from root:UUID?=nil,measure:@escaping PrintMeasure) {
        self.options=options;self.measure=measure
        graph=root.flatMap{Self.branch(whole,$0)} ?? whole
        // A large family makes a very long sheet; stacking the youngest brothers and sisters brings it back to a shape that fits a wall.
        for density in 0...2 {
            cards=[];bands=[];panels=[];links=[];weddings=[];cardHeights=[:];extent = .zero
            layout(density)
            if extent.width<=2600 || extent.width<=extent.height*2.4 {break}
        }
    }
    /// The chosen person, their partner, and everyone who descends from them with partners.
    static func branch(_ graph:KinGraph,_ root:UUID)->KinGraph? {
        guard graph.byID[root] != nil else{return nil}
        var keep=Set<UUID>(),queue=[root]
        while let id=queue.popLast() {
            guard keep.insert(id).inserted else{continue}
            queue+=graph.children[id] ?? []
        }
        for id in keep {if let mate=graph.byID[id]?.spouse {keep.insert(mate)}}
        let rows=graph.people.filter{keep.contains($0.id)}.map {row in
            var p=row
            p.parents=p.parents.filter{keep.contains($0.id)}
            p.siblings=p.siblings.map{$0.intersection(keep)}
            return p
        }
        return try? KinGraph(rows)
    }

    // MARK: Layout

    private mutating func layout(_ density:Int) {
        guard !graph.people.isEmpty else{return}
        var units=[Unit](),home=[UUID:Int]()
        var tall=[UUID:CGFloat]()
        for p in graph.people {tall[p.id]=height(p)}
        // Childless brothers and sisters of a large family stand in a block, so that the sheet does not become a ribbon.
        func alone(_ p:Kin)->Bool {
            guard (graph.children[p.id] ?? []).isEmpty else{return false}
            guard let mate=p.spouse.flatMap({graph.byID[$0]}) else{return true}
            return density==2 && mate.parents.isEmpty && (graph.children[mate.id] ?? []).isEmpty
        }
        let families=Dictionary(grouping:graph.people.filter{!$0.parents.isEmpty && alone($0)}){$0.parents.map{$0.id.uuidString+$0.role.rawValue}.sorted().joined()}
        var blocks=[UUID:[UUID]]()
        for (_,kids) in families where kids.count>[5,2,1][density] {
            let ids=graph.sorted(kids.map(\.id)).map(\.id)
            for id in ids {blocks[id]=ids}
        }
        for p in graph.people where home[p.id]==nil {
            if let ids=blocks[p.id] {
                let couples=ids.contains{graph.byID[$0]?.spouse != nil}
                let root=Int(ceil(Double(ids.count).squareRoot()))
                let columns=couples ? 1:density==0 ? min(5,max(3,root)):density==1 ? min(3,max(2,root)):max(1,min(3,root-1))
                let lines=stride(from:0,to:ids.count,by:columns).map{start->[UUID] in
                    let part=Array(ids[start..<min(start+columns,ids.count)])
                    return couples ? part+part.compactMap{graph.byID[$0]?.spouse}:part
                }
                let h=lines.reduce(CGFloat(0)){$0+($1.compactMap{tall[$0]}.max() ?? 0)+rise}+Self.rowGap*CGFloat(lines.count-1)
                let widest=CGFloat(lines.map(\.count).max() ?? 1)
                for id in lines.flatMap({$0}) {home[id]=units.count}
                units.append(Unit(rows:lines,block:true,width:widest*Self.cardWidth+(widest-1)*Self.near,height:h))
                continue
            }
            var pair=[p.id]
            if let mate=p.spouse.flatMap({graph.byID[$0]}) {pair=p.gender == .female || (p.gender == .unspecified && mate.gender == .male) ? [mate.id,p.id]:[p.id,mate.id]}
            for id in pair {home[id]=units.count}
            units.append(Unit(rows:[pair],width:CGFloat(pair.count)*Self.cardWidth+CGFloat(pair.count-1)*Self.pairGap,height:(pair.compactMap{tall[$0]}.max() ?? 0)+rise))
        }
        func middle(_ unit:Int,_ id:UUID)->CGFloat {
            let u=units[unit]
            if u.block || u.people.count==1 {return 0}
            return (u.people[0]==id ? -1:1)*(Self.cardWidth+Self.pairGap)/2
        }
        // Lines between families
        var edges=[Edge]()
        for p in graph.people {
            guard let to=home[p.id],!units[to].block || units[to].people[0]==p.id else{continue}
            for (unit,group) in Dictionary(grouping:p.parents,by:{home[$0.id] ?? -1}).sorted(by:{$0.key<$1.key}) where unit>=0 && unit != to {
                let both=Set(group.map(\.id)).count==2
                edges.append(Edge(from:unit,to:to,out:both ? 0:middle(unit,group[0].id),into:middle(to,p.id),role:group.map{$0.role.family}.max() ?? 0))
            }
        }
        // Generations: a couple stands on one row, below all of its parents. Marriages inside a family can make a loop, which is cut.
        var out=[[Int]](repeating:[],count:units.count)
        for (i,e) in edges.enumerated() {out[e.from].append(i)}
        var state=[Int](repeating:0,count:units.count),order=[Int](),loose=Set<Int>()
        for start in units.indices where state[start]==0 {
            var stack=[(start,0)];state[start]=1
            while let (u,n)=stack.last {
                if n<out[u].count {
                    stack[stack.count-1].1+=1
                    let i=out[u][n],v=edges[i].to
                    if state[v]==0 {state[v]=1;stack.append((v,0))} else if state[v]==1 {loose.insert(i)}
                } else {state[u]=2;order.append(u);stack.removeLast()}
            }
        }
        order.reverse()
        for u in order {for i in out[u] where !loose.contains(i) {units[edges[i].to].level=max(units[edges[i].to].level,units[u].level+1)}}
        let solid=edges.indices.filter{!loose.contains($0)}
        // Parents who married into the family stand directly above their child, not at the top of the sheet.
        for u in order.reversed() where !solid.contains(where:{edges[$0].to==u}) {
            if let first=out[u].filter({!loose.contains($0)}).map({units[edges[$0].to].level}).min() {units[u].level=first-1}
        }
        // Brothers and sisters without recorded parents share a row where possible.
        let base=units.map(\.level).min() ?? 0
        for i in units.indices {units[i].level-=base}
        let depth=(units.map(\.level).max() ?? 0)+1

        // Cards of one generation share a height, except in blocks.
        for level in 0..<depth {
            let same=units.filter{$0.level==level && !$0.block}.flatMap(\.people)
            let high=same.compactMap{tall[$0]}.max() ?? 0
            for id in same {tall[id]=high}
            for i in units.indices where units[i].level==level && !units[i].block {units[i].height=high+rise}
        }

        // Order inside each row: walk down the tree first, then swap by the average place of relatives.
        var rows=[[Int]](repeating:[],count:depth),seen=Set<Int>()
        func birth(_ u:Int)->Int {units[u].people.compactMap{graph.byID[$0]}.first{!$0.parents.isEmpty}?.birthday ?? units[u].people.compactMap{graph.byID[$0]?.birthday}.min() ?? Int.max}
        var above=[[Int]](repeating:[],count:units.count),below=above
        for i in solid {above[edges[i].to].append(i);below[edges[i].from].append(i)}
        for u in units.indices {below[u].sort{a,b in
            let x=birth(edges[a].to),y=birth(edges[b].to)
            return x==y ? edges[a].to<edges[b].to:x<y
        }}
        func place(_ u:Int) {
            var stack=[u]
            while let v=stack.popLast() {
                guard seen.insert(v).inserted else{continue}
                // The other parents of this family come before it, so both houses stand side by side.
                rows[units[v].level].append(v)
                stack+=below[v].reversed().map{edges[$0].to}
            }
        }
        // Larger houses first; the parents of people who married in follow next to them.
        func reach(_ u:Int)->Int {
            var found=Set<Int>(),queue=[u]
            while let v=queue.popLast() {if found.insert(v).inserted {queue+=below[v].map{edges[$0].to}}}
            return found.count
        }
        let heads:[Int]=units.indices.filter{above[$0].isEmpty}
        let sizes:[Int:Int]=Dictionary(uniqueKeysWithValues:heads.map{($0,reach($0))})
        let roots:[Int]=heads.sorted{(a:Int,b:Int)->Bool in
            let x=sizes[a] ?? 0,y=sizes[b] ?? 0
            return x==y ? a<b:x>y
        }
        for r in roots {place(r)}
        var slot=[Int](repeating:0,count:units.count)
        func number() {for row in rows {for (i,u) in row.enumerated() {slot[u]=i}}}
        number()
        func crossings()->Int {
            var total=0
            for level in 0..<max(0,depth-1) {
                var list:[(CGFloat,CGFloat)]=[]
                for u in rows[level] {
                    for i in below[u] where units[edges[i].to].level==level+1 {
                        let from=CGFloat(slot[edges[i].from])*1000,to=CGFloat(slot[edges[i].to])*1000
                        list.append((from+edges[i].out,to+edges[i].into))
                    }
                }
                if list.count>900 {continue}
                for i in list.indices {for j in list.indices.dropFirst(i+1) where (list[i].0-list[j].0)*(list[i].1-list[j].1)<0 {total+=1}}
            }
            return total
        }
        // Children of one couple are kept together and by age.
        func sweep(_ down:Bool) {
            for level in down ? Array(1..<max(1,depth)):Array((0..<max(0,depth-1)).reversed()) {
                var keys=[Int:CGFloat]()
                for u in rows[level] {
                    let near=down ? above[u].map{CGFloat(slot[edges[$0].from])+edges[$0].out/1000}:below[u].map{CGFloat(slot[edges[$0].to])+edges[$0].into/1000}
                    keys[u]=near.isEmpty ? nil:near.reduce(0,+)/CGFloat(near.count)
                }
                // Units without relatives in that direction keep their neighbour's place.
                var last:CGFloat = -1
                for u in rows[level] {if let k=keys[u] {last=k} else {keys[u]=last}}
                let old=slot
                rows[level].sort{a,b in
                    let x=keys[a] ?? 0,y=keys[b] ?? 0
                    return abs(x-y)>0.0001 ? x<y:old[a]<old[b]
                }
                for (i,u) in rows[level].enumerated() {slot[u]=i}
            }
        }
        var best=rows,least=crossings()
        for n in 0..<16 where least>0 {
            sweep(n%2==0)
            let c=crossings()
            if c<least {least=c;best=rows}
        }
        rows=best;number()

        // Positions: every row is pulled toward its relatives while the order and the gaps are kept.
        func related(_ a:Int,_ b:Int)->Bool {!Set(above[a].map{edges[$0].from}).isDisjoint(with:above[b].map{edges[$0].from})}
        var offsets=[[CGFloat]]()
        for row in rows {
            var at:CGFloat=0,list=[CGFloat]()
            for (i,u) in row.enumerated() {
                if i>0 {at+=units[row[i-1]].width/2+units[u].width/2+(related(row[i-1],u) ? Self.near:Self.far)}
                list.append(at)
            }
            offsets.append(list)
            for (i,u) in row.enumerated() {units[u].x=list[i]-(list.last ?? 0)/2}
        }
        func settle(_ level:Int,_ up:CGFloat,_ down:CGFloat) {
            let row=rows[level]
            var blocks=[(sum:CGFloat,weight:CGFloat,count:Int)]()
            for (i,u) in row.enumerated() {
                var sum:CGFloat=0,weight:CGFloat=0
                for e in above[u] {let w=up;sum+=w*(units[edges[e].from].x+edges[e].out-edges[e].into);weight+=w}
                if !below[u].isEmpty {
                    let w=down/CGFloat(below[u].count)
                    for e in below[u] {sum+=w*(units[edges[e].to].x+edges[e].into-edges[e].out);weight+=w}
                }
                if weight==0 {weight=0.01;sum=weight*units[u].x}
                blocks.append((sum-weight*offsets[level][i],weight,1))
                while blocks.count>1,blocks[blocks.count-2].sum/blocks[blocks.count-2].weight>blocks[blocks.count-1].sum/blocks[blocks.count-1].weight {
                    let b=blocks.removeLast(),a=blocks.removeLast()
                    blocks.append((a.sum+b.sum,a.weight+b.weight,a.count+b.count))
                }
            }
            var i=0
            for b in blocks {for _ in 0..<b.count {units[row[i]].x=b.sum/b.weight+offsets[level][i];i+=1}}
        }
        for _ in 0..<80 {
            for level in (0..<depth).reversed() {settle(level,0.2,1)}
            for level in 0..<depth {settle(level,1,0.2)}
        }
        for _ in 0..<40 {
            for level in (0..<depth).reversed() {settle(level,1,1)}
            for level in 0..<depth {settle(level,1,1)}
        }
        // Straight lines where a single child stands almost under its parents.
        let left=units.map{$0.x-$0.width/2}.min() ?? 0
        for i in units.indices {units[i].x-=left}
        let width=units.map{$0.x+$0.width/2}.max() ?? 0

        // Cards and rows
        var y:CGFloat=0,tops=[CGFloat]()
        for (level,row) in rows.enumerated() {
            let h=row.map{units[$0].height}.max() ?? 0
            tops.append(y)
            bands.append((level+1,y+rise,h-rise))
            for u in row {
                let unit=units[u]
                var line=y
                for part in unit.rows {
                    let gap=unit.block ? Self.near:Self.pairGap
                    let wide=CGFloat(part.count)*Self.cardWidth+CGFloat(part.count-1)*gap
                    let high=part.compactMap{tall[$0]}.max() ?? 0
                    for (i,id) in part.enumerated() {
                        guard let p=graph.byID[id] else{continue}
                        cards.append(Card(person:p,x:unit.x-wide/2+CGFloat(i)*(Self.cardWidth+gap),y:line+rise,blood:!p.parents.isEmpty))
                        cardHeights[id]=high
                    }
                    if part.count==2,graph.byID[part[0]]?.spouse==part[1] {
                        let c=line+rise+high*0.5
                        weddings.append((CGPoint(x:unit.x-gap/2,y:c),CGPoint(x:unit.x+gap/2,y:c)))
                    }
                    line+=high+rise+Self.rowGap
                }
                if unit.block {panels.append(CGRect(x:unit.x-unit.width/2-8,y:y-7,width:unit.width+16,height:unit.height+16))}
            }
            y+=h+Self.levelGap
        }
        extent=CGSize(width:width,height:max(0,y-Self.levelGap))

        // Children of the same parents hang from one bar. Bars that would touch get their own height.
        struct Fork {var from:Int;var out:CGFloat;var role:Int;var kids:[Int];var low:CGFloat=0;var high:CGFloat=0;var lane=0}
        var forks=[Fork]()
        for (_,group) in Dictionary(grouping:edges.indices,by:{"\(edges[$0].from)/\(edges[$0].out)/\(edges[$0].role)/\(units[edges[$0].to].level)"}) {
            guard let first=group.first else{continue}
            let e=edges[first]
            var f=Fork(from:e.from,out:e.out,role:e.role,kids:group)
            let xs=group.map{units[edges[$0].to].x+edges[$0].into}+[units[e.from].x+e.out]
            f.low=xs.min() ?? 0;f.high=xs.max() ?? 0
            forks.append(f)
        }
        forks.sort{a,b in
            let la=units[a.from].level,lb=units[b.from].level
            return la==lb ? (a.low==b.low ? a.high<b.high:a.low<b.low):la<lb
        }
        for level in 0..<depth {
            let ids=forks.indices.filter{units[forks[$0].from].level==level}
            var ends=[CGFloat]()
            for i in ids {
                if let lane=ends.firstIndex(where:{$0+10<forks[i].low}) {ends[lane]=forks[i].high;forks[i].lane=lane}
                else {forks[i].lane=ends.count;ends.append(forks[i].high)}
            }
            for i in ids {
                let f=forks[i],unit=units[f.from]
                let couple = !unit.block && unit.people.count==2 && f.out==0
                let floor=tops[level]+(rows[level].map{units[$0].height}.max() ?? 0)
                let tallest:CGFloat=unit.people.compactMap{tall[$0]}.max() ?? 0
                let drop:CGFloat=couple ? rise+tallest*0.5:unit.height
                let from=CGPoint(x:unit.x+f.out,y:tops[level]+drop)
                let bar=floor+Self.levelGap*(0.22+0.42*CGFloat(f.lane+1)/CGFloat(ends.count+1))
                var trace=Trace.lines([from,CGPoint(x:from.x,y:bar)])
                let kids=f.kids.map{(k:Int)->(CGFloat,Int,Bool) in
                    let child=units[edges[k].to]
                    return (child.x+edges[k].into,child.level,child.block)
                }
                let r:CGFloat=6
                for (x,to,block) in kids {
                    let end=CGPoint(x:x,y:tops[to]-(block ? 7:0))
                    if abs(x-from.x)<1 {trace.add(Trace.lines([CGPoint(x:from.x,y:bar),end]))}
                    else {
                        let s:CGFloat=x>from.x ? 1:-1,q=min(r,abs(x-from.x))
                        trace.add(Trace(steps:[.move(CGPoint(x:from.x,y:bar)),.line(CGPoint(x:x-s*q,y:bar)),.curve(CGPoint(x:x-s*q*0.45,y:bar),CGPoint(x:x,y:bar+q*0.45),CGPoint(x:x,y:bar+q)),.line(end)]))
                    }
                }
                links.append((trace,f.role,[from]))
            }
        }
    }
    private var cardHeights=[UUID:CGFloat]()

    // MARK: Sheet

    private static func surname(_ graph:KinGraph)->String {
        let names=graph.people.filter{$0.gender != .female || !$0.parents.isEmpty}.compactMap{$0.name.split(separator:" ").first.map(String.init)}
        let counts=Dictionary(grouping:names){$0}.mapValues(\.count)
        return counts.max{a,b in a.value==b.value ? a.key>b.key:a.value<b.value}?.key ?? ""
    }
    static func defaultTitle(_ graph:KinGraph)->String {
        let name=surname(graph)
        return name.isEmpty ? "Gia phả nhà mình":"Gia phả họ "+name
    }
    /// Space around the tree for the title, the couplet and the foot, in tree units.
    private func surround(_ aspectHint:CGFloat)->(unit:CGFloat,side:CGFloat,top:CGFloat,bottom:CGFloat) {
        // Titles grow with the tree so they still lead the sheet from across a room.
        let unit=max(7,min(26,(max(extent.width,300)*max(extent.height,200)).squareRoot()/95))
        return (unit,unit*(options.couplet ? 15.6:8.8),unit*17.5,unit*9.5)
    }
    var sheetExtent:CGSize {
        let s=surround(1)
        return CGSize(width:max(extent.width,s.unit*46)+2*s.side,height:max(extent.height,s.unit*22)+s.top+s.bottom)
    }
    struct Sheet {
        let page:PrintPage
        let paper:TreePaper
        /// Size in millimetres.
        let width:Int
        let height:Int
        /// Height of the names once printed, in points.
        let nameSize:CGFloat
        var label:String {(paper == .roll ? "Khổ cuộn":"Khổ "+paper.title)+" · \(width) × \(height) mm"}
        /// Comfortable to read on a wall from about one metre.
        var readable:Bool {nameSize>=9}
    }
    private func scale(_ size:CGSize)->CGFloat {min(size.width/sheetExtent.width,size.height/sheetExtent.height)}
    private func turned(_ p:TreePaper)->CGSize {
        let (a,b)=p.sides,need=sheetExtent
        let tall=CGSize(width:mm(a),height:mm(b)),wide=CGSize(width:mm(b),height:mm(a))
        return min(wide.width/need.width,wide.height/need.height)>=min(tall.width/need.width,tall.height/need.height) ? wide:tall
    }
    /// Paper actually used for "Tự chọn": the smallest one with readable names.
    var suggested:TreePaper {
        for p in [TreePaper.a3,.a2,.a1,.a0] where 11*scale(turned(p))>=9 {return p}
        return .roll
    }
    func sheet()->Sheet {
        let paper=options.paper == .auto ? suggested:options.paper
        var size=turned(paper)
        if paper == .roll {
            // Print shops sell rolls by the metre: keep names at 10 points and let the long side run, up to the 5 metres PDF allows.
            let need=sheetExtent,s=min(10/11,mm(5000)/max(need.width,need.height),mm(1180)/min(need.width,need.height))
            size=CGSize(width:need.width*s,height:need.height*s)
        }
        let s=scale(size)
        let page=draw(size,s)
        return Sheet(page:page,paper:paper,width:Int((size.width*25.4/72).rounded()),height:Int((size.height*25.4/72).rounded()),nameSize:11*s)
    }
    private func draw(_ size:CGSize,_ s:CGFloat)->PrintPage {
        let style=options.style,around=surround(1),u=around.unit*s
        var page=PrintPage(size:size)
        let full=CGRect(origin:.zero,size:size).insetBy(dx:-mm(3),dy:-mm(3))
        page.ops.append(.area(.rect(full),style == .plain ? .flat(style.paper):.fade(style.paper,style.edge)))
        func put(_ text:String,_ l:PrintType,_ ink:Ink,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ a:PrintAlign = .center)->CGFloat {
            let h=measure(text,l,w).height
            page.ops.append(.text(text,l,ink,CGRect(x:x,y:y,width:w,height:h),a));return y+h
        }
        if style != .plain {
            let r=min(size.width,size.height)*0.36
            page.ops+=Ornament.drum(CGPoint(x:size.width/2,y:size.height*0.54),r,style.line.faded(style == .jade ? 0.16:0.13))
        }
        page.ops+=Ornament.frame(CGRect(origin:.zero,size:size).insetBy(dx:u*1.6,dy:u*1.6),u,style.line)
        // Title
        let title=options.title.isEmpty ? Self.defaultTitle(graph):options.title
        var big=PrintType(size:u*5.4,weight:1,track:u*0.12)
        let room=size.width-u*(options.couplet ? 24:14)
        while big.size>u*2 && measure(title,big,100_000).width>room {big.size*=0.95}
        var y=u*3.6
        y=put(title,big,style.title1,(size.width-room)/2,y,room)+u*0.7
        page.ops+=Ornament.rule(CGPoint(x:size.width/2,y:y+u*0.3),min(room,u*24),style.line,u*0.1);y+=u*1.1
        _=put(options.couplet ? "Uống nước nhớ nguồn":"Cây có gốc, nước có nguồn",PrintType(size:u*1.55,italic:true),style.onPaper,(size.width-room)/2,y,room)
        // Couplet on two hanging scrolls, one word above the other
        if options.couplet {
            let pair=["Cây có gốc mới nở cành xanh ngọn","Nước có nguồn mới bể rộng sông sâu"]
            let x0=u*3.9
            let words=pair.map{$0.components(separatedBy:" ")}
            let face=PrintType(size:u*1.95,weight:1)
            let wide=max(u*6.4,(words.joined().map{measure($0,face,1000).width}.max() ?? 0)+u*2)
            let line=measure("Ăg",face,1000).height*1.18
            let high=line*8+u*3.2,top=max(u*9,(size.height-high)/2)
            for (i,list) in words.enumerated() {
                let x=i==0 ? x0:size.width-x0-wide
                let box=CGRect(x:x,y:top,width:wide,height:high)
                page.ops.append(.area(.round(box,u*0.35),.flat(style.banner)))
                page.ops.append(.stroke(.round(box.insetBy(dx:u*0.4,dy:u*0.4),u*0.2),Ink(0xffd98a,0.85),u*0.09,[]))
                for rod in [top-u*0.35,top+high-u*0.35] {
                    let bar=CGRect(x:x-u*0.6,y:rod,width:wide+u*1.2,height:u*0.7)
                    page.ops.append(.area(Trace.round(bar,u*0.35),.flat(style.line)))
                }
                for (n,word) in list.enumerated() {
                    page.ops.append(.text(word,face,Ink(0xffe6a8),CGRect(x:x,y:top+u*1.6+CGFloat(n)*line,width:wide,height:line),.center))
                }
            }
        }
        // Tree, centred in what is left
        let side=around.side*s,topY=around.top*s,space=CGRect(x:side,y:topY,width:size.width-2*side,height:size.height-topY-around.bottom*s)
        // Spare height goes between the generations first.
        let spare=space.height-extent.height*s
        let extra=bands.count>1 ? min(spare*0.8/CGFloat(bands.count-1),Self.levelGap*s*1.1):0
        let dx=space.midX-extent.width*s/2,dy=space.minY+(spare-extra*CGFloat(max(0,bands.count-1)))*0.45
        func shift(_ y:CGFloat)->CGFloat {
            var total:CGFloat=0
            for (i,b) in bands.enumerated() where i+1<bands.count {
                let end=b.y+b.height
                total+=extra*min(1,max(0,(y-end)/Self.levelGap))
            }
            return total
        }
        func P(_ p:CGPoint)->CGPoint {CGPoint(x:dx+p.x*s,y:dy+p.y*s+shift(p.y))}
        func T(_ t:Trace)->Trace {
            Trace(steps:t.steps.map{step in
                switch step {
                case .move(let p):return .move(P(p))
                case .line(let p):return .line(P(p))
                case .curve(let a,let b,let c):return .curve(P(a),P(b),P(c))
                case .close:return .close
                }
            })
        }
        for band in bands {
            let c=P(CGPoint(x:0,y:band.y+band.height/2))
            let w=u*3.4
            let x=options.couplet ? u*11.4:u*3.6
            page.ops.append(.area(.round(CGRect(x:x,y:c.y-u*1.15,width:w,height:u*2.3),u*1.15),.flat(style.line.faded(0.22))))
            let l=PrintType(size:u*1.05,weight:1),h=measure("Đời",l,w).height
            page.ops.append(.text("Đời \(band.name)",l,style.onPaper,CGRect(x:x,y:c.y-h/2,width:w,height:h),.center))
        }
        for r in panels {
            let o=P(r.origin),box=CGRect(x:o.x,y:o.y,width:r.width*s,height:r.height*s)
            page.ops.append(.area(.round(box,12*s),.flat(style.line.faded(0.16))))
            page.ops.append(.stroke(.round(box,12*s),style.line.faded(0.6),0.8*s,[]))
        }
        for link in links {page.ops.append(.stroke(T(link.trace),style.line,1.5*s,link.role==0 ? []:[5*s,3*s]))}
        for (a,b) in weddings {page.ops.append(.stroke(.lines([P(a),P(b)]),style.line,2.6*s,[]))}
        for card in cards {self.card(card,&page,P(CGPoint(x:card.x,y:card.y)),s)}
        // Foot
        let day=Day.today
        let living=graph.people.filter{$0.memorial==nil}.count
        let foot="\(graph.people.count) người  ·  \(bands.count) đời"+(living<graph.people.count ? "  ·  \(graph.people.count-living) người đã khuất":"")
        let small=PrintType(size:u*1.3,serif:false)
        var fy=size.height-u*7.1
        fy=put(foot,PrintType(size:u*1.5,weight:1),style.onPaper,0,fy,size.width)+u*0.25
        _=put("Lập ngày \(day.label), nhằm \(day.lunar) năm \(day.yearName)",small,style.onPaper,0,fy,size.width)
        return page
    }
    private func card(_ c:Card,_ page:inout PrintPage,_ o:CGPoint,_ s:CGFloat) {
        let style=options.style,p=c.person,w=Self.cardWidth*s,h=(cardHeights[p.id] ?? 40)*s
        let tone=p.gender == .male ? Ink(0x1d5c54):p.gender == .female ? Ink(0xa8402f):Ink(0x5b5a8c)
        let box=CGRect(x:o.x,y:o.y,width:w,height:h)
        page.ops.append(.area(.round(box.offsetBy(dx:0,dy:1.6*s),9*s),.flat(Ink(0x000000,0.10))))
        page.ops.append(.area(.round(box,9*s),.flat(style.card)))
        page.ops.append(.stroke(.round(box,9*s),p.memorial==nil ? tone.faded(0.75):style.line,p.memorial==nil ? 1.1*s:1.4*s,[]))
        var y=o.y+8*s
        if options.portraits {
            let r=portrait*s/2,center=CGPoint(x:box.midX,y:o.y+r-rise*s)
            page.ops.append(.area(.circle(center,r+2.2*s),.flat(style.card)))
            let ring=CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r)
            if p.portrait != nil {page.ops.append(.picture(.kin(p.id),ring,r))}
            else if let animal=p.emblem,Self.zodiac.indices.contains(animal) {
                page.ops.append(.area(.circle(center,r),.flat(Ink(0xfff4d6))))
                page.ops.append(.art(Self.zodiac[animal],ring.insetBy(dx:r*0.2,dy:r*0.2),1,false))
            } else {
                page.ops.append(.area(.circle(center,r),.flat(tone)))
                let words=p.name.split(separator:" ").suffix(2).compactMap{$0.first.map(String.init)}.joined().uppercased()
                let l=PrintType(size:15*s,weight:1),high=measure(words,l,100_000).height
                page.ops.append(.text(words,l,Ink(0xffffff),CGRect(x:ring.minX,y:center.y-high/2,width:2*r,height:high),.center))
            }
            page.ops.append(.stroke(.circle(center,r+1*s),p.memorial==nil ? tone:style.line,1.4*s,[]))
            y+=portrait*0.55*s
        }
        // Text is wrapped at the original size, so scaling never moves a word to another line.
        func put(_ text:String,_ l:PrintType,_ ink:Ink) {
            let high=measure(text,l,Self.cardWidth-12).height
            var scaled=l;scaled.size*=s;scaled.track*=s;scaled.lead*=s
            page.ops.append(.text(text,scaled,ink,CGRect(x:o.x+4*s,y:y,width:w-8*s,height:high*s),.center))
            y+=high*s+1.5*s
        }
        put(p.name,nameStyle,style.text)
        for line in Self.lines(p,memorials:options.memorials) {put(line,lineStyle,style.soft)}
    }
    private static let zodiac=["Rat","Buffalo","Tiger","Cat","Dragon","Snake","Horse","Goat","Monkey","Rooster","Dog","Pig"]

    // MARK: Home printing

    struct Tile {let origin:CGPoint;let column:Int;let row:Int}
    static let tilePaper=CGSize(width:mm(210),height:mm(297)),tileEdge=mm(9)
    /// The large sheet cut into A4 pages. Neighbours share a strip of 9 mm for glue.
    /// The sheet may shrink by up to an eighth when that saves pages that would carry only a thin strip.
    static func tiles(_ full:CGSize)->(turned:Bool,columns:Int,rows:Int,scale:CGFloat,list:[Tile]) {
        var best=cut(full),scale:CGFloat=1
        for step in 1...12 {
            let k=1-CGFloat(step)/100,next=cut(CGSize(width:full.width*k,height:full.height*k))
            if next.list.count*6<=best.list.count*5 {best=next;scale=k}
        }
        return (best.turned,best.columns,best.rows,scale,best.list)
    }
    private static func cut(_ size:CGSize)->(turned:Bool,columns:Int,rows:Int,list:[Tile]) {
        func count(_ w:CGFloat,_ h:CGFloat)->(Int,Int) {
            let a=w-2*tileEdge,b=h-2*tileEdge
            return (max(1,Int(ceil((size.width-tileEdge)/(a-tileEdge)))),max(1,Int(ceil((size.height-tileEdge)/(b-tileEdge)))))
        }
        let up=count(tilePaper.width,tilePaper.height),flat=count(tilePaper.height,tilePaper.width)
        let turned=flat.0*flat.1<up.0*up.1,(c,r)=turned ? flat:up
        let w=(turned ? tilePaper.height:tilePaper.width)-3*tileEdge,h=(turned ? tilePaper.width:tilePaper.height)-3*tileEdge
        var list=[Tile]()
        for y in 0..<r {for x in 0..<c {list.append(Tile(origin:CGPoint(x:CGFloat(x)*w,y:CGFloat(y)*h),column:x,row:y))}}
        return (turned,c,r,list)
    }
}
