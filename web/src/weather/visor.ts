import {
  BufferGeometry, DepthTexture, Float32BufferAttribute, HalfFloatType, LinearFilter, Mesh, NoBlending,
  OrthographicCamera, Scene, ShaderMaterial, UnsignedByteType, UnsignedIntType, Vector2, Vector3,
  type PerspectiveCamera,
  WebGLRenderer, WebGLRenderTarget
} from 'three'
import type {Quality,Ride} from '../contracts'
import {quad} from './particles'

const screenVertex=/*glsl*/`
  varying vec2 vUV;
  void main() {
    vUV=position.xy*.5+.5;
    gl_Position=vec4(position.xy,0.,1.);
  }`
const screenFragment=/*glsl*/`
  uniform sampler2D uFrame;
  uniform sampler2D uDepth;
  uniform vec2 uPixels;
  uniform vec3 uFocus;
  varying vec2 vUV;
  float eyeZ(vec2 uv) {
    float z=textureLod(uDepth,uv,0.).r;
    return uFocus.y*uFocus.z/(uFocus.z-z*(uFocus.z-uFocus.y));
  }
  // Only the menu lens has a shallow depth of field. Keep the full bike
  // sharp and reject nearby samples to prevent a halo around the spokes.
  vec3 distantBackdrop(vec3 center) {
    float z=eyeZ(vUV);
    float aperture=smoothstep(1.15,6.8,z-uFocus.x);
    if(aperture<.025)return center;
    vec2 scale=.0041*aperture*vec2(uPixels.y/uPixels.x,1.);
    vec2 ray=vec2(1.,0.);
    vec3 sum=center;
    float weight=1.;
    for(int i=1;i<=24;i++){
      vec2 p=vUV+ray*scale*sqrt(float(i)/24.);
      float w=smoothstep(.85,1.50,eyeZ(p)-uFocus.x);
      sum+=textureLod(uFrame,p,0.).rgb*w;
      weight+=w;
      ray=mat2(-.737369,.675490,-.675490,-.737369)*ray;
    }
    return sum/weight;
  }
  void main() {
    vec3 radiance=texture2D(uFrame,vUV).rgb;
    if(uFocus.x>0.)radiance=distantBackdrop(radiance);
    vec2 centered=vUV-.5;
    float edge=dot(centered,centered);
    // The rim of the curved visor loses a little light. Zero tint on axis.
    radiance*=1.-edge*edge*.50;
    gl_FragColor=vec4(radiance,1.);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
  }`

const dropVertex=/*glsl*/`
  attribute vec4 aSeed;
  uniform float uTime;
  uniform vec2 uPixels;
  uniform vec4 uRider;
  uniform float uStrength;
  varying vec2 vUV;
  varying vec4 vParams;
  vec2 rand2(vec2 p) {
    vec3 p3=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    p3+=dot(p3,p3.yzx+33.33);
    return fract((p3.xx+p3.yz)*p3.zy);
  }
  void main(){
    bool slide=aSeed.w<.095;
    bool spray=aSeed.w>.82;
    bool mud=aSeed.w>.93;
    float t=uTime/(slide?(2.8+2.4*aSeed.y):2.+4.6*aSeed.z)+aSeed.x;
    float age=fract(t);
    vec2 p=rand2(211.*aSeed.yz+floor(t)*31.13);
    // Gentle growth, then movement when gravity overcomes surface tension.
    float fade=smoothstep(0.,.036,age)*(1.-smoothstep(.75,1.,age));
    float fall=slide?smoothstep(.15,.87,age+.025*sin(18.*age)):age*.024;
    vec2 up=normalize(vec2(-uRider.x*.24+.06*(aSeed.y-.5),1.));
    vec2 right=vec2(up.y,-up.x);
    float flow=fall*(.11+.28*aSeed.x);
    p+=up*((slide?.16:0.)-flow)+right*(.0035*sin(flow*55.+aSeed.z*44.));
    float rad=.00125+.00475*pow(aSeed.z,2.8)+.0051*pow(aSeed.z,14.);
    if(slide)rad=.0043+.0047*aSeed.x;
    if(spray){
      fade*=mud?uRider.w:uRider.z;
      rad*=mud?1.68:1.5;
    }
    rad*=.75+.25*fade;
    float peripheral=smoothstep(.09,.59,length((p-.5)*vec2(1.27,1.65)));
    float alpha=fade*(.21+.73*peripheral)*uStrength;
    // Keep the physical handlebar LCD legible, including the gear indicator.
    vec2 cluster=(p-vec2(.5,.105))*vec2(uPixels.x/uPixels.y,1.);
    alpha*=.13+.87*smoothstep(.15,.26,length(cluster));
    float tail=slide?fall*6.2:0.;
    vec2 local=position.xy*1.22;
    local.y+=tail*(position.y*.5+.5);
    vec2 offset=rad*(right*local.x+up*local.y*(.94+.25*aSeed.x+uRider.y*.07));
    offset.x*=uPixels.y/uPixels.x;
    gl_Position=vec4((p+offset)*2.-1.,0.,1.);
    vUV=local;
    vParams=vec4(rad,alpha,tail,mud?1.:0.);
  }`

