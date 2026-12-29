import { Box3, Group, Mesh, Vector3 } from 'three'
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js'
import { MeshoptDecoder } from 'three/examples/jsm/libs/meshopt_decoder.module.js'
import type { AssetKey, Benchmark, Models } from './contracts'
import { prepareStudioBike } from './tripo-bike'

const sizes:Record<AssetKey,readonly ['x'|'y'|'z',number,number]>={
  bike:['z',2.17,0],glove:['z',.214,0],pine:['y',16,0],
  log:['x',3.4,0],rock:['x',1.25,0],fern:['y',.75,0],gate:['x',12.8,-Math.PI/2],
}

const loader=new GLTFLoader()
loader.setMeshoptDecoder(MeshoptDecoder)

export function meshes(root:Group, fn:(mesh:Mesh)=>void) {
  root.traverse(o=>{if((o as Mesh).isMesh)fn(o as Mesh)})
}

export function ground(src:Group,key:AssetKey) {
  if(key==='bike')return prepareStudioBike(src)
  const [axis,length,yaw]=sizes[key]
  const oriented=new Group()
  oriented.name=key+'_oriented'
  oriented.add(src)
  oriented.rotation.y=yaw
  oriented.updateMatrixWorld(true)
  const box=new Box3().setFromObject(oriented,true)
  const extent=box.getSize(new Vector3())
  if(!Number.isFinite(extent[axis])||extent[axis]<=0)throw new Error('Modelo vazio '+key)
  const k=length/extent[axis]
  const offset=box.getCenter(new Vector3())
  oriented.scale.setScalar(k)
  oriented.position.set(-offset.x*k,-box.min.y*k,-offset.z*k)
  const root=new Group()
  root.name='tripo_'+key
  root.add(oriented)
  root.updateMatrixWorld(true)
  return root
}

export type Library={data:Benchmark;models:Models;native:Group|null}

async function model(url:string,key?:AssetKey) {
  const gltf=await loader.loadAsync(url)
  const root=key ? ground(gltf.scene,key):gltf.scene
  meshes(root,mesh=>{mesh.castShadow=true;mesh.receiveShadow=true})
  return root
}

// The standalone control adds ~4 MB. Keep it off the race's initial request
// path, except when the Studio motorcycle itself is missing.
export async function loadControl(library:Library) {
  const {native}=library.data
  if(library.native||!native.available||!native.url)return
  try {library.native=await model(native.url)}
  catch(error){console.warn('Falha ao carregar a moto nativa',error)}
}

export async function loadLibrary(comparisonOnly=false):Promise<Library> {
  const response=await fetch('./metrics/comparison-benchmark.json',{cache:'no-store'})
  if(!response.ok)throw Error('Não foi possível ler as medições.')
  const data:Benchmark=await response.json()
  const models:Models={}
  const pending=data.tripoAssets.filter(k=>!comparisonOnly||k==='bike').map(async k=>{
    const url=k==='bike'?data.tripo.url:'./assets/tripo/'+k+'.glb'
    if(!url)return
    try{models[k]=await model(url,k)}
    catch(error){console.warn('Falha ao carregar '+k,error)}
  })
  const library:Library={native:null,models,data}
  if(comparisonOnly)pending.push(loadControl(library))
  await Promise.all(pending)
  if(!models.bike&&!comparisonOnly)await loadControl(library)
  library.data={...data,tripoAssets:data.tripoAssets.filter(key=>models[key])}
  return library
}
