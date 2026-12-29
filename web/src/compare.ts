import {
  Box3, DoubleSide, Group, Mesh, MeshStandardMaterial, ShaderMaterial, type BufferGeometry,
  PerspectiveCamera, Scene, Vector3, WebGLRenderer, type Material,
} from 'three'
import { meshes, type Library } from './assets'
import type { BenchmarkRow } from './contracts'
import type { Music } from './music'
import { icon } from './ui/icons'
import { studioLights } from './weather/studio'
import { aimHeight, lens, orbitFit } from './orbit'
import wordmark from './ui/logo.svg'
import './compare.css'

const number=(n:number,places=0)=>n.toLocaleString('pt-BR',{maximumFractionDigits:places})
const timing=(n:number)=>n<1000?number(n,2)+' ms':number(n/1000,3)+' s'
const text=(x:string)=>x.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const symbols={
  back:'<path d="M20 12H4m7-7-7 7 7 7"/>',
  orbit:'<ellipse cx="12" cy="12" rx="10" ry="5" transform="rotate(-27 12 12)"/><circle cx="12" cy="12" r="2.5"/><path d="m18 9 1-4 4 1"/>',
  pause:'<path d="M8 4v16M16 4v16" stroke-width="4"/>',
  play:'<path d="M6 4 20 12 6 20z" fill="currentColor"/>',
  wire:'<path d="m12 2 9 5v10l-9 5-9-5V7zM3 7l9 5 9-5m-9 5v10M3 17 12 2l9 15z"/>',
  reset:'<path d="M4 5v6h6M4 11a8 8 0 1 1 2 7"/>',
  plus:'<path d="M4 12h16M12 4v16"/>',minus:'<path d="M4 12h16"/>',
  notes:'<path d="M4 3h16v18H4zM8 8h8M8 12h8M8 16h5"/>',
  lock:'<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 14v3"/>',
  close:'<path d="m5 5 14 14M5 19 19 5"/>',
  photo:'<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="m3 17 5-4 3 3 5-6 5 5"/>'
}
const svg=(k:keyof typeof symbols)=>'<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">'+symbols[k]+'</svg>'
const button=(id:string,label:string,icon:keyof typeof symbols,compact=false)=>'<button type="button" data-action="'+id+'" title="'+label+'" aria-label="'+label+'">'+svg(icon)+(compact?'':'<span>'+label+'</span>')+'</button>'

function panel(key:'tripo'|'native',m:BenchmarkRow,group?:Group) {
  const local=key==='native'
  const field=(prop:'credits'|'elapsedMs'|'triangles'|'bytes'|'costUSD',value:string)=>
    '<b data-field="'+key+'.'+prop+'" data-value="'+(m[prop]??'')+'">'+(m[prop]==null?'—':value)+'</b>'
  const time=m.elapsedMs!=null?timing(m.elapsedMs):''
  const cost=m.costUSD!=null?'US$ '+number(m.costUSD,5):''
  const p2=m.available&&m.model.startsWith('Nexus-v2.0')
  const title=local?'Astra 6.3':p2?'Tripo P2.0':m.available?'Tripo '+text(m.model.replace(/^tripo\s*/i,'')):'Tripo Studio'
  const src=local?'Controle nativo':'Studio MCP'
  return `<article class="lab-col">
    <div class="lab-id"><span>${local?'03':'02'} / ${src}</span>${svg('wire')}</div>
    <h2>${title}${p2?'<small>'+text(m.model)+'</small>':''}</h2>
    <div class="lab-figs">
      <div>${field('credits',number(m.credits??0))}<span>Créditos</span></div>
      <div>${field('elapsedMs',time)}<span>${local?'Build local':'Produção'}</span></div>
      <div>${field('triangles',number(m.triangles??0))}<span>Triângulos</span></div>
    </div>
    <div class="lab-view${group?'':' is-empty'}" data-view="${key}" tabindex="0" aria-label="${title}. Arraste para girar e use a roda do mouse para aproximar.">
      ${group?'':`<div class="lab-absent">${svg('lock')}<strong>${m.available?'Arquivo ausente':'Sem geração'}</strong><span>${m.available?'Recarregue a página para tentar baixar o GLB novamente.':text(m.notes)}</span></div>`}
    </div>
    <div class="lab-bytes"><span>${group&&m.url?'<a href="'+text(m.url)+'" download="rastro-mx-'+key+'.glb">GLB ↓</a>':'GLB'} &nbsp; ${field('bytes',number((m.bytes??0)/1000000,3)+' MB')}</span><span class="lab-money">Custo ${field('costUSD',cost)}</span></div>
  </article>`
}

