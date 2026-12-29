import { Group, Mesh, Vector3 } from 'three'

// Sample the completed bike in a uniform grid of roughly 4 mm cells. This is a
// small-scale, direction-independent contact pass with no baked light sources.
// It is applied once during export, keeping runtime materials standard glTF PBR.
export function bakeContact(root:Group) {
  const resolution=245
  const X=220,Y=328,Z=540
  const grid=new Uint8Array(X*Y*Z)
  const center=new Vector3(110,6,270)
  const surfaces:{mesh:Mesh; coords:Float32Array}[]=[]
  const a=new Vector3(),b=new Vector3(),c=new Vector3(),ab=new Vector3(),ac=new Vector3()
  root.updateMatrixWorld(true)
  root.traverse(item=>{
    if(!(item instanceof Mesh))return
    const mesh=item as Mesh,attr=mesh.geometry.getAttribute('position')
    const idx=mesh.geometry.getIndex()!
    const coords=new Float32Array(attr.count*3)
    for(let i=0;i<attr.count;i++){
      a.fromBufferAttribute(attr,i).applyMatrix4(mesh.matrixWorld).multiplyScalar(resolution).add(center)
      coords.set([a.x,a.y,a.z],3*i)
    }
    surfaces.push({mesh,coords})
    for(let k=0;k<idx.count;k+=3){
      a.fromArray(coords,idx.getX(k)*3)
      b.fromArray(coords,idx.getX(k+1)*3)
      c.fromArray(coords,idx.getX(k+2)*3)
      ab.subVectors(b,a);ac.subVectors(c,a)
      const n=Math.ceil(Math.max(ab.length(),ac.length())*1.18)||1
      ab.multiplyScalar(1/n);ac.multiplyScalar(1/n)
      for(let row=0;row<=n;row++){
        let x=a.x+ac.x*row,y=a.y+ac.y*row,z=a.z+ac.z*row
        for(let col=0;col<=n-row;col++){
          grid[(x|0)+((y|0)+(z|0)*Y)*X]=1
          x+=ab.x;y+=ab.y;z+=ab.z
        }
      }
    }
  })
  const n=64
  const directions=Array.from({length:n},(_,i)=>{
    const z=(i+.5)*2/n-1,r=Math.sqrt(1-z*z),theta=i*2.3999632297
    return new Vector3(r*Math.cos(theta),r*Math.sin(theta),z)
  })
  for(const {mesh,coords} of surfaces){
    const geom=mesh.geometry,col=geom.getAttribute('color'),nor=geom.getAttribute('normal')
    const shade=new Float32Array(col.count)
    const soft=/paint|number/.test(mesh.name)
    for(let i=0;i<col.count;i++){
      const x=coords[i*3],y=coords[i*3+1],z=coords[i*3+2]
      const nx=nor.getX(i),ny=nor.getY(i),nz=nor.getZ(i)
      let sum=0,weight=0
      for(const d of directions){
        const w=nx*d.x+ny*d.y+nz*d.z
        if(w<.06)continue
        weight+=w
        let px=x+nx*1.16+d.x,py=y+ny*1.16+d.y,pz=z+nz*1.16+d.z
        for(let step=0;step<27;step++){
          if(px<0||py<0||pz<0||px>=X||py>=Y||pz>=Z)break
          if(grid[(px|0)+((py|0)+(pz|0)*Y)*X]){
            sum+=w*(1-step/27)**1.1;break
          }
          px+=d.x;py+=d.y;pz+=d.z
        }
      }
      // Preserve reflective details in recesses. Glassy plastics avoid harsh falloff.
      const visibility=1-sum/weight
      shade[i]=soft?.53+.47*visibility:.22+.78*visibility**1.45
    }
    // Diffuse the field over immediate neighbors to avoid dot patterns on thin tubes.
    const idx=geom.getIndex()!
    const sums=new Float32Array(col.count),counts=new Float32Array(col.count)
    for(let k=0;k<idx.count;k+=3){
      const A=idx.getX(k),B=idx.getX(k+1),C=idx.getX(k+2)
      const face=(shade[A]+shade[B]+shade[C])/3
      sums[A]+=face;sums[B]+=face;sums[C]+=face
      counts[A]++;counts[B]++;counts[C]++
    }
    for(let i=0;i<col.count;i++){
      const f=.42*shade[i]+.58*(counts[i]?sums[i]/counts[i]:1)
      col.setXYZ(i,col.getX(i)*f,col.getY(i)*f,col.getZ(i)*f)
    }
  }
}
