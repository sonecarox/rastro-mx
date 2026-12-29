import { Vector3 } from 'three'
import type { Track } from '../contracts'
import { wrap } from '../track'
import { Geometry, V, tile } from './geometry'
import { hasPad, pad, planted } from './contacts'
import type { Tile } from './geometry'

const launch = tile(0,0,2048,240,6)
const crossbar = tile(0,240,2048,152,6)
const pillar = tile(384,392,192,928)
const feather = tile(192,392,192,928)
const chevronR = tile(576,964,360,356)
const chevronL = tile(936,964,-360,356)
const bumper = tile(1296,964,752,356)
const warning = tile(0,1320,2048,145)
const branded = tile(0,1465,2048,155)
const blaze = tile(0,1620,512,428,28)
const coal = tile(512,1620,512,428,28)
const ivory = tile(1024,1620,512,428,28)
const wood = tile(1536,1620,512,428,28)
const ahead=(yaw:number)=>V(-Math.sin(yaw),0,Math.cos(yaw))
const right=(yaw:number)=>V(Math.cos(yaw),0,Math.sin(yaw))
const up=V(0,1,0)
const vector=(s:{x:number;y:number;z:number})=>V(s.x,s.y,s.z)

function point(center:Vector3,yaw:number) {
  const x=right(yaw),z=ahead(yaw)
  return (a:number,b:number,c:number)=>center.clone().addScaledVector(x,a).addScaledVector(up,b).addScaledVector(z,c)
}

// Box primitive with an optional eased edge, baked into the section's single
// indexed draw. Local +Z faces an approaching racer.
function box(g:Geometry,p:Vector3,yaw:number,w:number,h:number,d:number,front:Tile,
             edge:Tile=front,bevel=0,tone=1) {
  const q=point(p,yaw),x=w*.5,z=d*.5,b=bevel
  const cross=[[x-b,z],[-x+b,z],[-x,z-b],[-x,-z+b],[-x+b,-z],[x-b,-z],[x,-z+b],[x,z-b]]
  for(let i=0;i<8;i++){
    if(i%2 && !b)continue
    const [ax,az]=cross[i], [bx,bz]=cross[(i+1)%8]
    const v=tone*(i%4===0?1:i%2===0?.71:.84)
    g.quad(q(bx,0,bz),q(ax,0,az),q(ax,h,az),q(bx,h,bz),i%4===0?front:edge,[v*.77,v*.77,v,v])
  }
  g.quad(q(-x+b,h,z),q(x-b,h,z),q(x-b,h,-z),q(-x+b,h,-z),edge,tone)
  g.quad(q(-x+b,0,-z),q(x-b,0,-z),q(x-b,0,z),q(-x+b,0,z),edge,tone*.59)
  if(b)for(const k of [-1,1]){
    g.quad(q(k*(x-b),h,z),q(k*x,h,z-b),q(k*x,h,-z+b),q(k*(x-b),h,-z),edge,tone,up)
    g.quad(q(k*(x-b),0,-z),q(k*x,0,-z+b),q(k*x,0,z-b),q(k*(x-b),0,z),edge,tone*.59,V(0,-1,0))
  }
}

function heading(track:Track,p:Vector3,s:number) {
  const behind=track.sample(s-13)
  return Math.atan2(p.x-behind.x,behind.z-p.z)
}

function arch(g:Geometry,track:Track,id:number,imported:boolean,proxy:boolean) {
  const s=track.checkpoints[id]
  const road=track.sample(s)
  const span=road.halfWidth+1.54
  const mark=tile(576+id%6*244,392+Math.floor(id/6)*286,244,286)
  const height=road.y+(id===0?4.6:4.18)
  for (const side of [-1,1]) {
    const p=vector(planted(track,s,span*side))
    if(!imported) {
      const base=p.clone().addScaledVector(up,-.61)
      const armHeight=height-base.y
      const w=id===0?1.04:.84
      box(g,base,road.yaw,w,armHeight,.84,proxy?blaze:pillar,coal,proxy?0:.115)
      if(!proxy){
        box(g,base,road.yaw,w+.15,1.19,1.06,blaze,coal,.09)
        box(g,base.clone().addScaledVector(up,1.08),road.yaw,w+.16,.1,1.075,ivory)
        box(g,V(base.x,height-.11,base.z),road.yaw,w+.06,.11,.92,blaze,blaze,.06)
      }
    }
    // The two faces of the checkpoint marker do not rely on a part name or
    // UV layout of the generated arch.
    const plaque=vector(planted(track,s-(imported?1.55:.57),span*side))
    const yaw=heading(track,plaque,s)
    const anchor=plaque.clone().addScaledVector(up,Math.max(1.07,road.y+1.31-plaque.y))
    anchor.y=Math.min(anchor.y,height-1.39)
    if(imported)box(g,plaque.clone().addScaledVector(up,-.26).addScaledVector(ahead(yaw),-.13),
      yaw,.112,anchor.y-plaque.y+.38,.115,coal)
    box(g,anchor,yaw,1.06,1.245,.10,mark,coal,.03)
  }
  if(imported)return
  const top=V(road.x,height,road.z)
  const w=span*2+(id? .84:1.04)
  box(g,top,road.yaw,w,id===0?1.52:.99,1.04,proxy?coal:id===0?launch:crossbar,coal,proxy?0:.094)
  if(!proxy)box(g,top.clone().addScaledVector(up,-.075),road.yaw,w-.2,.082,.98,blaze)
}

