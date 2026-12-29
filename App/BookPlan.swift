import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// Lays out the yearly memory book. Nothing here draws or reads files.

struct BookPhoto:Equatable,Identifiable {
    let key:PictureKey
    var day:Int
    var caption=""
    /// Width divided by height.
    var aspect:CGFloat=1.33
    var favorite=false
    var movie=false
    var id:PictureKey {key}
}
struct BookNote:Equatable {
    var day:Int
    var title:String
    var body=""
}
struct BookLetter:Equatable {
    var who:String
    var body:String
    var day:Int
    var picture:PictureKey?
    var aspect:CGFloat=1.33
}
enum BookSize:Int,CaseIterable {
    case square,a4,a5
    var title:String {["Vuông 21 cm","A4 dọc","A5 dọc"][rawValue]}
    var note:String {["Kiểu photobook","In ở mọi tiệm","Cầm vừa tay"][rawValue]}
    var points:CGSize {[CGSize(width:mm(210),height:mm(210)),CGSize(width:mm(210),height:mm(297)),CGSize(width:mm(148),height:mm(210))][rawValue]}
}
struct BookOptions:Equatable {
    var title=""
    var owner=""
    var preface=""
    var size=BookSize.square
}

/// Photos of one page: rows from top to bottom, photos from left to right.
struct PhotoSheet {
    var rows:[[Int]]
    var heights:[CGFloat]
    var captions:[CGFloat]
    /// How far the photos are stretched past their own shape; 1 means nothing is cropped.
    var stretch:CGFloat
}

struct MemoryBookPlan {
    let year:Int
    let options:BookOptions
    let photos:[BookPhoto]
    let notes:[BookNote]
    let letters:[BookLetter]
    let measure:PrintMeasure
    private let size:CGSize
    private let k:CGFloat
    private let margin:CGFloat

    static let paper=Ink(0xfbf7ec),night=Ink(0x0b3b36),gold=Ink(0xb98a3a),wheat=Ink(0xffe19c),red=Ink(0xb7331b),text=Ink(0x22302c),soft=Ink(0x6f786f)
    static let monthNames=["Một","Hai","Ba","Tư","Năm","Sáu","Bảy","Tám","Chín","Mười","Mười Một","Mười Hai"]
    static let bleed=mm(3)

    init(year:Int,options:BookOptions,photos:[BookPhoto],notes:[BookNote],letters:[BookLetter],measure:@escaping PrintMeasure) {
        func inYear(_ day:Int)->Bool {Day(day).y==year}
        self.year=year;self.options=options;self.measure=measure
        self.photos=photos.filter{inYear($0.day)}.sorted{$0.day<$1.day}
        self.notes=notes.filter{inYear($0.day)}.sorted{$0.day<$1.day}
        self.letters=letters.filter{inYear($0.day)}.sorted{$0.day<$1.day}
        size=options.size.points
        k=[1,1.06,0.78][options.size.rawValue]
        margin=options.size == .a5 ? mm(14):mm(18)
    }

    static func defaultTitle(_ year:Int)->String {"Năm \(year) của nhà mình"}
    static func defaultPreface(_ year:Int)->String {
        "Một năm đi qua trong những bữa cơm, chuyến đi và cả những ngày rất đỗi bình thường. Cuốn sách này giữ lại năm \(year), để mai sau mở ra vẫn thấy mọi người đang ở đây."
    }
    private var tet:Day? {Day.from(year,1,1,false)}
    private var yearName:String {lunarYearName(year)}

    // MARK: Small drawing helpers

