import { Color, Euler, Matrix4, Quaternion, Vector3 } from 'three'
import type { Sample, Track } from '../contracts'
import { jumps, mix, sat, smooth, TAU, terrainSample, wrap } from '../track'
import { generator, V } from './geometry'
import { courseFootprints, planted } from './contacts'
import type { Contact } from './contacts'

export type Plant = { matrix:Matrix4, color:Color }
function noise(x:number,y:number) {
  const m=Math.floor(x), n=Math.floor(y)
  const fx=smooth(0,1,x-m), fy=smooth(0,1,y-n)
  const hash=(a:number,b:number)=>{
    let k=Math.imul(a,379721)^Math.imul(b,1574167)
    k=Math.imul(k^(k>>>15),0x2c1b3c6d)
    return ((k^(k>>>12))>>>0)/4294967296
  }
  return mix(mix(hash(m,n),hash(m+1,n),fx),mix(hash(m,n+1),hash(m+1,n+1),fx),fy)
}
function shade(p:Sample) {
  return .57*noise(p.x*.06,p.z*.06)+.28*noise(p.x*.194,p.z*.194)+.15*noise(p.x*.593,p.z*.593)
}

export function scatter(track:Track,start:number,end:number,stamp:Contact) {
  const rand=generator(39207+start*73)
  const occupied=courseFootprints(track,start,end)
  const canopy:Plant[]=[],young:Plant[]=[],distance:Plant[]=[],overstory:Plant[]=[]
  const grass:Plant[]=[],tufts:Plant[]=[],ferns:Plant[]=[],bushes:Plant[]=[],rocks:Plant[]=[],logs:Plant[]=[]
  const spin=new Quaternion()
  const euler=new Euler(0,0,0,'YXZ'),rotation=new Quaternion()
  const position=new Vector3(),axis=V(0,1,0)
  const plant=(p:Sample,sink:number,scale:Vector3,luminance:number,roll=0,pitch=0,yaw=rand(0,TAU)):Plant=>{
    rotation.setFromEuler(euler.set(pitch,-p.yaw,roll,'YXZ'))
    rotation.multiply(spin.setFromAxisAngle(axis,yaw))
    position.set(p.x,p.y-sink,p.z)
    const color=new Color().setRGB(luminance*rand(.86,1.07),luminance,luminance*rand(.81,1.09))
    return {matrix:new Matrix4().compose(position,rotation,scale),color}
  }
  for(const side of [-1,1]) {
    // Boulder and log placement happens after the tree rows. Preserve a
    // path around the roots while allowing small stones to collect there.
    const solids:{x:number,z:number,radius:number}[]=[]
    function blocked(a:Sample,radius:number,b=a){
      const x=b.x-a.x,z=b.z-a.z,len=x*x+z*z
      return solids.some(o=>{
        const dx=o.x-a.x,dz=o.z-a.z
        const t=len?sat((dx*x+dz*z)/len):0
        return (dx-x*t)**2+(dz-z*t)**2<(o.radius+radius)**2
      })
    }
    // Closest rows are discontinuous. Their height, age and inclination vary
    // independently of the density noise to avoid a wall of identical pines.
    const rows=[2.69,5.86,9.17,13,17,21.5,26,31,36.5,42.5,48.5,54,60]
    for(let j=0;j<rows.length;j++){
      const spacing=j===0?4.7:j<6?3.62:4.56
      const count=Math.round((end-start)/spacing)
      for(let i=0;i<count;i++){
        const s=start+(i+rand(.08,.92))*(end-start)/count
        const base=track.sample(s)
        const jitter=j===0?.54:j<=2?1.12:1.92
        let d=base.halfWidth+rows[j]+rand(-jitter,jitter)
        const atGate=s<26||s>track.length-26||track.checkpoints.some(mark=>Math.abs(s-mark)<10)
        // The rider's eyes can be over four metres above the descent after
        // a jump. Preserve an open landing corridor beyond each ramp lip.
        const landing=j<2&&jumps.some(([lip])=>s>=lip-10&&s<=lip+33)
        if(j<2&&(atGate||landing))d+=j===0?1.91:.86
        const p=j<4?planted(track,s,d*side):terrainSample(track,s,d*side)
        if(d>12 && (p.x-base.x)**2+(p.z-base.z)**2<(d-.61)**2)continue
        const patch=shade(p)
        if(j!==0 && rand()>(j>4?.72:.53)+.62*patch)continue
        const sapling=(j===1&&rand()<.45)||(j===0&&rand()<.11)
        const tall=rand(.73,1.36)+patch*.22+(j>3?.09:0)
        const clearance=Math.max(0,base.y-p.y)
        const minimum=j<2?Math.max(.98+.19*clearance,atGate||landing?1.18:0):0
        const h=sapling?rand(.29,.63):Math.max(minimum,tall)
        const radial=h*rand(.74,1.18)*(atGate&&j<2?.77:landing?.84:1)
        const width=sapling?Math.min(radial,(d-base.halfWidth)*.165):Math.min(radial,landing?.98:h*1.07)
        const light=rand(.47,1.06)+patch*.16
        const leaning=j===0 && !sapling && rand()<.49
        const tilt=side*(leaning? rand(.085,.245):rand(-.084,.105))*(atGate?.16:landing?.24:1)
        const tree=plant(p,j>=4?.8:.16,V(width,h,width),light,tilt,rand(-.087,.087))
        if(j<4)solids.push({x:p.x,z:p.z,radius:.12+.295*width})
        const tint=noise(p.x*.44,p.z*.51)
        tree.color.r*=.83+tint*.54
        tree.color.b*=1.31-tint*.65
        stamp(s,side*d,.32+width*1.04,.73)
        stamp(s,side*d,1.57+width*3.28,.28)
        if(sapling)young.push(tree)
        else if(j<2)canopy.push(tree)
        else if(j<4)overstory.push(tree)
        else distance.push(tree)
      }
    }
    // Damp fronds, patches of reeds, broad leaves and mud-stained pebbles
    // share a slowly varying moisture field but not the same placement grid.
    for(let i=0;i<(end-start)*11;i++){
      const s=rand(start,end), verge=track.sample(s).halfWidth
      const off=rand(.05,4.25), p=planted(track,s,side*(verge+off))
      const patch=shade(p)
      if(rand()>.17+.93*patch)continue
      const k=rand(.24,.84)*(.4+.72*smooth(.01,1.16,off))*(.65+.85*patch)
      const wheat=plant(p,.049,V(k*1.41,k,k*1.41),rand(.44,.91),rand(-.34,.34),rand(-.31,.31))
      if(occupied(p,k*.85))continue
      stamp(s,side*(verge+off),k*.92,.56)
      ;(i%2?grass:tufts).push(wheat)
    }
    for(let i=0;i<(end-start)*2.47;i++){
      const s=rand(start,end),d=track.sample(s).halfWidth+rand(2.19,11.4)
      const p=planted(track,s,side*d)
      const patch=shade(p)
      if(rand()>.16+.9*patch)continue
      const k=rand(.49,1.6)*(.63+.64*patch)
      const bush=plant(p,.105,V(k*1.22,k,k*1.03),rand(.43,.91),rand(-.17,.17),rand(-.15,.15))
      if(occupied(p,k*1.15))continue
      bushes.push(bush)
      stamp(s,side*d,k*1.17,.59)
    }
    for(let i=0;i<(end-start)*.99;i++){
      const s=rand(start,end),off=rand(.69,5.3)
      const d=side*(track.sample(s).halfWidth+off)
      const p=planted(track,s,d)
      if(rand()>.17+.92*shade(p))continue
      const k=rand(.61,1.28)
      const frond=plant(p,.075,V(k,k,k),rand(.53,.89),rand(-.21,.21),rand(-.21,.21))
      if(occupied(p,k*.98))continue
      ferns.push(frond)
      stamp(s,d,k*.94,.49)
    }
    for(let i=0;i<(end-start)*1.34;i++){
      const s=rand(start,end)
      const edge=track.sample(s).halfWidth
      let off=i%3!==0?rand(1.8,7.4):rand(-.44,1.05)
      const k=off<1.2?rand(.041,.17):.16+Math.pow(rand(),2.85)*2.23
      if(k>.26)off=Math.max(off,1.83+k*.82)
      const p=planted(track,s,side*(edge+off))
      const rock=plant(p,.21*k,V(k,k*rand(.7,1.47),k*rand(.81,1.62)),rand(.64,1.03),rand(-.35,.35),rand(-.23,.23))
      if(occupied(p,k*.9))continue
      if(k>.35){
        const radius=k*.87
        if(blocked(p,radius))continue
        // Adjacent banks use separate random seeds. Reserve a narrow strip
        // across a cell boundary for small rocks only.
        if(Math.min(end-s,s-start)<radius+.29)continue
        solids.push({x:p.x,z:p.z,radius:radius*.85})
      }
      rocks.push(rock)
      stamp(s,side*(edge+off),k*.99+.09,.75)
    }
    for(let j=0;j<2;j++){
      const site=rand(start+1.8,end-1.8)
      const offset=rand(2.39,4.21)
      const lateral=rand(-.72,.72),run=1.63
      const scale=rand(.76,1.4)
      const log=plant(track.sample(site),0,V(1,scale,scale),rand(.72,1.04))
      for(let trial=0;trial<14;trial++){
        const s=start+2.45+wrap(site-start-2.45+trial*9.37,end-start-4.9)
        if(track.checkpoints.some(mark=>Math.abs(mark-s)<3.9)||s>track.length-3.9)continue
        const edge=track.sample(s).halfWidth+(trial>6?2.21:offset)
        const a=planted(track,s-run,side*edge-lateral)
        const b=planted(track,s+run,side*edge+lateral)
        if(blocked(a,.32*scale,b))continue
        const p=planted(track,s,side*edge)
        if(occupied(a,.42*scale)||occupied(b,.42*scale)||occupied(p,.42*scale))continue
        const delta=V(b.x-a.x,b.y-a.y,b.z-a.z),len=delta.length()
        position.set((b.x+a.x)*.5,Math.min((a.y+b.y)*.5,p.y+.08)-.084,(a.z+b.z)*.5)
        const x=delta.normalize(),z=x.clone().cross(axis).normalize()
        const y=z.clone().cross(x)
        log.matrix.makeBasis(x,y,z).scale(V(len/3.44,scale,scale)).setPosition(position)
        logs.push(log)
        // Leave the cut ends unobstructed and stop broad leaves from
        // sprouting through the bark. Fine grasses may grow along the side.
        for(const group of [bushes,ferns]){
          for(let n=group.length-1;n>=0;n--){
            const matrix=group[n].matrix
            const dx=matrix.elements[12]-position.x,dz=matrix.elements[14]-position.z
            const t=Math.min(len*.5,Math.max(-len*.5,dx*x.x+dz*x.z))
            if((dx-x.x*t)**2+(dz-x.z*t)**2<(.35*scale+.53*matrix.getMaxScaleOnAxis())**2)group.splice(n,1)
          }
        }
        for(let k=-1;k<=1;k+=.25){
          stamp(s+k*run,side*edge+k*lateral,scale*.61,.59)
          solids.push({x:position.x+x.x*len*k*.5,z:position.z+x.z*len*k*.5,radius:.32*scale})
        }
        break
      }
    }
  }
  const leaves:Plant[]=[]
  const normal=new Vector3(),scale=new Vector3()
  const colors=[0x69462b,0x917036,0x77502f,0x716a36,0x674233,0x5b6336]
  for(let i=0;i<(end-start)*2;i++) {
    const side=i%2?1:-1,center=rand(start,end),edge=track.sample(center).halfWidth
    const strip=edge+rand(-1.07,.93),n=Math.floor(rand(2,9))
    for(let j=0;j<n;j++){
      const s=center+rand(-1.25,1.25)
      const d=side*(strip+rand(-.42,.42))
      const p=planted(track,s,d,normal)
      if(p.surface==='water'||(p.s<1&&p.s>-.75))continue
      rotation.setFromUnitVectors(axis,normal).multiply(spin.setFromAxisAngle(axis,rand(0,TAU)))
      position.set(p.x,p.y+.0035,p.z)
      scale.set(rand(.53,1.63),rand(.69,1.28),rand(.67,1.53))
      const color=new Color(colors[Math.floor(rand(0,colors.length))]).multiplyScalar(rand(.46,.93))
      leaves.push({matrix:new Matrix4().compose(position,rotation,scale),color})
    }
  }
  return {canopy,young,distance,overstory,grass,tufts,ferns,bushes,rocks,logs,leaves}
}
