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
        List {
            Section("Đếm ngược trực tiếp") {
                Text("Chọn lịch trong 8 giờ tới. Đồng hồ xuất hiện trên màn hình khóa và Dynamic Island nếu máy hỗ trợ. Cần giữ widget khi ký.")
                Toggle("Hiện tên trên màn hình khóa",isOn:$reveal)
                if eligible.isEmpty {Text("Không có lịch phù hợp trong 8 giờ tới.").foregroundStyle(.secondary)}
                ForEach(eligible){ o in
                    Button(o.item.title+" · "+planTime(o.item.clock)){
                        do {
                            guard ActivityAuthorizationInfo().areActivitiesEnabled else {status="Hãy bật Hoạt động trực tiếp cho ứng dụng.";return}
                            let state=CountdownAttributes.ContentState(end:o.time)
                            let attr=CountdownAttributes(title:reveal ? o.item.title : "Lịch sắp đến",begin:Date())
                            _ = try Activity.request(attributes:attr,content:ActivityContent(state:state,staleDate:o.time),pushType:nil)
                            running=Activity<CountdownAttributes>.activities
                            status="Đã bắt đầu. Dừng và tạo lại nếu đổi giờ hẹn."
                        }catch{status=error.localizedDescription}
                    }
                }
                Text(status)
            }
            Section("Đang chạy"){
                ForEach(running,id:\.id){a in
                    Button("Dừng · "+a.attributes.title){Task{await a.end(nil,dismissalPolicy:.immediate);running.removeAll{$0.id==a.id}}}
                }
            }
            WidgetPictures()
        }.navigationTitle("Widget & trực tiếp").onAppear{running=Activity<CountdownAttributes>.activities}
    }
}
private struct WidgetPictures:View {
    @State private var photo:PhotosPickerItem?
    @State private var wall:PhotosPickerItem?
    @State private var status=""
    var body:some View {
        Section("Widget · Góc riêng") {
            Text("Thêm Góc riêng rồi nhấn giữ để chọn đồng hồ, trăng, năm, ngày yêu, lịch âm, thói quen, việc hoặc ảnh. Việc và thói quen trên widget lưu riêng theo tên.")
            if WidgetFiles.folder != nil {
                PhotosPicker("Ảnh gia đình",selection:$photo,matching:.images).onChange(of:photo){_,p in store(p,"photo")}
                PhotosPicker("Mảnh nền khớp màn hình",selection:$wall,matching:.images).onChange(of:wall){_,p in store(p,"wall")}
                Text("Cắt ảnh nền theo vị trí widget trong Ảnh trước khi chọn để giả lập trong suốt.")
                Button("Xóa ảnh widget",role:.destructive){
                    if let dir=WidgetFiles.folder {for key in ["photo","wall"]{try? FileManager.default.removeItem(at:dir.appendingPathComponent(key))}}
                    status="Đã xóa ảnh dùng chung";WidgetCenter.shared.reloadAllTimelines()
                }
            } else {Text("Ảnh riêng và nền khớp cần app và widget được ký cùng App Group group.vn.nguyendp911.viepnplus.")}
            Text(status).font(.footnote)
        }
    }
    func store(_ p:PhotosPickerItem?,_ key:String) {
        Task {
            guard let root=WidgetFiles.folder,let d=try? await p?.loadTransferable(type:Data.self),let thumb=UIImage(data:d)?.preparingThumbnail(of:CGSize(width:720,height:720))?.jpegData(compressionQuality:0.88) else{return}
            do{try thumb.write(to:root.appendingPathComponent(key),options:.atomic);WidgetCenter.shared.reloadAllTimelines();status="Đã lưu ảnh widget"}catch{status=error.localizedDescription}
        }
    }
}
