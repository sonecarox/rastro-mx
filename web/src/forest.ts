import {
  BufferGeometry, Color, CylinderGeometry, DoubleSide, Group, InstancedMesh, Material, Matrix4,
  Mesh, MeshLambertMaterial, MeshStandardMaterial, Quaternion, RepeatWrapping, SRGBColorSpace,
  TextureLoader, Vector3
} from 'three'
import type { AssetKey, Forest, Models, Quality, Track } from './contracts'
import { wrap } from './track'
import { boulder, crown, distantPine, fallenLog, fern, litter, trunk, tuft, V } from './forest/geometry'
import { scatter } from './forest/scatter'
import type { Plant } from './forest/scatter'
import { raceSection } from './forest/trail'
import { createContacts, planted } from './forest/contacts'

// Each section has a small static collection of GPU batches. Meshes are
// shared along the whole course, while per-instance bounds stay local. This
// keeps Three's main-camera and shadow frustum tests useful on a closed loop.
const SPAN=40
type Radii=readonly [number,number,number]
const TREES:Radii=[34,54,81]
const WOODS:Radii=[0,28,49]
const FAR:Radii=[104,129,151]
const ALWAYS:Radii=[0,0,0]
const DETAIL:Radii=[28,44,62]
type Mode='race'|'full'|'basic'
type Layer={
  mesh:Mesh;from:Radii;to:Radii;mode:Mode;shadow:boolean
  full:BufferGeometry;lite?:BufferGeometry;transition:Radii
}
type Section={center:number;root:Group;layers:Layer[]}
type ModelInfo={triangles:number;parts:Mesh[];foot:Vector3[]}

function catalog(models:Models) {
  const info:Partial<Record<AssetKey,ModelInfo>>={}
  for(const key of ['pine','log','fern','rock','gate'] as const){
    const root=models[key]
    if(!root)continue
    root.updateMatrixWorld(true)
    let triangles=0
    const parts:Mesh[]=[]
    root.traverseVisible(node=>{
      if(!(node instanceof Mesh))return
      triangles+=(node.geometry.index?.count??node.geometry.getAttribute('position').count)/3
      parts.push(node)
    })
    const foot:Vector3[]=[]
    if(key!=='gate')for(const mesh of parts){
      const positions=mesh.geometry.getAttribute('position')
      const point=V(0,0,0)
      for(let i=0;i<positions.count;i++){
        point.fromBufferAttribute(positions,i).applyMatrix4(mesh.matrixWorld)
        const base=key==='pine'?.42:key==='rock'?.016:key==='log'?.26+.09*point.x:.051
        if(point.y<base&&(key!=='log'||Math.abs(point.x)>1.22))foot.push(point.clone())
      }
    }
    if(parts.length && triangles>0)info[key]={parts,triangles,foot}
  }
  return info
}

