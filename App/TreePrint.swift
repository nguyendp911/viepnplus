import SwiftUI

struct TreePrint:View {
    let graph:KinGraph
    var focus:Kin?
    @AppStorage("tree.print.title") private var title=""
    @AppStorage("tree.print.style") private var style=0
    @AppStorage("tree.print.portraits") private var portraits=true
    @AppStorage("tree.print.memorials") private var memorials=true
    @AppStorage("tree.print.couplet") private var couplet=true
    @State private var paper=TreePaper.auto
    @State private var root:Kin?
    @State private var sheet:TreePlan.Sheet?
    @State private var count=0
    @State private var stamp=0
    @State private var share:Double?
    @State private var work=""
    @State private var job:Task<Void,Never>?
    @State private var file:PrintFile?
    @State private var detail=""
    @State private var viewing:PrintFile?
    @State private var status=""

    private var options:TreeOptions {TreeOptions(title:title,style:TreeStyle(rawValue:style) ?? .scroll,paper:paper,portraits:portraits,memorials:memorials,couplet:couplet)}
    private var pictures:PrintPictures {
        let people=graph.byID
        return PrintPictures{key in if case .kin(let id)=key {return people[id]?.portrait};return nil}
    }
    private struct Recipe:Equatable {let options:TreeOptions;let root:UUID?}
    private var fileName:String {title.isEmpty ? TreePlan.defaultTitle(graph):title}

