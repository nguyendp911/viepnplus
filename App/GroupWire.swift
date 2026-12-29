import Foundation
#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Locks everything before it leaves the phone. The server has no key and sees only codes and sizes.
struct GroupLock:@unchecked Sendable {
    private let seal:SymmetricKey,naming:SymmetricKey
    /// Room for the nonce and the tag inside one part of the server.
    static let part=480_000
    init(_ key:Data) {
        let root=SymmetricKey(data:key)
        seal=HKDF<SHA256>.deriveKey(inputKeyMaterial:root,info:Data("viepn-khoa".utf8),outputByteCount:32)
        naming=HKDF<SHA256>.deriveKey(inputKeyMaterial:root,info:Data("viepn-ten".utf8),outputByteCount:32)
    }
    static func fresh()->Data {SymmetricKey(size:.bits256).withUnsafeBytes{Data($0)}}
    private static func hex<S:Sequence>(_ bytes:S)->String where S.Element==UInt8 {bytes.map{String(format:"%02x",$0)}.joined()}
    static func hash(_ data:Data)->String {hex(SHA256.hash(data:data))}
    func code(_ name:String)->String {Self.hex(HMAC<SHA256>.authenticationCode(for:Data(name.utf8),using:naming))}
    /// The place is part of the lock, so the server cannot pass one thing off as another.
    func close(_ data:Data,_ place:String)throws->Data {
        guard let all=try AES.GCM.seal(data,using:seal,authenticating:Data(place.utf8)).combined else{throw GroupTrouble.broken}
        return all
    }
    func open(_ data:Data,_ place:String)throws->Data {
        do {return try AES.GCM.open(AES.GCM.SealedBox(combined:data),using:seal,authenticating:Data(place.utf8))} catch {throw GroupTrouble.broken}
    }
}

enum GroupTrouble:LocalizedError,Equatable {
    case offline,strange,setup,removed,invite,owner,boss,full,space,big,broken,blob,server(String)
    static func named(_ kind:String)->GroupTrouble {
        switch kind {
        case "setup":return .setup
        case "removed":return .removed
        case "invite":return .invite
        case "owner":return .owner
        case "boss":return .boss
        case "full":return .full
        case "space":return .space
        case "big":return .big
        case "blob":return .blob
        default:return .server(kind)
        }
    }
    var errorDescription:String? {
        switch self {
        case .offline:return "Chưa kết nối được máy chủ gia đình. Kiểm tra mạng, ứng dụng sẽ tự thử lại."
        case .strange:return "Địa chỉ này không phải máy chủ Nhóm gia đình. Kiểm tra lại địa chỉ và thư mục trên hosting."
        case .setup:return "Máy chủ chưa cài xong. Hãy mở địa chỉ của máy chủ bằng trình duyệt và làm theo trang cài đặt."
        case .removed:return "Máy này không còn trong nhóm. Dữ liệu đã nhận vẫn ở lại trên máy."
        case .invite:return "Mã mời đã hết hạn hoặc bị hủy. Hãy xin người nhà một mã mới."
        case .owner:return "Máy chủ này đã có chủ. Hãy nhập mã chủ, xem ở dòng owner trong tệp config.php trên hosting."
        case .boss:return "Chỉ chủ nhóm mới làm được việc này."
        case .full:return "Nhóm đã đủ số người hoặc số mục tối đa."
        case .space:return "Máy chủ gia đình đã đầy. Hãy bỏ chia sẻ bớt ảnh, video."
        case .big:return "Có mục quá lớn, máy chủ không nhận."
        case .broken:return "Dữ liệu từ máy chủ không mở được bằng khóa của nhóm."
        case .blob:return "Có ảnh hoặc giọng nói chưa tải lên xong. Ứng dụng sẽ thử lại."
        case .server(let kind):return "Máy chủ gia đình báo lỗi (\(kind)). Ứng dụng sẽ thử lại."
        }
    }
}

/// What a phone needs to talk for one member. Kept in the keychain.
struct GroupPass:Codable,Equatable,Sendable {
    var server:String
    var group:String
    var member:String
    var token:String
    var boss:Bool
    var key:Data
}
struct GroupMember:Codable,Equatable,Identifiable,Sendable {
    var id:String
    var boss:Bool
    var made:Double
    var seen:Double
}

