import SwiftUI
import AppIntents

/// One live widget without its ground. Only a real widget gets the buttons.
struct LifeView:View {
    let form:LifeForm
    let style:CraftStyle
    let facts:LifeFacts
    let size:CraftSize
    var mono=false
    var bare=false
    var active=false
    private var skin:CraftSkin {mono ? .mono:bare ? style.skin.bare:style.skin}
    private func print(_ p:LifePicture,_ k:CGFloat,_ o:CGPoint)->some View {
        PrintMark(p.name,p.frame.width*k).offset(x:o.x+p.frame.minX*k,y:o.y+p.frame.minY*k)
    }
    @ViewBuilder private func button(_ t:LifeTouch,_ k:CGFloat)->some View {
        let pad=Color.white.opacity(0.001).frame(width:t.frame.width*k,height:t.frame.height*k).contentShape(Rectangle())
        switch t.act {
        case .drink:Button(intent:DrinkWater()) {pad}
        case .habit:Button(intent:TickHabit(facts.habit)) {pad}
        case .plan(let key):Button(intent:TickPlan(key)) {pad}
        }
    }
    var body:some View {
        GeometryReader {g in
            let box=size.box,k=min(g.size.width/box.width,g.size.height/box.height)
            let o=CGPoint(x:(g.size.width-box.width*k)/2,y:(g.size.height-box.height*k)/2)
            let art=CraftPen.pictures(form,facts,size)
            let keys=active ? CraftPen.touches(form,facts,size):[]
            ZStack(alignment:.topLeading) {
                ZStack(alignment:.topLeading) {
                    ForEach(art.indices,id:\.self) {i in if art[i].behind {print(art[i],k,o)}}
                    Canvas {c,_ in
                        var q=c
                        q.translateBy(x:o.x,y:o.y)
                        q.scaleBy(x:k,y:k)
                        CraftPen(c:q,s:skin,mono:mono).life(form,facts,size)
                    }.compositingGroup()
                    ForEach(art.indices,id:\.self) {i in if !art[i].behind {print(art[i],k,o)}}
                }.accessibilityElement(children:.ignore).accessibilityLabel(facts.spoken(form))
                ForEach(keys.indices,id:\.self) {i in
                    button(keys[i],k).buttonStyle(.plain).accessibilityLabel(keys[i].words)
                        .offset(x:o.x+keys[i].frame.minX*k,y:o.y+keys[i].frame.minY*k)
                }
            }
        }
    }
}
/// A whole live widget with its ground, for galleries.
struct LifeTile:View {
    let form:LifeForm
    let style:CraftStyle
    let facts:LifeFacts
    var size=CraftSize.small
    var corner:CGFloat=23
    var body:some View {
        ZStack {
            CraftGround(style:style,across:size.box.width)
            LifeView(form:form,style:style,facts:facts,size:size)
        }.aspectRatio(size.box.width/size.box.height,contentMode:.fit).clipShape(RoundedRectangle(cornerRadius:corner,style:.continuous))
    }
}
