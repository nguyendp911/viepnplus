import Foundation

// Plays a list of scenes through the real PawMotion and PawPose and prints every joint.
// Usage: poses <Pet.vpet> <scenes.json>; scene: {"fps":30,"frames":60,"cues":[[frame,action,x,z]],
//        "x":-1.5,"sleep":false,"still":false,"finger":[x,y,z,reach],"every":1}
struct Bone:Codable {var name:String;var parent:Int;var rest:[Double]}
struct Head:Codable {var kind:Int;var eyeYaw:Double;var bones:[Bone]}
struct Take:Codable {
    var frames:Int
    var fps:Double?
    var cues:[[Double]]?
    var x:Double?
    var sleep:Bool?
    var still:Bool?
    var finger:[Double]?
    var every:Int?
    var from:Int?
}
let raw=try Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))
let size=Int(raw[4])|Int(raw[5])<<8|Int(raw[6])<<16|Int(raw[7])<<24
let head=try JSONDecoder().decode(Head.self,from:raw.subdata(in:8..<(8+size)))
let scenes=try JSONDecoder().decode([Take].self,from:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[2])))
var out=[[[Double]]]()
for scene in scenes {
    let rig=PawPose(head.kind,head.bones.map{PawVec($0.rest[0],$0.rest[1],$0.rest[2])},head.bones.map{$0.parent},head.eyeYaw)
    var p=PawMotion()
    if let x=scene.x {p.x=x}
    if let f=scene.finger {rig.finger=PawVec(f[0],f[1],f[2]);rig.reach=f[3]}
    let dt=1/(scene.fps ?? 30)
    var film=[[Double]]()
    for n in 0..<scene.frames {
        for d in scene.cues ?? [] where Int(d[0])==n {p.trigger(Int(d[1]),target:d.count>2 ? d[2]:0,back:d.count>3 ? d[3]:0)}
        p.advance(dt,asleep:scene.sleep ?? false,still:scene.still ?? false,rabbit:head.kind==2,dog:head.kind==1)
        rig.update(p,dt,scene.sleep ?? false,scene.still ?? false)
        if n<(scene.from ?? 0) || (n-(scene.from ?? 0))%(scene.every ?? 1) != 0 {continue}
        var row=[p.x,p.height,p.z,p.yaw,rig.squash,Double(p.action),p.danceTime,p.dancing ? 1:0,p.age,p.ballX,p.ballY]
        for j in rig.joints {row+=[j.at.x,j.at.y,j.at.z,j.turn.x,j.turn.y,j.turn.z,j.turn.w,j.size.x,j.size.y,j.size.z]}
        film.append(row)
    }
    out.append(film)
}
print(String(data:try JSONEncoder().encode(out),encoding:.utf8)!)
