import {
  DataTexture, LinearFilter, LinearMipmapLinearFilter, RedFormat, RepeatWrapping, UnsignedByteType, Vector3
} from 'three'
import type { Sample, Track } from '../contracts'
import { marginOffsets, roadOffsets, stepSize, terrainSample } from '../track'

const offsets=[...marginOffsets.map(x=>-x).reverse(),...roadOffsets,...marginOffsets]

// The analytic surface contains ruts and steep banks. Sample the actual
// triangle instead so that stones, roots and posts touch what is rendered.
export function planted(track:Track,s:number,d:number,normal?:Vector3) {
  const row=Math.floor(s/stepSize)*stepSize
  let lo=0,hi=offsets.length-1
  while(hi-lo>1){
    const i=(hi+lo)>>1
    if(offsets[i]<d)lo=i
    else hi=i
  }
  const a=offsets[lo],b=offsets[hi]
  const u=(d-a)/(b-a), v=(s-row)/stepSize
  const near=u+v<=1
  const p=terrainSample(track,near?row:row+stepSize, near?a:b)
  const q=terrainSample(track,row,b),r=terrainSample(track,row+stepSize,a)
  if(normal) {
    const x=q.x-p.x,y=q.y-p.y,z=q.z-p.z,dx=r.x-p.x,dy=r.y-p.y,dz=r.z-p.z
    normal.set(y*dz-z*dy,z*dx-x*dz,x*dy-y*dx).normalize()
    if(normal.y<0)normal.negate()
  }
  const wq=near?u:1-v,wr=near?v:1-u,wp=1-wq-wr
  p.x=wp*p.x+wq*q.x+wr*r.x
  p.y=wp*p.y+wq*q.y+wr*r.y
  p.z=wp*p.z+wq*q.z+wr*r.z
  p.s=s
  return p
}

export type Contact=(s:number,d:number,radius:number,weight:number,length?:number)=>void

export const pad={offset:1.185,length:1.82,thickness:.5,sink:.35,height:.71}

export function hasPad(p:Sample,side:number,track:Track) {
  if(p.s>track.length-2||track.checkpoints.some(s=>Math.abs(s-p.s)<2))return false
  return p.s<22||p.s>track.length-28||
    (Math.abs(p.curve)>.021&&Math.sign(p.curve)===-side&&Math.floor(p.s/15)%3!==2)
}

// Reserve the actual footprints, even across section boundaries and the lap
// seam. A tuft planted on the far side of a pad can grow through its print.
export function courseFootprints(track:Track,start:number,end:number) {
  const boxes:{x:number,z:number,c:number,s:number,across:number,along:number}[]=[]
  function reserve(p:Sample,offset:number,across:number,along:number){
    const {x,z}=planted(track,p.s,offset)
    boxes.push({x,z,c:Math.cos(p.yaw),s:Math.sin(p.yaw),across,along})
  }
  for(const side of [-1,1]){
    for(let i=start-5;i<end+6;i+=2){
      const p=track.sample(i)
      if(hasPad(p,side,track))reserve(p,side*(p.halfWidth+pad.offset),pad.thickness/2,pad.length/2)
    }
    for(const s of track.checkpoints){
      const delta=Math.abs(s-(start+end)*.5)
      if(Math.min(delta,track.length-delta)>(end-start)*.5+6)continue
      const p=track.sample(s)
      reserve(p,side*(p.halfWidth+2.31),1.82,2.18)
    }
  }
  return (point:Sample,radius:number)=>{
    for(const box of boxes){
      const x=point.x-box.x,z=point.z-box.z
      const dx=Math.max(0,Math.abs(x*box.c+z*box.s)-box.across)
      const dz=Math.max(0,Math.abs(x*box.s-z*box.c)-box.along)
      if(dx*dx+dz*dz<radius*radius)return true
    }
    return false
  }
}

// Static indirect shading in the strip's metric UVs. Stamping into one R8
// field avoids thousands of extra blended decals and their depth artifacts.
export function createContacts(track:Track) {
  const width=8192,height=192
  const field=new Uint8Array(width*height).fill(255)
  const texture=new DataTexture(field,width,height,RedFormat,UnsignedByteType)
  texture.name='Luz ambiente · raízes e pedras'
  texture.wrapS=RepeatWrapping
  texture.generateMipmaps=true
  texture.magFilter=LinearFilter
  texture.minFilter=LinearMipmapLinearFilter
  texture.needsUpdate=true
  const stamp:Contact=(s,d,radius,weight,length=radius)=>{
    if(Math.abs(d)-radius>23.9)return
    const x=s*width/track.length-.5,y=(d/48+.5)*height-.5
    const rx=Math.max(1.15,length*width/track.length)
    const ry=Math.max(1.15,radius*height/48)
    const mx=Math.floor(x+rx),my=Math.min(height-2,Math.floor(y+ry))
    for(let j=Math.max(1,Math.ceil(y-ry));j<=my;j++){
      const v=(y-j)/ry
      for(let i=Math.ceil(x-rx);i<=mx;i++){
        const u=(x-i)/rx,k=1-u*u-v*v
        if(k<=0)continue
        const index=(i&(width-1))+j*width
        const old=field[index],value=255*(1-k*k*weight)
        field[index]=Math.max(31,Math.min(old,value)*(.83+.17*Math.max(old,value)/255))
      }
    }
  }
  for(let s=0;s<track.length;s+=5){
    for(const sign of [-1,1])stamp(s,sign*(track.sample(s).halfWidth+1.18),.39,.54)
  }
  for(const s of track.checkpoints){
    for(const sign of [-1,1])stamp(s,sign*(track.sample(s).halfWidth+1.54),1.39,.86)
  }
  for(let s=1;s<track.length;s+=2)for(const side of [-1,1]){
    const p=track.sample(s)
    if(hasPad(p,side,track))
      stamp(s,side*(p.halfWidth+pad.offset),.75,.72,1.86)
  }
  return {texture,stamp}
}
