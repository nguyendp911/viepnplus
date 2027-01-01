import SwiftUI

// The raised look of the whole app: ivory porcelain slabs with a thick lower edge, jade and red ones for actions,
// and wells pressed into the page for anything that is filled in. Everything is drawn once and stays still.

private func tint(_ hex:UInt32,_ alpha:CGFloat=1)->UIColor {
    UIColor(red:CGFloat(hex>>16 & 255)/255,green:CGFloat(hex>>8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:alpha)
}
private func duo(_ day:UIColor,_ night:UIColor)->Color {
    Color(uiColor:UIColor{$0.userInterfaceStyle == .dark ? night:day})
}
enum Porcelain {
    static let sky=duo(tint(0xF3ECDD),tint(0x14201D))
    static let ground=duo(tint(0xE9E0CC),tint(0x0C1513))
    static let faceTop=duo(tint(0xFFFEFA),tint(0x2B3B37))
    static let faceLow=duo(tint(0xF8F1E2),tint(0x1F2D2A))
    static let edge=duo(tint(0xD3C4A3),tint(0x0A1210))
    static let rim=duo(tint(0xFFFFFF),tint(0x4B625C))
    static let drop=duo(tint(0x7A622D,0.30),tint(0x000000,0.55))
    static let well=duo(tint(0xE6DCC5),tint(0x101A18))
    static let dent=duo(tint(0x7A622D,0.42),tint(0x000000,0.75))
    /// Second words. The grey of the system is too faint on ivory, above all for older eyes.
    static let quiet=duo(tint(0x6E695C),tint(0xABB9B3))
    static let red=duo(tint(0xC8402A),tint(0xFF8A6E))
    static let sea=duo(tint(0x0A7061),tint(0x7FD6B4))
    static let rain=duo(tint(0x2A6FA8),tint(0x8CC4EE))
    /// Switches and cursors: jade that reads on ivory and on the dark page.
    static let amber=duo(tint(0x8F5A06),tint(0xF2B45C))
    static let live=duo(tint(0x1B7A62),tint(0x46B394))
    /// The red of the slabs is too deep for words on a dark page.
    static func ink(_ tone:Color)->Color {tone==vermilion || tone == .red ? red:tone}
}
/// Raised jade. It follows the theme of the app, like the darker `pine` behind it.
var jade:Color {
    switch UserDefaults.standard.integer(forKey:"world.theme") {
    case 1:return Color(uiColor:tint(0x13716A))
    case 2:return Color(uiColor:tint(0x8A4E1C))
    case 3:return Color(uiColor:tint(0x5D4494))
    default:return Color(uiColor:tint(0x17705C))
    }
}

// MARK: Slabs

private struct ShadeKey:EnvironmentKey {static let defaultValue=true}
private struct SunkKey:EnvironmentKey {static let defaultValue=false}
extension EnvironmentValues {
    /// True under a finger: every slab inside the button sinks onto its edge.
    var sunk:Bool {get {self[SunkKey.self]} set {self[SunkKey.self]=newValue}}
    /// False in a list, whose cells would cut a soft shadow off in a straight line.
    var softShade:Bool {get {self[ShadeKey.self]} set {self[ShadeKey.self]=newValue}}
}
struct Slab<S:InsettableShape>:ViewModifier {
    let shape:S
    let tone:Color?
    let depth:CGFloat
    let soft:Bool
    @Environment(\.sunk) private var sunk
    @Environment(\.softShade) private var shaded
    @ViewBuilder private var face:some View {
        if let tone {
            shape.fill(tone)
                .overlay(shape.fill(LinearGradient(colors:[.white.opacity(0.16),.clear,.black.opacity(0.24)],startPoint:.top,endPoint:.bottom)))
                .overlay(shape.strokeBorder(LinearGradient(colors:[.white.opacity(0.5),.white.opacity(0.04)],startPoint:.top,endPoint:.center),lineWidth:1.2))
        } else {
            shape.fill(LinearGradient(colors:[Porcelain.faceTop,Porcelain.faceLow],startPoint:.top,endPoint:.bottom))
                .overlay(shape.strokeBorder(LinearGradient(colors:[Porcelain.rim,Porcelain.rim.opacity(0.15)],startPoint:.top,endPoint:.bottom),lineWidth:1.2))
        }
    }
    private var base:some View {
        shape.fill(tone ?? Porcelain.edge)
            .shadow(color:soft && shaded ? Porcelain.drop:.clear,radius:soft && shaded ? 7:0,y:soft && shaded ? 6:0)
            .overlay(shape.fill(Color.black.opacity(tone==nil ? 0:0.45)))
    }
    func body(content:Content)->some View {
        content.background {face}
            .offset(y:sunk ? max(0,depth-1.5):0)
            .background {base.offset(y:depth)}
            .padding(.bottom,depth)
            .animation(.easeOut(duration:0.09),value:sunk)
    }
}
extension View {
    /// Puts the view on a raised slab. Without a tone it is porcelain. Small slabs in a grid go without the soft shadow.
    func slab<S:InsettableShape>(in shape:S,tone:Color?=nil,depth:CGFloat=5,soft:Bool=true)->some View {
        modifier(Slab(shape:shape,tone:tone,depth:depth,soft:soft))
    }
    /// Presses the view into the page.
    func well(_ radius:CGFloat=16)->some View {
        background(RoundedRectangle(cornerRadius:radius,style:.continuous).fill(Porcelain.well.shadow(.inner(color:Porcelain.dent,radius:2.5,y:2))))
    }
    func tile(_ inset:CGFloat=14)->some View {
        padding(inset).slab(in:RoundedRectangle(cornerRadius:22,style:.continuous))
    }
    func paper()->some View {modifier(Paper())}
}
/// The ground of a page. Its title bar keeps the colours of the page, whatever dark picture slides under it.
private struct Paper:ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content:Content)->some View {
        content.textFieldStyle(WellField()).tint(Porcelain.live).scrollContentBackground(.hidden)
            .background(LinearGradient(colors:[Porcelain.sky,Porcelain.ground],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline).toolbarBackground(Porcelain.sky,for:.navigationBar).toolbarColorScheme(scheme,for:.navigationBar)
    }
}
/// Cards and picture keys: the slab inside sinks, the rest gives way a little.
struct PressDepth:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AppStorage("motion") private var motion=true
    func makeBody(configuration:Configuration)->some View {
        let down=configuration.isPressed
        return configuration.label.environment(\.sunk,down)
            .scaleEffect(down && motion && !reduced ? 0.98:1)
            .animation(.easeOut(duration:0.12),value:down)
    }
}

