import {
  ACESFilmicToneMapping, Color, DataTexture, DataUtils, DirectionalLight,
  EquirectangularReflectionMapping, Group, HalfFloatType, HemisphereLight,
  LinearFilter, LinearSRGBColorSpace, Mesh, PCFShadowMap, PlaneGeometry,
  RGBAFormat, Scene, ShaderMaterial, ShadowMaterial, WebGLRenderer,
} from 'three'

// An in-memory HDR panorama, not a screen background. Both viewports share
// these exact radiances. Three's environment cache convolves it once per GPU
// context, so a loading race can't leave one motorcycle without its softboxes.
let panorama: DataTexture | null = null
let clients = 0
function softboxPanorama() {
  const width=512, height=256
  const data=new Uint16Array(width*height*4)
  const panel=(x:number, extent:number)=>Math.min(1,Math.max(0,(extent-Math.abs(x))/.03))
  for(let j=0;j<height;j++) {
    const a=((j+.5)/height-.5)*Math.PI, y=Math.sin(a), r=Math.cos(a)
    for(let i=0;i<width;i++) {
      const b=((i+.5)/width-.5)*2*Math.PI
      const x=Math.cos(b)*r, z=Math.sin(b)*r
      // The softboxes occupy only a small part of the sphere. The darker
      // backdrop between them gives the brushed alloy a crisp outline.
      const general=y<0 ? .11-.22*y : .055+.15*y
      const roof=panel(x,.57)*panel(z,.31)*Number(y>0)*4.1
      const left=panel(y-.48,.35)*panel(z-.29,.35)*Number(x<0)*4.8
      const right=panel(y-.33,.43)*panel(z+.42,.17)*Number(x>0)*6.0
      const rim=panel(x,.61)*panel(y-.46,.135)*Number(z>0)*5.5
      const front=panel(x-.14,.36)*panel(y-.14,.27)*Number(z<0)*1.65
      const base=general+roof+front
      const p=(j*width+i)*4
      data[p]=DataUtils.toHalfFloat(base+left+right*.92+rim*.97)
      data[p+1]=DataUtils.toHalfFloat(base+left*.977+right*.96+rim)
      data[p+2]=DataUtils.toHalfFloat(base+left*.948+right+rim*1.04)
      data[p+3]=DataUtils.toHalfFloat(1)
    }
  }
  const map=new DataTexture(data,width,height,RGBAFormat,HalfFloatType)
  map.name='Rastro MX · Studio softboxes HDR'
  map.colorSpace=LinearSRGBColorSpace
  map.minFilter=map.magFilter=LinearFilter
  map.mapping=EquirectangularReflectionMapping
  map.needsUpdate=true
  return map
}

export function studioLights(renderer:WebGLRenderer, scene:Scene):()=>void {
  const saved={background:scene.background,environment:scene.environment,environmentIntensity:scene.environmentIntensity}
  renderer.toneMapping=ACESFilmicToneMapping
  renderer.toneMappingExposure=1
  renderer.shadowMap.type=PCFShadowMap
  renderer.shadowMap.enabled=true
  const room=new Group()
  room.name='Comparison light stage'
  scene.add(room)
  panorama??=softboxPanorama()
  clients++
  scene.environment=panorama
  scene.environmentIntensity=.60
  const backdrop=new Color(0xccc9c2)
  scene.background=backdrop
  const key=new DirectionalLight(0xfff6eb,1.95)
  key.position.set(-1.65,6,-1.36)
  key.castShadow=true
  key.shadow.mapSize.set(1536,1536)
  Object.assign(key.shadow.camera,{left:-1.85,right:1.85,top:1.85,bottom:-1.85,near:.4,far:12})
  key.shadow.camera.updateProjectionMatrix()
  key.shadow.normalBias=.002
  key.shadow.bias=-.00012
  key.shadow.radius=7
  const fill=new DirectionalLight(0xe6f0ff,.72)
  fill.position.set(3.2,2.8,-1)
  const rim=new DirectionalLight(0xfff9e9,1.25)
  rim.position.set(.3,2.1,4)
  room.add(key,key.target,fill,rim,new HemisphereLight(0xe5ecfb,0xc8b09b,.45))

  // Ground contact is anchored in model coordinates. The bikes stay fixed
  // and the two matched cameras orbit them. Real cast shadows sit above AO.
  const floorGeo=new PlaneGeometry(160,160)
  floorGeo.rotateX(-Math.PI/2)
  const floorMat=new ShaderMaterial({
    uniforms:{ uBackdrop:{value:backdrop} },
    toneMapped:false,
    vertexShader:`
      varying vec2 vFloor;
      void main(){
        vFloor=position.xz;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader:`
      uniform vec3 uBackdrop;
      varying vec2 vFloor;
      float gaussian(vec2 p) { return exp(-dot(p,p)); }
      void main(){
        vec2 wheel=abs(vFloor)-vec2(0.,.74);
        float ao=.78*gaussian(wheel/vec2(.064,.102))
                +.30*gaussian(wheel/vec2(.15,.21))
                +.21*gaussian(vFloor/vec2(.45,.9));
        vec3 diffuse=uBackdrop*(1.+.16*gaussian(vFloor/3.6)-min(.98,ao));
        gl_FragColor=vec4(diffuse,1.);
        #include <colorspace_fragment>
      }`
  })
  const floor=new Mesh(floorGeo,floorMat)
  floor.name='Comparison warm seamless floor'
  floor.position.y=-.002
  const shadeMat=new ShadowMaterial({color:0x2b2725,opacity:.115,depthWrite:false})
  const shade=new Mesh(floorGeo,shadeMat)
  shade.name='Comparison contact shadows'
  shade.receiveShadow=true
  shade.position.y=-.0005
  room.add(floor,shade)
  let disposed=false
  return ()=>{
    if(disposed)return
    disposed=true
    room.removeFromParent()
    key.shadow.dispose()
    floorGeo.dispose(); floorMat.dispose(); shadeMat.dispose()
    Object.assign(scene,saved)
    if(--clients===0) {panorama?.dispose();panorama=null}
  }
}
