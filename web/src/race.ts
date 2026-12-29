import type { BikeSim, Controls, Phase, Quality, RaceView, Track } from './contracts'
import { angle, sat, wrap } from './track'

export const bestKey='rastro-mx:serra:v1:best'
export const getPref=(key:string)=>{try{return localStorage.getItem(key)}catch{return null}}
export const setPref=(key:string,value:string)=>{try{localStorage.setItem(key,value)}catch{/* private mode */}}
const idle:Controls={gas:0,brake:0,rear:0,steer:0}
const dt=1/120

export class Race {
  readonly view:RaceView
  private beforePause:Phase='running'
  private remainder=0
  private lap=0
  private lastSplit=0
  private time=0
  constructor(readonly track:Track,readonly sim:BikeSim,hasTripo:boolean) {
    const best=Number(getPref(bestKey))
    const quality=getPref('rastro-mx:quality')
    this.view={
      phase:'menu', ride:sim.state,input:idle,remaining:0,elapsed:0,
      best:best>0&&Number.isFinite(best)?best:null,
      split:null,splitAt:-10,splits:[],checkpoint:0,distance:track.checkpoints[1],progress:0,turn:0,turnDistance:0,
      quality:quality==='low'||quality==='medium'?quality:'high',
      detailed:true, muted:getPref('rastro-mx:audio')==='off',hasTripo,newBest:false,gamepad:false
    }
    this.menu()
  }
  get quality(){return this.view.quality}
  qualityLevel(q:Quality){this.view.quality=q;setPref('rastro-mx:quality',q)}
  sound(){this.view.muted=!this.view.muted;setPref('rastro-mx:audio',this.view.muted?'off':'on')}
  menu(){
    this.view.phase='menu'
    this.view.input=idle
    this.sim.reset(47)
    this.remainder=0
  }
  start(){
    if(this.view.phase==='paused')return this.resume()
    if(this.view.phase==='menu'||this.view.phase==='finish')this.restart()
  }
  restart(){
    this.remainder=this.time=this.lap=this.lastSplit=0
    Object.assign(this.view,{phase:'countdown',remaining:3,elapsed:0,progress:0,checkpoint:0,split:null,splitAt:-10,splits:[],newBest:false,input:idle})
    this.sim.reset(0)
    this.guidance()
  }
  pause(){
    const v=this.view
    if(v.phase==='paused')return this.resume()
    if(v.phase!=='running'&&v.phase!=='countdown'&&v.phase!=='crash')return
    this.beforePause=v.phase
    v.phase='paused'
    v.input=idle
  }
  resume(){
    if(this.view.phase==='paused')this.view.phase=this.beforePause
  }
  reset(){
    const v=this.view
    if(v.phase!=='running'&&v.phase!=='crash'&&v.phase!=='paused')return
    if(v.phase==='paused' && this.beforePause==='countdown')return this.restart()
    this.lap=this.track.checkpoints[v.checkpoint]
    this.sim.reset(this.lap)
    v.phase='running';v.remaining=0
    this.guidance()
  }
  update(delta:number,input:Controls,gamepad:boolean){
    const v=this.view
    v.gamepad=gamepad
    if(v.phase==='paused'||v.phase==='menu'||v.phase==='finish'||v.phase==='compare')return
    v.input=input
    this.remainder+=Math.min(delta,.25)
    while(this.remainder>=dt){
      this.remainder-=dt
      if(v.phase==='countdown'){
        v.remaining=Math.max(0,v.remaining-dt)
        if(v.remaining<1e-7){v.phase='running';v.remaining=0}
        continue
      }
      this.time+=dt
      v.elapsed=this.time
      if(v.phase==='crash'){
        v.remaining-=dt
        if(v.remaining<=0)this.reset()
        continue
      }
      const r=v.ride,previous=r.s
      this.sim.step(dt,input)
      if(r.crash){v.phase='crash';v.remaining=1.3;continue}
      // Unwrap only consecutive positions. Going backwards across the stripe,
      // resetting or crossing the wrong gate can never complete a lap.
      const deltaS=wrap(r.s-previous+this.track.length/2,this.track.length)-this.track.length/2
      if(Math.abs(deltaS)>=2)continue
      const prevLap=this.lap
      this.lap+=deltaS
      const line=this.track.checkpoints[v.checkpoint+1]??this.track.length
      if(prevLap<line&&this.lap>=line){
        // Missing a gate from the verge counts as a fall. A late re-entry
        // downstream of the arch must not award the sector or a record.
        if(Math.abs(r.d)>=this.track.sample(line).halfWidth+.6){
          v.phase='crash';v.remaining=1.3
          continue
        }
        const now=this.time-dt*sat((this.lap-line)/deltaS)
        v.split=now-this.lastSplit
        v.splitAt=this.lastSplit=now
        v.splits.push(v.split)
        if(line===this.track.length){
          v.phase='finish';v.elapsed=now;v.input=idle;v.progress=1;v.distance=0
          v.newBest=v.best===null||now<v.best
          if(v.newBest){v.best=now;setPref(bestKey,String(now))}
          return
        }
        v.checkpoint++
      }
    }
    this.guidance()
  }
  private guidance(){
    const v=this.view
    v.progress=sat(this.lap/this.track.length)
    v.distance=Math.max(0,(this.track.checkpoints[v.checkpoint+1]??this.track.length)-this.lap)
    const s=v.ride.s
    v.turn=v.turnDistance=0
    for(let offset=0;offset<=96;offset+=4){
      const near=this.track.sample(s+offset)
      if(Math.abs(near.curve)<.009)continue
      const far=this.track.sample(s+offset+39)
      const change=angle(far.yaw-near.yaw)
      if(Math.abs(change)<.245)continue
      v.turn=change
      v.turnDistance=offset
      break
    }
  }
}
