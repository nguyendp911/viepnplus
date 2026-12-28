import SwiftUI
import WidgetKit

/// The user's own calendar on the home and lock screen, with a round button to finish each row.
struct PlanCard:View {
    let board:PlanBoard?
    let now:Date
    let family:WidgetFamily
    var mono=false
    private var day:Day {Day(now).safe}
    private var small:Bool {family == .systemSmall}
    private var large:Bool {family == .systemLarge}
    private var rows:[PlanRow] {board?.on(day) ?? []}
    private var finished:Int {rows.filter(\.done).count}
    private var known:Bool {board.map{$0.until>=day.id} ?? false}
    private var ink:Color {mono ? .primary:Color(red:0.055,green:0.21,blue:0.19)}
    private var pine:Color {mono ? .primary:Color(red:0.047,green:0.32,blue:0.28)}
    private var red:Color {mono ? .primary:Color(red:0.69,green:0.20,blue:0.10)}
    private var gold:Color {mono ? .primary:Sheen.gold}
    private var pale:Color {mono ? .primary:.white}

    var canvas:some View {
        LinearGradient(colors:[Color(red:1,green:0.992,blue:0.965),Color(red:0.965,green:0.933,blue:0.866)],startPoint:.topLeading,endPoint:.bottomTrailing)
    }
    private var side:some View {
        LinearGradient(colors:[Color(red:0.047,green:0.32,blue:0.28),Color(red:0.024,green:0.18,blue:0.17)],startPoint:.top,endPoint:.bottom)
    }
    private var tally:String {rows.isEmpty ? "Ngày trống":"\(finished)/\(rows.count) việc xong"}

