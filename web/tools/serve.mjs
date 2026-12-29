// Dependency-free loopback server for the built edition, including subdirectory deployments.
import {createServer} from 'node:http'
import {createReadStream,realpathSync,statSync} from 'node:fs'
import {fileURLToPath,pathToFileURL} from 'node:url'
import {resolve,relative,isAbsolute,extname,sep} from 'node:path'
import {pipeline} from 'node:stream'
import {spawn} from 'node:child_process'

const types={
  '.html':'text/html; charset=utf-8','.css':'text/css; charset=utf-8',
  '.js':'text/javascript; charset=utf-8','.json':'application/json; charset=utf-8',
  '.txt':'text/plain; charset=utf-8','.glb':'model/gltf-binary','.wasm':'application/wasm',
  '.woff2':'font/woff2','.woff':'font/woff','.svg':'image/svg+xml','.hdr':'image/vnd.radiance',
  '.webp':'image/webp','.png':'image/png','.jpg':'image/jpeg','.jpeg':'image/jpeg',
  '.mp3':'audio/mpeg','.wav':'audio/wav'
}
export function localServer({dir=fileURLToPath(new URL('../dist/',import.meta.url)),base='/'}={}){
  const root=realpathSync(dir)
  if(!statSync(resolve(root,'index.html')).isFile())throw Error('Compile o projeto com npm run build.')
  if(!base.startsWith('/')||!base.endsWith('/'))throw Error('Invalid base path')
  return createServer((req,res)=>{
    const end=(status,reason)=>{res.writeHead(status,{'content-type':'text/plain; charset=utf-8'});res.end(reason)}
    res.setHeader('x-content-type-options','nosniff')
    res.setHeader('referrer-policy','no-referrer')
    res.setHeader('cross-origin-resource-policy','same-origin')
    if(!/^(?:127\.0\.0\.1|localhost)(?::\d{1,5})?$/.test(req.headers.host??''))return end(403,'Servidor local')
    if(!['GET','HEAD'].includes(req.method))return end(405,'Use GET ou HEAD')
    let path
    try{path=decodeURIComponent(new URL(req.url,'http://127.0.0.1/').pathname)}
    catch{return end(400,'Endereço inválido')}
    if(!path.startsWith(base))return end(404,'Arquivo ausente')
    const key=path.slice(base.length)||'index.html'
    if(key.split('/').some(s=>s.startsWith('.')||!s)||/[\x00-\x1f\\:]/.test(key))return end(400,'Endereço inválido')
    let file,info
    try{
      file=realpathSync(resolve(root,key))
      const rel=relative(root,file)
      if(isAbsolute(rel)||rel==='..'||rel.startsWith('..'+sep))return end(403,'Endereço inválido')
      info=statSync(file)
      if(!info.isFile()||!Object.hasOwn(types,extname(file)))return end(404,'Arquivo ausente')
    }catch{return end(404,'Arquivo ausente')}
    const etag='W/"'+info.size.toString(16)+'-'+Math.trunc(info.mtimeMs).toString(16)+'"'
    res.setHeader('cache-control',/-[\w-]{8,}\.(?:css|js|woff2|wasm)$/.test(key)?'public, max-age=31536000, immutable':'no-cache')
    res.setHeader('etag',etag)
    if(req.headers['if-none-match']===etag){res.writeHead(304);res.end();return}
    res.writeHead(200,{'content-type':types[extname(file)],'content-length':info.size})
    if(req.method==='HEAD'){res.end();return}
    pipeline(createReadStream(file),res,error=>{if(error&&!res.destroyed)res.destroy()})
  })
}
if(process.argv[1]&&pathToFileURL(resolve(process.argv[1])).href===import.meta.url){
  const port=Number(process.env.PORT??6273)
  if(!Number.isInteger(port)||port<1||port>65535)throw Error('Porta inválida')
  const server=localServer()
  const open=process.platform==='win32'&&process.argv.includes('--open')
  const ready=()=>{
    const root='http://127.0.0.1:'+server.address().port+'/'
    console.log('Rastro MX   '+root)
    console.log('Comparação  '+root+'?mode=compare')
    console.log('Para desligar o servidor, pressione Ctrl+C.')
    // Only the player-initiated Windows launcher opts into opening a browser.
    if(open){
      const browser=spawn('rundll32.exe',['url.dll,FileProtocolHandler',root],{windowsHide:true,stdio:'ignore'})
      browser.once('error',()=>console.log('Abra o primeiro endereço no navegador.'))
      browser.unref()
    }
  }
  server.on('error',e=>{
    if(open&&e.code==='EADDRINUSE')return server.listen(0,'127.0.0.1')
    console.error(e.code==='EADDRINUSE'?'A porta '+port+' está em uso. Confira o jogo já aberto ou mude PORT.':e.message)
    process.exitCode=1
  })
  server.once('listening',ready)
  server.listen(port,'127.0.0.1')
}
