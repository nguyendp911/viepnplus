import SwiftUI

struct MemoryCanopy:View {
    let photos:[TreePhoto]
    let files:AlbumFiles
    @State private var prints:[MemoryLeaf]=[]
    @State private var leafGuide=false
    private struct PrintKey:Equatable {
        let ids:[UUID]
        let days:[Int]
        let day:Int
        let running:Bool
    }
    private func loadPrints() async {
        prints=[]
        guard !photos.isEmpty else{return}
        var index=0
        while !Task.isCancelled {
            var batch=[MemoryLeaf]()
            for _ in 0..<min(12,photos.count) {
                guard !Task.isCancelled else{return}
                let photo=photos[index]
                index=(index+1)%photos.count
                if let data=try? await files.display(photo,large:false,pixels:176),
                   let image=UIImage(data:data){batch.append(MemoryLeaf(photo:image,age:LeafAge.at(photo.day,on:today)))}
            }
            guard !Task.isCancelled else{return}
            prints=batch
            if photos.count<=12 || !running {return}
            do {try await Task.sleep(for:.seconds(36))}catch{return}
        }
    }
    let care:TreeCare
    let today:Int
    let motion:Bool
    let action:(Int)->Void
    @State private var rules=false
    private static let positions:[(CGFloat,CGFloat)]=[
        (0.49,0.19),(0.22,0.36),(0.76,0.32),(0.37,0.4),(0.88,0.46),(0.62,0.1),
        (0.11,0.45),(0.33,0.21),(0.63,0.41),(0.53,0.31),(0.71,0.21),(0.29,0.47),
        (0.45,0.09),(0.83,0.37),(0.22,0.25),(0.59,0.22),(0.75,0.46),(0.41,0.29),
        (0.14,0.35),(0.54,0.07),(0.31,0.32),(0.69,0.34),(0.39,0.15),(0.19,0.48),
        (0.92,0.39),(0.64,0.28),(0.47,0.36),(0.81,0.27),(0.07,0.4),(0.69,0.14)
    ]
    @Environment(\.scenePhase) private var phase
    @State private var gust=Date.distantPast
    @State private var reward=Date.distantPast
    @State private var starts=[Date.distantPast,Date.distantPast,Date.distantPast]
    @State private var onScreen=true
    private var running:Bool {motion && phase == .active && onScreen && !leafGuide}
    private var tree:some View {
        Button {
            if motion {gust=Date()} else {rules=true}
        } label:{
            ZStack {
                Image("MemoryTree").resizable().scaledToFit()
                TimelineView(.animation(minimumInterval:1.0/24.0,paused:!running)){ tick in
                    Canvas { context,_ in
                        render(context,tick.date)
                    }
                }
                if motion && !leafGuide {ElfLeaves()}
            }.frame(width:164,height:164).contentShape(Rectangle())
        }.buttonStyle(.plain)
        .accessibilityLabel(motion ? (prints.isEmpty ? "Chạm cây để tung cánh hoa":"Chạm cây để tung lá ảnh"):"Thông tin cây")
        .accessibilityIdentifier("tree.canopy")
        .task(id:PrintKey(ids:photos.map(\.id),days:photos.map(\.day),day:today,running:running)) {await loadPrints()}
        .onAppear{onScreen=true}
        .onDisappear{onScreen=false}
        .onChange(of:care.blooms){a,b in if b>a && motion {reward=Date()}}
    }
    // Draw only transparent image sprites. Each twig pivots at its own stem.
    private func render(_ ctx:GraphicsContext,_ now:Date) {
        func sprite(_ name:String,_ x:Double,_ y:Double,_ size:Double,_ angle:Double=0,_ alpha:Double=1,_ pivot:Double=0.5) {
            guard alpha>0 && size>0 else{return}
            var layer=ctx
            layer.opacity=min(1,alpha)
            layer.translateBy(x:x,y:y)
            layer.rotate(by:.degrees(angle))
            layer.draw(Image(name),in:CGRect(x:-size/2,y:-size*pivot,width:size,height:size))
        }
        func snapshot(_ index:Int,_ x:Double,_ y:Double,_ size:Double,_ angle:Double,_ alpha:Double,_ tilt:Double=1) {
            guard !prints.isEmpty,alpha>0 else{return}
            let i=(index % prints.count + prints.count) % prints.count
            prints[i].draw(ctx,x:x,y:y,size:size,angle:angle,alpha:alpha,tilt:tilt)
        }
        let time=running ? now.timeIntervalSinceReferenceDate:0
        let tap=running ? now.timeIntervalSince(gust):100
        let bloom=running ? now.timeIntervalSince(reward):100
        let breeze=running ? sin(time*1.9)+0.35*sin(time*3.7):0
        let shake=tap<1.8 ? 24*sin(12*tap)*exp(-2*tap):0
        let tips:[(Double,Double,Double)]=[(22,70,-52),(38,45,-29),(62,31,-20),(87,24,6),(107,38,33),(130,55,46),(145,78,50),(97,64,25),(53,79,-34)]
        for (i,p) in tips.enumerated() {
            let local=running ? 7*sin(time*2.6+Double(i)):0
            sprite("TreeTip"+String(i%3+1),p.0,p.1,31,p.2+local+9*breeze+shake,1,0.92)
        }
        let n=min(care.blooms,Self.positions.count)
        for i in 0..<n {
            let p=Self.positions[i]
            let x=Double(p.0)*164 + breeze + shake*0.15
            let y=Double(p.1)*164
            let size:Double=i<10 ? 22:15
            let fresh=i==n-1 && bloom<1.8
            if fresh {sprite("PeachBud",x,y,22,0,1-bloom*1.7)}
            let growth=fresh ? max(0,1-exp(-3*bloom)*cos(7*bloom)):1
            sprite(TreeCare.flowers[i%care.species],x,y,size*growth,Double(i*47)+breeze*6+shake)
        }
        if !running && !prints.isEmpty {
            snapshot(0,32,91,50,-10,1)
            if prints.count>1 {snapshot(1,129,80,47,11,1)}
        }
        if running {
            let lanes=min(3,prints.count)
            for i in 0..<lanes {
                let t=time/8.4-Double(i)/Double(lanes)
                let u=t-floor(t)
                let column=[36.0,128.0,82.0][i]
                let wave=2*Double.pi*u+Double(i)*1.8
                let dx=11*sin(wave)+3*sin(2*wave)
                let index=Int(floor(t))*lanes+i
                let fall=33+108*u-3*sin(2*wave)
                let tilt=0.94+0.06*cos(3*wave)
                snapshot(index,column+dx,fall,46+5*sin(.pi*u),dx*1.6+7*cos(wave),min(u,1-u)*7,tilt)
            }
            let burst=min(tap,bloom)
            if burst<1.9 {
                let count=prints.isEmpty ? 12:min(6,prints.count)
                for i in 0..<count {
                    let u=max(0,(burst-Double(i%4)*0.06)/1.7)
                    let a=Double(i)*2.4
                    let x=82+cos(a)*(12+53*u)
                    let y=51+sin(a)*(12+34*u)+88*u*u-33*u
                    if prints.isEmpty {
                        sprite(i%2==0 ? "PinkPetal":"SunPetal",x,y,14,a*90+u*380,4*u*(1-u))
                    } else {
                        snapshot(i,x,y,45,32*sin(a+u*5),4*u*(1-u))
                    }
                }
            }
        }
        if !care.done(2,on:today) {sprite("FallenLeaves",124,147,36)}
        guard running else{return}
        for task in 0..<3 {
            let t=now.timeIntervalSince(starts[task])
            guard t>=0 && t<2.2 else{continue}
            if task==2 {
                for j in 0..<5 {
                    let u=max(0,(t-Double(j)*0.09)/1.7)
                    let x=125-110*u+Double(j*4)+10*sin(8*u)
                    let y=148-88*sin(u * .pi)-Double(j)*7*u
                    if prints.isEmpty {sprite("GoldLeaf",x,y,22,u*440+Double(j*35),1-u*u)}
                    else if j<prints.count {snapshot(j,x,y,36,u*38-19,1-u*u)}
                }
            } else {
                let water=task==0
                let fade=min(t*6,(2.2-t)*3)
                sprite(TreeCare.tools[task],water ? 24:132,96,48,water ? 27:-32,fade)
                for j in 0..<18 {
                    let u=(t-Double(j)*0.077)/0.68
                    guard u>0 && u<1 else{continue}
                    let spread=Double(j%5)*5
                    let x=water ? 45+(9+spread)*u:117-(8+spread)*u
                    let y=water ? 98+49*u*u:89+58*u*u
                    sprite(water ? "BlueDrop":"SoilGrain",x,y,water ? 11:8,water ? -20:0,1-u*u*u)
                }
            }
        }
    }
    private func taskButton(_ i:Int)->some View {
        let done=care.done(i,on:today)
        return Button {
            withAnimation(motion ? .spring(duration:0.5):nil){
                starts[i]=Date()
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
                    if motion {Text(prints.isEmpty ? "Chạm cây để tung hoa":"Chạm cây để tung lá ảnh").font(.caption2.italic())}
                    ProgressView(value:Double(care.completed(today)),total:3).tint(pine)
                    Text(care.completed(today)==3 ? "Đã nhận hoa thưởng" : "Chăm cây \(care.completed(today))/3 · +1 hoa").font(.caption.bold())
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            if !photos.isEmpty {
                Button {leafGuide=true} label:{
                    HStack(spacing:5){
                        ForEach([0xa6d32b,0x159458,0xf5bd20,0xf57b28,0x92381c],id:\.self){n in
                            Image(systemName:"leaf.fill").font(.caption2)
                                .foregroundStyle(Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255))
                        }
                        Spacer()
                        Text("Màu lá theo tuổi ảnh").font(.caption.bold())
                        Image(systemName:"chevron.right").font(.caption2.bold())
                    }.padding(.horizontal,7).frame(minHeight:34).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("tree.leafGuide")
            }
            HStack { ForEach(0..<3,id:\.self){i in taskButton(i)} }
        }.padding(10).foregroundStyle(pine)
        .background(LinearGradient(colors:[Color(red:0.98,green:0.95,blue:0.83),Color(red:0.82,green:0.92,blue:0.82)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
        .sheet(isPresented:$leafGuide){LeafGuide(photo:prints.first?.photo)}
        .alert("Cây kỷ niệm",isPresented:$rules){
            Button("Đã hiểu"){}
        }message:{
            Text("Mỗi ngày ghé Timeline nhận 1 hoa. Hoàn thành cả 3 việc trong ngày nhận thêm 1 hoa. Cứ 3 ngày ghé thăm mở thêm một loại hoa, tối đa 6 loại. Không cần liên tiếp. Nhiệm vụ làm mới lúc 0 giờ Việt Nam. Tán cây hiển thị tối đa 30 hoa, hoa tiếp tục nở trên các nhánh ảnh.")
        }
    }
}
