// Run from the project root with node --import tsx src/forest/audit.mjs.
// CPU checks on the native scene, independent of browser and GPU timings.
// A vertex clearance probe does not guarantee triangle-level collision safety.
import assert from 'node:assert/strict'
import { BoxGeometry, Group, Matrix4, Mesh, MeshBasicMaterial, Texture, TextureLoader, Vector3 } from 'three'
import { Circuit, jumps } from '../track.ts'
import { createForest } from '../forest.ts'
import { hasPad, pad, planted } from './contacts.ts'

const track=new Circuit()
function buildScene(models={}) {
  const load=TextureLoader.prototype.load
  TextureLoader.prototype.load=()=>new Texture()
  try {return createForest(track,models)}
  finally {TextureLoader.prototype.load=load}
}

// Exercise the five optional model slots with nested coordinate frames.
// These test boxes are never rendered, exported or used as benchmark data.
function checkInstanceTransforms(){
  const models={},bases={}
  const box=new BoxGeometry(1,1,1),material=new MeshBasicMaterial()
  for(const [key,w,h,d] of [
    ['fern',1,.75,1],['pine',.4,16,.4],['log',3.4,.4,.4],['rock',1.25,.8,1],['gate',12.8,1,.7]
  ]){
    const model=new Group(),node=new Group(),part=new Mesh(box,material)
    node.scale.setScalar(.5)
    part.scale.set(w*2,h*2,d*2)
    part.position.y=key==='gate'?9:h
    bases[key]=-part.position.y/part.scale.y
    node.add(part)
    model.add(node)
    models[key]=model
  }
  const forest=buildScene(models)
  const matrix=new Matrix4(),base=new Vector3(),counts={}
  try {
    for(const [index,section] of forest.root.children.entries()){
      forest.update((index+.5)*track.length/forest.root.children.length,'high',true)
      for(const mesh of section.children){
        if(!mesh.name.startsWith('Tripo · '))continue
        assert.ok(mesh.visible&&mesh.frustumCulled&&mesh.isInstancedMesh)
        const key=mesh.name.slice('Tripo · '.length)
        counts[key]=(counts[key]??0)+mesh.count
        for(let i=0;i<mesh.count;i++){
          mesh.getMatrixAt(i,matrix)
          assert.ok(Number.isFinite(matrix.determinant())&&matrix.determinant()>0)
          base.set(0,bases[key],0).applyMatrix4(matrix)
          const n=track.nearest(base.x,base.z)
          if(key==='gate')assert.ok(Math.abs(n.d)<.02)
          else assert.ok(Math.abs(n.d)>track.sample(n.s).halfWidth-.08)
        }
      }
    }
    assert.equal(counts.gate,track.checkpoints.length)
    for(const key of Object.keys(models))assert.ok(counts[key]>0)
    forest.update(0,'high',false)
    forest.root.traverseVisible(node=>assert.ok(!node.name.startsWith('Tripo · ')))
  } finally {
    forest.dispose()
    box.dispose()
    material.dispose()
  }
}

function checkTreeLine(forest) {
  // The grass and litter deliberately stray onto the verge. Inspect the
  // substantial roadside objects and low boughs in the highest LOD.
  const inspected=new Set([
    'Abetos · copas','Pinheiros · copas','Pinheiros · troncos','Encosta · copas',
    'Arbustos','Musgo · matacões','Madeira caída'
  ])
  const results={},point=new Vector3(),matrix=new Matrix4()
  const length=track.length/forest.root.children.length
  for(const [index,section] of forest.root.children.entries()){
    forest.update((index+.5)*length,'high',true)
    assert.ok(section.visible)
    for(const mesh of section.children){
      if(!mesh.visible||!mesh.isInstancedMesh||!inspected.has(mesh.name))continue
      const positions=mesh.geometry.attributes.position
      const row=results[mesh.name]??={instances:0,vertices:0,intrusions:0,minClearance:Infinity}
      for(let i=0;i<mesh.count;i++){
        mesh.getMatrixAt(i,matrix)
        const origin=track.nearest(matrix.elements[12],matrix.elements[14])
        if(Math.abs(origin.d)>15)continue
        const base=track.sample(origin.s)
        row.instances++
        for(let j=0;j<positions.count;j++){
          point.fromBufferAttribute(positions,j).applyMatrix4(matrix)
          if(point.y>base.y+8)continue
          const {s,d}=track.nearest(point.x,point.z,origin.s)
          if(Math.abs(d)>7.5)continue
          const road=track.sample(s,d)
          const nearJump=jumps.some(([lip])=>s>lip-2&&s<lip+24)
          const height=point.y-road.y
          if(height<.19||height>(nearJump?4.6:2.25))continue
          const clearance=Math.abs(d)-road.halfWidth
          row.vertices++
          row.minClearance=Math.min(row.minClearance,clearance)
          if(clearance<0)row.intrusions++
        }
      }
    }
  }
  console.table(results)
  for(const name of inspected){
    const row=results[name]
    assert.ok(row?.vertices>0,'Nenhum vértice inspecionado em '+name)
    assert.equal(row.intrusions,0,'Invasão da pista em '+name)
  }
}

