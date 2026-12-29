// Run node src/forest/check-studio.mjs [--write] [metres | metres_angle ...]
// This loads the same GLBs and transforms used by the race. On Windows the
// hidden desktop wrapper runs before a single, headless Chromium is launched.
import { ensureHidden, openBrowser } from '../../tests/qa-browser.mjs'
import { build } from 'vite'
import assert from 'node:assert/strict'
import { readFileSync, existsSync, writeFileSync, mkdirSync } from 'node:fs'
import { createHash } from 'node:crypto'

ensureHidden()
const names=['pine','fern','rock','log','gate']
const file=name=>'public/assets/tripo/'+name+'.glb'
const available=names.filter(name=>existsSync(file(name)))
const write=process.argv.includes('--write')
if(write)assert.deepEqual(available,names,'Todos os GLBs são obrigatórios para a auditoria final.')
const captures=process.argv.slice(2).filter(s=>!s.startsWith('--'))
if(captures.length)mkdirSync('src/forest/qa',{recursive:true})
const result=await build({
  configFile:false,logLevel:'error',build:{write:false,target:'es2022',
    lib:{entry:'src/forest/check-studio-page.js',name:'forestCheck',formats:['iife']},
    rollupOptions:{output:{inlineDynamicImports:true}}}
})
const script=[result].flat().flatMap(r=>r.output).find(o=>o.type==='chunk').code
const browser=await openBrowser()
try{
  const page=await browser.newPage({viewport:{width:1440,height:810},deviceScaleFactor:1})
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',message=>{
    if(message.type()==='error')errors.push(message.text())
    else console.log(message.text())
  })
  await page.route('**/*',route=>{
    const url=new URL(route.request().url())
    if(url.hostname!=='self.invalid')return route.abort()
    const path=url.pathname
    if(path==='/')return route.fulfill({contentType:'text/html',body:'<!doctype html><body style="margin:0"></body>'})
    if(!/^\/(?:assets\/tripo|textures|forest)\/[\w.-]+\.(glb|jpg|hdr|webp)$/.test(path))return route.abort()
    return route.fulfill({path:'public'+path})
  })
  await page.goto('http://self.invalid/')
  await page.addScriptTag({content:script})
  const audit=await page.evaluate(({available,draw})=>window.inspectForest(available,draw),{available,draw:captures.length>0})
  for(const key of available){
    const bytes=readFileSync(file(key))
    Object.assign(audit.assets[key],{bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex')})
  }
  console.log(JSON.stringify(audit,null,2))
  for(const name of captures){
    assert.match(name,/^(?:menu|\d+)(?:_-?\d+){0,2}$/)
    const [metres,angle=0,pitch=-10]=name.split('_').map(Number)
    const response=await page.evaluate(args=>window.drawForest(...args),[name.startsWith('menu')?'menu':metres,angle,pitch])
    assert.equal(response,0)
    await page.screenshot({path:'src/forest/qa/'+name+'.jpg',quality:92})
  }
  assert.deepEqual(errors,[])
  if(write){
    for(const item of Object.values(audit.assets)){
      assert.ok(item.instances>0&&item.triangles>0&&item.roadIntrusions===0&&item.floating===0&&item.buried===0)
    }
    assert.equal(audit.assets.gate.instances,audit.checkpoints)
    assert.ok(audit.assets.log.highestEndM<=0)
    for(const gate of audit.assets.gate.openings){
      assert.ok(gate.testedColumns===29&&gate.overheadM>2.25&&gate.centerM>3.5)
    }
    writeFileSync('metrics/forest.json',JSON.stringify(audit,null,2)+'\n')
  }
}finally{await browser.close()}