function analyze(root?:Group) {
  if(!root)return ['—','—','—','—']
  const size=new Box3().setFromObject(root,true).getSize(new Vector3())
  const parts=new Set<string>(),textures=new Set<string>()
  let count=0
  meshes(root,(m)=>{
    count++
    for(const mtl of Array.isArray(m.material)?m.material:[m.material]){
      const mat=mtl as MeshStandardMaterial
      if(mat.isMeshStandardMaterial){
        parts.add(mat.uuid)
        if(mat.map)textures.add('cor')
        if(mat.normalMap)textures.add('normais')
        if(mat.roughnessMap)textures.add('rugosidade')
        if(mat.metalnessMap)textures.add('metal')
      }
    }
  })
  return [count+' malhas · '+parts.size+' materiais',Array.from(textures).join(', ')||'Materiais sem mapas',
    [size.z,size.y,size.x].map(n=>number(n,3)).join(' × ')+' m',
    root.getObjectByName('steering')?'Esterço, suspensão e rodas articulados':'Geometria importada · veja a malha']
}

export function mountCompare(assets:Library,back:()=>void,music:Music,toggleAudio:()=>void) {
  const {data,models,native}=assets
  document.title='Rastro MX · Comparação 3D'
  const root=document.createElement('section')
  root.className='lab'
  root.setAttribute('aria-label','Comparador de motos em 3D')
  const modelA=models.bike,modelB=native??undefined
  const [a,b]=[analyze(modelA),analyze(modelB)]
  const rows=['Geometria','Texturas PBR','Comprimento × altura × largura','Mecânica'].map((name,i)=>
    `<tr><th>${name}</th><td>${a[i]}</td><td>${b[i]}</td></tr>`).join('')
  const measured=data.native.reviewedBuildMs
  const td=(v:number|null|undefined,fn=(x:number)=>number(x))=>v==null?'—':fn(v)
  const detail=modelA&&modelB&&modelA.getObjectByName('studio_assembly')
    ? '<tr><th>Detalhes mecânicos</th><td>Pinça traseira e cubo unidos. A corrente limita o curso visual da balança.</td><td>Raios cruzados e discos perfurados. A mola traseira acompanha o movimento da balança.</td></tr>'
    :''
  const stats=[
    ['Triângulos do GLB',td(data.tripo.triangles),td(data.native.triangles)],
    ['Tempo medido',td(data.tripo.elapsedMs,timing),td(data.native.elapsedMs,timing)],
    ['Créditos do Studio',td(data.tripo.credits),td(data.native.credits)],
    ['Custo em moeda',td(data.tripo.costUSD,x=>'US$ '+number(x,5)),td(data.native.costUSD,x=>'US$ '+number(x,5))]
  ].map(([name,left,right])=>`<tr><th>${name}</th><td>${left}</td><td>${right}</td></tr>`).join('')
  root.innerHTML=`
   <header class="lab-top"><div>${button('back','Voltar','back')}<img src="${wordmark}" alt="Rastro MX"></div>
    <span>Oficina <i></i> MX 250 &nbsp; / &nbsp; Nº 27</span>
    <div class="lab-tools">
      <button type="button" data-action="audio"></button>
      <label class="lab-music" title="Volume da música">
        ${icon('music')}<input type="range" data-music min="0" max="100" step="1" aria-label="Volume da música">
        <span data-music-value></span>
      </label>
      ${button('notes','Ficha técnica','notes')}
    </div></header>
   <div class="lab-main">
    <div class="lab-head"><h1>Comparação <em>3D</em></h1>
      <p>${svg('orbit')} Câmera e luz sincronizadas</p>
    </div>
    <div class="lab-grid">
      <article class="lab-col">
        <div class="lab-id"><span>01 / Referência</span>${svg('photo')}</div>
        <h2>The Picture</h2>
        <div class="lab-figs lab-source"><div><b>${text(data.reference.source)}</b><span>Origem</span></div>
          <div><b>${data.reference.costUSD==null?'Não informado':'US$ '+number(data.reference.costUSD,4)}</b><span>Custo</span></div></div>
        <div class="lab-view lab-ref"><img alt="Foto de referência da moto 27" src="${data.reference.url}"></div>
        <div class="lab-bytes"><a href="${data.reference.url}" download="reference.png">Baixar imagem ↓</a><a href="${data.reference.prompt}" download="prompt.txt">Prompt ↓</a></div>
      </article>
      ${panel('tripo',data.tripo,modelA)}
      ${panel('native',data.native,modelB)}
    </div>
    <div class="lab-controls">
      <div>${button('orbit','Pausar giro','pause')}${button('wire','Malha','wire')}</div>
      <div>${button('minus','Afastar','minus',true)}<output aria-label="Ampliação">100%</output>${button('plus','Aproximar','plus',true)}${button('reset','Restaurar vista','reset',true)}</div>
    </div>
    <footer class="lab-foot"><span>${modelA&&modelB?'Mesma imagem, câmera e iluminação. O Tripo recebeu só a imagem. A versão nativa usou também o texto.':'Vista de referência e modelo nativo. A comparação aguarda o arquivo do Studio.'}</span><span>Arraste para girar · Use a roda para aproximar</span></footer>
   </div>
   <dialog aria-label="Ficha técnica"><div class="lab-dialog-title"><h2>Ficha técnica</h2>${button('close','Fechar','close',true)}</div>
    <table><thead><tr><th>MX 250</th><th>Tripo Studio</th><th>Astra 6.3</th></tr></thead><tbody>${rows}${detail}${stats}</tbody></table>
    ${data.tripo.generationMs?`<p><b>Tripo ${text(data.tripo.model)}</b> · ${td(data.tripo.generationMs,timing)} para gerar ${td(data.tripo.rawTriangles)} triângulos e ${td(data.tripo.segmentationMs,timing)} para separar as peças. A exportação do arquivo final levou ${td(data.tripo.exportMs,timing)} à parte.</p>`:''}
    <p><b>Astra 6.3</b> é o nome da versão nativa nesta comparação. ${text(data.native.notes)} ${measured?'O desenvolvimento e a revisão levaram '+timing(measured)+'.':''}</p>
    <p>${text(data.tripo.notes)}</p>
    <p>O tempo de execução local e o tempo de processamento do Studio medem etapas diferentes. O traço indica uma medição indisponível.</p>
    <a href="./metrics/comparison-benchmark.json" download>Baixar medições JSON ↓</a> · <a href="./metrics/tripo-asset-log.json" download>Registro do Studio ↓</a> · <a href="./licenses/creditos.txt" download>Créditos e licenças ↓</a>
   </dialog>`
  document.body.appendChild(root)
  const get=<T extends HTMLElement=HTMLElement>(s:string)=>root.querySelector<T>(s)!
  const action=(k:string)=>get<HTMLButtonElement>('[data-action="'+k+'"]')
  const dialog=get<HTMLDialogElement>('dialog')
  const renderer=new WebGLRenderer({antialias:true,powerPreference:'high-performance',alpha:true})
  renderer.setClearColor(0,0)
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.75))
  const scene=new Scene()
  const cleanupLight=studioLights(renderer,scene)
  // One transparent overlay spans both scissor rectangles. A solid Scene
  // background changes WebGL's global clear color on the following frame.
  scene.background=null
  renderer.autoClear=false
  const camera=new PerspectiveCamera(lens,1,.02,64)
  const fit=orbitFit([modelA,modelB])
  // Occlude hidden edges and anti-alias subpixel triangles. A GL line pass
  // draws all back edges too and becomes a silhouette on a 90k triangle bike.
  const wire=new ShaderMaterial({
    side:DoubleSide,toneMapped:false,
    vertexShader:`
      varying vec3 vNormal,vBary;
      void main(){
        int i=gl_VertexID%3;
        vBary=i==0?vec3(1.,0.,0.):i==1?vec3(0.,1.,0.):vec3(0.,0.,1.);
        vNormal=normalize(normalMatrix*normal);
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader:`
      varying vec3 vNormal,vBary;
      void main(){
        vec3 n=normalize(vNormal);
        if(!gl_FrontFacing)n*=-1.;
        vec3 fw=max(fwidth(vBary),vec3(.0001));
        vec3 d=vBary/fw;
        float px=min(d.x,min(d.y,d.z));
        float coverage=1.-smoothstep(.03,.64,px);
        float fade=1.-smoothstep(.12,1.55,max(fw.x,max(fw.y,fw.z)));
        vec3 base=vec3(.56,.72,.75)*(.42+.49*max(0.,dot(n,normalize(vec3(.32,.69,.67))))+.09*n.z);
        vec3 edge=vec3(.009,.021,.029);
        gl_FragColor=vec4(mix(base,edge,coverage*(.38+.62*fade)),1.);
        #include <colorspace_fragment>
      }`
  })
  const originals=new Map<Mesh,{material:Material|Material[];geometry:BufferGeometry}>()
  const overlay=new Map<BufferGeometry,BufferGeometry>()
  const hosts=[{model:modelA?.clone(),el:get('[data-view="tripo"]')},{model:modelB?.clone(),el:get('[data-view="native"]')}]
  for(const {model} of hosts)if(model){
    meshes(model,m=>{originals.set(m,{material:m.material,geometry:m.geometry})})
    scene.add(model)
  }
  const canvas=renderer.domElement
  canvas.className='lab-canvas'
  canvas.setAttribute('aria-hidden','true')
  root.appendChild(canvas)
  const event=new AbortController()
  const opts={signal:event.signal}
  music.bind(root,event.signal)
  const soundButton=action('audio')
  const syncAudio=()=>{
    const hint=music.muted?'Ativar áudio':'Silenciar áudio'
    soundButton.title=hint+' (M)'
    soundButton.setAttribute('aria-label',hint)
    soundButton.setAttribute('aria-pressed',String(!music.muted))
    soundButton.innerHTML=icon(music.muted?'muted':'sound')
  }
  soundButton.onclick=toggleAudio
  music.addEventListener('change',syncAudio,opts)
  syncAudio()
  const home={yaw:.34,pitch:.047,zoom:1}
  const state={playing:!matchMedia('(prefers-reduced-motion: reduce)').matches,wireframe:false,...home}
  let dirty=true,last=performance.now(),closed=false
  function refresh(){
    const orbit=action('orbit')
    const label=state.playing?'Pausar giro':'Girar'
    orbit.innerHTML=svg(state.playing?'pause':'play')+'<span>'+label+'</span>'
    orbit.title=label;orbit.setAttribute('aria-label',label)
    action('wire').setAttribute('aria-pressed',String(state.wireframe))
    get('output').textContent=number(100*state.zoom)+'%'
    dirty=true
  }
  function setZoom(z:number){state.zoom=Math.max(.63,Math.min(3,z));refresh()}
  function toggleWire(){
    state.wireframe=!state.wireframe
    for(const [m,{material,geometry}] of originals){
      if(state.wireframe){
        if(!overlay.has(geometry))overlay.set(geometry,geometry.index?geometry.toNonIndexed():geometry.clone())
        m.geometry=overlay.get(geometry)!
        m.material=wire
      }else{
        m.geometry=geometry
        m.material=material
      }
    }
    refresh()
  }
  function turn(dx:number,dy:number){
    state.playing=false;state.yaw-=dx*.009;state.pitch=Math.min(1.43,Math.max(-.055,state.pitch+dy*.007))
    refresh()
  }
  function reset(){Object.assign(state,home,{playing:false});refresh()}
  function play(){state.playing=!state.playing;refresh()}
  action('orbit').onclick=play
  action('wire').onclick=toggleWire
  action('back').onclick=back
  action('notes').onclick=()=>dialog.showModal()
  action('close').onclick=()=>dialog.close()
  action('reset').onclick=reset
  action('minus').onclick=()=>setZoom(state.zoom/1.18)
  action('plus').onclick=()=>setZoom(state.zoom*1.18)
  for(const {el} of hosts) {
    const drag=new Map<number,{x:number;y:number}>()
    el.addEventListener('pointerdown',e=>{
      el.setPointerCapture(e.pointerId)
      drag.set(e.pointerId,{x:e.clientX,y:e.clientY});state.playing=false;refresh()
    },opts)
    el.addEventListener('pointermove',e=>{
      const p=drag.get(e.pointerId)
      if(!p)return
      const q=Array.from(drag.values()).find(o=>o!==p)
      if(q)setZoom(state.zoom*Math.hypot(e.clientX-q.x,e.clientY-q.y)/Math.max(1,Math.hypot(p.x-q.x,p.y-q.y)))
      else turn(e.clientX-p.x,e.clientY-p.y)
      p.x=e.clientX;p.y=e.clientY
    },opts)
    el.addEventListener('lostpointercapture',e=>drag.delete(e.pointerId),opts)
    el.addEventListener('wheel',e=>{e.preventDefault();setZoom(state.zoom*Math.exp(-.0011*e.deltaY))},{...opts,passive:false})
    el.addEventListener('dblclick',reset,opts)
  }
  document.addEventListener('keydown',e=>{
    // While the sheet is open, leave native dialog shortcuts to the browser.
    // A race underneath the studio must not consume Escape as a pause command.
    if(dialog.open){e.stopPropagation();return}
    if(e.ctrlKey||e.altKey||e.metaKey)return
    if(e.code==='KeyM'){
      e.preventDefault();e.stopPropagation()
      if(!e.repeat)toggleAudio()
      return
    }
    if(e.target instanceof HTMLInputElement&&e.code!=='Escape')return
    if(e.repeat&&['Escape','Space','KeyW'].includes(e.code)){
      e.preventDefault();e.stopPropagation();return
    }
    if(e.code==='Escape')back()
    else if(e.code==='Space'&&!(e.target instanceof HTMLButtonElement))play()
    else if(e.code==='KeyW')toggleWire()
    else if(e.code==='ArrowLeft')turn(-10,0)
    else if(e.code==='ArrowRight')turn(10,0)
    else if(e.code==='ArrowUp')turn(0,10)
    else if(e.code==='ArrowDown')turn(0,-10)
    else if(e.code==='Equal'||e.code==='NumpadAdd')setZoom(state.zoom*1.12)
    else if(e.code==='Minus'||e.code==='NumpadSubtract')setZoom(state.zoom/1.12)
    else return
    e.preventDefault();e.stopPropagation()
  },{...opts,capture:true})
  function size(){renderer.setSize(innerWidth,innerHeight,false);dirty=true}
  window.addEventListener('resize',size,opts)
  root.addEventListener('scroll',()=>{dirty=true},opts)
  const observer=new ResizeObserver(()=>{dirty=true})
  for(const {el} of hosts)observer.observe(el)
  size();refresh()
  function draw(now:number){
    if(closed)return
    const delta=Math.max(0,Math.min(.075,(now-last)/1000));last=now
    if(!dirty&&!state.playing)return
    if(state.playing)state.yaw+=delta*.265
    dirty=false
    renderer.setScissorTest(false)
    renderer.setClearColor(0,0)
    renderer.clear()
    renderer.setScissorTest(true)
    for(const item of hosts){
      if(!item.model)continue
      const box=item.el.getBoundingClientRect()
      const w=Math.ceil(box.width),h=Math.ceil(box.height),x=Math.floor(box.x),y=innerHeight-Math.ceil(box.bottom)
      if(w<1||h<1||y>=innerHeight||y+h<0)continue
      for(const {model} of hosts)if(model)model.visible=model===item.model
      camera.aspect=w/h
      const distance=fit(camera.aspect,state.pitch)
      camera.zoom=state.zoom
      const radius=Math.cos(state.pitch)*distance
      camera.position.set(radius*Math.cos(state.yaw),aimHeight+distance*Math.sin(state.pitch),-radius*Math.sin(state.yaw))
      camera.lookAt(0,aimHeight,0)
      camera.updateProjectionMatrix()
      renderer.setViewport(x,y,w,h)
      renderer.setScissor(x,y,w,h)
      renderer.render(scene,camera)
    }
    renderer.setScissorTest(false)
  }
  draw(last);renderer.setAnimationLoop(draw)
  return {snapshot:()=>({...state}),dispose(){
    closed=true
    renderer.setAnimationLoop(null)
    observer.disconnect();event.abort()
    if(dialog.open)dialog.close()
    cleanupLight()
    for(const g of overlay.values())g.dispose()
    wire.dispose()
    renderer.dispose();renderer.forceContextLoss()
    root.remove()
  }}
}
