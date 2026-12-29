import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {gzipSync} from 'node:zlib'
import {readFileSync,writeFileSync} from 'node:fs'

export const digest=bytes=>createHash('sha256').update(bytes).digest('hex')
export const mean=values=>values.reduce((sum,v)=>sum+v,0)/values.length
export function distribution(values){
  const sorted=values.slice().sort((a,b)=>a-b)
  assert.ok(sorted.length>0 && sorted.every(Number.isFinite),'Amostra vazia ou não finita')
  const percentile=f=>sorted[Math.max(0,Math.ceil(f*sorted.length)-1)]
  return {min:sorted[0],mean:mean(values),p50:percentile(.5),p95:percentile(.95),p99:percentile(.99),max:sorted.at(-1)}
}

export const methodology={
  meanFps:'1000 × n / soma dos n intervalos entre apresentações consecutivas observadas por requestAnimationFrame, em ms.',
  onePercentLowFps:'1000 / média dos ceil(n × 0,01) maiores intervalos em ms.',
  scope:'Mudança do contador de frames da aplicação em duas observações consecutivas. A demora de um quadro parado é incluída no intervalo seguinte. Não há espera sintética, controle remoto do relógio ou avanço artificial do jogo.',
  renderer:'renderer.info.render na cena completa, somando passes de renderização, sombras, geometria instanciada e pós-processamento. São triângulos submetidos por quadro, não o número de triângulos únicos do mapa.',
  timing:'Tempo de apresentação observado no navegador, incluindo a espera por VSync. Não representa duração isolada da GPU nem o pico teórico de quadros.',
  capture:'O conjunto completo inclui a sobrecarga das capturas do Playwright. A janela pré-definida de 320–600 m exclui capturas e mudanças de qualidade por projeto.'
}
export function summarize(frames){
  if(frames.length<2)throw Error('Menos de dois quadros medidos')
  const intervals=frames.map(f=>f.ms)
  const total=intervals.reduce((a,b)=>a+b,0)
  const nLow=Math.ceil(intervals.length*.01)
  const tail=intervals.slice().sort((a,b)=>b-a).slice(0,nLow)
  return {intervals:frames.length,durationMs:total,meanFps:frames.length*1000/total,
    onePercentLowFps:1000/mean(tail),onePercentSamples:nLow,frameTimeMs:distribution(intervals),
    drawCalls:distribution(frames.map(f=>f.calls)),activeTriangles:distribution(frames.map(f=>f.triangles)),
    speedKmh:distribution(frames.map(f=>f.speed*3.6)),absoluteLeanRad:distribution(frames.map(f=>Math.abs(f.lean))),
    framesAbove33ms:intervals.filter(d=>d>33.34).length,framesAbove50ms:intervals.filter(d=>d>50).length}
}
export function performanceReport(frames,metadata,rawPath){
  const header=Object.keys(frames[0])
  const csv=[header.join(','),...frames.map(f=>header.map(k=>f[k]).join(','))].join('\n')+'\n'
  const file=gzipSync(csv,{level:9})
  writeFileSync(rawPath,file)
  const clean=frames.filter(f=>f.s>=320&&f.s<=600)
  return {...metadata,methodology,allTimedFrames:summarize(frames),withoutScreenshots:summarize(clean),
    raw:{file:rawPath,sha256:digest(file),columns:header}}
}

// Count primitives from the binary's GLTF JSON, independent of app telemetry,
// including references to the same mesh through more than one active node.
export function inspectGLB(filename){
  const data=readFileSync(filename)
  assert.equal(data.toString('ascii',0,4),'glTF')
  assert.equal(data.readUInt32LE(4),2)
  assert.equal(data.readUInt32LE(8),data.length)
  assert.equal(data.toString('ascii',16,20),'JSON')
  const doc=JSON.parse(data.toString('utf8',20,20+data.readUInt32LE(12)))
  const access=n=>doc.accessors[n].count
  const meshCount=doc.meshes.map(mesh=>mesh.primitives.reduce((total,p)=>{
    const n=access(p.indices??p.attributes.POSITION)
    switch(p.mode??4){
      case 4:return total+Math.floor(n/3)
      case 5:case 6:return total+Math.max(0,n-2)
      default:return total
    }
  },0))
  let nodes=0
  const walk=(i,visited=new Set())=>{
    assert.ok(!visited.has(i),'Ciclo GLTF')
    visited.add(i)
    const node=doc.nodes[i]
    const attrs=node.extensions?.EXT_mesh_gpu_instancing?.attributes
    const times=attrs?access(Object.values(attrs)[0]):1
    if(node.mesh!==undefined)nodes++
    const count=node.mesh===undefined?0:meshCount[node.mesh]*times
    const total=count+(node.children??[]).reduce((a,c)=>a+walk(c,visited),0)
    visited.delete(i)
    return total
  }
  const triangles=doc.scenes[doc.scene??0].nodes.reduce((sum,i)=>sum+walk(i),0)
  return {filename,bytes:data.length,sha256:digest(data),triangles,
    uniqueMeshTriangles:meshCount.reduce((a,b)=>a+b,0),nodes,meshes:doc.meshes.length,
    materials:doc.materials?.length??0,textures:doc.textures?.length??0,extensions:doc.extensionsUsed??[]}
}