function pennant(g:Geometry,track:Track,s:number,side:number,h:number) {
  const p=vector(planted(track,s,side*(track.sample(s).halfWidth+1.9)))
  const yaw=heading(track,p,s)+side*.23
  box(g,p.clone().addScaledVector(up,-.34),yaw,.058,h+.38,.058,coal)
  const pos=point(p,yaw)
  const width=h*.155
  const [u,v,w,t]=feather
  function at(q:number,row:number) {
    return pos(q*width+(row**6)*width*.17,h*(.15+.85*row)-q*(.1+Math.pow(row,7)*.18),
      q*.11*Math.sin(row*7+s*.67)+q*q*.055)
  }
  for(let i=0;i<8;i++){
    const a=i/8,b=(i+1)/8
    g.quad(at(0,a),at(1,a),at(1,b),at(0,b),[u,v+a*t,w,t/8],1.05)
  }
}

function stakeAndTape(g:Geometry,track:Track,s:number,segment:number,side:number) {
  const barrier=(distance:number)=>vector(planted(track,distance,side*(track.sample(distance).halfWidth+1.18)))
  const p=barrier(s),q=barrier(s+segment)
  const yaw=track.sample(s).yaw
  const height=.88+.055*Math.cos(s*.71+side)
  const finish=.88+.055*Math.cos(wrap(s+segment)*.71+side)
  box(g,p.clone().addScaledVector(up,-.25),yaw,.071,height+.25,.077,wood)
  box(g,p.clone().addScaledVector(up,height-.19),yaw,.076,.20,.082,blaze)
  box(g,p.clone().addScaledVector(up,height-.026),yaw,.079,.038,.085,ivory)
  const start=s<35||s>1965, brandedRun=start||Math.floor(s/105)%3===1
  const [left,v,swatch,h]=brandedRun?branded:warning
  const u=side>0?left+swatch:left, w=side>0?-swatch:swatch
  const sag=.052+.03*Math.sin(s*.375)
  const pt=(t:number,dy:number)=>p.clone().lerp(q,t)
    .addScaledVector(up,height*(1-t)+finish*t-.062-sag*(1-(t*2-1)**2)+dy)
  for(let j=0;j<3;j++){
    const a=j/3,b=(j+1)/3
    const width=brandedRun?.175:.114
    g.quad(pt(a,-width),pt(b,-width),pt(b,0),pt(a,0),[u+a*w,v,w/3,h])
  }
}

function directionSign(g:Geometry,track:Track,s:number,turn:number) {
  const p=vector(planted(track,s,-turn*(track.sample(s).halfWidth+1.36)))
  const yaw=heading(track,p,s)
  box(g,p.clone().addScaledVector(up,-.27),yaw,.105,2.20,.122,wood)
  box(g,p.clone().addScaledVector(up,.91).addScaledVector(ahead(yaw),.106),yaw,
    1.09,1.08,.1,turn>0?chevronR:chevronL,coal,.024)
}

function fencePad(g:Geometry,track:Track,s:number,side:number) {
  const p=planted(track,s,side*(track.sample(s).halfWidth+pad.offset))
  const yaw=p.yaw+side*Math.PI*.5
  const hero=s<22||s>1972
  const bright=Math.floor(s*.5)%3===0
  const a=V(p.x,p.y-pad.sink,p.z)
  const height=pad.height+pad.sink
  box(g,a,yaw,pad.length,height,pad.thickness,bright?blaze:bumper,bright?blaze:coal,.056)
  if(bright)box(g,a.clone().addScaledVector(up,height-.28),yaw,pad.length+.005,.092,pad.thickness+.004,hero?ivory:coal)
}

function finishStripe(g:Geometry,track:Track){
  // Use the same diagonal, row spacing and offsets as the physical mesh to
  // avoid protruding or floating decals at the crest of the starting grid.
  const pt=(s:number,d:number)=>vector(track.sample(s,d)).addScaledVector(up,.008)
  for(let i=0;i<20;i++)for(let j=0;j<2;j++){
    const x=-5+i*.5,s=-.5+j*.5
    const tone=.68+.12*Math.sin(i*.85+j*.42)
    const panel=(i+j)%2===0?ivory:coal
    g.quad(pt(s+.5,x),pt(s,x),pt(s,x+.5),pt(s+.5,x+.5),panel,tone,up)
  }
}

// A section of race hardware is one draw. Signs and edge tape are always
// present, regardless of tree LOD or the selected asset comparison mode.
export function raceSection(track:Track,start:number,end:number,mode:'trail'|'gate'|'basic'|'marker') {
  const g=new Geometry()
  if(mode!=='trail'){
    let present=false
    for(let i=0;i<track.checkpoints.length;i++){
      const s=track.checkpoints[i]
      if(s<start||s>=end)continue
      present=true
      arch(g,track,i,mode==='marker',mode==='basic')
    }
    return present?g.finish():undefined
  }
  if(start===0)finishStripe(g,track)
  for(const side of [-1,1]){
    for(let s=start;s<end;s+=5)stakeAndTape(g,track,s,5,side)
    for(let s=start+1;s<end;s+=2){
      const p=track.sample(s)
      if(hasPad(p,side,track))fencePad(g,track,s,side)
    }
    for(const checkpoint of track.checkpoints) {
      const offsets=checkpoint===0 ? [-22,-16,-10,-4,4,10,16,22] : [-8,5]
      for(const off of offsets) {
        const s=wrap(checkpoint+off)
        if(s>=start&&s<end)pennant(g,track,s,side,checkpoint===0?4.35:3.74)
      }
    }
  }
  for(let s=start+5;s<end;s+=10){
    const turn=track.sample(s+3).curve
    if(Math.abs(turn)<.018)continue
    if(track.checkpoints.some(p=>Math.abs(p-s)<5))continue
    directionSign(g,track,s,Math.sign(turn))
  }
  return g.finish()
}
