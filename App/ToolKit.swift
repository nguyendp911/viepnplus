import SwiftUI

// Shared pieces for the everyday tools, so that every page reads like the hand-drawn home screens.

/// Card at the top of a tool: what the page is for, with its own artwork and an optional live summary.
struct ToolHero<Extra:View>:View {
    let art:String
    let title:String
    let note:String
    let extra:Extra
    init(_ art:String,_ title:String,_ note:String,@ViewBuilder extra:()->Extra) {
        self.art=art;self.title=title;self.note=note;self.extra=extra()
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:6) {
                    Text(title).font(titleFace(24)).fixedSize(horizontal:false,vertical:true)
                    // The lunar date stays in one piece.
                    Text(note.replacingOccurrences(of:"Âm ",with:"Âm\u{00A0}")).font(.subheadline).foregroundStyle(wheat).fixedSize(horizontal:false,vertical:true)
                }
                Spacer(minLength:0)
                PrintMark(art,96)
            }
            extra
        }
        .padding(18).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(.white)
        .slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:jade,depth:6)
    }
}
extension ToolHero where Extra==EmptyView {
    init(_ art:String,_ title:String,_ note:String) {self.init(art,title,note){EmptyView()}}
}
extension View {
    /// Lets a card fill a list row without the default white cell behind it.
    func bareRow(_ top:CGFloat=0)->some View {
        environment(\.softShade,false).listRowInsets(EdgeInsets(top:top,leading:2.5,bottom:0,trailing:2.5)).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
    /// A button or a notice between the raised rows. It is a slab or a dent itself, so nothing lies under it.
    func cardRow()->some View {
        environment(\.softShade,false).listRowInsets(EdgeInsets(top:4,leading:2.5,bottom:4,trailing:2.5)).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}

extension View {
    /// The margins every page shares.
    func pageEdge()->some View {padding(.horizontal,17).padding(.top,8).padding(.bottom,28)}
    /// A white button that floats over a picture. Older phones keep the dark disc with a thin ring.
    @ViewBuilder func floating<S:Shape>(_ flat:Color,in shape:S)->some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0,*) {glassEffect(.regular.tint(.black.opacity(0.22)).interactive(),in:shape)}
        else {background(flat,in:shape).overlay(shape.stroke(.white.opacity(0.38)))}
        #else
        background(flat,in:shape).overlay(shape.stroke(.white.opacity(0.38)))
        #endif
    }
}
/// White and wheat buttons stand on pictures and dark pages, where porcelain would swallow their letters.
private func onPicture(_ tone:Color?)->Bool {tone == .white || tone==wheat}

/// The one main action of a page.
struct SolidAction:ButtonStyle {
    @Environment(\.isEnabled) private var on
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.headline).multilineTextAlignment(.center)
            .foregroundStyle(on ? Color.white:Porcelain.quiet)
            .padding(.horizontal,16).frame(maxWidth:.infinity,minHeight:50)
            .modifier(ActionFace(shape:RoundedRectangle(cornerRadius:18,style:.continuous),tone:jade,depth:5,on:on))
            .environment(\.sunk,configuration.isPressed).contentShape(Rectangle())
    }
}
/// Raised while it can be pressed, a dent in the page while it cannot.
private struct ActionFace<S:InsettableShape>:ViewModifier {
    let shape:S
    let tone:Color?
    let depth:CGFloat
    let on:Bool
    @ViewBuilder func body(content:Content)->some View {
        if on {content.slab(in:shape,tone:tone,depth:depth)}
        else {content.background(shape.fill(Porcelain.well.shadow(.inner(color:Porcelain.dent,radius:2,y:1.5)))).padding(.bottom,depth)}
    }
}
/// Secondary actions, side by side or on their own.
struct SoftAction:ButtonStyle {
    var tone:Color?
    var wide=false
    @Environment(\.isEnabled) private var on
    func makeBody(configuration:Configuration)->some View {
        let color=on ? Porcelain.ink(tone ?? jadeText):Porcelain.quiet
        let label=configuration.label.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(color).padding(.horizontal,14).frame(maxWidth:wide ? .infinity:nil,minHeight:38)
        return Group {
            if onPicture(tone) {label.background(color.opacity(configuration.isPressed ? 0.28:0.15),in:Capsule()).overlay(Capsule().strokeBorder(color.opacity(0.35),lineWidth:1))}
            else {label.modifier(ActionFace(shape:Capsule(),tone:nil,depth:3,on:on))}
        }.environment(\.sunk,configuration.isPressed).contentShape(Capsule())
    }
}
/// Round icon button, at least 44 points wide to touch. A solid one is the page's own colour with a white sign.
struct RoundAction:ButtonStyle {
    var tone:Color?
    var solid=false
    @Environment(\.isEnabled) private var on
    func makeBody(configuration:Configuration)->some View {
        let color=on ? Porcelain.ink(tone ?? jadeText):Porcelain.quiet
        let label=configuration.label.labelStyle(.iconOnly).font(.body.weight(.semibold))
            .foregroundStyle(solid && on ? Color.white:color).frame(width:38,height:38)
        return Group {
            if onPicture(tone) {label.background(color.opacity(configuration.isPressed ? 0.28:0.15),in:Circle()).overlay(Circle().strokeBorder(color.opacity(0.35),lineWidth:1))}
            else {label.modifier(ActionFace(shape:Circle(),tone:solid ? tone ?? jade:nil,depth:3,on:on))}
        }.environment(\.sunk,configuration.isPressed).frame(width:44,height:44).contentShape(Rectangle())
    }
}

