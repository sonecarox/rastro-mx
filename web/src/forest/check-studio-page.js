import * as T from 'three'
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js'
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js'
import { ground } from '../assets.ts'
import { createWeather } from '../weather.ts'
import { Circuit } from '../track.ts'
import { createTerrain } from '../terrain.ts'
import { createForest } from '../forest.ts'
import { measure } from './measure.js'

window.inspectForest=async (keys,draw)=>{
  const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder)
  const models={}
  await Promise.all(keys.map(async key=>{
    const gltf=await loader.loadAsync('./assets/tripo/'+key+'.glb')
    models[key]=ground(gltf.scene,key)
  }))
  const track=new Circuit()
  const loaded=new Promise(resolve=>T.DefaultLoadingManager.onLoad=resolve)
  const start=performance.now()
  const forest=createForest(track,models)
  console.log('Criação da floresta (ms)',performance.now()-start)
  const audit=measure(keys,track,forest)
  if(!draw){
    await loaded
    forest.dispose()
    return audit
  }
  const renderer=new T.WebGLRenderer({antialias:false,preserveDrawingBuffer:true})
  document.body.appendChild(renderer.domElement)
  renderer.setSize(innerWidth,innerHeight)
  const camera=new T.PerspectiveCamera(78,innerWidth/innerHeight,.039,325)
  const scene=new T.Scene(),bike=new T.Group()
  const ctx={scene,renderer,camera}
  const weather=createWeather(ctx)
  scene.add(forest.root)
  const terrain=createTerrain(ctx,track,forest.root)
  await loaded
  window.drawForest=async(sample,angle,pitch)=>{
    const s=sample==='menu'?47:sample
    const b=track.sample(s)
    Object.assign(b,{speed:12,impact:0,lean:0,airborne:false})
    camera.clearViewOffset()
    camera.fov=78
    camera.position.set(b.x,b.y+1.66,b.z)
    camera.rotation.set(.78*b.pitch+pitch*Math.PI/180,-b.yaw-angle*Math.PI/180,0,'YXZ')
    if(sample==='menu'){
      const theta=.47+angle*Math.PI/180-b.yaw,radius=6.58*innerHeight/innerWidth
      camera.fov=33
      camera.setViewOffset(innerWidth,innerHeight,-innerWidth*.176,innerHeight*.018,innerWidth,innerHeight)
      camera.position.set(b.x+Math.cos(theta)*radius,b.y+1.03,b.z-Math.sin(theta)*radius)
      camera.lookAt(b.x,b.y+.65,b.z)
    }
    camera.updateProjectionMatrix()
    camera.updateMatrixWorld()
    forest.update(s,'high',true)
    for(let i=10;i>=0;i--){
      const p=track.sample(s-b.speed*i/60)
      weather.update(6-i/60,1/60,{...b,x:p.x,z:p.z,y:p.y},'high')
    }
    terrain.update(6,b,'high',bike)
    weather.render()
    await new Promise(resolve=>requestAnimationFrame(resolve))
    return renderer.getContext().getError()
  }
  return audit
}
