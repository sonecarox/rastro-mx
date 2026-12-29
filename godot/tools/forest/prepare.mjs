// Offline pass. It exports transforms and needle meshes only. The five
// textured models are packed and loaded directly by Godot.
import assert from 'node:assert/strict'
import {writeFileSync, readFileSync, mkdirSync} from 'node:fs'
import * as T from '../../../web/node_modules/three/build/three.module.js'
import {GLTFLoader} from '../../../web/node_modules/three/examples/jsm/loaders/GLTFLoader.js'
import {MeshoptDecoder} from '../../../web/node_modules/three/examples/jsm/libs/meshopt_decoder.module.js'
import {ground} from '../../../web/src/assets.ts'
import {createForest} from '../../../web/src/forest.ts'
import {Circuit,jumps} from '../../../web/src/track.ts'
import * as G from '../../../web/src/forest/geometry.ts'

globalThis.self=globalThis
globalThis.createImageBitmap=async()=>({width:1,height:1,close(){}})
T.TextureLoader.prototype.load=function(){return new T.Texture()}
const assets={}
const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder)
for (const key of ['gate','log','rock','pine','fern']) {
  const data=readFileSync(new URL('../../../web/public/assets/tripo/'+key+'.glb',import.meta.url))
  const tree=await loader.parseAsync(data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength),'')
  assets[key]=ground(tree.scene,key)
}
const track=new Circuit()
const forest=createForest(track,assets)
const dir=new URL('../../.work/floresta/',import.meta.url)
mkdirSync(dir,{recursive:true})
const field=forest.root.userData.occlusion.image.data
writeFileSync(new URL('contact.raw',dir),field)

const mesh={
  stem:G.trunk(), crown:G.crown(0), fir:G.crown(1), skyline:G.distantPine(),
  stem_lod:G.trunk(true),crown_lod:G.crown(0,true),fir_lod:G.crown(1,true),
  grass:G.tuft(), bush:G.tuft(true), fern:G.fern(),rock:G.boulder(), log:G.fallenLog(),leaf:G.litter()
}
const kinds={
  'Pinheiros · copas':'crown','Abetos · copas':'fir','Encosta · copas':'hills',
  'Serra · vegetação distante':'distant','Musgo · matacões':'rock','Madeira caída':'log',
  'Samambaias':'fern','Arbustos':'bush','Ciperáceas':'grass','Gramíneas':'sedge','Folhas caídas':'leaf',
  'Tripo · pine':'tripo_pine','Tripo · fern':'tripo_fern','Tripo · rock':'tripo_rock','Tripo · log':'tripo_log'
}
const parts=[]
const dump=buf=>parts.push(Buffer.from(buf.buffer,buf.byteOffset,buf.byteLength))
function string(s) {
  const bytes=Buffer.from(s,'utf8')
  u32(bytes.length)
  parts.push(bytes)
}
const u32=n=>dump(new Uint32Array([n]))
u32(Object.keys(mesh).length)
for (let [key,g] of Object.entries(mesh)){
  string(key)
  const {position,normal,color,uv}=g.attributes
  u32(position.count)
  dump(position.array)
  dump(normal.array)
  const rgba=new Float32Array(4*position.count)
  const tex=new Float32Array(2*position.count)
  for(let k=0;k<position.count;k++){
    for(let i=0;i<3;i++)rgba[k*4+i]=(color?color.array[k*3+i]:1)*.5
    rgba[k*4+3]=1
    tex[k*2]=uv.array[k*2]
    tex[k*2+1]=1-uv.array[k*2+1]
  }
  dump(rgba)
  dump(tex)
  const ids=g.index?new Uint32Array(g.index.array):Uint32Array.from({length:position.count},(_,i)=>i)
  for(let k=0;k<ids.length;k+=3){
    const tmp=ids[k+1];ids[k+1]=ids[k+2];ids[k+2]=tmp
  }
  u32(ids.length)
  dump(ids)
}
const counts={}, tally={}
const matrix=new T.Matrix4(),color=new T.Color(),point=new T.Vector3()
u32(forest.root.children.length)
for(const [i,sector] of forest.root.children.entries()){
  forest.update(i*40+20,'high',true)
  const layers=sector.children.filter(p=>kinds[p.name])
  u32(layers.length)
  for (const item of layers){
    const kind=kinds[item.name],isGLB=kind.startsWith('tripo_')
    const out=[]
    counts[kind]=(counts[kind]||0)+item.count
    for (let j=0;j<item.count;j++){
      item.getMatrixAt(j,matrix)
      if(isGLB)color.setRGB(1,1,1)
      else item.getColorAt(j,color)
      if(kind==='crown'||kind==='fir'){
        const near=track.nearest(matrix.elements[12],matrix.elements[14])
        let touched=0
        // Probe beyond both ends of a jump. On a tight curve, the nearest
        // part of a long branch can be several metres ahead of the trunk.
        const delta=(s,lip)=>(s-lip+1.5*track.length)%track.length-track.length*.5
        if(jumps.some(([lip])=>delta(near.s,lip)>-22&&delta(near.s,lip)<48)){
          const v=item.geometry.attributes.position, top=track.sample(near.s).y+10.75
          const probe=()=>{
            let b=0
            for(let n=0;n<v.count;n++){
              point.fromBufferAttribute(v,n).applyMatrix4(matrix)
              if(point.y>top)continue
              const p=track.nearest(point.x,point.z,near.s)
              if(Math.abs(p.d)>7.5)continue
              const g=track.sample(p.s,p.d),dy=point.y-g.y
              if(dy>.1&&dy<6.8&&Math.abs(p.d)<g.halfWidth+.22&&
                 jumps.some(([lip])=>delta(g.s,lip)>-11&&delta(g.s,lip)<35))b++
            }
            return b
          }
          for(let a=0;a<16;a++){
            if(!probe())break
            if(a<6)matrix.scale(new T.Vector3(.93,1,.93))
            const {yaw}=track.sample(near.s)
            const angle=Math.sign(near.d)*.034
            const origin=new T.Vector3().setFromMatrixPosition(matrix)
            const axis=new T.Vector3(Math.sin(yaw),0,-Math.cos(yaw))
            matrix.premultiply(new T.Matrix4().makeRotationAxis(axis,angle))
            matrix.setPosition(origin)
            touched++
          }
          if(touched){
            tally[kind]=(tally[kind]||0)+1
            assert.equal(probe(),0)
          }
        }
      }
      let m=matrix.elements
      out.push(m[0],m[4],m[8],m[12],m[1],m[5],m[9],m[13],m[2],m[6],m[10],m[14])
      if(!isGLB)out.push(.5*color.r,.5*color.g,.5*color.b,1)
    }
    string(kind)
    u32(out.length)
    dump(new Float32Array(out))
    if(kind==='tripo_pine'){
      const sky=sector.children.find(m=>m.name==='Pinheiros · silhuetas')
      const arr=[]
      for(let j=sky.count-item.count;j<sky.count;j++){
        sky.getMatrixAt(j,matrix)
        sky.getColorAt(j,color)
        const m=matrix.elements
        arr.push(m[0],m[4],m[8],m[12],m[1],m[5],m[9],m[13],m[2],m[6],m[10],m[14],.5*color.r,.5*color.g,.5*color.b,1)
      }
      dump(new Float32Array(arr))
    }
  }
}
console.log(counts, 'Ramp adjustments',tally)
writeFileSync(new URL('grove.bin',dir),Buffer.concat(parts))
forest.dispose()
