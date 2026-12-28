import SwiftUI

/// The running countdown on the lock screen.
struct LiveCountdown:View {
    let title:String
    let begin:Date
    let end:Date
    let over:Bool
    private var clock:String {String(format:"%d:%02d",vn.component(.hour,from:end),vn.component(.minute,from:end))}
    static let base=Color(red:0.035,green:0.125,blue:0.12)
    var body:some View {
        VStack(spacing:13) {
            HStack(spacing:12) {
                ZStack {
                    RoundedRectangle(cornerRadius:12,style:.continuous).fill(LinearGradient(colors:[Color(red:0.07,green:0.46,blue:0.39),Color(red:0.03,green:0.27,blue:0.24)],startPoint:.top,endPoint:.bottom))
                    Image(systemName:over ? "bell.badge.fill":"calendar.badge.clock").font(.system(size:20,weight:.semibold)).foregroundStyle(Sheen.gold)
                }.frame(width:44,height:44)
                VStack(alignment:.leading,spacing:2) {
                    Text(title).font(.system(size:17,weight:.bold)).lineLimit(2).minimumScaleFactor(0.8)
                    Text("Bắt đầu lúc "+clock).font(.system(size:13,weight:.medium)).opacity(0.78)
                }.frame(maxWidth:.infinity,alignment:.leading)
                if over {Text("Đến giờ").font(.system(size:21,weight:.bold,design:.rounded)).foregroundStyle(Sheen.gold)}
                else {
                    Text(timerInterval:begin...max(begin,end),countsDown:true).font(.system(size:27,weight:.bold,design:.rounded)).monospacedDigit()
                        .multilineTextAlignment(.trailing).foregroundStyle(Sheen.gold).frame(width:end.timeIntervalSince(begin)<3600 ? 82:108,alignment:.trailing).minimumScaleFactor(0.7).lineLimit(1)
                }
            }
            LiveBar(begin:begin,end:end,over:over).frame(height:7)
            HStack {
                Text(over ? "Mở ViePN Plus để đánh dấu xong":"Đếm ngược trực tiếp")
                Spacer()
                Text("Âm "+Day(end).lunar+" · "+Day(end).name)
            }.font(.system(size:12,weight:.semibold)).opacity(0.72).lineLimit(1)
        }.foregroundStyle(.white).padding(.horizontal,17).padding(.vertical,15)
    }
}
/// A bar that iOS moves by itself, without the app running.
struct LiveBar:View {
    let begin:Date
    let end:Date
    let over:Bool
    var body:some View {
        if over {Capsule().fill(Sheen.gold)}
        else {
            ProgressView(timerInterval:begin...max(begin,end),countsDown:false) {EmptyView()} currentValueLabel:{EmptyView()}
                .progressViewStyle(.linear).tint(Sheen.gold)
        }
    }
}