struct GroupWire:Sendable {
    let server:String
    var pass:GroupPass?
    init(_ server:String,_ pass:GroupPass?=nil) {self.server=server;self.pass=pass}
    private static let session:URLSession={
        let c=URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest=30
        c.timeoutIntervalForResource=300
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration:c)
    }()

    struct Row:Decodable {var i:String,s:Int,m:String,g:Bool,d:Data}
    struct Page:Decodable {var seq:Int,more:Bool,rows:[Row],members:[GroupMember],bytes:Double,limit:Double}
    struct Joined:Decodable {var group:String,member:String,token:String,boss:Bool,owner:String?}
    struct Invite:Decodable {var code:String,until:Double}
    private struct Fault:Decodable {var ok:Bool,err:String?,row:Row?}
    private struct Pushed:Decodable {var s:Int}
    private struct Codes:Codable {var b:[String]}
    private struct Peeked:Decodable {var n:Int,s:Int}
    struct Conflict:Error {let row:Row?}

    private func send(_ action:String,_ query:[String:String]=[:],body:Data?=nil,kind:String="application/json",owner:String?=nil) async throws->Data {
        guard var parts=URLComponents(string:server+"index.php") else{throw GroupTrouble.strange}
        var items=[URLQueryItem(name:"a",value:action)]+query.sorted{$0.key<$1.key}.map{URLQueryItem(name:$0.key,value:$0.value)}
        if let p=pass {items.append(URLQueryItem(name:"m",value:p.member))}
        parts.queryItems=items
        guard let url=parts.url else{throw GroupTrouble.strange}
        var r=URLRequest(url:url)
        if let body=body {r.httpMethod="POST";r.httpBody=body;r.setValue(kind,forHTTPHeaderField:"Content-Type")}
        if let p=pass {r.setValue(p.token,forHTTPHeaderField:"X-ViePN-Token")}
        if let o=owner {r.setValue(o,forHTTPHeaderField:"X-ViePN-Owner")}
        r.setValue("ViePN",forHTTPHeaderField:"User-Agent")
        do {
            let (data,answer)=try await Self.session.data(for:r)
            guard let h=answer as? HTTPURLResponse else{throw GroupTrouble.strange}
            if h.statusCode>=500 {throw GroupTrouble.server(String(h.statusCode))}
            guard h.statusCode==200 else{throw h.statusCode==413 ? GroupTrouble.big:GroupTrouble.strange}
            if (h.value(forHTTPHeaderField:"Content-Type") ?? "").hasPrefix("application/octet-stream") {return data}
            guard let f=try? JSONDecoder().decode(Fault.self,from:data) else{throw GroupTrouble.strange}
            if f.ok {return data}
            if f.err=="conflict" {throw Conflict(row:f.row)}
            throw GroupTrouble.named(f.err ?? "?")
        } catch let e as URLError {
            if e.code == .cancelled {throw CancellationError()}
            throw GroupTrouble.offline
        }
    }
    private func read<T:Decodable>(_ type:T.Type,_ data:Data)throws->T {
        guard let v=try? JSONDecoder().decode(type,from:data) else{throw GroupTrouble.strange}
        return v
    }
    private static let empty=Data("{}".utf8)

    private func enter(_ data:Data,_ key:Data)throws->GroupPass {
        let j=try read(Joined.self,data)
        return GroupPass(server:server,group:j.group,member:j.member,token:j.token,boss:j.boss,key:key)
    }
    /// The first group on a server needs no code. The answer holds the code for later, which the owner's phone keeps.
    func create(owner:String?) async throws->(pass:GroupPass,owner:String?) {
        let data=try await send("create",body:Self.empty,owner:owner)
        return (try enter(data,GroupLock.fresh()),try read(Joined.self,data).owner)
    }
    func join(_ code:String,key:Data) async throws->GroupPass {try enter(await send("join",body:JSONEncoder().encode(["code":code])),key)}
    func own(_ owner:String) async throws {_=try await send("own",body:Self.empty,owner:owner)}
    func invite() async throws->Invite {try read(Invite.self,await send("invite",body:Self.empty))}
    func uninvite() async throws {_=try await send("uninvite",body:Self.empty)}
    func kick(_ member:String) async throws {_=try await send("kick",["who":member],body:Self.empty)}
    func leave() async throws {_=try await send("leave",body:Self.empty)}
    func close() async throws {_=try await send("close",body:Self.empty)}
    func peek(_ since:Int) async throws->(count:Int,last:Int) {
        let p=try read(Peeked.self,await send("peek",["since":String(since)]))
        return (p.n,p.s)
    }
    func pull(_ since:Int) async throws->Page {try read(Page.self,await send("pull",["since":String(since)]))}
    func push(_ code:String,base:Int,gone:Bool,files:[String],_ sealed:Data) async throws->Int {
        struct Row:Encodable {var g:Bool,b:[String],d:Data}
        return try read(Pushed.self,await send("push",["i":code,"base":String(base)],body:JSONEncoder().encode(Row(g:gone,b:files,d:sealed)))).s
    }
    func has(_ codes:[String]) async throws->Set<String> {
        var out=Set<String>()
        for i in stride(from:0,to:codes.count,by:1000) {
            out.formUnion(try read(Codes.self,await send("has",body:JSONEncoder().encode(Codes(b:Array(codes[i..<min(i+1000,codes.count)]))))).b)
        }
        return out
    }
    static func parts(_ size:Int)->Int {max(1,(size+GroupLock.part-1)/GroupLock.part)}
    /// Large films go up and come down in pieces, never whole in memory.
    func upload(_ bytes:GroupBytes,size:Int,as code:String,_ lock:GroupLock) async throws {
        let total=Self.parts(size)
        let input:FileHandle?
        if case .file(let url)=bytes {input=try FileHandle(forReadingFrom:url)} else {input=nil}
        defer{try? input?.close()}
        for n in 0..<total {
            try Task.checkCancellation()
            let from=n*GroupLock.part,want=min(GroupLock.part,size-from)
            let piece:Data
            switch bytes {
            case .data(let d):piece=d.subdata(in:d.startIndex+from..<d.startIndex+from+want)
            case .file:piece=try input?.read(upToCount:want) ?? Data()
            }
            guard piece.count==want else{throw CocoaError(.fileReadCorruptFile)}
            _=try await send("part",["b":code,"n":String(n),"of":String(total)],body:lock.close(piece,code+"/\(n)/\(total)"),kind:"application/octet-stream")
        }
    }
    func download(_ code:String,size:Int,to file:URL,_ lock:GroupLock) async throws {
        guard size>=0,size<=200_000_000,FileManager.default.createFile(atPath:file.path,contents:nil) else{throw GroupTrouble.broken}
        let out=try FileHandle(forWritingTo:file)
        defer{try? out.close()}
        let total=Self.parts(size)
        var got=0
        do {
            for n in 0..<total {
                try Task.checkCancellation()
                let piece=try lock.open(await send("part",["b":code,"n":String(n)]),code+"/\(n)/\(total)")
                got+=piece.count
                try out.write(contentsOf:piece)
            }
            guard got==size else{throw GroupTrouble.broken}
        } catch {
            try? FileManager.default.removeItem(at:file)
            throw error
        }
    }
}
