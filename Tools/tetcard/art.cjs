// Paints the layers of the Tet card as paper cuts with gold rims, in Chromium.
// node art.cjs <Charm-Bold.ttf> <out folder>. The font (SIL OFL, google/fonts) is only used for the titles in the pictures.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path')
const [font,out]=process.argv.slice(2)
const root=path.join(__dirname,'../..')
const W=1240,H=1920
const uri=(f,t='image/png')=>`data:${t};base64,${fs.readFileSync(f).toString('base64')}`
const botany=uri(root+'/Artwork/Botanical.png'),wind=uri(root+'/Artwork/Wind.png')

const themes=[
 {sky:['#0b1033','#1c1d5c','#4a2468','#a03c5c'],glow:'#ff9d6a',far:['#3a2163','#2b1a52'],mid:['#26164a','#170f36'],ground:['#8f1a2b','#6d1020','#4c0a18'],rim:'#f3c66b',stars:true,town:'citadel'},
 {sky:['#6d0710','#a01219','#cf3527','#f08a55'],glow:'#ffd08a',far:['#b3252a','#961a22'],mid:['#7f0f18','#640a12'],ground:['#b01c22','#8a1119','#5e0911'],rim:'#ffd98a',stars:false,town:'turtle'},
 {sky:['#06382f','#0c5a48','#2f8a63','#d9b85a'],glow:'#ffe48f',far:['#1c6b52','#14573f'],mid:['#0d4636','#08352a'],ground:['#a51d22','#7f121a','#570a12'],rim:'#ffdc84',stars:false,town:'market'}]

