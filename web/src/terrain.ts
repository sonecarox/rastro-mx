import { BufferAttribute, BufferGeometry, Group, HalfFloatType, Matrix4, Mesh, MeshStandardMaterial, PerspectiveCamera, RepeatWrapping, SRGBColorSpace, TextureLoader, Vector3, Vector4, WebGLRenderTarget } from 'three'
import type { GameScene, Quality, Ride, Track } from './contracts'
import { gridIndices, LAP, marginOffsets, patch, pools, puddle, roadOffsets, stepSize, terrainSample, wrap, zones } from './track'
import {terrainBase,terrainNormals,terrainRoughness,terrainUniforms,terrainVaryings,terrainWater} from './terrain-shader'

export function createTerrain(ctx:GameScene,track:Track,plants?:Group) {
  const {renderer,scene,camera}=ctx
  const root=new Group()
  root.name='Serra da Neblina'
  const loader=new TextureLoader()
  function texture(set:string,channel:string) {
    const map=loader.load('./textures/'+set+'_'+channel+'.jpg')
    map.wrapS=map.wrapT=RepeatWrapping
    if(channel==='Diffuse')map.colorSpace=SRGBColorSpace
    map.anisotropy=channel==='Diffuse'?8:4
    return map
  }
  const channels=['Diffuse','nor_gl','arm']
  const [road,soil,loose,forest]=['muddy_tracks','brown_mud_03','brown_mud_rocks_01','forest_ground_04'].map(s=>
    channels.slice(0,s==='forest_ground_04'?2:3).map(c=>texture(s,c)))
  const material=new MeshStandardMaterial({normalMap:road[1],roughness:.46,metalness:.015})
  const reflection=new WebGLRenderTarget(960,540,{type:HalfFloatType,resolveDepthBuffer:false})
  const mirror=new PerspectiveCamera()
  const mirMat=new Matrix4()
  const wheelPositions=new Vector4()
  const time={value:0}, intensity={value:0}
  material.onBeforeCompile=shader=>{
    Object.assign(shader.uniforms,{
      roadColor:{value:road[0]},soilColor:{value:soil[0]},looseColor:{value:loose[0]},forestColor:{value:forest[0]},
      roadArm:{value:road[2]},soilArm:{value:soil[2]},looseArm:{value:loose[2]},
      soilNormal:{value:soil[1]},looseNormal:{value:loose[1]},forestNormal:{value:forest[1]},
      mxClock:time,mxTyres:{value:wheelPositions},mxRefStrength:intensity,
      mxCanopyAO:{value:plants?.userData.occlusion??null},mxHasAO:{value:plants?.userData.occlusion?1:0},
      mxRefProjection:{value:mirMat},mxReflection:{value:reflection.texture},
    })
    shader.vertexShader = terrainVaryings+'\nattribute vec4 mxData;\n'+shader.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\n mxGround=mxData; mxTrack=uv; mxWorld=position;')
    shader.fragmentShader = terrainUniforms+terrainVaryings+shader.fragmentShader
      .replace('#include <map_fragment>',terrainBase)
      .replace('#include <roughnessmap_fragment>',terrainRoughness)
      .replace('#include <normal_fragment_maps>',terrainNormals)
      .replace('#include <opaque_fragment>',terrainWater+'\n#include <opaque_fragment>')
  }
  material.customProgramCacheKey=()=> 'rastro-mx-ground-v1'
  // Extend the normals one row on each side of the 50 metre sectors.
  // The extra strips smooth joins, but never enter the draw range.
  const extra=marginOffsets
  const offsets=[...extra.map(d=>-d).reverse(),...roadOffsets,...extra]
  const count=offsets.length
  const segment=50
  const rows=segment/stepSize+2
  const idx=gridIndices(rows,count)
  const sharedIndex=new BufferAttribute(new Uint16Array(idx),1)
  const pieces:Mesh[]=[]
  for(let start=0;start<LAP;start+=segment){
    const mesh=new BufferGeometry()
    let a=0,b=0,c=0
    const pos=new Float32Array((rows+1)*count*3)
    const uv=new Float32Array((rows+1)*count*2)
    const data=new Float32Array((rows+1)*count*4)
    for(let i=-1;i<rows;i++){
      const raw=start+i*stepSize,s=wrap(raw)
      const rock=patch(s,zones.gravel,8),mud=patch(s,zones.mud,6)
      for(const d of offsets){
        const p=terrainSample(track,s,d)
        pos[a++]=p.x;pos[a++]=p.y;pos[a++]=p.z
        uv[b++]=d;uv[b++]=raw
        data[c++]=Math.abs(d)-p.halfWidth;data[c++]=rock;data[c++]=mud;data[c++]=Math.abs(d)<6&&mud>0?puddle(s,d):0
      }
    }
    mesh.setAttribute('position',new BufferAttribute(pos,3))
    mesh.setAttribute('uv',new BufferAttribute(uv,2))
    mesh.setAttribute('mxData',new BufferAttribute(data,4))
    mesh.setIndex(sharedIndex)
    mesh.computeVertexNormals()
    mesh.setDrawRange((count-1)*6,(rows-2)*(count-1)*6)
    mesh.computeBoundingSphere()
    const item=new Mesh(mesh,material)
    item.receiveShadow=true
    item.name='Trecho '+start
    item.renderOrder=-1
    pieces.push(item);root.add(item)
  }
  scene.add(root)
  let frame=0
  let preset:Quality|undefined
  const refUp=new Vector3(),normal=new Vector3(),eye=new Vector3(),look=new Vector3()
  const update=(t:number,state:Ride,quality:Quality,bike:Group)=>{
    const {s,x,yaw,z}=state
    const a=Math.sin(yaw)*.74,b=Math.cos(yaw)*.74
    wheelPositions.set(x+a,z-b,x-a,z+b)
    time.value=t
    for(let i=0;i<pieces.length;i++){
      const ball=pieces[i].geometry.boundingSphere!
      pieces[i].visible=ball.center.distanceToSquared(camera.position)<(ball.radius+(quality==='low'?140:184))**2
    }
    intensity.value=0
    if(quality==='low')return
    if(quality!==preset){
      preset=quality;frame=0
      if(quality==='high')reflection.setSize(960,540)
      else reflection.setSize(560,315)
    }
    const pool=pools.find(([mid,,len])=>{const delta=wrap(mid-s+LAP*.5)-LAP*.5;return delta>=-len-5 && delta<56})
    if(!pool)return
    const [center,lateral]=pool
    const p=track.sample(center,lateral)
    const xSlope=p.bank*Math.cos(p.yaw)+Math.sin(p.yaw)*Math.tan(p.pitch)
    const zSlope=p.bank*Math.sin(p.yaw)-Math.cos(p.yaw)*Math.tan(p.pitch)
    normal.set(-xSlope,1,-zSlope).normalize()
    eye.set(p.x,p.y,p.z)
    const dist=camera.position.clone().sub(eye).dot(normal)
    if(dist<.1)return
    intensity.value=Math.min(1,(dist-.1)*3)
    if(quality==='medium' && (frame++%2)===1)return
    camera.updateMatrixWorld()
    mirror.position.copy(camera.position).addScaledVector(normal,-2*dist)
    mirror.fov=camera.fov+6;mirror.aspect=camera.aspect;mirror.near=.06;mirror.far=152
    mirror.updateProjectionMatrix()
    look.set(0,0,-1).applyQuaternion(camera.quaternion).reflect(normal).add(mirror.position)
    refUp.set(0,1,0).applyQuaternion(camera.quaternion).reflect(normal)
    mirror.up.copy(refUp)
    mirror.lookAt(look)
    mirror.updateMatrixWorld()
    mirMat.multiplyMatrices(mirror.projectionMatrix,mirror.matrixWorldInverse)
    const original=renderer.getRenderTarget()
    const oldShadow=renderer.shadowMap.autoUpdate
    const show=bike.visible
    renderer.shadowMap.autoUpdate=false
    root.visible=false;bike.visible=false
    try {
      renderer.setRenderTarget(reflection)
      renderer.clear()
      renderer.render(scene,mirror)
    } finally {
      renderer.setRenderTarget(original)
      renderer.shadowMap.autoUpdate=oldShadow
      root.visible=true;bike.visible=show
    }
  }
  return {root,update,dispose(){
    root.removeFromParent();pieces.forEach(p=>p.geometry.dispose());material.dispose()
    reflection.dispose()
    for(const tex of [...road,...soil,...loose,...forest])tex.dispose()
  }}
}
