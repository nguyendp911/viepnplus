import Foundation

/// The running order of the Tet card: where everything is at a given second.
/// Places are pixels of a 1080 by 1920 picture. The same second always gives the same picture,
/// so the preview on the phone and the exported film cannot differ.
struct TetShow {
    let photos:Int
    static let opening=3.6,each=3.2,closing=6.2
    static let wide=1080.0,tall=1920.0
    init(photos:Int) {self.photos=min(6,max(0,photos))}
    var length:Double {Self.opening+Double(photos)*Self.each+Self.closing}
    /// When the photo frame has left and the wish appears.
    var finale:Double {Self.opening+Double(photos)*Self.each}

    static func smooth(_ x:Double)->Double {let t=min(1,max(0,x));return t*t*(3-2*t)}
    /// Runs past the goal a little, then settles.
    static func spring(_ x:Double)->Double {
        guard x>0 else{return 0}
        return 1-exp(-5.2*x)*cos(8.4*x)
    }
    struct Pose:Equatable {
        var x=540.0,y=0.0,scale=1.0,turn=0.0,alpha=1.0
        static func mix(_ a:Pose,_ b:Pose,_ k:Double)->Pose {
            Pose(x:a.x+(b.x-a.x)*k,y:a.y+(b.y-a.y)*k,scale:a.scale+(b.scale-a.scale)*k,turn:a.turn+(b.turn-a.turn)*k,alpha:a.alpha+(b.alpha-a.alpha)*k)
        }
    }
    func title(_ t:Double)->Pose {
        let big=Pose(x:540,y:660,scale:0.95),small=Pose(x:560,y:292,scale:0.62),end=Pose(x:540,y:500,scale:0.74)
        var p=big
        if photos>0 {
            p=Pose.mix(p,small,Self.smooth((t-Self.opening+0.55)/0.8))
            p=Pose.mix(p,end,Self.smooth((t-finale)/0.8))
        } else {p=Pose.mix(p,end,Self.smooth((t-finale)/0.8))}
        let enter=t-0.45
        p.scale*=max(0.001,Self.spring(enter*1.1))
        p.alpha=Self.smooth(enter/0.25)
        return p
    }
    /// The line with the lunar year, close above the title.
    func year(_ t:Double)->Pose {
        var p=title(t)
        p.y-=300*p.scale
        let shown=Self.smooth((t-1.15)/0.5)
        // There is no room for it above the photos.
        let away=photos>0 ? Self.smooth((t-Self.opening+0.55)/0.4)*(1-Self.smooth((t-finale-0.5)/0.5)):0
        p.alpha=shown*(1-away)
        p.scale=max(0.74,p.scale)
        return p
    }
    /// Hook of the hanging picture. It drops in, swings out and is pulled up again.
    func frame(_ t:Double)->Pose {
        guard photos>0 else{return Pose(y:-1200,alpha:0)}
        let come=t-(Self.opening-0.35),leave=t-(finale-0.35)
        var p=Pose(x:540,y:462-1500*(1-Self.spring(come*0.95)),scale:1)
        p.turn=come>0 ? 5.5*exp(-1.05*come)*sin(3.1*come)+0.5*sin(1.3*t):0
        p.y-=1500*pow(Self.smooth(leave/0.75),2)
        p.alpha=come>0 && leave<0.8 ? 1:0
        return p
    }
    /// The photo on show, the one fading in over it, and how far that is.
    func photo(_ t:Double)->(now:Int,next:Int,mix:Double) {
        guard photos>0 else{return (0,0,0)}
        let u=max(0,t-Self.opening)/Self.each
        let i=min(photos-1,Int(u))
        guard i<photos-1 else{return (i,i,0)}
        return (i,i+1,Self.smooth((u-Double(i)-0.82)/0.18))
    }
    func wish(_ t:Double)->Pose {
        let u=t-finale-0.45
        return Pose(x:540,y:965+70*(1-Self.smooth(u/0.7)),scale:0.94+0.06*Self.spring(u),alpha:Self.smooth(u/0.5))
    }
    /// The branch stays in its corner, clear of the year and the title, and gives way further to photos and the wish.
    func branch(_ t:Double)->Pose {
        let open=1-pow(1-min(1,max(0,t/1.3)),3)
        let away=photos>0 ? Self.smooth((t-Self.opening+0.55)/0.9)*(1-Self.smooth((t-finale)/0.9)):0
        let last=Self.smooth((t-finale)/0.9)
        let x:Double=120+420*(1-open)+150*away+80*last
        let y:Double = -80-260*(1-open)-100*away-50*last
        return Pose(x:x,y:y,scale:0.74,turn:1.6*sin(0.9*t)+0.7*sin(2.1*t+1))
    }
    func lantern(_ t:Double)->Pose {
        let drop=Self.spring((t-0.15)*0.8)
        return Pose(x:145,y:-620*(1-drop),scale:1,turn:4.2*sin(1.55*t+0.4)*(0.55+0.45*exp(-0.4*t)))
    }

