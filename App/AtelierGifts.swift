import SwiftUI

private struct GiftExport:Identifiable {
    let id=UUID()
    let image:UIImage
}
private struct ArtworkShare:UIViewControllerRepresentable {
    let image:UIImage
    func makeUIViewController(context:Context)->UIActivityViewController {
        UIActivityViewController(activityItems:[image],applicationActivities:nil)
    }
    func updateUIViewController(_ vc:UIActivityViewController,context:Context){}
}
private struct SeasonalWallpaper:View {
    let index:Int
    let day:Day
    var body:some View {
        ZStack {
            let color=AtelierCard.tint[[2,0,3,6][index]]
            LinearGradient(colors:[color,.black],startPoint:.topLeading,endPoint:.bottomTrailing)
            RadialGradient(colors:[.white.opacity(0.27),.clear],center:UnitPoint(x:0.52,y:0.54),startRadius:0,endRadius:240)
            VStack(spacing:15){
                Spacer()
                AtelierPrint(name:AtelierStyle.art[index]).frame(width:325,height:325)
                    .shadow(color:.black.opacity(0.42),radius:18,y:19)
                Text(["Đào xuân","Sen hạ","Lúa thu","Sương đông"][index]).font(titleFace(35)).foregroundStyle(.white)
                Text("V I Ệ T   N A M").font(.caption.bold()).foregroundStyle(wheat)
                Spacer().frame(height:171)
            }
        }.frame(width:430,height:932)
    }
}

