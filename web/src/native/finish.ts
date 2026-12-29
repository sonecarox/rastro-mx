import { CanvasTexture, DoubleSide, MeshStandardMaterial, RepeatWrapping, SRGBColorSpace, Vector2 } from 'three'

export type Finish = 'aluminum'|'polish'|'brass'|'tube'|'rubber'|'tread'|'vinyl'|'paint'|'number'|'abs'|'stained'
export const tangerine = 0xf73e03
export const red = 0xd82e06
export const ivory = 0xfff7e8
export const black = 0x191a1e
export const charcoal = 0x303236
export const bright = 0xe0dfd7
export const alloy = 0xbcbab8

export function prng(seed:number) {
  return () => {
    seed = Math.imul(seed,1664525)+1013904223|0
    return (seed>>>0)/4294967296
  }
}

/** Original tile maps. Normal convention is OpenGL, +Y. */
function relief(name:string,n:number,fn:(x:number,y:number)=>number,strength:number) {
  const c=document.createElement('canvas')
  c.width=c.height=n
  const ctx=c.getContext('2d')!, im=ctx.createImageData(n,n)
  const heights=Float32Array.from({length:n*n},(_,i)=>fn(i%n,Math.floor(i/n)))
  const h=(x:number,y:number)=>heights[((y+n)%n)*n+(x+n)%n]
  for(let y=0,p=0;y<n;y++)for(let x=0;x<n;x++){
    const u=(h(x-1,y)-h(x+1,y))*strength
    const v=(h(x,y+1)-h(x,y-1))*strength
    const k=127.5/Math.hypot(u,v,1)
    im.data[p++]=127.5+u*k;im.data[p++]=127.5+v*k
    im.data[p++]=127.5+k;im.data[p++]=255
  }
  ctx.putImageData(im,0,0)
  return texture(name,c,false)
}
function texture(name:string,c:HTMLCanvasElement,srgb:boolean) {
  const tex = new CanvasTexture(c)
  tex.name=name;tex.wrapS=tex.wrapT=RepeatWrapping
  tex.userData.mimeType='image/jpeg'
  if(srgb)tex.colorSpace=SRGBColorSpace
  return tex
}
function flecks(count:number,seed:number,base:string,dark:string,tan:string,size:number,grain:number) {
  const r=prng(seed)
  const c=document.createElement('canvas')
  c.width=c.height=512
  const ctx=c.getContext('2d')!
  ctx.fillStyle=base;ctx.fillRect(0,0,512,512)
  for(let i=0;i<1500;i++){
    ctx.globalAlpha=r()*grain
    ctx.fillStyle=r()>.43?'#111117':'#ffffff'
    ctx.fillRect(r()*512,r()*512,5+50*r(),.18+r()*.85)
  }
  for(let i=0;i<count;i++) {
    const x=r()*512,y=r()*512,rad=1+size*r()**4, n=2+Math.round(7*r())
    const tone=r()>.55?dark:tan
    for(let j=0;j<n;j++){
      const dx=(r()-.5)*rad*3,dy=(r()-.5)*rad*2,b=rad*(.15+r()*.54)
      ctx.fillStyle=j===0?dark:tone
      ctx.globalAlpha=.26+r()*.68
      ctx.beginPath()
      ctx.ellipse(x+dx,y+dy,b*1.12,b*.74,r()*1.3,0,Math.PI*2)
      ctx.fill()
    }
  }
  return texture('Procedural trail speckle '+seed,c,true)
}
export function finishes():Record<Finish,MeshStandardMaterial>{
  const r=prng(4752)
  const grain=Float32Array.from({length:256},r)
  const brushed=relief('Brushed alloy',256,(_x,y)=>grain[y]*.8+r()*.85,.135)
  const rubber=relief('Rubber stipple',256,()=>r()-.5,.41)
  const weave=relief('Woven vinyl',256,(x,y)=>Math.sin((x+y)*Math.PI/6.4)*Math.sin((x-y)*Math.PI/6.4)+r()*.38,.37)
  const fine=flecks(685,463,'#ffffff','#785132','#c3864b',2.6,.025)
  const coarse=flecks(1100,477,'#faf9f7','#5a3923','#ac733f',4.4,.035)
  const knobbies=flecks(3100,3021,'#302f2e','#704f30','#bb9058',7.8,.14)
  function p(name:string,m:number,r:number,map:CanvasTexture|null=null,normal:CanvasTexture|null=null,scale=1) {
    return new MeshStandardMaterial({name,metalness:m,roughness:r,vertexColors:true,map,normalMap:normal,
      normalScale:new Vector2(scale,scale),side:DoubleSide})
  }
  return {
    aluminum:p('Cast aluminum',.78,.46,fine,brushed,.44),
    polish:p('Machine polished',.89,.23,null,brushed,.17),
    brass:p('Anodized alloy',.78,.27,null,brushed,.49),
    tube:p('Steel',.76,.39),
    rubber:p('Black rubber',.016,.665,null,rubber,.59),
    tread:p('Weathered tire',.02,.716,knobbies,rubber,.91),
    vinyl:p('Upholstery',.02,.68,null,weave,.71),
    paint:p('Impact polymer',.042,.24),
    number:p('Dusted plastics',.04,.343,fine),
    abs:p('ABS',.086,.535),
    stained:p('Trail residue',.265,.49,coarse,brushed,.39),
  }
}
