// Procedural art source. From the project root, run via Node and Playwright.
// The pre-baked textures in public/forest incur no canvas work on race startup.
import { chromium } from 'playwright'
import { readFile, writeFile, mkdir } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { ensureHidden } from '../../tests/qa-browser.mjs'
ensureHidden()
const root = fileURLToPath(new URL('../../', import.meta.url))
const asData = async (asset, mime) => 'data:' + mime + ';base64,' + (await readFile(root + asset)).toString('base64')
const assets = {
  logo: await asData('src/ui/logo.svg','image/svg+xml'),
  race: await asData('node_modules/@fontsource/barlow-condensed/files/barlow-condensed-latin-900-italic.woff2','font/woff2'),
  number: await asData('node_modules/@fontsource/barlow/files/barlow-latin-900-italic.woff2','font/woff2'),
  mono: await asData('node_modules/@fontsource/ibm-plex-mono/files/ibm-plex-mono-latin-700-normal.woff2','font/woff2')
}
const browser = await chromium.launch({headless:true})
try {
  const page = await browser.newPage()
  const images = await page.evaluate(async (assets)=>{
    const logo=new Image()
    logo.src=assets.logo
    await logo.decode()
    for(const name of ['race','number','mono']){
      const font = new FontFace(name, 'url(' + assets[name] + ')')
      document.fonts.add(font)
      await font.load()
    }
    let seed = 727
    function rand(){ seed=Math.imul(1664525,seed)+1013904223|0;return (seed>>>0)/4294967296 }
    const range=(a,b)=>a+(b-a)*rand()
    const pick=values=>values[Math.floor(rand()*values.length)]
    const canvas=()=> {
      const c=document.createElement('canvas'); c.width=c.height=2048;return c
    }
    const foliage=canvas(),art=canvas(), f=foliage.getContext('2d'),g=art.getContext('2d')
    const rgb=(r,g,b,v=1)=>'rgb('+Math.floor(r*v)+','+Math.floor(g*v)+','+Math.floor(b*v)+')'
    function polygon(ctx,fill,...points){
      ctx.fillStyle=fill;ctx.beginPath();ctx.moveTo(points[0],points[1])
      for(let n=2;n<points.length;n+=2)ctx.lineTo(points[n],points[n+1])
      ctx.closePath();ctx.fill()
    }
    function line(ctx,colour,width,x0,y0,x1,y1) {
      ctx.beginPath();ctx.moveTo(x0,y0);ctx.lineTo(x1,y1)
      ctx.lineWidth=width;ctx.strokeStyle=colour;ctx.stroke()
    }
    function section(ctx,x,y,w,h,draw){
      ctx.save();ctx.translate(x,y);ctx.beginPath();ctx.rect(3,3,w-6,h-6)
      ctx.clip();draw(w,h);ctx.restore()
    }

    // Build a layered spray in two projections. Each small twig carries a
    // dark body, translucent needle tufts and cool, pale tips.
    function spray(kind) {
      const flat=kind===2, dry=kind===3, green=kind===0
      const bark=dry?'#655241':'#524338'
      const trunk=(t)=>[10+t*931,256+(flat?20*Math.sin(5*t):137*t*(1.8-1.9*t))+6*Math.sin(t*8)]
      function twig(x,y,dx,dy,len,radius,tone) {
        const l=Math.hypot(dx,dy)
        const ux=dx/l,uy=dy/l,base=green?[73,102,73]:flat?[95,115,78]:[85,107,82]
        line(f,bark,radius,x,y,x+dx,y+dy)
        if(dry&&rand()<.72)return
        const a=dry?[119,92,62]:base
        const intensity=tone*range(.65,1.27)
        const ink=v=>rgb(a[0],a[1],a[2],v*intensity)
        // A spine makes the alpha test stable at oblique viewing angles.
        polygon(f,ink(.65),x,y,x+dx*.47+uy*len*.57,y+dy*.47-ux*len*.57,x+dx,y+dy,x+dx*.47-uy*len*.57,y+dy*.47+ux*len*.57)
        for(let j=0;j<34;j++){
          const t=rand(), direction=(j%2?1:-1)
          const x0=x+dx*t,y0=y+dy*t
          const needle=len*range(.52,1.32)*Math.pow(1-t,.27)
          const u=range(.27,1.12)*len, v=direction*needle
          const tx=x0+ux*u-uy*v,ty=y0+uy*u+ux*v
          const weight=range(.7,2)
          polygon(f,ink(range(.6,1.35)*(.95+t*.4)),x0-uy*weight,y0+ux*weight,tx,ty,x0+uy*weight,y0-ux*weight)
        }
        if(!dry&&rand()<.78)line(f,ink(range(1.38,1.79)),range(.9,2.1),x+dx*.85,y+dy*.85,x+dx+ux*9,y+dy+uy*9)
      }
      let prev=trunk(0)
      // Long primary limb, a few irregular knots and side stubs.
      for(let i=1;i<=35;i++){
        const t=i/35,[x,y]=trunk(t)
        line(f,bark,16*(1-t)+2,prev[0]-1,prev[1],x+1,y)
        line(f,'#8b775d',3*(1-t)+1,prev[0],prev[1]-5*(1-t),x,y-5*(1-t))
        prev=[x,y]
      }
      for(let layer=0;layer<2;layer++) for(let i=0;i<47;i++){
        const t=range(.085,.986),[x,y]=trunk(t)
        const side=i%2?-1:1
        const len=Math.pow(1.075-t,.5)*range(.46,1.17)*(layer===0?1:.8)
        const breadth=len*range(145,238)
        const dx=range(92,212)*len
        const dy=(side===1?.76:1.08)*breadth*side
        const bend=flat?range(-.2,.16):range(-.31,-.1)
        const limb=t=>[x+dx*t*(1.07-.07*t), y+dy*t+breadth*bend*t*(1-t)*3.2]
        let prev=limb(0)
        for(let k=1;k<14;k++){
          const u=k/13
          const [a,b]=limb(u)
          line(f,bark,5.3*(1-u)+.91,...prev,a,b)
          prev=[a,b]
        }
        const count=Math.floor(range(9,15)*(dry?.6:1))
        for(let j=0;j<count;j++){
          const u=(j+rand())/count
          const [a,b]=limb(u),[lx,ly]=limb(u+.1)
          const aa=Math.atan2(ly-b,lx-a)+(j%2?1:-1)*range(.39,1.08)
          const ll=range(26,89)*Math.sqrt(1.1-u)*Math.sqrt(len)+16
          if(dry&&rand()<.38) continue
          twig(a,b,Math.cos(aa)*ll,Math.sin(aa)*ll+(!flat?range(1,27):0),range(8,16),range(1.3,2.9),layer?.99:.69)
        }
        twig(...limb(.90),dx*.23,dy*.21,10,2,1.25)
      }
      for(let i=0;i<(dry?5:30);i++){
        const t=range(.18,1.01)
        twig(...trunk(t),range(20,80),range(-55,68),15,2,1)
      }
      twig(...trunk(.97),82,-22,9,2,1.4)
    }
    for(let i=0;i<4;i++){
      section(f,(i%2)*1024,Math.floor(i/2)*512,1024,512,()=>{
        f.save()
        f.translate(1,56)
        f.scale(.943,.782)
        spray(i)
        f.restore()
        // Suppress straight outlines where isolated needle tips approach the
        // edges of the source card. The branch remains solid at its attachment.
        const edge=f.createLinearGradient(0,0,0,512)
        for(const [y,c] of [[0,0],[.025,0],[.109,1],[.867,1],[.974,0],[1,0]])
          edge.addColorStop(y,'rgba(0,0,0,'+c+')')
        f.globalCompositeOperation='destination-in'
        f.fillStyle=edge
        f.fillRect(0,0,1024,512)
      })
    }
    function tree(kind) {
      const center=256
      const trunk=f.createLinearGradient(center-10,0,center+11,0)
      trunk.addColorStop(0,'#28291b'); trunk.addColorStop(.33,'#746856')
      trunk.addColorStop(.66,'#514838'); trunk.addColorStop(1,'#363024')
      polygon(f,trunk,245,1021,254,12,258,12,267,1021)
      const canopy=kind?.79:.62
      for(let i=0;i<120;i++){
        const t=i/120
        const dir=pick([-1,1])
        const size=range(25,72)*Math.sqrt(1-t)
        line(f,'#544332',range(1,4),center,845-800*t,center+dir*size,845-800*t+range(-10,21))
      }
      for(let y=canopy*1024;y>13;y-=range(6,14)){
        for(let j=0;j<range(1,4);j++){
          f.save();f.translate(center+range(-4,4),y+range(-12,12))
          f.scale(pick([1,-1]),1)
          f.rotate(range(-.41,.3)+(kind?.16:-.04))
          const src=pick([0,1,2])
          const size=(Math.pow(y/(canopy*1024),.69)*range(.37,1.13)*210+5)
          const half=size*range(.25,.42)
          f.drawImage(foliage,(src%2)*1024,Math.floor(src/2)*512,1024,512,-8,-half,size,half*2)
          f.restore()
        }
      }
    }
    for(let i=0;i<2;i++)section(f,i*512,1024,512,1024,()=>tree(i))
    function grass(kind) {
      for(let i=0;i<300;i++){
        const centre=range(100,410)
        const x=centre+range(-50,50),y=range(349,378)
        const len=range(78,349)*(1-.54*Math.abs(centre-256)/256)
        const dx=range(-122,122)+(centre-256)*.27
        const angle=range(.08,.47), width=range(2,9)
        const intensity=range(.64,1.2)
        const gradient=f.createLinearGradient(0,y,0,y-len)
        gradient.addColorStop(0,rgb(41,46,26,intensity))
        gradient.addColorStop(.61,kind?rgb(103,123,67,intensity):rgb(114,123,65,intensity))
        gradient.addColorStop(1,kind?rgb(171,192,120,intensity):rgb(191,176,108,intensity))
        f.beginPath();f.moveTo(x-width*.5,y)
        f.quadraticCurveTo(x+dx*angle-width*.42,y-len*.72,x+dx,y-len)
        f.quadraticCurveTo(x+dx*angle+width*.52,y-len*.72,x+width*.5,y)
        f.fillStyle=gradient;f.fill()
        if(rand()>.965){
          for(let j=0;j<8;j++){
            const tx=x+dx-dx*.09+j*dx*.012
            const ty=y-len+12-j*4
            line(f,pick(['#bca572','#9d874f','#dcc799']),2,tx,ty,tx+range(-6,5),ty-9)
          }
        }
      }
    }
    for(let i=0;i<2;i++)section(f,1024+i*512,1024,512,376,()=>grass(i))
    section(f,1024,1400,1024,242,()=>{
      const curve=u=>119+8*Math.sin(8*u)
      for(let k=1;k<=80;k++){
        const t=k/80
        line(f,'#88944b',7-5*t,7+1010*(k-1)/80,curve(t-1/80),7+1010*t,curve(t))
      }
      for(let i=0;i<45;i++){
        const u=.077+i*.0209
        for(const sign of [-1,1]){
          const x=9+u*1010+range(-3,3), y=curve(u)
          const light=range(.65,1.32)*(1+u*.23)
          const ink=(v)=>rgb(89,132,58,v*light)
          const dx=range(25,65), dy=sign*(range(83,116)*Math.pow(Math.sin(Math.PI*u),.6))
          const axis=v=>[x+v*dx*(.41+.59*v),y+v*dy]
          for(let j=1;j<13;j++){
            const t=j/12
            line(f,ink(.91),5-4*t,...axis(t-1/12),...axis(t))
            const [p,q]=axis(t)
            const mag=Math.pow(1.1-t,.38)
            for (const z of [-1,1]){
              const width=range(11,19)*mag
              polygon(f,ink(range(.85,1.24)),p-1,q,p+width*z,q+sign*range(1,6),p+(width+4)*z+3,q+sign*11,p+7,q+sign*9)
            }
          }
        }
      }
    })
    section(f,1024,1642,1024,406,()=>{
      const x0=512,y0=410
      for(let k=0;k<39;k++){
        const dx=range(-427,427),dy=-range(131,359)
        const angle=Math.atan2(dy,dx)
        const shadow=range(.56,1.31)
        for(let i=0;i<19;i++){
          const t=(i+1)/19,u=i/19
          const x=x0+dx*t,y=y0+dy*t
          line(f,'#5b4c2d',6-5*t,x0+dx*u,y0+dy*u,x,y)
          if(t<.26)continue
          const len=range(24,87)*(1-t*.36)
          f.save();f.translate(x,y);f.rotate(angle+(i%2?-1:1)*range(.32,1.51))
          const col=range(.75,1.13)*shadow
          const gradient=f.createLinearGradient(0,0,len,0)
          gradient.addColorStop(0,rgb(55,79,36,col));gradient.addColorStop(1,rgb(128,155,77,col))
          f.fillStyle=gradient;f.beginPath();f.moveTo(0,0)
          f.bezierCurveTo(len*.28,-len*.25,len*.57,-len*.33,len,0)
          f.bezierCurveTo(len*.56,len*.27,len*.20,len*.19,0,0)
          f.fill()
          line(f,rgb(132,147,85,col),1,0,0,len,0)
          f.restore()
        }
      }
    })

    // Signage. Pixel layout is shared with trail.ts. Padded edges keep mip
    // samples from adjacent panels out of the painted fabric.
    const orange='#ff581b', ink='#171e21', cream='#fff9e9'
    function fill(col,x,y,w,h){g.fillStyle=col;g.fillRect(x,y,w,h)}
    function text(str,font,col,x,y,align='center'){
      g.save();g.fillStyle=col;g.font=font;g.textAlign=align;g.textBaseline='middle'
      g.fillText(str,x,y);g.restore()
    }
    function dashes(x,y,count,size,col=orange){
      for(let i=0;i<count;i++){
        const a=x+i*size*.62
        polygon(g,col,a,y,a+size*.36,y,a+size*.06,y+size,a-size*.3,y+size)
      }
    }
    function logoAt(x,y,width) {
      g.drawImage(logo,x-width/2,y-width*66/875,width,width*132/875)
    }
    function checks(x,y,n,m,scale){
      for(let i=0;i<n;i++)for(let j=0;j<m;j++)
        if((i+j)%2===0)fill(cream,x+i*scale,y+j*scale,scale,scale)
    }
    function chevron(x,y,w,h,col){
      polygon(g,col,x,y,x+w*.51,y,x+w,y+h/2,x+w*.51,y+h,x,y+h,x+w*.49,y+h/2)
    }
    function fabric(x,y,w,h,draw){
      g.save();g.translate(x,y);g.beginPath();g.rect(0,0,w,h);g.clip()
      draw(w,h)
      // Broad panel curvature and regularly spaced welded seams.
      const shade=g.createLinearGradient(0,0,0,h)
      for(const [t,alpha] of [[0,.27],[.08,.02],[.18,0],[.58,.02],[.84,.07],[.94,.18],[1,.46]])
        shade.addColorStop(t,'rgba(12,17,17,'+alpha+')')
      g.fillStyle=shade;g.fillRect(0,0,w,h)
      for(const b of [7,h-9]){
        fill('#00000035',0,b,w,2);fill('#ffffff30',0,b+2,w,1)
      }
      g.restore()
    }
    fabric(0,0,2048,240,(w,h)=>{
      fill(ink,0,0,w,h)
      for(let x=0;x<w;x+=13)line(g,'#23292a',2,x,0,x-50,h)
      for(const side of [1,-1]){
        g.save();g.translate(side===1?0:w,0);g.scale(side,1)
        fill(orange,0,0,52,h)
        checks(78,32,6,4,44)
        dashes(402,26,3,189)
        g.restore()
      }
      logoAt(1024,117,636)
    })
    fabric(0,240,2048,152,(w,h)=>{
      fill(ink,0,0,w,h)
      for(const side of [1,-1]){
        g.save();g.translate(side===1?0:w,0);g.scale(side,1)
        polygon(g,orange,0,0,540,0,483,h,0,h)
        for(let i=0;i<3;i++)chevron(128+i*102,24,84,102,ink)
        dashes(598,16,2,120,cream)
        g.restore()
      }
      logoAt(1024,75,537)
    })
    // Vertical inflatable arm, feather flag and padded corner.
    for(let j=0;j<3;j++){
      fabric(j*192,392,192,928,(w,h)=>{
        fill(j===1?orange:ink,0,0,w,h)
        if(j!==1) {
          fill(orange,0,0,w,142);fill(orange,0,h-90,w,90)
          fill(cream,0,151,w,14);fill(cream,0,h-111,w,9)
        }else {
          fill(ink,0,115,w,h-230)
        }
        g.save();g.translate(97,483);g.rotate(-Math.PI/2)
        if(j===2){
          dashes(-300,-62,3,124)
          dashes(128,-62,3,124)
          text('MX','93px number',cream,-12,0)
        } else logoAt(0,0,567)
        g.restore()
        dashes(35,33,4,57,cream)
        fill('#ffffff25',9,0,2,h);fill('#02050538',w-9,0,3,h)
      })
    }
    for(let i=0;i<12;i++){
      const x=576+i%6*244,y=392+Math.floor(i/6)*286
      fabric(x,y,244,286,(w,h)=>{
        fill(ink,0,0,w,h)
        fill(orange,0,0,w,73)
        text(i===0?'CHEGADA':'MARCO','39px race',ink,122,38)
        text((i||12).toString().padStart(2,'0'),'156px number',cream,117,166)
        dashes(80,239,6,27)
      })
    }
    for(let j=0;j<2;j++){
      fabric(576+j*360,964,360,356,(w,h)=>{
        fill(ink,0,0,w,h)
        fill(j?cream:orange,14,14,w-28,h-28)
        chevron(63,39,234,277,ink)
        fill(cream,22,22,3,h-44)
      })
    }
    fabric(1296,964,752,356,(w,h)=>{
      fill(ink,0,0,w,h);fill(orange,0,0,52,h)
      logoAt(w*.53,h*.52,573)
      fill(cream,68,0,12,h)
      fill(orange,715,0,37,h)
    })
    fabric(0,1320,2048,145,(w,h)=>{
      fill(orange,0,0,w,h)
      for(let k=0;k<4;k++){
        const x=k*512
        dashes(x+23,10,5,123,ink)
        polygon(g,ink,x+398,0,x+451,0,x+405,h,x+352,h)
      }
    })
    fabric(0,1465,2048,155,(w,h)=>{
      fill(ink,0,0,w,h)
      for(let k=0;k<4;k++){
        const x=k*512
        dashes(x+24,24,2,111)
        logoAt(x+327,h*.5,308)
      }
    })
    for(let j=0;j<4;j++){
      fabric(j*512,1620,512,428,(w,h)=>{
        fill([orange,ink,cream,'#867056'][j],0,0,w,h)
        if(j===3)for(let i=0;i<480;i++){
          const x=range(0,512);line(g,rand()<.6?'#4f422934':'#a9977045',range(.7,5),x,range(-370,248),x+range(-6,6),range(260,678))
        }
      })
    }
    const pixels=g.getImageData(0,0,2048,2048)
    for(let i=0;i<pixels.data.length;i+=4){
      const y=Math.floor((i/4)/2048),x=(i/4)%2048
      const gain=(rand()+rand()-1)*15+Math.sin(x*.8)*1.9+Math.sin(y*1.52)*2.2
      for(let k=0;k<3;k++)pixels.data[i+k]+=gain
    }
    g.putImageData(pixels,0,0)
    return [foliage.toDataURL('image/webp',.90),art.toDataURL('image/webp',.86)]
  },assets)
  await mkdir(root+'public/forest',{recursive:true})
  for(let n=0;n<2;n++){
    const destination=root+'public/forest/'+['flora','course'][n]+'.webp'
    const bytes=Buffer.from(images[n].split(',')[1],'base64')
    await writeFile(destination,bytes)
    console.log(destination,bytes.length)
  }
} finally {
  await browser.close()
}
