import type { Phase } from './contracts'
import { getPref, setPref } from './race'

// One transport for every screen. The MP3 has a quarter-second of wraparound
// on both sides so the decoder's start and end padding are outside the loop.
export const loopStart = .25
export const loopLength = 68 * 4 * 60 / 144
export const scoreFile = './audio/serra-da-neblina.mp3'
const volumeKey = 'rastro-mx:music'
const effectsKey = 'rastro-mx:effects'
function savedLevel(key:string,initial:number){
  const saved=getPref(key)
  return saved!==null && /^\d{1,3}$/.test(saved)?Math.min(100,Number(saved)):initial
}
const sceneGain:Record<Phase,number> = {
  menu:.88, countdown:.52, running:.74, crash:.32, paused:.39, finish:.92, compare:.84
}

export function musicLevel(phase:Phase, volume:number, muted:boolean) {
  return muted ? 0 : sceneGain[phase]*Math.min(100,Math.max(0,volume))/100
}

export function startLoop(ctx:BaseAudioContext, data:AudioBuffer, destination:AudioNode) {
  if(data.duration<loopStart+loopLength) throw Error('Trilha incompleta')
  const source=ctx.createBufferSource()
  source.buffer=data
  source.loop=true
  source.loopStart=loopStart
  source.loopEnd=loopStart+loopLength
  source.connect(destination)
  source.start(0,loopStart)
  return source
}

export class Music extends EventTarget {
  private ctx?:AudioContext
  private gain?:GainNode
  private source?:AudioBufferSourceNode
  private loading=false
  private retryAfter=0
  private end=new AbortController()
  private phase:Phase
  private silent:boolean
  private level=savedLevel(volumeKey,65)
  private fx=savedLevel(effectsKey,100)

  constructor(phase:Phase, muted:boolean) {
    super()
    this.phase=phase
    this.silent=muted
    const opts={capture:true,signal:this.end.signal}
    for(const name of ['pointerdown','keydown','touchend'])window.addEventListener(name,this.prime,opts)
    document.addEventListener('visibilitychange',this.visibility,opts)
    window.addEventListener('pageshow',this.visibility,opts)
  }
  get muted(){return this.silent}
  get volume(){return this.level}
  get effects(){return this.fx}
  private prime=()=>{
    if(!this.silent&&this.level>0&&(!this.source||this.ctx?.state!=='running')) this.unlock()
  }
  private visibility=()=>{
    this.adjust(document.hidden?.008:.075)
    if(!document.hidden&&this.ctx?.state==='suspended')void this.ctx.resume().catch(()=>{})
  }
  private adjust(seconds:number){
    if(!this.ctx||!this.gain)return
    const now=this.ctx.currentTime
    const target=musicLevel(this.phase,this.level,this.silent||document.hidden)
    this.gain.gain.setTargetAtTime(target,now,seconds)
  }
  update(phase:Phase, muted:boolean){
    if(this.phase===phase&&muted===this.silent)return
    const toggled=muted!==this.silent
    this.phase=phase
    this.silent=muted
    if(toggled&&!muted)this.unlock()
    this.adjust(toggled?.014:phase==='crash'?.035:.15)
    if(toggled)this.dispatchEvent(new Event('change'))
  }
  setVolume(value:number){
    if(!Number.isFinite(value))return
    this.level=Math.round(Math.min(100,Math.max(0,value)))
    setPref(volumeKey,String(this.level))
    this.prime()
    this.adjust(.024)
    this.dispatchEvent(new Event('change'))
  }
  setEffects(value:number){
    if(!Number.isFinite(value))return
    this.fx=Math.round(Math.min(100,Math.max(0,value)))
    setPref(effectsKey,String(this.fx))
    this.dispatchEvent(new Event('change'))
  }
  bind(root:HTMLElement,signal:AbortSignal){
    for(const key of ['music','effects']){
      const control=root.querySelector<HTMLInputElement>('input[data-'+key+']')
      if(!control)continue
      const value=root.querySelector<HTMLElement>('[data-'+key+'-value]')!
      const sync=()=>{
        const amount=key==='music'?this.level:this.fx
        control.value=String(amount)
        control.setAttribute('aria-valuetext',amount+'%')
        control.style.setProperty('--fill',amount+'%')
        value.textContent=amount+'%'
      }
      control.addEventListener('input',()=>{
        if(key==='music')this.setVolume(control.valueAsNumber)
        else this.setEffects(control.valueAsNumber)
      },{signal})
      this.addEventListener('change',sync,{signal})
      sync()
    }
  }
  unlock():AudioContext|undefined {
    if(this.end.signal.aborted||typeof AudioContext==='undefined')return
    try{
      const ctx=this.ctx??=new AudioContext({latencyHint:'interactive'})
      if(ctx.state==='suspended')void ctx.resume().catch(()=>{})
      if(!this.source&&!this.loading&&!this.silent&&this.level>0&&performance.now()>=this.retryAfter)
        void this.load(ctx)
      return ctx
    }catch{return}
  }
  private async load(ctx:AudioContext){
    this.loading=true
    try{
      const response=await fetch(scoreFile,{signal:this.end.signal})
      if(!response.ok)throw Error('HTTP '+response.status)
      const buffer=await ctx.decodeAudioData(await response.arrayBuffer())
      if(this.end.signal.aborted)return
      this.gain=ctx.createGain()
      this.gain.gain.value=0
      this.gain.connect(ctx.destination)
      this.source=startLoop(ctx,buffer,this.gain)
      this.adjust(.035)
    }catch{
      // A missing track must never stop the engine, UI, or the timed race.
      this.gain?.disconnect()
      this.gain=undefined
      this.retryAfter=performance.now()+5000
    }finally{this.loading=false}
  }
  dispose(){
    if(this.end.signal.aborted)return
    this.end.abort()
    this.source?.stop()
    this.source?.disconnect()
    this.gain?.disconnect()
    if(this.ctx&&this.ctx.state!=='closed')void this.ctx.close().catch(()=>{})
  }
}
