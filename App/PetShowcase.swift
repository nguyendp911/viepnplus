#if targetEnvironment(simulator)
import SwiftUI
import SceneKit

// Only the automated preview tab records frames. No care commands or manual poses.
@MainActor final class PetFrameProbe {
    private let enabled=ProcessInfo.processInfo.environment["PREVIEW_TAB"]=="46"
    private var next=0
    private let moments=[0.44,1.58,3.17,5.91]
    private var left=false,right=false,air=false
    func record(_ view:SCNView,kind:Int,motion:PawMotion){
        guard enabled,next<moments.count,view.window != nil else{return}
        left=left || motion.x < -0.65
        right=right || motion.x > 0.65
        air=air || motion.height>0.2
        guard motion.elapsed>=moments[next] else{return}
        let i=next
        next+=1
        if i==moments.count-1 {precondition(left && right && air)}
        let url=URL.documentsDirectory.appendingPathComponent("Stride-\(kind)-\(i).png")
        try? view.snapshot().pngData()?.write(to:url,options:.atomic)
    }
}
struct PetShowcase:View {
    var body:some View {
        VStack(spacing:8){
            ForEach(0..<3,id:\.self){kind in
                ZStack(alignment:.topLeading){
                    PetPlayground(kind:kind,sleep:false,active:true,still:false,serial:0,command:0,target:.zero,touch:{_,_,_ in})
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                    Text(ViePet.species[kind]).font(.headline).padding(12).foregroundStyle(.white)
                }.background(LinearGradient(colors:[pine,.indigo.opacity(0.72)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .clipShape(RoundedRectangle(cornerRadius:22))
            }
        }.padding().navigationTitle("Sân chơi 3D").navigationBarTitleDisplayMode(.inline)
    }
}
#endif
