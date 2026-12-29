import SwiftUI
import LocalAuthentication
import WidgetKit

@MainActor enum OwnerCheck {
    static func identify() async throws ->Bool {
        let check=LAContext()
        return try await check.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Xác thực để mở dữ liệu ViePN Plus")
    }
}

struct ProtectedHome:View {
    @AppStorage("protect.v3") private var enabled=false
    @AppStorage("cloud.v3") private var syncing=false
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject var book:Book
    @State private var unlocked=false
    @State private var busy=false
    @State private var note=""
    @State private var shield:UIWindow?
    @State private var generation=UUID()
    private func unlock() async {
        guard !busy else{return}
        let token=generation
        busy=true;defer{busy=false}
        do {
            let ok=try await OwnerCheck.identify()
            if token==generation {unlocked=ok;note=""}
        } catch {note="Chưa mở khóa. Hãy thử lại."}
    }
    private func curtain(_ visible:Bool) {
        if !visible {shield?.isHidden=true;shield=nil;return}
        guard shield==nil,let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene}).first else{return}
        let window=UIWindow(windowScene:scene)
        window.windowLevel = .alert+1
        window.isUserInteractionEnabled=false
        let controller=UIViewController()
        controller.view.backgroundColor=UIColor(pine)
        window.rootViewController=controller
        window.isHidden=false;shield=window
    }
    var body:some View {
        Group {
            if enabled && !unlocked {
                VStack(spacing:18) {
                    PrintMark("WorldLotus",146)
                    Text("ViePN Plus đã khóa").font(titleFace(25))
                    Button("Mở bằng Face ID hoặc mật mã"){Task{await unlock()}}.buttonStyle(.borderedProminent).disabled(busy)
                    Text(note).font(.footnote)
                }
            } else {
                Home().task(id:phase) {
                    if phase == .active && syncing {await book.cloudSync()}
                }.overlay {WelcomeGate()}
            }
        }.onChange(of:phase,initial:true){_,p in
            curtain(enabled && p != .active && unlocked)
            if p == .background && enabled {
                generation=UUID()
                unlocked=false
                book.edit=nil
            }
        }.onChange(of:enabled){_,on in
            unlocked=on
            if !on {curtain(false)}
        }
    }
}

