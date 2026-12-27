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
    var ballX:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? ballOrigin+(throwEnd-ballOrigin)*t:x
    }
    var ballY:Double {
        let t=min(1,age/0.8)
        return age<0.8 ? 0.24+1.06*t+5.2*t*(1-t):1.30+height
    }
    mutating func trigger(_ mode:Int,target:Double=0,back:Double=0) {
        idle=0;action=mode;age=0
        switch mode {
        case 2:
            direction=x>0 ? -1:1
            ballOrigin=x;throwEnd=direction*radius
            goal=throwEnd;depth=0.12
        case 4:
            goal=max(-radius,min(radius,target*radius))
            depth=max(-0.85,min(0.55,back))
        case 5:
            goal=x;depth=z
            if height<=0 {verticalSpeed=4.6}
        default:goal=x;depth=z
        }
    }
    mutating func advance(_ dt:Double,asleep:Bool,still:Bool,rabbit:Bool) {
        let step=min(0.06,max(0,dt))
        age+=step
        if asleep || still {
            x=0;z=0;yaw=0;goal=0;depth=0;speed=0
            height=0;verticalSpeed=0;idle=0
            if asleep || age>2 {action=0}
            return
        }
        elapsed+=step
        if action==2 {
            if age>=0.8 {goal=0;depth=0}
            if age>1.9 {action=0}
        } else if age>2 {action=0}
        let dx=goal-x,dz=depth-z
        let distance=hypot(dx,dz)
        let running=distance>0.025
        if running {
            let travel=min(distance,step*(action==2 ? 5.6:3.15))
            x+=dx*travel/distance;z+=dz*travel/distance
            speed=min(1,speed+step*10)
            stridePhase+=travel*5.4
            idle=0
        } else {
            speed=max(0,speed-step*9)
            if action==0 {idle+=step}
            if idle>=3.6 {
                direction = -direction
                goal=direction*radius*0.74
                depth=direction*0.48
                idle=0
            }
        }
        let angle=running ? max(-1.46,min(1.46,atan2(dx,max(0.03,dz)))):0
        yaw+=(angle-yaw)*min(1,step*13)
        if verticalSpeed != 0 || height>0 {
            height+=verticalSpeed*step-8*step*step
            verticalSpeed-=16*step
            if height<=0 {height=0;verticalSpeed=0}
        }
        if rabbit && running && height==0 && action != 2 {verticalSpeed=2.15}
    }
}