let seed=7
const rnd=()=>{seed=(seed*16807)%2147483647;return seed/2147483647}
const f=n=>n.toFixed(1)
/** A ridge from left to right as a smooth closed path. */
function ridge(base,height,steps,shift){
  const p=[];for(let i=0;i<=steps;i++)p.push([W*i/steps,base-height*(0.5+0.5*Math.sin(i*1.9+shift))*(0.55+0.45*rnd())])
  let d=`M0,${H}L0,${f(p[0][1])}`
  for(let i=1;i<p.length;i++){const a=p[i-1],b=p[i],m=(a[0]+b[0])/2;d+=`C${f(m)},${f(a[1])} ${f(m)},${f(b[1])} ${f(b[0])},${f(b[1])}`}
  return d+`L${W},${H}Z`
}
/** The curled cloud of old brocades: three scrolls on a flat foot. */
function cloud(x,y,s,fill,rim,flip=1){
  const spiral=(cx,cy,r,dir)=>{let d='';for(let i=0;i<=40;i++){const a=i/40*Math.PI*3.1,q=r*(1-i/46);d+=(i?'L':'M')+f(cx+dir*q*Math.cos(a-Math.PI/2))+','+f(cy+q*Math.sin(a-Math.PI/2))}return d}
  const body='M-190,40 C-240,40 -240,-18 -188,-20 C-186,-74 -112,-88 -84,-48 C-70,-126 54,-130 70,-48 C104,-84 176,-64 172,-14 C226,-14 232,40 184,40 Z'
  return `<g transform="translate(${x} ${y}) scale(${s*flip} ${s})"><path d="${body}" fill="${fill}" stroke="${rim}" stroke-width="5" stroke-linejoin="round"/>
  <g fill="none" stroke="${rim}" stroke-width="4.5" stroke-linecap="round"><path d="${spiral(-8,-50,42,1)}"/><path d="${spiral(-136,-24,30,-1)}"/><path d="${spiral(122,-20,30,1)}"/><path d="M-96,24 H90"/></g></g>`
}
/** A tiled roof with upturned corners. */
function roof(cx,y,w,h,lift=26){
  const a=w/2
  return `M${cx-a},${y-lift} C${cx-a*0.86},${y+2} ${cx-a*0.62},${y-h*0.42} ${cx-a*0.42},${y-h} H${cx+a*0.42} C${cx+a*0.62},${y-h*0.42} ${cx+a*0.86},${y+2} ${cx+a},${y-lift} C${cx+a*0.94},${y+14} ${cx+a*0.86},${y+16} ${cx+a*0.8},${y+16} H${cx-a*0.8} C${cx-a*0.86},${y+16} ${cx-a*0.94},${y+14} ${cx-a},${y-lift}Z`
}
const finial=(cx,y,w,s)=>[-1,1].map(d=>`M${cx+d*w*.21},${y+2}c${d*4*s},${-16*s} ${d*26*s},${-14*s} ${d*22*s},${-34*s}c${-d*6*s},${12*s} ${-d*22*s},${4*s} ${-d*40*s},${34*s}Z`).join('')+`M${cx-9*s},${y+2}q${9*s},${-34*s} ${18*s},0Z`
const box=(x,y,w,h)=>`M${x},${y}h${w}v${h}h${-w}Z`
const arch=(x,y,w,h)=>`M${x},${y+h}V${y+w/2}a${w/2},${w/2} 0 0 1 ${w},0V${y+h}Z`
function town(kind,x,y,c,rim,light){
  let body='',hole='',trim=''
  if(kind=='citadel'){ // two-storey gate, like Ngọ Môn in Huế
    body+=box(x-250,y-120,500,200);for(const i of[-190,-95,0,95,190])hole+=arch(x+i-24,y-78,48,120)
    for(const [w,b,h] of[[420,y-190,60],[300,y-300,64]]){body+=roof(x,b,w,h)+(w<400?finial(x,b-h,w,w/380):'')+box(x-w*0.36,b+10,w*0.72,60);for(let i=-3;i<=3;i++)hole+=box(x+i*w*0.095-7,b+22,14,34)}
    for(const s of[-1,1]){body+=roof(x+s*290,y-150,170,46)+finial(x+s*290,y-196,170,.55)+box(x+s*290-52,y-140,104,200);hole+=arch(x+s*290-16,y-96,32,60)}
  } else if(kind=='turtle'){ // Turtle Tower on its islet
    body+=box(x-120,y-110,240,190)+box(x-88,y-220,176,112)+box(x-56,y-300,112,82)
    for(const i of[-78,-26,26,78])hole+=arch(x+i-17,y-88,34,96);for(const i of[-54,0,54])hole+=arch(x+i-14,y-196,28,70);hole+=`M${x-16},${y-258}a16,16 0 1 0 32,0a16,16 0 1 0 -32,0Z`
    body+=roof(x,y-112,270,18,14)+roof(x,y-222,206,18,14)+roof(x,y-300,170,52,22)+finial(x,y-352,170,.62)
  } else { // the clock gate of Bến Thành market
    body+=box(x-330,y-70,660,160)+box(x-92,y-250,184,340)+roof(x,y-250,240,58,16)+box(x-10,y-342,20,40)+roof(x-240,y-70,210,44,12)+roof(x+240,y-70,210,44,12)
    hole+=arch(x-50,y-96,100,170);for(const s of[-1,1])for(const i of[160,215,270])hole+=arch(x+s*i-17,y-46,34,100)
    trim+=`<circle cx="${x}" cy="${y-178}" r="40" fill="${light}" stroke="${rim}" stroke-width="6"/><path d="M${x},${y-178}v-26M${x},${y-178}h17" stroke="${c}" stroke-width="6" stroke-linecap="round"/>`
  }
  return `<path d="${body}" fill="${c}" stroke="${rim}" stroke-width="3.5" stroke-linejoin="round"/><path d="${body}" fill="${c}"/><path d="${hole}" fill="${light}"/>${trim}`
}
const defs=`<radialGradient id="lit" cx=".5" cy="0" r=".75" gradientTransform="translate(.5 0) scale(1 1.2) translate(-.5 0)"><stop offset="0" stop-color="#ffb070" stop-opacity=".34"/><stop offset="1" stop-color="#300" stop-opacity=".22"/></radialGradient><filter id="cut" x="-10%" y="-10%" width="120%" height="125%"><feDropShadow dx="0" dy="-9" stdDeviation="13" flood-color="#000" flood-opacity=".42"/></filter>
<filter id="soft" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="10" stdDeviation="10" flood-color="#000" flood-opacity=".45"/></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".6" numOctaves="3" seed="4" result="n"/><feColorMatrix in="n" values="1 0 0 0 0  1 0 0 0 0  1 0 0 0 0  0 0 0 0 .5"/><feComposite in2="SourceGraphic" operator="in" result="g"/><feBlend in="g" in2="SourceGraphic" mode="soft-light"/></filter>
<linearGradient id="gold" x1="0" y1="0" x2=".25" y2="1"><stop offset="0" stop-color="#fff6cf"/><stop offset=".3" stop-color="#ffdc83"/><stop offset=".55" stop-color="#e9a93a"/><stop offset=".74" stop-color="#fff0b4"/><stop offset="1" stop-color="#c47f1f"/></linearGradient>`
const svg=(w,h,body,more='')=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${defs}${more}</defs>${body}</svg>`

function back(t){
  seed=11
  let s=`<rect width="${W}" height="${H}" fill="url(#s)"/><ellipse cx="${W/2}" cy="1330" rx="880" ry="520" fill="url(#g)"/>`
  // a quiet brocade of overlapping scales in the upper sky
  let scale='';for(let j=0;j<17;j++)for(let i=0;i<14;i++){const x=i*100+(j%2)*50,y=j*50;for(const r of[50,34,18])scale+=`M${x-r},${y}a${r},${r} 0 0 1 ${2*r},0`}
  s+=`<path d="${scale}" fill="none" stroke="${t.rim}" stroke-width="2" opacity=".13" mask="url(#m)"/>`
  if(t.stars)for(let i=0;i<150;i++){const y=1150*Math.pow(rnd(),1.3);s+=`<circle cx="${f(rnd()*W)}" cy="${f(y)}" r="${f(0.8+2*rnd()*rnd())}" fill="#fff4d6" opacity="${f(0.3+0.7*rnd())}"/>`}
  const more=`<linearGradient id="s" x1="0" y1="0" x2="0" y2="1">${t.sky.map((c,i)=>`<stop offset="${[0,.3,.55,.8][i]}" stop-color="${c}"/>`).join('')}</linearGradient>
  <radialGradient id="g"><stop offset="0" stop-color="${t.glow}" stop-opacity=".85"/><stop offset=".45" stop-color="${t.glow}" stop-opacity=".3"/><stop offset="1" stop-color="${t.glow}" stop-opacity="0"/></radialGradient>
  <linearGradient id="mg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#000"/></linearGradient><mask id="m"><rect width="${W}" height="860" fill="url(#mg)"/></mask>`
  return svg(W,H,`<g filter="url(#grain)">${s}</g>`,more)
}
function mid(t){
  seed=23
  let s=''
  const rim=`stroke="${t.rim}" stroke-opacity=".55" stroke-width="2.5"`
  s+=`<g filter="url(#cut)"><path d="${ridge(1330,190,7,0.4)}" fill="${t.far[0]}" ${rim}/></g>`
  s+=cloud(190,1225,0.62,t.far[0],t.rim)+cloud(1080,1180,0.55,t.far[0],t.rim,-1)
  s+=`<g filter="url(#cut)"><path d="${ridge(1410,130,8,2)}" fill="${t.far[1]}" ${rim}/></g>`
  s+=`<g filter="url(#cut)">${town(t.town,W/2,1420,t.mid[0],t.rim,'#ffd27a')}</g>`
  s+=`<g filter="url(#cut)"><path d="${ridge(1500,80,9,1)}" fill="${t.mid[1]}" ${rim}/></g>`
  return svg(W,H,s)
}
function ground(t){
  seed=41
  let s=''
  const layer=(y,sag,c,o)=>`<g filter="url(#cut)"><path d="M0,${H}V${y} C${W*.25},${y-sag} ${W*.75},${y-sag} ${W},${y}V${H}Z" fill="${c}" stroke="${t.rim}" stroke-opacity="${o}" stroke-width="4"/><path d="M0,${H}V${y} C${W*.25},${y-sag} ${W*.75},${y-sag} ${W},${y}V${H}Z" fill="url(#lit)"/></g>`
  s+=`<g filter="url(#cut)">${cloud(120,1590,0.92,t.ground[2],t.rim)}${cloud(1130,1585,0.95,t.ground[2],t.rim,-1)}</g>`
  s+=layer(1610,90,t.ground[1],.9)+layer(1665,100,t.ground[0],.9)
  // peonies of thin gold line on the cloth
  let deco='';for(const [x,y,r] of[[150,1810,58],[1090,1810,58],[620,1878,44],[390,1850,34],[850,1850,34]])for(let k=0;k<5;k++){const a=k*72-90;deco+=`<ellipse cx="${x}" cy="${y-r*.55}" rx="${r*.34}" ry="${r*.5}" transform="rotate(${a+90} ${x} ${y})"/>`}
  s+=`<g fill="none" stroke="${t.rim}" stroke-width="3" opacity=".42">${deco}</g>`
  return svg(W,H,s)
}
/** A branch in one corner: drawn wood, photographed blossoms from the album tree. */
function branch(kind){
  seed=kind?91:77
  const w=1110,h=900,cell={flower:kind?[418,0,412,412]:[6,0,412,412],bud:[836,836,418,418],leaf:[418,0,418,418]}
  const put=(sheet,[x,y,a,b],cx,cy,s,r,o=1)=>`<svg x="${f(cx-s/2)}" y="${f(cy-s/2)}" width="${f(s)}" height="${f(s)}" viewBox="${x} ${y} ${a} ${b}" style="transform:rotate(${f(r)}deg);transform-origin:${f(cx)}px ${f(cy)}px;transform-box:view-box" opacity="${o}"><use href="#${sheet}"/></svg>`
  const wood=[],spots=[]
  const grow=(x,y,a,len,thick,depth)=>{
    const n=8;let px=x,py=y
    for(let i=0;i<n;i++){
      a+=(rnd()-.5)*.42+(depth==0?.012:.05*(rnd()-.3))
      const nx=px+Math.cos(a)*len/n,ny=py+Math.sin(a)*len/n,t0=thick*(1-i/n*.75),t1=thick*(1-(i+1)/n*.75)
      const c=Math.cos(a+Math.PI/2),q=Math.sin(a+Math.PI/2)
      wood.push(`M${f(px+c*t0)},${f(py+q*t0)}L${f(nx+c*t1)},${f(ny+q*t1)}A${f(t1)},${f(t1)} 0 0 1 ${f(nx-c*t1)},${f(ny-q*t1)}L${f(px-c*t0)},${f(py-q*t0)}Z`)
      px=nx;py=ny
      if(depth<2&&i>0&&rnd()<(depth?.55:.85))grow(px,py,a+(i%2?1:-1)*(.45+.5*rnd()),len*(depth?.42:.46)*(1-i/n*.45),t1*.62,depth+1)
      if(depth>0||i>2)spots.push([px,py,a,i/n,depth])
    }
    spots.push([px,py,a,1.2,depth])
  }
  grow(w+30,60,Math.PI*.90,840,21,0)
  let leaves='',flowers=''
  spots.sort(()=>rnd()-.5)
  const taken=[]
  for(const [x,y,a,k,d] of spots){
    const size=k>=1?46:70+62*rnd()
    if(taken.some(([u,v,s])=>Math.hypot(u-x,v-y)<(s+size)*.36))continue
    taken.push([x,y,size])
    if(k>=1||rnd()<.17)flowers+=kind?put('botany',cell.flower,x,y,size*.62,rnd()*360):put('wind',cell.bud,x+Math.cos(a)*18,y+Math.sin(a)*18,size*1.05,a*57.3+90)
    else flowers+=put('botany',cell.flower,x+(rnd()-.5)*16,y+(rnd()-.5)*16,size*1.18,rnd()*360)
    if(rnd()<(kind?.34:.2))leaves+=put('wind',cell.leaf,x+30*Math.cos(a),y+30*Math.sin(a),82+30*rnd(),a*57.3+90+(rnd()-.5)*70)
  }
  return svg(w,h,`<g filter="url(#soft)"><path d="${wood.join('')}" fill="url(#bark)"/><path d="${wood.join('')}" fill="none" stroke="#1d0d08" stroke-opacity=".25" stroke-width="1"/></g><g filter="url(#soft)">${leaves}</g><g filter="url(#soft)">${flowers}</g>`,
   `<image id="botany" href="${botany}" width="1254" height="1254"/><image id="wind" href="${wind}" width="1254" height="1254"/><linearGradient id="bark" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a4a30"/><stop offset="1" stop-color="#3a1d12"/></linearGradient>`)
}
function lantern(){
  const w=420,h=760,x=210,y=300
  let ribs='';for(const k of[-.82,-.5,-.17,.17,.5,.82])ribs+=`<path d="M${x+k*60},${y-118} C${x+k*230},${y-70} ${x+k*230},${y+70} ${x+k*60},${y+118}"/>`
  let fringe='';for(let i=-6;i<=6;i++)fringe+=`M${x+i*2.2},${y+206} C${x+i*3.4},${y+280} ${x+i*4.6},${y+330} ${x+i*4.4},${y+400}`
  const flower=(cx,cy,r)=>[0,1,2,3,4].map(k=>`<ellipse cx="${cx}" cy="${cy-r*.62}" rx="${r*.42}" ry="${r*.56}" transform="rotate(${k*72} ${cx} ${cy})"/>`).join('')
  return svg(w,h,`<ellipse cx="${x}" cy="${y}" rx="205" ry="190" fill="url(#halo)"/><path d="M${x},0V${y-140}" stroke="#d9a441" stroke-width="5"/>
  <g filter="url(#soft)"><ellipse cx="${x}" cy="${y}" rx="164" ry="124" fill="url(#silk)"/></g>
  <ellipse cx="${x}" cy="${y+12}" rx="100" ry="84" fill="url(#lamp)"/>
  <g fill="#ffd27a" opacity=".85">${flower(x-52,y-14,27)}${flower(x+40,y+24,33)}${flower(x+66,y-44,19)}</g>
  <g fill="none" stroke="url(#gold)" stroke-width="3.4">${ribs}</g>
  <ellipse cx="${x-62}" cy="${y-58}" rx="58" ry="24" fill="#fff" opacity=".17" transform="rotate(-24 ${x-62} ${y-58})"/>
  <g fill="url(#gold)" stroke="#9a6416" stroke-width="1.5"><rect x="${x-62}" y="${y-142}" width="124" height="27" rx="8"/><rect x="${x-62}" y="${y+113}" width="124" height="27" rx="8"/><circle cx="${x}" cy="${y+164}" r="13"/><rect x="${x-17}" y="${y+186}" width="34" height="24" rx="7"/></g>
  <path d="M${x},${y+140}V${y+186}" stroke="#d9a441" stroke-width="5"/><path d="${fringe}" stroke="url(#thread)" stroke-width="4" fill="none" stroke-linecap="round"/>`,
  `<radialGradient id="halo"><stop offset="0" stop-color="#ff8a3a" stop-opacity=".75"/><stop offset=".62" stop-color="#ff6a2a" stop-opacity=".34"/><stop offset="1" stop-color="#ff5a20" stop-opacity="0"/></radialGradient>
  <radialGradient id="silk" cx=".5" cy=".55" r=".62"><stop offset="0" stop-color="#ff6a30"/><stop offset=".55" stop-color="#e02318"/><stop offset="1" stop-color="#8d0a10"/></radialGradient>
  <radialGradient id="lamp"><stop offset="0" stop-color="#fff0ae"/><stop offset=".45" stop-color="#ffb84e" stop-opacity=".8"/><stop offset="1" stop-color="#ff7a2a" stop-opacity="0"/></radialGradient>
  <linearGradient id="thread" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd27a"/><stop offset="1" stop-color="#d3202a"/></linearGradient>`)
}
/** Red lacquer around the family photo. The window is 700 by 780 at (90,120). */
function frame(){
  const w=880,h=1020
  const corner=(x,y,a,b)=>`<g transform="translate(${x} ${y}) scale(${a} ${b})"><path d="M0,84 V22 Q0,0 22,0 H84 M16,66 V34 Q16,16 34,16 H66 M32,50 Q32,32 50,32 Q58,46 46,50 Q38,52 40,44"/></g>`
  return svg(w,h,`<path d="M250,46 L440,6 L630,46" fill="none" stroke="url(#gold)" stroke-width="6"/>
  <g filter="url(#soft)"><path fill-rule="evenodd" d="M58,40H822a24,24 0 0 1 24,24V956a24,24 0 0 1 -24,24H58a24,24 0 0 1 -24,-24V64a24,24 0 0 1 24,-24Z M90,120V900H790V120Z" fill="url(#lac)" stroke="url(#gold)" stroke-width="7"/></g>
  <rect x="90" y="120" width="700" height="780" fill="none" stroke="url(#gold)" stroke-width="9"/><rect x="74" y="104" width="732" height="812" fill="none" stroke="url(#gold)" stroke-width="2.5"/>
  <g fill="none" stroke="url(#gold)" stroke-width="5" stroke-linecap="round">${corner(46,52,1,1)}${corner(834,52,-1,1)}${corner(46,968,1,-1)}${corner(834,968,-1,-1)}</g>
  <circle cx="440" cy="6" r="6" fill="url(#gold)"/>`,
  `<linearGradient id="lac" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#c41f22"/><stop offset=".5" stop-color="#8d0d14"/><stop offset="1" stop-color="#6a070e"/></linearGradient>`)
}
/** Two lines of brushed gold. */
function title(a,b){
  const line=(t,y)=>['<g>',`<text x="520" y="${y+7}" fill="#3a0508" opacity=".8" stroke="#3a0508" stroke-width="16" stroke-linejoin="round" filter="url(#blur)">${t}</text>`,`<text x="520" y="${y}" fill="#7d420c" stroke="#7d420c" stroke-width="7" stroke-linejoin="round">${t}</text>`,`<text x="520" y="${y-3}" fill="url(#gold)" stroke="#fff3c4" stroke-width="1.4">${t}</text>`,'</g>'].join('')
  return svg(1040,500,`<g font-family="Charm" font-size="196" text-anchor="middle">${line(a,205)}${line(b,415)}</g>`,`<filter id="blur" x="-10%" y="-20%" width="120%" height="150%"><feGaussianBlur stdDeviation="7"/></filter>`)
}
/** The same places as a wide card for the menus, quiet on the left for words. */
function banner(t,i){
  return `<div style="position:relative;width:1200px;height:640px;overflow:hidden;background:${t.sky[0]}">
  <img src="${uri(`${out}/TetSky${i}.jpg`,'image/jpeg')}" style="position:absolute;left:-20px;top:-330px;width:1240px;height:1120px">
  <img src="${uri(`${out}/TetTown${i}.png`)}" style="position:absolute;left:210px;top:-770px;width:1240px;transform:scale(.84);transform-origin:50% 72%">
  <img src="${uri(`${out}/TetTown${i}.png`)}" style="position:absolute;left:-560px;top:-660px;width:1240px;transform:scale(.84);transform-origin:50% 72%;-webkit-mask-image:linear-gradient(90deg,#000 27%,transparent 33%)">
  <img src="${uri(`${out}/TetGround${i}.png`)}" style="position:absolute;left:-60px;top:-1042px;width:1320px;height:1920px">
  <img src="${uri(`${out}/Tet${i==2?'Apricot':'Peach'}.png`)}" style="position:absolute;right:-60px;top:-90px;width:600px">
  <div style="position:absolute;inset:0;background:linear-gradient(90deg,${t.sky[0]}d0,${t.sky[0]}66 45%,transparent 70%)"></div></div>`
}
const jobs=[]
themes.forEach((t,i)=>jobs.push(['TetSky'+i,W,H,back(t),'jpeg'],['TetTown'+i,W,H,mid(t)],['TetGround'+i,W,H,ground(t)]))
jobs.push(['TetPeach',1110,900,branch(0)],['TetApricot',1110,900,branch(1)],['TetLantern',420,760,lantern()],['TetFrame',880,1020,frame()])
;[['Chúc Mừng','Năm Mới'],['An Khang','Thịnh Vượng'],['Vạn Sự','Như Ý'],['Cung Chúc','Tân Xuân']].forEach(([a,b],i)=>jobs.push(['TetTitle'+i,1040,500,title(a,b)]))
;(async()=>{
  const b=await chromium.launch(),p=await b.newPage()
  const face=`<style>@font-face{font-family:Charm;src:url(${uri(font,'font/ttf')})}body{margin:0}svg{display:block}</style>`
  for(const [name,w,h,body,type] of jobs){
    await p.setViewportSize({width:w,height:h})
    await p.setContent(face+body);await p.evaluate(()=>document.fonts.load('40px Charm').then(()=>document.fonts.ready));await p.waitForTimeout(80)
    const ext=type=='jpeg'?'jpg':'png'
    await p.screenshot({path:`${out}/${name}.${ext}`,omitBackground:type!='jpeg',type:type||'png',...(type?{quality:90}:{})})
  }
  await p.setViewportSize({width:1200,height:640})
  for(const [i,t] of themes.entries()){await p.setContent(face+banner(t,i));await p.waitForTimeout(150);await p.screenshot({path:`${out}/TetBanner${i}.jpg`,type:'jpeg',quality:88})}
  await b.close()
})()