// MARK: Parts of a page

/// Title of a page that hides the system bar, with its round buttons.
struct PageHeader<Side:View>:View {
    let title:String
    let note:String
    let side:Side
    init(_ title:String,_ note:String,@ViewBuilder side:()->Side) {self.title=title;self.note=note;self.side=side()}
    var body:some View {
        HStack(spacing:6) {
            VStack(alignment:.leading,spacing:1) {
                Text(title).font(titleFace(30)).foregroundStyle(jadeText).accessibilityAddTraits(.isHeader)
                Text(note).font(.subheadline).foregroundStyle(Porcelain.quiet)
            }.lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength:4)
            side
        }.padding(.horizontal,17).padding(.top,5).padding(.bottom,2)
    }
}
/// Jade slab whose picture stands out over the upper edge.
struct HeroSlab<Content:View>:View {
    let art:String
    let content:Content
    init(_ art:String,@ViewBuilder content:()->Content) {self.art=art;self.content=content()}
    var body:some View {
        HStack(spacing:0) {
            content
            Spacer(minLength:0)
            Color.clear.frame(width:104,height:1)
        }
        .padding(18).frame(maxWidth:.infinity,minHeight:118,alignment:.leading).foregroundStyle(.white)
        .overlay(alignment:.bottomTrailing){PrintMark(art,132).padding(.trailing,4).offset(y:-6).allowsHitTesting(false)}
        .slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:jade,depth:6)
        .padding(.top,22)
    }
}
/// Raised key with a picture that stands out over its top.
struct ArtKey<Icon:View>:View {
    let title:String
    var size:CGFloat
    var chosen:Bool
    let icon:Icon
    init(_ title:String,size:CGFloat=62,chosen:Bool=false,@ViewBuilder icon:()->Icon) {
        self.title=title;self.size=size;self.chosen=chosen;self.icon=icon()
    }
    private var lift:CGFloat {size*0.36}
    var body:some View {
        VStack(spacing:5) {
            icon.frame(width:size,height:size).padding(.top,-lift)
            Text(title).font(size<50 ? .caption2.weight(.semibold):.footnote.weight(.semibold))
                .foregroundStyle(chosen ? Color.white:Color.primary).lineLimit(1).minimumScaleFactor(0.68)
        }
        .frame(maxWidth:.infinity).padding(.horizontal,size<50 ? 2:5).padding(.bottom,10)
        .slab(in:RoundedRectangle(cornerRadius:size<50 ? 15:19,style:.continuous),tone:chosen ? jade:nil,depth:size<50 ? 4:5)
        .padding(.top,lift).contentShape(Rectangle())
    }
}
extension ArtKey where Icon==PrintMark {
    init(_ title:String,art:String,size:CGFloat=62,chosen:Bool=false) {
        self.init(title,size:size,chosen:chosen){PrintMark(art,size)}
    }
}
/// Heading, one card with its rows, a note below.
struct SlabSection<Content:View>:View {
    let title:String
    var note:String
    let content:Content
    init(_ title:String,note:String="",@ViewBuilder content:()->Content) {self.title=title;self.note=note;self.content=content()}
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            Text(title).font(titleFace(21)).padding(.leading,4).accessibilityAddTraits(.isHeader)
            VStack(alignment:.leading,spacing:13){content}.frame(maxWidth:.infinity,alignment:.leading).tile(15)
            if !note.isEmpty {Text(note).font(.footnote).foregroundStyle(Porcelain.quiet).padding(.horizontal,6)}
        }
    }
}
/// Builds a page only when it is opened, so a shelf of doors costs nothing.
struct Later<Page:View>:View {
    let page:@MainActor ()->Page
    init(_ page:@escaping @MainActor ()->Page) {self.page=page}
    var body:some View {page()}
}
/// A row that opens a page, for use outside a list.
struct DoorRow<Page:View>:View {
    let art:String
    let title:String
    let note:String
    let page:@MainActor ()->Page
    init(_ art:String,_ title:String,_ note:String,@ViewBuilder page:@escaping @MainActor ()->Page) {
        self.art=art;self.title=title;self.note=note;self.page=page
    }
    var body:some View {
        NavigationLink(destination:Later(page).toolbar(.visible,for:.navigationBar)) {
            HStack(spacing:8) {
                ArtRow(art:art,title:title,subtitle:note)
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
            }.contentShape(Rectangle())
        }.buttonStyle(PressDepth())
    }
}
/// Choice of a few words: a well with one raised key.
struct SlabPicker<Value:Hashable>:View {
    let title:String
    @Binding var choice:Value
    let options:[(Value,String)]
    init(_ title:String,_ choice:Binding<Value>,_ options:[(Value,String)]) {self.title=title;_choice=choice;self.options=options}
    var body:some View {
        let now=choice
        return HStack(spacing:0) {
            ForEach(options.indices,id:\.self){i in
                let on=options[i].0==now
                Button {if !on {choice=options[i].0;Feel.tick()}} label:{
                    Text(options[i].1).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? Color.white:Porcelain.quiet).padding(.horizontal,4)
                        .frame(maxWidth:.infinity,minHeight:33)
                        .modifier(ChosenKey(on:on)).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
            }
        }.padding(4).well(16).accessibilityElement(children:.contain).accessibilityLabel(title)
    }
}
private struct ChosenKey:ViewModifier {
    let on:Bool
    @ViewBuilder func body(content:Content)->some View {
        if on {content.slab(in:RoundedRectangle(cornerRadius:12,style:.continuous),tone:jade,depth:3,soft:false)}
        else {content.padding(.bottom,3)}
    }
}
/// Search field pressed into the page.
struct SearchWell:View {
    let prompt:String
    @Binding var text:String
    var body:some View {
        HStack(spacing:9) {
            Image(systemName:"magnifyingglass").foregroundStyle(Porcelain.quiet).accessibilityHidden(true)
            TextField(prompt,text:$text).textFieldStyle(.plain).submitLabel(.search).autocorrectionDisabled()
            if !text.isEmpty {
                Button {text=""} label:{Image(systemName:"xmark.circle.fill").foregroundStyle(Porcelain.quiet).frame(width:32,height:32).contentShape(Rectangle())}
                    .buttonStyle(.plain).accessibilityLabel("Xóa từ tìm")
            }
        }.padding(.horizontal,14).frame(minHeight:46).well(16)
    }
}
extension View {
    /// The search field of a page, under its title and always at hand.
    func searchBar(_ prompt:String,_ text:Binding<String>)->some View {
        safeAreaInset(edge:.top,spacing:0) {
            SearchWell(prompt:prompt,text:text).padding(.horizontal,18).padding(.top,4).padding(.bottom,9)
                .background {Porcelain.sky.ignoresSafeArea(edges:.top)}
                .overlay(alignment:.bottom) {SoftEdge().offset(y:SoftEdge.height)}
        }
    }
    /// A page that scrolls under its own header fades out there instead of being cut.
    func underHeader()->some View {contentMargins(.top,SoftEdge.height,for:.scrollContent).overlay(alignment:.top) {SoftEdge()}}
    /// The title of a page. Fixed bar colours put the plain letters of the system back, so it is drawn here.
    func pageTitle(_ text:String)->some View {
        navigationTitle(text).toolbar {ToolbarItem(placement:.principal) {
            Text(text).font(titleFace(18)).foregroundStyle(jadeText).lineLimit(1).minimumScaleFactor(0.8).accessibilityAddTraits(.isHeader)
        }}
    }
}
private struct SoftEdge:View {
    static let height:CGFloat=12
    var body:some View {
        LinearGradient(colors:[Porcelain.sky,Porcelain.sky.opacity(0)],startPoint:.top,endPoint:.bottom)
            .frame(height:Self.height).allowsHitTesting(false).accessibilityHidden(true)
    }
}
/// How far along, in a groove. Only for jade slabs.
struct Groove:View {
    let part:Double
    var body:some View {
        GeometryReader {g in
            ZStack(alignment:.leading) {
                Capsule().fill(Color.black.opacity(0.28).shadow(.inner(color:.black.opacity(0.5),radius:2,y:2)))
                if part>0 {
                    Capsule().fill(LinearGradient(colors:[Color(red:1,green:0.94,blue:0.75),Color(red:0.90,green:0.68,blue:0.27)],startPoint:.top,endPoint:.bottom))
                        .frame(width:max(9,(g.size.width-6)*CGFloat(min(1,part))),height:9).padding(.leading,3)
                }
            }
        }.frame(height:15).accessibilityHidden(true)
    }
}