struct DeviceSafety:View {
    @EnvironmentObject var book:Book
    @AppStorage("protect.v3") private var lock=false
    @AppStorage("cloud.v3") private var sync=false
    @State private var busy=false
    @State private var status=""
    @State private var consent=false
    var body:some View {
        Form {
            ToolHero("WorldLotus",lock ? "Đang được khóa":"Riêng tư trên máy bạn",sync ? "Lịch đồng bộ qua iCloud cá nhân.":"Dữ liệu chỉ nằm trên máy này."){
                HStack(spacing:9) {
                    FigureTile(value:lock ? "Bật":"Tắt",caption:"Khóa ứng dụng",icon:lock ? "lock.fill":"lock.open.fill")
                    FigureTile(value:sync ? "Bật":"Tắt",caption:"iCloud",icon:sync ? "checkmark.icloud.fill":"icloud.slash.fill")
                }
            }.bareRow()
            Section {
                Button(lock ? "Tắt khóa ứng dụng":"Bật khóa ứng dụng",systemImage:"faceid"){
                    busy=true
                    Task {
                        defer{busy=false}
                        do {
                            guard try await OwnerCheck.identify() else{return}
                            if !lock {
                                UserDefaults.standard.set(true,forKey:"hideReminderTitles")
                                await AtelierSync.setPersonal(false,events:book.events)
                                book.refresh()
                            }
                            lock.toggle()
                            status=lock ? "Đã bật khóa khi rời ứng dụng.":"Đã tắt khóa."
                        }catch{status="Chưa xác thực được. Hãy kiểm tra mật mã thiết bị."}
                    }
                }.buttonStyle(SolidAction()).disabled(busy).bareRow(10)
                if !status.isEmpty {Notice(status).bareRow().padding(.top,8)}
            } header:{PartTitle("Face ID và mật mã máy")} footer:{Text("Khóa cả album, lịch và gia phả. Khi bật sẽ ẩn tên thông báo và ngắt chia sẻ tên, ảnh của bộ widget cá nhân. Nếu cần, hãy gỡ các widget ảnh riêng đã cấu hình độc lập.")}
            Section {NavigationLink {FullBackup()} label:{ArtRow(art:"Backup",title:"Sao lưu toàn bộ",subtitle:"Một tệp gồm ảnh, thư, giọng nói, lịch và gia phả")}}
            Section {
                if sync {
                    Button("Đồng bộ ngay",systemImage:"arrow.triangle.2.circlepath"){Task{await book.cloudSync()}}.buttonStyle(SolidAction()).disabled(book.cloudBusy).bareRow(10)
                    Button("Dừng đồng bộ",role:.destructive){sync=false}
                }else{Button("Kết nối iCloud",systemImage:"icloud.fill"){consent=true}.buttonStyle(SolidAction()).bareRow(10)}
                if book.cloudBusy {HStack(spacing:10) {ProgressView();Text("Đang đồng bộ…").foregroundStyle(.secondary)}}
                if !book.cloudStatus.isEmpty {Notice(book.cloudStatus).bareRow().padding(.top,8)}
            } header:{PartTitle("Lịch và Kế hoạch trên iCloud")} footer:{Text("Đồng bộ khi mở ứng dụng và sau khi lưu lịch. Cần đăng nhập iCloud Drive và bản ký có quyền iCloud. Tắt đồng bộ không xóa tệp trên iCloud.")}
            NavigationLink{PrivateVault()} label:{ArtRow(art:"Backup",title:"Sao lưu thiết kế ra tệp",subtitle:"Các mẫu trong Studio")}
        }.paper().navigationTitle("Bảo mật và iCloud")
            .confirmationDialog("Đồng bộ lịch gồm ghi chú, khoản thu chi và ảnh đính kèm qua iCloud cá nhân? Thay đổi và xóa mới nhất sẽ được áp dụng trên các máy đã kết nối. Album, gia phả và bản ghi âm vẫn ở máy.",isPresented:$consent,titleVisibility:.visible) {
                Button("Cho phép và đồng bộ"){sync=true;Task{await book.cloudSync()}}
            }
    }
}

