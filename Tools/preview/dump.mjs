// Same scenes as Tools/poses/main.swift, through the JavaScript port.
import fs from 'fs';
const {PawPose,PawMotion,PawVec}=await import(process.argv[2]);
const raw=fs.readFileSync(process.argv[3]);
const head=JSON.parse(raw.subarray(8,8+raw.readUInt32LE(4)));
const out=[];
for(const s of JSON.parse(fs.readFileSync(process.argv[4]))) {
  const rig=new PawPose(head.kind,head.bones.map(b=>new PawVec(...b.rest)),head.bones.map(b=>b.parent),head.eyeYaw),p=new PawMotion(),film=[];
  if(s.x!==undefined)p.x=s.x;
  if(s.finger){rig.finger=new PawVec(...s.finger.slice(0,3));rig.reach=s.finger[3];}
  const dt=1/(s.fps??30);
  for(let n=0;n<s.frames;n++) {
    for(const d of s.cues??[])if(d[0]===n)p.trigger(d[1],d[2]??0,d[3]??0);
    p.advance(dt,!!s.sleep,!!s.still,head.kind===2,head.kind===1);rig.update(p,dt,!!s.sleep,!!s.still);
    if(n<(s.from??0)||(n-(s.from??0))%(s.every??1))continue;
    film.push([p.x,p.height,p.z,p.yaw,rig.squash,p.action,p.danceTime,p.dancing?1:0,p.age,p.ballX,p.ballY,...rig.joints.flatMap(j=>[j.at.x,j.at.y,j.at.z,j.turn.x,j.turn.y,j.turn.z,j.turn.w,j.size.x,j.size.y,j.size.z])]);
  }
  out.push(film);
}
console.log(JSON.stringify(out));
