import SwiftUI

struct MemoryCanopy:View {
    let care:TreeCare
    let today:Int
    let motion:Bool
    let action:(Int)->Void
    @State private var recent:Int?
    @State private var rules=false
    private static let positions:[(CGFloat,CGFloat)]=[
        (0.49,0.19),(0.22,0.36),(0.76,0.32),(0.37,0.4),(0.88,0.46),(0.62,0.1),
        (0.11,0.45),(0.33,0.21),(0.63,0.41),(0.53,0.31),(0.71,0.21),(0.29,0.47),
        (0.45,0.09),(0.83,0.37),(0.22,0.25),(0.59,0.22),(0.75,0.46),(0.41,0.29),
        (0.14,0.35),(0.54,0.07),(0.31,0.32),(0.69,0.34),(0.39,0.15),(0.19,0.48),
        (0.92,0.39),(0.64,0.28),(0.47,0.36),(0.81,0.27),(0.07,0.4),(0.69,0.14)
    ]
    private var tree:some View {
        ZStack {
            Image("MemoryTree").resizable().scaledToFit()
            ForEach(0..<min(care.blooms,Self.positions.count),id:\.self){ i in
                let p=Self.positions[i]
                Image(TreeCare.flowers[i%care.species]).resizable().scaledToFit()
                    .frame(width:i<10 ? 20:14,height:i<10 ? 20:14)
                    .rotationEffect(.degrees(Double(i*47)))
                    .position(x:p.0*164,y:p.1*164)
                    .transition(motion ? .scale.combined(with:.opacity):.identity)
            }
            if !care.done(2,on:today) {
                Image("FallenLeaves").resizable().scaledToFit().frame(width:36).offset(x:42,y:65)
            }
            if let recent=recent,recent != 2 {
                Image(TreeCare.tools[recent]).resizable().scaledToFit().frame(width:50)
                    .rotationEffect(.degrees(recent==0 ? 28:0)).offset(x:-50,y:42)
                    .transition(motion ? .scale.combined(with:.opacity):.identity)
            }
        }.frame(width:164,height:164).accessibilityHidden(true)
    }
    private func taskButton(_ i:Int)->some View {
        let done=care.done(i,on:today)
        return Button {
            withAnimation(motion ? .spring(duration:0.5):nil){
                recent=i
                action(i)
            }
        } label:{
            VStack(spacing:3) {
                Image(TreeCare.tools[i]).resizable().scaledToFit().frame(width:36,height:34)
                    .overlay(alignment:.topTrailing){
                        if done {Image(systemName:"checkmark.circle.fill").foregroundStyle(.white,pine).offset(x:9,y:-4)}
                    }
                Text(TreeCare.names[i]).font(.caption.bold()).minimumScaleFactor(0.75)
            }.frame(maxWidth:.infinity).padding(.vertical,7)
            .background(done ? pine.opacity(0.11):Color.white.opacity(0.85),in:RoundedRectangle(cornerRadius:14))
        }.buttonStyle(.plain).disabled(done)
        .accessibilityValue(done ? "Đã xong":"Chưa làm").accessibilityIdentifier("tree.task.\(i)")
    }
    var body:some View {
        VStack(spacing:6) {
            HStack(spacing:6) {
                tree
                VStack(alignment:.leading,spacing:7) {
                    Button {rules=true} label:{Label("Cây kỷ niệm",systemImage:"info.circle").font(.subheadline.bold())}
                    Text("\(care.blooms) hoa").font(.system(.title2,design:.serif).bold())
                    Text("\(care.days) ngày ghé thăm").font(.caption)
                    ProgressView(value:Double(care.completed(today)),total:3).tint(pine)
                    Text(care.completed(today)==3 ? "Đã nhận hoa thưởng" : "Chăm cây \(care.completed(today))/3 · +1 hoa").font(.caption.bold())
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            HStack { ForEach(0..<3,id:\.self){i in taskButton(i)} }
        }.padding(10).foregroundStyle(pine)
        .background(LinearGradient(colors:[Color(red:0.98,green:0.95,blue:0.83),Color(red:0.82,green:0.92,blue:0.82)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
        .task(id:recent){
            guard recent != nil else{return}
            do {try await Task.sleep(for:.seconds(1.6))} catch{return}
            withAnimation(motion ? .easeOut:nil){recent=nil}
        }
        .alert("Cây kỷ niệm",isPresented:$rules){
            Button("Đã hiểu"){}
        }message:{
            Text("Mỗi ngày ghé Timeline nhận 1 hoa. Hoàn thành cả 3 việc trong ngày nhận thêm 1 hoa. Cứ 3 ngày ghé thăm mở thêm một loại hoa, tối đa 6 loại. Không cần liên tiếp. Nhiệm vụ làm mới lúc 0 giờ Việt Nam. Tán cây hiển thị tối đa 30 hoa, hoa tiếp tục nở trên các nhánh ảnh.")
        }
    }
}
