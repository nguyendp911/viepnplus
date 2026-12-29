import ARKit
import AVFoundation
import SceneKit
import SwiftUI

/// Something the camera page has just taken.
struct LifeShot:Identifiable {
    let id=UUID()
    var image:UIImage?
    var film:URL?
    var hasVoice=false
}

/// Puts the companions into the room seen by the camera, listens to the fingers, takes pictures and films.
/// The simulator has no camera, so there it uses a drawn table: everything else runs the same way.
@MainActor final class LifeStage:NSObject,ObservableObject {
    enum Phase {case starting,denied,searching,ready,placed}
    @Published private(set) var phase=Phase.starting
    @Published private(set) var recording=false
    @Published private(set) var seconds=0
    @Published private(set) var kinds:[Int]
    @Published var shot:LifeShot?
    @Published var trouble=""
    let view:SCNView
    private let room:ARSCNView?
    private var crowd:PetCrowd
    private let ring=SCNNode()
    private var link:CADisplayLink?
    private var last=0.0,checked=0.0
    private var goal=SCNVector3Zero,spin:Float=0
    /// Metres for one unit of the model. The cat is then about as tall as a real kitten.
    private var size:Float=0.075
    private var grown=1.0
    private var home:ARAnchor?
    private var dragging=false,offset=CGPoint.zero
    private var stroked:Int?
    private var film:LifeFilm?
    private var started=0.0,drawn=0.0,cost=0.0
    private var active=false,saving=false

    override init() {
        let first=PetHome.selected
        kinds=[first]
        let real=ARWorldTrackingConfiguration.isSupported
        let live:ARSCNView?=real ? ARSCNView(frame:.zero):nil
        room=live
        view=live ?? SCNView(frame:.zero)
        crowd=PetCrowd([first])
        super.init()
        let scene=SCNScene()
        view.scene=scene
        view.antialiasingMode = .multisampling4X
        view.backgroundColor = .black
        if let live=live {
            live.automaticallyUpdatesLighting=false
            live.session.delegate=self
            let coach=ARCoachingOverlayView(frame:.zero)
            coach.session=live.session
            coach.goal = .horizontalPlane
            coach.autoresizingMask=[.flexibleWidth,.flexibleHeight]
            live.addSubview(coach)
        } else {drawnTable(scene)}
        PalLook.surround(scene,0.72)
        let plate=SCNPlane(width:0.24,height:0.24)
        let skin=SCNMaterial()
        skin.diffuse.contents=Self.target
        skin.lightingModel = .constant
        skin.writesToDepthBuffer=false
        skin.isDoubleSided=true
        plate.materials=[skin]
        let flat=SCNNode(geometry:plate)
        flat.eulerAngles.x = -.pi/2
        ring.addChildNode(flat)
        ring.isHidden=true
        scene.rootNode.addChildNode(ring)
        adopt()
        listen()
    }

    // MARK: Life of the page
    func start() async {
        #if targetEnvironment(simulator)
        phase = .searching
        #else
        guard await AVCaptureDevice.requestAccess(for:.video) else{phase = .denied;return}
        guard room != nil else{phase = .denied;return}
        phase=phase == .placed ? .placed:.searching
        #endif
        resume()
    }
    func resume() {
        guard phase != .denied,phase != .starting,!active else{return}
        active=true
        UIApplication.shared.isIdleTimerDisabled=true
        run(voice:false)
        last=0
        let timer=CADisplayLink(target:self,selector:#selector(frame(_:)))
        timer.add(to:.main,forMode:.common)
        link=timer
        pace()
    }
    /// Leaves the camera when the page is covered or the app goes away. A film that is running is kept.
    func pause() {
        guard active else{return}
        active=false
        if recording {Task {await stopFilm()}}
        UIApplication.shared.isIdleTimerDisabled=false
        link?.invalidate();link=nil
        room?.session.pause()
    }
    private func pace() {
        saving=PowerSense.shared.saving
        #if targetEnvironment(simulator)
        let rate=15
        #else
        let rate=recording ? 30:PowerSense.shared.rate(60)
        #endif
        view.preferredFramesPerSecond=rate
        link?.preferredFrameRateRange=CAFrameRateRange(minimum:Float(rate)/2,maximum:Float(rate),preferred:Float(rate))
    }
    private func run(voice:Bool,fresh:Bool=false) {
        guard let room=room else{return}
        let plan=ARWorldTrackingConfiguration()
        plan.planeDetection=[.horizontal]
        plan.providesAudioData=voice
        // A hand or a child in front of the companion hides it, as it would in the real world.
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) && !PowerSense.shared.saving {
            plan.frameSemantics.insert(.personSegmentationWithDepth)
        }
        room.session.run(plan,options:fresh ? [.resetTracking,.removeExistingAnchors]:[])
    }

