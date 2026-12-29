import {
  Color, DataTexture, DoubleSide, DynamicDrawUsage, Float32BufferAttribute,
  Group, InstancedBufferAttribute, InstancedBufferGeometry, LinearFilter,
  Mesh, RedFormat, RepeatWrapping, ShaderMaterial, Vector2, Vector3
} from 'three'
import type {Quality,Ride} from '../contracts'

// Fixed seeds keep captures comparable across presets without locking particles
// to the rider. A periodic volume is recentered around the camera in the shader.
export function randomSequence(seed:number) {
  return () => {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    return seed/4294967296
  }
}
export function quad(count:number,seed=888){
  const g=new InstancedBufferGeometry()
  g.setAttribute('position',new Float32BufferAttribute([-1,-1,0,1,-1,0,-1,1,0,1,1,0],3))
  g.setIndex([0,1,2,2,1,3])
  g.instanceCount=count
  const rng=randomSequence(seed)
  g.setAttribute('aSeed',new InstancedBufferAttribute(Float32Array.from({length:count*4},rng),4))
  return g
}

const rainVertex=/*glsl*/`
  attribute vec4 aSeed;
  uniform float uTime;
  uniform vec3 uVelocity;
  uniform vec2 uPixels;
  varying vec2 vUV;
  varying float vAlpha;
  void main(){
    vUV=position.xy;
    float wind=1.13+.38*sin(uTime*.63);
    float fall=10.0+6.2*aSeed.w;
    vec3 speed=vec3(1.13,-fall,-.61);
    vec3 volume=aSeed.z<.115?vec3(17.,9.,17.):vec3(38.,18.,38.);
    vec3 motion=speed*uTime+vec3(-.61*cos(uTime*.63),0.,0.);
    vec3 p=mod(aSeed.xyz*vec3(1.,1.,7.)*volume+motion-cameraPosition+volume*.5,volume)-volume*.5;
    float d=length(p);
    vec3 edge=abs(p)/volume;
    float fade=1.-smoothstep(.39,.5,max(edge.x,max(edge.y,edge.z)));
    vec3 head=mat3(viewMatrix)*p;
    // Shutter interval is in seconds. The streak tilts with relative airspeed
    // and lengths change continuously as droplets move past the visor.
    speed.x=wind;
    vec3 tail=head-mat3(viewMatrix)*(speed-uVelocity)*(.007+.010*aSeed.x);
    if(max(head.z,tail.z)>-.4 || fade<=0.){
      gl_Position=vec4(2.,2.,2.,1.); vAlpha=0.; return;
    }
    vec4 a=projectionMatrix*vec4(head,1.);
    vec4 b=projectionMatrix*vec4(tail,1.);
    vec2 axis=(a.xy/a.w-b.xy/b.w)*uPixels;
    vec2 normal=vec2(-axis.y,axis.x)/max(.0001,length(axis));
    vec4 q=mix(a,b,.5+.5*vUV.y);
    float halfWidth=.57+min(.60,.0011*uPixels.y/d);
    q.xy+=normal*vUV.x*halfWidth*2./uPixels*q.w;
    gl_Position=q;
    vAlpha=(.092+.235*aSeed.w)*fade*smoothstep(.7,2.2,d)*(1.-smoothstep(8.,21.,d)*.5);
  }`
const rainFragment=/*glsl*/`
  varying vec2 vUV;
  varying float vAlpha;
  void main(){
    float glint=(1.-vUV.x*vUV.x)*(1.-vUV.y*vUV.y)*(.82-.40*vUV.y);
    gl_FragColor=vec4(.73,.87,1.,vAlpha*glint);
  }`

const mistVertex=/*glsl*/`
  attribute vec4 aSeed;
  uniform float uTime;
  uniform float uLevel;
  varying vec2 vCloud;
  varying vec2 vUV;
  varying float vAlpha;
  void main(){
    vec2 motion=vec2(.42,-.15)*uTime;
    vec2 xz=mod(aSeed.xy*138.+motion-cameraPosition.xz,138.)-69.;
    float d=length(xz);
    vUV=position.xy;
    vCloud=vUV*vec2(.35,.11)+aSeed.zw-vec2(.018,.004)*uTime;
    vAlpha=smoothstep(14.,30.,d)*(1.-smoothstep(52.,69.,d))*(.085+.10*aSeed.y);
    vec3 rel=vec3(xz.x,uLevel+6.*aSeed.z-1.55-cameraPosition.y,xz.y);
    vec3 center=mat3(viewMatrix)*rel;
    vec3 lateral=normalize(vec3(viewMatrix[0].x,0.,viewMatrix[2].x));
    vec3 extent=lateral*vUV.x*(10.+11.*aSeed.w)+vec3(0.,vUV.y*(1.2+1.65*aSeed.x),0.);
    gl_Position=projectionMatrix*vec4(center+mat3(viewMatrix)*extent,1.);
  }`
