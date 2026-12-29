import {
  BufferGeometry, Color, Float32BufferAttribute, IcosahedronGeometry, Vector3
} from 'three'
import { TAU } from '../track'

export type Tile = [number,number,number,number]
export const V=(x:number,y:number,z:number)=>new Vector3(x,y,z)
const up=V(0,1,0)

export function generator(initial:number) {
  let state=initial
  return function rand(lo=0,hi=1) {
    state=Math.imul(state,1664525)+1013904223|0
    return lo+(hi-lo)*(state>>>0)/4294967296
  }
}

// Pixel rectangles are inset to protect UVs from the neighboring cell at
// oblique angles. A negative width intentionally mirrors directional art.
export function tile(x:number,y:number,w:number,h:number,pad=4):Tile {
  return [(x+Math.sign(w)*pad)/2048,1-(y+h-pad)/2048,(w-2*pad*Math.sign(w))/2048,(h-2*pad)/2048]
}
export class Geometry {
  private coords:number[]=[]
  private uv:number[]=[]
  private colour:number[]=[]
  private normal:number[]=[]
  private index:number[]=[]
  quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,rect:Tile,tone:number|number[]=1,n?:Vector3) {
    const id=this.coords.length/3
    const normal=n || b.clone().sub(a).cross(d.clone().sub(a)).normalize()
    const [u,v,w,h]=rect
    this.uv.push(u,v,u+w,v,u+w,v+h,u,v+h)
    let j=0
    for(const p of [a,b,c,d]){
      this.coords.push(p.x,p.y,p.z)
      this.normal.push(normal.x,normal.y,normal.z)
      const q=typeof tone==='number'?tone:tone[j++]
      this.colour.push(q,q,q)
    }
    this.index.push(id,id+1,id+2,id,id+2,id+3)
    return this
  }
  tint(r:number,g:number,b:number) {
    for(let j=this.colour.length-12;j<this.colour.length;j+=3){
      this.colour[j]*=r
      this.colour[j+1]*=g
      this.colour[j+2]*=b
    }
  }
  finish(){
    const g=new BufferGeometry()
    g.setAttribute('position',new Float32BufferAttribute(this.coords,3))
    g.setAttribute('uv',new Float32BufferAttribute(this.uv,2))
    g.setAttribute('color',new Float32BufferAttribute(this.colour,3))
    g.setAttribute('normal',new Float32BufferAttribute(this.normal,3))
    g.setIndex(this.index)
    return g
  }
}

const BOWS = [tile(0,0,1024,512),tile(1024,0,1024,512),tile(0,512,1024,512),tile(1024,512,1024,512)]
const TREES = [tile(0,1024,512,1024),tile(512,1024,512,1024)]
const SEDGE = [tile(1024,1024,512,376), tile(1536,1024,512,376)]
const SHRUB = tile(1024,1642,1024,406)
const FERN = tile(1024,1400,1024,242)

// One tapered bark shell with flared roots and old branch scars. The trunk
// continues below ground to meet steep banks between terrain samples.
function stem(g:Geometry,a:Vector3,b:Vector3,r0:number,r1:number,n:number,v0:number,v1:number,dark:number,light:number) {
  const axis=b.clone().sub(a).normalize()
  const side=axis.clone().cross(Math.abs(axis.y)>.95?V(0,0,1):up).normalize()
  const forward=axis.clone().cross(side)
  const radial=(theta:number)=>side.clone().multiplyScalar(Math.cos(theta)).addScaledVector(forward,Math.sin(theta))
  for(let j=0;j<n;j++){
    const d=radial(j*TAU/n),e=radial((j+1)*TAU/n)
    g.quad(a.clone().addScaledVector(d,r0),a.clone().addScaledVector(e,r0),
           b.clone().addScaledVector(e,r1),b.clone().addScaledVector(d,r1),
           [j/n,v0,1/n,v1-v0],[dark,dark,light,light])
  }
}
export function trunk(compact=false){
  const g=new Geometry(),rand=generator(44)
  if(compact) {
    stem(g,V(0,-1.25,0),V(0,4.7,0),.318,.206,7,-1.25/2.55,4.7/2.55,.48,.95)
    stem(g,V(0,4.7,0),V(0,18,0),.206,.016,7,4.7/2.55,18/2.55,.95,.76)
    return g.finish()
  }
  const heights=[-1.25,.05,.71,4.7,10,15,18]
  const radii=[.45,.39,.26,.206,.145,.063,.015]
  for(let j=1;j<heights.length;j++){
    const a=heights[j-1],b=heights[j]
    stem(g,V(0,a,0),V(0,b,0),radii[j-1],radii[j],j<4?9:6,a/2.55,b/2.55,
      j===1?.19:j===2?.43:.95,j===1?.43:.95)
  }
  for(let i=0;i<15;i++) {
    const theta=i*2.399963+rand(-.5,.5)
    const y=rand(1.6,9.8), size=rand(.24,1)
    stem(g,V(0,y,0),V(Math.cos(theta)*size,y+rand(-.27,.23),Math.sin(theta)*size),
      rand(.028,.08),.011,3,0,.35,.46,.78)
  }
  for(let i=0;i<6;i++){
    const theta=i*TAU/6+rand(-.43,.43)
    const size=rand(.65,1.22)
    stem(g,V(0,rand(.21,.64),0),V(Math.cos(theta)*size,-1.03,Math.sin(theta)*size),.15,.036,4,.22,.75,.61,.31)
  }
  return g.finish()
}

