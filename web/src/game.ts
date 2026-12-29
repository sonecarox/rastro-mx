import { DefaultLoadingManager, PerspectiveCamera, Scene, Vector3, WebGLRenderer } from 'three'
import type { Actions, Phase } from './contracts'
import { loadControl, type Library } from './assets'
import { createBike } from './bike'
import { Input } from './controls'
import { createForest } from './forest'
import { createSim } from './physics'
import { Race } from './race'
import { Sound } from './sound'
import { Music } from './music'
import { createTerrain } from './terrain'
import { Circuit } from './track'
import { createUI } from './ui'
import { createWeather } from './weather'
import type { mountCompare } from './compare'

export async function startGame(dom:HTMLElement,assets:Library,qa:boolean) {
  const track=new Circuit()
  const scene=new Scene()
  const camera=new PerspectiveCamera(78,innerWidth/innerHeight,.039,325)
  const renderer=new WebGLRenderer({powerPreference:'high-performance',antialias:false,alpha:false})
  renderer.info.autoReset=false
  renderer.domElement.setAttribute('aria-label','Serra da Neblina · motocross em primeira pessoa')
  dom.appendChild(renderer.domElement)
  const ctx={scene,renderer,camera}
  const loaded=new Promise<void>(resolve=>{
    DefaultLoadingManager.onLoad=()=>resolve()
    DefaultLoadingManager.itemStart('rastro-init')
  })
  const physics=createSim(track)
  const weather=createWeather(ctx)
  const forest=createForest(track,assets.models)
  const ground=createTerrain(ctx,track,forest.root)
  const bike=createBike(assets)
  scene.add(forest.root,bike.root)
  DefaultLoadingManager.itemEnd('rastro-init')
  const race=new Race(track,await physics,!!assets.models.bike)
  const v=race.view
  const music=new Music(v.phase,v.muted)
  const audio=new Sound(music)
  let viewer:ReturnType<typeof mountCompare>|null=null
  let previous:Phase='menu',busy=false,prevTime=0
  const leave=()=>{
    if(!viewer)return
    viewer.dispose();viewer=null
    v.phase=previous
    dom.hidden=false
    audio.update(v,0)
    prevTime=performance.now()
    resize()
    ui.update(v)
    document.title='Rastro MX · Serra da Neblina'
  }
  const compare=async(updateHistory=true)=>{
    if(busy||viewer)return
    busy=true
    try{
      if(v.phase==='running'||v.phase==='countdown'||v.phase==='crash')race.pause()
      dom.setAttribute('aria-busy','true')
      const [{mountCompare}]=await Promise.all([import('./compare'),loadControl(assets)])
      if(!updateHistory&&new URLSearchParams(location.search).get('mode')!=='compare')return
      previous=v.phase
      v.phase='compare'
      audio.update(v,.016)
      ui.update(v)
      dom.hidden=true
      if(updateHistory){
        const url=new URL(location.href)
        url.searchParams.set('mode','compare')
        history.pushState({mx:'studio'},'',url)
      }
      viewer=mountCompare(assets,()=>history.back(),music,()=>{
        race.sound()
        audio.update(v,0)
      })
    }finally{busy=false;dom.removeAttribute('aria-busy')}
  }
  function transition(to:'start'|'resume'|'pause'|'reset'|'restart'|'menu'){
    if(viewer||busy)return
    if(to==='start'||to==='restart')audio.unlock()
    race[to]()
    ui.update(v)
  }
  const actions:Actions={
    start(){transition('start')},
    resume(){transition('resume')},
    pause(){transition('pause')},
    reset(){transition('reset')},
    restart(){transition('restart')},
    menu(){transition('menu')},
    compare(){void compare()},
    sound(){if(!viewer){audio.unlock();race.sound();audio.update(v,0)}},
    toggle(){if(!viewer)v.detailed=!v.detailed},
    quality(q){race.qualityLevel(q);resize()},
  }
  const controls=new Input(actions)
  const ui=createUI(dom,track,actions,assets.data,music)
  const look=new Vector3()
  const resolution={low:.65,medium:.83,high:1}
  function resize(){
    const qualityScale=resolution[v.quality]
    renderer.setPixelRatio(Math.min(1.5,devicePixelRatio||1)*qualityScale)
    renderer.setSize(innerWidth,innerHeight,false)
    camera.aspect=innerWidth/innerHeight
    camera.updateProjectionMatrix()
    weather.resize()
  }
  const motion=!matchMedia('(prefers-reduced-motion: reduce)').matches
  let prevMode='',prevFov=0,prevWidth=0,prevHeight=0
  function pose(t:number){
    const r=v.ride
    const aspect=innerWidth/innerHeight
    const home=v.phase==='menu'
    const rawRadius=aspect<.9?4.75/aspect:Math.max(innerHeight<500?3.52:3.2,6.58/aspect)
    const radius=Math.min(4.85,rawRadius)
    const degrees=home?360/Math.PI*Math.atan(Math.tan(33*Math.PI/360)*rawRadius/radius):78+Math.max(0,Math.min(5,(r.speed-14)*.33))
    if(prevMode!==v.phase||prevFov!==degrees||innerWidth!==prevWidth||innerHeight!==prevHeight){
      camera.fov=degrees
      if(home){
        const mobile=aspect<.9
        camera.setViewOffset(innerWidth,innerHeight,mobile?0:-innerWidth*.176,mobile?innerHeight*.055:innerHeight*.018,innerWidth,innerHeight)
      } else {
        camera.clearViewOffset()
        camera.aspect=aspect
        camera.updateProjectionMatrix()
      }
      prevFov=degrees;prevMode=v.phase;prevWidth=innerWidth;prevHeight=innerHeight
    }
    if(home){
      const az=.47+(motion?Math.sin(t*.137)*.105:0)
      look.set(r.x,r.y+.65,r.z+.015)
      camera.position.set(r.x+Math.cos(az-r.yaw)*radius,r.y+1.03+(motion?.063*Math.sin(t*.21):0),r.z-Math.sin(az-r.yaw)*radius)
      camera.lookAt(look)
    }else{
      const c=r.camera
      const fall=v.phase==='crash'?Math.min(1,(1.3-v.remaining)*1.8):0
      camera.position.set(c.x,c.y-fall*.29,c.z)
      camera.rotation.set(c.pitch-.085*fall,-c.yaw,-c.roll-(r.d>=0?1:-1)*fall*.54,'YXZ')
    }
    camera.updateMatrixWorld()
  }
  function resetClock(){prevTime=performance.now()}
  window.addEventListener('resize',resize)
  window.addEventListener('popstate',()=>{
    if(new URLSearchParams(location.search).get('mode')==='compare')void compare(false)
    else leave()
  })
  document.addEventListener('visibilitychange',()=>{
    if(document.hidden&&(v.phase==='running'||v.phase==='countdown'||v.phase==='crash'))race.pause()
    audio.update(v,.05)
    resetClock()
  })
  window.addEventListener('pointerdown',()=>audio.unlock(),{once:true})
  window.addEventListener('keydown',()=>audio.unlock(),{once:true})
  let elapsed=0,frame=0
  const stats={calls:0,triangles:0,frame:0}
  resize()
  await Promise.all([loaded,document.fonts.ready])
  function render(now:number){
    const delta=prevTime?Math.min(.25,Math.max(0,(now-prevTime)/1000)):0
    prevTime=now
    if(viewer||document.hidden)return
    const input=controls.read()
    race.update(delta,input,controls.gamepad)
    if(v.phase!=='paused')elapsed+=delta
    renderer.info.reset()
    pose(elapsed)
    bike.update(v,elapsed,delta)
    forest.update(v.ride.s,v.quality,v.detailed)
    weather.update(elapsed,v.phase==='paused'?0:delta,v.ride,v.quality)
    ground.update(elapsed,v.ride,v.quality,bike.root)
    weather.render()
    ui.update(v)
    audio.update(v,delta)
    const info=renderer.info.render
    stats.calls=info.calls;stats.triangles=info.triangles;stats.frame=++frame
  }
  render(performance.now())
  resetClock()
  if(qa) Object.assign(window,{__mxQA:{
    read:()=>({...v,ride:{...v.ride,camera:{...v.ride.camera}},input:{...v.input},splits:v.splits.slice()}),
    stats:()=>({...stats}),sample:(s:number,d:number=0)=>track.sample(s,d),
    checkpoints:track.checkpoints.slice(),viewer:()=>viewer?.snapshot()
  }})
  renderer.setAnimationLoop(render)
}
