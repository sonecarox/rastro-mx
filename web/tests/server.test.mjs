import assert from 'node:assert/strict'
import {test} from 'node:test'
import {once} from 'node:events'
import {request} from 'node:http'
import {readFile} from 'node:fs/promises'
import {localServer} from '../tools/serve.mjs'

test('The production launcher serves only the dist tree and honors MIME, HEAD, ETags and a base path',async()=>{
  const server=localServer({base:'/mx/'})
  server.listen(0,'127.0.0.1')
  await once(server,'listening')
  const url='http://127.0.0.1:'+server.address().port
  try{
    const html=await fetch(url+'/mx/?mode=compare')
    assert.equal(html.status,200);assert.match(html.headers.get('content-type'),/text\/html/)
    assert.equal(await html.text(),await readFile('dist/index.html','utf8'))
    const head=await fetch(url+'/mx/assets/astra-control/bike.glb',{method:'HEAD'})
    assert.equal(head.headers.get('content-type'),'model/gltf-binary')
    assert.equal((await head.arrayBuffer()).byteLength,0)
    for(const [file,type] of [['serra-da-neblina.mp3','audio/mpeg'],['mid.wav','audio/wav']]){
      const sound=await fetch(url+'/mx/audio/'+file)
      assert.equal(sound.status,200)
      assert.equal(sound.headers.get('content-type'),type)
      assert.deepEqual(Buffer.from(await sound.arrayBuffer()),await readFile('dist/audio/'+file))
    }
    assert.equal((await fetch(url+'/mx/',{headers:{'If-None-Match':html.headers.get('etag')}})).status,304)
    assert.equal((await fetch(url+'/mx/',{method:'POST'})).status,405)
    for(const path of ['/mx/%','/mx/../.work/catalog.json','/mx/%2e%2e%2fpackage.json','/mx/.work','/mx/missing','/mx/%5c%5chost','/','/mx/index.html%00']){
      const response=await fetch(url+path)
      assert.ok([400,403,404].includes(response.status),path)
    }
    await new Promise((resolve,reject)=>{
      request(url+'/mx/',{headers:{host:'other.example'}},r=>{
        r.resume()
        if(r.statusCode===403)resolve()
        else reject(Error('Untrusted host'))
      }).on('error',reject).end()
    })
  }finally{
    server.closeAllConnections()
    server.close()
  }
})