    // MARK: Fireworks
    struct Burst {
        var time:Double,x:Double,y:Double,reach:Double
        var kind:Int,tone:Int
        var seed:Int
        static let rise=0.75
    }
    static let tones:[(Double,Double,Double)]=[(1,0.80,0.36),(1,0.36,0.28),(1,0.55,0.75),(0.55,0.95,0.62),(0.52,0.76,1),(1,0.95,0.80)]
    static func noise(_ i:Int,_ j:Int)->Double {
        var n=UInt32(truncatingIfNeeded:i &* 374761393 &+ j &* 668265263 &+ 1274126177)
        n=(n^(n>>13)) &* 1274126177
        return Double((n^(n>>16))&0xffff)/65535
    }
    var bursts:[Burst] {
        var list=[Burst]()
        func add(_ time:Double,_ x:Double,_ y:Double,_ reach:Double,_ kind:Int,_ tone:Int) {
            list.append(Burst(time:time,x:x,y:y,reach:reach,kind:kind,tone:tone,seed:list.count+1))
        }
        add(0.85,250,560,330,0,0);add(1.45,840,760,300,1,1);add(2.05,520,430,360,2,0);add(2.75,220,900,270,0,2);add(3.1,880,520,280,0,4)
        // Beside the frame, not behind it.
        var t=Self.opening+1.2,side=0
        while photos>0 && t<finale-0.9 {
            add(t,side%2==0 ? 96:984,560+430*Self.noise(side,5),240,side%3,[2,0,3,4,1][side%5])
            t+=1.25;side+=1
        }
        let f=finale
        add(f+0.7,180,820,330,1,0);add(f+1.15,900,640,340,0,1);add(f+1.7,540,300,380,2,0);add(f+2.25,170,480,310,0,3)
        add(f+2.55,920,900,310,0,2);add(f+3.1,330,250,330,1,4);add(f+3.5,790,300,360,2,0);add(f+4.0,130,700,300,0,1);add(f+4.3,950,560,320,1,5)
        return list
    }
    /// A soft streak of light: middle, half of its length as a vector, the glow around that line, colour in linear light.
    struct Spark {
        var x:Double,y:Double,dx:Double,dy:Double,wide:Double
        var r:Double,g:Double,b:Double
    }
    private static func spark(_ x:Double,_ y:Double,_ dx:Double,_ dy:Double,_ wide:Double,_ c:(Double,Double,Double),_ light:Double)->Spark {
        Spark(x:x,y:y,dx:dx,dy:dy,wide:wide,r:c.0*c.0*light,g:c.1*c.1*light,b:c.2*c.2*light)
    }
    func fireworks(_ t:Double)->[Spark] {Self.sparks(bursts,t)}
    static func sparks(_ bursts:[Burst],_ t:Double)->[Spark] {
        var out=[Spark]()
        for b in bursts {
            let u=t-b.time,tone=Self.tones[b.tone]
            if u<0 && u > -Burst.rise {
                // The shell climbs on a wavering tail.
                let k=1+u/Burst.rise,up=1-pow(1-k,2.2)
                for j in 0..<9 {
                    let q=max(0,up-Double(j)*0.022)
                    let y=1500+(b.y-1500)*q
                    out.append(Self.spark(b.x+7*sin(y*0.02+Double(b.seed)),y,0,12,7-0.55*Double(j),(1,0.82,0.5),0.75*pow(0.72,Double(j))))
                }
            }
            let life=b.kind==2 ? 2.5:1.75
            guard u>=0,u<life else{continue}
            if u<0.45 {
                let f=1-u/0.45
                out.append(Self.spark(b.x,b.y,0,0,b.reach*1.25,tone,0.42*f*f))
                out.append(Self.spark(b.x,b.y,0,0,110,(1,1,1),1.2*f*f))
            }
            let count=b.kind==1 ? 72:b.kind==2 ? 84:120
            // Air slows the stars down, then they sink.
            func place(_ i:Int,_ s:Double)->(Double,Double) {
                let go=1-exp(-3.1*s)
                let a:Double,far:Double
                if b.kind==1 {
                    a=Double(i%36)/36*2*Double.pi+Double(i/36)*0.087
                    far=i<36 ? 1:0.6
                } else {
                    a=2*Double.pi*Self.noise(i,b.seed)
                    far=pow(Self.noise(i,b.seed+31),0.42)
                }
                let sink=(b.kind==2 ? 150.0:86)*s*s
                return (b.x+cos(a)*far*b.reach*go,b.y+sin(a)*far*b.reach*go+sink)
            }
            let fade=pow(1-u/life,b.kind==2 ? 1.1:1.5)
            for i in 0..<count {
                let p=place(i,u),q=place(i,max(0,u-(b.kind==2 ? 0.16:0.085)))
                let blink=u>life*0.45 ? 0.45+0.55*Self.noise(i,Int(t*18)):1
                var c=tone
                if b.kind != 2 && i%4==0 {c=Self.tones[(b.tone+5)%6]}
                let heat=max(0,1-u*4)
                c=(c.0+(1-c.0)*heat,c.1+(1-c.1)*heat,c.2+(1-c.2)*heat)
                out.append(Self.spark((p.0+q.0)/2,(p.1+q.1)/2,(p.0-q.0)/2,(p.1-q.1)/2,8+3*heat,c,2.3*fade*blink))
                if b.kind==2 && u>0.12 {
                    let r=place(i,max(0,u-0.34))
                    out.append(Self.spark((q.0+r.0)/2,(q.1+r.1)/2,(q.0-r.0)/2,(q.1-r.1)/2,5,c,0.9*fade))
                }
            }
        }
        return out
    }
    /// Small stars running over the gold letters.
    func glitter(_ t:Double)->[Spark] {
        let p=title(t)
        guard p.alpha>0.5 else{return []}
        return (0..<9).flatMap{i->[Spark] in
            let cycle=t*0.62+Double(i)*0.37
            let u=cycle-floor(cycle),n=Int(floor(cycle))
            let light=pow(sin(Double.pi*u),3)
            guard light>0.03 else{return []}
            let x=p.x+(Self.noise(i,n)-0.5)*860*p.scale,y=p.y+(Self.noise(i+50,n)-0.5)*330*p.scale
            let c=(1.0,0.93,0.72)
            return [Self.spark(x,y,0,44*light,6,c,light),Self.spark(x,y,44*light,0,6,c,light),Self.spark(x,y,0,0,30,c,0.8*light)]
        }
    }
    /// A falling petal: place, size, turn on the page, and how far it is tipped away.
    struct Petal {
        var x:Double,y:Double,size:Double,turn:Double,tip:Double,alpha:Double
    }
    static let petals=30
    func petal(_ i:Int,_ t:Double)->Petal {
        let speed=0.075+0.055*Self.noise(i,1)
        let fall=t*speed+Self.noise(i,2)
        let u=fall-floor(fall),n=Int(floor(fall))
        let lane=Self.noise(i,n+10)
        let near=0.55+0.75*Self.noise(i,3)
        let sway:Double=2.1*t*(0.5+0.4*Self.noise(i,4))+Double(i)
        let swing:Double=sin(sway)
        let drift:Double=70*swing-90*u
        let x:Double=1200*lane-60+drift
        let y:Double = -70+2060*u
        let turn:Double=t*(0.6+Self.noise(i,5))+Double(i)
        let tip:Double=t*(1.1+1.3*Self.noise(i,6))+Double(i)*1.7
        return Petal(x:x,y:y,size:42*near,turn:turn,tip:tip,alpha:min(1,(1-u)*7))
    }

