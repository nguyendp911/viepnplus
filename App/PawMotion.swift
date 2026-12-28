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
    enum Beat:Int,CaseIterable { case ready, bound, greet, chase, sniff, dance, home }
    private(set) var beat=Beat.ready
    private(set) var beatTime=0.0
    private(set) var landing=2.0
    var dancing:Bool {action==6 || (action==0 && beat == .dance)}
    var danceTime:Double {action==6 ? age:beatTime}
    var chasing:Bool {action==0 && beat == .chase}
    var waving:Bool {action==0 && beat == .greet}
    var sniffing:Bool {action==0 && beat == .sniff}
    var ballX:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? ballOrigin+(throwEnd-ballOrigin)*t:x
    }
    var ballY:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? 0.24+1.06*t+5.2*t*(1-t):1.30+height
    }
    mutating func trigger(_ mode:Int,target:Double=0,back:Double=0) {
        idle=0;action=mode;age=0;beat = .ready;beatTime = -0.45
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
            if height<=0 {verticalSpeed=4.6}
        default:goal=x;depth=z
        }
    }
    private mutating func perform(_ step:Double,rabbit:Bool,dog:Bool) {
        let before=danceTime
        if action==0 {
            beatTime+=step
            let duration:Double
            switch beat {
            case .ready:duration=0.18
            case .bound:duration=1.03
            case .greet:duration=1.28
            case .chase:duration=1.47
            case .sniff:duration=1.20
            case .dance:duration=1.62
            case .home:duration=1.03
            }
            if beatTime>=duration {
                beatTime=0
                switch beat {
                case .ready,.home:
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
            if asleep || age>2 {action=0}
            return
        }
        elapsed+=step
        if action==2 {
            if age>=0.8 {goal=0;depth=0}
            if age>1.9 {action=0}
        } else if age>2 {action=0}
        perform(step,rabbit:rabbit,dog:dog)
        let dx=goal-x,dz=depth-z
        let distance=hypot(dx,dz)
        let running=distance>0.025
        if running {
            let rate:Double=action==2 ? 5.6:(chasing ? (dog ? 4.8:3.85):3.45)
            let travel=min(distance,step*rate)
            x+=dx*travel/distance;z+=dz*travel/distance
            speed=min(1,speed+step*10)
            stridePhase+=travel*(dog ? 5.7:5.0)
            idle=0
        } else {
            speed=max(0,speed-step*9)
            idle+=step
        }
        let angle=running ? max(-1.33,min(1.33,atan2(dx,max(0.03,dz)))):0
        yaw+=(angle-yaw)*min(1,step*12)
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