// MARK: Lists and forms

/// Every row of a list lies on its own raised slab. The slab stays inside the cell, which the system cuts at round corners.
struct RowSlab:View {
    var tone:Color?
    var body:some View {
        Color.clear.slab(in:RoundedRectangle(cornerRadius:19,style:.continuous),tone:tone,depth:4.5,soft:false)
            .padding(.horizontal,2.5).padding(.vertical,3)
    }
}
private struct SlabRows:ViewModifier {
    func body(content:Content)->some View {
        content.listSectionSpacing(14).contentMargins(.top,8,for:.scrollContent)
            .environment(\.defaultMinListRowHeight,56).environment(\.defaultMinListHeaderHeight,10).paper()
    }
}
private extension View {
    /// Rows that lay themselves out, such as a hero, keep their own look: the one set closest to the row counts.
    func raisedRows()->some View {
        listRowBackground(RowSlab()).listRowSeparator(.hidden).listRowInsets(EdgeInsets(top:12,leading:17,bottom:17,trailing:17))
    }
}
/// `Form` and `List` in porcelain. Swiping, moving and lazy rows work as before.
struct SlabForm<Content:View>:View {
    let content:Content
    init(@ViewBuilder content:()->Content) {self.content=content()}
    var body:some View {Form {Group {content}.raisedRows()}.modifier(SlabRows())}
}
struct SlabList<Content:View>:View {
    let content:Content
    init(@ViewBuilder content:()->Content) {self.content=content()}
    var body:some View {List {Group {content}.raisedRows()}.modifier(SlabRows())}
}
/// Text is typed into a dent.
struct WellField:TextFieldStyle {
    func _body(configuration:TextField<Self._Label>)->some View {
        // Styles stack: without the plain one a page and its form would each press their own dent.
        configuration.textFieldStyle(.plain).padding(.horizontal,13).padding(.vertical,11).well(14)
    }
}
extension View {
    /// One of several choices: jade when it is chosen, porcelain when it is not.
    func keyFace(_ on:Bool,radius:CGFloat=15,tone:Color?=nil)->some View {
        slab(in:RoundedRectangle(cornerRadius:radius,style:.continuous),tone:on ? tone ?? jade:nil,depth:3.5,soft:false)
    }
    /// Jade card for a page that stands on its own, with white words.
    func jadeCard(_ radius:CGFloat=22)->some View {
        slab(in:RoundedRectangle(cornerRadius:radius,style:.continuous),tone:jade,depth:5)
    }
}