export function createForest(track:Track,models:Models):Forest {
  const root=new Group()
  root.name='Pinhal · Serra da Neblina'
  const loader=new TextureLoader()
  const image=(name:string,anisotropy:number)=>{
    const map=loader.load('./'+name)
    map.colorSpace=SRGBColorSpace
    map.anisotropy=anisotropy
    map.wrapS=map.wrapT=RepeatWrapping
    return map
  }
  const flora=image('forest/flora.webp',4)
  const route=image('forest/course.webp',8)
  const bark=image('textures/pine_bark_Diffuse.jpg',4)
  const stone=image('textures/mossy_rock_Diffuse.jpg',4)
  const foliage=new MeshLambertMaterial({
    map:flora,side:DoubleSide,alphaTest:.27,vertexColors:true
  })
  // Cards represent a volume, with a fixed crown normal on both sides.
  // Flipping the normal on a backface produces strobing in crossed fronds.
  foliage.onBeforeCompile=shader=>{
    shader.fragmentShader=shader.fragmentShader.replace('#include <normal_fragment_begin>',
      '#include <normal_fragment_begin>\nnormal *= faceDirection;')
      .replace('#include <alphatest_fragment>',`
        vec3 panel=cross(dFdx(vViewPosition), dFdy(vViewPosition));
        float viewCos=abs(dot(normalize(panel), normalize(vViewPosition)));
        diffuseColor.a*=smoothstep(.023,.134,viewCos);
        #include <alphatest_fragment>
      `)
  }
  foliage.customProgramCacheKey=()=>'mx-pine-light-v2'

  const wood=new MeshStandardMaterial({
    map:bark,bumpMap:bark,bumpScale:.066,vertexColors:true,color:0xc7b9ac,roughness:.62,side:DoubleSide
  })
  const rocks=new MeshStandardMaterial({map:stone,bumpMap:stone,bumpScale:.045,vertexColors:true,roughness:.54})
  const litterMat=new MeshStandardMaterial({vertexColors:true,roughness:.46})
  const course=new MeshStandardMaterial({map:route,vertexColors:true,roughness:.57,side:DoubleSide})
  course.onBeforeCompile=shader=>{
    // Both sides of the feather flags are printed. The menu looks back at
    // the starting grid, where a single-sided print would appear mirrored.
    shader.fragmentShader=shader.fragmentShader.replace('#include <map_fragment>',`
      vec2 printUv=vMapUv;
      if(!gl_FrontFacing && printUv.x>192./2048. && printUv.x<384./2048.
          && printUv.y>1.-1320./2048. && printUv.y<1.-392./2048.)
        printUv.x=576./2048.-printUv.x;
      diffuseColor*=texture2D(map,printUv);
    `)
  }
  course.customProgramCacheKey=()=>'rastro-mx-flag-v1'
  const proxyBark=new MeshLambertMaterial({color:0x644e3f})
  const proxyNeedles=new MeshLambertMaterial({color:0x415740})
  const prototype={
    stem:trunk(),pine:crown(0),fir:crown(1),far:distantPine(),grass:tuft(),bush:tuft(true),
    fern:fern(),rock:boulder(),log:fallenLog(),leaf:litter(),
    proxyStem:new CylinderGeometry(.126,.32,16,5).translate(0,7.52,0),
    proxyNeedles:new CylinderGeometry(.61,3.42,12.1,6).translate(0,11.2,0)
  }
  const shapes=new Set<BufferGeometry>(Object.values(prototype))
  const lowerDetail=new Map([
    [prototype.stem,trunk(true)],
    [prototype.pine,crown(0,true)],
    [prototype.fir,crown(1,true)]
  ])
  for(const shape of lowerDetail.values())shapes.add(shape)
  const library=catalog(models)
  const contact=createContacts(track)
  root.userData.occlusion=contact.texture
  const sections:Section[]=[]
  const matrix=new Matrix4()
  for(let start=0;start<track.length;start+=SPAN){
    const end=start+SPAN
    const section:Section={center:start+SPAN*.5,root:new Group(),layers:[]}
    section.root.name='Bosque '+start
    sections.push(section)
    root.add(section.root)

    function add(mesh:Mesh,name:string,mode:Mode,to:Radii,shadow:boolean,from:Radii=ALWAYS) {
      mesh.name=name
      mesh.receiveShadow=true
      mesh.frustumCulled=true
      mesh.matrixAutoUpdate=false
      section.layers.push({
        mesh,mode,from,to,shadow,full:mesh.geometry,
        lite:lowerDetail.get(mesh.geometry),transition:to===WOODS?[0,0,8]:[4,13,26]
      })
      section.root.add(mesh)
    }
    function batch(name:string,list:Plant[],geometry:BufferGeometry,material:Material|Material[],
                   to:Radii,shadow:boolean,from:Radii=ALWAYS,mode:Mode='full',offset?:Matrix4){
      if(!list.length)return
      const mesh=new InstancedMesh(geometry,material,list.length)
      for(let i=0;i<list.length;i++){
        const p=list[i]
        mesh.setMatrixAt(i,offset?matrix.multiplyMatrices(p.matrix,offset):p.matrix)
        if(!offset)mesh.setColorAt(i,p.color)
      }
      mesh.computeBoundingSphere()
      add(mesh,name,mode,to,shadow,from)
    }
    // Keep GLB node transforms intact. These are the calibrated source meshes
    // also used by the asset loader, not a second export or a post-process.
    function imported(key:AssetKey,list:Plant[],to:Radii,budget:number):Plant[] {
      const asset=library[key]
      if(!asset||!list.length)return list
      const candidates=list.filter(({matrix})=>{
        if(key==='rock')return matrix.getMaxScaleOnAxis()>.92
        if(key!=='pine'&&key!=='fern')return true
        const anchor=track.nearest(matrix.elements[12],matrix.elements[14])
        const verge=Math.abs(anchor.d)-track.sample(anchor.s).halfWidth
        // The start camera looks sideways across the grid and staging area.
        // Keep low branches out of the space around the banners and plaques.
        if(key==='pine')return verge>8&&verge<12&&anchor.s>22&&anchor.s<track.length-24
        return verge>1.05&&verge<3.57
      })
      if(!candidates.length)return list
      const count=Math.min(candidates.length,Math.max(1,Math.floor(budget/asset.triangles)))
      const rest:Plant[]=[], selected:Plant[]=[]
      const offset=(start/SPAN*13+key.length*3)%candidates.length
      for(let i=0;i<count;i++)selected.push(candidates[(offset+Math.floor(i*candidates.length/count))%candidates.length])
      for(const plant of list)if(!selected.includes(plant))rest.push(plant)
      // The exported pine has an unusually broad, low crown. Reserve the
      // wooded slope for this species, behind two rows of high pine boughs.
      // Bury the exported plinths on the downhill side, using the footprint
      // of each original mesh. Nothing is baked back into the source GLB.
      const point=V(0,0,0),normal=V(0,0,0),orientation=new Quaternion()
      const placed=selected.map(plant=>{
        const matrix=plant.matrix.clone()
        if(key==='pine')matrix.scale(V(.368,.785,.368))
        if(key==='fern')matrix.scale(V(1,1.11,1))
        let sink=0
        const anchor=track.nearest(matrix.elements[12],matrix.elements[14])
        if(key==='log'){
          // The cut end sits 0.30 m higher over 3.4 m in the original GLB.
          // Rotate the whole trunk onto its resting line before applying the
          // pitch of the hillside. Let either end face the rider.
          if(Math.floor(anchor.s/7)%3!==0)matrix.multiply(new Matrix4().makeRotationY(Math.PI))
          matrix.scale(V(1,.85,.85))
          matrix.multiply(new Matrix4().makeRotationZ(-.091).setPosition(0,-.154,0))
        }
        if(key==='rock'){
          // The granite has a broad planar underside. Seat it against the
          // local bank while preserving the scattered azimuth and scale.
          planted(track,anchor.s,anchor.d,normal)
          const up=V(0,1,0).transformDirection(matrix)
          orientation.setFromUnitVectors(up,normal)
          const center=point.setFromMatrixPosition(matrix)
          matrix.premultiply(new Matrix4().makeRotationFromQuaternion(orientation)).setPosition(center)
        }
        let first=Infinity,last=Infinity
        for(const v of asset.foot){
          point.copy(v).applyMatrix4(matrix)
          const {s,d}=track.nearest(point.x,point.z,anchor.s)
          const clearance=point.y-planted(track,s,d).y+.045
          if(key!=='log')sink=Math.max(sink,clearance)
          else if(v.x<0)first=Math.min(first,clearance)
          else last=Math.min(last,clearance)
        }
        if(Number.isFinite(first+last))sink=Math.max(0,first,last)
        matrix.elements[13]-=sink
        return {matrix,color:plant.color}
      })
      for(const part of asset.parts) {
        batch('Tripo · '+key,placed,part.geometry,part.material,to,true,ALWAYS,'full',part.matrixWorld)
      }
      return rest
    }

    for(const variant of ['trail','basic',library.gate?'marker':'gate'] as const){
      const geometry=raceSection(track,start,end,variant)
      if(geometry){
        geometry.computeBoundingSphere()
        shapes.add(geometry)
        add(new Mesh(geometry,course),variant==='trail'?'Sinalização':'Arco · '+variant,
          variant==='trail'?'race':variant==='basic'?'basic':'full',FAR,true)
      }
    }
    if(library.gate) {
      const gates:Plant[]=[]
      for(const s of track.checkpoints) {
        if(s<start||s>=end)continue
        const p=track.sample(s)
        // At 12.8 m source width the measured clear opening runs from
        // -4.099 m to +4.124 m. Size the aperture, not the outer envelope.
        const width=(p.halfWidth+.58)/4.09
        const support=5.25*width
        const ground=Math.min(planted(track,s,support).y,planted(track,s,-support).y)-.38
        const height=(p.y-ground+(s===0?5.16:4.76))/8.185
        const mat=new Matrix4().makeRotationY(-p.yaw)
        mat.scale(V(width,height,.68))
        mat.setPosition(p.x,ground,p.z)
        gates.push({matrix:mat,color:new Color(1,1,1)})
      }
      imported('gate',gates,FAR,Number.POSITIVE_INFINITY)
    }

    const grove=scatter(track,start,end,contact.stamp)
    const front=grove.canopy
    const hills=imported('pine',grove.overstory,TREES,9900)
    const studioPines=grove.overstory.filter(tree=>!hills.includes(tree))
    batch('Pinheiros · troncos',[...front,...grove.young],prototype.stem,wood,TREES,true)
    batch('Pinheiros · copas',front,prototype.pine,foliage,TREES,true)
    batch('Abetos · copas',grove.young,prototype.fir,foliage,TREES,true)
    batch('Encosta · troncos',hills,prototype.stem,wood,WOODS,true)
    batch('Encosta · copas',hills,prototype.fir,foliage,WOODS,true)
    batch('Pinheiros · silhuetas',[...front,...grove.young,...studioPines],prototype.far,foliage,FAR,false,TREES)
    batch('Encosta · silhuetas',hills,prototype.far,foliage,FAR,false,WOODS)
    batch('Serra · vegetação distante',grove.distance,prototype.far,foliage,FAR,false)

    const ferns=imported('fern',grove.ferns,DETAIL,17700)
    const stones=imported('rock',grove.rocks,DETAIL,15000)
    const logs=imported('log',grove.logs,DETAIL,9900)
    batch('Musgo · matacões',stones,prototype.rock,rocks,DETAIL,true)
    batch('Madeira caída',logs,prototype.log,wood,DETAIL,true)
    batch('Samambaias',ferns,prototype.fern,foliage,DETAIL,false)
    batch('Arbustos',grove.bushes,prototype.bush,foliage,[55,75,88],true)
    batch('Ciperáceas',grove.grass,prototype.grass,foliage,DETAIL,false)
    batch('Gramíneas',grove.tufts,prototype.grass,foliage,[0,24,44],false)
    batch('Folhas caídas',grove.leaves,prototype.leaf,litterMat,[0,14,28],false)

    const simple=[...grove.canopy,...grove.young,...grove.overstory,...grove.distance]
    batch('Base · troncos',simple,prototype.proxyStem,proxyBark,FAR,true,ALWAYS,'basic')
    batch('Base · copas',simple,prototype.proxyNeedles,proxyNeedles,FAR,true,ALWAYS,'basic')
  }
  let last=-100,prevQuality:Quality|undefined,prevMode=false
  function update(s:number,quality:Quality,detailed:boolean){
    if(quality===prevQuality&&detailed===prevMode&&Math.abs(s-last)<1.25)return
    last=s
    prevQuality=quality
    prevMode=detailed
    const lod=quality==='high'?2:quality==='medium'?1:0
    const mode=detailed?'full':'basic'
    for(const {center,root,layers} of sections){
      const gap=Math.max(0,Math.abs(wrap(center-s+track.length*.5,track.length)-track.length*.5)-SPAN*.5)
      root.visible=gap<FAR[lod]
      if(!root.visible)continue
      for(const layer of layers){
        layer.mesh.visible=(layer.mode==='race'||layer.mode===mode)&&gap>=layer.from[lod]&&gap<layer.to[lod]
        if(!layer.mesh.visible)continue
        if(layer.lite)layer.mesh.geometry=gap<layer.transition[lod]?layer.full:layer.lite
        layer.mesh.castShadow=layer.shadow&&gap<50&&(lod!==0||layer.mesh.material!==foliage)
      }
    }
  }
  update(0,'high',true)
  return {
    root,update,
    dispose() {
      root.removeFromParent()
      root.traverse(node=>{if(node instanceof InstancedMesh)node.dispose()})
      for(const shape of shapes)shape.dispose()
      for(const material of [foliage,wood,rocks,litterMat,course,proxyBark,proxyNeedles])material.dispose()
      for(const map of [flora,route,bark,stone,contact.texture])map.dispose()
      root.clear()
    }
  }
}
