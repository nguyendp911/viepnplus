import Foundation

struct PawMotion {
    var x=0.0,z=0.0,yaw=0.0
    var goal=0.0,depth=0.0
    var speed=0.0,stridePhase=0.0
    var height=0.0,verticalSpeed=0.0
    var elapsed=0.0,idle=0.0
    var action=0,age=0.0
    var ballOrigin=0.0,throwEnd=0.0
    var direction=1.0,radius=1.6
    // The autonomous sequence only animates the model. It never changes care or rewards.
    enum Beat:Int,CaseIterable { case ready, bound, greet, chase, sniff, dance, home, rest }
    private(set) var beat=Beat.ready
    private(set) var beatTime=0.0
    private(set) var landing=2.0
    var dancing:Bool {action==6 || (action==0 && beat == .dance)}
    var danceTime:Double {action==6 ? age:beatTime}
    var chasing:Bool {action==0 && beat == .chase}
    var waving:Bool {action==0 && beat == .greet}
    var sniffing:Bool {action==0 && beat == .sniff}
    var resting:Bool {action==0 && beat == .rest}
    /// A crouch before a requested jump. The spring needs loading before it can fire.
    private(set) var windup=0.0
    private var cruise=0.0
    /// How long each reaction lasts: 7 belly rub, 8 nose, 9 tail, 10 paw.
    static func length(_ mode:Int)->Double {mode==7 ? 3.1:(mode==8 ? 1.75:(mode==9 ? 1.5:(mode==10 ? 2.1:2)))}
    var ballX:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? ballOrigin+(throwEnd-ballOrigin)*t:x
    }
    var ballY:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? 0.24+1.06*t+5.2*t*(1-t):1.30+height
    }
    mutating func trigger(_ mode:Int,target:Double=0,back:Double=0) {
        idle=0;action=mode;age=0;beat = .ready;beatTime = -0.45;windup=0
        switch mode {
        case 2:
            direction=x>0 ? -1:1
            ballOrigin=x;throwEnd=direction*radius
            goal=throwEnd;depth=0.12
        case 4:
            goal=max(-radius,min(radius,target*radius))
            depth=max(-0.85,min(0.55,back))
        case 6:
            goal=0;depth=0.12
        case 5:
            goal=x;depth=z
            if height<=0 {windup=0.13}
        default:goal=x;depth=z
        }
    }
    /// Keep a cuddle or a belly rub going for as long as the finger does.
    mutating func hold(_ limit:Double) {
        if age>limit {age=limit}
    }
    private mutating func perform(_ step:Double,rabbit:Bool,dog:Bool) {
        let before=danceTime
        if action==0 {
            beatTime+=step
            let duration:Double
            switch beat {
            case .ready:duration=0.18
            case .bound:duration=1.03
            case .greet:duration=2.25
            case .chase:duration=1.47
            case .sniff:duration=1.55
            case .dance:duration=1.62
            case .home:duration=0.95
            case .rest:duration=3.6
            }
            if beatTime>=duration {
                beatTime=0
                switch beat {
                case .ready,.rest:
                    direction = x>0.1 ? -1:(x < -0.1 ? 1:-direction)
                    goal=radius*direction*0.87;depth = -0.18
                    beat = .bound
                    if height==0 {verticalSpeed=rabbit ? 4.55:3.65}
                case .bound:beat = .greet
                case .greet:
                    beat = .chase
                    goal = -direction*radius*0.88;depth=0.28
                    if height==0 {verticalSpeed=dog ? 3.1:4.4}
                case .chase:beat = .sniff
                case .sniff:beat = .dance;goal=0;depth=0.07
                case .dance:beat = .home;goal=0;depth=0.33
                case .home:beat = .rest
                }
            }
        }
        if dancing {
            let prior=action==6 ? age-step:before
            if (prior<0.47 && danceTime>=0.47) || (rabbit && prior<1.14 && danceTime>=1.14) {
                if height==0 {verticalSpeed=rabbit ? 4.65:4.3}
            }
        }
    }
    mutating func advance(_ dt:Double,asleep:Bool,still:Bool,rabbit:Bool,dog:Bool=false) {
        let step=min(0.085,max(0,dt))
        age+=step;landing+=step
        if asleep || still {
            if asleep && !still {elapsed+=step}
            x=0;z=0;yaw=0;goal=0;depth=0;speed=0
            height=0;verticalSpeed=0;idle=0;landing=2
            beat = .ready;beatTime=0
            windup=0;cruise=0
            if asleep || age>Self.length(action) {action=0}
            return
        }
        elapsed+=step
        if action==2 {
            if age>=0.8 {goal=0;depth=0}
            if age>1.9 {action=0}
        } else if age>Self.length(action) {action=0}
        if windup>0 {
            windup-=step
            if windup<=0 {windup=0;verticalSpeed=4.6}
        }
        perform(step,rabbit:rabbit,dog:dog)
        let dx=goal-x,dz=depth-z
        let distance=hypot(dx,dz)
        let running=distance>0.025
        if running {
            let rate:Double=action==2 ? 5.6:(chasing ? (dog ? 4.8:3.85):3.45)
            // Pick up speed, then brake in time for the mark instead of stopping dead.
            cruise=min(rate,min(cruise+step*16,sqrt(26*distance)+0.18))
            let travel=min(distance,step*cruise)
            x+=dx*travel/distance;z+=dz*travel/distance
            speed=min(1,min(cruise/3,speed+step*10))
            stridePhase+=travel*(dog ? 5.7:5.0)
            idle=0
        } else {
            cruise=0
            speed=max(0,speed-step*7)
            idle+=step
        }
        let angle=action==9 ? (age<1.1 ? 1.15*(x>0 ? -1.0:1.0):0):running ? max(-1.33,min(1.33,atan2(dx,max(0.03,dz)))):0
        yaw+=(angle-yaw)*(1-exp(-10*step))
        if verticalSpeed != 0 || height>0 {
            height+=verticalSpeed*step-8*step*step
            verticalSpeed-=16*step
            if height<=0 {height=0;verticalSpeed=0;landing=0}
        }
        if rabbit && running && height==0 && action != 2 && !dancing && landing>0.075 {
            verticalSpeed=2.65
        }
    }
}
