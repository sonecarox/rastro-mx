import {
  BoxGeometry, BufferAttribute, BufferGeometry, CatmullRomCurve3, Color, CylinderGeometry, ExtrudeGeometry,
  Float32BufferAttribute, Group, Mesh, MeshStandardMaterial, Quaternion, Shape, ShapeGeometry, SphereGeometry,
  TorusGeometry, TubeGeometry, Vector2, Vector3,
} from 'three'
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js'
import { mergeVertices } from 'three/addons/utils/BufferGeometryUtils.js'
import { finishes, type Finish } from './finish'

// Draw in a side elevation: X forward, Y up, Z to rider's right. The batcher
// converts all positions and normals to the game's -Z forward convention.
export type P=[number,number,number]
export type XY=[number,number]
export type Paint=number|((x:number,y:number,z:number,u:number,v:number)=>number|Color)
export const TAU=2*Math.PI
export const V=(a:P)=>new Vector3(...a)
export const mix=(a:number,b:number,u:number)=>a+(b-a)*u
export const between=(a:P,b:P,f:number):P=>[mix(a[0],b[0],f),mix(a[1],b[1],f),mix(a[2],b[2],f)]
export const signedPow=(v:number,p:number)=>Math.sign(v)*Math.pow(Math.abs(v),p)

export function smooth(list:number[],t:number) {
  const v=Math.min(.999999999,Math.max(0,t))*(list.length-1),i=Math.floor(v),u=v-i
  const a=list[Math.max(0,i-1)],b=list[i],c=list[i+1],d=list[Math.min(i+2,list.length-1)]
  return b+.5*u*((c-a)+u*(2*a-5*b+4*c-d+u*(3*(b-c)+d-a)))
}

export function surface(n:number,m:number,point:(u:number,v:number)=>P,reversed=false) {
  const p:number[]=[],uv:number[]=[],idx:number[]=[]
  for(let i=0;i<=n;i++)for(let j=0;j<=m;j++) {
    p.push(...point(i/n,j/m));uv.push(i/n,j/m)
    if(i===n||j===m)continue
    const a=i*(m+1)+j,b=a+1,c=a+m+1,d=c+1
    if(reversed)idx.push(a,b,c,b,d,c)
    else idx.push(a,c,b,c,d,b)
  }
  const g=new BufferGeometry()
  g.setAttribute('position',new Float32BufferAttribute(p,3))
  g.setAttribute('uv',new Float32BufferAttribute(uv,2))
  g.setIndex(idx);g.computeVertexNormals()
  return g
}

function shape2(points:XY[],fillet:number) {
  const h=new Shape()
  const a=points.map(p=>new Vector2(...p))
  const mid=(i:number,j:number)=>a[i].clone().lerp(a[j],Math.min(.38,fillet/a[i].distanceTo(a[j])))
  for(let i=0;i<a.length;i++){
    const left=mid(i,(i+a.length-1)%a.length),right=mid(i,(i+1)%a.length)
    if(!i)h.moveTo(left.x,left.y);else h.lineTo(left.x,left.y)
    if(fillet>0)h.quadraticCurveTo(a[i].x,a[i].y,right.x,right.y)
  }
  h.closePath()
  return h
}
export function plate(points:XY[],s:number,depth:number,z:(x:number,y:number)=>number,fillet=.006,bevel=.0014) {
  const h=shape2(points,fillet)
  const g=depth>0
    ?new ExtrudeGeometry(h,{depth,curveSegments:3,bevelEnabled:bevel>0,bevelSegments:1,bevelThickness:bevel,bevelSize:bevel})
    :new ShapeGeometry(h,4)
  const pos=g.getAttribute('position'),uv=g.getAttribute('uv')
  for(let i=0;i<pos.count;i++){
    const x=pos.getX(i),y=pos.getY(i)
    pos.setZ(i,s*(z(x,y)+pos.getZ(i)))
    uv.setXY(i,x*2.8+.15,y*2.8+.09)
  }
  if(s<0){
    const index=g.getIndex(),order:number[]=[]
    for(let i=0;i<(index?.count??pos.count);i+=3){
      order.push(index?.getX(i)??i,index?.getX(i+2)??i+2,index?.getX(i+1)??i+1)
    }
    g.setIndex(order)
  }
  g.computeVertexNormals()
  return g
}
export function rim(profile:XY[],x:number,y:number,n=48) {
  return surface(n,profile.length-1,(u,v)=>{
    const a=u*TAU,[r,z]=profile[Math.round(v*(profile.length-1))]
    return [x+Math.cos(a)*r,y+Math.sin(a)*r,z]
  })
}