export function crown(kind:number,compact=false) {
  const g=new Geometry(), rand=generator(313+kind*457)
  const levels=kind?18:16
  const start=kind?3.5:6.32
  for(let level=-3;level<levels;level++){
    const dead=level<0
    const t=Math.max(0,level/(levels-1))
    const h=dead?start+(level+.5)*.61:start+(18.1-start)*t
    const count=dead?4:Math.ceil(7-2.3*t)
    const azimuth=rand(0,TAU)
    for(let i=0;i<count;i++){
      if(rand()<(dead?.23:.085))continue
      const th=azimuth+TAU*i/count+rand(-.41,.41)
      const radial=V(Math.cos(th),0,Math.sin(th))
      const tangent=V(-Math.sin(th),0,Math.cos(th))
      const length=(dead?rand(.95,2.39):(.42+4.04*Math.pow(1-t,.68))*rand(.65,1.2))
      const width=length*rand(.22,.32)
      const dy=dead?rand(-.9,.19):Math.max(kind?-1.57:-.92,length*rand(-.44+.55*t,.083+.46*t))
      const root=V(0,h+rand(-.27,.27),0)
      const end=root.clone().addScaledVector(radial,length).addScaledVector(up,dy)
      const light=rand(.63,1.13)*(.83+.33*t)
      const warm=rand(.63,1.32)
      const bend=length*rand(-.17,-.046)
      const offset=rand(-.16,.16)*length
      const roll=rand(-.56,.56)
      const card=(span:Vector3,map:Tile)=>{
        // Flex and twist the bough down under the rain. An asymmetric cut
        // prevents rays through the crown from revealing intersecting planes.
        const [u,v,w,h]=map
        const slices=dead||compact?1:2
        const start=span.clone().multiplyScalar(.62)
        let left=root.clone().sub(start),right=root.clone().add(start)
        for(let j=1;j<=slices;j++){
          const frac=j/slices, curve=4*frac*(1-frac)
          const c=root.clone().lerp(end,frac).addScaledVector(up,curve*bend).addScaledVector(tangent,curve*offset)
          const axis=span.clone().applyAxisAngle(radial,roll*frac).multiplyScalar(.83+.31*curve)
          const a=c.clone().sub(axis),b=c.clone().add(axis)
          g.quad(left,a,b,right,[u+(j-1)*w/slices,v,w/slices,h],
            [light*(.54+frac*.23),light*(.68+frac*.32),light*(.78+frac*.35),light*(.64+frac*.22)],
            radial.clone().addScaledVector(up,1.4).normalize())
            .tint(warm,1,1.21-.26*warm)
          left=a;right=b
        }
      }
      card(up.clone().multiplyScalar(width).addScaledVector(tangent,rand(-.45,.45)*width),BOWS[dead?3:rand()>.45?1:0])
      if(!dead){
        // Keep the PRNG sequence identical in both LODs. The lower level
        // retains every bough at its authored position and silhouette.
        const horizontal=tangent.clone().multiplyScalar(width*1.27).addScaledVector(up,rand(-.47,.47)*width)
        if(!compact||(level+i)%3===0)card(horizontal,BOWS[2])
      }
    }
  }
  return g.finish()
}

