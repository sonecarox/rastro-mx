import{n as e,r as t,t as n}from"./logo-11d39AEO.js";import{C as r,Ct as i,D as a,F,Fn as s,G,It as l,Nn as u,Pn as d,Pt as f,U,Ut as m,X,ct as g,er as _,gt as ee,lt,st,yt as re}from"./index-BEWKrUAC.js";var v=null,ie=0,y=.646,b=(e,t=0)=>e.toLocaleString(`pt-BR`,{maximumFractionDigits:t}),x=e=>e<1e3?b(e,2)+` ms`:b(e/1e3,3)+` s`,S=e=>e.replaceAll(`&`,`&amp;`).replaceAll(`<`,`&lt;`).replaceAll(`>`,`&gt;`).replaceAll(`"`,`&quot;`),C={back:`<path d="M20 12H4m7-7-7 7 7 7"/>`,orbit:`<ellipse cx="12" cy="12" rx="10" ry="5" transform="rotate(-27 12 12)"/><circle cx="12" cy="12" r="2.5"/><path d="m18 9 1-4 4 1"/>`,pause:`<path d="M8 4v16M16 4v16" stroke-width="4"/>`,play:`<path d="M6 4 20 12 6 20z" fill="currentColor"/>`,wire:`<path d="m12 2 9 5v10l-9 5-9-5V7zM3 7l9 5 9-5m-9 5v10M3 17 12 2l9 15z"/>`,reset:`<path d="M4 5v6h6M4 11a8 8 0 1 1 2 7"/>`,plus:`<path d="M4 12h16M12 4v16"/>`,minus:`<path d="M4 12h16"/>`,notes:`<path d="M4 3h16v18H4zM8 8h8M8 12h8M8 16h5"/>`,lock:`<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 14v3"/>`,close:`<path d="m5 5 14 14M5 19 19 5"/>`,photo:`<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="m3 17 5-4 3 3 5-6 5 5"/>`},w=e=>`<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">`+C[e]+`</svg>`,T=(e,t,n,r=!1)=>`<button type="button" data-action="`+e+`" title="`+t+`" aria-label="`+t+`">`+w(n)+(r?``:`<span>`+t+`</span>`)+`</button>`;function ae(e,t,n){let r=e===`native`,i=(n,r)=>`<b data-field="`+e+`.`+n+`" data-value="`+(t[n]??``)+`">`+(t[n]==null?`—`:r)+`</b>`,a=t.elapsedMs==null?``:x(t.elapsedMs),F=t.costUSD==null?``:`US$ `+b(t.costUSD,5),s=t.available&&t.model.startsWith(`Nexus-v2.0`),G=r?`Astra 6.3`:s?`Tripo P2.0`:t.available?`Tripo `+S(t.model.replace(/^tripo\s*/i,``)):`Tripo Studio`;return`<article class="lab-col">
    <div class="lab-id"><span>${r?`03`:`02`} / ${r?`Controle nativo`:`Studio MCP`}</span>${w(`wire`)}</div>
    <h2>${G}${s?`<small>`+S(t.model)+`</small>`:``}</h2>
    <div class="lab-figs">
      <div>${i(`credits`,b(t.credits??0))}<span>Créditos</span></div>
      <div>${i(`elapsedMs`,a)}<span>${r?`Build local`:`Produção`}</span></div>
      <div>${i(`triangles`,b(t.triangles??0))}<span>Triângulos</span></div>
    </div>
    <div class="lab-view${n?``:` is-empty`}" data-view="${e}" tabindex="0" aria-label="${G}. Arraste para girar e use a roda do mouse para aproximar.">
      ${n?``:`<div class="lab-absent">${w(`lock`)}<strong>${t.available?`Arquivo ausente`:`Sem geração`}</strong><span>${t.available?`Recarregue a página para tentar baixar o GLB novamente.`:S(t.notes)}</span></div>`}
    </div>
    <div class="lab-bytes"><span>${n&&t.url?`<a href="`+S(t.url)+`" download="rastro-mx-`+e+`.glb">GLB ↓</a>`:`GLB`} &nbsp; ${i(`bytes`,b((t.bytes??0)/1e6,3)+` MB`)}</span><span class="lab-money">Custo ${i(`costUSD`,F)}</span></div>
  </article>`}function E(e){if(!e)return[`—`,`—`,`—`,`—`];let t=new a().setFromObject(e,!0).getSize(new _),n=new Set,i=new Set,F=0;return r(e,e=>{F++;for(let t of Array.isArray(e.material)?e.material:[e.material]){let e=t;e.isMeshStandardMaterial&&(n.add(e.uuid),e.map&&i.add(`cor`),e.normalMap&&i.add(`normais`),e.roughnessMap&&i.add(`rugosidade`),e.metalnessMap&&i.add(`metal`))}}),[F+` malhas · `+n.size+` materiais`,Array.from(i).join(`, `)||`Materiais sem mapas`,[t.z,t.y,t.x].map(e=>b(e,3)).join(` × `)+` m`,e.getObjectByName(`steering`)?`Esterço, suspensão e rodas articulados`:`Geometria importada · veja a malha`]}function D(a,C,D,oe){let{data:O,models:se,native:ce}=a;document.title=`Rastro MX · Comparação 3D`;let k=document.createElement(`section`);k.className=`lab`,k.setAttribute(`aria-label`,`Comparador de motos em 3D`);let A=se.bike,j=ce??void 0,[le,ue]=[E(A),E(j)],de=[`Geometria`,`Texturas PBR`,`Comprimento × altura × largura`,`Mecânica`].map((e,t)=>`<tr><th>${e}</th><td>${le[t]}</td><td>${ue[t]}</td></tr>`).join(``),M=O.native.reviewedBuildMs,N=(e,t=e=>b(e))=>e==null?`—`:t(e),et=A&&j&&A.getObjectByName(`studio_assembly`)?`<tr><th>Detalhes mecânicos</th><td>Pinça traseira e cubo unidos. A corrente limita o curso visual da balança.</td><td>Raios cruzados e discos perfurados. A mola traseira acompanha o movimento da balança.</td></tr>`:``,tt=[[`Triângulos do GLB`,N(O.tripo.triangles),N(O.native.triangles)],[`Tempo medido`,N(O.tripo.elapsedMs,x),N(O.native.elapsedMs,x)],[`Créditos do Studio`,N(O.tripo.credits),N(O.native.credits)],[`Custo em moeda`,N(O.tripo.costUSD,e=>`US$ `+b(e,5)),N(O.native.costUSD,e=>`US$ `+b(e,5))]].map(([e,t,n])=>`<tr><th>${e}</th><td>${t}</td><td>${n}</td></tr>`).join(``);k.innerHTML=`
   <header class="lab-top"><div>${T(`back`,`Voltar`,`back`)}<img src="${n}" alt="Rastro MX"></div>
    <span>Oficina <i></i> MX 250 &nbsp; / &nbsp; Nº 27</span>
    <div class="lab-tools">
      <button type="button" data-action="audio"></button>
      <label class="lab-music" title="Volume da música">
        ${e(`music`)}<input type="range" data-music min="0" max="100" step="1" aria-label="Volume da música">
        <span data-music-value></span>
      </label>
      ${T(`notes`,`Ficha técnica`,`notes`)}
    </div></header>
   <div class="lab-main">
    <div class="lab-head"><h1>Comparação <em>3D</em></h1>
      <p>${w(`orbit`)} Câmera e luz sincronizadas</p>
    </div>
    <div class="lab-grid">
      <article class="lab-col">
        <div class="lab-id"><span>01 / Referência</span>${w(`photo`)}</div>
        <h2>The Picture</h2>
        <div class="lab-figs lab-source"><div><b>${S(O.reference.source)}</b><span>Origem</span></div>
          <div><b>${O.reference.costUSD==null?`Não informado`:`US$ `+b(O.reference.costUSD,4)}</b><span>Custo</span></div></div>
        <div class="lab-view lab-ref"><img alt="Foto de referência da moto 27" src="${O.reference.url}"></div>
        <div class="lab-bytes"><a href="${O.reference.url}" download="reference.png">Baixar imagem ↓</a><a href="${O.reference.prompt}" download="prompt.txt">Prompt ↓</a></div>
      </article>
      ${ae(`tripo`,O.tripo,A)}
      ${ae(`native`,O.native,j)}
    </div>
    <div class="lab-controls">
      <div>${T(`orbit`,`Pausar giro`,`pause`)}${T(`wire`,`Malha`,`wire`)}</div>
      <div>${T(`minus`,`Afastar`,`minus`,!0)}<output aria-label="Ampliação">100%</output>${T(`plus`,`Aproximar`,`plus`,!0)}${T(`reset`,`Restaurar vista`,`reset`,!0)}</div>
    </div>
    <footer class="lab-foot"><span>${A&&j?`Mesma imagem, câmera e iluminação. O Tripo recebeu só a imagem. A versão nativa usou também o texto.`:`Vista de referência e modelo nativo. A comparação aguarda o arquivo do Studio.`}</span><span>Arraste para girar · Use a roda para aproximar</span></footer>
   </div>
   <dialog aria-label="Ficha técnica"><div class="lab-dialog-title"><h2>Ficha técnica</h2>${T(`close`,`Fechar`,`close`,!0)}</div>
    <table><thead><tr><th>MX 250</th><th>Tripo Studio</th><th>Astra 6.3</th></tr></thead><tbody>${de}${et}${tt}</tbody></table>
    ${O.tripo.generationMs?`<p><b>Tripo ${S(O.tripo.model)}</b> · ${N(O.tripo.generationMs,x)} para gerar ${N(O.tripo.rawTriangles)} triângulos e ${N(O.tripo.segmentationMs,x)} para separar as peças. A exportação do arquivo final levou ${N(O.tripo.exportMs,x)} à parte.</p>`:``}
    <p><b>Astra 6.3</b> é o nome da versão nativa nesta comparação. ${S(O.native.notes)} ${M?`O desenvolvimento e a revisão levaram `+x(M)+`.`:``}</p>
    <p>${S(O.tripo.notes)}</p>
    <p>O tempo de execução local e o tempo de processamento do Studio medem etapas diferentes. O traço indica uma medição indisponível.</p>
    <a href="./metrics/comparison-benchmark.json" download>Baixar medições JSON ↓</a> · <a href="./metrics/tripo-asset-log.json" download>Registro do Studio ↓</a> · <a href="./licenses/creditos.txt" download>Créditos e licenças ↓</a>
   </dialog>`,document.body.appendChild(k);let P=e=>k.querySelector(e),o=e=>P(`[data-action="`+e+`"]`),I=P(`dialog`),L=new t({antialias:!0,powerPreference:`high-performance`,alpha:!0});L.setClearColor(0,0),L.setPixelRatio(Math.min(devicePixelRatio,1.75));let R=new u,nt=function(e,t){let n={background:t.background,environment:t.environment,environmentIntensity:t.environmentIntensity};e.toneMapping=4,e.toneMappingExposure=1,e.shadowMap.type=1,e.shadowMap.enabled=!0;let r=new st;r.name=`Comparison light stage`,t.add(r),v??=function(){let e=new Uint16Array(524288),t=(e,t)=>Math.min(1,Math.max(0,(t-Math.abs(e))/.03));for(let n=0;n<256;n++){let r=((n+.5)/256-.5)*Math.PI,i=Math.sin(r),a=Math.cos(r);for(let r=0;r<512;r++){let F=((r+.5)/512-.5)*2*Math.PI,s=Math.cos(F)*a,l=Math.sin(F)*a,u=i<0?.11-.22*i:.055+.15*i,d=t(s,.57)*t(l,.31)*Number(i>0)*4.1,f=t(i-.48,.35)*t(l-.29,.35)*Number(s<0)*4.8,U=t(i-.33,.43)*t(l+.42,.17)*Number(s>0)*6,m=t(s,.61)*t(i-.46,.135)*Number(l>0)*5.5,X=t(s-.14,.36)*t(i-.14,.27)*Number(l<0)*1.65,g=u+d+X,_=(n*512+r)*4;e[_]=G.toHalfFloat(g+f+U*.92+m*.97),e[_+1]=G.toHalfFloat(g+f*.977+U*.96+m),e[_+2]=G.toHalfFloat(g+f*.948+U+m*1.04),e[_+3]=G.toHalfFloat(1)}}let n=new U(e,512,256,m,g);return n.name=`Rastro MX · Studio softboxes HDR`,n.colorSpace=re,n.minFilter=n.magFilter=ee,n.mapping=303,n.needsUpdate=!0,n}(),ie++,t.environment=v,t.environmentIntensity=.6;let a=new F(0xccc9c2);t.background=a;let u=new X(0xfff6eb,1.95);u.position.set(-1.65,6,-1.36),u.castShadow=!0,u.shadow.mapSize.set(1536,1536),Object.assign(u.shadow.camera,{left:-1.85,right:1.85,top:1.85,bottom:-1.85,near:.4,far:12}),u.shadow.camera.updateProjectionMatrix(),u.shadow.normalBias=.002,u.shadow.bias=-12e-5,u.shadow.radius=7;let f=new X(0xe6f0ff,.72);f.position.set(3.2,2.8,-1);let _=new X(0xfff9e9,1.25);_.position.set(.3,2.1,4),r.add(u,u.target,f,_,new lt(0xe5ecfb,0xc8b09b,.45));let y=new l(160,160);y.rotateX(-Math.PI/2);let b=new d({uniforms:{uBackdrop:{value:a}},toneMapped:!1,vertexShader:`
      varying vec2 vFloor;
      void main(){
        vFloor=position.xz;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,fragmentShader:`
      uniform vec3 uBackdrop;
      varying vec2 vFloor;
      float gaussian(vec2 p) { return exp(-dot(p,p)); }
      void main(){
        vec2 wheel=abs(vFloor)-vec2(0.,.74);
        float ao=.78*gaussian(wheel/vec2(.064,.102))
                +.30*gaussian(wheel/vec2(.15,.21))
                +.21*gaussian(vFloor/vec2(.45,.9));
        vec3 diffuse=uBackdrop*(1.+.16*gaussian(vFloor/3.6)-min(.98,ao));
        gl_FragColor=vec4(diffuse,1.);
        #include <colorspace_fragment>
      }`}),x=new i(y,b);x.name=`Comparison warm seamless floor`,x.position.y=-.002;let S=new s({color:2828069,opacity:.115,depthWrite:!1}),C=new i(y,S);C.name=`Comparison contact shadows`,C.receiveShadow=!0,C.position.y=-5e-4,r.add(x,C);let w=!1;return()=>{w||(w=!0,r.removeFromParent(),u.shadow.dispose(),y.dispose(),b.dispose(),S.dispose(),Object.assign(t,n),--ie===0&&(v?.dispose(),v=null))}}(L,R);R.background=null,L.autoClear=!1;let z=new f(20,1,.02,64),rt=function(e){let t=new Map,n=new _;for(let r of e)r&&(r.updateMatrixWorld(!0),r.traverseVisible(e=>{if(!(e instanceof i))return;let r=e.geometry.getAttribute(`position`);for(let i=0;i<r.count;i++){n.fromBufferAttribute(r,i).applyMatrix4(e.matrixWorld);let a=Math.ceil(100*Math.hypot(n.x,n.z))/100,F=n.y-y,s=t.get(a);s?(s[0]=Math.min(F,s[0]),s[1]=Math.max(F,s[1])):t.set(a,[F,F])}}));let r=1/(Math.tan(20*Math.PI/360)*.933);return(e,n)=>{let i=Math.cos(n),a=Math.sin(n),F=r/e,s=Math.hypot(i,F),G=1.5;for(let[e,[n,F]]of t)G=Math.max(G,s*e+(a<0?n:F)*a,Math.abs(i-a*r)*e+F*(a+i*r),Math.abs(i+a*r)*e+n*(a-i*r));return G}}([A,j]),B=new d({side:2,toneMapped:!1,vertexShader:`
      varying vec3 vNormal,vBary;
      void main(){
        int i=gl_VertexID%3;
        vBary=i==0?vec3(1.,0.,0.):i==1?vec3(0.,1.,0.):vec3(0.,0.,1.);
        vNormal=normalize(normalMatrix*normal);
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,fragmentShader:`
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
      }`}),V=new Map,H=new Map,p=[{model:A?.clone(),el:P(`[data-view="tripo"]`)},{model:j?.clone(),el:P(`[data-view="native"]`)}];for(let{model:e}of p)e&&(r(e,e=>{V.set(e,{material:e.material,geometry:e.geometry})}),R.add(e));let W=L.domElement;W.className=`lab-canvas`,W.setAttribute(`aria-hidden`,`true`),k.appendChild(W);let c=new AbortController,K={signal:c.signal};D.bind(k,c.signal);let q=o(`audio`),it=()=>{let t=D.muted?`Ativar áudio`:`Silenciar áudio`;q.title=t+` (M)`,q.setAttribute(`aria-label`,t),q.setAttribute(`aria-pressed`,String(!D.muted)),q.innerHTML=e(D.muted?`muted`:`sound`)};q.onclick=oe,D.addEventListener(`change`,it,K),it();let at={yaw:.34,pitch:.047,zoom:1},J={playing:!matchMedia(`(prefers-reduced-motion: reduce)`).matches,wireframe:!1,...at},Y=!0,h=performance.now(),ot=!1;function Z(){let e=o(`orbit`),t=J.playing?`Pausar giro`:`Girar`;e.innerHTML=w(J.playing?`pause`:`play`)+`<span>`+t+`</span>`,e.title=t,e.setAttribute(`aria-label`,t),o(`wire`).setAttribute(`aria-pressed`,String(J.wireframe)),P(`output`).textContent=b(100*J.zoom)+`%`,Y=!0}function Q(e){J.zoom=Math.max(.63,Math.min(3,e)),Z()}function ne(){J.wireframe=!J.wireframe;for(let[e,{material:t,geometry:n}]of V)J.wireframe?(H.has(n)||H.set(n,n.index?n.toNonIndexed():n.clone()),e.geometry=H.get(n),e.material=B):(e.geometry=n,e.material=t);Z()}function $(e,t){J.playing=!1,J.yaw-=e*.009,J.pitch=Math.min(1.43,Math.max(-.055,J.pitch+t*.007)),Z()}function ct(){Object.assign(J,at,{playing:!1}),Z()}function te(){J.playing=!J.playing,Z()}o(`orbit`).onclick=te,o(`wire`).onclick=ne,o(`back`).onclick=C,o(`notes`).onclick=()=>I.showModal(),o(`close`).onclick=()=>I.close(),o(`reset`).onclick=ct,o(`minus`).onclick=()=>Q(J.zoom/1.18),o(`plus`).onclick=()=>Q(J.zoom*1.18);for(let{el:e}of p){let t=new Map;e.addEventListener(`pointerdown`,n=>{e.setPointerCapture(n.pointerId),t.set(n.pointerId,{x:n.clientX,y:n.clientY}),J.playing=!1,Z()},K),e.addEventListener(`pointermove`,e=>{let n=t.get(e.pointerId);if(!n)return;let r=Array.from(t.values()).find(e=>e!==n);r?Q(J.zoom*Math.hypot(e.clientX-r.x,e.clientY-r.y)/Math.max(1,Math.hypot(n.x-r.x,n.y-r.y))):$(e.clientX-n.x,e.clientY-n.y),n.x=e.clientX,n.y=e.clientY},K),e.addEventListener(`lostpointercapture`,e=>t.delete(e.pointerId),K),e.addEventListener(`wheel`,e=>{e.preventDefault(),Q(J.zoom*Math.exp(-.0011*e.deltaY))},{...K,passive:!1}),e.addEventListener(`dblclick`,ct,K)}function ut(){L.setSize(innerWidth,innerHeight,!1),Y=!0}document.addEventListener(`keydown`,e=>{if(I.open)e.stopPropagation();else if(!(e.ctrlKey||e.altKey||e.metaKey)){if(e.code===`KeyM`)e.preventDefault(),e.stopPropagation(),e.repeat||oe();else if(!(e.target instanceof HTMLInputElement&&e.code!==`Escape`)){if(e.repeat&&[`Escape`,`Space`,`KeyW`].includes(e.code))e.preventDefault(),e.stopPropagation();else{if(e.code===`Escape`)C();else if(e.code===`Space`&&!(e.target instanceof HTMLButtonElement))te();else if(e.code===`KeyW`)ne();else if(e.code===`ArrowLeft`)$(-10,0);else if(e.code===`ArrowRight`)$(10,0);else if(e.code===`ArrowUp`)$(0,10);else if(e.code===`ArrowDown`)$(0,-10);else if(e.code===`Equal`||e.code===`NumpadAdd`)Q(J.zoom*1.12);else if(e.code===`Minus`||e.code===`NumpadSubtract`)Q(J.zoom/1.12);else return;e.preventDefault(),e.stopPropagation()}}}},{...K,capture:!0}),window.addEventListener(`resize`,ut,K),k.addEventListener(`scroll`,()=>{Y=!0},K);let dt=new ResizeObserver(()=>{Y=!0});for(let{el:e}of p)dt.observe(e);function en(e){if(ot)return;let t=Math.max(0,Math.min(.075,(e-h)/1e3));if(h=e,Y||J.playing){J.playing&&(J.yaw+=t*.265),Y=!1,L.setScissorTest(!1),L.setClearColor(0,0),L.clear(),L.setScissorTest(!0);for(let e of p){if(!e.model)continue;let t=e.el.getBoundingClientRect(),n=Math.ceil(t.width),r=Math.ceil(t.height),i=Math.floor(t.x),a=innerHeight-Math.ceil(t.bottom);if(n<1||r<1||a>=innerHeight||a+r<0)continue;for(let{model:t}of p)t&&(t.visible=t===e.model);z.aspect=n/r;let F=rt(z.aspect,J.pitch);z.zoom=J.zoom;let s=Math.cos(J.pitch)*F;z.position.set(s*Math.cos(J.yaw),y+F*Math.sin(J.pitch),-s*Math.sin(J.yaw)),z.lookAt(0,y,0),z.updateProjectionMatrix(),L.setViewport(i,a,n,r),L.setScissor(i,a,n,r),L.render(R,z)}L.setScissorTest(!1)}}return ut(),Z(),en(h),L.setAnimationLoop(en),{snapshot:()=>({...J}),dispose(){ot=!0,L.setAnimationLoop(null),dt.disconnect(),c.abort(),I.open&&I.close(),nt();for(let e of H.values())e.dispose();B.dispose(),L.dispose(),L.forceContextLoss(),k.remove()}}}export{D as mountCompare};