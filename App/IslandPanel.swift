import SwiftUI
import ActivityKit
import WidgetKit
import PhotosUI

struct IslandPanel:View {
    @EnvironmentObject var b:Book
    @State private var status=""
    @State private var reveal=false
    @State private var running:[Activity<CountdownAttributes>] = []
    struct Option:Identifiable {
        let item:Reminder
        let time:Date
        var id:UUID {item.id}
    }
    var eligible:[Option] {
        let now=Date()
        return b.events.compactMap { e -> Option? in
            for n in 0...1 {
                let day=Day(Day(now).id+n)
                if !e.occurs(day) || e.done(day) {continue}
                let due=day.date.addingTimeInterval(Double(e.clock)*60)
                if due>now && due.timeIntervalSince(now)<=28800 {return Option(item:e,time:due)}
            }
            return nil
        }.sorted{$0.time<$1.time}
    }
    var body:some View {
        SlabList {
            ToolHero("Watch","Đếm ngược trực tiếp","Đồng hồ chạy trên màn hình khóa và Dynamic Island.").bareRow()
            if !running.isEmpty {
                Section {
                    ForEach(running,id:\.id){a in
                        HStack(spacing:12) {
                            Image(systemName:"timer").foregroundStyle(Porcelain.red)
                            VStack(alignment:.leading,spacing:2) {
                                Text(a.attributes.title).font(.headline)
                                if a.content.state.end>Date() {Text(timerInterval:Date()...a.content.state.end,countsDown:true).font(.subheadline).monospacedDigit().foregroundStyle(Porcelain.quiet)}
                            }
                            Spacer(minLength:0)
                            Button("Dừng"){Task{await a.end(nil,dismissalPolicy:.immediate);running.removeAll{$0.id==a.id}}}.buttonStyle(SoftAction(tone:.red))
                        }
                    }
                } header:{PartTitle("Đang chạy")}
            }
            Section {
                Toggle("Hiện tên trên màn hình khóa",isOn:$reveal)
                if eligible.isEmpty {EmptyHint(art:"Bell",title:"Chưa có lịch phù hợp",note:"Lịch bắt đầu trong 8 giờ tới sẽ hiện ở đây.")}
                ForEach(eligible){ o in
                    Button {
                        do {
                            guard ActivityAuthorizationInfo().areActivitiesEnabled else {status="Hãy bật Hoạt động trực tiếp cho ứng dụng.";return}
                            let state=CountdownAttributes.ContentState(end:o.time)
                            let attr=CountdownAttributes(title:reveal ? o.item.title : "Lịch sắp đến",begin:Date())
                            _ = try Activity.request(attributes:attr,content:ActivityContent(state:state,staleDate:o.time),pushType:nil)
                            running=Activity<CountdownAttributes>.activities
                            status="Đã bắt đầu. Dừng và tạo lại nếu đổi giờ hẹn."
                        }catch{status=error.localizedDescription}
                    } label:{
                        HStack {
                            ArtRow(art:o.item.art,title:o.item.title,subtitle:"Lúc "+planTime(o.item.clock))
                            Image(systemName:"play.circle.fill").font(.title2).foregroundStyle(jadeText)
                        }
                    }.buttonStyle(.plain)
                }
                if !status.isEmpty {Notice(status).cardRow()}
            } header:{PartTitle("Lịch trong 8 giờ tới")} footer:{Text("Cần giữ widget khi ký ứng dụng.")}
            WidgetPictures()
        }.paper().navigationTitle("Widget & trực tiếp").onAppear{running=Activity<CountdownAttributes>.activities}
    }
}
private struct WidgetPictures:View {
    @State private var photo:PhotosPickerItem?
    @State private var wall:PhotosPickerItem?
    @State private var status=""
    var body:some View {
        Section {
            if WidgetFiles.folder != nil {
                PhotosPicker(selection:$photo,matching:.images){ArtRow(art:"Frame",title:"Ảnh gia đình",subtitle:"Hiện trên widget Góc riêng")}.onChange(of:photo){_,p in store(p,"photo")}
                PhotosPicker(selection:$wall,matching:.images){ArtRow(art:"Tiles",title:"Mảnh nền khớp màn hình",subtitle:"Cắt ảnh nền theo vị trí widget trước khi chọn")}.onChange(of:wall){_,p in store(p,"wall")}
                Button("Xóa ảnh widget",role:.destructive){
                    if let dir=WidgetFiles.folder {for key in ["photo","wall"]{try? FileManager.default.removeItem(at:dir.appendingPathComponent(key))}}
                    status="Đã xóa ảnh dùng chung";WidgetCenter.shared.reloadAllTimelines()
                }
            } else {Notice("Ảnh riêng và nền khớp cần app và widget được ký cùng App Group group.vn.nguyendp911.viepnplus.",warning:true).bareRow()}
            if !status.isEmpty {Notice(status).bareRow()}
        } header:{PartTitle("Widget Góc riêng")} footer:{Text("Thêm widget Góc riêng rồi nhấn giữ để chọn đồng hồ, trăng, năm, ngày yêu, lịch âm, thói quen, việc hoặc ảnh. Việc và thói quen trên widget lưu riêng theo tên.")}
    }
    func store(_ p:PhotosPickerItem?,_ key:String) {
        Task {
            guard let root=WidgetFiles.folder,let d=try? await p?.loadTransferable(type:Data.self),let thumb=UIImage(data:d)?.preparingThumbnail(of:CGSize(width:720,height:720))?.jpegData(compressionQuality:0.88) else{return}
            do{try thumb.write(to:root.appendingPathComponent(key),options:.atomic);WidgetCenter.shared.reloadAllTimelines();status="Đã lưu ảnh widget"}catch{status=error.localizedDescription}
        }
    }
}