const mistFragment=/*glsl*/`
  uniform sampler2D uCloud;
  uniform vec3 uFog;
  varying vec2 vCloud;
  varying vec2 vUV;
  varying float vAlpha;
  void main(){
    vec2 p=vCloud;
    float clouds=.6*texture2D(uCloud,p*.27).r+.28*texture2D(uCloud,p*.69).r+.12*texture2D(uCloud,p*1.75).r;
    float edge=max(0.,1.-dot(vUV,vUV));
    gl_FragColor=vec4(uFog*1.13,vAlpha*edge*edge*smoothstep(.23,.82,clouds));
  }`

const sprayVertex=/*glsl*/`
  uniform float uTime;
  uniform vec3 uVelocity;
  attribute vec4 aSeed;
  attribute vec4 aStart;
  attribute vec4 aSpeed;
  varying vec2 vUV;
  varying vec4 vColor;
  varying vec4 vType;
  void main(){
    vType=vec4(0.);
    vUV=position.xy;
    float age=uTime-aStart.w;
    float life=age/(.23+.56*aSeed.y);
    if(life<0. || life>1.){gl_Position=vec4(2.,2.,2.,1.); vColor=vec4(0.); return;}
    // Ballistic drop and a mild horizontal drag for the lighter spray.
    float water=step(1.5,aSpeed.w);
    float gravel=1.-step(.5,aSpeed.w);
    vec3 offset=age*aSpeed.xyz;
    offset.xz*=1.-age*(.11+water*.18);
    offset.y-=4.905*age*age;
    vec3 p=mat3(viewMatrix)*(aStart.xyz+offset-cameraPosition);
    float size=(.0022+.0117*aSeed.w*aSeed.w)*(.82+.18*water);
    bool plume=aSeed.x<.13 && water>.5;
    vec3 velocity=mat3(viewMatrix)*(aSpeed.xyz-vec3(0.,age*9.81,0.)-uVelocity);
    vec2 motion=velocity.xy+velocity.z*p.xy/max(.1,-p.z);
    float intensity=length(motion);
    vec2 axis=motion/max(.001,intensity);
    if(plume) size=.045+.33*age;
    float smear=plume?0.:min(.017,intensity*.00175);
    p.xy+=axis*vUV.y*(size+smear)+vec2(axis.y,-axis.x)*vUV.x*size;
    float fade=smoothstep(.16,.54,-p.z)*(1.-smoothstep(.32,1.,life));
    vec3 dirt=mix(vec3(.025,.012,.004),vec3(.155,.085,.04),aSeed.x)+.075*gravel;
    vec3 spray=mix(vec3(.13,.155,.18),vec3(.50,.64,.77),aSeed.z);
    vColor=vec4(mix(dirt,spray,water),fade*(plume?.16:(.90-.45*water)));
    vType=vec4(aSeed.xz,water,plume?1.:0.);
    gl_Position=projectionMatrix*vec4(p,1.);
  }`
const sprayFragment=/*glsl*/`
  uniform sampler2D uCloud;
  varying vec2 vUV;
  varying vec4 vColor;
  varying vec4 vType;
  void main(){
    vec2 p=vUV*vec2(1.-.35*vUV.y,1.);
    float r2=dot(p,p);
    float mask=1.-smoothstep(.09,1.,r2);
    vec3 rgb=vColor.rgb;
    if(vType.w>.5){
      float vapor=texture2D(uCloud,p*.132+vType.xy).r;
      mask*=smoothstep(.02,.86,vapor)*(1.-smoothstep(0.,.94,r2));
    }else if(vType.z>.5){
      float shine=exp(-10.*dot(p-vec2(.3,.28),p-vec2(.3,.28)));
      rgb+=vec3(.52,.64,.72)*shine;
      mask*=.40+.44*shine+.45*r2;
    }
    gl_FragColor=vec4(rgb,vColor.a*mask);
  }`

function particleMesh(name:string,geometry:InstancedBufferGeometry,material:ShaderMaterial,order:number){
  material.depthWrite=false
  material.transparent=true
  material.side=DoubleSide
  material.forceSinglePass=true
  const m=new Mesh(geometry,material)
  m.name=name
  m.renderOrder=order
  m.frustumCulled=false
  return m
}

