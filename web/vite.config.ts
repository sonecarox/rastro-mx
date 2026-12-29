import { defineConfig } from 'vite'
import { createHash } from 'node:crypto'
import { copyFileSync, mkdirSync } from 'node:fs'
import { resolve } from 'node:path'
export default defineConfig({
  base: './',
  resolve:{dedupe:['three']},
  optimizeDeps:{include:['three','three/examples/jsm/libs/meshopt_decoder.module.js','three/examples/jsm/loaders/GLTFLoader.js','three/addons/geometries/RoundedBoxGeometry.js','three/addons/loaders/HDRLoader.js','three/addons/utils/BufferGeometryUtils.js','@dimforge/rapier3d-compat']},
  server:{host: '127.0.0.1',fs:{deny:['.env','.env.*','*.{crt,pem}','**/.git/**','**/.work/**','**/.agents/**']}},
  build:{target:'es2022', chunkSizeWarningLimit: 950},
  plugins:[{
    // The compat package embeds the same module as base64 for Node/browser
    // portability. Deliver it byte-for-byte as streamable WASM in production.
    name: 'rapier-streaming',
    apply: 'build',
    enforce: 'pre',
    transform(code,id) {
      if(!id.replaceAll('\\','/').endsWith('/@dimforge/rapier3d-compat/dist/rapier.mjs'))return
      const match=/module_or_path:\w+\.toByteArray\("(AGFzb[A-Za-z0-9+/=]+)"\)\.buffer/.exec(code)
      if(!match) this.error('Unexpected Rapier package format. Check the pinned version.')
      const source=Buffer.from(match[1],'base64')
      if(!WebAssembly.validate(source))this.error('Invalid Rapier module')
      const hash=createHash('sha256').update(source).digest('hex').slice(0,12)
      const fileName='assets/rapier-'+hash+'.wasm'
      this.emitFile({type:'asset',fileName,source})
      return {code:code.replace(match[0],'module_or_path:"./'+fileName+'"'),map:null}
    }
  },{
    name: 'copy-benchmark-artifacts',
    writeBundle(options) {
      const published = {
        metrics:['comparison-benchmark.json','tripo-asset-log.json','native-run.json','texture-sources.json','asset-audit.json','forest.json'],
        comparison:['reference.png','prompt.txt']
      }
      for (const [folder,files] of Object.entries(published)) {
        const dir = resolve(options.dir || 'dist', folder)
        mkdirSync(dir,{recursive:true})
        for(const name of files)copyFileSync(resolve(folder,name),resolve(dir,name))
      }
    }
  }]
})
