import {chromium} from 'playwright'
import {existsSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
import {homedir} from 'node:os'
import {join} from 'node:path'
import {performance} from 'node:perf_hooks'

export const viewport={width:1920,height:1080}
export function ensureHidden(){
  if(process.platform!=='win32'||process.argv.includes('--hidden'))return
  const wrapper=join(homedir(),'.codex','sem_janela.py')
  if(!existsSync(wrapper))return // Playwright itself always uses headless mode.
  const result=spawnSync('python',[wrapper,'--limite','900',process.execPath,...process.argv.slice(1),'--hidden'],{stdio:'inherit',windowsHide:true})
  if(result.error)throw result.error
  process.exit(result.status??1)
}

export async function openBrowser(){
  const useChrome=process.argv.includes('--chrome')
  return chromium.launch({
    ...(useChrome?{channel:'chrome'}:{}),headless:true,
    args:['--mute-audio','--enable-gpu','--ignore-gpu-blocklist','--disable-background-timer-throttling',
      '--disable-backgrounding-occluded-windows','--disable-renderer-backgrounding','--no-first-run',
      ...(process.platform==='win32'?['--use-angle=d3d11']:[])],
  })
}
export async function makeContext(browser) {
  return browser.newContext({viewport,screen:viewport,deviceScaleFactor:1,locale:'pt-BR',colorScheme:'dark'})
}
export async function probe(page) {
  const start=performance.now()
  const metrics=await page.evaluate(async()=>{
    const canvas=document.createElement('canvas')
    canvas.width=1920;canvas.height=1080
    document.body.append(canvas)
    const gl=canvas.getContext('webgl2',{powerPreference:'high-performance'})
    if(!gl)throw Error('WebGL 2 não disponível')
    const ext=gl.getExtension('WEBGL_debug_renderer_info')
    const renderer=ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):null
    const vendor=ext?gl.getParameter(ext.UNMASKED_VENDOR_WEBGL):null
    const frames=[]
    const pixel=new Uint8Array(4)
    for(let i=0;i<90;i++){
      frames.push(await new Promise(requestAnimationFrame))
      gl.clearColor(.8,.25,.12,1)
      gl.clear(gl.COLOR_BUFFER_BIT)
    }
    gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,pixel)
    const out={vendor,renderer,version:gl.getParameter(gl.VERSION),resolution:[gl.drawingBufferWidth,gl.drawingBufferHeight],
      userAgent:navigator.userAgent,cpuThreads:navigator.hardwareConcurrency,visible:document.visibilityState,
      warmupFrameRate:(frames.length-1)*1000/(frames.at(-1)-frames[0]),probePixel:[...pixel]}
    gl.getExtension("WEBGL_lose_context")?.loseContext()
    canvas.remove()
    return out
  })
  return {...metrics,durationMs:performance.now()-start}
}
