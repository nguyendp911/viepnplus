import SwiftUI
import SceneKit

struct PressDepth:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduced
    @AppStorage("motion") var motion = true
    func makeBody(configuration:Configuration)->some View {
        let down = configuration.isPressed && motion && !reduced
        return configuration.label
            .scaleEffect(down ? 0.93 : 1)
            .rotation3DEffect(.degrees(down ? 9 : 0),axis:(x:1,y:0,z:0))
            .animation(.spring(response:0.28,dampingFraction:0.66),value:down)
    }
}

// A curved petal surface, lit independently of the background picture.
struct BlossomScene:UIViewRepresentable {
    func makeUIView(context:Context)->SCNView {
        let view = SCNView()
        let stage = SCNScene()
        view.backgroundColor = .clear
        view.isOpaque = false
        view.scene = stage
        view.preferredFramesPerSecond = 24
        let eye = SCNNode()
        eye.camera = SCNCamera()
        eye.camera?.fieldOfView = 46
        eye.position = SCNVector3(0,0,10)
        stage.rootNode.addChildNode(eye)
        view.pointOfView = eye
        let lamp = SCNNode()
        lamp.light = SCNLight()
        lamp.light?.type = .omni
        lamp.light?.intensity = 1200
        lamp.position = SCNVector3(3,5,7)
        stage.rootNode.addChildNode(lamp)
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .ambient
        fill.light?.intensity = 450
        stage.rootNode.addChildNode(fill)
        let mesh = petal()
        for i in 0..<12 {
            let piece = SCNNode(geometry:mesh)
            let depth = Float((i*7)%11)*0.38-2
            let amplitude = Float(0.35)+Float(i%4)*0.19
            let origin = Float((i*37)%113)/10-5.3
            let speed = 10.0+Double(i%5)*1.7
            let start = Double(i)/12
            let scale = Float(0.48)+Float(i%3)*0.22
            piece.scale = SCNVector3(scale,scale,scale)
            piece.opacity = 0.82
            let drift = SCNAction.customAction(duration:speed) { node,elapsed in
                let u = (Double(elapsed)/speed+start).truncatingRemainder(dividingBy:1)
                let phase = Float(2*Double.pi*u)
                let x = origin+amplitude*sin(phase*2)+0.32*cos(phase*3)
                let y = Float(6.8-13.6*u)+0.18*sin(phase*4)
                node.position = SCNVector3(x,y,depth+0.45*cos(phase))
                node.eulerAngles = SCNVector3(phase*2,phase+0.6*sin(phase*3),phase*3)
            }
            stage.rootNode.addChildNode(piece)
            piece.runAction(.repeatForever(drift))
        }
        view.isPlaying = true
        return view
    }
    func updateUIView(_ view:SCNView,context:Context){}
    static func dismantleUIView(_ view:SCNView,coordinator:()) {view.isPlaying = false;view.scene = nil}
    func petal()->SCNGeometry {
        var points:[SCNVector3] = []
        var normals:[SCNVector3] = []
        var indices:[Int32] = []
        for j in 0...10 {
            let t = Float(j)/10
            let w = 0.108*sin(Float.pi*t)*(0.72+t*0.52)
            for i in 0...6 {
                let u = Float(i)/3-1
                let z = 0.036*u*u+0.085*t*t
                points.append(SCNVector3(u*w,(t-0.5)*0.35,z))
                normals.append(SCNVector3(-0.6*u,-0.5*t,1))
                if j<10 && i<6 {
                    let a = Int32(j*7+i)
                    indices += [a,a+1,a+7,a+1,a+8,a+7]
                }
            }
        }
        let g = SCNGeometry(sources:[SCNGeometrySource(vertices:points),SCNGeometrySource(normals:normals)],elements:[SCNGeometryElement(indices:indices,primitiveType:.triangles)])
        let material = SCNMaterial()
        material.isDoubleSided = true
        material.lightingModel = .blinn
        material.diffuse.contents = UIColor(red:1,green:0.65,blue:0.54,alpha:1)
        material.specular.contents = UIColor(red:1,green:0.92,blue:0.58,alpha:1)
        material.shininess = 0.45
        g.materials = [material]
        return g
    }
}