    private func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {CGRect(x:x,y:y,width:w,height:h)}
    private var full:CGRect {CGRect(origin:.zero,size:size).insetBy(dx:-Self.bleed,dy:-Self.bleed)}
    private var inside:CGRect {box(margin,margin,size.width-2*margin,size.height-margin-margin*1.15)}
    /// Adds text at y and returns the y below it.
    @discardableResult private func put(_ page:inout PrintPage,_ text:String,_ style:PrintType,_ ink:Ink,x:CGFloat,y:CGFloat,width:CGFloat,_ align:PrintAlign = .left)->CGFloat {
        guard !text.isEmpty else{return y}
        let h=measure(text,style,width).height
        page.ops.append(.text(text,style,ink,box(x,y,width,h),align))
        return y+h
    }
    /// Largest size at which the text fits in the given number of lines.
    private func fitted(_ text:String,_ style:PrintType,width:CGFloat,lines:CGFloat,least:CGFloat)->PrintType {
        var s=style
        while s.size>least {
            let one=measure("Ăg",s,10_000).height
            let widest=text.split(separator:" ").map{measure(String($0),s,10_000).width}.max() ?? 0
            if widest<=width && measure(text,s,width).height<=one*lines+s.lead*(lines-1)+1 {break}
            s.size-=1
        }
        return s
    }
    private func blank()->PrintPage {PrintPage(size:size,ops:[.area(.rect(full),.flat(Self.paper))])}
    private func heading(_ page:inout PrintPage,_ text:String,y:CGFloat)->CGFloat {
        let end=put(&page,text,PrintType(size:25*k,weight:1),Self.night,x:margin,y:y,width:size.width-2*margin,.center)
        page.ops+=Ornament.rule(CGPoint(x:size.width/2,y:end+9*k),size.width*0.3,Self.gold)
        return end+22*k
    }

    // MARK: Pages

