import {strict as assert} from 'node:assert'
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs'
import {once} from 'node:events'
import {localServer} from '../tools/serve.mjs'
import {ensureHidden,openBrowser} from './qa-browser.mjs'
import {digest} from './qa-metrics.mjs'
ensureHidden()
const app=localServer({base:'/audio-test/'})
let browser
try{
  app.listen(0,'127.0.0.1')
  await once(app,'listening')
  const url='http://127.0.0.1:'+app.address().port+'/audio-test/'
  browser=await openBrowser()
  const page=await browser.newPage({viewport:{width:1366,height:768},reducedMotion:'reduce',locale:'pt-BR'})
  page.setDefaultTimeout(25000)
  const errors=[]
  const report={browser:browser.version(),indexSha256:digest(readFileSync('dist/index.html')),measurements:[],errors}
  page.on('pageerror',e=>errors.push(e.message))
  page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())})
  // Observe only this page's Web Audio graph. No device recording or OS volume changes.
  await page.addInitScript(()=>{
    const outputs=[],tracks=[],starts=[],contexts=new Set()
    const connect=AudioNode.prototype.connect
    AudioNode.prototype.connect=function(...args){
      const other=args[0]
      if(this instanceof GainNode&&other===this.context.destination){
        const tap=this.context.createAnalyser()
        tap.fftSize=2048
        connect.call(this,tap)
        outputs.push({tap,node:this})
        contexts.add(this.context)
      }
      if(this instanceof AudioBufferSourceNode&&this.buffer?.duration>100)tracks.push(other)
      return connect.apply(this,args)
    }
    const start=AudioBufferSourceNode.prototype.start
    AudioBufferSourceNode.prototype.start=function(...args){
      if(this.loop&&this.buffer)starts.push(this.buffer.duration)
      return start.apply(this,args)
    }
    window.inspectAudio=()=>{
      const result={contexts:contexts.size,tracks:tracks.length,musicStarts:starts.filter(d=>d>100).length,
        time:outputs[0]?.node.context.currentTime??0,loops:starts.length}
      for(const {node,tap} of outputs){
        const data=new Float32Array(tap.fftSize)
        tap.getFloatTimeDomainData(data)
        const key=tracks.includes(node)?'music':'effects'
        result[key]={gain:node.gain.value,rms:Math.sqrt(data.reduce((s,x)=>s+x*x,0)/data.length)}
      }
      return result
    }
  })
  const snapshot=async(label,music,effects)=>{
    await page.waitForFunction(([m,e])=>{
      const a=window.inspectAudio()
      const ok=(v,k)=>k==null?!v:!!v&&(k?Math.abs(k-v.gain)<.003&&v.rms>.0002:v.rms<.00005&&v.gain<.0001)
      return ok(a.music,m)&&ok(a.effects,e)
    },[music,effects],{timeout:7000}).catch(async err=>{
      console.error(label,'expected',music,effects,'got',await page.evaluate(()=>window.inspectAudio()))
      throw err
    })
    const current=await page.evaluate(()=>window.inspectAudio())
    assert.equal(current.contexts,1)
    assert.equal(current.tracks,1)
    assert.equal(current.musicStarts,1)
    report.measurements.push({label,...current})
    console.log(label,current.music.gain,current.effects?.gain)
    return current
  }
  const capture=async name=>{
    if(!process.argv.includes('--inspect'))return
    mkdirSync('.work/inspect',{recursive:true})
    await page.screenshot({path:'.work/inspect/audio-'+name+'.png'})
  }
  const click=k=>page.locator('[data-action="'+k+'"]:visible').first().click()
  const press=k=>page.keyboard.press(k)
  const volume=key=>page.locator('input[data-'+key+']:visible')
  const menu=()=>page.locator('.rm-home [data-action=start]').waitFor({state:'visible'})
  await page.goto(url)
  await menu()
  assert.equal((await page.evaluate(()=>window.inspectAudio())).contexts,0)
  await click('settings')
  const before=await snapshot('menu',.88*.65,.68)
  await capture('1366')
  await page.setViewportSize({width:390,height:844})
  await capture('390')
  await page.setViewportSize({width:1280,height:720})
  await capture('1280')
  await volume('music').press('Home')
  await snapshot('só efeitos',0,.68)
  await volume('music').press('End')
  await volume('effects').press('Home')
  await snapshot('só música',.88,0)
  await volume('effects').press('End')
  await volume('effects').press('PageDown')
  await volume('music').press('PageDown')
  await snapshot('ajustes',.88*.9,.68*.9)
  await press('m')
  await snapshot('silêncio global',0,0)
  await press('m')
  await press('Escape')
  await click('compare')
  await page.locator('.lab').waitFor()
  assert.equal(await volume('music').inputValue(),'90')
  const inLab=await snapshot('oficina',.84*.9,0)
  assert.ok(inLab.time>before.time)
  await volume('music').press('PageDown')
  await snapshot('volume da oficina',.84*.8,0)
  await press('m')
  await snapshot('M na oficina',0,0)
  await click('back')
  await menu()
  await snapshot('voltar sem som',0,0)
  await press('m')
  const after=await snapshot('retorno ao menu',.88*.8,.68*.9)
  assert.ok(after.time>inLab.time)
  assert.equal(after.loops,before.loops)
  const requests=await page.evaluate(()=>performance.getEntriesByType('resource').map(r=>new URL(r.name).pathname).filter(path=>path.includes('/audio/')))
  assert.equal(requests.length,25)
  assert.equal(new Set(requests).size,25)
  report.audioFiles=requests.map(s=>s.split('/').at(-1)).sort()
  await page.reload()
  await menu()
  await click('settings')
  assert.equal(await volume('music').inputValue(),'80')
  assert.equal(await volume('effects').inputValue(),'90')
  await snapshot('recarregar',.88*.8,.68*.9)
  await press('Escape')
  await click('start')
  await snapshot('contagem',.52*.8,.68*.9)
  await snapshot('corrida',.74*.8,.68*.9)
  await press('Escape')
  await snapshot('pausa',.39*.8,.68*.9)
  await page.goto(url+'?mode=compare')
  await page.locator('.lab').waitFor()
  assert.equal((await page.evaluate(()=>window.inspectAudio())).contexts,0)
  await click('orbit')
  await snapshot('link direto',.84*.8,null)
  await click('audio')
  await snapshot('silêncio no link direto',0,null)
  await press('m')
  await snapshot('som no link direto',.84*.8,null)
  assert.deepEqual(errors,[])
  if(process.argv.includes('--write'))writeFileSync('metrics/audio-ui.json',JSON.stringify(report,null,2)+'\n')
}finally{await browser?.close();app.closeAllConnections();app.close()}
