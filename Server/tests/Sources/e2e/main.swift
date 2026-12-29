import Foundation

struct Fail:Error,CustomStringConvertible {let description:String;init(_ s:String){description=s}}
func check(_ ok:Bool,_ what:String,_ line:Int=#line)throws {if !ok {print("FAILED line \(line): "+what);exit(1)}}

/// A shelf of notes with pictures, kept in memory.
actor Shelf:GroupSource {
    nonisolated let kind:String
    var notes=[String:GroupValue](),pictures=[String:Data](),owner=true
    init(_ kind:String="hop"){self.kind=kind}
    func put(_ key:String,_ text:String,_ photo:Data?=nil) {
        var v=GroupValue.map(["text":.text(text)])
        if let p=photo {let n="tep/"+GroupLock.hash(p);v["photo"] = .text(n);pictures[n]=p}
        notes[kind+"/"+key]=v
    }
    func field(_ key:String,_ name:String,_ value:GroupValue?) {notes[kind+"/"+key]?[name]=value}
    func drop(_ key:String) {notes[kind+"/"+key]=nil}
    func text(_ key:String)->String? {notes[kind+"/"+key]?["text"]?.string}
    func picture(_ key:String)->Data? {notes[kind+"/"+key]?["photo"]?.string.flatMap{pictures[$0]}}
    func own(_ on:Bool) {owner=on}
    func files(_ v:GroupValue)->[GroupFile] {(v["photo"]?.string).map{n in [GroupFile(name:n,size:pictures[n]?.count ?? 0)]} ?? []}
    func here()->(items:[String:GroupBody],held:Set<String>) {(notes.mapValues{GroupBody(value:$0,files:files($0))},[])}
    func bytes(_ file:String)throws->GroupBytes {guard let d=pictures[file] else{throw GroupTrouble.blob};return .data(d)}
    func holds(_ file:String)->Bool {pictures[file] != nil}
    func store(_ items:[String:GroupBody?],files:[String:URL])throws {
        for (n,u) in files {pictures[n]=try Data(contentsOf:u)}
        for (k,b) in items {notes[k]=b?.value}
    }
    func takesBack(_ key:String,mine:Bool)->Bool {mine && owner}
}
func trouble(_ want:GroupTrouble,_ work:() async throws->Void) async throws {
    do {try await work()} catch let e as GroupTrouble {try check(e==want,"\(e) instead of \(want)");return}
    throw Fail("no \(want)")
}

let server=ProcessInfo.processInfo.environment["SERVER"]!,owner=ProcessInfo.processInfo.environment["OWNER"]!
let root=FileManager.default.temporaryDirectory.appendingPathComponent("e2e-"+UUID().uuidString)
let web=GroupWire(server)

let started=try await web.create(owner:nil)
try check(started.owner==owner,"the owner's phone gets the code")
let mum=started.pass
try await trouble(.owner){_=try await web.create(owner:nil)}
try await trouble(.owner){_=try await web.create(owner:String(repeating:"0",count:32))}
try check(mum.boss && mum.key.count==32,"owner")
let mumWire=GroupWire(server,mum)
let invite=try await mumWire.invite()
let link=GroupLink.invite(server:server,code:invite.code,key:mum.key)
try check(GroupLink.read("Mẹ mời cả nhà vào nhóm nhé: "+link.web+" \n(3 ngày)")==link,"link in a chat")
let son=try await web.join(invite.code,key:mum.key),sis=try await web.join(invite.code,key:mum.key)
try await trouble(.invite){_=try await web.join(String(repeating:"a",count:40),key:mum.key)}
var thief=son;thief.token="x"
try await trouble(.removed){_=try await GroupWire(server,thief).pull(0)}
var other=try await web.create(owner:owner).pass;other.key=mum.key

let a=GroupEngine(mum,folder:root.appendingPathComponent("a")),b=GroupEngine(son,folder:root.appendingPathComponent("b"))
let A=Shelf(),B=Shelf()
func both(_ times:Int=2) async throws {for _ in 0..<times {for (e,s) in [(a,A),(b,B)] {let r=try await e.round([s]);try check(r.trouble==nil,r.trouble ?? "")}}}
func same(_ line:Int=#line) async throws {let x=await A.notes,y=await B.notes;let odd=Set(x.keys).union(y.keys).filter{x[$0] != y[$0] && $0 != "hop/n1"};try check(odd.isEmpty,"phones differ in \(odd)",line)}

// A picture of 1.3 MB goes in three parts.
var photo=Data((0..<1_300_000).map{UInt8(truncatingIfNeeded:$0 &* 31)})
await A.put("1","Chúc cả nhà năm mới",photo)
let sent=try await a.round([A]);try check(sent.sent==1,"sent")
let took=try await b.round([B])
let arrived=await B.picture("1"),words=await B.text("1")
try check(took.received==1 && took.news.count==1 && arrived==photo && words=="Chúc cả nhà năm mới","received")
let quiet=try await b.round([B]);try check(quiet.sent==0 && quiet.received==0,"quiet round")
let quiet2=try await a.round([A]);try check(quiet2.sent==0 && quiet2.received==0 && quiet2.news.isEmpty,"quiet round of the writer")

// Both change different fields of one item.
await A.field("1","text",.text("Chúc ông bà"));await B.field("1","color",.number(3))
try await both();try await same()
let merged=await A.notes["hop/1"];try check(merged?["text"]?.string=="Chúc ông bà" && merged?["color"] == .number(3) && merged?["photo"] != nil,"merge")
// Both change the same field: the first to reach the family stays, on both phones.
await A.field("1","text",.text("A"));await B.field("1","text",.text("B"))
try await both();try await same()

// Many items, more than one page.
for i in 0..<620 {await A.put("n\(i)","mục \(i)")}
let start=Date();_=try await a.round([A]);print("620 items up:",Date().timeIntervalSince(start),"s")
_=try await b.round([B]);try await same()

// Someone who did not write it removes it: only from that phone. The writer removes it: from all.
await B.drop("n1");try await both()
var n1=await A.text("n1");try check(n1 != nil,"n1 stays with mum")
n1=await B.text("n1");try check(n1==nil,"n1 stays away")
await A.drop("n2");try await both()
let n2=await B.text("n2");try check(n2==nil,"n2 taken back")
// Taken back while another phone changed it.
await A.drop("n3");await B.field("n3","text",.text("sửa"));try await both()
try await both();let n3a=await A.text("n3"),n3b=await B.text("n3");try check(n3a==n3b,"n3 \(n3a ?? "-") \(n3b ?? "-")")

// An item longer than a row travels as a file.
let long=String(repeating:"Nguyễn Văn Ấ ",count:60_000);await B.put("dài",long);try await both()
let far=await A.text("dài");try check(far==long,"long item")
// A replaced picture leaves the server.
let before=try await mumWire.pull(0).bytes
await A.put("1","ảnh mới",Data(repeating:7,count:1000));try await both()
let after=try await mumWire.pull(0).bytes
let small=await B.picture("1");try check(before-after>1_290_000 && small?.count==1000,"old picture stays: \(before) \(after)")

// A new phone, and one that lost its memory of the group, both end up complete.
let c=GroupEngine(sis,folder:root.appendingPathComponent("c")),C=Shelf()
_=try await c.round([C]);let cn=await C.notes,all=await A.notes;try check(cn==all,"third phone")
let a2=GroupEngine(mum,folder:root.appendingPathComponent("a2"));let again=try await a2.round([A])
try check(again.sent==0 && again.received==0,"forgetful phone sends nothing")
// Two phones at the very same time.
await A.put("cùng","A");await B.put("cùng","B");for i in 0..<15 {await A.put("p\(i)","a");await B.put("q\(i)","b")}
async let x=a.round([A]);async let y=b.round([B]);_=try await (x,y)
try await both();try await same()

// The server cannot read or swap anything.
let page=try await mumWire.pull(0),lock=GroupLock(mum.key)
try check(!page.rows.contains{String(decoding:$0.d,as:UTF8.self).contains("mục")},"plain text on the server")
do {_=try lock.open(page.rows[0].d,page.rows[1].i);throw Fail("swapped row accepted")} catch GroupTrouble.broken {}
do {_=try GroupLock(GroupLock.fresh()).open(page.rows[0].d,page.rows[0].i);throw Fail("wrong key accepted")} catch GroupTrouble.broken {}
// Another group sees nothing of this one.
let foreign=try await GroupWire(server,other).pull(0);try check(foreign.rows.isEmpty && foreign.members.count==1,"groups mixed")

// Who may do what.
let sonWire=GroupWire(server,son)
try await trouble(.boss){try await sonWire.kick(mum.member)}
try await trouble(.boss){try await sonWire.close()}
let news=try await sonWire.peek(0);try check(news.count>600,"peek \(news)")
let none=try await sonWire.peek(news.last);try check(none.count==0,"peek again")
try await mumWire.kick(son.member)
try await trouble(.removed){_=try await b.round([B])}
try await trouble(.invite){_=try await web.join(invite.code,key:mum.key)}
let kept=await B.text("1");try check(kept=="ảnh mới","removed phone keeps its things")
try await GroupWire(server,sis).own(owner)
try await mumWire.leave()
let sisPage=try await GroupWire(server,sis).pull(0);try check(sisPage.members.count==1 && sisPage.members[0].boss,"owner by code")
try await GroupWire(server,sis).close()
try await trouble(.removed){_=try await GroupWire(server,sis).pull(0)}
try await trouble(.strange){_=try await GroupWire(server+"kho/").create(owner:owner)}
try await trouble(.offline){_=try await GroupWire("http://127.0.0.1:9/").create(owner:owner)}

// A real family tree through merge, rename and joining.
func kin(_ n:String,_ b:Int?=nil,_ s:KinSex = .unspecified)->Kin {Kin(name:n,birthday:b,sex:s)}
var ong=kin("Trần Văn Sơn",-2000,.male),ba=kin("Nguyễn Thu Hà",-1500,.female),an=kin("Trần Minh An",8000,.male)
ong.spouse=ba.id;ba.spouse=ong.id;an.parents=[KinParent(id:ong.id,role:.father),KinParent(id:ba.id,role:.mother)];ong.portrait=Data([1,2,3])
let tree=[ong,ba,an],packed=try GroupTree.pack(tree,name:GroupLock.hash)
let opened=try GroupTree.open(packed){$0==GroupLock.hash(Data([1,2,3])) ? Data([1,2,3]):nil}
try check(Set(opened.map(\.id))==Set(tree.map(\.id)) && opened.allSatisfy{p in tree.contains(p)},"tree round trip")
try check(try GroupTree.pack(opened,name:GroupLock.hash)==packed,"stable tree")
var ong2=kin("trần văn  sơn",-2000,.male),an2=kin("Trần Minh An",nil,.male),vy=kin("Trần Hạ Vy",19000);an2.parents=[KinParent(id:ong2.id,role:.father)];vy.parents=[KinParent(id:an2.id,role:.father)];ong2.notes="Thợ mộc"
let names=GroupTree.same([ong2,an2,vy],tree);try check(names==[ong2.id:ong.id,an2.id:an.id],"same people \(names)")
let joined=GroupTree.join(GroupTree.rename([ong2,an2,vy],names),tree),graph=try KinGraph(joined)
try check(graph.people.count==4 && graph.byID[ong.id]?.notes=="Thợ mộc" && graph.byID[vy.id]?.parents.first?.id==an.id && graph.byID[an.id]?.parents.count==2,"joined tree")
// Two marriages written at once cannot leave a half bond.
var x1=ong,y1=kin("X");x1.spouse=y1.id;y1.spouse=x1.id
let mended=try KinGraph(GroupTree.mend([x1,ba,an,y1]));try check(mended.byID[ba.id]?.spouse==nil && mended.byID[ong.id]?.spouse==y1.id,"mended")
let voice=StoryTake.name(ong2.id,1700000000);try check(GroupTree.rename(voice,names)==StoryTake.name(ong.id,1700000000),"voice name")
var gio=Reminder(start:20000,title:"Giỗ ông",mode:6,category:0);gio.money=500;gio.alarm=2;gio.alerts=[7]
let day=try GroupDay.pack(gio,photo:nil);try check(day["money"]==nil && day["alarm"]==nil && day["alerts"]==nil && GroupDay.shared(gio),"private fields")
let got=try GroupDay.open(day,id:gio.id,over:nil,photo:nil);try check(got.alerts==[0,1,3] && got.title==gio.title && got.family==nil && got.money==nil,"new day")
let over=try GroupDay.open(day,id:gio.id,over:gio,photo:nil);try check(over==gio,"own bells kept")
var hop=Reminder(start:20000,title:"Họp",category:3);try check(!GroupDay.shared(hop),"meeting stays private");hop.family=true
let hop2=try GroupDay.open(try GroupDay.pack(hop,photo:nil),id:hop.id,over:nil,photo:nil);try check(GroupDay.shared(hop2),"shared meeting")
for bad in ["http://vie.info.vn/family/#x","viepn://nhom/moi#abc","https://vie.info.vn/family/","viepn://nhom/chu?u=http://xau.vn#"+String(repeating:"a",count:32)] {try check(GroupLink.read(bad)==nil,bad)}
try check(GroupLink.read("viepn://nhom/chu?u=https%3A%2F%2Fvie.info.vn%2Ffamily%2F#"+owner) == .owner(server:"https://vie.info.vn/family/",code:owner),"owner link")
try check(GroupLink.server("vie.info.vn/family")==GroupLink.home && GroupLink.server("https://vie.info.vn/family/cai-dat.php")==GroupLink.home,"address")
try? FileManager.default.removeItem(at:root)
print("Family group: two phones through the real server, merging, removal, large files, roles and trees passed")
