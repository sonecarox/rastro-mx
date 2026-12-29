import { CatmullRomCurve3, Vector3 } from 'three'
import type { Sample, Surface, Track } from './contracts'

export const LAP = 2000
export const TAU = 2*Math.PI
export const sat = (x:number) => Math.max(0,Math.min(1,x))
export const wrap = (x:number,m=LAP) => ((x%m)+m)%m
export const angle = (x:number) => Math.atan2(Math.sin(x),Math.cos(x))
export const smooth = (a:number,b:number,x:number) => {const f=sat((x-a)/(b-a)); return f*f*(3-2*f)}
export const mix = (a:number,b:number,f:number) => a+(b-a)*f
const pts = [[0,0],[-2,-80],[22,-143],[97,-173],[126,-215],[113,-258],[42,-300],[31,-353],[100,-399],[194,-374],[232,-327],[207,-254],[234,-215],[298,-223],[356,-314],[400,-337],[463,-302],[496,-210],[470,-155],[407,-134],[380,-101],[403,-61],[482,-26],[484,35],[434,85],[374,76],[285,12],[239,18],[184,102],[121,122],[43,107],[3,58]]
export const zones = {
  mud: [[34,71],[250,311],[468,525],[674,761],[942,990],[1155,1217],[1436,1510],[1802,1882]],
  gravel: [[128,203],[339,418],[780,899],[1022,1120],[1260,1367],[1610,1755],[1892,1960]]
}
// Centre s, lateral centre, half length, half width. Elliptical boundaries are
// perturbed with a low-frequency ripple, shared by physics and surface shading.
export const pools = [
  [46,-1.8,6,1.5],[60,1.6,5,1.3],[265,-1,7,2.3],[289,2.7,5,1.05],[478,1.4,4,2.05],
  [510,-1.6,7,1.6],[686,-2.3,4,1.4],[714,.3,9,2.6],[741,2.3,6,1.5],[956,-.2,5,2.2],
  [973,2,6,1.4],[1189,-2,8,1.65],[1203,1,4,2.1],[1450,-1.1,7.5,2],[1489,1.3,9,1.7],
  [1817,2.3,4,1.2],[1840,-.2,9,2.5],[1868,-2.5,5,1.2]
]
export const jumps = [[78,1.45,10,15],[218,2.12,13,18],[437,2.5,14,20],[565,1.1,9,12],
   [589,1.25,9,13],[636,2,12,17],[914,1.6,10,16],[1135,1.32,10,15],[1242,1.55,11,16],
   [1392,2.45,13,20],[1550,1,9,13],[1574,1.2,10,15],[1780,1.75,12,15],[1972,1.38,11,15]]