// MARK: Bar of the five tabs

/// Pages that need the whole screen take the bar away while they are in front.
@MainActor final class DockState:ObservableObject {
    static let shared=DockState()
    @Published private var pages=Set<UUID>()
    @Published var typing=false
    /// The open tab, for the keys of the bar. Only Book writes it.
    @Published var lit=0
    var hidden:Bool {typing || !pages.isEmpty}
    func hold(_ id:UUID,_ on:Bool) {if on {pages.insert(id)} else {pages.remove(id)}}
}
private struct HoldsDock:ViewModifier {
    @State private var id=UUID()
    func body(content:Content)->some View {
        content.onAppear{DockState.shared.hold(id,true)}.onDisappear{DockState.shared.hold(id,false)}
    }
}
extension View {
    func withoutDock()->some View {modifier(HoldsDock())}
}
struct TabDock:View {
    /// A tap reports its own number, and the page decides from the live value
    /// whether to change tab or to go back to the first page.
    let tap:(Int)->Void
    /// The home indicator leaves room below; the bar takes half of it.
    private var low:CGFloat {
        let window=UIApplication.shared.connectedScenes.compactMap{($0 as? UIWindowScene)?.windows.first}.first
        return (window?.safeAreaInsets.bottom ?? 0)>0 ? -14:6
    }
    var body:some View {
        HStack(spacing:0) {
            ForEach(0..<5){DockKey(place:$0,tap:tap)}
        }
        .padding(.horizontal,7).slab(in:RoundedRectangle(cornerRadius:27,style:.continuous),depth:5)
        .padding(.horizontal,13).padding(.top,6).padding(.bottom,low)
        .background(alignment:.top) {
            // Cards slide out of sight softly instead of being cut at the bar.
            LinearGradient(colors:[Porcelain.ground.opacity(0),Porcelain.ground],startPoint:.top,endPoint:.bottom).frame(height:16).offset(y:-16).allowsHitTesting(false)
        }
    }
}

