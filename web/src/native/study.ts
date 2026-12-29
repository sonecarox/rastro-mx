import {
  ACESFilmicToneMapping, AmbientLight, Box3, BufferGeometry, Color, DirectionalLight, Group, Mesh, PCFShadowMap,
  PerspectiveCamera, PlaneGeometry, PMREMGenerator, Scene, ShadowMaterial, Vector3, WebGLRenderer,
} from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js'
import { poseRearShock, rearShockLength } from './suspension'

export async function showStudy(data:ArrayBuffer,matchStudio=false) {
  const gltf=await new GLTFLoader().parseAsync(data,'')
  const model=gltf.scene
  const shock=model.getObjectByName('rearShock')!
  const arm=model.getObjectByName('swingarm')!
  const front=model.getObjectByName('frontWheel')!
  const rear=model.getObjectByName('rearWheel')!
  const pFront=front.getWorldPosition(new Vector3()),pRear=rear.getWorldPosition(new Vector3())
  const wheelbase=Math.hypot(pFront.x-pRear.x,pFront.z-pRear.z)
  if(Math.abs(wheelbase-1.48)>1e-6)throw new Error('Wheelbase')
  let maxSeparation=0
  for(const angle of [-.3,-.18,0,.06,.145]){
    arm.rotation.x=angle
    poseRearShock(shock,angle)
    model.updateMatrixWorld(true)
    const eye=new Vector3(0,-rearShockLength,0).applyMatrix4(shock.matrixWorld)
    const mount=new Vector3(0,-.098,.16).applyMatrix4(arm.matrixWorld)
    maxSeparation=Math.max(eye.distanceTo(mount),maxSeparation)
  }
  if(maxSeparation>1e-6)throw new Error('Shock pivot mismatch')
  arm.rotation.x=0;poseRearShock(shock,0)
  let vertices=0,triangles=0
  const a=new Vector3(),b=new Vector3(),c=new Vector3()
  model.traverse(mesh=>{
    if(!(mesh instanceof Mesh))return
    const geometry:BufferGeometry=mesh.geometry,index=geometry.getIndex()!
    const pos=geometry.getAttribute('position'),normal=geometry.getAttribute('normal')
    for(const attr of Object.values(geometry.attributes)){
      if(!attr.array.every(Number.isFinite))throw new Error('Non-finite attribute in '+mesh.name)
    }
    for(let i=0;i<normal.count;i++){
      if(Math.abs(a.fromBufferAttribute(normal,i).length()-1)>.0001)throw new Error('Non-unit normal in '+mesh.name)
    }
    for(let i=0;i<index.count;i+=3){
      const ia=index.getX(i),ib=index.getX(i+1),ic=index.getX(i+2)
      if(Math.max(ia,ib,ic)>=pos.count)throw new Error('Index out of bounds in '+mesh.name)
      a.fromBufferAttribute(pos,ia)
      b.fromBufferAttribute(pos,ib).sub(a)
      c.fromBufferAttribute(pos,ic).sub(a)
      if(b.cross(c).lengthSq()<=1e-24)throw new Error('Zero-area triangle in '+mesh.name)
    }
    triangles+=index.count/3
    vertices+=pos.count
  })
  const root=new Group();root.add(model)
  const scene=new Scene()
  scene.background=new Color(0xe4ded4)
  scene.add(root)
  const renderer=new WebGLRenderer({antialias:true,preserveDrawingBuffer:true})
  renderer.setSize(1536,1024)
  renderer.toneMapping=ACESFilmicToneMapping
  renderer.toneMappingExposure=1
  renderer.shadowMap.enabled=true;renderer.shadowMap.type=PCFShadowMap
  const pmrem=new PMREMGenerator(renderer)
  scene.environment=pmrem.fromScene(new RoomEnvironment(),.04).texture
  scene.environmentIntensity=.89
  const ambient=new AmbientLight(0xfff9f2,.36)
  const key=new DirectionalLight(0xfff5ec,2.1)
  key.position.set(3.5,4,-1.8)
  key.castShadow=true
  key.shadow.mapSize.set(2048,2048)
  Object.assign(key.shadow.camera,{left:-1.55,right:1.55,top:1.55,bottom:-1.55,near:.2,far:10})
  key.shadow.normalBias=.002;key.shadow.bias=-.0002;key.shadow.radius=3
  const hair=new DirectionalLight(0xddedff,1.48)
  hair.position.set(-3,2.5,1.4)
  const ground=new Mesh(new PlaneGeometry(50,50),new ShadowMaterial({opacity:.175}))
  ground.rotation.x=-Math.PI/2;ground.receiveShadow=true;ground.position.y=-.002
  scene.add(ambient,key,hair,ground)
  if(matchStudio){
    scene.remove(ambient,key,hair,ground)
    const {studioLights}=await import('../weather/studio')
    studioLights(renderer,scene)
  }
  model.traverse(o=>{o.castShadow=o.receiveShadow=true})
  const camera=new PerspectiveCamera(14.7,1.5,.012,100)
  document.body.style.cssText='margin:0;overflow:hidden'
  document.body.append(renderer.domElement)
  const test=(pos:number[],target:number[],fov:number)=>{
    camera.fov=fov
    camera.position.fromArray(pos)
    camera.lookAt(new Vector3().fromArray(target))
    camera.updateProjectionMatrix()
    renderer.render(scene,camera)
    return {calls:renderer.info.render.calls,triangles:renderer.info.render.triangles}
  }
  const bounds=new Box3().setFromObject(root,true)
  Object.assign(window,{study:test})
  return {bounds:bounds.getSize(new Vector3()).toArray(),minY:bounds.min.y,
    verification:{wheelbaseM:wheelbase,shockMaxSeparationM:maxSeparation,vertices,triangles},
    preview:test([5.20,1.14,-2.01],[0,.644,0],15.6)}
}
