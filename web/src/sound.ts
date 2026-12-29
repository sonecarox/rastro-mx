import type { Phase, RaceView, Surface } from './contracts'
import type { Music } from './music'
import { Effects, loadEffects, type EffectBank } from './effects'
export { loadEffects, effectNames } from './effects'

const clamp=(x:number)=>Math.max(0,Math.min(1,x))
export class Mixer<C extends BaseAudioContext=AudioContext> {
  private master:GainNode
  private bus:DynamicsCompressorNode
  private previous:Phase|null=null
  private lastCount=-1
  private lastGear=0
  private lastGate=0
  private lastSurface:Surface='soil'
  private lastHit=-1
  private impact=0
  private lastSplash=-1
  private airborne=false
  private shiftingUntil=-1
  private lastAudioTime=-1
  private listening=0
  private effects?:Effects

  constructor(readonly ctx:C,bank?:EffectBank) {
    this.master=ctx.createGain()
    this.master.gain.value=0
    this.bus=ctx.createDynamicsCompressor()
    this.bus.threshold.value=-13
    this.bus.knee.value=7
    this.bus.ratio.value=5
    this.bus.attack.value=.003
    this.bus.release.value=.12
    this.bus.connect(this.master).connect(ctx.destination)
    if(bank)this.attach(bank)
  }
  attach(bank:EffectBank) {
    if(this.effects)return
    this.effects=new Effects(this.ctx,this.bus,bank)
    this.lastCount=-1
  }
  ui(confirm:boolean){
    if(this.listening>0&&!document.hidden&&this.previous!=='compare'){
      this.effects?.trigger(confirm?'select':'hover',confirm?.25:.16)
    }
  }
  update(v:RaceView,dt:number,volumePercent=100) {
    const t=this.ctx.currentTime
    const audible=!v.muted&&!document.hidden&&v.phase!=='compare'?clamp(volumePercent/100):0
    if(audible!==this.listening) {
      this.master.gain.setTargetAtTime(.68*audible,t,.019)
      this.listening=audible
    }
    const changed=v.phase!==this.previous
    if(!changed&&t-this.lastAudioTime<1/120)return
    this.lastAudioTime=t
    const phase=v.phase,r=v.ride
    const fx=this.effects
    const race=phase==='running'
    const speed=clamp(Math.abs(r.speed)/31)
    const rev=clamp((r.rpm-1950)/11250)
    const load=clamp(v.input.gas)
    const rolling=race&&!r.airborne
    const slip=clamp(Math.abs(r.slip)*1.65+v.input.rear*.7)
    if(phase==='countdown'){
      const count=Math.ceil(v.remaining)
      if(this.lastCount!==count || changed&&this.previous!=='paused')fx?.trigger('count',.19)
      this.lastCount=count
    } else if(race&&this.previous==='countdown')fx?.trigger('go',.22)
    if(changed&&phase==='crash'&&this.previous!=='paused'){
      fx?.trigger('crash',.86,.96)
      fx?.trigger('thump',.54,.86)
    }
    if(race&&!changed&&dt>0&&dt<.35){
      if(r.gear!==this.lastGear){
        this.shiftingUntil=t+.065
        fx?.trigger('gear',.52,(r.gear>this.lastGear?1.01:.89)+r.gear*.017)
        fx?.trigger('thump',.13,1.59)
      }
      if(r.surface==='water'&&(this.lastSurface!=='water'||this.airborne)&&rolling&&speed>.025&&t-this.lastSplash>.2){
        fx?.trigger('splash',.36+speed*.69,.84+speed*.34)
        this.lastSplash=t
      }
      if(rolling&&((r.impact>.22&&this.impact<=.22)||this.airborne)&&t-this.lastHit>.16){
        const hit=clamp(.14+r.impact)
        fx?.trigger('landing',.23+.55*hit,1.07-.18*hit)
        fx?.trigger('thump',.31*hit)
        this.lastHit=t
      }
      if(v.checkpoint>this.lastGate)fx?.trigger('gate',.12)
    }
    if(changed&&phase==='finish')fx?.trigger('finish',.22)
    const jitter=(Math.sin(t*27)+.4*Math.sin(t*81.5))*(1-.8*rev)
    const firing=Math.max(14,r.rpm/120)*(1+.012*jitter)
    fx?.update({phase,surface:r.surface,firing,rev,load,speed,slip,contact:rolling?Math.sqrt(speed):0,shift:t<this.shiftingUntil})
    this.previous=phase
    this.lastGear=r.gear
    this.lastSurface=r.surface
    this.lastGate=v.checkpoint
    this.airborne=r.airborne
    this.impact=r.impact
  }
  hush() {
    this.master.gain.setTargetAtTime(0,this.ctx.currentTime,.014)
    this.listening=0
  }
  dispose() {
    this.effects?.dispose()
    this.master.disconnect()
  }
}

export class Sound {
  constructor(private readonly music:Music) {}
  private mixer?:Mixer
  private disposed=false
  private requests=new AbortController()
  private onVisibility=()=>{ if(document.hidden)this.mixer?.hush() }
  private onButton=(e:Event)=>{
    if(this.music.muted||!this.music.effects||!(e.target instanceof Element))return
    const el=e.target.closest('[data-action]:not(:disabled)')
    if(!el || e instanceof PointerEvent&&e.relatedTarget instanceof Node&&el.contains(e.relatedTarget))return
    this.mixer?.ui(e.type==='click')
  }
  unlock() {
    if(this.disposed)return
    const c=this.music.unlock()
    if(!c||this.mixer)return
    try{
      this.mixer=new Mixer(c)
      const signal=this.requests.signal
      void loadEffects(c,signal).then(bank=>{
        if(!this.disposed)this.mixer?.attach(bank)
      }).catch(err=>{
        if(this.disposed)return
        console.warn('Banco de áudio incompleto. A próxima interação tentará recarregá-lo.',err)
        this.mixer?.dispose()
        this.mixer=undefined
      })
      document.addEventListener('visibilitychange',this.onVisibility,{signal})
      document.addEventListener('pointerover',this.onButton,{signal,capture:true})
      document.addEventListener('click',this.onButton,{signal,capture:true})
    }catch{ return }
  }
  update(view:RaceView,dt:number) {
    this.music.update(view.phase,view.muted)
    if(this.mixer?.ctx.state==='running')this.mixer.update(view,dt,this.music.effects)
  }
  dispose(){
    this.disposed=true
    this.requests.abort()
    this.mixer?.dispose()
    this.music.dispose()
    this.mixer=undefined
  }
}