/// A small tear-off calendar leaf.
struct DateBadge:View {
    let day:Day
    var body:some View {
        VStack(spacing:0) {
            Text("Th \(day.m)").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                .frame(maxWidth:.infinity).padding(.vertical,3).background(vermilion)
            Text(String(day.d)).font(.system(size:21,weight:.semibold,design:.serif)).monospacedDigit()
                .foregroundStyle(day.week==6 ? vermilion:Color(red:0.12,green:0.16,blue:0.15))
                .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .frame(width:46,height:50).background(Color(red:1,green:0.985,blue:0.94))
        .clipShape(RoundedRectangle(cornerRadius:11,style:.continuous))
        .slab(in:RoundedRectangle(cornerRadius:11,style:.continuous),depth:3)
        .accessibilityElement(children:.ignore).accessibilityLabel(weekdays[day.week]+", "+day.label)
    }
}
/// One dated line: leaf, title, details.
struct DateLine:View {
    let day:Day
    let title:String
    var detail=""
    var body:some View {
        HStack(spacing:12) {
            DateBadge(day:day)
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.headline).foregroundStyle(.primary)
                if !detail.isEmpty {Text(detail).font(.subheadline).foregroundStyle(Porcelain.quiet)}
            }.multilineTextAlignment(.leading)
            Spacer(minLength:0)
        }.contentShape(Rectangle())
    }
}
/// Number with a caption, used in rows of two or three.
struct FigureTile:View {
    let value:String
    let caption:String
    let icon:String
    var tone:Color?
    var body:some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:5) {
                Image(systemName:icon).accessibilityHidden(true)
                Text(caption).lineLimit(1).minimumScaleFactor(0.75)
            }.font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.82))
            Text(value).font(titleFace(value.count>9 ? 16:20)).monospacedDigit().foregroundStyle(tone ?? .white).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .background(RoundedRectangle(cornerRadius:15,style:.continuous).fill(Color.black.opacity(0.2).shadow(.inner(color:.black.opacity(0.4),radius:2.5,y:2))))
        .accessibilityElement(children:.combine)
    }
}
/// Short facts on one card, a thin line between them.
struct Facts:View {
    let rows:[(String,String)]
    init(_ rows:[(String,String)]) {self.rows=rows}
    var body:some View {
        VStack(spacing:10) {
            ForEach(rows.indices,id:\.self){i in
                if i>0 {Divider()}
                HStack(alignment:.firstTextBaseline) {
                    Text(rows[i].0).foregroundStyle(Porcelain.quiet)
                    Spacer(minLength:12)
                    Text(rows[i].1).fontWeight(.semibold).multilineTextAlignment(.trailing)
                }.font(.subheadline).accessibilityElement(children:.combine)
            }
        }.padding(.vertical,4)
    }
}
/// What to do when there is nothing to show yet.
struct EmptyHint:View {
    let art:String
    let title:String
    let note:String
    var body:some View {
        VStack(spacing:8) {
            PrintMark(art,84)
            Text(title).font(titleFace(19))
            Text(note).font(.subheadline).foregroundStyle(Porcelain.quiet)
        }
        .multilineTextAlignment(.center).padding(.vertical,16).padding(.horizontal,10).frame(maxWidth:.infinity)
        .accessibilityElement(children:.combine)
    }
}
/// Result or problem of the last action.
struct Notice:View {
    let text:String
    var warning=false
    init(_ text:String,warning:Bool=false){self.text=text;self.warning=warning}
    var body:some View {
        Label {Text(text).font(.subheadline).foregroundStyle(.primary)} icon:{
            Image(systemName:warning ? "exclamationmark.triangle.fill":"info.circle.fill").foregroundStyle(warning ? Color.orange:jadeText)
        }
        .padding(12).frame(maxWidth:.infinity,alignment:.leading)
        .well(15)
    }
}
/// Small word on a tinted capsule.
struct Chip:View {
    let text:String
    var tone:Color?
    init(_ text:String,tone:Color? = nil){self.text=text;self.tone=tone}
    var body:some View {
        // Flat on purpose: only what can be pressed stands out of the page.
        let color=tone == .gray ? Porcelain.quiet:Porcelain.ink(tone ?? jadeText)
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color).lineLimit(1)
            .padding(.horizontal,10).padding(.vertical,5).background(color.opacity(0.12),in:Capsule())
    }
}
/// Places chips on as many lines as they need.
struct FlowRow:Layout {
    var gap:CGFloat=6
    private func place(_ width:CGFloat,_ views:Subviews)->(CGSize,[CGPoint]) {
        var x:CGFloat=0,y:CGFloat=0,line:CGFloat=0,widest:CGFloat=0
        var points=[CGPoint]()
        for v in views {
            let size=v.sizeThatFits(ProposedViewSize(width:width,height:nil))
            if x>0 && x+size.width>width+0.5 {x=0;y+=line+gap;line=0}
            points.append(CGPoint(x:x,y:y))
            x+=size.width+gap
            line=max(line,size.height)
            widest=max(widest,x-gap)
        }
        return (CGSize(width:min(widest,width),height:y+line),points)
    }
    func sizeThatFits(proposal:ProposedViewSize,subviews:Subviews,cache:inout ())->CGSize {
        place(proposal.width ?? 320,subviews).0
    }
    func placeSubviews(in bounds:CGRect,proposal:ProposedViewSize,subviews:Subviews,cache:inout ()) {
        for (v,p) in zip(subviews,place(bounds.width,subviews).1) {
            v.place(at:CGPoint(x:bounds.minX+p.x,y:bounds.minY+p.y),proposal:ProposedViewSize(width:bounds.width,height:nil))
        }
    }
}
/// Numbered heading for pages that are filled in step by step.
struct StepTitle:View {
    let number:Int
    let text:String
    init(_ number:Int,_ text:String){self.number=number;self.text=text}
    var body:some View {
        HStack(spacing:9) {
            Text(String(number)).font(.footnote.bold()).foregroundStyle(.white).frame(width:25,height:25).slab(in:Circle(),tone:vermilion,depth:2.5,soft:false)
            Text(text).font(titleFace(18)).foregroundStyle(Color.primary)
        }.textCase(nil).accessibilityElement(children:.combine).accessibilityAddTraits(.isHeader).listRowInsets(EdgeInsets(top:6,leading:6,bottom:7,trailing:6))
    }
}
/// Serif section heading, replacing the small grey capitals.
struct PartTitle:View {
    let text:String
    init(_ text:String){self.text=text}
    var body:some View {Text(text).font(titleFace(20)).foregroundStyle(Color.primary).textCase(nil).accessibilityAddTraits(.isHeader)
        .listRowInsets(EdgeInsets(top:6,leading:6,bottom:7,trailing:6))}
}
/// Large round microphone, breathing while it listens.
struct MicButton:View {
    let active:Bool
    let label:String
    let action:()->Void
    @AppStorage("motion") private var motion=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.isEnabled) private var on
    var body:some View {
        Button(action:action) {
            ZStack {
                if active {
                    TimelineView(.animation(minimumInterval:1.0/24.0,paused:!motion || reduce)){tick in
                        let u=(tick.date.timeIntervalSinceReferenceDate/1.6).truncatingRemainder(dividingBy:1)
                        // Without the stack the two rings would stand one below the other.
                        ZStack {
                            ForEach(0..<2,id:\.self){i in
                                let v=(u+Double(i)*0.5).truncatingRemainder(dividingBy:1)
                                Circle().fill(vermilion.opacity(0.30*(1-v))).frame(width:88+58*v,height:88+58*v)
                            }
                        }
                    }
                }
                Color.clear.frame(width:88,height:88).slab(in:Circle(),tone:active ? vermilion:jade,depth:6).offset(y:3)
                Image(systemName:active ? "stop.fill":"mic.fill").font(.system(size:33,weight:.semibold)).foregroundStyle(.white)
            }.frame(width:148,height:148).contentShape(Circle()).opacity(on ? 1:0.5)
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}
