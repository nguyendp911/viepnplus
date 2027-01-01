import SwiftUI

/// Solid shapes in one colour for the row under the clock. Drawn on 160 x 68 or 62 x 62 points.
extension CraftPen {
    func strip(_ k:CraftStrip,_ f:CraftFacts) {
        let hour=f.hour ?? 12
        switch k {
        case .week:
            let row=f.row,g:CGFloat=2.5,w=(160-g*6)/7
            for c in 0..<7 {
                let on=c==f.week,x=CGFloat(c)*(w+g),y:CGFloat=on ? 11:15,h:CGFloat=67-y-3
                text(CraftFacts.short[c],x+w/2,on ? 4.5:7,9,on ? .heavy:.semibold,Tone(0xFFFFFF,on ? 1:0.75))
                slab(x,y,w,h,5,on ? s.accent:s.face,3)
                text(String(row[c].day),x+w/2,y+h*0.38,on ? 15:14,.heavy,on ? s.accentInk:s.ink,fit:w-3)
                text(String(row[c].lunar),x+w/2,y+h*0.76,8.5,.semibold,on ? s.accentInk:Tone(0xFFFFFF,0.8))
            }
        case .bloc:
            pad(CGRect(x:2,y:2,width:58,height:64),f)
            side(70,"Tháng \(f.m)",f.day.name,"Âm "+f.lunarShort)
        case .cubes:
            form(.cubes,f,CGRect(x:0,y:1,width:66,height:66))
            side(72,f.weekday,"\(f.d) tháng \(f.m)","Âm "+f.lunarShort)
        case .ring:
            ring(CGRect(x:0,y:2,width:64,height:64),f)
            side(72,"Âm lịch","\(f.ld) tháng \(f.lm)"+(f.leap ? "N":""),f.moonNote)
        case .flip:
            for (j,t) in [(f.d,"NGÀY"),(f.m,"THÁNG"),(f.ld,"ÂM")].enumerated() {card(CGRect(x:CGFloat(j)*55,y:0,width:50,height:67),t.0,t.1,j==0)}
        case .count:
            let end=tiles(f,CGRect(x:0,y:4,width:104,height:57),34)
            side(end+6,f.left==0 ? "":"ngày nữa",f.left==0 ? (f.event=="Tết" ? "là Tết":f.event):"tới "+f.event,f.day.name)
        case .month:
            month(f,CGRect(x:0,y:1,width:92,height:66),2.4)
            side(101,CraftFacts.short[f.week]+", tháng \(f.m)","Ngày \(f.d)","Âm "+f.lunarShort)
        case .stairs:
            let row=f.row,w:CGFloat=(160-2.5*6)/7
            for c in 0..<7 {
                let on=c==f.week,far=CGFloat(abs(c-f.week)),x=CGFloat(c)*(w+2.5)
                let h:CGFloat=on ? 64:max(38,52-far*5),ink=on ? s.accentInk:s.ink
                slab(x,67-h,w,h-3,5,on ? s.accent:s.face,3)
                text(String(row[c].day),x+w/2,67-h+(on ? 14:11.5),on ? 15:13,.heavy,ink,fit:w-3)
                if on {text(f.lunarShort,x+w/2,67-h+32,9,.bold,ink,fit:w-3)}
                text(CraftFacts.short[c],x+w/2,55.5,8.5,.bold,on ? ink:Tone(0xFFFFFF,0.78))
            }
        case .hours:
            let now=Day.chi(hour),good=f.day.hours,w:CGFloat=(160-2.4*11)/12
            text("Giờ "+animals[now],0,9,16,.heavy,s.ink,0,fit:92)
            text(Day.span(now),158,9,12,.bold,s.ink.fade(0.82),1)
            for i in 0..<12 {
                let fine=good.contains(i),x=CGFloat(i)*(w+2.4),h:CGFloat=fine ? 29:17
                slab(x,67-h,w,h-2.5,3.5,fine ? s.accent:s.face,2.5)
                if i==now {fill(poly([CGPoint(x:x+w/2-4,y:67-h-8),CGPoint(x:x+w/2+4,y:67-h-8),CGPoint(x:x+w/2,y:67-h-2.5)]),.white)}
            }
        case .year:
            let w:CGFloat=(160-3*5)/6
            for m in 1...12 {
                let c=CGFloat((m-1)%6),y:CGFloat=m>6 ? 34.5:0,x=c*(w+3),on=m==f.m
                slab(x,y,w,29,6,on ? s.accent:m<f.m ? [Tone(0xFFFFFF,0.62),Tone(0xFFFFFF,0.45),Tone(0xFFFFFF,0.28)]:s.face,3.5)
                text(String(m),x+w/2,y+14.5,15,.heavy,on ? s.accentInk:s.ink)
            }
        case .day:
            let w:CGFloat=(160-1.9*23)/24
            text("Còn \(24-hour) giờ",0,12,18,.heavy,s.ink,0)
            text("hôm nay",158,13,12,.bold,s.ink.fade(0.82),1)
            for i in 0..<24 {
                let h:CGFloat=i==hour ? 34:i%6==0 ? 24:19
                fill(rr(CGFloat(i)*(w+1.9),67-h,w,h,2.2),Tone(0xFFFFFF,i==hour ? 1:i<hour ? 0.24:0.58))
            }
        case .moon:
            globe(33,34,32,f.day.phase)
            side(74,f.day.moonName,"Âm "+f.lunarShort,f.moonNote)
        }
    }
    func badge(_ k:CraftStrip,_ f:CraftFacts) {
        let hour=f.hour ?? 12
        switch k {
        case .week,.bloc:pad(CGRect(x:5,y:1,width:52,height:60),f)
        case .cubes:form(.cubes,f,CGRect(x:1,y:3,width:60,height:57))
        case .ring:ring(CGRect(x:0,y:0,width:62,height:62),f)
        case .flip:card(CGRect(x:7,y:3,width:48,height:57),f.d,"T\(f.m)",true)
        case .count:
            let n=CGFloat(f.tiles.count),w:CGFloat=f.left==0 ? 58:min(26,(60-(n-1)*2)/n),all:CGFloat=n*w+(n-1)*2
            _=tiles(f,CGRect(x:31-all/2,y:4,width:all,height:36),w,2)
            text("tới "+f.event,31,53,11.5,.bold,s.ink,fit:58)
        case .month:month(f,CGRect(x:5,y:8,width:52,height:45),1.6)
        case .stairs:
            for j in -1...1 {
                let d=Day(f.day.id+j).safe,on=j==0,h:CGFloat=on ? 54:38,x:CGFloat=31+CGFloat(j)*19-8.5,ink=on ? s.accentInk:s.ink
                slab(x,58-h,17,h-3,5,on ? s.accent:s.face,3)
                text(String(d.d),x+8.5,58-h+13,on ? 13.5:12,.heavy,ink,fit:15)
                text(CraftFacts.short[d.week],x+8.5,47,7.5,.bold,ink)
            }
        case .hours:
            let now=Day.chi(hour),good=f.day.hours
            for i in 0..<12 {
                let a=(Double(i)*30-90)*Double.pi/180,z:CGFloat=i==now ? 5:good.contains(i) ? 3.6:2
                fill(disc(31+CGFloat(cos(a))*25.5,31+CGFloat(sin(a))*25.5,z),Tone(0xFFFFFF,good.contains(i) || i==now ? 1:0.45))
            }
            text(animals[now],31,26,14,.heavy,s.ink,fit:36)
            text(good.contains(now) ? "giờ tốt":"giờ",31,40.5,8.5,.bold,s.ink.fade(0.84),fit:28)
        case .year:
            for m in 1...12 {
                let x=8+CGFloat((m-1)%4)*12,y=4+CGFloat((m-1)/4)*12
                fill(rr(x,y,10,10,2.6),Tone(0xFFFFFF,m==f.m ? 1:m<f.m ? 0.5:0.24))
            }
            text("Tháng \(f.m)",31,50,12,.heavy,s.ink,fit:54)
        case .day:
            for i in 0..<24 {
                let a=(Double(i)*15-90)*Double.pi/180,x=CGFloat(cos(a)),y=CGFloat(sin(a)),near:CGFloat=i==hour ? 22:24.5
                line(poly([CGPoint(x:31+x*near,y:31+y*near),CGPoint(x:31+x*29,y:31+y*29)],closed:false),Tone(0xFFFFFF,i==hour ? 1:i<hour ? 0.28:0.7),i==hour ? 4:2.6)
            }
            text(String(24-hour),31,27,19,.heavy,s.ink)
            text("giờ nữa",31,40.5,8,.bold,s.ink.fade(0.84),fit:29)
        case .moon:globe(31,31,29,f.day.phase)
        }
    }
    private func side(_ x:CGFloat,_ a:String,_ b:String,_ c:String) {
        text(a,x,14,12,.bold,s.ink.fade(0.84),0,fit:158-x)
        text(b,x,33,17,.heavy,s.ink,0,fit:158-x)
        text(c,x,53,12,.semibold,s.ink.fade(0.84),0,fit:158-x)
    }
    private func month(_ f:CraftFacts,_ b:CGRect,_ g:CGFloat) {
        let rows=CGFloat((f.blanks+f.count+6)/7),w=(b.width-g*6)/7,h=(b.height-g*(rows-1))/rows
        for d in 1...f.count {
            let q=f.blanks+d-1,x=b.minX+CGFloat(q%7)*(w+g),y=b.minY+CGFloat(q/7)*(h+g)
            fill(rr(x,y,w,h,min(3,h*0.3)),Tone(0xFFFFFF,d==f.d ? 1:d<f.d ? 0.5:0.24))
        }
    }
    private func pad(_ b:CGRect,_ f:CraftFacts) {
        let top=b.minY+3,h=b.height-7
        slab(b.minX,top,b.width,h,9,s.face,4)
        inside(rr(b.minX,top,b.width,h,9)) {$0.fill($0.rr(b.minX,top,b.width,b.height*0.26,0),s.accent[0])}
        text(f.weekday.uppercased(),b.midX,top+b.height*0.135,b.width*0.155,.heavy,s.accentInk,fit:b.width*0.86)
        text(String(f.d),b.midX,b.minY+b.height*0.62,b.width*0.62,.heavy,s.ink)
        for x in [b.minX+b.width*0.27,b.minX+b.width*0.73] {fill(rr(x-1.5,b.minY-1,3,7,1.5),s.accent[0])}
    }
    private func ring(_ b:CGRect,_ f:CraftFacts) {
        let r=b.width/2,days=f.day.monthDays
        for n in 1...days {
            let t=(Double(n-1)*360/Double(days)-90)*Double.pi/180,on=n==f.ld
            let z:CGFloat=on ? 3.7:n<f.ld ? 2:1.5
            let x=b.midX+CGFloat(cos(t))*(r-4),y=b.midY+CGFloat(sin(t))*(r-4)
            fill(disc(x,y,z),Tone(0xFFFFFF,n<=f.ld ? 1:0.42))
        }
        fill(disc(b.midX,b.midY,r*0.7),s.face[2])
        text(String(f.ld),b.midX,b.midY-2,r*0.72,.heavy,s.ink)
        text("T\(f.lm)",b.midX,b.midY+r*0.42,r*0.27,.bold,s.ink.fade(0.84))
    }
    private func card(_ b:CGRect,_ n:Int,_ name:String,_ strong:Bool) {
        let ink=strong ? s.accentInk:s.ink,mid=b.minY+b.height*0.4
        slab(b.minX,b.minY,b.width,b.height-3,9,strong ? s.accent:s.face,3)
        text(String(format:"%02d",n),b.midX,mid,min(b.width*0.62,b.height*0.5),.heavy,ink)
        text(name,b.midX,b.minY+b.height*0.79,min(9.5,b.width*0.2),.bold,strong ? ink:ink.fade(0.84))
        clear(rr(b.minX,mid-0.6,b.width,1.2,0))
    }
    /// Digits of the countdown. Gives back where they end.
    private func tiles(_ f:CraftFacts,_ b:CGRect,_ wide:CGFloat,_ gap:CGFloat=3)->CGFloat {
        let n=f.tiles,word=f.left==0
        let w:CGFloat=word ? min(b.width,72):min(wide,(b.width-CGFloat(n.count-1)*gap)/CGFloat(n.count))
        for (j,t) in n.enumerated() {
            let x=b.minX+CGFloat(j)*(w+gap),last=j==n.count-1
            slab(x,b.minY,w,b.height,8,last ? s.accent:s.face,3)
            text(t,x+w/2,b.midY,b.height*(word ? 0.3:0.64),.heavy,last ? s.accentInk:s.ink,fit:w-6)
        }
        return b.minX+CGFloat(n.count)*(w+gap)-gap
    }
}
struct CraftStripView:View {
    let face:CraftStrip
    let facts:CraftFacts
    var round=false
    private var words:String {face == .count ? facts.spoken(.count):facts.spoken(.plain)}
    var body:some View {
        Canvas {c,z in
            let box=round ? CGSize(width:62,height:62):CGSize(width:160,height:68)
            let k=min(z.width/box.width,z.height/box.height)
            var q=c
            q.translateBy(x:round ? (z.width-box.width*k)/2:0,y:(z.height-box.height*k)/2)
            q.scaleBy(x:k,y:k)
            let pen=CraftPen(c:q,s:.mono,mono:true)
            if round {pen.badge(face,facts)} else {pen.strip(face,facts)}
        }.compositingGroup().accessibilityElement(children:.ignore).accessibilityLabel(words)
    }
}