function checkBarrierBases() {
  let checked=0,maxGap=-Infinity
  for(let m=1;m<track.length;m+=2)for(const side of [-1,1]){
    const road=track.sample(m)
    if(!hasPad(road,side,track))continue
    const p=planted(track,m,side*(road.halfWidth+pad.offset))
    const t=p.yaw+side*Math.PI/2
    for(const a of [-pad.length/2,0,pad.length/2])for(const b of [-pad.thickness/2,pad.thickness/2]){
      const x=p.x+Math.cos(t)*a-Math.sin(t)*b
      const z=p.z+Math.sin(t)*a+Math.cos(t)*b
      const n=track.nearest(x,z,m)
      const ground=planted(track,n.s,n.d)
      maxGap=Math.max(maxGap,p.y-pad.sink-ground.y)
    }
    checked++
  }
  assert.ok(checked>0&&maxGap<=0,'Proteção sem contato com o solo')
  console.log('Proteções',checked,'maior distância da base ao solo (m)',maxGap)
}

function checkTape(forest) {
  // Read the actual lower edge of each ribbon quad. Both tape designs live in
  // the same band of the course atlas, between rows 1320 and 1620.
  const a=new Vector3(),b=new Vector3(),p=new Vector3()
  let gap=Infinity,count=0
  for(const section of forest.root.children){
    const {position,uv}=section.getObjectByName('Sinalização').geometry.attributes
    for(let i=0;i<position.count;i+=4){
      const row=2048*(1-uv.getY(i))
      if(row<1320||row>=1620)continue
      a.fromBufferAttribute(position,i)
      b.fromBufferAttribute(position,i+1)
      for(let j=0;j<=6;j++){
        p.lerpVectors(a,b,j/6)
        const n=track.nearest(p.x,p.z)
        gap=Math.min(gap,p.y-planted(track,n.s,n.d).y)
      }
      count++
    }
  }
  console.log('Trechos de fita',count,'folga mínima (m)',gap)
  assert.ok(count>0&&gap>0,'Fita atravessa o terreno')
}

function checkVisibility(forest) {
  // Counts before renderer culling. Only browser telemetry measures frame cost.
  const counts={}
  let previous=0
  for(const quality of ['low','medium','high']){
    let min=Infinity,max=0,total=0,samples=0
    for(let m=0;m<track.length;m+=2){
      forest.update(m,quality,true)
      let triangles=0
      forest.root.traverseVisible(mesh=>{
        if(!mesh.isMesh)return
        assert.ok(mesh.frustumCulled&&!mesh.name.startsWith('Base ·'))
        triangles+=(mesh.geometry.index?.count??mesh.geometry.attributes.position.count)/3*(mesh.count??1)
      })
      min=Math.min(min,triangles)
      max=Math.max(max,triangles)
      total+=triangles
      samples++
    }
    assert.ok(min>0&&total>previous,'Nível de detalhe inválido em '+quality)
    previous=total
    counts[quality]={min,mean:total/samples,max}
  }
  console.log('Triângulos da floresta nativa antes do recorte da câmera')
  console.table(counts)
  forest.update(0,'high',false)
  const layers=new Set()
  forest.root.traverseVisible(mesh=>{if(mesh.isMesh)layers.add(mesh.name)})
  assert.ok(layers.has('Base · troncos')&&layers.has('Sinalização')&&!layers.has('Pinheiros · troncos'))
}

const forest=buildScene()
try {
  checkBarrierBases()
  checkTape(forest)
  checkVisibility(forest)
  checkTreeLine(forest)
} finally {
  forest.dispose()
}
assert.equal(forest.root.children.length,0)
checkInstanceTransforms()