    // MARK: Who is there and where
    var reduced=false {didSet{crowd.still=reduced}}
    func toggle(_ kind:Int) {
        var next=kinds
        if let i=next.firstIndex(of:kind) {
            guard next.count>1 else{return}
            next.remove(at:i)
        } else {
            next.append(kind)
            next.sort()
        }
        kinds=next
        stroked=nil
        crowd.stage.removeFromParentNode()
        crowd=PetCrowd(next)
        crowd.still=reduced
        adopt()
        if phase == .placed {
            grown=reduced ? 1:0
            Feel.pet(kind,4)
        }
    }
    private func adopt() {
        view.scene?.rootNode.addChildNode(crowd.stage)
        crowd.stage.isHidden=phase != .placed
        settle()
    }
    private func settle() {
        crowd.stage.position=goal
        crowd.stage.eulerAngles=SCNVector3(0,spin,0)
        // A small overshoot, so that they land rather than fade in.
        let u:Double=min(1,grown)-1
        let swell:Double=1+2.2*u*u*u+1.2*u*u
        // A family is a little smaller than one alone, so that everybody fits an upright picture.
        let share:[Float]=[1,0.86,0.72]
        let s=max(0.0005,size*Float(swell)*share[min(2,kinds.count-1)])
        crowd.stage.scale=SCNVector3(s,s,s)
    }
    func place() {
        guard phase == .ready else{return}
        goal=ring.position
        let eye=view.pointOfView?.worldPosition ?? SCNVector3Zero
        spin=atan2(eye.x-goal.x,eye.z-goal.z)
        phase = .placed
        grown=reduced ? 1:0
        ring.isHidden=true
        crowd.stage.isHidden=false
        hold()
        settle()
        Feel.pop()
        crowd.command(5)
        let speaker=kinds[0]
        Task {
            try? await Task.sleep(for:.milliseconds(420))
            Feel.pet(speaker,4)
        }
    }
    func lift() {
        guard phase == .placed else{return}
        phase = .searching
        crowd.stage.isHidden=true
        release()
        Feel.tick()
    }
    func perform(_ action:Int) {
        guard phase == .placed else{return}
        crowd.command(action)
        if let voice=crowd.members.first(where:{!$0.asleep}) {Feel.pet(voice.rig.kind,action)} else {Feel.tick()}
    }
    var everyoneSleeps:Bool {crowd.members.allSatisfy(\.asleep)}
    /// ARKit keeps correcting its map of the room. An anchor lets the companions follow.
    private func hold() {
        release()
        guard let room=room else{return}
        var m=matrix_identity_float4x4
        m.columns.3=SIMD4<Float>(goal.x,goal.y,goal.z,1)
        let pin=ARAnchor(name:"viepn",transform:m)
        room.session.add(anchor:pin)
        home=pin
    }
    private func release() {
        if let old=home {room?.session.remove(anchor:old)}
        home=nil
    }
    /// The place on a table or a floor under a point of the view.
    private func surface(_ point:CGPoint)->SCNVector3? {
        guard let room=room else {
            let a=view.unprojectPoint(SCNVector3(Float(point.x),Float(point.y),0)),b=view.unprojectPoint(SCNVector3(Float(point.x),Float(point.y),1))
            guard a.y-b.y>0.0001 else{return nil}
            let k=a.y/(a.y-b.y)
            let p=SCNVector3(a.x+(b.x-a.x)*k,0,a.z+(b.z-a.z)*k)
            return hypot(p.x,p.z)<3 ? p:nil
        }
        for kind in [ARRaycastQuery.Target.existingPlaneGeometry,.estimatedPlane] {
            guard let ask=room.raycastQuery(from:point,allowing:kind,alignment:.horizontal),let hit=room.session.raycast(ask).first else{continue}
            let p=hit.worldTransform.columns.3
            let eye=room.pointOfView?.worldPosition ?? SCNVector3Zero
            // Nothing far away, and nothing on the ceiling.
            guard hypot(p.x-eye.x,p.z-eye.z)<4,p.y<eye.y else{continue}
            return SCNVector3(p.x,p.y,p.z)
        }
        return nil
    }

