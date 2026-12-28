// Film-style look for the new pets: physical materials, a studio of soft boxes, real shadows.
import * as THREE from 'three';
import {PawPose,PawMotion,PawVec} from './paw.mjs';
const lin=c=>c<=.04045?c/12.92:((c+.055)/1.055)**2.4;
export function studio(renderer){
  const s=new THREE.Scene();
  s.add(new THREE.Mesh(new THREE.SphereGeometry(20,48,32),new THREE.ShaderMaterial({side:THREE.BackSide,vertexShader:'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader:'varying vec3 d;void main(){float h=normalize(d).y;vec3 c=mix(vec3(.34,.24,.18),vec3(.62,.60,.58),smoothstep(-.6,.05,h));c=mix(c,vec3(.72,.80,.95),smoothstep(.0,.9,h));gl_FragColor=vec4(c,1.);}'})));
  const box=(x,y,z,w,h,p,tint)=>{const m=new THREE.Mesh(new THREE.PlaneGeometry(w,h),new THREE.MeshBasicMaterial({color:new THREE.Color(tint).multiplyScalar(p),side:THREE.DoubleSide}));m.position.set(x,y,z);m.lookAt(0,1,0);s.add(m);};
  box(-7,8,8,5.5,6.5,9,0xfff0dc);box(9,4,5,2.2,6,3.2,0xdfeaff);box(5,7,-9,7,4,6,0xffe2c4);box(-9,3,-5,3,6,3,0xcfe0ff);
  const p=new THREE.PMREMGenerator(renderer),t=p.fromScene(s,.015).texture;p.dispose();return t;
}
export class FilmPet {
  constructor(buffer,map){
    const dv=new DataView(buffer),n=dv.getUint32(4,true),head=this.head=JSON.parse(new TextDecoder().decode(new Uint8Array(buffer,8,n))),base=8+n;
    this.kind=head.kind;this.root=new THREE.Group();this.motion=new PawMotion();
    this.pose=new PawPose(head.kind,head.bones.map(b=>new PawVec(...b.rest)),head.bones.map(b=>b.parent),head.eyeYaw);
    this.bones=head.bones.map(()=>new THREE.Bone());
    head.bones.forEach((b,i)=>(b.parent>=0?this.bones[b.parent]:this.root).add(this.bones[i]));
    const skeleton=new THREE.Skeleton(this.bones,head.bones.map(b=>new THREE.Matrix4().makeTranslation(-b.rest[0],-b.rest[1],-b.rest[2])));
    map.flipY=false;map.colorSpace=THREE.SRGBColorSpace;map.anisotropy=8;
    const P=THREE.MeshPhysicalMaterial,k=this.kind,mats={
      coat:new P({map,roughness:.60,sheen:.5,sheenRoughness:.42,sheenColor:new THREE.Color([0xffb070,0xffb070,0xfff0ea][k]),envMapIntensity:.85}),
      eye:new P({vertexColors:true,roughness:.35,clearcoat:1,clearcoatRoughness:.02,envMapIntensity:1.0}),
      gloss:new P({vertexColors:true,roughness:.32,clearcoat:.7,clearcoatRoughness:.18}),
      matte:new P({vertexColors:true,roughness:.6,side:THREE.DoubleSide}),
      scarf:new P({vertexColors:true,side:THREE.DoubleSide,color:[0x0f9b86,0xd8322f,0xf2a01e][k],roughness:.45,clearcoat:.25,clearcoatRoughness:.4}),
      gold:new P({vertexColors:true,metalness:1,roughness:.20,envMapIntensity:1.25})};
    this.parts={};
    for(const m of head.meshes){
      const N=m.vertices,S=head.stride,o=base+m.offset,g=new THREE.BufferGeometry();
      const p=new Float32Array(N*3),q=new Float32Array(N*3),c=new Float32Array(N*3),u=new Float32Array(N*2),j=new Uint8Array(N*4),w=new Float32Array(N*4);
      for(let i=0;i<N;i++){const a=o+i*S;
        for(let k=0;k<3;k++){p[i*3+k]=dv.getInt16(a+k*2,true)/8192;q[i*3+k]=dv.getInt8(a+8+k)/127;c[i*3+k]=lin(dv.getUint8(a+16+k)/255);}
        u[i*2]=dv.getUint16(a+20,true)/65535;u[i*2+1]=dv.getUint16(a+22,true)/65535;
        for(let k=0;k<4;k++){j[i*4+k]=dv.getUint8(a+24+k);w[i*4+k]=dv.getUint8(a+28+k)/255;}}
      const at=(n,a,k)=>g.setAttribute(n,new THREE.BufferAttribute(a,k));at('position',p,3);at('normal',q,3);at('color',c,3);at('uv',u,2);at('skinIndex',j,4);at('skinWeight',w,4);
      g.setIndex(new THREE.BufferAttribute(new Uint16Array(buffer.slice(o+N*S,o+N*S+m.indices*2)),1));
      const s=new THREE.SkinnedMesh(g,mats[m.material]);s.bind(skeleton,new THREE.Matrix4());s.frustumCulled=false;s.castShadow=true;s.receiveShadow=m.name!=='eye';this.root.add(s);this.parts[m.name]=s;
    }
    if(this.parts.bow)this.dress(false,false);
  }
  step(dt,sleep=false,still=false){
    const p=this.motion,r=this.pose;p.advance(dt,sleep,still,this.kind===2,this.kind===1);r.update(p,dt,sleep,still);this.apply();
  }
  toys(buffer){
    const kit=new FilmPet(buffer,new THREE.Texture()),group=n=>{const g=new THREE.Group();for(const p of n){const m=kit.parts[p],s=new THREE.Mesh(m.geometry,m.material);s.castShadow=s.receiveShadow=true;g.add(s);}g.visible=false;return g;};
    kit.parts.bowl.material.color.copy(this.parts.scarf.material.color);
    this.dish=group(['bowl','food']);this.ball=group(['ball']);this.yard=new THREE.Group();this.yard.add(this.dish,this.ball);
  }
  play(){
    const p=this.motion,smooth=v=>{v=Math.min(1,Math.max(0,v));return v*v*(3-2*v);};
    this.dish.visible=p.action===3;this.dish.scale.setScalar(Math.max(.01,1.22*smooth(p.age/.22)*(1-smooth((p.age-1.86)/.14))));
    this.dish.position.set(p.x,0,p.z+[1.50,1.74,1.34][this.kind]);
    this.ball.visible=p.action===2;const l=this.pose.mouth();this.root.updateMatrixWorld();
    const held=this.root.localToWorld(new THREE.Vector3(l.x,l.y,l.z));if(this.yard.parent)this.yard.parent.worldToLocal(held);
    this.ball.position.set(p.ballX,p.ballY,p.z+.75).lerp(held,smooth((p.age-.62)/.18));this.ball.rotation.set(.4,0,Math.min(.8,p.age)*14);
  }
  dress(bow,crown){this.parts.bow.visible=bow;this.parts.crown.visible=this.parts.gems.visible=crown;}
  apply(){
    const p=this.motion,r=this.pose;
    r.joints.forEach((j,i)=>{const b=this.bones[i];b.position.set(j.at.x,j.at.y,j.at.z);b.quaternion.set(j.turn.x,j.turn.y,j.turn.z,j.turn.w);b.scale.set(j.size.x,j.size.y,j.size.z);});
    const u=Math.min(1,Math.max(0,(p.danceTime-.36)/.85)),twist=this.kind===0&&p.dancing?u*u*(3-2*u)*2*Math.PI:0;
    this.root.position.set(p.x,p.height,p.z);this.root.rotation.y=p.yaw+twist;this.root.scale.set(1+.5*r.squash,1-r.squash,1+.5*r.squash);
    if(this.yard)this.play();
  }
}
export function stage(renderer,scene){
  renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=.98;
  renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;
  scene.environment=studio(renderer);scene.environmentIntensity=.80;
  const key=new THREE.DirectionalLight(0xfff0dd,2.5);key.position.set(-4.5,7.5,6);key.castShadow=true;key.shadow.mapSize.set(2048,2048);key.shadow.radius=7;key.shadow.normalBias=.03;key.shadow.bias=-.0004;
  Object.assign(key.shadow.camera,{left:-3.4,right:3.4,top:3.6,bottom:-2.4,near:1,far:20});
  const rim=new THREE.DirectionalLight(0xffd9b0,1.9);rim.position.set(4,5,-6);
  scene.add(key,rim);return key;
}
export {THREE};
