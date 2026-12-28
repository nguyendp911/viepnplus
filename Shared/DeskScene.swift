import SwiftUI
import WidgetKit

private extension Color {
    static func enamel(_ rgb:Int)->Color {
        Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
}
private extension DeskKind {
    // Top light, base, lettering and secondary ink.
    var colors:(Int,Int,Int,Int) {
        switch self {
        case .karst:return (0x18786d,0x062c2d,0xfffbef,0xffda91)
        case .moon:return (0x334a84,0x111632,0xfffbf0,0xffda93)
        case .coast:return (0xd1f6ef,0x8ddbd8,0x07383d,0x145c60)
        case .tet:return (0xbb3925,0x580e19,0xfff6e2,0xffd986)
        case .korean:return (0xfff4e8,0xf2cbbb,0x422836,0x803945)
        case .birthday:return (0x97405d,0x41152f,0xfff8f1,0xffd2a8)
        case .lanterns:return (0x914221,0x30192b,0xfff6e5,0xffd285)
        case .sundial:return (0x3b4861,0x121c2b,0xfff8ec,0xffdc96)
        case .bonsai:return (0x385d41,0x112e27,0xfffaeb,0xf6da92)
        }
    }
}

struct DeskScene:View {
    let model:DeskModel
    let family:WidgetFamily
    var mono=false
    private var kind:DeskKind {model.kind}
    private var day:Day {model.today}
    private var ink:Color {mono ? .primary : .enamel(kind.colors.2)}
    private var accent:Color {mono ? .primary : .enamel(kind.colors.3)}
    private var small:Bool {family == .systemSmall}
    private var large:Bool {family == .systemLarge}
    var background:some View {
        ZStack {
            LinearGradient(colors:[Color.enamel(kind.colors.0),.enamel(kind.colors.1)],startPoint:.topLeading,endPoint:.bottomTrailing)
            RadialGradient(colors:[.white.opacity(0.20),.clear],
                center:UnitPoint(x:small ? 0.49:0.78,y:small ? 0.31:0.26),startRadius:0,endRadius:small ? 81:144)
            RoundedRectangle(cornerRadius:small ? 21:24,style:.continuous)
                .strokeBorder(LinearGradient(colors:[.white.opacity(0.45),.clear,.white.opacity(0.18)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:1)
        }
    }
    private func progress(_ focus:Day)->Double? {
        switch kind {
        case .bonsai:return Double(day.d)/Double(day.count)
        case .coast:return Double(min(day.week+1,6))/6
        case .moon:
            let previous=Day(focus.id-15)
            let length=Double(previous.ld)
            return 1-Double(focus.id-day.id)/max(1,length)
        case .tet:
            let start=Day.from(focus.ly-1,1,1,false)
            return 1-Double(focus.id-day.id)/Double(max(1,focus.id-(start?.id ?? focus.id-365)))
        default:return nil
        }
    }
    @ViewBuilder private var miniature:some View {
        let item=Image(kind.art).resizable()
        if #available(iOS 18.0,*) {
            item.widgetAccentedRenderingMode(.fullColor).scaledToFit()
        } else {item.scaledToFit()}
    }
    private func object(_ focus:Day,_ size:CGFloat)->some View {
        let fraction=progress(focus)
        let width=size*(fraction == nil ? 0.97 : 0.83)
        return ZStack {
            if let fraction {
                Circle().stroke(ink.opacity(0.14),lineWidth:size*0.046)
                    .padding(size*0.034)
                Image("DeskBrass").resizable()
                    .mask(Circle().trim(from:0,to:max(0,min(1,fraction))).stroke(style:StrokeStyle(lineWidth:size*0.09,lineCap:.round)).padding(size*0.034).rotationEffect(.degrees(-90)))
            }
            Ellipse().fill(.black.opacity(mono ? 0:0.30)).frame(width:width*0.84,height:size*0.07)
                .blur(radius:size*0.036).offset(y:width*0.45)
            miniature.frame(width:width,height:width)
                .shadow(color:.black.opacity(mono ? 0:0.22),radius:2,y:2)
        }.frame(width:size,height:size).accessibilityHidden(true)
    }

    private func heading(_ label:String,_ fontSize:CGFloat)->some View {
        Text(label.uppercased()).font(.system(size:fontSize,weight:.bold,design:.rounded))
            .tracking(0.85).foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.69)
    }
    private func main(_ label:String,_ size:CGFloat)->some View {
        Text(label).font(.system(size:size,weight:.bold,design:kind == .korean ? .default : .serif))
            .lineLimit(kind == .korean || kind == .lanterns ? 2:1).minimumScaleFactor(0.60)
    }
    private func compact(_ focus:Day,_ copy:DeskModel.Copy,_ size:CGFloat)->some View {
        let lesson=kind == .korean
        let longTitle=lesson || kind == .lanterns
        return VStack(spacing:size*0.009) {
            heading(lesson ? "Tiếng Hàn" : copy.heading,size*0.067)
            object(focus,size*(lesson ? 0.40:longTitle ? 0.44:0.48))
            main(copy.main,size*(lesson ? 0.103:longTitle ? 0.12:0.144))
            Text(copy.detail).font(.system(size:size*0.074,weight:.medium))
                .foregroundStyle(ink.opacity(0.94)).lineLimit(lesson ? 2:1).minimumScaleFactor(0.71)
        }.multilineTextAlignment(.center).padding(.horizontal,size*0.066)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    private func wide(_ focus:Day,_ copy:DeskModel.Copy,_ size:CGFloat)->some View {
        let lesson=kind == .korean
        let longTitle=lesson || kind == .lanterns
        return HStack(spacing:size*0.035) {
            VStack(alignment:.leading,spacing:size*0.039) {
                heading(copy.heading,size*0.078)
                main(copy.main,size*(lesson ? 0.15:longTitle ? 0.173:0.226))
                Text(copy.detail).font(.system(size:size*0.097,weight:.semibold))
                    .lineLimit(lesson ? 2:1).minimumScaleFactor(0.71)
                Text(copy.extra).font(.system(size:size*0.082,weight:.medium))
                    .foregroundStyle(lesson ? accent:ink.opacity(0.85))
                    .lineLimit(lesson ? 2:1).minimumScaleFactor(0.72)
            }.frame(maxWidth:.infinity,alignment:.leading)
            object(focus,size*(lesson ? 0.73:0.87))
        }.padding(.leading,size*0.112).padding(.trailing,size*0.068)
    }
    var body:some View {
        let focus=model.focus
        let copy=model.copy(for:focus)
        GeometryReader { geo in
            let w=geo.size.width,h=geo.size.height
            let size=min(w/2.04,large ? h*0.46:h)
            if small {
                compact(focus,copy,min(w,h))
            } else if large {
                VStack(spacing:0) {
                    wide(focus,copy,size).frame(height:h*0.47)
                    Rectangle().fill(ink.opacity(0.18)).frame(height:1).padding(.horizontal,18)
                    detail(focus).padding(.horizontal,17).padding(.top,10).padding(.bottom,14)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                }
            } else {
                wide(focus,copy,size).frame(width:w,height:h)
            }
        }.foregroundStyle(ink).accessibilityElement(children:.combine)
    }

    private func fact(_ title:String,_ value:String)->some View {
        HStack(spacing:10) {
            Text(title).font(.system(size:15,weight:.medium))
            Spacer(minLength:0)
            Text(value).font(.system(size:15,weight:.bold,design:.rounded)).foregroundStyle(accent)
        }.lineLimit(1).minimumScaleFactor(0.72).frame(maxHeight:.infinity)
    }
    private func calendar(month:Bool)->some View {
        let start=month ? day.first:day.id-day.week
        let offset=Day(start).week
        let rows=month ? (day.count+offset+6)/7:1
        return VStack(spacing:1) {
            HStack(spacing:2) {
                ForEach(0..<7,id:\.self){i in
                    Text(i==6 ? "CN":"T\(i+2)").font(.system(size:11,weight:.bold)).foregroundStyle(accent).frame(maxWidth:.infinity)
                }
            }
            ForEach(0..<rows,id:\.self){r in
                HStack(spacing:2) {
                    ForEach(0..<7,id:\.self){i in
                        let date=Day(start+r*7+i-offset)
                        let marked=date == day || (kind == .coast && i>4)
                        VStack(spacing:2){
                            Text(!month || date.m==day.m ? String(date.d):"")
                                .font(.system(size:month ? 13:16,weight:.bold,design:.rounded))
                            if !month {Text("\(date.ld)/\(date.lm)").font(.system(size:10,weight:.medium))}
                        }.lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(accent.opacity(marked ? 0.30:0),in:RoundedRectangle(cornerRadius:9))
                            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(date == day ? accent:.clear,lineWidth:1))
                    }
                }
            }
        }
    }
    @ViewBuilder private func detail(_ focus:Day)->some View {
        switch kind {
        case .bonsai:calendar(month:true)
        case .karst,.coast:
            VStack(alignment:.leading,spacing:8) {
                heading("Tuần này · Dương / Âm",12)
                calendar(month:false)
                fact(kind == .karst ? "Tiết khí tiếp theo":"Bắt đầu tuần mới",kind == .karst ? day.followingTerm.term+" · "+day.followingTerm.label : Day(day.id+7-day.week).label)
            }
        case .sundial:
            VStack(alignment:.leading,spacing:6) {
                heading("Sáu giờ tốt · "+focus.label,12)
                ForEach(0..<2,id:\.self){r in
                    HStack(spacing:6) {
                        ForEach(0..<3,id:\.self){c in
                            let index=focus.hours[r*3+c]
                            let picked=index==DeskModel.goodHour(day,model.hour).branch
                            VStack(spacing:2) {
                                Text(animals[index]).font(.system(size:16,weight:.bold,design:.serif))
                                Text(DeskModel.span(index)).font(.system(size:13,weight:.medium))
                            }.frame(maxWidth:.infinity,maxHeight:.infinity)
                                .background((picked ? accent:ink).opacity(picked ? 0.26:0.07),in:RoundedRectangle(cornerRadius:11))
                        }
                    }
                }
            }
        case .korean:
            let phrase=KoreanPhrase.forDay(Day(day.id-1))
            VStack(alignment:.leading,spacing:5) {
                heading("Ôn lại hôm qua",12)
                Text(phrase.hangul).font(.system(size:19,weight:.semibold))
                Text(phrase.reading).font(.system(size:13)).foregroundStyle(accent)
                Text(phrase.translation).font(.system(size:15))
                Label("Chạm để luyện nghe",systemImage:"speaker.wave.2.fill").font(.system(size:12,weight:.bold)).foregroundStyle(accent)
            }.frame(maxWidth:.infinity,alignment:.leading).lineLimit(2).minimumScaleFactor(0.7)
        case .birthday:
            if let birth=model.birth {
                VStack(spacing:0) {
                    fact("Ngày sinh",birth.label)
                    fact("Tròn tuổi",String(focus.y-birth.y))
                    if let next=DeskModel.nextBirthday(birth,from:Day(focus.id+1)){
                        fact("Sinh nhật tiếp theo",next.label)
                    }
                }
            } else {
                VStack(alignment:.leading,spacing:8) {
                    heading("Cài ngày sinh",12)
                    Text(kind.guide).font(.system(size:16,weight:.medium))
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        case .tet:
            VStack(spacing:0) {
                ForEach(0..<3,id:\.self){i in
                    let d=Day(focus.id+i)
                    fact("Mùng \(i+1)",weekdays[d.week]+" · "+d.label)
                }
            }
        case .moon,.lanterns:
            VStack(alignment:.leading,spacing:0) {
                heading(kind == .moon ? "Các ngày rằm tiếp theo":"Các lễ tiếp theo",12)
                let days=following(focus)
                ForEach(days){d in
                    fact(kind == .moon ? "Rằm tháng \(d.lm)"+(d.leap ? " nhuận":""):DeskModel.feast(d),d.label)
                }
            }
        }
    }
    private func following(_ start:Day)->[Day] {
        var list=[Day]()
        for i in 1...200 {
            let d=Day(start.id+i)
            guard Day.range.contains(d.id) else {break}
            if kind == .moon ? d.ld==15 : !DeskModel.feast(d).isEmpty {list.append(d)}
            if list.count==3 {break}
        }
        return list
    }
}