private enum CloudProblem:LocalizedError {
    case unavailable,waiting,badFile
    var errorDescription:String? {
        switch self {
        case .unavailable:return "Không truy cập được vùng iCloud của ứng dụng. Kiểm tra iCloud Drive và quyền của bản ký."
        case .waiting:return "Đang tải tệp từ iCloud. Hãy đồng bộ lại sau."
        case .badFile:return "Dữ liệu đồng bộ không hợp lệ. Lịch trên máy được giữ nguyên."
        }
    }
}
private actor ScheduleDrive {
    static let shared=ScheduleDrive()
    private let fm=FileManager.default
    private var ledger:URL {URL.applicationSupportDirectory.appendingPathComponent("CloudIndex3.json")}
    private func read(_ url:URL)throws->[CloudChange] {
        let bytes=try Data(contentsOf:url,options:.mappedIfSafe)
        guard bytes.count<128*1024*1024 else{throw CloudProblem.badFile}
        let changes=try JSONDecoder().decode([CloudChange].self,from:bytes)
        guard changes.allSatisfy({op in
            guard let e=op.row else{return true}
            return op.id==e.id && Day.range.contains(e.start) && Reminder.modes.indices.contains(e.mode)
                && (0..<24).contains(e.hour) && (0..<60).contains(e.minute) && (0..<10).contains(e.color)
                && e.validPremiumFields && [0,5,15,30,60].contains(e.leadMinutes ?? 0)
                && e.alerts.allSatisfy{(0...30).contains($0)}
        }) else{throw CloudProblem.badFile}
        return changes
    }
    func reconcile(_ rows:[Reminder])throws->[CloudChange] {
        guard fm.ubiquityIdentityToken != nil,
              let base=fm.url(forUbiquityContainerIdentifier:"iCloud.vn.nguyendp911.viepnplus") else{throw CloudProblem.unavailable}
        let root=base.appendingPathComponent("Schedules3",isDirectory:true)
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        let prefs=UserDefaults.standard
        let id=prefs.string(forKey:"life.device") ?? UUID().uuidString
        prefs.set(id,forKey:"life.device")
        let current=fm.fileExists(atPath:ledger.path) ? try read(ledger):[]
        let previous=Dictionary(uniqueKeysWithValues:CloudChange.merge(current,[]).map{($0.id,$0)})
        let seen=Set(rows.map(\.id))
        var edits=[CloudChange]()
        let stamp=Date()
        for r in rows where previous[r.id]?.row != r {
            edits.append(CloudChange(id:r.id,stamp:previous[r.id]==nil ? .distantPast:stamp,source:id,row:r))
        }
        for op in current where op.row != nil && !seen.contains(op.id) {
            edits.append(CloudChange(id:op.id,stamp:stamp,source:id,row:nil))
        }
        var combined=CloudChange.merge(current,edits)
        let own=root.appendingPathComponent(id+".json")
        var last=[CloudChange]()
        for file in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil) where file.pathExtension=="json" {
            let state=try file.resourceValues(forKeys:[.ubiquitousItemDownloadingStatusKey])
            if state.ubiquitousItemDownloadingStatus == .notDownloaded {
                try fm.startDownloadingUbiquitousItem(at:file)
                throw CloudProblem.waiting
            }
            let other=try read(file)
            if file.lastPathComponent==own.lastPathComponent {last=other}
            combined=CloudChange.merge(combined,other)
        }
        if combined != last && prefs.bool(forKey:"cloud.v3") {
            let raw=try JSONEncoder().encode(combined)
            guard raw.count<128*1024*1024 else{throw CloudProblem.badFile}
            var issue:NSError?,saveError:Error?
            NSFileCoordinator().coordinate(writingItemAt:own,options:.forReplacing,error:&issue){url in
                do{try raw.write(to:url,options:.atomic)}catch{saveError=error}
            }
            if let error=issue {throw error}
            if let error=saveError {throw error}
        }
        return combined
    }
    func checkpoint(_ merged:[CloudChange])throws {
        try fm.createDirectory(at:ledger.deletingLastPathComponent(),withIntermediateDirectories:true)
        try JSONEncoder().encode(merged).write(to:ledger,options:[.atomic,.completeFileProtection])
    }
}
extension Book {
    func cloudSync() async {
        let prefs=UserDefaults.standard
        guard prefs.bool(forKey:"cloud.v3"),!cloudBusy,canSync else{return}
        cloudBusy=true
        defer{cloudBusy=false}
        let before=events
        do {
            let merged=try await ScheduleDrive.shared.reconcile(before)
            guard prefs.bool(forKey:"cloud.v3") else{return}
            guard events==before else{
                Task{await self.cloudSync()}
                return
            }
            let accepted=try decode(JSONEncoder().encode(merged.compactMap(\.row)))
            if before != accepted {
                if !before.isEmpty {
                    try JSONEncoder().encode(before).write(to:URL.documentsDirectory.appendingPathComponent("BeforeCloud.json"),options:[.atomic,.completeFileProtection])
                }
                guard save(accepted,upload:false) else{return}
            }
            try await ScheduleDrive.shared.checkpoint(merged)
            cloudStatus="Đã đối chiếu \(accepted.count) lịch · "+Date().formatted(date:.abbreviated,time:.shortened)
        }catch{cloudStatus=error.localizedDescription}
    }
}