    private func cover()->PrintPage {
        var page=PrintPage(size:size,ops:[.area(.rect(full),.flat(Self.night))])
        let best=photos.first{$0.favorite && !$0.movie} ?? photos.first{!$0.movie} ?? photos.first
        let w=size.width,h=size.height,split=h*(options.size == .square ? 0.62:0.66)
        let picture=box(full.minX,full.minY,full.width,split-full.minY)
        if let best=best {page.ops.append(.picture(best.key,picture,0))}
        else {page.ops.append(.art("TrangAn",picture,1,true))}
        page.ops.append(.area(.rect(box(full.minX,split-h*0.16,full.width,h*0.16+0.5)),.fade(Self.night.faded(0),Self.night)))
        let title=options.title.isEmpty ? Self.defaultTitle(year):options.title
        let area=w-2*margin
        let style=fitted(title,PrintType(size:36*k,weight:1,lead:1),width:area,lines:2,least:18*k)
        var y=split+h*0.022
        y=put(&page,title,style,Self.wheat,x:margin,y:y,width:area,.center)+11*k
        page.ops+=Ornament.rule(CGPoint(x:w/2,y:y),w*0.36,Self.wheat.faded(0.8));y+=12*k
        y=put(&page,"\(year)  ·  \(yearName)",PrintType(size:14*k,weight:1,track:1.4),Self.paper,x:margin,y:y,width:area,.center)+5*k
        if !options.owner.isEmpty {put(&page,options.owner,PrintType(size:12*k,italic:true),Self.paper.faded(0.82),x:margin,y:y,width:area,.center)}
        return page
    }
    private func preface()->PrintPage {
        var page=blank()
        let art=52*k*1.3
        let area=size.width-2*margin-size.width*0.1,left=margin+size.width*0.05
        let words=options.preface.isEmpty ? Self.defaultPreface(year):options.preface
        var style=PrintType(size:13.5*k,italic:true,lead:5*k)
        let room=size.height*0.4
        while style.size>7.5*k && measure(words,style,area).height>room {style.size-=0.5;style.lead=style.size*0.32}
        let textHeight=measure(words,style,area).height
        let block=art+12*k+30*k+22*k+textHeight
        var y=max(margin,(size.height*0.86-block)/2)
        page.ops.append(.art("Vesak",box((size.width-art)/2,y,art,art),1,false));y+=art+12*k
        y=heading(&page,"Lời tựa",y:y)
        y=put(&page,words,style,Self.text,x:left,y:y,width:area,.center)+10*k
        if !options.owner.isEmpty {put(&page,options.owner,PrintType(size:12*k,weight:1),Self.red,x:left,y:y,width:area,.center)}
        // What the book holds, in three numbers.
        let figures=[(photos.count,"khoảnh khắc"),(Set(photos.map(\.day)).count,"ngày có ảnh"),(notes.count,"ngày đáng nhớ"),(letters.count,"lá thư")].filter{$0.0>0}
        let base=size.height-margin*1.15-46*k,cell=(size.width-2*margin)/CGFloat(max(1,figures.count))
        if !figures.isEmpty {page.ops.append(.line(CGPoint(x:margin,y:base-9*k),CGPoint(x:size.width-margin,y:base-9*k),Self.gold.faded(0.55),0.6))}
        for (i,f) in figures.enumerated() {
            let x=margin+CGFloat(i)*cell
            let end=put(&page,String(f.0),PrintType(size:23*k,weight:1),Self.night,x:x,y:base,width:cell,.center)
            put(&page,f.1,PrintType(size:8.5*k,serif:false),Self.soft,x:x,y:end,width:cell,.center)
        }
        return page
    }
    private func calendar()->PrintPage {
        var page=blank()
        var y=heading(&page,"Một năm nhìn lại",y:margin*0.8)
        let columns=options.size == .square ? 4:3,rows=12/columns
        let gap=options.size == .a5 ? 11*k:15*k
        let cell=(size.width-2*margin-gap*CGFloat(columns-1))/CGFloat(columns)
        let foot=size.height-margin*1.3-17*k
        let tall=min((foot-y)/CGFloat(rows),cell*1.32)
        y+=max(0,(foot-y-tall*CGFloat(rows))/2)
        let pictures=Set(photos.map(\.day)),marked=Set(notes.map(\.day))
        let step=cell/7
        for m in 0..<12 {
            guard let start=vn.date(from:DateComponents(year:year,month:m+1,day:1)) else{continue}
            let first=Day(start)
            let x0=margin+CGFloat(m%columns)*(cell+gap),y0=y+CGFloat(m/columns)*tall
            let end=put(&page,"Tháng \(m+1)",PrintType(size:10.5*k,weight:1),Self.red,x:x0,y:y0,width:cell)
            page.ops.append(.line(CGPoint(x:x0,y:end+1.5*k),CGPoint(x:x0+cell,y:end+1.5*k),Self.gold.faded(0.6),0.5))
            let grid=end+4*k,line=min(step,(tall-(grid-y0)-5*k)/6)
            let style=PrintType(size:min(7.2*k,line*0.62),serif:false)
            let bold=PrintType(size:style.size,weight:2,serif:false)
            let high=measure("8",style,100).height
            for n in 0..<first.count {
                let day=Day(first.id+n),slot=first.week+n
                let c=CGPoint(x:x0+(CGFloat(slot%7)+0.5)*step,y:grid+(CGFloat(slot/7)+0.5)*line)
                let has=pictures.contains(day.id)
                if has {page.ops.append(.area(.circle(c,min(step,line)*0.47),.flat(Self.red)))}
                else if marked.contains(day.id) {page.ops.append(.stroke(.circle(c,min(step,line)*0.45),Self.gold,0.8,[]))}
                let special=day.week==6 || PublicHoliday.offs(year)[day.id] != nil
                page.ops.append(.text(String(n+1),has ? bold:style,has ? Self.paper:special ? Self.red:Self.text,box(c.x-step/2,c.y-high/2,step,high),.center))
            }
        }
        // Legend
        let small=PrintType(size:8*k,serif:false),ly=size.height-margin*1.3-9*k
        let first="Ngày có ảnh",second="Ngày đáng nhớ",wa=measure(first,small,400).width,wb=measure(second,small,400).width
        var x=(size.width-(wa+wb+2*13*k+22*k))/2
        for (i,word) in [first,second].enumerated() {
            let c=CGPoint(x:x+4*k,y:ly+5*k)
            page.ops.append(i==0 ? .area(.circle(c,3.6*k),.flat(Self.red)):.stroke(.circle(c,3.4*k),Self.gold,0.8,[]))
            let wide=(i==0 ? wa:wb)+2
            put(&page,word,small,Self.soft,x:x+13*k,y:ly,width:wide)
            x+=13*k+wide+22*k
        }
        return page
    }

