import './style.css'
import { DefaultLoadingManager } from 'three'
import { loadLibrary } from './assets'
import { Music } from './music'
import { getPref, setPref } from './race'

const dom=document.getElementById('game')!
const boot=document.getElementById('boot')!
const line=boot.querySelector('i')!
const status=boot.querySelector('span')!
const params=new URLSearchParams(location.search)
const qa=params.get('qa')==='1'
const compare=params.get('mode')==='compare'

function renderError(error:unknown){
  console.error(error)
  boot.hidden=false
  status.textContent='Não foi possível iniciar. Confira o WebGL 2 e os arquivos do jogo.'
  if(!boot.querySelector('button')){
    const retry=document.createElement('button')
    retry.textContent='Tentar de novo';retry.onclick=()=>location.reload()
    boot.firstElementChild!.appendChild(retry)
  }
}
async function start(){
  if(compare)status.textContent='Preparando o estúdio'
  let progress=.14
  DefaultLoadingManager.onProgress=(_,n,total)=>{
    progress=Math.min(.96,Math.max(progress,n/(total+2)))
    line.style.width=progress*100+'%'
  }
  const assets=loadLibrary(compare)
  if(compare){
    const {mountCompare}=await import('./compare')
    const url=new URL(location.href)
    url.searchParams.delete('mode')
    const music=new Music('compare',getPref('rastro-mx:audio')==='off')
    const viewer=mountCompare(await assets,()=>location.replace(url),music,()=>{
      music.update('compare',!music.muted)
      setPref('rastro-mx:audio',music.muted?'off':'on')
    })
    if(qa) Object.assign(window,{__mxQA:{read:()=>({phase:'compare'}),viewer:viewer.snapshot}})
  }else{
    const {startGame}=await import('./game')
    await startGame(dom,await assets,qa)
  }
  line.style.width='100%'
  boot.hidden=true
}
start().catch(renderError)