const dropFragment=/*glsl*/`
  uniform sampler2D uFrame;
  uniform vec2 uPixels;
  varying vec2 vUV;
  varying vec4 vParams;
  void main(){
    vec2 p=vUV;
    float radius=vParams.x;
    float trail=vParams.z;
    float mud=vParams.w;
    float alpha=vParams.y;
    float d=length(p);
    float ridge=.016*sin(5.*p.x+3.*p.y)+.024*cos(p.x*2.-p.y*4.);
    d+=ridge*(1.+mud*4.);
    float tail=0.;
    if(trail>.1 && p.y>.55){
      float x=p.x-.074*sin(2.65*p.y);
      float w=(.17+.063*cos(4.27*p.y))*(1.-smoothstep(.32,trail+1.,p.y));
      tail=(1.-smoothstep(w,w+.14,abs(x)))*smoothstep(.55,1.1,p.y);
    }
    float aa=min(.68,.82/max(1.,radius*uPixels.y));
    float body=1.-smoothstep(.96-aa,1.+aa,d);
    float coverage=alpha*max(body,tail*.42);
    if(coverage<.015)discard;
    vec2 uv=gl_FragCoord.xy/uPixels;
    vec2 dir=clamp(p,vec2(-1.),vec2(1.));
    vec2 correction=vec2(uPixels.y/uPixels.x,1.);
    // Refraction, an occluded upper rim, a narrow reflected skylight and the
    // lower caustic vary independently: drops stay clear over light surfaces.
    vec2 bend=dir*radius*(1.28+1.5*min(1.,d*d))*correction;
    vec3 ray=texture2D(uFrame,clamp(uv-bend,vec2(.001),vec2(.999))).rgb;
    vec3 sky=texture2D(uFrame,clamp(uv+vec2(0.,.065),vec2(.001),vec2(.999))).rgb;
    float rim=smoothstep(.55,.94,d);
    float caustic=exp(-36.*(d-.78)*(d-.78))*max(0.,-p.y);
    vec2 hot=p-vec2(-.35,.52);
    float glint=exp(-29.*dot(hot,hot));
    vec3 sparkle=vec3(.84,.94,1.)*(.36+min(.9,sky.g));
    vec3 color=ray*(.92-.53*rim)+sparkle*(glint*.84+caustic*.82+rim*.044);
    color=mix(color,vec3(.066,.034,.012)*(1.12-rim*.59)+ray*.12,mud*.88);
    gl_FragColor=vec4(color,coverage*.91);
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
  }`

export function createVisor(renderer:WebGLRenderer,pixels:Vector2) {
  const gl=renderer.getContext() as WebGL2RenderingContext
  const hdr=renderer.extensions.has('EXT_color_buffer_float')||renderer.extensions.has('EXT_color_buffer_half_float')
  const samples=Array.from(gl.getInternalformatParameter(gl.RENDERBUFFER,hdr?gl.RGBA16F:gl.RGBA8,gl.SAMPLES) as Int32Array)
  const target=new WebGLRenderTarget(1,1,{
    minFilter:LinearFilter,magFilter:LinearFilter,type:hdr?HalfFloatType:UnsignedByteType,
    depthTexture:new DepthTexture(1,1,UnsignedIntType),
    resolveDepthBuffer:false,resolveStencilBuffer:false,
  })
  target.texture.name='MX visor radiance'
  const camera=new OrthographicCamera(-1,1,1,-1,0,1)
  const scene=new Scene()
  const frame={value:target.texture}
  const focus=new Vector3()
  const geometry=new BufferGeometry()
  geometry.setAttribute('position',new Float32BufferAttribute([-1,-1,0,3,-1,0,-1,3,0],3))
  const main=new Mesh(geometry,new ShaderMaterial({
    uniforms:{uFrame:frame,uPixels:{value:pixels},uFocus:{value:focus},uDepth:{value:target.depthTexture}},
    depthTest:false,depthWrite:false,blending:NoBlending,
    vertexShader:screenVertex,fragmentShader:screenFragment,
  }))
  main.name='MX visor · ACES'
  main.frustumCulled=false
  const time={value:0}, strength={value:1}, rider={value:new Float32Array(4)}
  const beads=new Mesh(quad(464,714),new ShaderMaterial({
    uniforms:{uFrame:frame,uTime:time,uPixels:{value:pixels},uRider:rider,uStrength:strength},
    depthWrite:false,depthTest:false,transparent:true,
    vertexShader:dropVertex,fragmentShader:dropFragment,
  }))
  beads.name='MX visor · beads and runnels'
  beads.frustumCulled=false
  scene.add(main,beads)
  function resize(){
    renderer.getDrawingBufferSize(pixels)
    pixels.x=Math.max(1,pixels.x)
    pixels.y=Math.max(1,pixels.y)
    target.setSize(pixels.x,pixels.y)
  }
  resize()
  let preset:Quality|undefined
  function update(t:number,dt:number,b:Ride,quality:Quality,onBike:boolean,lens:PerspectiveCamera){
    if(preset!==quality){
      const limit=quality==='high'?4:quality==='medium'?2:0
      const desired=Math.max(0,...samples.filter(n=>n<=limit))
      if(target.samples!==desired){
        target.dispose()
        target.samples=desired
      }
      beads.geometry.instanceCount=quality==='low'?168:quality==='medium'?326:464
      preset=quality
    }
    target.resolveDepthBuffer=!onBike&&quality!=='low'
    const p=lens.position
    focus.set(target.resolveDepthBuffer?Math.hypot(p.x-b.x,p.y-b.y-.65,p.z-b.z):0,lens.near,lens.far)
    time.value=t
    strength.value=onBike?1:.52
    const u=rider.value
    u[0]=b.lean
    u[1]=Math.min(1,b.speed/32)
    const kicked=!b.airborne && b.speed>2
    const water=kicked&&b.surface==='water', mud=kicked&&b.surface==='mud'
    u[2]+=(Number(water)-u[2])*(1-Math.exp(-dt*(water?19:.97)))
    u[3]+=(Number(mud)-u[3])*(1-Math.exp(-dt*(mud?5:.57)))
  }
  return {target,resize,update,draw(){renderer.render(scene,camera)},dispose(){
    target.dispose()
    for(const item of [main,beads]){item.geometry.dispose();item.material.dispose()}
  }}
}