    // MARK: Every frame
    @objc private func frame(_ timer:CADisplayLink) {
        guard view.window != nil,view.bounds.height>0 else{last=0;return}
        let now=timer.timestamp
        let dt=last==0 ? 1/60.0:min(0.1,now-last)
        last=now
        if saving != PowerSense.shared.saving {pace()}
        if phase == .searching || phase == .ready {seek(now)}
        if phase == .placed {
            if grown<1 {grown=min(1,grown+dt/0.45)}
            crowd.update(dt,watching:view.pointOfView?.worldPosition)
            if let i=stroked {
                let action=crowd.members[i].motion.action
                crowd.members[i].motion.hold(action==7 ? 1.5:1.1)
            }
            let at=crowd.stage.position,k=Float(1-exp(-14*dt)),wanted=goal
            goal=PetCrowd.between(at,wanted,k)
            settle()
            goal=wanted
        }
        if now-checked>0.25 {
            checked=now
            if let light=room?.session.currentFrame?.lightEstimate {
                crowd.shine(min(1.25,max(0.30,light.ambientIntensity/1000)),min(9000,max(2800,light.ambientColorTemperature)))
            }
        }
        if recording {roll()}
        #if targetEnvironment(simulator)
        view.setNeedsDisplay()
        #endif
    }
    private func seek(_ now:Double) {
        guard let p=surface(CGPoint(x:view.bounds.midX,y:view.bounds.height*0.54)) else {
            ring.isHidden=true
            if phase == .ready {phase = .searching}
            return
        }
        let eye=view.pointOfView?.worldPosition ?? SCNVector3Zero
        ring.position=p
        ring.eulerAngles.y=atan2(eye.x-p.x,eye.z-p.z)
        let s=Float(1+0.04*sin(now*3.2))*size/0.075
        ring.scale=SCNVector3(s,s,s)
        ring.isHidden=false
        if phase == .searching {phase = .ready;Feel.tick()}
    }