export function weatherParticles(pixels:Vector2,fogColor:Color) {
  const root=new Group()
  root.name='Rain, wind and spray'
  const time={value:0}
  const velocity=new Vector3()
  const level={value:0}
  const rand=randomSequence(530)
  const cloudTexture=new DataTexture(Uint8Array.from({length:64*64},()=>rand()*255),64,64,RedFormat)
  cloudTexture.wrapS=cloudTexture.wrapT=RepeatWrapping
  cloudTexture.minFilter=cloudTexture.magFilter=LinearFilter
  cloudTexture.needsUpdate=true
  const rain=particleMesh('Wind-driven rain',quad(8200),new ShaderMaterial({
    uniforms:{uTime:time,uVelocity:{value:velocity},uPixels:{value:pixels}},
    vertexShader:rainVertex,fragmentShader:rainFragment,
  }),6)
  const mist=particleMesh('Low mist banks',quad(65,29),new ShaderMaterial({
    uniforms:{uTime:time,uLevel:level,uCloud:{value:cloudTexture},uFog:{value:fogColor}},
    vertexShader:mistVertex,fragmentShader:mistFragment,
  }),4)
  const capacity=768
  const start=new InstancedBufferAttribute(new Float32Array(capacity*4).fill(-1000),4).setUsage(DynamicDrawUsage)
  const speed=new InstancedBufferAttribute(new Float32Array(capacity*4),4).setUsage(DynamicDrawUsage)
  const geo=quad(capacity,151)
  geo.setAttribute('aStart',start)
  geo.setAttribute('aSpeed',speed)
  const spray=particleMesh('Tyre spray',geo,new ShaderMaterial({
    uniforms:{uTime:time,uVelocity:{value:velocity},uCloud:{value:cloudTexture}},vertexShader:sprayVertex,fragmentShader:sprayFragment,
  }),5)
  root.add(mist,rain,spray)
  let cursor=0,bank=0,lastSpray=-1,oldImpact=0
  const lastPos=new Vector3(Infinity,0,0)
  function update(t:number,dt:number,b:Ride,quality:Quality) {
    time.value=t
    const f=Math.sin(b.yaw), rz=Math.cos(b.yaw)
    const v=Math.max(0,b.speed)
    velocity.set(f*v,Math.sin(b.pitch)*v,-rz*v)
    const low=quality==='low',high=quality==='high'
    rain.geometry.instanceCount=low?3100:high?8200:5400
    mist.geometry.instanceCount=low?26:high?65:45
    if(Math.hypot(b.x-lastPos.x,b.z-lastPos.z)>8 || t<lastSpray) {
      start.array.fill(-1000)
      start.needsUpdate=true
      bank=0; lastSpray=t-1;level.value=b.y
    }
    level.value+=(b.y-level.value)*(1-Math.exp(-dt*1.45))
    const water=b.surface==='water',mud=b.surface==='mud'
    const rate=water?27:mud?9:b.surface==='gravel'?2.1:1.2
    const moving=!b.airborne && v>1.1 && dt>0
    const land=oldImpact<.22 && b.impact>.22
    oldImpact=b.impact
    if(moving)bank+=Math.min(.06,dt)*v*rate*(low?.47:high?1:.76) + (land?15:0)
    const count=Math.floor(bank)
    if(count>0){
      bank-=count
      const power=Math.min(1,v/18)
      for(let i=0;i<count;i++) {
        const front=rand()<.77,side=rand()<.5?-1:1
        const along=front?.81:-.78
        const width=side*(.055+.095*rand())
        const before=dt*rand()
        const y=b.y+.054+Math.sin(b.pitch)*along
        start.setXYZW(cursor,b.x+f*(along-v*before)+rz*width,y,b.z-rz*(along-v*before)+f*width,t-before)
        const av=front?v*(.88+rand()*.48):-v*rand()*.54
        const dv=side*(.9+rand()*4.55)*power
        const rise=(water?7:mud?5.7:2.8)*(rand()*.76+.24)*power
        speed.setXYZW(cursor,av*f+rz*dv,rise+Math.sin(b.pitch)*av,-av*rz+f*dv,water?2:mud?1:0)
        cursor=(cursor+1)%capacity
      }
      start.needsUpdate=true; speed.needsUpdate=true; lastSpray=t
    }
    spray.visible=(t-lastSpray)<.81
    lastPos.set(b.x,b.y,b.z)
  }
  return {root,update,dispose(){
    root.removeFromParent()
    for(const m of [rain,mist,spray]){m.geometry.dispose();m.material.dispose()}
    cloudTexture.dispose()
  }}
}
