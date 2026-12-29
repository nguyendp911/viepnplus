import SceneKit
import UIKit

/// Points of the house with the light that Tools/blender/house.py measured in each of them.
/// Sixteen numbers a point: place, normal, colour, picture place, then open sky, lamps, candles and lanterns.
struct HomeMesh {
    static let stride=16
    var shape=[Float]()
    var index=[UInt32]()
    var count:Int {shape.count/Self.stride}
    mutating func add(_ p:SIMD3<Float>,_ n:SIMD3<Float>,_ c:SIMD3<Float>,_ uv:SIMD2<Float>,_ light:SIMD4<Float>) {
        shape.append(contentsOf:[p.x,p.y,p.z,n.x,n.y,n.z,c.x,c.y,c.z,1,uv.x,uv.y,light.x,light.y,light.z,light.w])
    }
    func geometry()->SCNGeometry {
        let bytes=index.withUnsafeBytes{Data($0)}
        return Self.geometry(shape,SCNGeometryElement(data:bytes,primitiveType:.triangles,primitiveCount:index.count/3,bytesPerIndex:4))
    }
    static func geometry(_ shape:[Float],_ element:SCNGeometryElement)->SCNGeometry {
        let packed=shape.withUnsafeBytes{Data($0)},n=shape.count/stride
        func source(_ semantic:SCNGeometrySource.Semantic,_ parts:Int,_ offset:Int)->SCNGeometrySource {
            SCNGeometrySource(data:packed,semantic:semantic,vectorCount:n,usesFloatComponents:true,componentsPerVector:parts,
                              bytesPerComponent:4,dataOffset:offset*4,dataStride:stride*4)
        }
        return SCNGeometry(sources:[source(.vertex,3,0),source(.normal,3,3),source(.color,4,6),source(.texcoord,2,10),source(.texcoord,2,12),source(.texcoord,2,14)],elements:[element])
    }
}

final class HomeModel {
    struct Anchor {
        let at:SIMD3<Float>
        let yaw:Float,wide:Float,high:Float
        /// The same place with an edge added all around.
        func wider(_ edge:Float)->Anchor {Anchor(at:at,yaw:yaw,wide:wide+edge,high:high+edge)}
    }
    struct Flower {
        let at:SIMD3<Float>,way:SIMD3<Float>
        let size:Float,order:Float
    }
    struct Part {
        let group:String,material:String
        let mesh:SCNGeometry
    }
    private struct Header:Decodable {
        struct Mesh:Decodable {let group:String,material:String;let vertices:Int,indices:Int,offset:Int;let wide:Bool}
        let stride:Int
        let meshes:[Mesh]
        let anchors:[String:[[Float]]]
    }
    let parts:[Part]
    let anchors:[String:[Anchor]]
    let flowers:[String:[Flower]]
    static let linear:[Float]=(0..<256).map{
        let c=Float($0)/255
        return c<=0.04045 ? c/12.92:pow((c+0.055)/1.055,2.4)
    }
    /// Reading takes a moment, so call it away from the main thread.
    init?(_ data:Data) {
        guard data.count>8,data.prefix(4)==Data("VHUS".utf8) else{return nil}
        let size=Int(data.withUnsafeBytes{$0.loadUnaligned(fromByteOffset:4,as:UInt32.self)})
        guard data.count>8+size,let head=try? JSONDecoder().decode(Header.self,from:data.subdata(in:8..<8+size)),head.stride==24 else{return nil}
        var places=[String:[Anchor]](),blooms=[String:[Flower]]()
        for (name,rows) in head.anchors {
            if name.hasPrefix("bloom.") {
                blooms[String(name.dropFirst(6))]=rows.filter{$0.count==8}.map{Flower(at:SIMD3($0[0],$0[1],$0[2]),way:SIMD3($0[3],$0[4],$0[5]),size:$0[6],order:$0[7])}
            } else {
                places[name]=rows.filter{$0.count==6}.map{Anchor(at:SIMD3($0[0],$0[1],$0[2]),yaw:$0[3],wide:$0[4],high:$0[5])}
            }
        }
        anchors=places;flowers=blooms
        parts=head.meshes.map{Part(group:$0.group,material:$0.material,mesh:HomeModel.read($0,data,8+size))}
    }
    private static func read(_ mesh:Header.Mesh,_ data:Data,_ base:Int)->SCNGeometry {
        let n=mesh.vertices,start=base+mesh.offset,fine:Float=mesh.material=="art" ? 4000:1000
        var shape=[Float](repeating:0,count:n*HomeMesh.stride)
        data.withUnsafeBytes{raw in
            shape.withUnsafeMutableBufferPointer{out in
                for i in 0..<n {
                    let at=start+i*24,o=i*HomeMesh.stride
                    for k in 0..<3 {
                        out[o+k]=Float(raw.loadUnaligned(fromByteOffset:at+k*2,as:Int16.self))/2000
                        out[o+3+k]=Float(raw.loadUnaligned(fromByteOffset:at+8+k,as:Int8.self))/127
                        out[o+6+k]=linear[Int(raw[at+12+k])]
                    }
                    out[o+9]=1
                    out[o+10]=Float(raw.loadUnaligned(fromByteOffset:at+16,as:Int16.self))/fine
                    out[o+11]=Float(raw.loadUnaligned(fromByteOffset:at+18,as:Int16.self))/fine
                    for k in 0..<4 {
                        let s=Float(raw[at+20+k])/255
                        out[o+12+k]=s*s*4
                    }
                }
            }
        }
        let first=start+n*24,wide=mesh.wide ? 4:2
        let element=SCNGeometryElement(data:data.subdata(in:first..<first+mesh.indices*wide),primitiveType:.triangles,primitiveCount:mesh.indices/3,bytesPerIndex:wide)
        return HomeMesh.geometry(shape,element)
    }
    static func load()->HomeModel? {
        guard let url=Bundle.main.url(forResource:"House",withExtension:"vhus"),let data=try? Data(contentsOf:url,options:.mappedIfSafe) else{return nil}
        return HomeModel(data)
    }

