import SwiftUI

/// A picture that iOS turns every second by itself: no app, no background work, no reloads.
/// It rests on the dimmed screen, with Reduce Motion, and when the user switches it off.
struct LivePicture:View {
    let film:LockFilm
    let side:CGFloat
    let clock:Date
    var moves=true
    var shift=0.0
    @Environment(\.isLuminanceReduced) private var dim
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body:some View {
        if UIFont(name:film.font,size:12) != nil {
            Group {
                if moves && !dim && !reduced {Text(timerInterval:clock...LockFilm.goal(clock,shift),countsDown:true,showsHours:false)}
                else {Text(verbatim:"0")}
            }
            .font(.custom(film.font,fixedSize:side))
            .environment(\.locale,Locale(identifier:"en_US_POSIX")).environment(\.layoutDirection,.leftToRight)
            .lineLimit(1).minimumScaleFactor(1).multilineTextAlignment(.trailing)
            .frame(width:side*film.wide*8,height:side,alignment:.trailing)
            .frame(width:side*film.wide,height:side,alignment:.trailing)
            .clipped().accessibilityHidden(true)
        }
    }
}
/// Petals, stars, rain or fireflies behind the words. Three layers turn at different moments, so that something moves all the time.
struct LiveAir:View {
    let film:LockFilm
    let size:CGSize
    let clock:Date
    var body:some View {
        let side=max(size.height,size.width/film.wide)
        ZStack {
            LivePicture(film:film,side:side,clock:clock)
            LivePicture(film:film,side:side,clock:clock,shift:3.34).scaleEffect(x:-1)
            LivePicture(film:film,side:side*0.8,clock:clock,shift:6.67).opacity(0.7)
        }.frame(width:size.width,height:size.height).clipped()
            .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.2),.init(color:.black,location:0.8),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
    }
}
