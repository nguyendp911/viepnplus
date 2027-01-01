import SwiftUI

extension LockPreset {
    /// Free of the words and stickers of the user's own design.
    var spec:PosterSpec {
        let tall=LockDesign.tall(mode)
        return PosterSpec(art:art,mode:mode,height:tall ? 0.42:mode==12 ? 0.36:0.32,bottom:tall ? 0.13:0.15,lettering:Lettering(),sticker:0)
    }
    var note:String {Self.form(mode)?.title ?? (mode==0 ? "Không in lịch":LockDesign.titles[mode])}
}

/// Pictures of the library. Each is drawn once and kept small, because a wall of living drawings would scroll badly.
@MainActor final class LockShots {
    static let shared=LockShots()
    private let store=NSCache<NSString,UIImage>()
    private init() {store.countLimit=60}
    func kept(_ p:LockPreset,_ day:Day)->UIImage? {store.object(forKey:"\(p.id).\(day.id)" as NSString)}
    func image(_ p:LockPreset,_ day:Day) async->UIImage? {
        if let hit=kept(p,day) {return hit}
        // One picture per turn of the run loop: scrolling goes first.
        try? await Task.sleep(for:.milliseconds(12))
        guard !Task.isCancelled else{return nil}
        let page=Poster(x:day,spec:p.spec,size:CGSize(width:430,height:932)).environment(\.locale,Locale(identifier:"vi_VN"))
        let pen=ImageRenderer(content:page)
        pen.scale=1.2
        pen.isOpaque=true
        guard let made=pen.uiImage else{return nil}
        store.setObject(made,forKey:"\(p.id).\(day.id)" as NSString)
        return made
    }
}
/// One wallpaper in the shape of a phone, with the clock where iOS puts it.
struct WallShot:View {
    let preset:LockPreset
    let day:Day
    let width:CGFloat
    @State private var image:UIImage?
    var body:some View {
        let shape=RoundedRectangle(cornerRadius:width*0.14,style:.continuous),ink=preset.spec.clock(day)
        ZStack(alignment:.top) {
            if let image=image ?? LockShots.shared.kept(preset,day) {Image(uiImage:image).resizable()}
            else {LinearGradient(colors:(LockPreset.style(preset.art)?.skin.ground ?? CraftStyle.jade.skin.ground).map(\.color),startPoint:.top,endPoint:.bottom)}
            VStack(spacing:width*0.004) {
                Text(weekdays[day.week]+", \(day.d) tháng \(day.m)").font(.system(size:width*0.052,weight:.semibold))
                Text("09:41").font(.system(size:width*0.23,weight:.semibold,design:.rounded))
            }.foregroundStyle(ink).padding(.top,width*0.17)
        }.frame(width:width,height:width*932/430).clipShape(shape)
            .overlay {shape.strokeBorder(.black.opacity(0.82),lineWidth:max(1.5,width*0.016))}
            .task(id:"\(preset.id).\(day.id)") {image=await LockShots.shared.image(preset,day)}
            .accessibilityHidden(true)
    }
}
/// Three phones that stand out over a jade slab.
struct LibraryDoor:View {
    var body:some View {
        NavigationLink {LockLibrary()} label:{
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:6) {
                    Text("MỚI").font(.caption.bold()).tracking(1.2).foregroundStyle(wheat)
                    Text("Kho hình nền").font(titleFace(23)).fixedSize(horizontal:false,vertical:true)
                    Text("\(LockPreset.all.count) mẫu màn hình khóa, \(CraftStyle.allCases.count) phong cách 3D").font(.subheadline).foregroundStyle(.white.opacity(0.92))
                }
                Spacer(minLength:0)
                Color.clear.frame(width:150,height:1)
            }
            .padding(18).frame(maxWidth:.infinity,minHeight:138,alignment:.leading).foregroundStyle(.white)
            .overlay(alignment:.bottomTrailing) {
                ZStack {
                    WallShot(preset:LockPreset.all[1],day:.today,width:66).rotationEffect(.degrees(-11)).offset(x:-42,y:9)
                    WallShot(preset:LockPreset.all[6],day:.today,width:66).rotationEffect(.degrees(11)).offset(x:42,y:9)
                    WallShot(preset:LockPreset.all[0],day:.today,width:72)
                }.shadow(color:.black.opacity(0.3),radius:6,y:4).frame(width:158,height:156).padding(.trailing,8).offset(y:-9).allowsHitTesting(false)
            }
            .slab(in:RoundedRectangle(cornerRadius:24,style:.continuous),tone:jade,depth:6)
            .padding(.top,30)
        }.buttonStyle(PressDepth()).accessibilityIdentifier("premium.library")
    }
}

