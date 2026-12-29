import {
  ACESFilmicToneMapping, BackSide, Color, DirectionalLight, EquirectangularReflectionMapping,
  FogExp2, Group, HemisphereLight, Mesh, PCFShadowMap, RepeatWrapping, ShaderMaterial,
  SphereGeometry, Vector2, Vector3
} from 'three'
import {HDRLoader} from 'three/addons/loaders/HDRLoader.js'
import type {GameScene,Quality,Weather} from './contracts'
import {weatherParticles} from './weather/particles'
import {createVisor} from './weather/visor'

export {studioLights} from './weather/studio'

function overcast(fog:Color){
  const phase={value:0}, loaded={value:0}
  const hdr=new HDRLoader().load('./textures/kloofendal_overcast_puresky_hdri.hdr',map=>{
    map.wrapS=RepeatWrapping
    loaded.value=1
  })
  const sphere=new Mesh(new SphereGeometry(1,24,14),new ShaderMaterial({
    side:BackSide,depthWrite:false,
    uniforms:{uPhase:phase,uFog:{value:fog},uHDR:{value:hdr},uLoaded:loaded},
    vertexShader:`
      varying vec3 vSun;
      void main(){
        vSun=position;
        vec4 q=projectionMatrix*vec4(mat3(viewMatrix)*position,1.);
        gl_Position=q.xyww;
      }`,
    fragmentShader:`
      varying vec3 vSun;
      uniform float uPhase;
      uniform vec3 uFog;
      uniform sampler2D uHDR;
      uniform float uLoaded;
      void main(){
        vec3 r=normalize(vSun);
        vec2 uv=vec2(atan(r.z,r.x)*.15915494+.5+uPhase,asin(clamp(r.y,-1.,1.))*.31830989+.5);
        vec3 clouds=texture2D(uHDR,uv).rgb*vec3(.85,.91,.95);
        gl_FragColor=vec4(mix(uFog,clouds,smoothstep(-.01,.39,r.y)*uLoaded),1.);
      }`
  }))
  sphere.name='Overcast HDR sky'
  sphere.frustumCulled=false
  sphere.renderOrder=3
  return {sphere,phase,dispose(){
    sphere.geometry.dispose();sphere.material.dispose();hdr.dispose()
  }}
}

export function createWeather({renderer,scene,camera}:GameScene): Weather {
  let disposed=false
  const saved={fog:scene.fog,background:scene.background,environment:scene.environment,environmentIntensity:scene.environmentIntensity}
  const group=new Group()
  group.name='Rastro MX · Forest atmosphere'
  const fog=new FogExp2(0xabbfc3,.0149)
  scene.fog=fog
  scene.background=fog.color
  const sky=overcast(fog.color)
  // Assign only after decoding. An early frame would otherwise cache a
  // PMREM of the loader's transient, uninitialized 1×1 texture.
  const dome=new HDRLoader().load('./textures/misty_pines_hdri.hdr',map=>{
    if(disposed)return
    map.mapping=EquirectangularReflectionMapping
    scene.environment=map
  })
  scene.environmentIntensity=.28
  renderer.toneMapping=ACESFilmicToneMapping
  renderer.toneMappingExposure=1
  renderer.shadowMap.enabled=true
  renderer.shadowMap.type=PCFShadowMap
  const diffuse=new HemisphereLight(0xe0edff,0xa4856d,1.03)
  const key=new DirectionalLight(0xfff1d9,1.9)
  key.name='Cloud break'
  key.castShadow=true
  const offset=new Vector3(-21,42,-17)
  const sx=new Vector3().crossVectors(key.up,offset).normalize()
  const sy=new Vector3().crossVectors(offset,sx).normalize()
  const focus=key.target.position
  const forward=new Vector3()
  const shadow=key.shadow
  shadow.intensity=.84
  shadow.bias=-.00015
  let quality:Quality|undefined
  let extent=28,step=.03
  function setShadows(q:Quality) {
    const high=q==='high',low=q==='low'
    const size=high?2048:low?768:1536
    extent=high?28:low?18:24
    step=extent*2/size
    shadow.mapSize.set(size,size)
    shadow.radius=high?2.65:low?1.5:2.1
    shadow.normalBias=step*1.06
    Object.assign(shadow.camera,{left:-extent,right:extent,top:extent,bottom:-extent,near:1,far:103})
    shadow.camera.updateProjectionMatrix()
    shadow.needsUpdate=true
    quality=q
  }
  const pixels=new Vector2()
  const visor=createVisor(renderer,pixels)
  const particles=weatherParticles(pixels,fog.color)
  group.add(sky.sphere,diffuse,key,key.target,particles.root)
  scene.add(group)
  setShadows('high')
  return {
    update(t,dt,b,q){
      if(quality!==q)setShadows(q)
      fog.density=.0149+.00075*Math.sin(.19*t)+.0010*Math.sin(.011*b.s)
      sky.phase.value=t*.00029
      const close=Math.hypot(camera.position.x-b.x,camera.position.z-b.z)<1.2
      camera.getWorldDirection(forward)
      forward.y=0
      forward.normalize()
      focus.copy(camera.position).addScaledVector(forward,close?extent*.53:2.5)
      focus.y+=1.5+(close?extent*.41*b.pitch:0)
      // Snap the focus to shadow texels in the fixed light basis; this avoids
      // sub-pixel crawling on fine twigs while riding down a long straight.
      const x=focus.dot(sx),y=focus.dot(sy)
      focus.addScaledVector(sx,Math.round(x/step)*step-x)
      focus.addScaledVector(sy,Math.round(y/step)*step-y)
      key.position.copy(focus).add(offset)
      particles.update(t,dt,b,q)
      visor.update(t,dt,b,q,close,camera)
    },
    render(){
      const previous=renderer.getRenderTarget()
      const clear=renderer.autoClear
      try {
        renderer.autoClear=true
        renderer.setRenderTarget(visor.target)
        renderer.render(scene,camera)
        renderer.setRenderTarget(previous)
        visor.draw()
      } finally {
        if(renderer.getRenderTarget()!==previous)renderer.setRenderTarget(previous)
        renderer.autoClear=clear
      }
    },
    resize:visor.resize,
    dispose(){
      if(disposed)return
      disposed=true
      group.removeFromParent()
      Object.assign(scene,saved)
      dome.dispose()
      key.shadow.dispose()
      sky.dispose();particles.dispose();visor.dispose()
    }
  }
}
