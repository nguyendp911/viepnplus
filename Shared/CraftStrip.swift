import SwiftUI

/// Solid shapes in one colour for the row under the clock. Drawn on 160 x 68 or 62 x 62 points.
extension CraftPen {
    func strip(_ k:CraftStrip,_ f:CraftFacts) {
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
        }
    }
    func badge(_ k:CraftStrip,_ f:CraftFacts) {
        switch k {
        case .week,.bloc:pad(CGRect(x:5,y:1,width:52,height:60),f)
        case .cubes:form(.cubes,f,CGRect(x:1,y:3,width:60,height:57))
        case .ring:ring(CGRect(x:0,y:0,width:62,height:62),f)
        case .flip:card(CGRect(x:7,y:3,width:48,height:57),f.d,"T\(f.m)",true)
        case .count:
            let n=CGFloat(f.tiles.count),w:CGFloat=f.left==0 ? 58:min(26,(60-(n-1)*2)/n),all:CGFloat=n*w+(n-1)*2
            _=tiles(f,CGRect(x:31-all/2,y:4,width:all,height:36),w,2)
            text("tới "+f.event,31,53,11.5,.bold,s.ink,fit:58)
        }
    }
    private func side(_ x:CGFloat,_ a:String,_ b:String,_ c:String) {
        text(a,x,14,12,.bold,s.ink.fade(0.84),0,fit:160-x)
        text(b,x,33,17,.heavy,s.ink,0,fit:160-x)
        text(c,x,53,12,.semibold,s.ink.fade(0.84),0,fit:160-x)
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
