import type {Phase,Surface} from './contracts'

// Todas as vozes são recortes prontos da ElevenLabs usados na Copa 2.1.
// A aba conserva um único banco. A Oficina silencia este canal inteiro.
const layers=['idle','mid','high','rain','wind','dirt','gravel','mud','skid','exhaust','chain','grit','drops'] as const
const hits=['gear','splash','landing','crash','count','go','gate','finish','thump','hover','select'] as const
export const effectNames=[...layers,...hits] as const
type Layer=typeof layers[number]
type Hit=typeof hits[number]
export type EffectBank=Partial<Record<Layer|Hit,AudioBuffer>>
type Loop={source:AudioBufferSourceNode,gain:GainNode}

export async function loadEffects(ctx:BaseAudioContext,signal?:AbortSignal):Promise<EffectBank>{
  const bank:EffectBank={}
  await Promise.all(effectNames.map(async key=>{
    const reply=await fetch('./audio/'+key+'.wav',{signal})
    if(!reply.ok)throw Error('Efeito indisponível: '+key)
    const data=await ctx.decodeAudioData(await reply.arrayBuffer())
    if(!data.duration)throw Error('Efeito vazio: '+key)
    bank[key]=data
  }))
  return bank
}
const ease=(a:number,b:number,x:number)=>{
  const t=Math.min(1,Math.max(0,(x-a)/(b-a)))
  return t*t*(3-2*t)
}
export type Motion={
  phase:Phase,surface:Surface,firing:number,rev:number,load:number,
  speed:number,slip:number,contact:number,shift:boolean
}
export class Effects {
  private loops:Partial<Record<Layer,Loop>>={}
  constructor(private ctx:BaseAudioContext,private bus:AudioNode,readonly bank:EffectBank){
    for(const key of layers){
      const data=bank[key]
      if(!data)continue
      const gain=ctx.createGain()
      gain.gain.value=0
      const source=ctx.createBufferSource()
      source.buffer=data
      source.loop=true
      source.connect(gain).connect(bus)
      source.start()
      this.loops[key]={gain,source}
    }
  }
  trigger(name:Hit,level:number,rate=1){
    const data=this.bank[name]
    if(!data)return
    const source=this.ctx.createBufferSource()
    const gain=this.ctx.createGain()
    gain.gain.value=level
    source.buffer=data
    source.playbackRate.value=rate
    source.connect(gain).connect(this.bus)
    source.start()
  }
  private layer(key:Layer,volume:number,rate:number,fade:number){
    const loop=this.loops[key]
    if(!loop)return
    const t=this.ctx.currentTime
    loop.gain.gain.setTargetAtTime(volume,t,fade)
    if(rate>0)loop.source.playbackRate.setTargetAtTime(rate,t,['idle','mid','high','chain','exhaust'].includes(key)?.023:.06)
  }
  update(m:Motion){
    const {phase,firing,rev,load,shift,speed,contact,slip,surface}=m
    const alive=phase==='running'||phase==='countdown'
    const power=alive?(shift?.17:1):0
    const throttle=power*(.42+.58*load)
    const cross=ease(20,35,firing)
    const top=ease(49,76,firing)
    const attack=shift?.009:.028
    this.layer('idle',power*(.49+.09*load)*Math.sqrt(1-cross),Math.min(2.25,firing/16),attack)
    this.layer('mid',throttle*(.51+.065*rev)*Math.sqrt(cross*(1-top)),Math.min(2.5,firing/32),attack)
    this.layer('high',throttle*(.51+.093*rev)*Math.sqrt(top),Math.max(.55,firing/80),attack)
    this.layer('exhaust',power*(.135+load*.113+rev*.041),firing/32,attack)
    this.layer('chain',power*(.045+load*.016+rev*.043),firing/32,.045)
    this.layer('rain',phase==='paused'?.068:alive?.132:.185,0,.15)
    this.layer('drops',alive?.142:.064,0,.16)
    this.layer('wind',phase==='running'?.294*speed**1.28:0,.78+.35*speed,.088)
    const rate=.51+speed*.86
    const tread=contact*(1+.18*slip)
    this.layer('dirt',surface==='soil'?.245*tread:0,rate,.034)
    this.layer('gravel',surface==='gravel'?.34*tread:0,rate*.96,.032)
    this.layer('mud',surface==='mud'?.49*tread:surface==='water'?.26*tread:0,rate*1.31,.031)
    this.layer('skid',contact*ease(.2,.85,slip)*.52,.68+.59*speed,.026)
    this.layer('grit',contact*((surface==='gravel'?.28:surface==='water'?.32:.10)+.17*slip)*.64,.53+speed*.9,.055)
  }
  dispose(){
    for(const loop of Object.values(this.loops)){
      loop.source.stop()
      loop.gain.disconnect()
    }
  }
}
