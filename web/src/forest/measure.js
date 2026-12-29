import { Matrix4, Ray, Vector3 } from 'three'
import { jumps,marginOffsets,roadOffsets,stepSize,terrainSample } from '../track.ts'

// Independent XZ lookup against the rendered triangle strip, including its
// original diagonal. Only the 25 metre strip on either side is needed.
function terrainLookup(track){
  const ext=marginOffsets.filter(x=>x<=25)
  const offsets=[...ext.map(x=>-x).reverse(),...roadOffsets,...ext]
  const cells=new Map()
  const bin=(i,j)=>i+4096*j
  const add=(a,b,c)=>{
    const x=b.x-a.x,z=b.z-a.z,dx=c.x-a.x,dz=c.z-a.z,det=x*dz-z*dx
    if(Math.abs(det)<1e-8)return
    const tri={a,b,c,x,z,dx,dz,det}
    for(let i=Math.floor(Math.min(a.x,b.x,c.x));i<=Math.max(a.x,b.x,c.x);i++){
      for(let j=Math.floor(Math.min(a.z,b.z,c.z));j<=Math.max(a.z,b.z,c.z);j++){
        const key=bin(i,j)
        if(!cells.has(key))cells.set(key,[])
        cells.get(key).push(tri)
      }
    }
  }
  let row
  for(let raw=0;raw<=track.length;raw+=stepSize){
    const current=offsets.map(d=>{
      const p=terrainSample(track,raw,d)
      return {x:Math.fround(p.x),y:Math.fround(p.y),z:Math.fround(p.z),s:raw,d,e:Math.abs(d)-p.halfWidth}
    })
    if(row)for(let k=1;k<current.length;k++){
      add(row[k-1],row[k],current[k-1])
      add(row[k],current[k],current[k-1])
    }
    row=current
  }
  return p=>{
    const cell=cells.get(bin(Math.floor(p.x),Math.floor(p.z)))
    if(!cell)return
    for(const t of cell){
      const {a,b,c,x,z,dx,dz,det}=t
      const u=((p.x-a.x)*dz-(p.z-a.z)*dx)/det
      const v=((p.z-a.z)*x-(p.x-a.x)*z)/det
      if(u< -1e-7||v< -1e-7||u+v>1.0000001)continue
      const w=1-u-v
      return {h:p.y-a.y*w-b.y*u-c.y*v,e:a.e*w+b.e*u+c.e*v,d:a.d*w+b.d*u+c.d*v,s:a.s*w+b.s*u+c.s*v}
    }
  }
}

// Test a grid of vertical rays directly against the GLB's indexed triangles.
// This checks the underside of the crossbar even on one very large polygon.
function gateOpening(track,parts,index,lookup){
  const triangles=[],middle=new Vector3(),matrix=new Matrix4()
  for(const part of parts){
    part.getMatrixAt(index,matrix)
    const {attributes,index:indices}=part.geometry
    const points=Array.from({length:attributes.position.count},(_,i)=>
      new Vector3().fromBufferAttribute(attributes.position,i).applyMatrix4(matrix))
    for(const point of points)middle.add(point)
    const point=i=>points[indices?indices.getX(i):i]
    for(let i=0;i<(indices?.count??points.length);i+=3){
      triangles.push([point(i),point(i+1),point(i+2)])
    }
  }
  middle.multiplyScalar(1/parts.reduce((sum,p)=>sum+p.geometry.attributes.position.count,0))
  const start=track.nearest(middle.x,middle.z).s
  const gap=s=>Math.min(Math.abs(start-s),track.length-Math.abs(start-s))
  const checkpoint=track.checkpoints.reduce((a,b)=>gap(a)<gap(b)?a:b)
  const half=track.sample(checkpoint).halfWidth
  const ray=new Ray(new Vector3(),new Vector3(0,1,0)),hit=new Vector3()
  let overheadM=Infinity,centerM=Infinity,testedColumns=0
  for(let j=-14;j<=14;j++){
    const d=half*j/14
    let lowest=Infinity
    for(let k=-10;k<=10;k++){
      const p=track.sample(checkpoint+k*.15,d)
      ray.origin.set(p.x,p.y,p.z)
      ray.origin.y-=lookup(ray.origin).h
      for(const [a,b,c] of triangles){
        if(ray.intersectTriangle(a,b,c,false,hit))lowest=Math.min(lowest,hit.y-ray.origin.y)
      }
    }
    if(Number.isFinite(lowest))testedColumns++
    overheadM=Math.min(overheadM,lowest)
    if(Math.abs(d)<3.5)centerM=Math.min(centerM,lowest)
  }
  return {checkpoint,overheadM,centerM,testedColumns}
}

