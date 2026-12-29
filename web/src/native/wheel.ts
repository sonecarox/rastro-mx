import { BufferGeometry, Float32BufferAttribute, Path, Shape, ShapeGeometry } from 'three'
import { type P, Part, TAU, rim } from './forge'
import { alloy, black, bright, charcoal, prng } from './finish'

const polar=(x:number,y:number,r:number,a:number,z:number):P=>[x+r*Math.cos(a),y+r*Math.sin(a),z]

/** Three rows of rubber per side. Shoulder knobs are tilted normal to the carcass. */
function lug(x:number,y:number,base:number,side:number,angle:number,a:number,dx:number,dz:number,h:number,skew:number) {
  const p:number[]=[], uv:number[]=[],idx:number[]=[],normals:number[]=[]
  const ca=Math.cos(a),sa=Math.sin(a),ct=Math.cos(angle),st=Math.sin(angle)
  const sx=Math.cos(skew),sz=Math.sin(skew)
  const layers=[[0,1],[.79,.85],[1,.71]]
  for(const [t,w] of layers){
    for(const [i,j] of [[-1,-1],[1,-1],[1,1],[-1,1]]){
      const tangent=(dx*i*sx-dz*j*sz)*w,lateral=(dx*i*sz+dz*j*sx)*w
      const r=base+t*h*ct-lateral*st
      // Crown facets touch the ground plane, never extending below zero.
      p.push(x+ca*r-sa*tangent,y+sa*r+ca*tangent,side+t*h*st+lateral*ct)
      uv.push(.37*angle+.17*t+.038*i+.05*a,.21*a+.038*j+.011*t)
      const edge=t===1?.075:t===0?.70:.63
      const top=Math.sqrt(1-2*edge*edge)
      const nx=edge*(sx*i-sz*j),nz=edge*(sz*i+sx*j)
      const normalRadius=ct*top-st*nz
      normals.push(ca*normalRadius-sa*nx,sa*normalRadius+ca*nx,st*top+ct*nz)
    }
  }
  for(let i=0;i<8;i++){
    const j=i-i%4+(i+1)%4
    idx.push(i,j,i+4,j,j+4,i+4)
  }
  idx.push(8,9,11,9,10,11)
  const g=new BufferGeometry()
  g.setAttribute('position',new Float32BufferAttribute(p,3))
  g.setAttribute('uv',new Float32BufferAttribute(uv,2))
  g.setAttribute('normal',new Float32BufferAttribute(normals,3))
  g.setIndex(idx)
  return g
}

function rotor(w:Part,x:number,y:number,r:number,z:number) {
  const s=Math.sign(z)
  const disc=new Shape()
  const inner=new Path()
  for(let i=0;i<=96;i++) {
    const angle=i*TAU/96,outer=r-.0016*(1+Math.cos(12*angle))
    if(!i){disc.moveTo(outer,0);inner.moveTo(r-.027,0)}
    else {
      disc.lineTo(outer*Math.cos(angle),outer*Math.sin(angle))
      inner.lineTo((r-.027)*Math.cos(angle),-(r-.027)*Math.sin(angle))
    }
  }
  disc.holes.push(inner)
  for(let i=0;i<42;i++){
    const a=i*TAU/42,R=r-.016+.004*Math.sin(a*14)
    const vent=new Path()
    vent.absarc(R*Math.cos(a),R*Math.sin(a),.0035,0,TAU,true)
    disc.holes.push(vent)
  }
  for(const dz of [-.0015,.0015])w.emit(new ShapeGeometry(disc,3).translate(x,y,z+dz),'aluminum',0xaaa79d)
  const ringR=r-.025
  w.emit(rim([[ringR,z-.0015],[ringR,z+.0015]],x,y,60),'tube',alloy)
  w.emit(rim([[r-.0015,z-.0015],[r-.0015,z+.0015]],x,y,96),'tube',0x83837d)
  for(let i=0;i<6;i++){
    const a=i*TAU/6
    const end=polar(x,y,ringR,a+.22,z)
    const begin=polar(x,y,.029,a,z)
    w.rod(begin,end,.0065,'tube',0x8c8b80,6,.008)
    const [bx,by]=polar(x,y,.037,a,z)
    w.rod([bx,by,z],[bx,by,z+s*.006],.005,'polish',0xcccac4,6)
  }
}

