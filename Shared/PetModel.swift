import Foundation

struct ViePet:Codable,Hashable {
    static let species=["Mèo cam","Corgi","Thỏ trắng"]
    static let defaults=["Mướp","Bắp","Bông"]
    static let verbs=["Cho ăn","Chơi","Ngủ"]
    static let icons=["fork.knife","tennisball.fill","moon.stars.fill"]
    let kind:Int
    var greeting:Int?
    var leapRight:Bool?
    var leaping:Bool {leapRight != nil && !asleep}
    mutating func leap(_ now:Date)->Bool {
        guard !at(now).asleep else{return false}
        if let previous=last[5],now.timeIntervalSince(previous)<1 {return false}
        if nap != nil {self=at(now)}
        leapRight = !(leapRight ?? false)
        last[5]=now
        greeting=nil
        return true
    }
    var nickname=""
    var food=72
    var joy=68
    var energy=80
    var points=0
    var touched=Date()
    var nap:Date?
    var last:[Int:Date]=[:]
    var name:String {nickname.isEmpty ? Self.defaults[kind]:nickname}
    var level:Int {1+points/10}
    var asleep:Bool {nap != nil}
    var art:String {
        let pose=asleep ? 2:(joy>=82 && energy>20 && food>20 ? 1:0)
        return "VieBuddy"+String(kind*3+pose)
    }
    var displayPose:String {
        guard !asleep,let greeting=greeting else{return art}
        if greeting==2 {return "VieBuddy"+String(kind*3+1)}
        return "BuddyFace"+String(kind*3+greeting)
    }
    var lockAsset:String {
        var frame=0
        if asleep {frame=4}
        else if leaping {frame=5}
        else if let greeting=greeting {frame=greeting==2 ? 5:(greeting==1 ? 1:0)}
        else {
            let foodTime=last[0] ?? .distantPast
            let playTime=last[1] ?? .distantPast
            if touched.timeIntervalSince(max(foodTime,playTime))<1800 {frame=playTime>=foodTime ? 3:2}
        }
        return "Pal3D\(kind)_\(frame)"
    }
    var reply:String {
        if leaping {return "Nhảy cùng mình!"}
        guard !asleep,let greeting=greeting else{return message}
        return ["Thích quá!","Chào bạn nhé!","Yêu bạn lắm!"][min(2,max(0,greeting))]
    }
    mutating func stroke(_ now:Date)->Bool {
        guard !at(now).asleep else{return false}
        if nap != nil {self=at(now)}
        leapRight=nil
        if let prior=last[3],now.timeIntervalSince(prior)<1 {return false}
        if last[4].map({now.timeIntervalSince($0)>=1800}) ?? true {
            let elapsed=max(0,now.timeIntervalSince(touched))
            let fullHours=floor(elapsed/3600)
            if fullHours>0 {self=at(touched.addingTimeInterval(fullHours*3600))}
            joy=min(100,joy+5)
            last[4]=now
        }
        greeting=((greeting ?? 0)+1)%3
        last[3]=now
        return true
    }
    var message:String {
        if asleep {return "Đang ngủ ngon"}
        if food<30 {return "Bụng đói rồi!"}
        if energy<25 {return "Cho mình ngủ nhé"}
        if joy<45 {return "Chơi với mình nhé!"}
        return joy>=82 ? "Vui quá đi!" : "Mình đi đâu hôm nay?"
    }
    func at(_ date:Date)->Self {
        var p=self
        if let jump=last[5],date.timeIntervalSince(jump)>=1800 {p.leapRight=nil}
        if let sent=last[3],date.timeIntervalSince(sent)>=1800 {p.greeting=nil}
        let hours=min(100,max(0,Int(date.timeIntervalSince(touched)/3600)))
        p.food=max(0,food-5*hours)
        p.joy=max(0,joy-3*hours)
        if let end=nap {
            if date>=end {
                p.nap=nil
                p.energy=max(0,100-min(100,Int(date.timeIntervalSince(end)/3600))*3)
            }
        } else {p.energy=max(0,energy-3*hours)}
        p.touched=date
        return p
    }
    func allowed(_ action:Int,_ now:Date)->Bool {
        guard Self.verbs.indices.contains(action),!asleep else{return false}
        if let old=last[action],now.timeIntervalSince(old)<1800 {return false}
        if action==1 {return food>=10 && energy>=15}
        return true
    }
    mutating func care(_ action:Int,_ now:Date)->Bool {
        var p=at(now)
        guard p.allowed(action,now) else{return false}
        switch action {
        case 0:p.food=min(100,p.food+35)
        case 1:p.joy=min(100,p.joy+32);p.food-=10;p.energy-=15
        default:p.nap=now.addingTimeInterval(1800)
        }
        p.greeting=nil
        p.leapRight=nil
        p.points+=1
        p.last[action]=now
        self=p
        return true
    }
}