export function patch(s:number,ranges:number[][],fade=5) {
  for(const [a,b] of ranges) if(s>=a-fade&&s<=b+fade) return smooth(0,1,.5+Math.min(s-a,b-s)*.5/fade)
  return 0
}
export function puddle(s:number,d:number) {
  let peak=0
  for(let j=0;j<pools.length;j++) {
    const p=pools[j], ds=(s-p[0])/p[2]
    if(Math.abs(ds)>1.2)continue
    const dd=(d-p[1])/p[3]
    const noise=.075*Math.sin(s*2.5+d*2.2)+.055*Math.sin(s*4.1-d*1.2)+.06*Math.cos(d*8.4)
    peak=Math.max(peak,1-ds*ds-dd*dd+noise)
  }
  return peak
}
function height(s:number) {
  const a=s/LAP*TAU
  let h=6.2*Math.sin(a*2-.74)+3.2*Math.sin(a*5+.97)+1.46*Math.sin(a*9+.1)+.52*Math.cos(a*18)+.11*Math.sin(a*48)
  for (const [c,max,up,down] of jumps) {
    const t = s-c
    if(t>=-up&&t<down){
      // A progressive launch face and a more gradual, slightly concave landing.
      const u= t<0 ? 1+t/up : 1-t/down
      h+=max*u*u*(1.5-.5*u)
    }
  }
  return h
}
export function extraHeight(s:number,d:number,k:number,bank:number,halfWidth:number) {
  const a=Math.abs(d), edge=a-halfWidth
  const berm=smooth(-2.6,1.5,edge)*smooth(.002,.027,Math.abs(k))*(Math.sign(k)*d<0 ? .98:.12)
  const ruts=(Math.cos(d*4.5+Math.sin(s*.33)*.38)+.6*Math.sin(d*8+.21*s))*0.015 + .01*Math.sin(s*1.9-d*2)
  const verge=(.28+.72*Math.sin(.12*s+Math.sign(d)*4)+.25*Math.sin(s*.43-d*.51)+.28*Math.cos(1.42*d+.6*s))*smooth(-.28,3.8,edge)
  const hill=smooth(2,20,edge)*(2.2+1.9*Math.sin(.066*s+d*.24)+2.85*Math.sin(s*.039+d*.08)+1.38*Math.sin(.22*s+.45*d))
  return bank*Math.max(-7,Math.min(d,7))+berm+ruts+verge+hill + smooth(-.1,1.7,edge)*.22
}
export const roadOffsets=[-9,-7.6,-6.6,-6,-5.5,-5,-4.5,-4,-3.5,-3,-2.5,-2,-1.5,-1,-.5,0,.5,1,1.5,2,2.5,3,3.5,4,4.5,5,5.5,6,6.6,7.6,9]
export const stepSize=.5
export const marginOffsets=[10,11.3,13,15,17,19,21,23,25,28,31,34,38,42,47,52,58,64,71]
const limits=new WeakMap<Track,Float32Array>()
// Offset ribbons fold in hairpins. Stop each normal at its medial axis so that
// the wooded slope cannot crop up in the middle of another part of the race.
function ribbons(track:Track) {
  const table=new Float32Array(2*LAP), path=Array.from({length:LAP},(_,s)=>track.sample(s))
  for(let i=0;i<LAP;i++) {
    const p=path[i],ax=Math.cos(p.yaw),az=Math.sin(p.yaw)
    let left=95,right=95
    for(let j=0;j<LAP;j+=3){
      if(Math.min(Math.abs(i-j),LAP-Math.abs(i-j))<7)continue
      const dx=path[j].x-p.x,dz=path[j].z-p.z
      const norm=2*(dx*ax+dz*az),r2=dx*dx+dz*dz
      if(norm>0 && r2<right*norm)right=r2/norm
      if(norm<0 && r2<-left*norm)left=-r2/norm
    }
    table[i*2]=Math.max(11,left)
    table[i*2+1]=Math.max(11,right)
  }
  limits.set(track,table)
  return table
}
export function terrainSample(track:Track,raw:number,d:number) {
  if(Math.abs(d)<=9)return track.sample(raw,d)
  const lut=limits.get(track)??ribbons(track),s=wrap(raw),n=Math.floor(s),k=d>0?1:0
  const max=mix(lut[2*n+k],lut[2*((n+1)%LAP)+k],s-n)
  const dist=Math.abs(d)
  const reach=dist>max*.8 && max<76 ? mix(dist,Math.min(dist,max*1.025),smooth(max*.8,max,dist)):dist
  const p=track.sample(s,Math.sign(d)*reach)
  p.y+=smooth(13,50,reach)*(2.8+1.5*Math.sin(s*.153))
  return p
}
export function gridIndices(rows:number,cols:number) {
  const output=new Uint32Array(rows*(cols-1)*6)
  for(let i=0,t=0;i<rows;i++)for(let j=0;j<cols-1;j++){
    const p=i*cols+j,q=p+cols
    output[t++]=p;output[t++]=p+1;output[t++]=q
    output[t++]=q;output[t++]=p+1;output[t++]=q+1
  }
  return output
}