    // MARK: Fingers
    private func listen() {
        let pan=UIPanGestureRecognizer(target:self,action:#selector(pan(_:)))
        pan.maximumNumberOfTouches=1
        let all:[UIGestureRecognizer]=[UITapGestureRecognizer(target:self,action:#selector(tap(_:))),pan,
            UIPinchGestureRecognizer(target:self,action:#selector(pinch(_:))),UIRotationGestureRecognizer(target:self,action:#selector(rotate(_:)))]
        for g in all {
            g.delegate=self
            view.addGestureRecognizer(g)
        }
    }
    private func answer(_ index:Int,_ part:Int) {
        let action=crowd.feel(index,part)
        if action>0 {Feel.pet(crowd.members[index].rig.kind,action)} else {Feel.tick()}
    }
    @objc private func tap(_ g:UITapGestureRecognizer) {
        let point=g.location(in:view)
        if phase == .ready {place();return}
        guard phase == .placed else{return}
        if let hit=crowd.touch(point,in:view) {answer(hit.index,hit.part);return}
        guard let p=surface(point) else{return}
        let spot=crowd.stage.convertPosition(p,from:nil)
        crowd.come(spot.x,spot.z)
        Feel.tick()
    }
    /// On a companion the hand strokes it. Beside it, the hand moves everybody across the table.
    @objc private func pan(_ g:UIPanGestureRecognizer) {
        guard phase == .placed else{return}
        let point=g.location(in:view)
        switch g.state {
        case .began:
            let start=CGPoint(x:point.x-g.translation(in:view).x,y:point.y-g.translation(in:view).y)
            if let hit=crowd.touch(start,in:view) {
                stroked=hit.index
                answer(hit.index,hit.part==2 ? 2:1)
            } else {
                dragging=true
                let foot=view.projectPoint(crowd.stage.worldPosition)
                offset=CGPoint(x:CGFloat(foot.x)-start.x,y:CGFloat(foot.y)-start.y)
            }
        case .changed:
            if let i=stroked {
                guard let hit=crowd.touch(point,in:view),hit.index==i else{return}
                let m=crowd.members[i].motion
                if m.age>0.5 && m.action != (hit.part==2 ? 7:1) {answer(i,hit.part==2 ? 2:1)}
            } else if dragging,let p=surface(CGPoint(x:point.x+offset.x,y:point.y+offset.y)) {goal=p}
        default:
            stroked=nil
            if dragging {dragging=false;hold()}
        }
    }
    @objc private func pinch(_ g:UIPinchGestureRecognizer) {
        guard phase == .placed else{return}
        size=min(0.32,max(0.03,size*Float(g.scale)))
        g.scale=1
    }
    @objc private func rotate(_ g:UIRotationGestureRecognizer) {
        guard phase == .placed else{return}
        spin-=Float(g.rotation)
        g.rotation=0
    }

    // MARK: Pictures and films
    func photograph() {
        guard phase == .placed,!recording else{return}
        Feel.shutter()
        shot=LifeShot(image:view.snapshot())
    }
    func startFilm() async {
        guard phase == .placed,!recording,film==nil else{return}
        var hears=false
        if room != nil {hears=await AVAudioApplication.requestRecordPermission()}
        // The question about the microphone can stay open while the page is left.
        guard active,phase == .placed,!recording else{return}
        do {
            film=try LifeFilm(view:view.bounds.size,voice:hears)
            if hears {run(voice:true)}
            started=CACurrentMediaTime();drawn=0;cost=0;seconds=0
            recording=true
            pace()
            Feel.tick()
        } catch {trouble="Không quay được. "+error.localizedDescription}
    }
    private func roll() {
        guard let film=film else{return}
        let now=CACurrentMediaTime()
        // A slow machine keeps at least half of its time for the fingers.
        guard now-drawn>=max(1/32.0,cost*2),film.ready else{return}
        drawn=now
        if let image=view.snapshot().cgImage {film.add(image,at:now)}
        // An older phone films a smaller picture rather than a jerky one.
        let took=CACurrentMediaTime()-now
        cost=cost==0 ? took:cost+(took-cost)*0.1
        if cost>0.026,view.contentScaleFactor>2,now-started>1 {view.contentScaleFactor=2;cost=0}
        let whole=Int(now-started)
        if whole != seconds {seconds=whole}
        if now-started>=LifeFilm.longest {Task {await stopFilm()}}
    }
    func stopFilm() async {
        guard recording,let done=film else{return}
        let end=CACurrentMediaTime()
        recording=false
        film=nil
        if active {
            pace()
            if done.hasVoice {run(voice:false)}
        }
        view.contentScaleFactor=view.window?.screen.scale ?? 3
        Feel.shutter()
        do {shot=LifeShot(film:try await done.finish(at:end),hasVoice:done.hasVoice)}
        catch {trouble="Không lưu được đoạn phim. "+error.localizedDescription}
    }

    // MARK: Drawings
    private static let target:UIImage=UIGraphicsImageRenderer(size:CGSize(width:512,height:512)).image{context in
        let c=context.cgContext
        c.setStrokeColor(UIColor.white.cgColor)
        c.setLineWidth(14);c.setLineCap(.round)
        for i in 0..<4 {
            let from=CGFloat(i)*CGFloat.pi/2+0.28
            c.addArc(center:CGPoint(x:256,y:256),radius:232,startAngle:from,endAngle:from+CGFloat.pi/2-0.56,clockwise:false)
            c.strokePath()
        }
        c.setFillColor(UIColor.white.withAlphaComponent(0.16).cgColor)
        c.fillEllipse(in:CGRect(x:44,y:44,width:424,height:424))
        let paw=UIImage(systemName:"pawprint.fill",withConfiguration:UIImage.SymbolConfiguration(pointSize:150,weight:.bold))?.withTintColor(.white,renderingMode:.alwaysOriginal)
        if let paw=paw {paw.draw(in:CGRect(x:256-paw.size.width/2,y:256-paw.size.height/2,width:paw.size.width,height:paw.size.height))}
    }
    /// A plain wooden table, seen from a chair.
    private func drawnTable(_ scene:SCNScene) {
        scene.background.contents=UIColor(red:0.80,green:0.77,blue:0.72,alpha:1)
        let top=SCNBox(width:1.5,height:0.04,length:0.9,chamferRadius:0.01)
        let wood=SCNMaterial()
        wood.lightingModel = .constant
        wood.diffuse.contents=UIColor(red:0.62,green:0.44,blue:0.29,alpha:1)
        top.materials=[wood]
        let board=SCNNode(geometry:top)
        board.position=SCNVector3(0,-0.02,0)
        scene.rootNode.addChildNode(board)
        let eye=SCNNode()
        eye.camera=SCNCamera()
        eye.camera?.zNear=0.01;eye.camera?.zFar=20
        eye.camera?.fieldOfView=58
        eye.position=SCNVector3(0,0.36,0.62)
        eye.eulerAngles.x = -0.42
        scene.rootNode.addChildNode(eye)
        view.pointOfView=eye
    }
}
extension LifeStage:UIGestureRecognizerDelegate {
    func gestureRecognizer(_ g:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer)->Bool {
        (g is UIPinchGestureRecognizer && other is UIRotationGestureRecognizer) || (g is UIRotationGestureRecognizer && other is UIPinchGestureRecognizer)
    }
}
extension LifeStage:ARSessionDelegate {
    // The session calls on the main queue, because no other queue is given to it.
    nonisolated func session(_ session:ARSession,didUpdate anchors:[ARAnchor]) {
        MainActor.assumeIsolated {
            guard !dragging,phase == .placed,let pin=anchors.first(where:{$0.identifier==home?.identifier}) else{return}
            let p=pin.transform.columns.3
            goal=SCNVector3(p.x,p.y,p.z)
        }
    }
    nonisolated func session(_ session:ARSession,didOutputAudioSampleBuffer sound:CMSampleBuffer) {
        MainActor.assumeIsolated {film?.add(sound,now:CACurrentMediaTime())}
    }
    nonisolated func session(_ session:ARSession,didFailWithError error:Error) {
        MainActor.assumeIsolated {
            if (error as? ARError)?.code == .cameraUnauthorized {phase = .denied;pause()}
            else {trouble="Máy ảnh đang bận. Hãy đóng ứng dụng khác đang dùng máy ảnh rồi thử lại."}
        }
    }
    /// After a call the phone looks for the same table again. "Đặt lại" is always there if it cannot.
    nonisolated func sessionShouldAttemptRelocalization(_ session:ARSession)->Bool {true}
}