    private func lunarSpan(_ m:Int)->String {
        guard let start=vn.date(from:DateComponents(year:year,month:m,day:1)) else{return ""}
        let a=Day(start),b=Day(a.id+a.count-1)
        func name(_ d:Day)->String {(d.lm==1 ? "Giêng":d.lm==12 ? "Chạp":String(d.lm))+(d.leap ? " nhuận":"")}
        func date(_ d:Day)->String {(d.ld<=10 ? "mùng \(d.ld)":String(d.ld))+" tháng "+name(d)}
        let years=a.ly==b.ly ? "năm "+a.yearName:"sang năm "+b.yearName
        return "Âm lịch từ \(date(a)) đến \(date(b)), \(years)"
    }
    private func note(_ page:inout PrintPage,_ n:BookNote,body:String,continued:Bool,y:CGFloat)->CGFloat {
        let badge=34*k,x=margin+badge+11*k,w=size.width-margin-x,d=Day(n.day)
        var end=y
        if !continued {
            let leaf=box(margin,y,badge,badge*1.06)
            page.ops.append(.area(.round(leaf,5*k),.flat(Ink(0xffffff))))
            var band=Trace.round(box(leaf.minX,leaf.minY,badge,10.5*k),5*k)
            band.add(Trace.rect(box(leaf.minX,leaf.minY+6*k,badge,4.5*k)))
            page.ops.append(.area(band,.flat(Self.red)))
            page.ops.append(.stroke(.round(leaf,5*k),Self.gold.faded(0.5),0.5,[]))
            put(&page,"Th \(d.m)",PrintType(size:6.6*k,weight:2,serif:false),Self.paper,x:leaf.minX,y:leaf.minY+1.3*k,width:badge,.center)
            put(&page,String(d.d),PrintType(size:16*k,weight:1),Self.text,x:leaf.minX,y:leaf.minY+12.5*k,width:badge,.center)
            end=put(&page,n.title,titleStyle,Self.night,x:x,y:y,width:w)
            end=put(&page,weekdays[d.week]+" · Âm "+d.lunar,PrintType(size:8*k,serif:false),Self.soft,x:x,y:end+0.5,width:w)
        }
        if !body.isEmpty {end=put(&page,body,bodyStyle,Self.text,x:x,y:end+(continued ? 0:3*k),width:w)}
        return max(end,continued ? 0:y+badge*1.06)+12*k
    }
    private var titleStyle:PrintType {PrintType(size:12.5*k,weight:1)}
    private var bodyStyle:PrintType {PrintType(size:10*k,lead:2.4*k)}
    /// Height of a note, using the same steps as the drawing.
    private func height(_ n:BookNote,body:String,continued:Bool)->CGFloat {
        var trial=PrintPage(size:size)
        return note(&trial,n,body:body,continued:continued,y:0)
    }

