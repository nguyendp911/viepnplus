import SwiftUI

struct PhaseGlobe:View {
    let day:Day
    var phase:Double {
        let length = Almanac.shared.months[day.row+1][0]-day.month[0]
        return 2*Double.pi*Double(day.ld-1)/Double(max(length,1))
    }
    var body:some View {
        Canvas { context,size in
            let n=94
            let w=min(size.width,size.height)/CGFloat(n)
            let sx=sin(phase),sz = -cos(phase)
            for y in 0..<n {
                let b=Double(y)/47-1
                for x in 0..<n {
                    let a=Double(x)/47-1
                    let q=1-a*a-b*b
                    guard q>0 else{continue}
                    let z=sqrt(q)
                    let dust=0.05*sin(19*a+11*b)*cos(23*b)+0.04*sin(9*a-15*b)
                    let l=min(1.0,0.073+max(0,a*sx+z*sz)*(0.9+dust))
                    context.fill(Path(CGRect(x:CGFloat(x)*w,y:CGFloat(y)*w,width:w+0.35,height:w+0.35)),with:.color(Color(red:l,green:l*0.96,blue:l*0.86+0.07)))
                }
            }
        }.aspectRatio(1,contentMode:.fit).accessibilityLabel("Pha trăng ước tính theo tháng âm")
    }
}