export class Circuit implements Track {
  length=LAP
  checkpoints=[0,166,328,492,655,832,1000,1172,1326,1502,1666,1846]
  barriers:Track['barriers']=[]
  private line:Sample[]=[]
  private mesh:ReturnType<Track['collider']>|null=null
  constructor(){
    const c=new CatmullRomCurve3(pts.map(([x,z])=>new Vector3(x,0,z)),true)
    c.arcLengthDivisions=8000;c.updateArcLengths()
    const scale=LAP/c.getLength()
    const coords=Array.from({length:LAP},(_,i)=>c.getPointAt(i/LAP).multiplyScalar(scale))
    const heading=(s:number,k:number)=> {
      const p=coords[wrap(s-k)],q=coords[wrap(s+k)]
      return Math.atan2(q.x-p.x,p.z-q.z)
    }
    for(let s=0;s<LAP;s++) {
      const {x,z}=coords[s], y=height(s)
      const curve=angle(heading(s+5,3)-heading(s-5,3))/10
      const bank=-Math.tanh(curve*36)*.154
      const halfWidth=5.35+.34*Math.sin(s/LAP*TAU*8)+.23*Math.sin(s/LAP*TAU*11)+Math.min(.7,Math.abs(curve)*25)
      const pitch=Math.atan((height(wrap(s+1))-height(wrap(s-1)))/2)
      const surface:Surface=patch(s,zones.mud)>.49?'mud':patch(s,zones.gravel)>.49?'gravel':'soil'
      this.line.push({s,x,y,z,yaw:heading(s,1),curve,bank,halfWidth,pitch,surface})
    }
    // Physical blocks define the limits of the taped course, with a soft verge first.
    for (let s=1;s<LAP;s+=2) for(const side of [-1,1]) {
      const {halfWidth}=this.line[s]
      const p=this.sample(s,side*(halfWidth+1.22))
      this.barriers.push({x:p.x,y:p.y+.41,z:p.z,yaw:p.yaw,w:.32,h:1.55,l:2.64})
    }
  }
  sample(raw:number,d=0):Sample {
    const s=wrap(raw), n=Math.floor(s), u=s-n, p=this.line[n],q=this.line[(n+1)%LAP]
    const yaw=p.yaw+angle(q.yaw-p.yaw)*u
    const curve=mix(p.curve,q.curve,u),bank=mix(p.bank,q.bank,u),halfWidth=mix(p.halfWidth,q.halfWidth,u)
    const surface:Surface=p.surface==='mud' && puddle(s,d)>.06 ? 'water':p.surface
    return {s,x:mix(p.x,q.x,u)+Math.cos(yaw)*d,z:mix(p.z,q.z,u)+Math.sin(yaw)*d,
      y:mix(p.y,q.y,u)+extraHeight(s,d,curve,bank,halfWidth),yaw,curve,bank,halfWidth,surface,pitch:mix(p.pitch,q.pitch,u)}
  }
  nearest(x:number,z:number,hint?:number) {
    let best=1e20, index=0
    const find=(i:number)=>{
      const p=this.line[i], ds=(p.x-x)**2+(p.z-z)**2
      if(ds<best){index=i;best=ds}
    }
    if(hint!==undefined) for(let a=-12;a<=12;a++)find(wrap(Math.round(hint)+a))
    if(best>144) {
      for(let n=0;n<LAP;n+=8)find(n)
      const start=index
      for(let a=-8;a<=8;a++)find(wrap(start+a))
    }
    const r=this.line[index]
    const along=(x-r.x)*Math.sin(r.yaw)-(z-r.z)*Math.cos(r.yaw)
    const d=(x-r.x)*Math.cos(r.yaw)+(z-r.z)*Math.sin(r.yaw)
    return {s:wrap(index+along/Math.max(.55,1-d*r.curve)),d}
  }
  collider(){
    if(this.mesh)return this.mesh
    const n=LAP/stepSize,cols=roadOffsets.length
    const vertices=new Float32Array((n+1)*cols*3)
    let t=0
    for(let i=0;i<=n;i++)for(const d of roadOffsets){
      const p=this.sample(i*stepSize,d)
      vertices[t++]=p.x;vertices[t++]=p.y;vertices[t++]=p.z
    }
    return this.mesh={vertices,indices:gridIndices(n,cols)}
  }
}
