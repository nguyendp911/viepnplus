// The still pictures of the companions: widgets, lock screen, the seconds dial and the Live Photo.
// Bundled and driven by art.cjs, which saves what window.shoot returns.
import {FilmPet,stage,THREE} from './film.mjs';
const names=['Cat','Corgi','Rabbit'];let renderer,scene,pet,kit;
window.setup=async kind=>{
  const bytes=async n=>(await fetch('/pets/'+n)).arrayBuffer();
  pet=new FilmPet(await bytes(names[kind]+'.vpet'),await new THREE.TextureLoader().loadAsync('/pets/'+names[kind]+'.jpg'));
  pet.toys(await bytes('Props.vpet'));
  renderer=new THREE.WebGLRenderer({antialias:true,alpha:true,premultipliedAlpha:true,preserveDrawingBuffer:true});
  renderer.setClearColor(0,0);scene=new THREE.Scene();stage(renderer,scene);scene.add(pet.root,pet.yard);
};
const again=()=>{const old=pet;pet=Object.create(FilmPet.prototype);Object.assign(pet,old);
  pet.motion=new old.motion.constructor();const q=old.pose;pet.pose=new q.constructor(q.kind,q.rest,q.parents,q.eyeYaw);};
/// Draws `span` units of height around (x, y), seen a little from above, `turn` degrees from the front.
const draw=(side,x,y,span,turn=0)=>{
  renderer.setSize(side,side,false);const fov=20,d=span/2/Math.tan(fov*Math.PI/360),a=turn*Math.PI/180,cam=new THREE.PerspectiveCamera(fov,1,1,80);
  cam.position.set(x+Math.sin(a)*d*.985,y+d*.17,Math.cos(a)*d*.985);cam.lookAt(x,y,0);renderer.render(scene,cam);return renderer.domElement.toDataURL('image/png');
};
const live=(seconds,rate=60,asleep=false,still=false)=>{for(let i=0;i<Math.round(seconds*rate);i++)pet.step(1/rate,asleep,still);};
// waiting, stroked, eating, playing, sleeping, jumping
window.portrait=f=>{
  again();const p=pet.motion;
  if(f===0)live(1,60,false,true);
  else if(f===4)live(2.5,60,true);
  else {p.radius=.55;p.trigger([0,1,3,2,0,5][f]);live([0,1.02,1.2,1.62,0,.36][f]);}
  return draw(960,p.x,1.5,5.6,[-20,16,30,-48,34,-52][f]);
};
// One lap of the seconds dial, always through the same camera.
window.step=i=>{
  again();const p=pet.motion,r=pet.pose;
  Object.assign(p,{elapsed:2+i*.42,x:[0,.36,.63,.77,.54,0,-.42,-.74,-.56,-.28][i],yaw:[.32,.95,.96,.12,-.68,-1,-1.08,-.42,.62,.72][i],
    height:[0,.14,.06,0,.1,.54,.12,0,.15,.05][i],speed:i===0||i===3||i===7?0:.98,stridePhase:i*Math.PI+1.38,beatTime:0});
  if(i===3||i===7){p.action=1;p.age=.75;}
  for(let n=0;n<40;n++)r.update(p,1/30,false,false);
  pet.apply();return draw(768,0,1.62,4.15);
};
// The Live Photo: 60 frames, 30 a second. Tests/PetRender.swift moves these pictures with the same PawMotion.
let at=0;
window.wake=n=>{
  if(n===0){again();pet.motion.x=-1.5;pet.motion.goal=0;}
  if(n===18)pet.motion.trigger(5);if(n===36)pet.motion.trigger(1);
  pet.step(1/30);pet.root.position.set(0,0,0);pet.ball.visible=pet.dish.visible=false;
  return draw(696,0,1.46,4);
};
window.ready=1;