struct LockLibrary:View {
    @State var shelf=LockPreset.Shelf.all
    @Environment(\.dynamicTypeSize) private var type
    private var list:[LockPreset] {LockPreset.all.filter{$0.on(shelf)}}
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("Palette","\(LockPreset.all.count) mẫu có sẵn","Chọn một mẫu, đổi màu nếu thích rồi lưu thành ảnh tĩnh hoặc ảnh động.")
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:9) {
                        ForEach(LockPreset.Shelf.order) {s in
                            Button {shelf=s} label:{
                                Text(s.title).font(.subheadline.weight(.semibold)).padding(.horizontal,15).frame(height:40)
                                    .foregroundStyle(s==shelf ? Color.white:Color.primary).keyFace(s==shelf,radius:20)
                            }.buttonStyle(PressDepth()).accessibilityAddTraits(s==shelf ? .isSelected:[]).accessibilityIdentifier("wall.shelf.\(s.rawValue)")
                        }
                    }.padding(.vertical,6)
                }.contentMargins(.horizontal,17,for:.scrollContent).padding(.horizontal,-17)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:16),count:type.isAccessibilitySize ? 1:2),spacing:22) {
                    ForEach(list) {p in
                        NavigationLink {Later{WallDetail(preset:p)}} label:{
                            VStack(alignment:.leading,spacing:9) {
                                Color.clear.aspectRatio(430.0/932,contentMode:.fit).overlay {GeometryReader {g in WallShot(preset:p,day:.today,width:g.size.width)}}
                                    .shadow(color:Porcelain.drop,radius:9,y:7)
                                VStack(alignment:.leading,spacing:1) {
                                    Text(p.name).font(.subheadline.bold()).foregroundStyle(.primary)
                                    Text(p.note).font(.footnote).foregroundStyle(Porcelain.quiet)
                                }.lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal,4)
                            }.contentShape(Rectangle())
                        }.buttonStyle(PressDepth()).accessibilityElement(children:.combine).accessibilityIdentifier("wall.\(p.id)")
                    }
                }
            }.pageEdge()
        }.paper().pageTitle("Kho hình nền").navigationBarTitleDisplayMode(.inline)
    }
}

