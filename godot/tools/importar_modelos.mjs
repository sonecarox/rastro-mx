/** Conversão local. Lê a distribuição web vizinha, preserva os nomes e as texturas.
 * Godot usa glTF básico. As normais quantizadas passam a float antes da importação.
 */
import fs from 'node:fs'
import path from 'node:path'
import {fileURLToPath} from 'node:url'
import {MeshoptDecoder} from '../../web/node_modules/three/examples/jsm/libs/meshopt_decoder.module.js'
const base=path.dirname(fileURLToPath(import.meta.url))
const source=path.join(base,'../../web/public/assets/tripo')
const out=path.join(base,'../projeto/assets/tripo')
await MeshoptDecoder.ready
for (const name of fs.readdirSync(source).filter(n=>n.endsWith('.glb'))) {
 const file=fs.readFileSync(path.join(source,name))
 const len=file.readUInt32LE(12)
 const doc=JSON.parse(file.subarray(20,20+len).toString('utf8'))
 const binary=file.subarray(28+len)
 const blocks=[]
 let offset=0
 for(const [i,v] of doc.bufferViews.entries()){
    const spec=v.extensions?.EXT_meshopt_compression
    let buffer=binary.subarray(v.byteOffset,v.byteOffset+v.byteLength)
    if(spec){
      const {byteOffset,byteLength,count,byteStride,mode,filter}=spec
      buffer=Buffer.alloc(byteStride*count)
      MeshoptDecoder.decodeGltfBuffer(buffer,count,byteStride,binary.subarray(byteOffset,byteOffset+byteLength),mode,filter)
      delete v.extensions
      const accessor=doc.accessors.find(a=>a.bufferView===i)
      if(accessor.normalized){
        if(accessor.componentType!==5120||accessor.type!=='VEC3')throw Error('Formato imprevisto')
        const f=Buffer.alloc(count*12)
        for(let j=0;j<count;j++)for(let k=0;k<3;k++)f.writeFloatLE(Math.max(-1,buffer.readInt8(j*byteStride+k)/127),12*j+k*4)
        buffer=f
        v.byteStride=12
        for (const a of doc.accessors.filter(a=>a.bufferView===i)) {
          if(a.componentType!==5120 || !a.normalized || a.type!=='VEC3')throw Error('Normal incompatível')
          a.byteOffset=(a.byteOffset??0)/byteStride*12
          a.componentType=5126
          delete a.normalized
          if(a.byteOffset%12 || a.byteOffset + a.count*12>f.length)throw Error('Normal fora do intervalo')
        }
      }
    }
    v.buffer=0; v.byteOffset=offset; v.byteLength=buffer.length
    const pad=(4-buffer.length%4)%4
    blocks.push(buffer,Buffer.alloc(pad))
    offset+=buffer.length+pad
 }
 delete doc.extensionsRequired
 delete doc.extensionsUsed
 doc.buffers=[{byteLength:offset}]
 let json=Buffer.from(JSON.stringify(doc),'utf8')
 json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)])
 const head=Buffer.alloc(20), bin=Buffer.alloc(8)
 head.write('glTF'); head.writeUInt32LE(2,4); head.writeUInt32LE(28+json.length+offset,8)
 head.writeUInt32LE(json.length,12); head.write('JSON',16)
 bin.writeUInt32LE(offset); bin.write('BIN',4)
 fs.writeFileSync(path.join(out,name),Buffer.concat([head,json,bin,...blocks]))
 console.log(name,doc.nodes.length,'nós',doc.meshes.length,'malhas')
}