    // MARK: Things the family brings into the house
    /// A picture hanging at an anchor. Its light is what the wall around it gets.
    static func panel(_ a:Anchor,_ light:SIMD4<Float>,lift:Float=0.004,fit:Float?=nil)->SCNGeometry {
        var m=HomeMesh()
        let across=SIMD3<Float>(cos(a.yaw),0,-sin(a.yaw)),out=SIMD3<Float>(sin(a.yaw),0,cos(a.yaw))
        let w=a.wide/2,h=a.high/2
        // Cuts a picture of another shape instead of squeezing it.
        var cut=SIMD2<Float>(0,0)
        if let shape=fit {
            let frame=a.wide/a.high
            if shape>frame {cut.x=(1-frame/shape)/2} else {cut.y=(1-shape/frame)/2}
        }
        for (x,y) in [(Float(-1),Float(1)),(1,1),(1,-1),(-1,-1)] {
            let p=a.at+across*(x*w)+SIMD3<Float>(0,y*h,0)+out*lift
            let u=x<0 ? cut.x:1-cut.x,v=y>0 ? cut.y:1-cut.y
            m.add(p,out,SIMD3(1,1,1),SIMD2(u,v),light)
        }
        m.index=[0,2,1,0,3,2]
        return m.geometry()
    }
    /// All the blossoms of one little tree. A bud opens when its turn has come and the last ones wait for the first day of Tết.
    static func blossoms(_ flowers:[Flower],_ open:Double,_ colour:Int)->SCNGeometry? {
        var m=HomeMesh()
        func tint(_ hex:Int)->SIMD3<Float> {SIMD3(linear[(hex>>16)&255],linear[(hex>>8)&255],linear[hex&255])}
        let petal=tint(colour),heart=tint(0xE79A1C),bud=petal*SIMD3<Float>(0.80,0.62,0.62)
        for (i,f) in flowers.enumerated() {
            let turn=(Float(open)*1.18-f.order)/0.18
            guard turn>0 else{continue}
            let k=min(1,turn),up=simd_normalize(f.way)
            let side=simd_normalize(simd_cross(abs(up.y)<0.9 ? SIMD3<Float>(0,1,0):SIMD3<Float>(1,0,0),up)),front=simd_cross(up,side)
            // A bud is small and upright, an open flower wide and flat.
            let r=f.size*(0.42+0.58*k),lift=0.95-0.70*k
            let shade:Float=0.88+0.16*Float(i%5)/4,c=(bud+(petal-bud)*k)*shade
            let light=SIMD4<Float>(0.86,0.05,0.02,0.45)
            for q in 0..<5 {
                let a=Float(q)*2*Float.pi/5+Float(i)
                let d=side*cos(a)+front*sin(a),w=side*(-sin(a))+front*cos(a)
                let base=UInt32(m.count),n=simd_normalize(up-d*0.3)
                let inner=c*SIMD3<Float>(0.95,0.72,0.75)
                m.add(f.at+d*(0.10*r),n,inner,SIMD2(0,0),light)
                m.add(f.at+d*(0.62*r)+w*(0.36*r)+up*(lift*0.5*r),n,c,SIMD2(0,0),light)
                m.add(f.at+d*(0.62*r)-w*(0.36*r)+up*(lift*0.5*r),n,c,SIMD2(0,0),light)
                m.add(f.at+d*r+up*(lift*0.8*r),n,c,SIMD2(0,0),light)
                m.index+=[base,base+1,base+3,base,base+3,base+2]
            }
            guard k>0.5 else{continue}
            let base=UInt32(m.count),top=f.at+up*(0.26*r)
            m.add(top,up,heart,SIMD2(0,0),light)
            for q in 0..<5 {
                let a=Float(q)*2*Float.pi/5
                m.add(f.at+(side*cos(a)+front*sin(a))*(0.20*r)+up*(0.10*r),up,heart,SIMD2(0,0),light)
            }
            for q in 0..<5 {m.index+=[base,base+1+UInt32(q),base+1+UInt32((q+1)%5)]}
        }
        return m.index.isEmpty ? nil:m.geometry()
    }
}