    private func lay() async {
        try? await Task.sleep(for:.milliseconds(sheet==nil ? 0:300))
        guard !Task.isCancelled else{return}
        let graph=graph,options=options,id=root?.id
        let result=await Task.detached(priority:.userInitiated){()->(TreePlan.Sheet,Int) in
            let plan=TreePlan(graph,options:options,from:id,measure:PrintPainter.measure)
            return (plan.sheet(),plan.graph.people.count)
        }.value
        guard !Task.isCancelled else{return}
        sheet=result.0;count=result.1;stamp+=1;file=nil
    }
    private func run(_ text:String,_ info:String,open:Bool=false,_ make:@escaping @Sendable (@escaping @Sendable (Double)->Void)throws->URL) {
        share=0;status="";work=text;file=nil
        job=Task {
            defer{share=nil;job=nil}
            let task=Task.detached(priority:.userInitiated){try make{n in Task{@MainActor in if share != nil {share=n}}}}
            do {
                let url=try await withTaskCancellationHandler{try await task.value} onCancel:{task.cancel()}
                file=PrintFile(url:url);detail=info
                if open {viewing=file}
            } catch is CancellationError {status="Đã hủy."}
            catch {status="Không tạo được bản in. "+error.localizedDescription}
        }
    }
    @ViewBuilder private func actions(_ s:TreePlan.Sheet)->some View {
        let page=s.page,name=fileName,pictures=pictures,tiles=TreePlan.tiles(page.size).list.count
        if let n=share {PrintProgress(title:work,share:n){job?.cancel()}}
        else {
            if let file=file {PrintResult(file:file,detail:detail){viewing=file}}
            Button("Tạo PDF khổ lớn",systemImage:"printer.fill"){
                run("Đang tạo bản in",s.label){report in try PrintPainter.pdf([page],pictures,name:name,bleed:false,progress:report)}
            }.buttonStyle(SolidAction()).accessibilityIdentifier("tree.export")
            HStack(spacing:10) {
                Button("\(tiles) tờ A4 tự dán",systemImage:"square.grid.3x3"){
                    run("Đang chia tờ A4","\(tiles) tờ A4 và 1 tờ hướng dẫn"){report in try PrintPainter.tiles(page,pictures,name:name+" - A4",progress:report)}
                }.buttonStyle(SoftAction(wide:true)).disabled(tiles>120)
                Button("Ảnh gửi Zalo",systemImage:"photo"){
                    run("Đang tạo ảnh","Ảnh JPG"){report in
                        let url=try PrintPainter.target(name,"jpg")
                        guard let data=PrintPainter.image(page,pictures,pixels:min(5000,max(page.size.width,page.size.height)*2)).jpegData(compressionQuality:0.9) else{throw CocoaError(.fileWriteUnknown)}
                        try data.write(to:url,options:.atomic);report(1)
                        return url
                    }
                }.buttonStyle(SoftAction(wide:true))
            }
        }
        if !status.isEmpty {Notice(status,warning:status != "Đã hủy.")}
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                ToolHero("MemoryTree","Gia phả treo tường","Cả họ trên một tờ giấy lớn, in ở tiệm hoặc tự ghép tại nhà."){
                    if let s=sheet {
                        HStack(spacing:9) {
                            FigureTile(value:String(count),caption:"Người",icon:"person.2.fill")
                            FigureTile(value:s.paper == .roll ? "Cuộn":s.paper.title,caption:"Khổ giấy",icon:"doc.fill")
                            FigureTile(value:"\((s.width+5)/10)×\((s.height+5)/10)",caption:"Cỡ in, cm",icon:"ruler.fill")
                        }
                    }
                }
                if let s=sheet {
                    Button {run("Đang mở bản in",s.label,open:true){report in try PrintPainter.pdf([s.page],pictures,name:fileName,bleed:false,progress:report)}} label:{
                        PrintSheetView(page:s.page,pictures:pictures,stamp:stamp,pixels:1500)
                            .frame(maxHeight:430).clipShape(RoundedRectangle(cornerRadius:6)).shadow(color:.black.opacity(0.2),radius:8,y:4)
                    }.buttonStyle(.plain).disabled(share != nil).frame(maxWidth:.infinity).accessibilityLabel("Xem trước gia phả, "+s.label)
                    if !s.readable {Notice("Chữ tên chỉ cao khoảng \(String(format:"%.1f",s.nameSize*0.35).replacingOccurrences(of:".",with:",")) mm, khó đọc khi treo tường. Chọn khổ lớn hơn, hoặc in riêng một nhánh.",warning:true)}
                    actions(s)
                } else {ProgressView().frame(maxWidth:.infinity,minHeight:240)}
                Group {
                    VStack(alignment:.leading,spacing:12) {
                        Text("Tiêu đề").font(titleFace(20))
                        TextField(TreePlan.defaultTitle(graph),text:$title).font(titleFace(19))
                            .onChange(of:title){_,s in if s.count>50 {title=String(s.prefix(50))}}
                    }.tile()
                    VStack(alignment:.leading,spacing:12) {
                        Text("Kiểu giấy").font(titleFace(20))
                        HStack(spacing:9) {
                            ForEach(TreeStyle.allCases,id:\.self){s in
                                PrintChoice(title:s.title,note:s.note,on:style==s.rawValue,action:{style=s.rawValue}) {
                                    RoundedRectangle(cornerRadius:4).fill(Color(PrintPainter.color(s.paper))).frame(width:66,height:46)
                                        .overlay(RoundedRectangle(cornerRadius:2).stroke(Color(PrintPainter.color(s.line)),lineWidth:1).padding(4))
                                        .overlay(Capsule().fill(Color(PrintPainter.color(s.title1))).frame(width:30,height:5))
                                        .overlay(RoundedRectangle(cornerRadius:4).stroke(Color.gray.opacity(0.3),lineWidth:0.6))
                                }
                            }
                        }
                    }.tile()
                    VStack(alignment:.leading,spacing:12) {
                        Text("Khổ giấy và nội dung").font(titleFace(20))
                        HStack {
                            Text("Khổ giấy")
                            Spacer(minLength:8)
                            Picker("Khổ giấy",selection:$paper){ForEach(TreePaper.allCases,id:\.self){Text($0.title).tag($0)}}.labelsHidden()
                        }
                        NavigationLink {KinChooser(people:graph.people,title:"In từ ai trở xuống?"){root=$0}} label:{
                            HStack {
                                Text("In từ").foregroundStyle(.primary)
                                Spacer()
                                Text(root?.name ?? "Cả họ").foregroundStyle(Porcelain.quiet).lineLimit(1)
                                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(Porcelain.quiet)
                            }.frame(minHeight:36).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        if root != nil {Button("In lại cả họ"){root=nil}.buttonStyle(SoftAction(wide:true))}
                        Toggle("Chân dung",isOn:$portraits)
                        Toggle("Ngày giỗ âm lịch",isOn:$memorials)
                        Toggle("Câu đối hai bên",isOn:$couplet)
                    }.tile()
                }.disabled(share != nil)
                Text("Gửi tệp PDF cho tiệm in và dặn in đúng cỡ 100%. Chữ và đường kẻ là nét vẽ nên phóng to vẫn sắc. Nét đứt là con nuôi hoặc con riêng.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }.pageEdge()
        }.paper().navigationTitle("Gia phả treo tường").navigationBarTitleDisplayMode(.inline).scrollDismissesKeyboard(.interactively)
        .task(id:Recipe(options:options,root:root?.id)){await lay()}
        .onDisappear{if viewing==nil {job?.cancel()}}
        .sheet(item:$viewing){f in
            if f.url.pathExtension=="jpg" {PrintPicture(file:f)} else {PrintViewer(file:f)}
        }
    }
}
private struct PrintPicture:View {
    let file:PrintFile
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        NavigationStack {
            Group {if let image=UIImage(contentsOfFile:file.url.path) {Image(uiImage:image).resizable().scaledToFit()}}
                .frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(white:0.35)).navigationTitle("Ảnh gia phả").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction){Button("Đóng"){dismiss()}}
                    ToolbarItem(placement:.topBarTrailing){ShareLink(item:file.url){Label("Chia sẻ",systemImage:"square.and.arrow.up")}}
                }
        }
    }
}