    private func month(_ m:Int,_ list:[BookPhoto],_ rows:[BookNote])->[PrintPage] {
        var page=blank()
        let area=size.width-2*margin
        // The number and the name of the month
        let big=PrintType(size:74*k,weight:1),tag=String(format:"%02d",m)
        let wide=measure(tag,big,1000).width
        page.ops.append(.text(tag,big,Self.gold.faded(0.42),box(margin-2*k,margin*0.55,wide+4,measure(tag,big,1000).height),.left))
        let x=margin+wide+14*k,top=margin*0.55+19*k
        var y=put(&page,"Tháng "+Self.monthNames[m-1],PrintType(size:27*k,weight:1),Self.night,x:x,y:top,width:size.width-margin-x)
        y=put(&page,lunarSpan(m),PrintType(size:9.2*k,italic:true),Self.soft,x:x,y:y+1,width:size.width-margin-x)
        y=max(y,margin*0.55+measure(tag,big,1000).height)+4*k
        page.ops.append(.line(CGPoint(x:margin,y:y),CGPoint(x:size.width-margin,y:y),Self.gold.faded(0.7),0.8));y+=13*k
        let foot=inside.maxY
        var rest=list
        // One large photo opens the month, unless its shape would leave it tiny.
        if let index=rest.firstIndex(where:{$0.favorite && $0.aspect>=0.9}) ?? rest.firstIndex(where:{$0.aspect>=0.9}) ?? rest.indices.first {
            let p=rest.remove(at:index)
            let need=min(rows.reduce(CGFloat(0)){$0+height($1,body:$1.body,continued:false)},(foot-y)*0.46)
            let caption=captionHeight(p,area)
            let room=foot-y-need-caption-(need>0 ? 34*k:0)
            var w=area,h=w/p.aspect
            if h>room {
                // Crop a little before making the photo narrower than the page.
                h=room
                if w/h>p.aspect*1.22 {w=h*p.aspect*1.22}
            }
            let frame=box((size.width-w)/2,y,w,h)
            page.ops.append(.picture(p.key,frame,3*k))
            y=drawCaption(&page,p,x:p.aspect<0.9 ? margin:frame.minX,y:frame.maxY,width:p.aspect<0.9 ? area:w,center:p.aspect<0.9)+14*k
        } else {
            let art=min(area*0.34,130*k)
            page.ops.append(.art(["AtSpring","AtSummer","AtAutumn","AtWinter"][m<4 ? 0:m<7 ? 1:m<10 ? 2:3],box((size.width-art)/2,y,art,art),1,false));y+=art+12*k
        }
        var pages=[PrintPage]()
        if !rows.isEmpty {
            func title(_ y:CGFloat)->CGFloat {put(&page,"Ngày đáng nhớ",PrintType(size:14*k,weight:1),Self.red,x:margin,y:y,width:area)+8*k}
            y=title(y)
            for n in rows {
                var body=n.body,continued=false
                while true {
                    if y+height(n,body:body,continued:continued)-12*k<=foot {y=note(&page,n,body:body,continued:continued,y:y);break}
                    let base=continued ? 0:height(n,body:"",continued:false)
                    let space=foot-y-base-8*k,line=measure("Ăg",bodyStyle,1000).height
                    if space>line*3 && !body.isEmpty {
                        let w=size.width-2*margin-45*k
                        let piece=PrintText.split(body,bodyStyle,width:w,heights:[space,size.height*100],measure:measure)
                        if piece.count>1 {
                            _=note(&page,n,body:piece[0],continued:continued,y:y)
                            body=piece[1];continued=true
                        }
                    } else if y<=margin+40*k {
                        // Nothing more can be done for an oversized line.
                        y=note(&page,n,body:body,continued:continued,y:y);break
                    }
                    pages.append(page);page=blank();y=title(margin)
                }
            }
        }
        pages.append(page)
        return pages+gallery(rest)
    }

    // MARK: Photo pages