/// One wallpaper up close: recolour it, let it move, save it or take it to the studio.
struct WallDetail:View {
    let preset:LockPreset
    private enum Next:String,Identifiable,Hashable {
        case studio,daily
        var id:String {rawValue}
    }
    @EnvironmentObject private var book:Book
    @State private var choice = -1
    @State var live=false
    @State private var calendar=true
    @State private var motion=LockMotion.season
    @State private var saving=false
    @State private var share=0.0
    @State private var message=""
    @State private var next:Next?
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var day:Day {.today}
    /// The plain grounds can change places. Paintings stay what they are.
    private var solid:Bool {LockPreset.style(preset.art) != nil}
    private var spec:PosterSpec {
        var s=preset.spec
        if solid,let style=CraftStyle(rawValue:choice) {s.art=LockPreset.ground+style.rawValue}
        if live && !calendar {s.mode=0}
        return s
    }
    /// Makes this the design that the studio and the daily shortcut use.
    private func wear() {
        let d=UserDefaults.standard,s=spec
        d.set(s.art,forKey:"posterArt")
        d.set(preset.mode,forKey:"posterMode")
        d.set(-1,forKey:"posterCraft")
        d.set(s.width,forKey:"posterWidth")
        d.set(s.height,forKey:"posterHeight")
        d.set(s.bottom,forKey:"posterBottom")
        d.set(false,forKey:LockPhotos.key)
        d.set(live,forKey:"posterLive")
        d.set(calendar && preset.mode != 0,forKey:"posterLiveCalendar")
        d.set(motion.rawValue,forKey:LockMotion.key)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                LockStage(day:day,spec:spec,motion:live ? motion.on(day):nil,moves:live && !reduce && !saving,tall:UIScreen.main.bounds.height*0.5)
                    .frame(maxWidth:.infinity).padding(.top,4)
                SlabPicker("Kiểu hình nền",$live,[(false,"Ảnh tĩnh"),(true,"Ảnh động")]).disabled(saving)
                if solid {
                    VStack(alignment:.leading,spacing:9) {
                        Text("Phong cách").font(titleFace(19)).accessibilityAddTraits(.isHeader)
                        CraftSwatches(choice:Binding(get:{choice<0 ? LockPreset.style(preset.art)?.rawValue ?? -1:choice},set:{choice=$0}))
                    }
                }
                if live {
                    VStack(alignment:.leading,spacing:12) {
                        Text("Hiệu ứng khi bật màn hình").font(titleFace(19)).accessibilityAddTraits(.isHeader)
                        FlowRow(gap:8) {
                            ForEach(LockMotion.allCases) {m in
                                Button {motion=m} label:{
                                    Text(m.title).font(.subheadline.weight(.semibold)).padding(.horizontal,13).frame(height:38)
                                        .foregroundStyle(m==motion ? Color.white:Color.primary).keyFace(m==motion,radius:19)
                                }.buttonStyle(PressDepth()).accessibilityAddTraits(m==motion ? .isSelected:[])
                            }
                        }
                        if preset.mode != 0 {
                            Toggle(isOn:$calendar) {
                                VStack(alignment:.leading,spacing:2) {
                                    Text("In lịch lên ảnh")
                                    Text("Ảnh động không tự đổi theo ngày, lịch sẽ dừng ở hôm nay.").font(.footnote).foregroundStyle(Porcelain.quiet)
                                }
                            }
                        }
                    }.tile(16)
                }
                Button {Task {await save()}} label:{
                    Label(saving ? (live && share<1 ? "Đang tạo ảnh động \(Int(share*100))%":"Đang lưu vào Ảnh…"):live ? "Lưu ảnh động vào Ảnh":"Lưu hình nền vào Ảnh",systemImage:live ? "livephoto":"square.and.arrow.down")
                        .frame(maxWidth:.infinity).padding(.vertical,6)
                }.buttonStyle(SolidAction()).disabled(saving).accessibilityIdentifier("wall.save")
                VStack(alignment:.leading,spacing:13) {
                    way("slider.horizontal.3","Chỉnh thêm trong studio","Đổi cỡ, thêm chữ, sticker hoặc ảnh của bạn.",.studio)
                    if !live && preset.mode != 0 {
                        Divider()
                        way("arrow.triangle.2.circlepath","Tự đổi mỗi ngày","Đặt phím tắt một lần, lịch trên ảnh luôn đúng ngày.",.daily)
                    }
                    Text("Hai mục này thay thiết kế đang có trong studio bằng mẫu đang xem.").font(.footnote).foregroundStyle(Porcelain.quiet)
                }.tile(16).disabled(saving)
            }.pageEdge()
        }.paper().pageTitle(preset.name).navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item:$next) {step in
                switch step {
                case .studio:LockStudio(selected:.today,events:book.events)
                case .daily:StudioSetup()
                }
            }
            .alert("Hình nền",isPresented:Binding(get:{!message.isEmpty},set:{_ in message=""})) {Button("Đóng") {}} message:{Text(message)}
    }
    private func way(_ icon:String,_ title:String,_ note:String,_ step:Next)->some View {
        Button {
            wear()
            next=step
        } label:{
            HStack(spacing:12) {
                Image(systemName:icon).font(.headline).foregroundStyle(.white).frame(width:42,height:42).slab(in:Circle(),tone:jade,depth:3,soft:false)
                VStack(alignment:.leading,spacing:1) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(note).font(.footnote).foregroundStyle(Porcelain.quiet).multilineTextAlignment(.leading)
                }
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
            }.contentShape(Rectangle())
        }.buttonStyle(PressDepth()).accessibilityIdentifier("wall."+step.rawValue)
    }
    private func save() async {
        saving=true
        share=0
        message=await LockSaver.save(day,spec,live ? motion:nil) {share=$0}
        saving=false
    }
}
