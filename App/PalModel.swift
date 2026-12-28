import SceneKit
import UIKit

/// A companion or its toys as Tools/blender/film.py writes them: a JSON header, then packed vertices.
final class PalModel {
    private struct Header:Decodable {
        struct Bone:Decodable {let parent:Int;let rest:[Double]}
        struct Mesh:Decodable {let name:String;let material:String;let vertices:Int;let indices:Int;let offset:Int}
        let eyeYaw:Double,stride:Int
        let bones:[Bone],meshes:[Mesh]
    }
    struct Part {
        let name:String,material:String
        let sources:[SCNGeometrySource],element:SCNGeometryElement
        let weights:SCNGeometrySource,joints:SCNGeometrySource
    }
    let eyeYaw:Double
    let rest:[PawVec]
    let parents:[Int]
    let parts:[Part]
    private static var shelf=[String:PalModel]()
    private static var coats=[Int:UIImage]()
    static let names=["Cat","Corgi","Rabbit"]
    /// The buffers are shared: the room, the island and the previews show the same model.
    static func named(_ name:String)->PalModel {
        if let model=shelf[name] {return model}
        guard let url=Bundle.main.url(forResource:name,withExtension:"vpet"),
              let data=try? Data(contentsOf:url),let model=PalModel(data) else{fatalError("Missing model "+name)}
        shelf[name]=model
        return model
    }
    static func coat(_ kind:Int)->UIImage? {
        if let image=coats[kind] {return image}
        guard let url=Bundle.main.url(forResource:names[kind],withExtension:"jpg") else{return nil}
        let image=UIImage(contentsOfFile:url.path)
        coats[kind]=image
        return image
    }
    private init?(_ data:Data) {
        guard data.count>8,data.prefix(4)==Data("VPET".utf8) else{return nil}
        let size=Int(data.withUnsafeBytes{$0.loadUnaligned(fromByteOffset:4,as:UInt32.self)})
        guard data.count>8+size,let head=try? JSONDecoder().decode(Header.self,from:data.subdata(in:8..<8+size)),head.stride==32 else{return nil}
        eyeYaw=head.eyeYaw
        rest=head.bones.map{PawVec($0.rest[0],$0.rest[1],$0.rest[2])}
        parents=head.bones.map(\.parent)
        parts=head.meshes.map{PalModel.part($0,data,8+size)}
    }
    private static func part(_ mesh:Header.Mesh,_ data:Data,_ base:Int)->Part {
        let n=mesh.vertices,start=base+mesh.offset
        var shape=[Float](),weight=[Float](),joint=[UInt16]()
        shape.reserveCapacity(n*12);weight.reserveCapacity(n*4);joint.reserveCapacity(n*4)
        data.withUnsafeBytes{raw in
            for i in 0..<n {
                let at=start+i*32
                for k in 0..<3 {shape.append(Float(raw.loadUnaligned(fromByteOffset:at+k*2,as:Int16.self))/8192)}
                for k in 0..<3 {shape.append(Float(raw.loadUnaligned(fromByteOffset:at+8+k,as:Int8.self))/127)}
                // SceneKit multiplies vertex colours in linear light, the file keeps them in sRGB.
                for k in 0..<3 {shape.append(linear[Int(raw[at+16+k])])}
                shape.append(1)
                for k in 0..<2 {shape.append(Float(raw.loadUnaligned(fromByteOffset:at+20+k*2,as:UInt16.self))/65535)}
                var sum:Float=0
                for k in 0..<4 {sum+=Float(raw[at+28+k])}
                for k in 0..<4 {
                    joint.append(UInt16(raw[at+24+k]))
                    weight.append(Float(raw[at+28+k])/max(1,sum))
                }
            }
        }
        let packed=shape.withUnsafeBytes{Data($0)}
        func source(_ semantic:SCNGeometrySource.Semantic,_ count:Int,_ offset:Int)->SCNGeometrySource {
            SCNGeometrySource(data:packed,semantic:semantic,vectorCount:n,usesFloatComponents:true,componentsPerVector:count,
                              bytesPerComponent:4,dataOffset:offset*4,dataStride:48)
        }
        let first=start+n*32
        let element=SCNGeometryElement(data:data.subdata(in:first..<first+mesh.indices*2),primitiveType:.triangles,
                                       primitiveCount:mesh.indices/3,bytesPerIndex:2)
        let weights=SCNGeometrySource(data:weight.withUnsafeBytes{Data($0)},semantic:.boneWeights,vectorCount:n,usesFloatComponents:true,
                                      componentsPerVector:4,bytesPerComponent:4,dataOffset:0,dataStride:16)
        let joints=SCNGeometrySource(data:joint.withUnsafeBytes{Data($0)},semantic:.boneIndices,vectorCount:n,usesFloatComponents:false,
                                     componentsPerVector:4,bytesPerComponent:2,dataOffset:0,dataStride:8)
        return Part(name:mesh.name,material:mesh.material,
                    sources:[source(.vertex,3,0),source(.normal,3,3),source(.color,4,6),source(.texcoord,2,10)],
                    element:element,weights:weights,joints:joints)
    }
    private static let linear:[Float]=(0..<256).map{
        let c=Float($0)/255
        return c<=0.04045 ? c/12.92:pow((c+0.055)/1.055,2.4)
    }
}

