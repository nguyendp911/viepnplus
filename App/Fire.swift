import SwiftUI
import UIKit

/// Real-looking fire from scrolling value noise. Small images are computed on the CPU and stretched smoothly.
enum Fire {
    typealias Stop=(at:Double,r:Double,g:Double,b:Double)
    static let blaze:[Stop]=[(0.10,0.60,0.05,0.01),(0.36,1,0.27,0.04),(0.62,1,0.62,0.12),(0.85,1,0.88,0.42),(1,1,0.98,0.82)]
    /// Colours of the four companion auras, in the order of AuraLook.names.
    static let auras:[[Stop]]=[
        blaze,
        [(0.08,0.50,0.02,0.03),(0.36,1,0.20,0.08),(0.66,1,0.52,0.20),(1,1,0.93,0.70)],
        [(0.08,0.55,0.16,0),(0.36,1,0.48,0.05),(0.66,1,0.75,0.22),(1,1,0.97,0.78)],
        [(0.08,0,0.25,0.14),(0.36,0.05,0.72,0.38),(0.66,0.36,0.95,0.58),(1,0.90,1,0.88)],
        [(0.08,0.03,0.08,0.50),(0.36,0.10,0.42,1),(0.66,0.35,0.75,1),(1,0.90,0.98,1)]]

    private static func hash(_ x:Int,_ y:Int)->Double {
        var n=UInt32(truncatingIfNeeded:x &* 374761393 &+ y &* 668265263)
        n=(n^(n>>13)) &* 1274126177
        return Double((n^(n>>16))&0xffff)/65535
    }
    /// `period` makes the noise repeat along y, so that a flip-book can loop without a jump.
    private static func noise(_ x:Double,_ y:Double,_ period:Int)->Double {
        let bx=floor(x),by=floor(y)
        var fx=x-bx,fy=y-by
        fx=fx*fx*(3-2*fx)
        fy=fy*fy*(3-2*fy)
        let ix=Int(bx)
        var top=Int(by),low=top+1
        if period>0 {
            top=((top%period)+period)%period
            low=((low%period)+period)%period
        }
        let a=hash(ix,top)*(1-fx)+hash(ix+1,top)*fx
        let b=hash(ix,low)*(1-fx)+hash(ix+1,low)*fx
        return a*(1-fy)+b*fy
    }
    private static func turbulence(_ x:Double,_ y:Double,_ period:Int=0)->Double {
        let a=0.55*noise(x,y,period)
        let b=0.29*noise(2*x+5.2,2*y+1,2*period)
        let c=0.16*noise(4*x+9.1,4*y+7,4*period)
        return a+b+c
    }
    private static func step(_ a:Double,_ b:Double,_ x:Double)->Double {
        let t=min(1,max(0,(x-a)/(b-a)))
        return t*t*(3-2*t)
    }
    /// 256 premultiplied colours, from cold to white-hot.
    private static func table(_ stops:[Stop],_ low:Double,_ high:Double)->[UInt8] {
        var bytes=[UInt8](repeating:0,count:1024)
        for i in 0..<256 {
            let heat=Double(i)/255
            var c=(stops[0].r,stops[0].g,stops[0].b)
            for k in 1..<stops.count where heat>stops[k-1].at {
                let p=stops[k-1],q=stops[k]
                let u=min(1,(heat-p.at)/(q.at-p.at))
                c=(p.r+(q.r-p.r)*u,p.g+(q.g-p.g)*u,p.b+(q.b-p.b)*u)
            }
            let alpha=step(low,high,heat)
            bytes[4*i]=UInt8(255*c.0*alpha)
            bytes[4*i+1]=UInt8(255*c.1*alpha)
            bytes[4*i+2]=UInt8(255*c.2*alpha)
            bytes[4*i+3]=UInt8(255*alpha)
        }
        return bytes
    }
    private static func image(_ pixels:[UInt8],_ w:Int,_ h:Int)->CGImage? {
        guard let provider=CGDataProvider(data:Data(pixels) as CFData) else{return nil}
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:4*w,space:CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }

    private static let warm=table(blaze,0.04,0.42)
    /// A bed of flames that is low on the left, under the text, and tall on the right.
    static func bed(power:Double,time t:Double)->CGImage? {
        let w=150,h=50
        var pixels=[UInt8](repeating:0,count:4*w*h)
        for i in 0..<w {
            let u=(Double(i)+0.5)/Double(w)
            let top=(0.34+0.58*power)*(0.42+0.58*step(0.05,0.85,u))
            for j in 0..<h {
                let v=1-(Double(j)+0.5)/Double(h)
                let rise=v/top
                guard rise<2 else{continue}
                let warp=2.1*v*(noise(u*6,v*2-t*1.3,0)-0.5)
                let n=turbulence(u*13+warp,v*2.6-t*1.75)-0.5
                let heat=(1.02-1.25*rise+n*1.9*(0.35+1.1*min(rise,1.2)))*(1-step(0.8,1,v))
                let level=Int(255*min(1,max(0,heat)))
                let p=4*(j*w+i)
                for k in 0..<4 {pixels[p+k]=warm[4*level+k]}
            }
        }
        return image(pixels,w,h)
    }

    static let grid=4
    private static var sheets=[Int:UIImage]()
    /// Sixteen frames of one tongue of flame, four by four, looping.
    static func sheet(_ element:Int)->UIImage? {
        if let ready=sheets[element] {return ready}
        guard auras.indices.contains(element) else{return nil}
        let w=72,h=108,side=grid,period=3
        let colours=table(auras[element],0.03,0.55)
        var pixels=[UInt8](repeating:0,count:4*w*h*side*side)
        for frame in 0..<side*side {
            let s=Double(frame)/Double(side*side)
            let left=(frame%side)*w,above=(frame/side)*h
            for j in 0..<h {
                let v=1-(Double(j)+0.5)/Double(h)
                let y=v*2.6-s*Double(period)
                let sway=0.26*v*sin(2*Double.pi*s+v*2.4)+0.44*v*(noise(3.5,y,period)-0.5)
                let width=0.74*pow(1-v,0.7)*step(-0.10,0.26,v)+0.05
                let ends=step(0,0.16,v)*(1-step(0.84,0.99,v))
                for i in 0..<w {
                    let x=((Double(i)+0.5)/Double(w)-0.5)*2
                    let off=(x-sway)/width
                    let body=max(-1.5,1-off*off)
                    let n=turbulence(x*2.7+7,y,period)-0.5
                    let heat=min(1,max(0,0.16+body*0.62+n*2*(0.30+0.8*v)-v*0.30))*ends*(1-step(0.72,0.98,abs(x)))
                    let level=Int(255*heat)
                    let p=4*((above+j)*w*side+left+i)
                    for k in 0..<4 {pixels[p+k]=colours[4*level+k]}
                }
            }
        }
        guard let picture=image(pixels,w*side,h*side) else{return nil}
        let result=UIImage(cgImage:picture)
        sheets[element]=result
        return result
    }
}
