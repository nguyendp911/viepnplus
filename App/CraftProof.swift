import SwiftUI
import WidgetKit

#if targetEnvironment(simulator)
/// Sheets of every 3D calendar, wallpaper and lock face, opened by PREVIEW_TAB.
struct CraftProof:View {
    static let pages=210..<220
    let page:Int
    @StateObject private var book=Book()
    private var facts:CraftFacts {CraftFacts(.today,hour:9)}
    var body:some View {
        content.environmentObject(book)
    }
    @ViewBuilder private var content:some View {
        switch page {
        case 210:NavigationStack {LockLibrary()}
        case 211:NavigationStack {WallDetail(preset:LockPreset.all[1])}
        case 212:NavigationStack {WallDetail(preset:LockPreset.all[7],live:true)}
        case 213:NavigationStack {CraftDetail(form:.count,day:.today,choice:1)}
        case 214:NavigationStack {ScrollView {CraftStrips(day:.today).pageEdge()}.paper()}
        case 215:board(.small)
        case 216:board(.medium)
        case 217:board(.large)
        case 218:tinted
        default:walls
        }
    }
    /// Full sheets go to the album next to the picture of the screen.
    private func board(_ size:CraftSize)->some View {
        let wide:CGFloat=size == .small ? 116:size == .medium ? 182:118
        return ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(wide),spacing:8),count:size == .medium ? 2:3),spacing:10) {
                ForEach(CraftForm.allCases) {CraftTile(form:$0,style:$0.natural,facts:facts,size:size,corner:16).frame(width:wide)}
            }.padding(.vertical,10)
        }.task {
            guard size != .large else{return}
            Self.busy(true)
            defer {Self.busy(false)}
            let styles=CraftStyle.allCases,w:CGFloat=size == .small ? 158:338,forms=CraftForm.allCases
            // In parts: one sheet with everything would be too wide to read.
            for part in 0..<styles.count/6 {
                let sheet=VStack(spacing:8) {
                    ForEach(forms) {form in
                        HStack(spacing:8) {
                            ForEach(Array(styles[(part*6)..<(part*6+6)])) {CraftTile(form:form,style:$0,facts:CraftFacts(Day.today,hour:14),size:size).frame(width:w,height:158)}
                        }
                    }
                }.padding(10).background(Color(red:0.94,green:0.92,blue:0.87))
                Self.keep(sheet,"Craft-\(size == .small ? "S":"M")\(part)",size == .small ? 1.25:0.8)
                await Task.yield()
            }
        }
    }
    private var tinted:some View {
        ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(116),spacing:8),count:3),spacing:10) {
                ForEach(CraftForm.allCases) {CraftView(form:$0,style:$0.natural,facts:facts,size:.small,mono:true).frame(width:116,height:116).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:17))}
            }.padding(.vertical,10)
            HStack(spacing:12) {ForEach(CraftStrip.allCases) {CraftStripView(face:$0,facts:facts,round:true).frame(width:50,height:50)}}
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(.white).background(Color(red:0.10,green:0.20,blue:0.32))
    }
    private var walls:some View {
        ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(116),spacing:8),count:3),spacing:10) {
                ForEach(LockPreset.all.prefix(9)) {WallShot(preset:$0,day:.today,width:116)}
            }.padding(.vertical,10)
        }.task {
            Self.busy(true)
            defer {Self.busy(false)}
            let all=LockPreset.all
            for part in 0..<(all.count+17)/18 {
                let some=Array(all[(part*18)..<min(all.count,part*18+18)])
                for p in some {_=await LockShots.shared.image(p,.today)}
                let sheet=VStack(spacing:10) {
                    ForEach(0..<3,id:\.self) {row in
                        HStack(spacing:10) {ForEach(Array(some.dropFirst(row*6).prefix(6))) {WallShot(preset:$0,day:.today,width:215)}}
                    }
                }.padding(12).background(Color.gray.opacity(0.35))
                Self.keep(sheet,"Walls\(part)",1.1)
            }
            // The same layouts on a painting, a photo and another style.
            let mixed=[PosterSpec(art:0,mode:15,height:0.42,bottom:0.13,lettering:Lettering()),PosterSpec(art:18,mode:16,height:0.42,bottom:0.13,lettering:Lettering()),
                       PosterSpec(art:2,mode:22,height:0.42,bottom:0.13,lettering:Lettering(),photo:UIImage(named:"HoiAn")),PosterSpec(art:103,mode:20,height:0.42,bottom:0.13,lettering:Lettering(),craft:1),
                       PosterSpec(art:107,mode:25,height:0.42,bottom:0.13,lettering:Lettering(),craft:0),PosterSpec(art:5,mode:19,height:0.42,bottom:0.13,lettering:Lettering())]
            let sheet=HStack(spacing:10) {
                ForEach(mixed.indices,id:\.self) {i in Poster(x:.today,spec:mixed[i],size:CGSize(width:215,height:466)).clipShape(RoundedRectangle(cornerRadius:28))}
            }.padding(12).background(Color.gray.opacity(0.35))
            Self.keep(sheet,"WallsMixed",1.1)
        }
    }
    /// The photo script waits while this file is there.
    static func busy(_ on:Bool) {
        let file=URL.documentsDirectory.appendingPathComponent("ProofBusy")
        if on {try? Data([1]).write(to:file)} else {try? FileManager.default.removeItem(at:file)}
    }
    @MainActor static func keep<Sheet:View>(_ sheet:Sheet,_ name:String,_ scale:CGFloat) {
        let pen=ImageRenderer(content:sheet.environment(\.locale,Locale(identifier:"vi_VN")))
        pen.scale=scale
        pen.isOpaque=true
        try? pen.uiImage?.jpegData(compressionQuality:0.72)?.write(to:URL.documentsDirectory.appendingPathComponent("Proof-\(name).jpg"))
    }
}
#endif
