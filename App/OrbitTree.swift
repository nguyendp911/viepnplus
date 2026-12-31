import SwiftUI
import SceneKit
import simd

struct OrbitTree:View {
    let photos:[TreePhoto]
    let files:AlbumFiles
    let care:TreeCare
    var motion=true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var leaves=[LeafPortrait]()
    @State private var page=0
    @State private var opened:TreePhoto?
    @State private var spinning=false
    @EffectOn(.spin) private var spins
    @State private var reset=UUID()
    @State private var busy=false
    private var pageCount:Int {max(1,(photos.count+11)/12)}
    private var stage:some View {
            ZStack(alignment:.bottom){
                GeometryReader { geo in
                    TreeStage(prints:leaves,days:care.days,flowers:care.blooms,
                          aspect:geo.size.height/max(1,geo.size.width),
                          rotate:motion && spinning && !reduce && phase == .active && opened == nil,
                          reset:reset,open:{opened=$0})
                }
                HStack {
                    Button {reset=UUID()} label:{Image(systemName:"arrow.counterclockwise").frame(width:44,height:44)}.accessibilityLabel("Đặt lại góc nhìn")
                    Spacer()
                    if motion && !reduce {
                        Button {spinning.toggle()} label:{Image(systemName:spinning ? "pause.circle.fill":"play.circle.fill").font(.title2).frame(width:44,height:44)}
                            .accessibilityLabel(spinning ? "Dừng xoay":"Tự xoay")
                    }
                }.padding(8).onAppear{if spins {spinning=true}}
                if busy {ProgressView().tint(.white).padding()}
            }.frame(minHeight:260,maxHeight:.infinity)
                .background(RadialGradient(colors:[Color(red:0.26,green:0.56,blue:0.44),pine,.black.opacity(0.32)],center:.center,startRadius:6,endRadius:300),in:RoundedRectangle(cornerRadius:26)).clipShape(RoundedRectangle(cornerRadius:26))
    }
    var body:some View {
        VStack(spacing:14){
            HStack{
                Label("\(care.days) ngày",systemImage:"calendar")
                Spacer()
                Label("\(care.blooms) hoa",systemImage:"camera.macro")
                Spacer()
                Label("\(photos.count) mục",systemImage:"photo.stack")
            }.font(.subheadline.bold()).foregroundStyle(wheat)
            stage
            Text("Kéo để xoay, chụm hai ngón để thu phóng. Chạm lá ảnh để xem kỷ niệm.").font(.footnote).foregroundStyle(.white.opacity(0.85))
            if pageCount>1 {
                HStack {
                    Button("Trước"){page-=1}.disabled(page==0)
                    Spacer()
                    Text("Tán \(page+1) / \(pageCount)")
                    Spacer()
                    Button("Tiếp"){page+=1}.disabled(page>=pageCount-1)
                }.buttonStyle(.bordered)
            }
            if !leaves.isEmpty {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(leaves){leaf in
                            Button {opened=leaf.item} label:{
                                Image(uiImage:leaf.image).resizable().scaledToFill().frame(width:58,height:58)
                                    .clipShape(RoundedRectangle(cornerRadius:13))
                            }.accessibilityLabel("Kỷ niệm "+Day(leaf.item.day).label)
                        }
                    }
                }
            }
        }.foregroundStyle(.white).tint(wheat).padding(14).background(Color(red:0.025,green:0.15,blue:0.15).ignoresSafeArea())
            .toolbarColorScheme(.dark,for:.navigationBar)
            .toolbarBackground(Color(red:0.025,green:0.15,blue:0.15),for:.navigationBar)
            .toolbarBackground(.visible,for:.navigationBar)
            .navigationTitle("Cây kỷ niệm 3D").navigationBarTitleDisplayMode(.inline)
            .task(id:page){
                busy=true
                var batch=[LeafPortrait]()
                for p in photos.dropFirst(page*12).prefix(12) {
                    if let bytes=try? await files.display(p,large:false,pixels:256),let img=UIImage(data:bytes){
                        batch.append(LeafPortrait(item:p,image:img))
                    }
                    if Task.isCancelled {return}
                }
                leaves=batch
                busy=false
            }
            .sheet(item:$opened){item in detail(item)}
    }
    private func detail(_ item:TreePhoto)->some View {
        VStack(spacing:12){
            if let url=files.movieURL(item) {
                AlbumPlayer(url:url).clipShape(RoundedRectangle(cornerRadius:16))
            } else {
                MemoryImage(photo:item,files:files,large:true).clipShape(RoundedRectangle(cornerRadius:18))
            }
            Text(Day(item.day).label).font(titleFace(22))
            if !item.caption.isEmpty {Text(item.caption).lineLimit(4)}
            if item.isMovie {Text("Video · "+item.lengthLabel).font(.caption)}
            Button("Đóng"){opened=nil}.buttonStyle(.borderedProminent)
        }.padding()
    }
}
private struct LeafPortrait:Identifiable {
    let item:TreePhoto
    let image:UIImage
    var id:UUID {item.id}
    func texture()->UIImage {
        let fmt=UIGraphicsImageRendererFormat()
        fmt.scale=1;fmt.opaque=false
        return UIGraphicsImageRenderer(size:CGSize(width:236,height:236),format:fmt).image{context in
            let ctx=context.cgContext
            let rect=CGRect(x:9,y:9,width:218,height:218)
            let outline=PhotoSprig().path(in:rect).cgPath
            let palette:[UIColor]=[.systemMint,.systemGreen,.systemYellow,.systemOrange,.systemBrown]
            let age=LeafAge.at(item.day,on:Day.today.id)
            ctx.saveGState()
            ctx.addPath(outline);ctx.clip()
            let ratio=218/max(1,min(image.size.width,image.size.height))
            let size=CGSize(width:image.size.width*ratio,height:image.size.height*ratio)
            image.draw(in:CGRect(x:118-size.width/2,y:118-size.height/2,width:size.width,height:size.height))
            ctx.restoreGState()
            ctx.addPath(outline);ctx.setLineWidth(14);ctx.setStrokeColor(palette[age.rawValue].cgColor);ctx.strokePath()
            ctx.addPath(outline);ctx.setLineWidth(3);ctx.setStrokeColor(UIColor.white.cgColor);ctx.strokePath()
        }
    }
}
private struct TreeStage:UIViewRepresentable {
    @ObservedObject var power=PowerSense.shared
    let prints:[LeafPortrait]
    let days:Int
    let flowers:Int
    let aspect:CGFloat
    let rotate:Bool
    let reset:UUID
    let open:(TreePhoto)->Void
    final class Coordinator:NSObject {
        var ids=[UUID]()
        var portraits=[TreePhoto]()
        var handler:((TreePhoto)->Void)?
        var key:UUID?
        var tree:SCNNode?
        var camera:SCNNode?
        var ratio:CGFloat=0
        @objc func tap(_ gesture:UITapGestureRecognizer) {
            guard let view=gesture.view as? SCNView else{return}
            let result=view.hitTest(gesture.location(in:view),options:[.searchMode:SCNHitTestSearchMode.all.rawValue])
            for hit in result {
                if let name=hit.node.name,let id=UUID(uuidString:name),let item=portraits.first(where:{$0.id==id}) {
                    handler?(item)
                    return
                }
            }
        }
    }
    func makeCoordinator()->Coordinator {Coordinator()}
    func makeUIView(context:Context)->SCNView {
        let view=SCNView()
        view.backgroundColor = .clear
        view.isOpaque=false
        view.allowsCameraControl=true
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.preferredFramesPerSecond=30
        view.antialiasingMode = .multisampling2X
        view.addGestureRecognizer(UITapGestureRecognizer(target:context.coordinator,action:#selector(Coordinator.tap(_:))))
        return view
    }
    func updateUIView(_ view:SCNView,context:Context) {
        let c=context.coordinator
        c.handler=open
        view.preferredFramesPerSecond=power.rate(30)
        if c.key != reset || c.ids != prints.map(\.id) {
            c.key=reset
            c.ids=prints.map(\.id)
            c.portraits=prints.map(\.item)
            let scene=SCNScene()
            let camera=SCNNode()
            camera.camera=SCNCamera()
            c.ratio=0
            camera.position=SCNVector3(0,2.18,7.85)
            camera.look(at:SCNVector3(0,1.62,0))
            scene.rootNode.addChildNode(camera)
            c.camera=camera
            let tree=build()
            scene.rootNode.addChildNode(tree)
            c.tree=tree
            for i in 0...2 {
                let node=SCNNode(),light=SCNLight()
                light.type=i==0 ? .ambient:.omni
                light.intensity=i==0 ? 510:i==1 ? 940:560
                light.color=i==2 ? UIColor(red:1,green:0.78,blue:0.41,alpha:1):UIColor.white
                node.light=light
                node.position=i==1 ? SCNVector3(-3,6,4):SCNVector3(4,4,-3)
                scene.rootNode.addChildNode(node)
            }
            view.scene=scene
            view.pointOfView=camera
            view.defaultCameraController.target=SCNVector3(0,1.6,0)
        }
        // Fit the outer leaf tips on the narrow axis. Only refit on resize or reset,
        // so a pinch or a change in playback state never resets the user's zoom.
        if aspect>0 && abs(c.ratio-aspect)>0.01 {
            c.ratio=aspect
            let halfHeight:CGFloat=2.29*max(1,aspect)
            c.camera?.camera?.fieldOfView=2*atan(halfHeight/7.85)*180/CGFloat.pi
        }
        if rotate,c.tree?.action(forKey:"orbit")==nil {
            c.tree?.runAction(.repeatForever(.rotateBy(x:0,y:2*CGFloat.pi,z:0,duration:54)),forKey:"orbit")
        } else if !rotate {c.tree?.removeAction(forKey:"orbit")}
        view.isPlaying=rotate
    }
    static func dismantleUIView(_ uiView:SCNView,coordinator:Coordinator) {
        uiView.isPlaying=false;uiView.scene=nil;coordinator.handler=nil;coordinator.tree=nil
    }
    private func build()->SCNNode {
        let root=SCNNode()
        let soil=UIColor(red:0.16,green:0.28,blue:0.13,alpha:1)
        let bark=UIColor(red:0.42,green:0.22,blue:0.11,alpha:1)
        func add(_ mesh:SCNGeometry,_ color:UIColor,_ p:SIMD3<Float>)->SCNNode {
            let m=SCNMaterial()
            m.diffuse.contents=color
            m.lightingModel = .lambert
            mesh.materials=[m]
            let n=SCNNode(geometry:mesh)
            n.simdPosition=p;root.addChildNode(n)
            return n
        }
        func branch(_ a:SIMD3<Float>,_ b:SIMD3<Float>,_ r:CGFloat,_ end:CGFloat) {
            let d=b-a
            let mesh=SCNCone(topRadius:end,bottomRadius:r,height:CGFloat(simd_length(d))+0.055)
            mesh.radialSegmentCount=12
            let n=add(mesh,bark,(a+b)/2)
            n.simdOrientation=simd_quatf(from:SIMD3<Float>(0,1,0),to:simd_normalize(d))
        }
        func card(_ image:UIImage?,at p:SIMD3<Float>,side:CGFloat,id:UUID?=nil) {
            let face=SCNPlane(width:side,height:side)
            let m=SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents=image
            m.isDoubleSided=true
            m.writesToDepthBuffer=false
            face.materials=[m]
            let n=SCNNode(geometry:face)
            n.simdPosition=p;n.name=id?.uuidString
            n.constraints=[SCNBillboardConstraint()]
            n.renderingOrder=id==nil ? 1:2
            root.addChildNode(n)
        }
        let slate=UIColor(red:0.29,green:0.33,blue:0.31,alpha:1)
        let stones:[(SIMD3<Float>,SIMD3<Float>)]=[
            ([-0.19,0.02,0.07],[0.60,0.24,0.46]),
            ([0.43,0.03,-0.07],[0.39,0.19,0.39]),
            ([-0.61,0.06,-0.30],[0.45,0.27,0.31]),
            ([0.14,0.015,0.44],[0.27,0.11,0.25]),
            ([0.25,0.01,-0.55],[0.29,0.15,0.39]),
            ([-0.79,0.02,0.26],[0.16,0.10,0.21])
        ]
        for (i,stone) in stones.enumerated() {
            let mesh=SCNSphere(radius:1)
            mesh.segmentCount=6
            let n=add(mesh,i%3==0 ? soil:slate,stone.0)
            n.simdScale=stone.1*SIMD3<Float>(1,0.77,1)
            n.eulerAngles=SCNVector3(0.07,Float(i)*1.96,-0.14)
        }
        let knots:[SIMD3<Float>]=[[0,0.16,0],[-0.13,0.57,0.05],[0.09,1.13,0.06],[-0.12,1.59,-0.03],[0.01,2.1,0],[0.15,2.62,0]]
        for i in 0..<5 {branch(knots[i],knots[i+1],CGFloat(6-i)*0.047,CGFloat(5-i)*0.047)}
        let growth=min(1,Float(days)/21)
        for i in 0..<12 {
            let a=Float(i)*2.39996
            let ray=SIMD3<Float>(cos(a),0,sin(a))
            if i<7 {
                let bend=ray*0.38+SIMD3<Float>(0,0.23,0)
                let tip=ray*(0.65+Float(i%3)*0.12)+SIMD3<Float>(0,0.025,0)
                branch(knots[1],bend,0.124,0.076)
                branch(bend,tip,0.078,0.014)
            }
            let base=knots[2+i%3]
            let mid=base+ray*0.61+SIMD3<Float>(0,0.18,0)
            let radius:Float=0.98+growth*0.26-Float(i%3)*0.14
            let end=ray*radius+SIMD3<Float>(0,1.79+Float(i%3)*0.50+growth*0.17,0)
            branch(base,mid,0.11,0.066);branch(mid,end,0.069,0.021)
            for j in 0..<6 {
                let angle=Float(j)*2.40+a
                let dx=cos(angle)*0.25,dz=sin(angle)*0.25
                let pos=end+SIMD3<Float>(dx,Float(j%3)*0.105,dz)
                let sphere=SCNSphere(radius:0.22)
                sphere.segmentCount=9
                let green=UIColor(hue:0.238+CGFloat(i%4)*0.023,saturation:0.71,brightness:0.46+CGFloat(j%4)*0.093,alpha:1)
                let node=add(sphere,green,pos)
                node.scale=SCNVector3(1.12,0.42,0.72)
                node.eulerAngles=SCNVector3(0.18,angle,0.14)
            }
            let sprig=UIImage(named:"TreeTip"+String(i%3+1))
            card(sprig,at:end+SIMD3<Float>(0.10,0.25,0),side:0.60)
            card(sprig,at:end+SIMD3<Float>(-0.16,0.19,-0.08),side:0.46)
            if i<prints.count {
                let leaf=prints[i]
                card(leaf.texture(),at:end+ray*0.42+SIMD3<Float>(0,-0.09,0),side:0.72,id:leaf.id)
            }
            for j in 0..<3 where i+j*12<flowers {
                let offset=SIMD3<Float>(0.18*Float(j-1),0.29,0.17*Float(j%2))
                let art=TreeCare.flowers[(i+j)%min(6,1+days/3)]
                card(UIImage(named:art),at:end+offset+ray*0.27,side:0.32)
            }
        }
        return root
    }
}