function levels(track,forest,keys){
  const placements={},active={}
  const step=track.length/forest.root.children.length
  for(const [i,section] of forest.root.children.entries()){
    forest.update((i+.5)*step,'high',true)
    for(const mesh of section.children){
      if(!mesh.visible||!mesh.isInstancedMesh||mesh.name.startsWith('Tripo · '))continue
      placements[mesh.name]=(placements[mesh.name]??0)+mesh.count
    }
  }
  for(const quality of ['low','medium','high']){
    const byKey=active[quality]={}
    for(const key of keys)byKey[key]={min:Infinity,max:0}
    for(let s=0;s<track.length;s+=2){
      forest.update(s,quality,true)
      const counts={}
      for(const section of forest.root.children){
        if(!section.visible)continue
        const seen=new Set()
        for(const mesh of section.children){
          if(!mesh.visible||!mesh.name.startsWith('Tripo · '))continue
          const key=mesh.name.slice('Tripo · '.length)
          if(seen.has(key))continue
          seen.add(key)
          counts[key]=(counts[key]??0)+mesh.count
        }
      }
      for(const key of keys){
        const row=byKey[key]
        row.min=Math.min(row.min,counts[key]??0)
        row.max=Math.max(row.max,counts[key]??0)
      }
    }
  }
  forest.update(0,'high',true)
  return {nativeInstancesByLayer:placements,activeStudioInstancesBeforeFrustum:active}
}

export function measure(keys,track,forest){
  const lookup=terrainLookup(track),m=new Matrix4(),p=new Vector3()
  const assets={}
  for(const key of keys){
    const metrics=assets[key]={triangles:0,instances:0,sectors:0,verticesTested:0,floating:0,buried:0,
      highestBaseM:-Infinity,minExposedHeightM:Infinity,roadIntrusions:0,smallestRoadMarginM:Infinity,minHeightM:Infinity,maxHeightM:0}
    if(key==='gate')metrics.openings=[]
    if(key==='log')metrics.highestEndM=-Infinity
    const issues=[]
    for(const section of forest.root.children){
      const parts=section.children.filter(mesh=>mesh.name==='Tripo · '+key)
      if(!parts.length)continue
      const count=parts[0].count
      metrics.instances+=count
      metrics.sectors++
      metrics.triangles=parts.reduce((t,{geometry:g})=>t+(g.index?.count??g.attributes.position.count)/3,0)
      for(let i=0;i<count;i++){
        const log=key==='log'?[]:null
        let min=Infinity,max=-Infinity,left=Infinity,right=Infinity,intrusion=Infinity
        let low=Infinity,high=-Infinity,s,d
        for(const part of parts){
          const pos=part.geometry.attributes.position
          part.getMatrixAt(i,m)
          for(let j=0;j<pos.count;j++){
            p.fromBufferAttribute(pos,j).applyMatrix4(m)
            low=Math.min(low,p.y)
            high=Math.max(high,p.y)
            const ground=lookup(p)
            if(!ground)continue
            metrics.verticesTested++
            const {h,e}=ground
            if(log)log.push(ground)
            if(h<min){s=ground.s;d=ground.d}
            min=Math.min(min,h)
            max=Math.max(max,h)
            if(ground.d<0)left=Math.min(left,h)
            else right=Math.min(right,h)
            const limit=jumps.some(([lip])=>ground.s>lip-2&&ground.s<lip+24)?4.6:2.25
            if(h>.19&&h<=limit)intrusion=Math.min(intrusion,e)
          }
        }
        const base=key==='gate'?Math.max(left,right):min
        if(key==='gate')metrics.openings.push(gateOpening(track,parts,i,lookup))
        if(log){
          const samples=log.map(p=>p.s)
          const a=Math.min(...samples),b=Math.max(...samples),end=(b-a)*.25
          let first=Infinity,last=Infinity
          for(const v of log){
            if(v.s<a+end)first=Math.min(first,v.h)
            if(v.s>b-end)last=Math.min(last,v.h)
          }
          metrics.highestEndM=Math.max(metrics.highestEndM,first,last)
        }
        if(max<=0)metrics.buried++
        metrics.minExposedHeightM=Math.min(metrics.minExposedHeightM,max)
        metrics.minHeightM=Math.min(metrics.minHeightM,high-low)
        metrics.maxHeightM=Math.max(metrics.maxHeightM,high-low)
        metrics.highestBaseM=Math.max(metrics.highestBaseM,base)
        metrics.smallestRoadMarginM=Math.min(metrics.smallestRoadMarginM,intrusion)
        if(base>0)metrics.floating++
        if(intrusion<0)metrics.roadIntrusions++
        if(base>0||intrusion<0)issues.push({s,d,base,intrusion,max})
      }
    }
    if(issues.length)console.log('Conferir '+key,JSON.stringify(issues.slice(0,6)))
  }
  return {
    generatedAt:new Date().toISOString(),lapM:track.length,sections:forest.root.children.length,
    checkpoints:track.checkpoints.length,
    method:'Static scene counts, one placement per object regardless of mesh parts. Distances in metres. Vertices of original GLBs transformed by the game matrices and sampled on nearby terrain triangles. Bases use the lowest vertex per object, separately for each gate support. Road margins apply at 0.19 to 2.25 m above ground, extending to 4.6 m around jumps. Empty samples are null. No claim of continuous collision detection.',
    visibilityMethod:'Every two metres, counts after LOD range culling and before camera or shadow culling. Native layers can share placements, such as trunks and crowns. One GLB with multiple parts counts as one instance.',
    gateMethod:'At each marked checkpoint, vertical rays spaced 15 cm longitudinally over a 3 m interval, at 29 evenly spaced lateral positions. Center M is limited to the central 7 m. All heights use terrain triangle interpolation.',
    assets,...levels(track,forest,keys)
  }
}
