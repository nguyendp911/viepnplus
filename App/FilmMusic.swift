import Foundation

/// A quiet đàn tranh piece made in code, so the app carries no recording and needs no licence.
/// Strings use the Karplus-Strong method: a burst of noise circling in a delay line.
enum FilmMusic {
    static let rate=44_100
    /// Notes above the root in a five-note scale.
    private static let scale=[0,2,4,7,9]
    private static func pitch(_ step:Int)->Double {
        let octave=Int((Double(step)/5).rounded(.down))
        return 196*pow(2,Double(scale[step-octave*5]+12*octave)/12)
    }
    private struct Noise {
        var seed:UInt64
        mutating func next()->Double {
            seed^=seed<<13;seed^=seed>>7;seed^=seed<<17
            return Double(seed>>11)/Double(1<<53)
        }
    }
    private static func pluck(_ step:Int,_ time:Double,_ force:Float,into mix:inout [Float],_ noise:inout Noise) {
        let start=Int(time*Double(rate))
        guard start<mix.count else{return}
        let period=Double(rate)/pitch(step)
        let size=max(2,Int(period))
        let bend=Float(period-Double(size))
        var line=(0..<size).map{_ in Float(noise.next()*2-1)}
        // Softening the burst removes the harsh edge of a real pick.
        for _ in 0..<2 {for i in 1..<size {line[i]=(line[i]+line[i-1])*0.5}}
        let length=min(mix.count-start,Int(Double(rate)*3.2))
        var at=0,last:Float=0
        for n in 0..<length {
            let after=at+1==size ? 0:at+1
            let value=line[at]
            // Reading between two samples keeps the high strings in tune.
            let smooth=(value*(1-bend*0.5)+line[after]*(1+bend*0.5))*0.5
            line[at]=smooth*0.9972
            last+=(value-last)*0.55
            let release=min(1,Float(length-n)/2200)
            mix[start+n]+=last*force*release
            at=after
        }
    }
    static func render(seconds:Double,seed:UInt64=8)->[Float] {
        var mix=[Float](repeating:0,count:max(0,Int(seconds*Double(rate))))
        guard !mix.isEmpty else{return mix}
        var noise=Noise(seed:seed &* 0x9E37_79B9_7F4A_7C15 | 1)
        let beat=0.46
        var step=5,bar=0
        while Double(bar)*beat*8<seconds {
            let t=Double(bar)*beat*8
            pluck([-5,-2,-4,-5][bar%4],t,0.62,into:&mix,&noise)
            pluck([0,3,1,0][bar%4],t+beat*4,0.38,into:&mix,&noise)
            if bar%4==0 {
                // The rising sweep that opens a đàn tranh phrase.
                for i in 0..<8 {pluck(i,t+Double(i)*0.055,0.20+0.025*Float(i),into:&mix,&noise)}
            }
            for n in 1..<8 where n%2==0 || noise.next()<0.42 {
                step=min(12,max(3,step+Int(noise.next()*5)-2))
                if bar%4==3 && n==6 {step=5}
                pluck(step,t+Double(n)*beat+noise.next()*0.012,0.40+0.16*Float(noise.next()),into:&mix,&noise)
            }
            bar+=1
        }
        // Two short echoes give the dry strings a room.
        for (delay,amount) in [(0.137,Float(0.24)),(0.211,Float(0.17))] {
            let d=Int(delay*Double(rate))
            if d<mix.count {for i in d..<mix.count {mix[i]+=mix[i-d]*amount}}
        }
        return level(mix,to:0.72)
    }
    static func level(_ samples:[Float],to peak:Float)->[Float] {
        let top=samples.reduce(Float(0)){max($0,abs($1))}
        guard top>0.0005 else{return samples}
        return samples.map{$0*peak/top}
    }
    /// Voice in front, music behind it, both fading at the end of the film.
    static func blend(seconds:Double,voice:[Float]?,music:Bool)->[Float] {
        let count=max(0,Int(seconds*Double(rate)))
        var out=music ? render(seconds:seconds):[Float](repeating:0,count:count)
        if let voice=voice {
            let clear=level(voice,to:0.82)
            for i in out.indices {out[i]=out[i]*0.20+(i<clear.count ? clear[i]:0)}
        }
        let tail=min(count,Int(1.6*Double(rate)))
        for i in 0..<tail {out[count-1-i]*=Float(i)/Float(max(1,tail))}
        return out.map{min(0.98,max(-0.98,$0))}
    }
    /// Scenes stretch from 2 to 6 seconds so that a story can be heard to the end.
    static func pace(scenes:Int,voice:Double?)->Int {
        guard scenes>0,let voice=voice else{return 2}
        return min(6,max(2,Int(((voice+1)/Double(scenes)).rounded(.up))))
    }
}