export function wheel(w:Part,front:boolean){
  const [x,y]=w.origin
  const radius=front?.355:.335, lip=front?.271:.243, width=front?.043:.054
  const treadHeight=front?.018:.02, k=radius-treadHeight,rx=front?.057:.062
  const profile:[number,number][]=[
    [lip-.003,-width*.51],[lip+.003,-width*.82],[lip+.013,-width*.98]
  ]
  for(let i=-7;i<=7;i++){
    const a=i*1.32/7
    profile.push([k+rx*(Math.cos(a)-1),width*Math.sin(a)])
  }
  profile.push([lip+.013,width*.98],[lip+.003,width*.82],[lip-.003,width*.51])
  w.emit(rim(profile,x,y,72),'tread',0xb7b5b4,[5,1])
  const pr=prng(front?649:594)
  const count=front?44:42
  for(let i=0;i<count;i++){
    const a=TAU*i/count
    for (const j of [-2,-1,0,1,2]) {
      const f=Math.abs(j),sign=Math.sign(j)
      const angle=j*(front?.505:.494),offset=f===1?.5:f===2?.01:0
      const r=k+rx*(Math.cos(angle)-1)-.003
      const side=width*Math.sin(angle)
      const arc=a+(offset+((i%2)*2-1)*j*.05)*TAU/count
      const dx=(front?.0106:.0119)*(1.13-.075*f)*(i%2?.97:1.04)
      const dz=(front?.0106:.0124)*(f===0?(i%2?1.43:.95):1.03)
      const height=treadHeight+.003-(f===0?.00012:0)
      const g=lug(x,y,r,side,angle,arc,dx,dz,height,(i%2?-.11:.19)*sign)
      const col=pr()<.19?0xf4d29f:pr()<.46?0xaaa8a7:0xbbbab6
      w.emit(g,'tread',col)
    }
  }
  const rw=front?.025:.032
  w.emit(rim([[lip-.011,-rw],[lip-.006,-rw],[lip,-rw],[lip,-rw*.8],[lip-.006,-rw*.78],
    [lip-.009,rw*.78],[lip,rw*.8],[lip,rw],[lip-.011,rw],[lip-.02,rw*.38],[lip-.02,-rw*.38],
    [lip-.011,-rw]],x,y,60),'tube',black)
  for(const s of [-1,1]){
    w.ring([x,y,s*rw],lip-.005,.0018,'brass',0x686761,60,4)
    w.ring([x,y,s*width*.984],lip+.014,.001,'rubber',charcoal,60,4)
    w.ring([x,y,s*width*.93],lip+.025,.0012,'tread',0xada8a1,60,4)
    for(let i=0;i<30;i++){
      const a=i*TAU/30
      w.box(polar(x,y,lip+.020,a,s*width*.98),[.008,.0033,.0024],'rubber',0x322c28,0,a+.37*s)
    }
  }
  // Tensioned crossed spokes, laced to opposite sides of the hub.
  for(let i=0;i<36;i++) {
    const a=TAU*i/36,s=i%2?1:-1,twist=(i%4<2?1:-1)*.42
    const start=polar(x,y,.035,a+twist,s*.035)
    w.rod(start,polar(x,y,lip-.018,a,s*.007),.00155,'polish',bright,5,.00139,true)
    w.rod(polar(x,y,lip-.03,a,s*.007),polar(x,y,lip-.014,a,s*.007),.0027,'tube',alloy,6,.0038)
  }
  w.rod(polar(x,y,lip-.02,-.27,0),polar(x,y,lip-.05,-.27,0),.004,'rubber',black,8)
  w.rod([x,y,-.056],[x,y,.056],.028,'aluminum',0xb4b2af,18)
  for(const s of [-1,1]){
    w.rod([x,y,s*.018],[x,y,s*.039],.0275,'tube',0x858580,20,.0435)
    w.rod([x,y,s*.039],[x,y,s*.047],.044,'aluminum',0x8c8a87,20)
    w.rod([x,y,s*.05],[x,y,s*.068],.022,'tube',charcoal,14)
    w.ring([x,y,s*.049],.029,.0027,'polish',bright,18,5)
  }
  rotor(w,x,y,front?.130:.114,front?-.058:.063)
  if(!front){
    for(let i=0;i<42;i++){
      const a=i*TAU/42
      w.box(polar(x,y,.115,a,-.065),[.011,.007,.007],'brass',0xb4a178,0,a)
    }
    for(let i=0;i<7;i++) {
      const a=i*TAU/7
      w.rod(polar(x,y,.038,a,-.065),polar(x,y,.104,a+.09,-.065),.009,'tube',alloy,6)
      w.rod(polar(x,y,.042,a,-.065),polar(x,y,.042,a,-.077),.006,'brass',0xd4c598,6)
    }
    w.emit(rim([[.1,-.061],[.113,-.061],[.113,-.069],[.1,-.069],[.1,-.061]],x,y,48),'brass',0xb59965)
  }
}
