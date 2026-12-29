// The memory house in the browser, with the same light sums as App/HomeStage.swift.
import * as THREE from 'three';
const lin=c=>c<=.04045?c/12.92:((c+.055)/1.055)**2.4;
export const uniforms={sky:{value:new THREE.Color()},low:{value:new THREE.Color()},lamp:{value:new THREE.Color()},candle:{value:new THREE.Color()},lantern:{value:new THREE.Color()},wet:{value:0},time:{value:0}};
export function house(buffer,art,wood,clay){
  const dv=new DataView(buffer),n=dv.getUint32(4,true),head=JSON.parse(new TextDecoder().decode(new Uint8Array(buffer,8,n))),base=8+n,root=new THREE.Group(),groups={},mats={};
  for(const t of [art,wood,clay]){t.anisotropy=8;}
  art.colorSpace=THREE.SRGBColorSpace;for(const t of [wood,clay]){t.wrapS=t.wrapT=THREE.RepeatWrapping;}
  const look={wood:[.5,wood],lacquer:[.28,wood],bamboo:[.55,wood],bark:[.95,wood],clay:[.82,clay],brick:[.85,clay],stone:[.85,clay],plaster:[.95,clay],glaze:[.35,clay],grass:[1,clay],glaze2:[.16],gold:[.3,null,1],brass:[.28,null,1],iron:[.35,null,.9],art:[.6,art],leaf:[.6],petal:[.6],fruit:[.35],cloth:[.9],matte:[.8],water:[.05],lantern:[.6],shade:[.7],pane:[1]};
  const make=k=>{
    if(mats[k])return mats[k];const [rough,map,metal]=look[k]??[.8],m=new THREE.MeshStandardMaterial({vertexColors:true,roughness:rough,metalness:metal??0,map:map??null,side:['leaf','petal','cloth','shade','art'].includes(k)?THREE.DoubleSide:THREE.FrontSide,envMapIntensity:1});
    m.onBeforeCompile=s=>{Object.assign(s.uniforms,uniforms);
      s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nattribute vec4 light4;varying vec4 vLight;varying float vUp;').replace('#include <begin_vertex>','#include <begin_vertex>\nvLight=light4*light4*4.;vUp=normal.y;');
      s.fragmentShader=s.fragmentShader.replace('#include <common>','#include <common>\nuniform vec3 sky,low,lamp,candle,lantern;varying vec4 vLight;varying float vUp;')
        .replace('#include <aomap_fragment>',`vec3 soft=mix(low,sky,.5+.5*vUp)*vLight.x+lamp*vLight.y+candle*vLight.z+lantern*vLight.w;
          reflectedLight.indirectDiffuse=diffuseColor.rgb*soft*${metal?'.6':'1.'};reflectedLight.indirectSpecular*=min(1.,dot(soft,vec3(.4)));
          ${k==='lantern'?'totalEmissiveRadiance+=diffuseColor.rgb*lantern*(.10+.5*pow(abs(dot(normalize(vNormal),normalize(vViewPosition))),2.));':''}${k==='shade'?'totalEmissiveRadiance+=diffuseColor.rgb*lamp*.35;':''}`);};
    return mats[k]=m;};
  for(const m of head.meshes){
    const N=m.vertices,o=base+m.offset,g=new THREE.BufferGeometry(),p=new Float32Array(N*3),q=new Float32Array(N*3),c=new Float32Array(N*3),u=new Float32Array(N*2),l=new Float32Array(N*4),us=m.material==='art'?4000:1000;
    for(let i=0;i<N;i++){const a=o+i*24;for(let k=0;k<3;k++){p[i*3+k]=dv.getInt16(a+k*2,true)/2000;q[i*3+k]=dv.getInt8(a+8+k)/127;c[i*3+k]=lin(dv.getUint8(a+12+k)/255);}
      u[i*2]=dv.getInt16(a+16,true)/us;u[i*2+1]=dv.getInt16(a+18,true)/us;for(let k=0;k<4;k++)l[i*4+k]=dv.getUint8(a+20+k)/255;}
    const at=(n,a,k)=>g.setAttribute(n,new THREE.BufferAttribute(a,k));at('position',p,3);at('normal',q,3);at('color',c,3);at('uv',u,2);at('light4',l,4);
    const s=o+N*24;g.setIndex(new THREE.BufferAttribute(m.wide?new Uint32Array(buffer.slice(s,s+m.indices*4)):new Uint16Array(buffer.slice(s,s+m.indices*2)),1));
    const mesh=new THREE.Mesh(g,make(m.material));mesh.castShadow=!['pane','grass','water'].includes(m.material);mesh.receiveShadow=true;mesh.name=m.material;(groups[m.group]??=root.add(groups[m.group]=new THREE.Group())&&groups[m.group]).add(mesh);
  }
  return {root,groups,anchors:head.anchors,mats};
}
export {THREE};