class Bucket {
  position:number[]=[]
  normal:number[]=[]
  uv:number[]=[]
  color:number[]=[]
  index:number[]=[]
  constructor(public kind:Finish){}
  put(g:BufferGeometry,c:Paint,o:P,repeat?:XY) {
    const pos=g.getAttribute('position'),uv=g.getAttribute('uv'),n=g.getAttribute('normal')
    const k=this.position.length/3
    const cache=new Color()
    if(typeof c==='number')cache.setHex(c)
    for(let i=0;i<pos.count;i++){
      const x=pos.getX(i),y=pos.getY(i),z=pos.getZ(i)
      this.position.push(z-o[2],y-o[1],o[0]-x)
      const len=Math.hypot(n.getX(i),n.getY(i),n.getZ(i))
      if(len>1e-7)this.normal.push(n.getZ(i)/len,n.getY(i)/len,-n.getX(i)/len)
      else this.normal.push(0,1,0)
      const u=uv?.getX(i)??0,v=uv?.getY(i)??0
      this.uv.push(u*(repeat?.[0]??1),v*(repeat?.[1]??1))
      if(typeof c==='function')cache.set(c(x,y,z,u,v))
      this.color.push(Math.max(0,Math.min(255,Math.round(cache.r*255))),
        Math.max(0,Math.min(255,Math.round(cache.g*255))),Math.max(0,Math.min(255,Math.round(cache.b*255))))
    }
    const cnt=g.index?.count??pos.count
    for(let i=0;i<cnt;i++)this.index.push(k+(g.index?.getX(i)??i))
    g.dispose()
  }
  mesh(mat:MeshStandardMaterial){
    const g=new BufferGeometry()
    g.setAttribute('position',new Float32BufferAttribute(this.position,3))
    g.setAttribute('normal',new Float32BufferAttribute(this.normal,3))
    g.setAttribute('uv',new Float32BufferAttribute(this.uv,2))
    g.setAttribute('color',new BufferAttribute(new Uint8Array(this.color),3,true))
    g.setIndex(this.index)
    let indexed=mergeVertices(g,1e-5)
    g.dispose()
    // A rounded cap or closed perforation can give the triangulator a
    // repeated endpoint. Degenerate faces should never count in the benchmark.
    const pos=indexed.getAttribute('position'),tri=indexed.getIndex()!
    const clean:number[]=[],a=new Vector3(),b=new Vector3(),c=new Vector3()
    for(let i=0;i<tri.count;i+=3){
      const ia=tri.getX(i),ib=tri.getX(i+1),ic=tri.getX(i+2)
      a.fromBufferAttribute(pos,ia)
      b.fromBufferAttribute(pos,ib).sub(a)
      c.fromBufferAttribute(pos,ic).sub(a)
      if(b.cross(c).lengthSq()>1e-24)clean.push(ia,ib,ic)
    }
    if(clean.length!==tri.count){
      indexed.setIndex(clean)
      indexed=mergeVertices(indexed,1e-5)
    }
    const out=new Mesh(indexed,mat)
    out.castShadow=out.receiveShadow=true
    return out
  }
}

export class Part {
  group=new Group()
  children:Part[]=[]
  buckets=new Map<Finish,Bucket>()
  constructor(public name:string,public origin:P=[0,0,0]){
    this.group.name=name
  }
  part(name:string,origin:P):Part {
    const q=new Part(name,origin)
    const [x,y,z]=this.origin
    q.group.position.set(origin[2]-z,origin[1]-y,x-origin[0])
    this.group.add(q.group);this.children.push(q)
    return q
  }
  finish(surfaces=finishes()) {
    for(const [kind,pool] of this.buckets){
      const mesh=pool.mesh(surfaces[kind])
      mesh.name=this.name+'_'+kind
      this.group.add(mesh)
    }
    for(const child of this.children)child.finish(surfaces)
    return this.group
  }
  emit(g:BufferGeometry,m:Finish,c:Paint,repeat?:XY) {
    let batch=this.buckets.get(m)
    if(!batch){batch=new Bucket(m);this.buckets.set(m,batch)}
    batch.put(g,c,this.origin,repeat)
  }
  box(c:P,size:P,m:Finish,color:Paint,bevel=0,rot=0,ry=0,rx=0) {
    const g=bevel?new RoundedBoxGeometry(...size,1,bevel):new BoxGeometry(...size)
    g.rotateX(rx).rotateY(ry).rotateZ(rot).translate(...c)
    this.emit(g,m,color)
  }
  ball(c:P,size:P,m:Finish,color:Paint,n=10,k=6) {
    const g=new SphereGeometry(1,n,k).scale(...size).translate(...c)
    this.emit(g,m,color)
  }
  rod(a:P,b:P,r:number,m:Finish,c:Paint,n=10,r2=r,open=false) {
    const A=V(a),B=V(b),delta=B.clone().sub(A)
    const g=new CylinderGeometry(r2,r,delta.length(),n,1,open)
    const q=new Quaternion().setFromUnitVectors(new Vector3(0,1,0),delta.normalize())
    const mid=A.lerp(B,.5)
    g.applyQuaternion(q).translate(mid.x,mid.y,mid.z)
    this.emit(g,m,c)
  }
  ring(p:P,r:number,t:number,m:Finish,c:Paint,n=24,k=6,rx=0,ry=0,rz=0) {
    const g=new TorusGeometry(r,t,k,n).rotateX(rx).rotateY(ry).rotateZ(rz).translate(...p)
    this.emit(g,m,c)
  }
  pipe(points:P[],r:number,m:Finish,c:Paint,n=16,k=8) {
    const g=new TubeGeometry(new CatmullRomCurve3(points.map(V)),n,r,k,false)
    this.emit(g,m,c)
  }
  /** Loft along side-elevation spline with independently shaped top and base. */
  loft(profile:[number,number,number,number][],m:Finish,c:Paint,n=20,k=16,power=.58,shift=0) {
    const list=[0,1,2,3].map(i=>profile.map(line=>line[i]))
    const g=surface(n,k,(u,v)=>{
      const [x,b,t,w]=list.map(q=>smooth(q,u)),a=v*TAU
      return [x,mix(b,t,.5+.5*signedPow(Math.cos(a),power)),signedPow(Math.sin(a),power)*w+shift]
    },true)
    this.emit(g,m,c,[3,1])
  }
  /** Side-facing four-part flanged fastener with dark hex recess. */
  bolt(x:number,y:number,z:number,r=.008,s=Math.sign(z)||1) {
    this.rod([x,y,z],[x,y,z+s*.002],r*1.33,'tube',0x868480,10)
    this.rod([x,y,z+s*.002],[x,y,z+s*.006],r,'polish',0xdfddd4,6)
    this.rod([x,y,z+s*.006],[x,y,z+s*.0063],r*.38,'tube',0x353136,6)
  }
}
