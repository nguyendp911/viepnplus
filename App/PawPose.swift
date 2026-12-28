import Foundation

// The whole body language of a companion, as pure numbers: no SceneKit, no clock of its own.
// Tools/preview/port.py turns this file into JavaScript for the web preview, so it keeps to a small
// subset of Swift: explicit self, unlabelled arguments, no enums, and vectors are never changed in place.

struct PawVec {
    var x:Double,y:Double,z:Double
    init(_ x:Double,_ y:Double,_ z:Double) {self.x=x;self.y=y;self.z=z}
}
struct PawTurn {
    var x:Double,y:Double,z:Double,w:Double
    init(_ x:Double,_ y:Double,_ z:Double,_ w:Double) {self.x=x;self.y=y;self.z=z;self.w=w}
}
struct PawJoint {
    var at:PawVec,turn:PawTurn,size:PawVec
    init(_ at:PawVec,_ turn:PawTurn,_ size:PawVec) {self.at=at;self.turn=turn;self.size=size}
}

func pawAdd(_ a:PawVec,_ b:PawVec)->PawVec {return PawVec(a.x+b.x,a.y+b.y,a.z+b.z)}
func pawSub(_ a:PawVec,_ b:PawVec)->PawVec {return PawVec(a.x-b.x,a.y-b.y,a.z-b.z)}
func pawMul(_ a:PawVec,_ k:Double)->PawVec {return PawVec(a.x*k,a.y*k,a.z*k)}
func pawDot(_ a:PawVec,_ b:PawVec)->Double {return a.x*b.x+a.y*b.y+a.z*b.z}
func pawCross(_ a:PawVec,_ b:PawVec)->PawVec {return PawVec(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)}
func pawLength(_ a:PawVec)->Double {return sqrt(pawDot(a,a))}
func pawUnit(_ a:PawVec)->PawVec {return pawMul(a,1/max(0.000001,pawLength(a)))}
func pawBlend(_ a:PawVec,_ b:PawVec,_ k:Double)->PawVec {return pawAdd(a,pawMul(pawSub(b,a),k))}
func pawClamp(_ v:Double,_ low:Double,_ high:Double)->Double {return min(high,max(low,v))}
func pawSmooth(_ v:Double)->Double {
    let t=pawClamp(v,0,1)
    return t*t*(3-2*t)
}
func pawQX(_ a:Double)->PawTurn {return PawTurn(sin(a/2),0,0,cos(a/2))}
func pawQY(_ a:Double)->PawTurn {return PawTurn(0,sin(a/2),0,cos(a/2))}
func pawQZ(_ a:Double)->PawTurn {return PawTurn(0,0,sin(a/2),cos(a/2))}
func pawBoth(_ a:PawTurn,_ b:PawTurn)->PawTurn {
    return PawTurn(a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x,a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w,a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z)
}
func pawBack(_ a:PawTurn)->PawTurn {return PawTurn(-a.x,-a.y,-a.z,a.w)}
/// Yaw first, then pitch, then roll about the pet's own nose.
func pawEuler(_ pitch:Double,_ yaw:Double,_ roll:Double)->PawTurn {return pawBoth(pawBoth(pawQY(yaw),pawQX(pitch)),pawQZ(roll))}
func pawSpin(_ q:PawTurn,_ v:PawVec)->PawVec {
    let u=PawVec(q.x,q.y,q.z)
    let t=pawMul(pawCross(u,v),2)
    return pawAdd(pawAdd(v,pawMul(t,q.w)),pawCross(u,t))
}
func pawArc(_ a:PawVec,_ b:PawVec)->PawTurn {
    let u=pawUnit(a),v=pawUnit(b)
    let c=pawCross(u,v)
    let w=1+pawDot(u,v)
    if w<0.0001 {return PawTurn(1,0,0,0)}
    let n=sqrt(pawDot(c,c)+w*w)
    return PawTurn(c.x/n,c.y/n,c.z/n,w/n)
}