    private var dateStyle:PrintType {PrintType(size:8.2*k,weight:2,serif:false)}
    private var captionStyle:PrintType {PrintType(size:9.4*k,italic:true,lead:1*k)}
    private func when(_ p:BookPhoto)->String {let d=Day(p.day);return "\(d.d) tháng \(d.m)"+(p.movie ? " · Trích từ video":"")}
    private func captionHeight(_ p:BookPhoto,_ width:CGFloat)->CGFloat {
        4*k+measure(when(p),dateStyle,width).height+(p.caption.isEmpty ? 0:1+measure(p.caption,captionStyle,width).height)
    }
    @discardableResult private func drawCaption(_ page:inout PrintPage,_ p:BookPhoto,x:CGFloat,y:CGFloat,width:CGFloat,center:Bool=false)->CGFloat {
        let end=put(&page,when(p),dateStyle,Self.red,x:x,y:y+4*k,width:width,center ? .center:.left)
        return p.caption.isEmpty ? end:put(&page,p.caption,captionStyle,Self.text,x:x,y:end+1,width:width,center ? .center:.left)
    }
    /// Best arrangement of the given photos on one page, with its cost.
    func arrange(_ list:ArraySlice<BookPhoto>,_ area:CGSize)->(cost:CGFloat,sheet:PhotoSheet) {
        let gap=9*k,n=list.count
        let ids=Array(list.indices)
        var best:(cost:CGFloat,sheet:PhotoSheet)?
        // Each bit says whether a new row starts after that photo.
        for mask in 0..<(1<<(n-1)) {
            var rows=[[ids[0]]]
            for i in 1..<max(1,n) where i<n {
                if mask>>(i-1)&1==1 {rows.append([ids[i]])} else {rows[rows.count-1].append(ids[i])}
            }
            if rows.contains(where:{$0.count>3}) {continue}
            var heights=[CGFloat](),captions=[CGFloat]()
            for row in rows {
                let wide=area.width-gap*CGFloat(row.count-1),sum=row.reduce(CGFloat(0)){$0+list[$1].aspect}
                heights.append(wide/sum)
                captions.append(row.map{captionHeight(list[$0],wide*list[$0].aspect/sum)}.max() ?? 0)
            }
            let room=area.height-captions.reduce(0,+)-gap*1.3*CGFloat(rows.count-1)
            let natural=heights.reduce(0,+)
            guard room>area.height*0.25 else{continue}
            let ratio=room/natural
            // Taller than the page: crop up to a fifth, then shrink. Shorter: grow up to a sixth, then leave air.
            let stretch=min(1.16,max(0.82,ratio))
            let shrink=min(1,ratio/stretch)
            let unused=max(0,1-stretch/ratio)
            var cost=abs(log(stretch))*2.2+(1-shrink)*2.4+unused*1.7
            // Very small photos are hard to enjoy; a lone photo on a page is a luxury.
            let least=zip(rows,heights).map{row,h in h*stretch*shrink*(row.map{list[$0].aspect}.min() ?? 1)}.min() ?? 0
            if least<area.width*0.3 {cost+=(area.width*0.3-least)/area.width*4}
            cost+=[0.55,0.12,0,0.05,0.22,0.5][n-1]
            if best==nil || cost<best!.cost-0.0001 {
                best=(cost,PhotoSheet(rows:rows,heights:heights.map{$0*stretch*shrink},captions:captions,stretch:stretch))
            }
        }
        if let best=best {return best}
        // Captions alone would overflow: keep one photo and give it half of the page.
        return (50+CGFloat(n),PhotoSheet(rows:ids.map{[$0]},heights:ids.map{_ in area.height*0.4/CGFloat(n)},captions:ids.map{captionHeight(list[$0],area.width)},stretch:1))
    }
    /// Splits the photos of a month into pages so that the whole run looks even.
    func sheets(_ list:[BookPhoto])->[PhotoSheet] {
        guard !list.isEmpty else{return []}
        let n=list.count
        var cost=[CGFloat](repeating:.infinity,count:n+1),pick=[(Int,PhotoSheet)?](repeating:nil,count:n+1)
        cost[0]=0
        for end in 1...n {
            for start in max(0,end-6)..<end where cost[start].isFinite {
                let option=arrange(list[start..<end],inside.size)
                let total=cost[start]+option.cost+0.35
                if total<cost[end] {cost[end]=total;pick[end]=(start,option.sheet)}
            }
        }
        var result=[PhotoSheet](),at=n
        while at>0,let step=pick[at] {result.append(step.1);at=step.0}
        return result.reversed()
    }
    private func gallery(_ list:[BookPhoto])->[PrintPage] {
        let gap=9*k,area=inside
        return sheets(list).map {sheet in
            var page=blank()
            let used=sheet.heights.reduce(0,+)+sheet.captions.reduce(0,+)+gap*1.3*CGFloat(sheet.rows.count-1)
            var y=area.minY+max(0,(area.height-used)/2)
            for (r,row) in sheet.rows.enumerated() {
                let sum=row.reduce(CGFloat(0)){$0+list[$1].aspect}
                let space=area.width-gap*CGFloat(row.count-1)
                // A row that had to shrink keeps its photo shapes and sits in the middle.
                let natural=space/sum,shrink=min(1,sheet.heights[r]/(natural*sheet.stretch))
                var x=area.minX+space*(1-shrink)/2
                for i in row {
                    let w=space*shrink*list[i].aspect/sum
                    page.ops.append(.picture(list[i].key,box(x,y,w,sheet.heights[r]),3*k))
                    drawCaption(&page,list[i],x:x,y:y+sheet.heights[r],width:w)
                    x+=w+gap
                }
                y+=sheet.heights[r]+sheet.captions[r]+gap*1.3
            }
            return page
        }
    }

    // MARK: Letters and the end