    var body:some View {
        GeometryReader {g in
            let w=g.size.width,h=g.size.height
            Group {
                if small {compact(h)}
                else if large {full(w,h)}
                else {
                    HStack(spacing:0) {
                        date(h).frame(width:w*0.31,height:h)
                            .background {if !mono {side}}
                        list(board?.today(now,3) ?? [],h,3).padding(.horizontal,h*0.085).padding(.vertical,h*0.05)
                    }
                }
            }.frame(width:w,height:h)
        }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.7)
    }
    private func date(_ h:CGFloat)->some View {
        VStack(alignment:.leading,spacing:0) {
            Text(weekdays[day.week].uppercased()).tracking(0.6).font(.system(size:h*0.074,weight:.bold)).foregroundStyle(gold)
            Text(String(day.d)).font(.system(size:h*0.335,weight:.bold,design:.serif)).tracking(-1).frame(height:h*0.34).widgetAccentable()
            Text("Âm "+day.lunar).font(.system(size:h*0.082,weight:.bold))
            Text(day.holiday.isEmpty ? day.term:day.holiday).font(.system(size:h*0.077,weight:.medium)).opacity(0.86).padding(.top,h*0.012)
            Spacer(minLength:0)
            Text(known ? tally:"Tháng \(day.m)").font(.system(size:h*0.074,weight:.bold)).foregroundStyle(gold)
        }.foregroundStyle(pale).padding(.leading,h*0.105).padding(.trailing,h*0.05).padding(.vertical,h*0.095)
            .frame(maxWidth:.infinity,alignment:.leading)
    }
    @ViewBuilder private func list(_ shown:[PlanRow],_ h:CGFloat,_ slots:Int)->some View {
        if shown.isEmpty {empty(h)}
        else {
            VStack(spacing:0) {
                ForEach(Array(shown.enumerated()),id:\.element.id) {i,row in
                    if i>0 {Rectangle().fill(ink.opacity(0.11)).frame(height:0.8)}
                    line(row,h).frame(maxHeight:h/CGFloat(slots))
                }
            }.frame(maxHeight:.infinity)
        }
    }
    private func line(_ row:PlanRow,_ h:CGFloat)->some View {
        HStack(spacing:h*0.052) {
            tick(row,h*0.142)
            VStack(alignment:.leading,spacing:0) {
                Text(row.title).font(.system(size:h*0.084,weight:.semibold)).strikethrough(row.done)
                Text(row.clock).font(.system(size:h*0.077,weight:.bold,design:.rounded)).foregroundStyle(red)
            }.opacity(row.done ? 0.5:1).privacySensitive()
            Spacer(minLength:0)
        }.frame(maxHeight:.infinity)
    }
    private func tick(_ row:PlanRow,_ size:CGFloat)->some View {
        Button(intent:TickPlan(row.id)) {
            ZStack {
                if row.done {
                    Circle().fill(pine)
                    Image(systemName:"checkmark").font(.system(size:size*0.5,weight:.heavy)).foregroundStyle(mono ? Color.black:.white)
                        .blendMode(mono ? .destinationOut:.normal)
                } else {Circle().strokeBorder(pine,lineWidth:1.7)}
            }.compositingGroup().frame(width:size,height:size).padding(5).contentShape(Rectangle())
        }.buttonStyle(.plain).padding(-5)
            .accessibilityLabel((row.done ? "Đánh dấu chưa xong ":"Hoàn thành ")+row.title)
    }
    @ViewBuilder private func empty(_ h:CGFloat)->some View {
        let (icon,title,note):(String,String,String) = board==nil
            ? ("arrow.up.forward.app","Mở ViePN Plus","Mở app một lần để đưa lịch lên đây.")
            : known ? ("sun.max","Hôm nay chưa có lịch",nextLine)
            : ("arrow.clockwise","Lịch cần làm mới","Mở app để lấy lịch mới nhất.")
        VStack(alignment:.leading,spacing:h*0.025) {
            Image(systemName:icon).font(.system(size:h*0.13,weight:.semibold)).foregroundStyle(pine).padding(.bottom,h*0.02)
            Text(title).font(.system(size:h*0.10,weight:.bold,design:.serif))
            Text(note).font(.system(size:h*0.078,weight:.medium)).opacity(0.78).lineLimit(2).privacySensitive()
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
    }
    private var nextLine:String {
        guard let row=board?.upcoming(now).first else{return "Chạm để thêm việc hoặc lịch hẹn."}
        return "Kế tiếp \(Day(row.day).d)/\(Day(row.day).m): \(row.title)"
    }
    private func compact(_ h:CGFloat)->some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(alignment:.firstTextBaseline,spacing:h*0.04) {
                Text(String(day.d)).font(.system(size:h*0.23,weight:.bold,design:.serif)).foregroundStyle(red).widgetAccentable()
                VStack(alignment:.leading,spacing:0) {
                    Text(weekdays[day.week]).font(.system(size:h*0.082,weight:.bold))
                    Text("Âm "+day.lunar).font(.system(size:h*0.076,weight:.medium)).opacity(0.8)
                }
                Spacer(minLength:0)
                if !rows.isEmpty {Text("\(finished)/\(rows.count)").font(.system(size:h*0.085,weight:.heavy,design:.rounded)).foregroundStyle(pine)}
            }.frame(height:h*0.25)
            Rectangle().fill(ink.opacity(0.13)).frame(height:0.8).padding(.vertical,h*0.02)
            list(board?.today(now,2) ?? [],h,3)
        }.padding(h*0.09)
    }
    private func full(_ w:CGFloat,_ h:CGFloat)->some View {
        let u=h*0.47
        let later=(board?.upcoming(now) ?? []).filter{$0.day>day.id}.prefix(3)
        return VStack(spacing:0) {
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:0) {
                    Text("\(weekdays[day.week]), \(day.d) tháng \(day.m)").font(.system(size:u*0.13,weight:.bold,design:.serif)).widgetAccentable()
                    Text("Âm \(day.lunar) · \(day.name) · "+(day.holiday.isEmpty ? day.term:day.holiday)).font(.system(size:u*0.082,weight:.medium)).opacity(0.86).padding(.top,u*0.02)
                }
                Spacer(minLength:u*0.05)
                if !rows.isEmpty {
                    ZStack {
                        Circle().stroke(pale.opacity(0.24),lineWidth:4)
                        Circle().trim(from:0,to:CGFloat(finished)/CGFloat(rows.count)).stroke(gold,style:StrokeStyle(lineWidth:4,lineCap:.round)).rotationEffect(.degrees(-90))
                        Text("\(finished)/\(rows.count)").font(.system(size:u*0.095,weight:.heavy,design:.rounded))
                    }.frame(width:u*0.29,height:u*0.29)
                }
            }.foregroundStyle(pale).padding(.horizontal,u*0.11).frame(height:h*0.205)
                .background {if !mono {side}}
            list(board?.today(now,4) ?? [],u,4).padding(.horizontal,u*0.11).padding(.vertical,u*0.03).frame(height:h*(later.isEmpty ? 0.78:0.49))
            if !later.isEmpty {
                VStack(alignment:.leading,spacing:0) {
                    Text("SẮP TỚI").tracking(0.8).font(.system(size:u*0.068,weight:.heavy)).foregroundStyle(red).padding(.top,u*0.06)
                    ForEach(Array(later)) {row in
                        let d=Day(row.day)
                        HStack(spacing:u*0.05) {
                            Text("\(d.week==6 ? "CN":"T\(d.week+2)") \(d.d)/\(d.m)").font(.system(size:u*0.08,weight:.bold,design:.rounded)).frame(width:u*0.36,alignment:.leading)
                            Text(row.title).font(.system(size:u*0.084,weight:.semibold)).privacySensitive()
                            Spacer(minLength:0)
                            Text(row.clock).font(.system(size:u*0.08,weight:.bold,design:.rounded)).foregroundStyle(red)
                        }.frame(maxHeight:.infinity)
                    }
                }.padding(.horizontal,u*0.11).padding(.bottom,u*0.05).frame(height:h*0.305)
                    .background {if !mono {pine.opacity(0.07)}}
            }
        }
    }
}
/// The same calendar under the lock screen clock.
struct PlanMini:View {
    let board:PlanBoard?
    let now:Date
    let family:WidgetFamily
    private var next:[PlanRow] {
        let today=Day(now).id
        let list=board?.upcoming(now) ?? []
        let near=list.filter{$0.day==today}
        return near.isEmpty ? list:near
    }
    private func stamp(_ r:PlanRow)->String {r.day==Day(now).id ? r.clock:"\(Day(r.day).d)/\(Day(r.day).m)"}
    private var line:String {
        guard board != nil else{return "Mở ViePN Plus để xem lịch"}
        return next.first.map{stamp($0)+" · "+$0.title} ?? "Chưa có lịch sắp tới"
    }
    var body:some View {
        switch family {
        case .accessoryInline:Text(line).privacySensitive()
        case .accessoryCircular:
            GeometryReader {g in
                let u=min(g.size.width,g.size.height)/62
                ZStack {
                    Circle().fill(.primary).opacity(0.18)
                    VStack(spacing:0) {
                        if let first=next.first {
                            Text(stamp(first)).font(.system(size:17*u,weight:.heavy,design:.rounded))
                            Text(first.day==Day(now).id ? "\(next.count) việc":first.clock).font(.system(size:10.5*u,weight:.bold,design:.rounded)).opacity(0.9)
                        } else {
                            Image(systemName:board==nil ? "arrow.up.forward.app":"checkmark").font(.system(size:19*u,weight:.bold))
                            Text(board==nil ? "Mở app":"Rảnh").font(.system(size:10.5*u,weight:.bold,design:.rounded))
                        }
                    }.frame(width:52*u)
                }.frame(width:62*u,height:62*u).frame(width:g.size.width,height:g.size.height)
            }.lineLimit(1).minimumScaleFactor(0.65).accessibilityElement(children:.ignore).accessibilityLabel(line)
        default:
            GeometryReader {g in
                let u=min(g.size.width/160,g.size.height/68)
                Group {
                    if next.isEmpty {
                        VStack(alignment:.leading,spacing:3*u) {
                            Text(board==nil ? "Mở ViePN Plus":"Chưa có lịch sắp tới").font(.system(size:14*u,weight:.bold))
                            Text(board==nil ? "để đưa lịch lên màn hình khóa":"Chạm để thêm việc").font(.system(size:12*u,weight:.medium)).opacity(0.86)
                        }
                    } else {
                        VStack(spacing:0) {
                            ForEach(Array(next.prefix(3).enumerated()),id:\.element.id) {i,row in
                                HStack(spacing:6*u) {
                                    Capsule().fill(.primary).frame(width:3*u,height:15*u).opacity(i==0 ? 1:0.45)
                                    Text(stamp(row)).font(.system(size:13*u,weight:.heavy,design:.rounded)).monospacedDigit().frame(width:38*u,alignment:.leading)
                                    Text(row.title).font(.system(size:13*u,weight:i==0 ? .bold:.medium)).privacySensitive()
                                    Spacer(minLength:0)
                                }.frame(height:22.5*u)
                            }
                        }
                    }
                }.frame(width:g.size.width,height:g.size.height,alignment:.leading)
            }.lineLimit(1).minimumScaleFactor(0.75).accessibilityElement(children:.combine)
        }
    }
}
