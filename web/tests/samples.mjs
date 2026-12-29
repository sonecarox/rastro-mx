// Compare offline renders of the same ride, replacing one WAV at a time with
// silent samples of equal length. This also detects unused or disconnected FX.
import {build} from 'vite'
import assert from 'node:assert/strict'
import {once} from 'node:events'
import {readFileSync,writeFileSync} from 'node:fs'
import {localServer} from '../tools/serve.mjs'
import {ensureHidden,openBrowser} from './qa-browser.mjs'
import {digest} from './qa-metrics.mjs'

ensureHidden()
async function compile(entry,name){
  const bundle=await build({configFile:false,logLevel:'error',build:{
    write:false,target:'es2022',lib:{entry,name,formats:['iife']}
  }})
  return [bundle].flat()[0].output.find(c=>c.type==='chunk').code
}
const app=localServer({base:'/mx/'})
let browser
try{
  app.listen(0,'127.0.0.1')
  await once(app,'listening')
  const url='http://127.0.0.1:'+app.address().port+'/mx/'
  browser=await openBrowser()
  const p=await browser.newPage()
  await p.route(url,r=>r.fulfill({contentType:'text/html',body:'<!doctype html><title>Rastro MX</title>'}))
  await p.goto(url)
  await p.addScriptTag({content:await compile('src/sound.ts','SoundFX')})
  await p.addScriptTag({content:await compile('src/music.ts','Score')})
  const measurements=await p.evaluate(async()=>{
    const rate=48000
    const seconds=[
      ['rain',{}],
      ['idle',{phase:'running'}],
      ['mid',{gas:.7,rpm:5300,speed:7}],
      ['fast',{gas:1,rpm:11300,speed:25,gear:2}],
      ['gravel',{surface:'gravel',speed:22}],
      ['mud',{surface:'mud',rpm:9600}],
      ['water',{surface:'water'}],
      ['brake',{surface:'soil',slip:.73,gas:0,rear:1}],
      ['air',{surface:'soil',slip:0,gas:1,airborne:true,rear:0}],
      ['land',{airborne:false,impact:.88}],
      ['fall',{phase:'crash',impact:0}],
      ['mute',{phase:'running',muted:true}],
      ['zero',{muted:false,volume:0}],
      ['on',{volume:100}],
      ['studio',{phase:'compare'}],
      ['navigation',{phase:'menu'}],['selection',{}],
      ['countdown',{phase:'countdown',remaining:2.2}],
      ['start',{phase:'running'}],['checkpoint',{checkpoint:1}],
      ['finish',{phase:'finish'}]
    ]
    const decoding=new OfflineAudioContext(2,1,rate)
    const bank=await SoundFX.loadEffects(decoding)
    const keys=SoundFX.effectNames
    const music=await decoding.decodeAudioData(await (await fetch(Score.scoreFile)).arrayBuffer())
    const length=seconds.length*rate
    async function render(samples,withSong=false){
      const context=new OfflineAudioContext(2,length,rate)
      const sound=new SoundFX.Mixer(context,samples)
      const gain=context.createGain()
      if(withSong){
        gain.connect(context.destination)
        Score.startLoop(context,music,gain)
      }
      const state={phase:'menu',speed:0,rpm:2050,gear:1,surface:'soil',slip:0,gas:0,impact:0,airborne:false,muted:false,volume:100,rear:0}
      const hz=30
      const update=step=>{
        if(step%hz===0)Object.assign(state,seconds[step/hz][1])
        else state.impact=0
        const {phase,muted,gas,rear,volume,...ride}=state
        sound.update({phase,muted,ride,input:{gas,rear},checkpoint:state.checkpoint||0,remaining:state.remaining||0},1/hz,volume)
        if(step===15*hz+12)sound.ui(false)
        if(step===16*hz+12)sound.ui(true)
        if(withSong)gain.gain.setTargetAtTime(Score.musicLevel(phase,100,muted),context.currentTime,.02)
      }
      update(0)
      const checkpoints=Array.from({length:seconds.length*hz-1},(_,i)=>context.suspend((i+1)/hz))
      const result=context.startRendering()
      for(const [i,cue] of checkpoints.entries()){await cue;update(i+1);await context.resume()}
      const pcm=await result
      return [pcm.getChannelData(0),pcm.getChannelData(1)]
    }
    function level(pcm,start,end,other){
      let sum=0,peak=0,count=0
      for(const ch of [0,1])for(let i=Math.round(start*rate);i<Math.round(end*rate);i++){
        const v=pcm[ch][i]-(other?other[ch][i]:0)
        if(!Number.isFinite(v))throw Error('Amostra inválida')
        peak=Math.max(peak,Math.abs(v));sum+=v*v;count++
      }
      return {rms:Math.sqrt(sum/count),peak}
    }
    const main=await render(bank)
    const combined=await render(bank,true)
    const levels=Object.fromEntries(seconds.map(([name],i)=>[name,{
      effects:level(main,i+.3,i+1).rms,combined:level(combined,i+.3,i+1).rms
    }]))
    const active={idle:1,mid:2,high:3,gear:3,rain:0,wind:3,dirt:3,gravel:4,mud:5,splash:6,skid:7,landing:9,crash:10,exhaust:2,chain:3,drops:0,grit:4,thump:10,hover:15,select:16,count:17,go:18,gate:19,finish:20}
    const deltas={}
    for(const name of keys){
      const sample=bank[name]
      const empty=decoding.createBuffer(sample.numberOfChannels,sample.length,sample.sampleRate)
      const omitted=await render({...bank,[name]:empty})
      const sec=active[name]
      const diff=level(main,sec,sec+1,omitted)
      const inAir=level(main,8.55,9,omitted)
      const atRest=level(main,.5,1,omitted)
      deltas[name]={seconds:sample.duration,at:seconds[sec][0],...diff,atRest:atRest.rms,inAir:inAir.rms}
    }
    // Run beyond one complete 68-bar phrase and compare the two starts.
    const period=Math.round(Score.loopLength*rate)
    const wrap=new OfflineAudioContext(2,period+rate,rate)
    Score.startLoop(wrap,music,wrap.destination)
    const rendered=await wrap.startRendering()
    let err=0,power=0,boundary=0
    for(const c of [0,1]){
      const a=rendered.getChannelData(c)
      boundary=Math.max(boundary,Math.abs(a[period]-a[period-1]))
      for(let i=0;i<rate;i++){err+=(a[i+period]-a[i])**2;power+=a[i]*a[i]}
    }
    return {rate,levels,deltas,peak:level(main,0,seconds.length).peak,
      peakBothAt100:level(combined,0,seconds.length).peak,
      score:{seconds:music.duration,channels:music.numberOfChannels,period,relativeLoopError:Math.sqrt(err/power),boundary}}
  })
  const {levels,deltas,peak,peakBothAt100,score}=measurements
  console.log({levels,peak,peakBothAt100,score})
  assert.equal(Object.keys(deltas).length,24)
  for(const [name,d] of Object.entries(deltas)){
    console.log(name,d.at,'delta RMS',d.rms)
    assert.ok(d.rms>.0005,name+' must contribute to the mix')
    if(!['rain','drops'].includes(name))assert.ok(d.atRest<.0001,name+' during menu')
    if(['dirt','skid','gravel','mud','grit'].includes(name))assert.ok(d.inAir<.001,name+' must fade in flight')
  }
  assert.ok(peak<1&&peakBothAt100<1)
  assert.ok(levels.mute.combined<.0001&&levels.mute.effects<.0001)
  assert.ok(levels.zero.effects<.0001&&levels.zero.combined>.01)
  assert.ok(levels.on.effects>.02)
  assert.ok(levels.studio.effects<.0001&&levels.studio.combined>.01)
  assert.equal(score.channels,2)
  assert.ok(score.relativeLoopError<.001&&score.boundary<.08)
  const report={browser:browser.version(),indexSha256:digest(readFileSync('dist/index.html')),
    method:'Renderização Web Audio offline. Em cada teste, um WAV é substituído por silêncio de mesma duração. A diferença RMS mede sua contribuição ao resultado final, inclusive a ação do compressor.',...measurements}
  if(process.argv.includes('--write'))writeFileSync('metrics/samples.json',JSON.stringify(report,null,2)+'\n')
}finally{await browser?.close();app.closeAllConnections();app.close()}
