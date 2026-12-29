import { Group, Mesh, Vector3 } from 'three'

/** A single fixed lens and orbit radius for both stations. Bound every possible
 * azimuth by revolving the vertices about Y, keeping a 1 cm radial profile.
 * Only the pitch or panel size changes the fit. Zoom is optical, so it never
 * pushes the eye into a near wheel while looking down the bike's axis. */
export const lens=20, aimHeight=.646

export function orbitFit(models:Array<Group|undefined>) {
  const profile = new Map<number,[number,number]>()
  const v = new Vector3()
  for(const root of models) {
    if(!root)continue
    root.updateMatrixWorld(true)
    root.traverseVisible(obj=>{
      if(!(obj instanceof Mesh))return
      const attr=obj.geometry.getAttribute('position')
      for(let i=0;i<attr.count;i++){
        v.fromBufferAttribute(attr,i).applyMatrix4(obj.matrixWorld)
        const r=Math.ceil(100*Math.hypot(v.x,v.z))/100
        const h=v.y-aimHeight
        const span=profile.get(r)
        if(span){span[0]=Math.min(h,span[0]);span[1]=Math.max(h,span[1])}
        else profile.set(r,[h,h])
      }
    })
  }
  const ty=1/(Math.tan(lens*Math.PI/360)*.933)
  return (aspect:number,pitch:number)=>{
    const c=Math.cos(pitch),s=Math.sin(pitch),tx=ty/aspect
    const wide=Math.hypot(c,tx)
    let distance=1.5
    for(const [r,[lo,hi]] of profile){
      distance=Math.max(distance,
        wide*r+(s<0?lo:hi)*s,
        Math.abs(c-s*ty)*r+hi*(s+c*ty),
        Math.abs(c+s*ty)*r+lo*(s-c*ty))
    }
    return distance
  }
}