    private func letter(_ item:BookLetter)->[PrintPage] {
        let style=PrintType(size:11.5*k,lead:4.2*k),area=size.width-2*margin-16*k,x=margin+8*k,d=Day(item.day)
        var page=blank()
        let art=58*k
        page.ops.append(.art("WorldLetter",box((size.width-art)/2,margin*0.8,art,art),1,false))
        var y=heading(&page,"Thư gửi "+(item.who.isEmpty ? "chính mình":item.who),y:margin*0.8+art+4*k)
        y=put(&page,"Mở ngày \(d.label) · Âm \(d.lunar)",PrintType(size:8.6*k,serif:false),Self.soft,x:x,y:y-4*k,width:area,.center)+12*k
        if let key=item.picture {
            var h=min(size.height*0.3,area/item.aspect)
            let w=min(area,h*item.aspect);h=w/item.aspect
            page.ops.append(.picture(key,box((size.width-w)/2,y,w,h),3*k));y+=h+14*k
        }
        let foot=inside.maxY,tall=foot-margin
        let first=foot-y
        let parts=PrintText.split(item.body,style,width:area,heights:[max(first,40*k),tall],measure:measure)
        var pages=[PrintPage]()
        for (i,part) in parts.enumerated() {
            if i>0 {pages.append(page);page=blank();y=margin}
            y=put(&page,part,style,Self.text,x:x,y:y,width:area)
        }
        pages.append(page)
        return pages
    }
    private func empty()->PrintPage {
        var page=blank()
        var y=heading(&page,"Ghi chép",y:margin*0.8)+16*k
        while y<inside.maxY {
            page.ops.append(.stroke(.lines([CGPoint(x:margin,y:y),CGPoint(x:size.width-margin,y:y)]),Self.gold.faded(0.5),0.5,[1,2.4]))
            y+=21*k
        }
        return page
    }
    private func closing()->PrintPage {
        var page=blank()
        let art=92*k,next=lunarYearName(year+1),w=full.width,vista=w*724/2172
        page.ops.append(.art("LunarVista",box(full.minX,full.maxY-vista*0.92,w,vista),0.85,false))
        var y=size.height*0.17
        page.ops.append(.art(zodiacNames[((year+1-4)%12+12)%12],box((size.width-art)/2,y,art,art),1,false));y+=art+12*k
        y=heading(&page,"Hẹn gặp năm "+next,y:y)
        var line="Thêm một trang nữa cho nhà mình."
        if let day=Day.from(year+1,1,1,false) {line="Mùng một Tết là "+weekdays[day.week].lowercased()+", ngày "+day.label+".\n"+line}
        put(&page,line,PrintType(size:12*k,italic:true,lead:4*k),Self.text,x:margin,y:y,width:size.width-2*margin,.center)
        return page
    }
    private func back()->PrintPage {
        var page=PrintPage(size:size,ops:[.area(.rect(full),.flat(Self.night))])
        page.ops+=Ornament.drum(CGPoint(x:size.width/2,y:size.height*0.45),size.width*0.2,Self.wheat.faded(0.8))
        put(&page,"\(year)",PrintType(size:14*k,weight:1,track:3),Self.wheat,x:margin,y:size.height*0.45+size.width*0.2+18*k,width:size.width-2*margin,.center)
        return page
    }
    private let zodiacNames=["Rat","Buffalo","Tiger","Cat","Dragon","Snake","Horse","Goat","Monkey","Rooster","Dog","Pig"]

    /// The whole book, covers included. The number of pages is always a multiple of four, as printers need for binding.
    func pages()->[PrintPage] {
        var middle=[preface(),calendar()]
        for m in 1...12 {
            let list=photos.filter{Day($0.day).m==m},rows=notes.filter{Day($0.day).m==m}
            if list.isEmpty && rows.isEmpty {continue}
            middle+=month(m,list,rows)
        }
        for item in letters {middle+=letter(item)}
        while (middle.count+3)%4 != 0 {middle.append(empty())}
        middle.append(closing())
        for i in middle.indices {
            middle[i].folio=i+1
            let y=size.height-margin*0.72
            middle[i].ops.append(.text(String(i+1),PrintType(size:8.5*k,serif:true),Self.soft,box(margin,y,size.width-2*margin,14*k),.center))
        }
        return [cover()]+middle+[back()]
    }
}
