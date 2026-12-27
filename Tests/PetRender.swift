import SceneKit
import AppKit
import simd

private typealias V=SIMD3<Float>
private struct Ellipsoid {
    let center:V
    let inv:simd_float3x3
    let pigment:V
    let extent:V
    init(_ node:SCNNode,_ rgb:Int){
        let m=node.simdWorldTransform
        center=V(m.columns.3.x,m.columns.3.y,m.columns.3.z)
        let matrix=simd_float3x3(columns:(
            V(m.columns.0.x,m.columns.0.y,m.columns.0.z),
            V(m.columns.1.x,m.columns.1.y,m.columns.1.z),
            V(m.columns.2.x,m.columns.2.y,m.columns.2.z)))
        inv=matrix.inverse
        let axes=matrix.transpose
        extent=V(simd_length(axes.columns.0),simd_length(axes.columns.1),simd_length(axes.columns.2))
        pigment=V(Float(rgb>>16),Float((rgb>>8)&255),Float(rgb&255))
    }
    func intersect(_ o:V,_ dir:V)->Float {
        let p=inv*(o-center),v=inv*dir
        let a=simd_dot(v,v),b=simd_dot(p,v),q=simd_dot(p,p)-1
        let disc=b*b-a*q
        if disc<=0 || b>0 {return .infinity}
        return (-b-sqrt(disc))/a
    }
}

@main struct PetRender {
    static func main()throws {
        for i in 0..<3 {
            let rig=CompanionRig(kind:i)
            for frame in 0..<6 {
                var p=PawMotion()
                p.elapsed=0.6
                p.yaw=[-0.44,0.36,-0.34,0.4,-0.5,0.74][frame]
                p.action=[0,1,3,2,0,5][frame]
                p.age=0.72
                p.throwEnd=1.12
                if frame==5 {p.height=0.39}
                rig.pose(p,sleep:frame==4,still:false)
                var shapes=[Ellipsoid]()
                for node in rig.portraitNodes {
                    node.enumerateChildNodes { child,_ in
                        guard child.geometry is SCNSphere,let name=child.geometry?.firstMaterial?.name,let rgb=Int(name) else{return}
                        shapes.append(Ellipsoid(child,rgb))
                    }
                }
                precondition(shapes.count>28)
                try render(shapes,"Pal3D\(i)_\(frame)")
            }
        }
        print("Pet care: 18 model portraits rendered")
    }
    private static func render(_ parts:[Ellipsoid],_ name:String)throws {
        let size=240
        var low=V(repeating:100),high=V(repeating:-100)
        for part in parts {
            low=simd_min(low,part.center-part.extent)
            high=simd_max(high,part.center+part.extent)
        }
        let mid=(low+high)/2
        let span=max(high.x-low.x,high.y-low.y)*1.12
        let ray=simd_normalize(V(0,-0.15,-1))
        let up=simd_normalize(V(0,1,-0.15))
        let key=simd_normalize(V(-0.6,0.9,0.7))
        let half=simd_normalize(key-ray)
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bitmapFormat:.alphaNonpremultiplied,bytesPerRow:size*4,bitsPerPixel:32)!
        let pixels=bitmap.bitmapData!
        var visible=0
        for y in 0..<size {
            for x in 0..<size {
                let offset=(y*size+x)*4
                let u=(Float(x)+0.5)/Float(size)-0.5
                let v=0.5-(Float(y)+0.5)/Float(size)
                let origin=mid+V(u*span,0,0)+up*(v*span)-ray*8
                var depth=Float.infinity,hit=0
                for (i,part) in parts.enumerated() where abs(part.center.x-origin.x)<=part.extent.x {
                    let d=part.intersect(origin,ray)
                    if d<depth {depth=d;hit=i}
                }
                guard depth.isFinite else {
                    for c in 0..<4 {pixels[offset+c]=0}
                    continue
                }
                visible+=1
                let piece=parts[hit]
                let point=origin+depth*ray
                let normal=simd_normalize(piece.inv.transpose*(piece.inv*(point-piece.center)))
                var diffuse=max(0,simd_dot(normal,key))
                if diffuse>0 {
                    for (i,part) in parts.enumerated() where i != hit {
                        if part.intersect(point+normal*0.003,key).isFinite {diffuse*=0.54;break}
                    }
                }
                let sheen=pow(max(0,simd_dot(normal,half)),36)*26
                let edge=pow(max(0,1+simd_dot(normal,ray)),3)*34
                let light:Float=0.64+0.43*diffuse+0.09*normal.y
                let color=piece.pigment*light+V(repeating:sheen+edge)
                for c in 0..<3 {pixels[offset+c]=UInt8(min(255,max(0,color[c])))}
                pixels[offset+3]=255
            }
        }
        precondition(visible>size*size/10)
        let folder=URL(fileURLWithPath:"Shared/Art.xcassets/"+name+".imageset")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("pet.png"))
        let meta = #"{"images":[{"idiom":"universal","filename":"pet.png","scale":"3x"}],"info":{"author":"xcode","version":1}}"#
        try Data(meta.utf8).write(to:folder.appendingPathComponent("Contents.json"))
    }
}