struct AtelierGifts:View {
    @EnvironmentObject private var book:Book
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var rewards=AtelierStore.read().rewards
    @State private var today=Day.today
    @State private var prize:Int?
    @State private var share:GiftExport?
    @State private var note=""
    @State private var outfit=AtelierStore.read().style.outfit
    private var claimed:Bool {rewards.claimDay==today.id}
    private func refresh(){
        today = .today
        AtelierSync.agenda(book.events)
        rewards=AtelierStore.read().rewards
        prize=claimed ? rewards.current:nil
    }
    private func claim(){
        let day=Day.today
        var gift:Int?
        AtelierStore.edit([.reward]){data in gift=data.rewards.claim(day.id)}
        withAnimation(reduce ? nil:.spring(duration:0.55)) {
            refresh()
            prize=gift ?? rewards.current
        }
        note=gift==nil ? "Hôm nay bạn đã mở hộp rồi.":"Quà đã được lưu vào bộ sưu tập."
    }
    private func use(_ i:Int) {
        guard i<rewards.boxes else{return}
        if let index=[0,3,6].firstIndex(of:i) {
            outfit=index+1
            AtelierCostume.wear(outfit)
            note="Đã mặc "+AtelierRewards.gifts[i].lowercased()+" trong phòng thú cưng."
        } else if let index=[2,5,8,10].firstIndex(of:i) {
            let renderer=ImageRenderer(content:SeasonalWallpaper(index:index,day:today))
            renderer.scale=3
            if let image=renderer.uiImage {share=GiftExport(image:image)}
            else {note="Chưa xuất được ảnh. Vui lòng thử lại."}
        } else if let image=UIImage(named:AtelierRewards.icons[i]) {
            share=GiftExport(image:image)
        }
    }
    private var hero:some View {
        VStack(spacing:10) {
            PrintMark(prize.map{AtelierRewards.icons[$0]} ?? "AtGift",143)
                .id(prize).transition(.scale(scale:0.34).combined(with:.opacity))
            Text(prize.map{AtelierRewards.gifts[$0]} ?? "Một món quà đợi bạn").font(titleFace(23))
            Text("Chuỗi \(rewards.streak) ngày · Kỷ lục \(rewards.longest) ngày").font(.subheadline)
            if let i=prize {
                Button([0,3,6].contains(i) ? "Mặc cho pet":"Lưu hoặc chia sẻ"){use(i)}
                    .buttonStyle(.borderedProminent).tint(wheat).foregroundStyle(pine)
                Text("Hộp mới mở lúc 0 giờ Việt Nam.").font(.caption)
            } else {
                Button("Mở quà hôm nay",action:claim).buttonStyle(.borderedProminent).tint(wheat).foregroundStyle(pine)
                    .accessibilityIdentifier("atelier.claim")
            }
        }.foregroundStyle(.white).frame(maxWidth:.infinity).padding()
            .background(LinearGradient(colors:[pine,Color(red:0.03,green:0.14,blue:0.19)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:25))
    }
    private var medals:some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Huy chương · \(rewards.earned.count)/8").font(titleFace(22))
            ForEach(AtelierRewards.goals.indices,id:\.self){i in
                let n=rewards.counts[i],goal=AtelierRewards.goals[i]
                HStack(spacing:12){
                    ZStack {
                        PrintMark("AtMedal",51).saturation(n>=goal ? 1:0).opacity(n>=goal ? 1:0.38)
                        if n<goal {Image(systemName:"lock.fill").foregroundStyle(.primary)}
                    }
                    VStack(alignment:.leading,spacing:5){
                        Text(AtelierRewards.badges[i]).font(.subheadline.bold())
                        ProgressView(value:Double(min(n,goal)),total:Double(goal)).tint(.orange)
                        Text("\(min(n,goal))/\(goal) "+["ngày mở ứng dụng","ngày liên tiếp","ngày liên tiếp","việc hoàn thành","việc hoàn thành","hoa trên cây","tim từ thú cưng","hộp quà"][i]).font(.caption).foregroundStyle(.secondary)
                    }
                    if n>=goal {Image(systemName:"checkmark.seal.fill").foregroundStyle(.green)}
                }.tile(10)
            }
        }
    }
    var body:some View {
        ScrollView{
            VStack(alignment:.leading,spacing:15){
                hero
                if !note.isEmpty {Text(note).font(.footnote).foregroundStyle(.secondary)}
                NavigationLink("Vào phòng thú cưng"){PetRoom()}
                Text("Quà đã mở · \(min(rewards.boxes,12))/12").font(titleFace(22))
                Text("Chạm vào quà để sử dụng. Sau 12 hộp, bộ quà bắt đầu vòng mới.").font(.footnote).foregroundStyle(.secondary)
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:11) {
                    ForEach(AtelierRewards.gifts.indices,id:\.self){i in
                        let unlocked=i<rewards.boxes
                        Button {use(i)} label:{
                            VStack{
                                PrintMark(AtelierRewards.icons[i],61).saturation(unlocked ? 1:0).opacity(unlocked ? 1:0.4)
                                Text(AtelierRewards.gifts[i]).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.73)
                                if !unlocked {Image(systemName:"lock.fill").font(.caption2)}
                            }.frame(maxWidth:.infinity,minHeight:101).tile(6)
                        }.buttonStyle(.plain).disabled(!unlocked)
                    }
                }
                medals
            }.padding()
        }.paper().navigationTitle("Quà và huy chương").navigationBarTitleDisplayMode(.inline)
            .onAppear{refresh()}
            .onReceive(Timer.publish(every:15,on:.main,in:.common).autoconnect()){_ in if Day.today != today {refresh()}}
            .sheet(item:$share){item in ArtworkShare(image:item.image)}
    }
}
enum AtelierCostume {
    @MainActor static func wear(_ number:Int) {
        guard (0...3).contains(number) else{return}
        UserDefaults.standard.set(number,forKey:"atelier.costume")
        AtelierStore.edit([.pet]){$0.style.outfit=number}
    }
}
struct AtelierWardrobe:View {
    @AppStorage("atelier.costume") private var outfit=0
    var body:some View {
        let count=AtelierStore.read().rewards.boxes
        DisclosureGroup("Tủ đồ · "+["Mặc định","Khăn đỏ","Khăn xanh","Khăn tím"][min(3,max(0,outfit))]){
            HStack(spacing:16){
                ForEach(0..<4,id:\.self){i in
                    let unlocked=count >= [0,1,4,7][i]
                    Button {AtelierCostume.wear(i)} label:{
                        Circle().fill([Color.teal,.red,.blue,.purple][i].gradient).frame(width:42,height:42)
                            .overlay(Image(systemName:unlocked ? (outfit==i ? "checkmark":"tshirt.fill"):"lock.fill").foregroundStyle(.white))
                    }.disabled(!unlocked).accessibilityLabel(["Mặc định","Khăn đỏ","Khăn xanh","Khăn tím"][i])
                }
            }.padding(.vertical,8)
            NavigationLink("Mở quà và xem huy chương"){AtelierGifts()}
        }.tile()
    }
}
