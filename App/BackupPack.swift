import Foundation

/// One file holding everything the owner made in the app. Large videos are streamed, never loaded whole.
/// Layout: magic line, then for each entry a 4-byte header length, a JSON header, the bytes and a CRC-32;
/// a zero length and the number of entries close the file, so that a cut-off copy is noticed.
enum BackupPack {
    static let magic=Data("VIEPN-PACK-1\n".utf8)
    private static let chunk=1<<20
    struct Problem:LocalizedError {
        let text:String
        init(_ text:String){self.text=text}
        var errorDescription:String? {text}
    }
    private struct Header:Codable {
        let path:String
        let size:UInt64
    }
    struct Entry {
        let path:String
        let size:UInt64
        let offset:UInt64
    }
    /// Folders inside the pack. Anything else in a file is refused.
    enum Part:String,CaseIterable {
<<<<<<< HEAD
        case events="lich",studio="studio",album="album",letters="thu",voices="giong",family="giapha",tet="tet",stories="chuyen",settings="caidat"
=======
        case events="lich",studio="studio",album="album",letters="thu",voices="giong",family="giapha",tet="tet",box="hop",settings="caidat"
>>>>>>> origin/claude/project-thread-wwu87c
        var kinds:Set<String> {
            switch self {
            case .events,.studio,.family,.tet,.stories:return ["json"]
            case .album,.letters:return ["json","jpg","mov","mp4","m4v"]
            case .box:return ["json","jpg"]
            case .voices:return ["m4a"]
            case .settings:return ["plist"]
            }
        }
    }
    /// Splits "album/ABC.jpg" and rejects names that could point outside the folder.
    static func parse(_ path:String)->(part:Part,name:String)? {
        let bits=path.split(separator:"/",omittingEmptySubsequences:false).map(String.init)
        guard bits.count==2,let part=Part(rawValue:bits[0]) else{return nil}
        let name=bits[1]
        let allowed=Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.")
        guard !name.isEmpty,name.count<=120,!name.hasPrefix("."),!name.contains(".."),name.allSatisfy(allowed.contains),
              let ext=name.split(separator:".").last.map({$0.lowercased()}),part.kinds.contains(ext) else{return nil}
        return (part,name)
    }

    private static let table:[UInt32]=(0..<256).map{n in
        (0..<8).reduce(UInt32(n)){c,_ in c&1==1 ? 0xEDB88320^(c>>1):c>>1}
    }
    static func crc(_ data:Data,_ start:UInt32=0)->UInt32 {
        var c = ~start
        data.withUnsafeBytes{(raw:UnsafeRawBufferPointer) in
            table.withUnsafeBufferPointer{t in
                for byte in raw {c=t[Int((c^UInt32(byte))&0xff)]^(c>>8)}
            }
        }
        return ~c
    }
    private static func bytes(_ n:UInt32)->Data {Data([UInt8(n&0xff),UInt8((n>>8)&0xff),UInt8((n>>16)&0xff),UInt8(n>>24)])}
    private static func number(_ d:Data)->UInt32 {d.reversed().reduce(0){$0<<8|UInt32($1)}}
    private static func pooled<T>(_ work:()throws->T)rethrows->T {
        #if canImport(ObjectiveC)
        return try autoreleasepool(invoking:work)
        #else
        return try work()
        #endif
    }

    final class Writer {
        private let out:FileHandle
        private var count:UInt32=0
        init(_ url:URL)throws {
            guard FileManager.default.createFile(atPath:url.path,contents:nil) else{throw Problem("Không tạo được tệp sao lưu.")}
            out=try FileHandle(forWritingTo:url)
            try out.write(contentsOf:magic)
        }
        private func open(_ path:String,_ size:UInt64)throws {
            guard parse(path) != nil else{throw Problem("Tên tệp không hợp lệ: "+path)}
            let head=try JSONEncoder().encode(Header(path:path,size:size))
            try out.write(contentsOf:bytes(UInt32(head.count))+head)
            count+=1
        }
        func add(_ path:String,data:Data)throws {
            try open(path,UInt64(data.count))
            try out.write(contentsOf:data)
            try out.write(contentsOf:bytes(crc(data)))
        }
        func add(_ path:String,file:URL,progress:(Int)->Void={_ in})throws {
            let input=try FileHandle(forReadingFrom:file)
            defer{try? input.close()}
            let size=try input.seekToEnd()
            try input.seek(toOffset:0)
            try open(path,size)
            var left=size,sum:UInt32=0
            while left>0 {
                try Task.checkCancellation()
                let done:Int=try pooled {
                    guard let piece=try input.read(upToCount:Int(min(left,UInt64(chunk)))),!piece.isEmpty else{throw Problem("Tệp thay đổi trong lúc sao lưu. Hãy thử lại.")}
                    sum=crc(piece,sum)
                    try out.write(contentsOf:piece)
                    return piece.count
                }
                left-=UInt64(done)
                progress(done)
            }
            try out.write(contentsOf:bytes(sum))
        }
        func finish()throws {
            try out.write(contentsOf:bytes(0)+bytes(count))
            try out.synchronize()
            try out.close()
        }
    }

    /// Lists the entries and checks that the file is complete.
    static func scan(_ url:URL)throws->[Entry] {
        let broken=Problem("Đây không phải bản sao ViePN, hoặc tệp bị thiếu.")
        let input=try FileHandle(forReadingFrom:url)
        defer{try? input.close()}
        let end=try input.seekToEnd()
        try input.seek(toOffset:0)
        func take(_ n:Int)throws->Data {
            guard let d=try input.read(upToCount:n),d.count==n else{throw broken}
            return d
        }
        guard try take(magic.count)==magic else{throw broken}
        var list=[Entry](),names=Set<String>()
        while true {
            let length=number(try take(4))
            if length==0 {
                guard number(try take(4))==UInt32(list.count) else{throw broken}
                return list
            }
            guard length<4096,list.count<200_000 else{throw broken}
            guard let head=try? JSONDecoder().decode(Header.self,from:try take(Int(length))),parse(head.path) != nil,names.insert(head.path).inserted else{throw broken}
            let here=try input.offset()
            guard head.size<=end,here+head.size+4<=end else{throw broken}
            list.append(Entry(path:head.path,size:head.size,offset:here))
            try input.seek(toOffset:here+head.size+4)
        }
    }
    /// Copies one entry out and verifies its checksum. The half-written file is removed when it does not match.
    static func extract(_ entry:Entry,from url:URL,to target:URL,progress:(Int)->Void={_ in})throws {
        let input=try FileHandle(forReadingFrom:url)
        defer{try? input.close()}
        try input.seek(toOffset:entry.offset)
        guard FileManager.default.createFile(atPath:target.path,contents:nil) else{throw Problem("Không ghi được tệp trên máy.")}
        let out=try FileHandle(forWritingTo:target)
        do {
            var left=entry.size,sum:UInt32=0
            while left>0 {
                try Task.checkCancellation()
                let done:Int=try pooled {
                    guard let piece=try input.read(upToCount:Int(min(left,UInt64(chunk)))),!piece.isEmpty else{throw Problem("Bản sao bị thiếu dữ liệu.")}
                    sum=crc(piece,sum)
                    try out.write(contentsOf:piece)
                    return piece.count
                }
                left-=UInt64(done)
                progress(done)
            }
            guard let tail=try input.read(upToCount:4),tail.count==4,number(tail)==sum else{throw Problem("Bản sao bị hỏng ở "+entry.path+".")}
            try out.close()
        } catch {
            try? out.close()
            try? FileManager.default.removeItem(at:target)
            throw error
        }
    }
}