export function distantPine() {
  const g=new Geometry()
  for(let j=0;j<3;j++){
    const t=j*Math.PI/3, a=V(4.6*Math.cos(t),0,4.6*Math.sin(t))
    g.quad(V(-a.x,-.78,-a.z),V(a.x,-.78,a.z),V(a.x,18.1,a.z),V(-a.x,18.1,-a.z),
      TREES[j%2],[.67,.67,1.13,1.13],up)
  }
  return g.finish()
}

export function tuft(bush=false) {
  const g=new Geometry()
  for(let j=0;j<3;j++){
    const angle=Math.PI*j/3
    const wide=bush?1:.62, height=bush?1.15:.82
    const x=Math.cos(angle)*wide, z=Math.sin(angle)*wide
    const dx=z*.19,dz=-x*.19
    g.quad(V(-x,-.15,-z),V(x,-.15,z),V(x+dx,height,z+dz),V(-x+dx,height,-z+dz),
      bush?SHRUB:SEDGE[j%2],[.4,.4,1.11,1.11],V(dx*1.6,1,dz*1.6).normalize())
  }
  return g.finish()
}

export function fern(){
  const g=new Geometry(), r=generator(6731)
  for(let n=0;n<13;n++){
    const h=r(.31,.83), angle=n*2.39996+r(-.21,.21)
    const axis=V(Math.cos(angle),0,Math.sin(angle)), side=V(-axis.z,0,axis.x)
    const reach=r(.62,.98)*(1.4-h)
    const w=r(.065,.135)
    const point=(t:number,k:number)=>axis.clone().multiplyScalar(reach*t)
      .addScaledVector(up,-.085+h*Math.sin(t*2.4)+k*t*.03).addScaledVector(side,w*k)
    const [u,v,du,dv]=FERN
    for(let i=0;i<3;i++){
      const a=i/3,b=(i+1)/3
      g.quad(point(a,-1),point(b,-1),point(b,1),point(a,1),
        [u+du*a,v,du/3,dv],[.49+.45*a,.49+.45*b,.58+.45*b,.58+.45*a],
        up.clone().addScaledVector(axis,.54-a).normalize())
    }
  }
  return g.finish()
}

export function fallenLog() {
  const g=new Geometry(),r=generator(297)
  stem(g,V(-1.74,.21,0),V(1.7,.21,0),.227,.15,9,0,2,.86,.67)
  for(let i=0;i<7;i++){
    const x=r(-1.47,1.58)
    stem(g,V(x,.21,0),V(x+r(-.28,.28),r(.11,.62),r(-.47,.47)),.08,.035,4,0,.28,.7,.68)
  }
  for(const x of [-1.74,1.7]){
    const radius=x<0?.226:.15
    for(let j=0;j<9;j++){
      const a=j*TAU/9,b=(j+1)*TAU/9
      const edge=(t:number)=>V(x,.21-radius*Math.sin(t),radius*Math.cos(t))
      g.quad(V(x,.21,0),edge(a),edge(b),V(x,.21,0),[.2,.24,.075,.075],1.92,V(Math.sign(x),0,0))
    }
  }
  return g.finish()
}
export function boulder() {
  const g=new IcosahedronGeometry(.63,1)
  const a=g.getAttribute('position')
  const colors=[]
  for(let j=0;j<a.count;j++){
    const x=a.getX(j),y=a.getY(j),z=a.getZ(j)
    const k=1+.134*Math.sin(x*12+z*6)*Math.cos(y*14+z*4)
    a.setXYZ(j,x*k+.18*y,.32+Math.min(.38,y*k*.86),z*k*.83)
    const color=new Color().setRGB(.84+.38*y,.88+.46*y,.82+.37*y)
    colors.push(color.r,color.g,color.b)
  }
  g.setAttribute('color',new Float32BufferAttribute(colors,3))
  g.computeVertexNormals()
  return g
}

export function litter(){
  const g=new Geometry()
  const surface:Tile=[0,0,1,1]
  const h=[-.068,-.025,.018,.065]
  const widths=[.001,.032,.023,.001]
  const center=(i:number)=>V(.005*Math.sin(i*1.4),i===3?.012:.001,h[i])
  for(let i=0;i<3;i++){
    const edge=(j:number,side:number)=>center(j).add(V(side*widths[j],.004+.002*side,0))
    g.quad(edge(i,-1),edge(i+1,-1),center(i+1),center(i),surface,[.55,.81,1,.86])
    g.quad(center(i),center(i+1),edge(i+1,1),edge(i,1),surface,[.76,.86,.62,.48])
  }
  return g.finish()
}