/// Physical materials with the film curve of the Blender study, so that highlights roll off instead of clipping.
enum PalLook {
    static func colour(_ rgb:Int)->UIColor {
        UIColor(red:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
    }
    /// A soft edge light for fur, then the ACES curve.
    private static func film(_ sheen:(Double,Double,Double)?)->String {
        var code="float3 tone=_output.color.rgb;\n"
        if let s=sheen {
            code+="float edge=pow(1.0-saturate(dot(normalize(_surface.normal),normalize(_surface.view))),3.0);\n"
            code+="tone+=edge*(tone+float3(0.03))*float3(\(s.0),\(s.1),\(s.2));\n"
        }
        code+="""
        tone*=1.633;
        float3 a=float3(dot(tone,float3(0.59719,0.35458,0.04823)),dot(tone,float3(0.07600,0.90834,0.01566)),dot(tone,float3(0.02840,0.13383,0.83777)));
        float3 b=(a*(a+0.0245786)-0.000090537)/(a*(0.983729*a+0.4329510)+0.238081);
        float3 c=float3(dot(b,float3(1.60475,-0.53108,-0.07367)),dot(b,float3(-0.10208,1.10813,-0.00605)),dot(b,float3(-0.00327,-0.07276,1.07602)));
        _output.color.rgb=saturate(c)*_output.color.a;
        """
        return code
    }
    static func material(_ name:String,kind:Int,cloth:UIColor)->SCNMaterial {
        let m=SCNMaterial()
        m.lightingModel = .physicallyBased
        m.name=name
        m.metalness.contents=0.0
        m.diffuse.contents=UIColor.white
        var sheen:(Double,Double,Double)?
        func gloss(_ rough:Double,_ coat:Double,_ coatRough:Double) {
            m.roughness.contents=rough
            m.clearCoat.contents=coat
            m.clearCoatRoughness.contents=coatRough
        }
        switch name {
        case "coat":
            m.diffuse.contents=PalModel.coat(kind)
            m.diffuse.mipFilter = .linear
            m.diffuse.maxAnisotropy=8
            m.roughness.contents=0.62
            sheen=[(0.62,0.44,0.28),(0.62,0.44,0.28),(0.42,0.39,0.36)][kind]
        case "eye":gloss(0.35,1,0.03)
        case "gloss":gloss(0.32,0.7,0.18)
        case "scarf":
            m.diffuse.contents=cloth
            m.isDoubleSided=true
            gloss(0.45,0.25,0.4)
        case "gold":
            m.metalness.contents=1.0
            m.roughness.contents=0.22
        default:
            m.roughness.contents=0.6
            m.isDoubleSided=true
        }
        m.shaderModifiers=[.fragment:film(sheen)]
        return m
    }
    /// The soft boxes only touch physical materials, so the rest of a scene keeps its own light.
    static func surround(_ scene:SCNScene,_ power:CGFloat) {
        guard let url=Bundle.main.url(forResource:"Studio",withExtension:"hdr") else{return}
        scene.lightingEnvironment.contents=url
        scene.lightingEnvironment.intensity=power
    }
    static let shade:UIImage={
        let format=UIGraphicsImageRendererFormat()
        format.scale=1;format.opaque=false
        return UIGraphicsImageRenderer(size:CGSize(width:128,height:128),format:format).image{context in
            let stops:[CGFloat]=[0,0.30,0.55,0.78,1]
            let colours=[0.62,0.50,0.25,0.07,0].map{UIColor(red:0.05,green:0.07,blue:0.08,alpha:$0).cgColor} as CFArray
            guard let g=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colours,locations:stops) else{return}
            let middle=CGPoint(x:64,y:64)
            context.cgContext.drawRadialGradient(g,startCenter:middle,startRadius:0,endCenter:middle,endRadius:64,options:[])
        }
    }()
}