    // MARK: Companions
    /// Commands for the pets as (second, pet slot, action); actions are those of PawMotion.
    func cues(_ count:Int)->[(time:Double,slot:Int,action:Int)] {
        var list=[(time:Double,slot:Int,action:Int)]()
        for s in 0..<count {
            let late=0.16*Double(s)
            list.append((finale+0.35+late,s,6))
            list.append((finale+3.3+late,s,5))
            list.append((finale+4.4+late,s,5))
        }
        return list.sorted{$0.time<$1.time}
    }
}

/// Lunar New Year music made in code: zither, drum and cymbal, with a boom for every firework.
extension FilmMusic {
    /// (step of the scale, beats). An own melody in the five-note scale, sixteen bars of two.
    private static let tune:[(Int?,Double)]=[
        (5,0.5),(5,0.5),(7,0.5),(8,0.5),(9,1),(8,0.5),(7,0.5),(5,0.5),(7,0.5),(4,0.5),(3,0.5),(5,1.5),(nil,0.5),
        (8,0.5),(8,0.5),(9,0.5),(10,0.5),(12,1),(10,0.5),(9,0.5),(8,0.5),(9,0.5),(7,0.5),(5,0.5),(7,1.5),(nil,0.5),
        (10,0.5),(12,0.5),(10,0.5),(9,0.5),(8,1),(9,0.5),(10,0.5),(9,0.5),(8,0.5),(7,0.5),(5,0.5),(8,1.5),(nil,0.5),
        (7,0.5),(8,0.5),(7,0.5),(5,0.5),(4,0.5),(5,0.5),(7,0.5),(8,0.5),(7,0.5),(5,0.5),(4,0.5),(7,0.5),(5,1.5),(nil,0.5)]
    private static let roots=[0,0,-2,0,3,-1,2,2,0,3,-1,3,0,-1,2,0]
    private static func drum(_ time:Double,_ force:Float,low:Double,into mix:inout [Float]) {
        let start=Int(time*Double(rate)),count=Int(0.42*Double(rate))
        guard start>=0 else{return}
        var phase=0.0
        for n in 0..<count where start+n<mix.count {
            let s=Double(n)/Double(rate)
            phase+=2*Double.pi*(low+low*1.3*exp(-s*34))/Double(rate)
            mix[start+n]+=Float((sin(phase)+0.35*sin(phase*1.59)*exp(-s*26))*exp(-s*10.5)*min(1,s*900))*force
        }
    }
    private static func hiss(_ time:Double,_ force:Float,_ length:Double,bright:Float,into mix:inout [Float],_ seed:UInt64) {
        let start=Int(time*Double(rate)),count=Int(length*Double(rate))
        guard start>=0 else{return}
        var s=seed &* 0x9E37_79B9_7F4A_7C15 | 1,last:Float=0
        for n in 0..<count where start+n<mix.count {
            s^=s<<13;s^=s>>7;s^=s<<17
            let unit:Double=Double(s>>11)/9_007_199_254_740_992
            let white=Float(2*unit-1)
            last+=(white-last)*0.35
            let tone=(white-last)*bright+last*(1-bright)
            mix[start+n]+=tone*force*Float(exp(-Double(n)/Double(rate)*4.6/length))*min(1,Float(n)/40)
        }
    }
    static func festive(seconds:Double,bursts:[(time:Double,size:Double)])->[Float] {
        var mix=[Float](repeating:0,count:max(0,Int(seconds*Double(rate))))
        guard seconds>1,!mix.isEmpty else{return mix}
        var noise=Noise(seed:20270206)
        let beat=60/126.0,start=0.12
        // The last note rings for two seconds.
        let end=seconds-2.1
        var t=start,i=0
        while t<end {
            let (step,beats)=tune[i%tune.count]
            if let step=step {
                pluck(step,t,0.50,into:&mix,&noise)
                pluck(step+5,t+0.006,0.17,into:&mix,&noise)
                if beats>=1 {
                    // Long notes are held by a tremolo.
                    for k in 1..<Int(beats*4) where t+Double(k)*beat/4<end {pluck(step,t+Double(k)*beat/4,0.20,into:&mix,&noise)}
                }
            }
            t+=beats*beat;i+=1
        }
        var bar=0
        while start+Double(bar)*2*beat<end-0.2 {
            let at=start+Double(bar)*2*beat
            pluck(roots[bar%16]-5,at,0.52,into:&mix,&noise)
            pluck(roots[bar%16],at+beat,0.28,into:&mix,&noise)
            // Tùng, tùng, cắc, tùng, cắc.
            for (place,kind) in [(0.0,0),(0.75,0),(1.0,1),(1.25,0),(1.5,1),(1.75,1)] where bar>0 || place>=1 {
                let when=at+place*beat
                if kind==0 {drum(when,place==0 ? 0.62:0.40,low:72,into:&mix)}
                else {hiss(when,0.16,0.05,bright:0.75,into:&mix,UInt64(bar*8+Int(place*4)+3))}
            }
            if bar%2==1 {hiss(at+beat,0.13,0.55,bright:1,into:&mix,UInt64(bar+900))}
            bar+=1
        }
        for k in 0..<8 {drum(end-0.62+pow(Double(k)/8,0.8)*0.6,0.20+0.04*Float(k),low:80,into:&mix)}
        for (k,step) in [-5,0,3,5,8,10].enumerated() {pluck(step,end+Double(k)*0.03,0.48,into:&mix,&noise)}
        drum(end,0.75,low:62,into:&mix)
        hiss(end,0.22,1.4,bright:1,into:&mix,77)
        for (k,b) in bursts.enumerated() {
            let force=Float(b.size)
            drum(b.time,0.50*force,low:40,into:&mix)
            hiss(b.time,0.16*force,0.55,bright:0.1,into:&mix,UInt64(k+300))
            for j in 0..<14 {
                hiss(b.time+0.35+Double(j)*0.05+0.03*noise.next(),0.045*force*Float(1-Double(j)/16),0.02,bright:0.9,into:&mix,UInt64(k*20+j+5000))
            }
        }
        for (delay,amount) in [(0.127,Float(0.20)),(0.203,Float(0.13))] {
            let d=Int(delay*Double(rate))
            if d<mix.count {for i in d..<mix.count {mix[i]+=mix[i-d]*amount}}
        }
        // Rounds off the drum peaks so that the melody stays loud.
        mix=mix.map{tanhf($0*1.15)}
        mix=level(mix,to:0.86)
        let tail=min(mix.count,Int(0.5*Double(rate)))
        for i in 0..<tail {mix[mix.count-1-i]*=Float(i)/Float(max(1,tail))}
        return mix
    }
}
