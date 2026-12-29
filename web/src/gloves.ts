import {
  BufferGeometry, CanvasTexture, CatmullRomCurve3, DoubleSide, Float32BufferAttribute,
  Group, Mesh, MeshStandardMaterial, PlaneGeometry, RepeatWrapping, SphereGeometry, TubeGeometry, Vector3,
} from 'three'
import {RoundedBoxGeometry} from 'three/addons/geometries/RoundedBoxGeometry.js'
import {mergeGeometries} from 'three/addons/utils/BufferGeometryUtils.js'

type V=[number,number,number]
// A right-hand grip in local coordinates. Mirror the assembly for the clutch.
// The palm, knuckles and curled digits move with the throttle, sleeves stay back.
export function ridingGlove(studioCuff=false) {
  const cloth=document.createElement('canvas')
  cloth.width=cloth.height=128
  const c=cloth.getContext('2d')!
  c.fillStyle='#828282';c.fillRect(0,0,128,128)
  for(let j=0;j<128;j+=4)for(let i=0;i<128;i+=4){
    const dark=(i+j)%8===0
    c.fillStyle=dark?'#515151':'#444'
    c.fillRect(i,j,4,4)
    c.fillStyle=dark?'#efefef':'#cdcdcd'
    c.fillRect(i,j,dark?3:2,dark?2:3)
  }
  const weave=new CanvasTexture(cloth)
  weave.wrapS=weave.wrapT=RepeatWrapping
  weave.repeat.set(1.65,1.65)
  weave.anisotropy=4
  // Stains use physical glove coordinates across the knuckle shell, straps
  // and cuff. Small leather and jersey panels keep their own weave UVs.
  const dirt=document.createElement('canvas')
  dirt.width=dirt.height=384
  const d=dirt.getContext('2d')!
  let seed=98213
  const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296)
  for(let i=0;i<490;i++){
    const sx=rand()*384,sy=rand()*384,r=.36+Math.pow(rand(),6)*3.8
    d.fillStyle='rgba(255,255,255,'+(.34+.61*rand())+')'
    for(let j=0;j<4;j++){
      const scale=j===0?1:.16+rand()*.33
      d.beginPath()
      d.ellipse(sx+(rand()-.5)*r*3,sy+(rand()-.5)*r*6,r*scale,r*scale*(1+.75*rand()),.3,0,Math.PI*2)
      d.fill()
    }
  }
  const dust=new CanvasTexture(dirt)
  dust.wrapS=dust.wrapT=RepeatWrapping
  dust.anisotropy=4
  function mat(color:number,roughness=.65,fabric=false){
    const m=new MeshStandardMaterial({color,roughness,side:DoubleSide,bumpMap:fabric?weave:null,bumpScale:.0021})
    m.onBeforeCompile=shader=>{
      shader.uniforms.mxClay={value:dust}
      shader.vertexShader='varying vec2 vPanelUV;\n'+shader.vertexShader.replace('#include <begin_vertex>',`
        #include <begin_vertex>
        vPanelUV=vec2(position.x-.22*position.y,position.z+.57*position.y)*5.15;
      `)
      shader.fragmentShader='uniform sampler2D mxClay;\nvarying vec2 vPanelUV;\n'+shader.fragmentShader.replace('#include <map_fragment>',`
        #include <map_fragment>
        #ifdef USE_BUMPMAP
          diffuseColor.rgb*=.80+.41*texture2D(bumpMap,vBumpMapUv).r;
        #endif
        float stain=texture2D(mxClay,vPanelUV).a;
        diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.092,.051,.029),stain*.91);
      `)
    }
    m.customProgramCacheKey=()=> 'rastro-mx-glove-finish-1'
    return m
  }
  const carbon=mat(0x16191e,.77,true),hard=mat(0x252a2c,.38),grip=mat(0x0a0d0f,.57)
  const safety=mat(0xff5117,.63,true),piping=mat(0xece8d3,.56),shell=mat(0xdf3709,.36)
  const parts=new Map<MeshStandardMaterial,BufferGeometry[]>()
  function put(m:MeshStandardMaterial,g:BufferGeometry) {
    if(!parts.has(m))parts.set(m,[])
    parts.get(m)!.push(g.index?g.toNonIndexed():g)
    if(g.index)g.dispose()
  }
  function pad(m:MeshStandardMaterial,p:V,dimensions:V,rad:number,pitch=0,yaw=0,roll=0){
    const g=new RoundedBoxGeometry(...dimensions,2,rad)
    g.rotateX(pitch);g.rotateY(yaw);g.rotateZ(roll)
    g.translate(...p)
    put(m,g)
  }
  function oval(m:MeshStandardMaterial,p:V,dimensions:V,pitch=0,yaw=0){
    const g=new SphereGeometry(1,14,10)
    g.scale(...dimensions);g.rotateX(pitch);g.rotateY(yaw);g.translate(...p)
    put(m,g)
  }
  function cord(m:MeshStandardMaterial,points:V[],radius:number){
    const path=new CatmullRomCurve3(points.map(p=>new Vector3(...p)),false)
    put(m,new TubeGeometry(path,Math.max(7,points.length*2),radius,8,false))
  }
  function pack(name:string){
    const group=new Group()
    group.name=name
    for(const [m,list] of parts){
      const mesh=new Mesh(mergeGeometries(list,false),m)
      mesh.castShadow=mesh.receiveShadow=true
      group.add(mesh)
      list.forEach(g=>g.dispose())
    }
    parts.clear()
    return group
  }
  oval(carbon,[.002,.005,.034],[.055,.039,.065],.29)
  oval(grip,[.002,-.006,.029],[.055,.027,.052],.22)
  oval(safety,[.003,.017,.03],[.054,.029,.062],.23)
  pad(hard,[.005,.041,.014],[.094,.015,.041],.007,.08,.03,-.013)
  // Each finger wraps a radius just larger than the 34 mm grip.
  for(let i=0;i<4;i++){
    const x=(i-1.5)*.024
    const y=.002-.002*Math.abs(i-1.4)
    const dx=(i-1.5)*.002
    const radius=i===3?.0112:.0123
    const path:V[]=[[x+dx,y+.024,.04],[x,y+.032,.011],[x,y+.028,-.012],
       [x,y+.011,-.026],[x,-.01,-.026],[x,-.023,-.012],[x,-.023,.008]]
    cord(carbon,path,radius)
    oval(grip,[x,-.023,.008],[radius,.011,.011])
    pad(i===0||i===3?hard:shell,[x+dx,.0463+y,.012],[.021,.012,.031],.005,.085,.055*i-.09)
    pad(grip,[x+dx,.0528+y,.01],[.014,.002,.018],.001,.085)
    for(let j=0;j<3;j++)pad(i!==3?piping:safety,[x+dx,.0544+y,.005+j*.004],[.011,.0015,.00185],.0006,.085,-.13)
    pad(hard,[x,.037+y,-.013],[.018,.007,.014],.003,.65)
  }
  cord(carbon,[[-.026,.004,.05],[-.046,-.007,.033],[-.051,-.018,.009],[-.046,-.026,-.009],[-.034,-.025,-.015]],.0163)
  cord(grip,[[-.039,.018,.047],[-.055,.005,.031],[-.06,-.009,.012]],.007)
  cord(safety,[[-.046,.014,.044],[-.057,.006,.032],[-.061,-.004,.02]],.0038)
  // Recessed dorsal guard and the two contrasting arrows of the jersey.
  pad(carbon,[.005,.033,.054],[.082,.013,.042],.006,.29,-.11)
  for(let j=0;j<2;j++) {
    const z=.037+j*.012
    const y=.046-j*.0034
    cord(j?piping:safety,[[-.028,y-.003,z+.008],[.004,y+.001,z],[.035,y-.003,z+.008]],.0035)
  }
  for(const side of [-1,1])cord(grip,[[.047*side,.034,.008],[.051*side,.027,.029],[.047*side,.019,.053],[.045*side,.014,.078]],.0025)
  const palm=pack('Manopla · polegar e dedos')
  // Tapered sleeve, sewn as elliptical cross sections following the forearm.
  function sleeve(m:MeshStandardMaterial,rings:number[][],section:[number,number]=[0,Math.PI*2]){
    const pos:number[]=[],uv:number[]=[],idx:number[]=[],n=28
    rings.forEach(([z,x,y,w,h],i)=>{
      for(let j=0;j<=n;j++){
        const a=section[0]+j*(section[1]-section[0])/n
        const wrinkle=1+.018*Math.sin(a*6+z*134)+.012*Math.sin(3*a+z*81)
        pos.push(x+Math.sin(a)*w*wrinkle,y+Math.cos(a)*h*wrinkle,z)
        uv.push(j/n,(z-.08)*5)
        if(i&&j){
          const b=i*(n+1)+j
          idx.push(b,b-1,b-n-1,b-1,b-n-2,b-n-1)
        }
      }
    })
    const g=new BufferGeometry()
    g.setAttribute('position',new Float32BufferAttribute(pos,3))
    g.setAttribute('uv',new Float32BufferAttribute(uv,2));g.setIndex(idx);g.computeVertexNormals()
    put(m,g)
  }
  const rows=[
    [.059,.004,-.006,.038,.031],[.073,.007,-.01,.044,.036],[.085,.009,-.013,.045,.036],
    [.11,.013,-.023,.048,.038],[.119,.016,-.027,.047,.04],[.133,.019,-.034,.054,.044],
    [.142,.024,-.038,.059,.046],[.155,.028,-.044,.057,.045],[.18,.038,-.056,.064,.05],
    [.21,.05,-.067,.068,.057],[.23,.057,-.074,.068,.055],[.26,.066,-.083,.075,.061],
    [.31,.078,-.096,.077,.063],[.39,.093,-.114,.08,.072],[.55,.108,-.161,.082,.074]
  ]
  const grow=(rs:number[][],d:number)=>rs.map(([z,x,y,w,h])=>[z,x,y,w+d,h+d])
  if(studioCuff){
    const jersey=[
      [.088,.005,.004,.032,.030],[.114,.005,.005,.036,.034],
      [.129,.006,.004,.037,.035],[.138,.007,.002,.04,.037],[.146,.008,-.002,.044,.038],
      [.156,.010,-.008,.049,.043],[.165,.011,-.013,.051,.047],[.182,.014,-.025,.054,.049],
      [.216,.022,-.051,.061,.056],[.275,.039,-.096,.072,.071],[.365,.055,-.168,.078,.084],[.50,.066,-.281,.091,.093]
    ]
    sleeve(carbon,jersey)
    sleeve(grip,grow(jersey.slice(3,6),.002))
    sleeve(safety,grow(jersey.slice(6),.002),[-.88,1.76])
    sleeve(carbon,grow(jersey.slice(7),.003),[-.51,.95])
    sleeve(piping,grow(jersey.slice(7),.0035),[-.68,-.58])
    return {palm,arm:pack('Manga · piloto 27')}
  }
  sleeve(carbon,rows)
  sleeve(grip,grow(rows.slice(1,5),.003))
  sleeve(safety,grow(rows.slice(5),.001),[-1.05,1.89])
  sleeve(piping,grow(rows.slice(6),.0025),[-1.12,-.97])
  sleeve(carbon,grow(rows.slice(8),.003),[-.64,1.02])
  sleeve(piping,grow(rows.slice(8,10),.0045),[-.64,1.02])
  sleeve(shell,grow(rows.slice(9,11),.0045),[-.64,1.02])
  // A flexible strap wraps the wrist. All layers follow the same cross
  // sections so the edges cannot float over the curved gauntlet.
  const strap=rows.slice(2,4)
  sleeve(hard,grow(strap,.006),[-1.12,1.31])
  sleeve(shell,grow(strap,.0072),[-.58,.62])
  for(let i=-1;i<=1;i++)sleeve(piping,grow(strap,.0082),[i*.22-.05,i*.22+.05])
  const stitches=mat(0x7a6c57,.74,true)
  for(const [z,x,y,w,h] of [rows[1],rows[4],rows[5]]){
    for(let i=-8;i<=8;i++){
      const a=i*.134
      const wr=1+.018*Math.sin(a*6+z*134)+.012*Math.sin(3*a+z*81)
      const stitch=new PlaneGeometry(.0041,.00115)
      stitch.rotateX(-Math.PI/2);stitch.rotateY(.14);stitch.rotateZ(-a)
      stitch.translate(x+Math.sin(a)*(w+.0036)*wr,y+Math.cos(a)*(h+.0036)*wr,z)
      put(stitches,stitch)
    }
  }
  for(const angle of [-.80,1.37]){
    const points=rows.slice(5).map(([z,x,y,w,h])=>[x+Math.sin(angle)*(w+.0025),y+Math.cos(angle)*(h+.0025),z] as V)
    cord(grip,points,.00165)
  }
  const arm=pack('Punho · manga')
  return {arm,palm}
}