/// Physical materials that read the measured light and take the colours of the hour from HomeLight.
@MainActor final class HomeLook {
    private var shelf=[String:SCNMaterial]()
    private var pictures=[String:[SCNMaterial]]()
    private struct Finish {
        var rough=0.8,metal=0.0
        var image:String?
        var both=false
    }
    private static let finishes:[String:Finish]=[
        "wood":Finish(rough:0.50,image:"HouseWood"),"lacquer":Finish(rough:0.28,image:"HouseWood"),"bamboo":Finish(rough:0.55,image:"HouseWood"),"bark":Finish(rough:0.95,image:"HouseWood"),
        "clay":Finish(rough:0.82,image:"HouseClay"),"brick":Finish(rough:0.85,image:"HouseClay"),"stone":Finish(rough:0.85,image:"HouseClay"),"plaster":Finish(rough:0.95,image:"HouseClay"),
        "glaze":Finish(rough:0.35,image:"HouseClay"),"grass":Finish(rough:1,image:"HouseClay"),"glaze2":Finish(rough:0.16),"gold":Finish(rough:0.30,metal:1),"brass":Finish(rough:0.28,metal:1),
        "iron":Finish(rough:0.35,metal:0.9),"art":Finish(rough:0.60,image:"House",both:true),"leaf":Finish(rough:0.60,both:true),"petal":Finish(rough:0.60,both:true),"fruit":Finish(rough:0.35),
        "cloth":Finish(rough:0.90,both:true),"matte":Finish(rough:0.80),"water":Finish(rough:0.05),"lantern":Finish(rough:0.60),"shade":Finish(rough:0.70,both:true),"pane":Finish(rough:1)]
    private static func dot(_ c:UIColor)->UIImage {
        let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=true;f.preferredRange = .standard
        return UIGraphicsImageRenderer(size:CGSize(width:4,height:4),format:f).image{c.setFill();$0.fill(CGRect(x:0,y:0,width:4,height:4))}
    }
    private static let white=dot(.white),black=dot(.black)
    /// The measured light travels in the picture places of two blank pictures.
    private static func surface(_ name:String,metal:Bool)->String {
        var code="""
        #pragma arguments
        float3 uSky;
        float3 uLow;
        float3 uLamp;
        float3 uCandle;
        float3 uLantern;
        float uShine;
        float uWet;
        #pragma body
        float2 bakeA=_surface.multiplyTexcoord;
        float2 bakeB=_surface.emissionTexcoord;
        float bakeUp=(scn_frame.inverseViewTransform*float4(_surface.normal,0.0)).y;
        float3 bakeSoft=mix(uLow,uSky,0.5+0.5*bakeUp)*bakeA.x+uLamp*bakeA.y+uCandle*bakeB.x+uLantern*bakeB.y;
        float3 bakeTint=_surface.diffuse.rgb;
        float3 bakeGlow=bakeTint*bakeSoft*\(metal ? "0.6":"1.0");

        """
        if name=="lantern" {code+="bakeGlow+=bakeTint*uLantern*(0.12+0.55*pow(abs(dot(normalize(_surface.normal),normalize(_surface.view))),2.0));\n"}
        if name=="shade" {code+="bakeGlow+=bakeTint*uLamp*0.35;\n"}
        if ["brick","stone","glaze","clay"].contains(name) {
            code+="float bakeRain=uWet*saturate(bakeUp)*saturate(bakeA.x*1.6-0.3);\nbakeGlow*=1.0-0.30*bakeRain;\n_surface.diffuse.rgb*=1.0-0.30*bakeRain;\n_surface.roughness=mix(_surface.roughness,0.12,bakeRain);\n"
        }
        code+="""
        _surface.multiply=float4(1.0);
        _surface.emission=float4(bakeGlow,1.0);
        _surface.ambientOcclusion=min(1.0,dot(bakeSoft,float3(0.4)))*uShine;
        """
        return code
    }
    private static func film(_ name:String)->String {
        guard name=="grass" else{return PalLook.film(nil)}
        // The lawn runs out into the painted fields.
        return "#pragma arguments\nfloat3 uFar;\n#pragma body\n"+PalLook.film(nil)+"\nfloat bakeEdge=length(_surface.diffuseTexcoord*2.0-float2(0.0,0.5));\n_output.color.rgb=mix(_output.color.rgb,uFar,smoothstep(8.6,13.0,bakeEdge));\n"
    }
    private func make(_ name:String)->SCNMaterial {
        let f=Self.finishes[name] ?? Finish(),m=SCNMaterial()
        m.name=name
        m.lightingModel = .physicallyBased
        m.roughness.contents=f.rough
        m.metalness.contents=f.metal
        m.isDoubleSided=f.both
        m.diffuse.contents=Self.white
        if let image=f.image,let url=Bundle.main.url(forResource:image,withExtension:"jpg") {
            m.diffuse.contents=UIImage(contentsOfFile:url.path)
            m.diffuse.mipFilter = .linear
            m.diffuse.maxAnisotropy=8
            if image != "House" {m.diffuse.wrapS = .repeat;m.diffuse.wrapT = .repeat}
        }
        m.multiply.contents=Self.white
        m.multiply.mappingChannel=1
        m.emission.contents=Self.black
        m.emission.mappingChannel=2
        m.shaderModifiers=[.surface:Self.surface(name,metal:f.metal>0.5),.fragment:Self.film(name)]
        if name=="grass" {tint(m,"uFar",Tint(0.3,0.4,0.2))}
        return m
    }
    func material(_ name:String)->SCNMaterial {
        if let m=shelf[name] {return m}
        let m=make(name)
        shelf[name]=m
        return m
    }
    func picture(_ image:UIImage,owner:String,gloss:Double=0.35)->SCNMaterial {
        let m=make("picture")
        m.diffuse.contents=image
        m.diffuse.mipFilter = .linear
        m.diffuse.maxAnisotropy=8
        m.diffuse.wrapS = .clamp
        m.diffuse.wrapT = .clamp
        m.roughness.contents=gloss
        m.isDoubleSided=true
        pictures[owner,default:[]].append(m)
        return m
    }
    func forget(_ owner:String) {pictures[owner]=nil}
    private func tint(_ m:SCNMaterial,_ key:String,_ c:Tint) {
        m.setValue(NSValue(scnVector3:SCNVector3(Float(c.x),Float(c.y),Float(c.z))),forKey:key)
    }
    struct Glow:Equatable {
        var sky:Tint,low:Tint,lamp:Tint,candle:Tint,lantern:Tint,far:Tint
        var shine:Double,wet:Double
    }
    func shine(_ g:Glow) {
        for m in Array(shelf.values)+pictures.values.flatMap({$0}) {
            tint(m,"uSky",g.sky);tint(m,"uLow",g.low);tint(m,"uLamp",g.lamp);tint(m,"uCandle",g.candle);tint(m,"uLantern",g.lantern)
            m.setValue(NSNumber(value:Float(g.shine)),forKey:"uShine")
            m.setValue(NSNumber(value:Float(g.wet)),forKey:"uWet")
            if m.name=="grass" {tint(m,"uFar",g.far)}
        }
    }
}