/// A damped spring: smooth to start, smooth to stop, and it overshoots when asked to.
final class PawSpring {
    var value=0.0,pace=0.0
    let pull:Double,drag:Double
    init(_ pull:Double,_ drag:Double) {self.pull=pull;self.drag=drag}
    func toward(_ goal:Double,_ dt:Double) {
        let parts=max(1,(dt*120).rounded(.up))
        let h=dt/parts
        for _ in 0..<Int(parts) {
            self.pace+=((goal-self.value)*self.pull-self.pace*self.drag)*h
            self.value+=self.pace*h
        }
    }
    func rest(_ v:Double) {self.value=v;self.pace=0}
}

final class PawPose {
    let kind:Int
    let rest:[PawVec]
    let parents:[Int]
    let eyeYaw:Double
    var joints:[PawJoint]=[]
    // What the finger is doing, in the pet's own space. Zero reach means nobody is there.
    var finger=PawVec(0,1.6,4)
    var reach=0.0
    /// Squash of the whole body, applied to the root by the caller.
    var squash=0.0
    /// Which front paw to offer: -1 for the one on the left of the screen, 1 for the right.
    var palm=1.0
    /// The trick chosen in the pet room: 1 tilts the head in greeting, 3 flaps the ears.
    var trick=0
    private var watch=0.0
    private var sit=0.0,lie=0.0,eat=0.0,sniff=0.0,dance=0.0,love=0.0,belly=0.0,air=0.0,run=0.0,wave=0.0,boop=0.0,chase=0.0,crouch=0.0,give=0.0
    private let press=PawSpring(260,15),pitch=PawSpring(90,13),roll=PawSpring(80,12),lift=PawSpring(170,20)
    private let headYaw=PawSpring(75,14),headPitch=PawSpring(85,15),headRoll=PawSpring(60,11)
    private let eyeX=PawSpring(420,38),eyeY=PawSpring(420,38)
    private let bellX=PawSpring(95,5),bellZ=PawSpring(95,5)
    private let jaw=PawSpring(260,26)
    private var earSide:[PawSpring]=[],earBack:[PawSpring]=[]
    private var tailSide:[PawSpring]=[],tailUp:[PawSpring]=[]
    private var lastX=0.0,lastZ=0.0,lastYaw=0.0,lastRise=0.0,lastPace=0.0,landed=2.0
    private var glance=0.0,glanceX=0.0,glanceY=0.0,blinkAt=1.6,flickAt=2.4,flickEar=0,dice=1.0
    init(_ kind:Int,_ rest:[PawVec],_ parents:[Int],_ eyeYaw:Double) {
        self.kind=kind;self.rest=rest;self.parents=parents;self.eyeYaw=eyeYaw
        for i in 0..<6 {
            let soft=Double(i%3)
            self.earSide.append(PawSpring(170-45*soft,11-2.4*soft))
            self.earBack.append(PawSpring(170-45*soft,11-2.4*soft))
            self.tailSide.append(PawSpring(150-14*Double(i),13-1.0*Double(i)))
            self.tailUp.append(PawSpring(150-14*Double(i),13-1.0*Double(i)))
        }
        for i in 0..<rest.count {
            self.joints.append(PawJoint(self.offset(i),PawTurn(0,0,0,1),PawVec(1,1,1)))
        }
    }
    private func offset(_ i:Int)->PawVec {
        if self.parents[i]<0 {return self.rest[i]}
        return pawSub(self.rest[i],self.rest[self.parents[i]])
    }
    private func random()->Double {
        // A tiny repeatable generator, so previews and tests always see the same pet.
        self.dice=(self.dice*16807).truncatingRemainder(dividingBy:2147483647)
        return self.dice/2147483647
    }
    private func ease(_ now:Double,_ goal:Double,_ rate:Double,_ dt:Double)->Double {
        return now+(goal-now)*(1-exp(-rate*dt))
    }
    private func set(_ i:Int,_ turn:PawTurn) {
        self.joints[i]=PawJoint(self.offset(i),turn,PawVec(1,1,1))
    }
    /// Two-bone reach: the paw goes where it is asked, the knee takes care of itself.
    private func limb(_ first:Int,_ parentAt:PawVec,_ parentTurn:PawTurn,_ goal:PawVec,_ front:Bool,_ toes:PawTurn,_ give:Double) {
        let hipAt=pawAdd(parentAt,pawSpin(parentTurn,self.offset(first)))
        let way=pawSub(goal,hipAt)
        // A raised paw may stretch a little, the way drawn animals do.
        let long=pawClamp(pawLength(way)/(pawLength(self.offset(first+1))+pawLength(self.offset(first+2))),1,1+0.42*give)
        let upper=pawMul(self.offset(first+1),long),lower=pawMul(self.offset(first+2),long)
        let a=pawLength(upper),b=pawLength(lower)
        let far=pawClamp(pawLength(way),a*0.62,(a+b)*0.999)
        let aim=pawUnit(way)
        let hint=pawSpin(parentTurn,PawVec(0,front ? 0:0.2,front ? -1:1))
        let side=pawUnit(pawSub(hint,pawMul(aim,pawDot(hint,aim))))
        let along=(a*a-b*b+far*far)/(2*far)
        let out=sqrt(max(0,a*a-along*along))
        let knee=pawAdd(pawMul(aim,along),pawMul(side,out))
        let foot=pawMul(aim,far)
        let one=pawArc(pawSpin(parentTurn,upper),knee)
        let top=pawBoth(one,parentTurn)
        let two=pawArc(pawSpin(top,lower),pawSub(foot,knee))
        let shin=pawBoth(two,top)
        self.set(first,pawBoth(pawBack(parentTurn),top))
        self.joints[first+1]=PawJoint(upper,pawBoth(pawBack(top),shin),PawVec(1,1,1))
        self.joints[first+2]=PawJoint(lower,pawBoth(pawBack(shin),toes),PawVec(1,1,1))
    }
    private func spot(_ joint:Int,_ offset:PawVec)->PawVec {
        var at=offset,i=joint
        while i>=0 {
            at=pawAdd(self.joints[i].at,pawSpin(self.joints[i].turn,at))
            i=self.parents[i]
        }
        return at
    }
    /// Just in front of the lips, where a caught ball is carried.
    func mouth()->PawVec {return self.spot(33,PawVec(0,-0.06,0.19))}
    private func strike(_ from:PawVec,_ way:PawVec,_ centre:PawVec,_ r:Double)->Double {
        let v=pawSub(from,centre)
        let b=pawDot(v,way),c=pawDot(v,v)-r*r
        let d=b*b-c
        return d<0 || b>0 ? 9000:-b-sqrt(d)
    }
    /// What a ray in the pet's space touches: 0 nothing, 1 head, 2 belly, 3 nose, 4 and 5 ears, 6 tail, 7 back, 8 and 9 front paws.
    func touch(_ from:PawVec,_ way:PawVec)->Int {
        let tall=self.kind==2 ? 0.20:0.24
        let areas=[PawVec(0,0.48,0.14),PawVec(0,-0.10,0.20),PawVec(0,0,0),PawVec(0,0,0),PawVec(0,0,0),PawVec(0,0,0),PawVec(0,0.05,0)]
        let sizes=[0.74,0.42,0.17,tall,tall,0.24,0.50]
        let owners=[2,1,33,4,7,23,0]
        let names=[1,2,3,4,5,6,7]
        var best=1000.0,found=0
        for i in 0..<7 {
            let lift=i==2 ? PawVec(0,0.12,0):areas[i]
            let d=self.strike(from,way,self.spot(owners[i],lift),sizes[i])-(i==2 ? 0.30:0)-(i==3 || i==4 ? 0.25:0)
            if d<best {best=d;found=names[i]}
        }
        for q in 0..<2 {
            let d=self.strike(from,way,self.spot(11+3*q,PawVec(0,0,0.05)),0.21)-0.1
            if d<best {best=d;found=8+q}
        }
        return found
    }
    func poke(_ ear:Int) {
        for i in 0..<3 {self.earBack[ear*3+i].pace-=9;self.earSide[ear*3+i].pace+=7}
    }
    func update(_ p:PawMotion,_ step:Double,_ asleep:Bool,_ still:Bool) {
        let dt=max(0.0001,min(0.085,step))
        let t=still ? 0.7:p.elapsed
        let k=self.kind
        let act=asleep ? 0:p.action
        let quick=still ? 1000.0:1.0
        // How much of each mood is on, always easing in and out.
        self.lie=self.ease(self.lie,asleep ? 1:0,4.2*quick,dt)
        self.eat=self.ease(self.eat,act==3 ? 1:0,8*quick,dt)
        self.sniff=self.ease(self.sniff,p.sniffing && !asleep && !still ? 1:0,7*quick,dt)
        self.dance=self.ease(self.dance,p.dancing && !asleep && !still ? 1:0,10*quick,dt)
        self.love=self.ease(self.love,act==1 ? 1:0,8*quick,dt)
        self.belly=self.ease(self.belly,act==7 && !still ? 1:0,5.2*quick,dt)
        self.boop=self.ease(self.boop,act==8 ? 1:0,14*quick,dt)
        self.wave=self.ease(self.wave,p.waving && !asleep && !still ? 1:0,7*quick,dt)
        self.air=self.ease(self.air,p.height>0.02 ? 1:0,16*quick,dt)
        self.chase=self.ease(self.chase,p.chasing ? 1:0,6*quick,dt)
        self.crouch=self.ease(self.crouch,p.windup>0 ? 1:0,24*quick,dt)
        self.give=self.ease(self.give,act==10 && p.age<1.7 ? 1:0,9*quick,dt)
        self.run=p.speed
        let seated=(p.waving || p.resting || act==10 || (act==1 && p.age>0.25) || (p.dancing && k==1) || still) && !asleep && p.speed<0.2 && p.height<0.02
        self.sit=self.ease(self.sit,seated && act != 3 ? 1:0,(seated ? 6:10)*quick,dt)
        self.watch=self.ease(self.watch,asleep ? 0:self.reach,9*quick,dt)

        // Forces the soft parts feel.
        let yawRate=still ? 0:pawClamp((p.yaw-self.lastYaw)/dt,-14,14)
        let vx=(p.x-self.lastX)/dt,vz=(p.z-self.lastZ)/dt
        let pace=still ? 0:pawClamp(vx*sin(p.yaw)+vz*cos(p.yaw),-6,6)
        let push=pawClamp((pace-self.lastPace)/dt,-40,40)
        let rise=p.height>0 ? p.verticalSpeed:0
        let jolt=pawClamp(rise-self.lastRise,-6,6)
        self.lastX=p.x;self.lastZ=p.z;self.lastYaw=p.yaw;self.lastRise=rise;self.lastPace=pace
        if !asleep && !still {
            if p.landing<self.landed {self.press.pace+=3.4;for i in 0..<6 {self.earBack[i].pace-=2.5}}
            else if jolt>1.5 {self.press.pace-=2.6}
        }
        self.landed=p.landing
        self.press.toward(0.19*self.crouch,dt)
        self.squash=still ? 0:pawClamp(self.press.value-0.030*self.air*abs(rise)/4,-0.20,0.26)

        let ph=p.stridePhase
        let calm=still ? 0.0:1.0
        let breath=calm*sin(t*(1.9-0.5*self.lie))*(0.012+0.016*self.lie)
        let gallop=max(self.chase*(k==1 ? 1:0.6),k==2 ? 1:0)
        let sit=self.sit*(1-self.belly)
        let lie=self.lie
        let bob=self.run*(1-self.air)

        // Trunk.
        self.pitch.toward(pawClamp(-0.020*push,-0.22,0.22)-0.055*rise*self.air,dt)
        self.roll.toward(pawClamp(-0.030*yawRate*self.run,-0.20,0.20),dt)
        self.lift.toward(-0.03*self.boop,dt)
        let down=[0.27,0.20,0.23][k]*sit+[0.43,0.36,0.37][k]*lie+[0.12,0.12,0.25][k]*self.eat+0.10*self.sniff
        let drum=self.dance*calm
        let sway=drum*(k==0 ? 0.05:0.13)*sin(p.danceTime*11)
        let hipsPitch = -[0.50,0.46,0.58][k]*sit+0.10*self.eat*0+self.pitch.value+0.09*gallop*bob*sin(ph+0.6)
        let hipsRoll=self.roll.value+(k==1 ? 0.075:0.035)*bob*sin(ph)+sway
        let over=pawSmooth(self.belly)
        let side=p.x>0 ? -1.0:1.0
        let wriggle=over*calm*sin(t*7)*0.10
        let base=self.rest[0]
        let hipsAt=PawVec(base.x-0.50*over*side,base.y-down+breath+self.lift.value+0.040*bob*abs(sin(ph))+(0.02-0.20)*over,base.z+0.05*sit-0.03*self.crouch+0.10*lie)
        let hipsTurn=pawEuler(hipsPitch*(1-over),0.10*wriggle,hipsRoll+side*(-2.05*over)+wriggle)
        self.joints[0]=PawJoint(hipsAt,hipsTurn,PawVec(1,1,1))
        let bend=0.30*self.eat+0.26*self.sniff+0.20*self.crouch-0.13*gallop*bob*sin(ph+0.6)+0.06*lie
        let chestTurn=pawBoth(hipsTurn,pawEuler(bend,-0.05*pawClamp(yawRate,-4,4)*self.run,-0.5*hipsRoll*(1-over)))
        let chestAt=pawAdd(hipsAt,pawSpin(hipsTurn,self.offset(1)))
        self.set(1,pawBoth(pawBack(hipsTurn),chestTurn))

        // Where to look: the finger first, then the camera, then little glances around.
        if t>self.glance {
            self.glance=t+0.9+2.2*self.random()
            self.glanceX=(self.random()-0.5)*0.95
            self.glanceY=(self.random()-0.42)*0.34
        }
        let lookAt=pawSub(self.finger,PawVec(0,self.rest[2].y+0.45-down,self.rest[2].z))
        let fingerX=pawClamp(atan2(lookAt.x,max(0.4,lookAt.z)),-1.05,1.05)
        let fingerY=pawClamp(-atan2(lookAt.y,sqrt(lookAt.x*lookAt.x+lookAt.z*lookAt.z)),-0.55,0.62)
        let front=pawClamp(-p.yaw,-1.0,1.0)
        let shown=max(self.wave,max(self.love,self.sit*0.55))
        let idleX=front*(0.30+0.60*shown)+self.glanceX*(1-0.75*max(self.run,shown))*calm
        let idleY=self.glanceY*(1-0.6*self.run)*calm
        let hold=self.watch*(1-self.eat)*(1-over)
        let wantX=idleX+(fingerX-idleX)*hold
        let wantY=idleY+(fingerY-idleY)*hold
        let busy=max(self.eat,max(self.sniff,max(lie,over)))
        let sneeze=act==8 ? pawSmooth((p.age-0.55)/0.10)*(1-pawSmooth((p.age-0.72)/0.22)):0
        let shake=act==8 ? pawSmooth((p.age-0.80)/0.12)*(1-pawSmooth((p.age-1.35)/0.35)):0
        let nuzzle=self.love*calm
        self.headYaw.toward(wantX*0.80*(1-busy)+0.24*self.sniff*sin(t*3.1)+shake*0.62*sin(t*31)+(act==9 ? 0.85*side:0)+0.35*lie,dt)
        self.headPitch.toward(wantY*0.75*(1-busy)-0.20*nuzzle-0.26*self.boop*(1-sneeze)+0.60*sneeze+0.05*self.run,dt)
        self.headRoll.toward(0.20*nuzzle*sin(t*3.4)+0.17*self.wave*sin(t*2.6)+(self.trick==1 ? 0.30*max(self.wave,nuzzle)*side:0)-0.8*sway-0.10*pawClamp(yawRate,-5,5)*0.4+0.12*self.glanceX*calm*(1-busy)-0.18*hold*pawClamp(self.finger.x,-1,1)*0.6+0.30*shake*sin(t*31+1),dt)
        let chew=self.eat*calm*sin(t*12.5)
        let nod=[0.46,0.42,0.16][k]*self.eat+0.05*chew+0.46*self.sniff+0.05*self.sniff*sin(t*10)*calm+[0.34,0.30,0.34][k]*lie
        // The neck undoes the trunk so the face stays level, then adds its own intention.
        let level=pawEuler(nod+self.headPitch.value+0.6*self.pitch.value-0.035*bob*sin(2*ph)*1.2,self.headYaw.value,self.headRoll.value+hipsRoll*0.35*(1-over)+side*(-0.85)*over+0.10*lie)
        let headTurn=level
        let slide=PawVec(0,-[0.36,0.36,0.40][k]*self.eat-0.12*self.sniff-[0.18,0.15,0.16][k]*lie+0.6*breath+0.05*nuzzle-0.09*self.crouch-0.30*over*0,0.34*self.eat+0.16*self.sniff+[0.30,0.24,0.30][k]*lie+0.05*self.run-0.05*self.boop)
        self.joints[2]=PawJoint(pawAdd(self.offset(2),pawSpin(pawBack(chestTurn),slide)),pawBoth(pawBack(chestTurn),headTurn),PawVec(1,1,1))

        // Eyes arrive before the head does.
        self.eyeX.toward(pawClamp((wantX-self.headYaw.value)*0.9,-0.36,0.36)*(1-busy),dt)
        self.eyeY.toward(pawClamp((wantY-self.headPitch.value)*0.8+0.10*self.eat,-0.24,0.24),dt)
        let look=pawEuler(self.eyeY.value,self.eyeX.value,0)
        self.set(27,look);self.set(28,look)
        // Lids: 0 open, 1 shut. "Smile" shuts them from below.
        if t>self.blinkAt+0.20 {self.blinkAt=t+(self.random()<0.18 ? 0.10:1.4+3.4*self.random())}
        let b=(t-self.blinkAt)/0.19
        let blink=b>0 && b<1 && !still ? sin(Double.pi*b):0
        let smile=max(nuzzle*pawSmooth((p.age-0.10)/0.2),max(over*0.95,max(self.eat*0.12,drum*0.55*(k==1 ? 1:0.4))))
        let squeeze=max(lie,max(self.boop*(1-shake)*0.95,sneeze))
        let shut=max(squeeze,blink)
        let upper=1.36*shut*(1-smile)+0.96*smile+[0.10,0.10,0][k]*self.eat+0.12*(1-pawClamp(self.run*2+hold+self.wave,0,1))*(1-shut)
        let lower=0.52*shut*(1-smile)+1.13*smile
        for i in 0..<2 {
            let s=i==0 ? -1.0:1.0
            let yaw=pawQY(s*self.eyeYaw)
            self.set(29+i,pawBoth(pawBoth(yaw,pawQX(upper)),pawBack(yaw)))
            self.set(31+i,pawBoth(pawBoth(yaw,pawQX(-lower)),pawBack(yaw)))
        }
        // Mouth.
        let pant=k==1 ? 0.45*max(self.run,max(self.sit*0.6,nuzzle))*(0.75+0.25*sin(t*15)):0
        let voice=(p.waving || act==1) && !still ? pawSmooth((0.55-abs(p.age-0.55))/0.25)*(p.waving ? 0:1)+(p.waving ? pawSmooth(sin(p.beatTime*5.4)):0):0
        let open=max(self.eat*(0.45+0.45*sin(t*12.5)),max(act==2 && p.age>0.45 ? 0.85:0,max(pant,max(voice*0.70,max(drum*0.75,max(over*0.6,sneeze))))))
        self.jaw.toward(asleep ? 0:open,dt)
        let gape=pawClamp(self.jaw.value,0,1)
        self.joints[33]=PawJoint(pawAdd(self.offset(33),PawVec(0,0,-0.055*(1-pawSmooth(gape*4)))),PawTurn(0,0,0,1),PawVec(0.55+0.45*gape,max(0.02,gape),0.4+0.6*pawSmooth(gape*4)))

        // Ears.
        if t>self.flickAt && !still {
            self.flickAt=t+1.6+3.8*self.random()
            self.flickEar=self.random()<0.5 ? 0:1
            self.earSide[self.flickEar*3].pace+=4.6;self.earBack[self.flickEar*3+1].pace-=4
        }
        let droop=[1.0,0.8,1.6][k]
        for side2 in 0..<2 {
            let s=side2==0 ? -1.0:1.0
            for i in 0..<3 {
                let tip=Double(i)
                let j=side2*3+i
                let share=k==2 ? 1.0:(i==0 ? 1.0:0.35)
                let back = -0.30*self.run-0.26*nuzzle-0.42*self.boop-0.20*lie*droop-0.10*self.eat+0.12*hold+0.10*self.sniff-0.055*rise*self.air*(k==2 ? 1.5:1)
                let part=0.10*nuzzle+0.30*lie*droop+0.20*self.boop+0.05*drum*sin(p.danceTime*22+s)+(self.trick==3 ? 0.22*calm*(1-lie)*sin(t*13):0)
                self.earBack[j].toward((back*(1-0.22*tip)+(k==2 ? 0.05*sin(t*1.7+tip)*calm:0))*share,dt)
                self.earSide[j].toward((part*(1-0.2*tip)+s*pawClamp(yawRate,-9,9)*0.018)*share,dt)
                self.set(3+j,pawEuler(self.earBack[j].value,0,-s*self.earSide[j].value))
            }
        }

        // Tail: every joint chases the one before it.
        let speed=[2.1,13.0,9.0][k]+(k==0 ? 5.0*max(drum,act==9 ? 1:0):0)
        let joy=max(self.love,max(self.wave,max(drum,max(over,hold*0.8))))
        let wag=calm*(1-lie)*([0.16,0.10,0.05][k]+[0.10,0.34,0.16][k]*joy+(k==1 ? 0.10*self.sit:0)+(act==9 ? 0.26:0))
        for i in 0..<6 {
            let n=Double(i)
            let trail = -pawClamp(yawRate,-10,10)*0.030*(k==0 ? 1:0.4)
            self.tailSide[i].toward(wag*sin(t*speed-n*0.62)+trail+(k==0 ? lie*(i==0 ? 0.75:0.40):0)*1.0,dt)
            var up=0.0
            if k==0 {
                up = -0.16*self.run*(i<3 ? 1:0.4)+0.10*max(self.love,self.wave)*(i==0 ? 2:1)-lie*(i==0 ? 0.55:0.30)+0.03*rise*self.air*(i<3 ? 1:-0.5)+(i==0 ? 0.45*sit:0)
            } else {
                up=(i==0 ? 1.0:0.12)*(0.16*joy-0.25*lie-0.02*rise*self.air+0.40*sit)
            }
            self.tailUp[i].toward(up+0.03*calm*sin(t*1.6-n*0.7),dt)
            self.set(21+i,pawEuler(self.tailUp[i].value,self.tailSide[i].value,0))
        }

        // Paws. They stay planted while they carry weight, so nothing slides.
        let stride=Double.pi/(k==1 ? 5.7:5.0)/2
        for q in 0..<4 {
            let fore=q<2
            let s=q%2==0 ? -1.0:1.0
            let first=[9,12,15,18][q]
            let home=self.rest[first+2]
            let trot=(q==0 || q==3) ? 0.0:Double.pi
            let bound=fore ? (s<0 ? 0.0:0.55):Double.pi*0.92+(s<0 ? 0.0:0.35)
            let turn=(ph+trot+(bound-trot)*gallop).truncatingRemainder(dividingBy:2*Double.pi)
            var dz=0.0,dy=0.0,tilt=0.0
            if turn<Double.pi {dz=stride*(1-2*turn/Double.pi)}
            else {
                let u=(turn-Double.pi)/Double.pi
                dz=stride*(2*pawSmooth(u)-1)
                dy=0.155*sin(Double.pi*u)
                tilt=0.75*sin(Double.pi*u)*(1-u)
            }
            var goal=PawVec(home.x,home.y+dy*self.run,home.z+dz*self.run)
            goal=pawAdd(goal,PawVec(s*0.05*sit*(fore ? -0.6:1.4)+s*0.03*self.crouch,0,fore ? -0.12*sit:0.17*sit))
            if fore {goal=pawAdd(goal,PawVec(0,0,0.10*self.eat+0.08*self.sniff))}
            // Kneading while stroked.
            if fore && k==0 {goal=pawAdd(goal,PawVec(0,0.075*nuzzle*max(0,sin(t*5.5+(s<0 ? 0:Double.pi))),0.02*nuzzle))}
            // Rabbits thump, dogs patter when happy.
            if !fore && k==2 {goal=pawAdd(goal,PawVec(0,0.09*nuzzle*max(0,sin(t*16))*(s>0 ? 1:0),0))}
            // Asleep: front paws forward under the chin, hind paws tucked in.
            goal=pawBlend(goal,PawVec(home.x*(fore ? 0.80:1.12),0.135,home.z+(fore ? 0.20:0.20)),lie)
            // In the air: push off, tuck, reach.
            let climb=pawClamp(rise/3.6,-1,1)
            let fly=fore ? PawVec(home.x,home.y+0.20+0.05*climb,home.z+0.20-0.10*climb):PawVec(home.x,home.y+0.13-0.05*climb,home.z-0.02-0.26*climb)
            goal=pawBlend(goal,fly,self.air*(1-lie))
            tilt=tilt*self.run+self.air*(fore ? 0.35:0.65*max(0,climb)+0.2)
            // Waving and dancing paws.
            var up=0.0,free=0.0
            if fore && s>0 {up=self.wave*pawSmooth((p.beatTime-0.25)/0.25)*(p.waving ? 1:self.wave)}
            if fore && k==1 {up=max(up,self.dance*(0.55+0.45*sin(p.danceTime*11+(s>0 ? 0:Double.pi))))}
            if fore && s*self.palm>0 && self.give>0.01 {
                let hand=PawVec(s*0.34,1.06-down*0.5+0.07*sin(t*9)*calm*self.give,home.z+0.62)
                goal=pawBlend(goal,hand,self.give);tilt-=1.2*self.give;free=self.give
            }
            if up>0.01 {
                let hand=PawVec(s*(0.56+0.09*sin(t*12.5)),1.20-down*0.4+0.05*sin(t*12.5+1),home.z+0.50)
                goal=pawBlend(goal,hand,up);tilt-=1.15*up
            }
            var toes=pawBoth(pawQX(tilt),pawQZ(up*s*(-0.25+0.38*sin(t*12.5))))
            // On its back the paws belong to the body and paddle in the air.
            if over>0.01 {
                let root=fore ? chestAt:hipsAt,rot=fore ? chestTurn:hipsTurn
                let tuck=pawAdd(self.offset(first),PawVec(s*0.05,-0.33+0.05*sin(t*8+Double(q)*1.7),fore ? 0.16+0.06*sin(t*8+Double(q)*1.7):0.10-0.07*sin(t*8+Double(q)*1.7)))
                goal=pawBlend(goal,pawAdd(root,pawSpin(rot,tuck)),over)
                let hang=pawBoth(rot,pawQX(0.7))
                toes=over>0.5 ? hang:toes
            }
            if fore {self.limb(first,chestAt,chestTurn,goal,true,toes,max(free,up))}
            else {self.limb(first,hipsAt,hipsTurn,goal,false,toes,0)}
        }

        // The bell swings on its own.
        self.bellX.pace+=(-0.10*push*0.3+jolt*0.55)*(still ? 0:1)*min(1,dt*30)
        self.bellZ.pace+=yawRate*dt*3.2*(still ? 0:1)
        self.bellX.toward(-0.5*(bend+hipsPitch),dt);self.bellZ.toward(-hipsRoll*0.5,dt)
        self.set(34,pawEuler(pawClamp(self.bellX.value,-0.5,0.7),0,pawClamp(self.bellZ.value,-0.7,0.7)))
    }
}