/// One of the five keys. Handed down by the bar, the open tab reached the page but not the keys:
/// the first one stayed lit. So each key watches it.
private struct DockKey:View {
    let place:Int
    let tap:(Int)->Void
    @ObservedObject private var state=DockState.shared
    private static let names=["Hôm nay","Lịch","Kế hoạch","Khám phá","Cá nhân"]
    private static let art=["SolarDay","Booking","Bell","Compass","Palette"]
    init(place:Int,tap:@escaping (Int)->Void) {self.place=place;self.tap=tap}
    var body:some View {
        let on=state.lit==place,name=Self.names[place]
        Button {tap(place)} label:{
            VStack(spacing:2) {
                PrintMark(Self.art[place],on ? 46:31).padding(.top,on ? -17:0)
                Text(name).font(.system(size:11,weight:.semibold)).foregroundStyle(on ? Porcelain.red:Porcelain.quiet).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth:.infinity).frame(height:58,alignment:.bottom).padding(.bottom,7).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(name)
            .accessibilityAddTraits(on ? .isSelected:[]).accessibilityIdentifier("tab.\(place)")
    }
}

/// Titles and choices drawn by the system follow the same colours and letters.
enum SystemLook {
    @MainActor static func install() {
        func face(_ size:CGFloat)->UIFont {
            let plain=UIFont.systemFont(ofSize:size,weight:.semibold)
            return plain.fontDescriptor.withDesign(.serif).map{UIFont(descriptor:$0,size:size)} ?? plain
        }
        let title=UINavigationBar.appearance()
        title.largeTitleTextAttributes=[.font:face(32),.foregroundColor:UIColor(jadeText)]
        title.titleTextAttributes=[.font:face(18),.foregroundColor:UIColor(jadeText)]
        // Once the page moves, its title stands on solid porcelain instead of on whatever slides under it.
        let bar=UINavigationBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor=UIColor(Porcelain.sky)
        bar.shadowColor=UIColor(Porcelain.edge).withAlphaComponent(0.55)
        bar.titleTextAttributes=title.titleTextAttributes ?? [:]
        bar.largeTitleTextAttributes=title.largeTitleTextAttributes ?? [:]
        let rest=UINavigationBarAppearance()
        rest.configureWithTransparentBackground()
        rest.titleTextAttributes=bar.titleTextAttributes
        rest.largeTitleTextAttributes=bar.largeTitleTextAttributes
        title.standardAppearance=bar
        title.compactAppearance=bar
        title.scrollEdgeAppearance=rest
        let choice=UISegmentedControl.appearance()
        choice.backgroundColor=UIColor(Porcelain.well)
        choice.selectedSegmentTintColor=UIColor(jade)
        choice.setTitleTextAttributes([.foregroundColor:UIColor.white],for:.selected)
        // The bar of the five tabs is TabDock.
        UITabBar.appearance().isHidden=true
    }
}
