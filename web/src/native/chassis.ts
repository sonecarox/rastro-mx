import { CatmullRomCurve3, Color, Quaternion, TorusGeometry, TubeGeometry, Vector3 } from 'three'
import { Part, type P, type XY, V, plate, TAU, between } from './forge'
import { alloy, black, charcoal, bright, red, ivory } from './finish'

export function chassis(b:Part) {
  // Twin-spar perimeter frame, yoke socket and triangulated seat subframe.
  b.rod([.464,.91,0],[.38,1.08,0],.048,'aluminum',bright,14,.044)
  b.rod([-.163,.49,-.119],[-.163,.49,.119],.035,'aluminum',alloy,14)
  for(const s of [-1,1]){
    const z=(x:number)=>.108-.031*(x+.15)
    const contour:XY[]=[[-.19,.42],[-.215,.48],[-.201,.578],[-.155,.702],[-.091,.787],[.105,.913],
      [.322,1.035],[.386,1.064],[.417,.999],[.236,.90],[.05,.791],[-.081,.689],[-.14,.559],[-.137,.472],[-.12,.433]]
    b.emit(plate(contour,s,.026,z,.024,.0065),'aluminum',0xcbcaca)
    b.emit(plate([[-.187,.692],[-.164,.84],[-.102,.829],[-.115,.762]],s,.026,()=>.077,.009,.003),'tube',alloy)
    b.pipe([[.40,.986,s*.051],[.319,.725,s*.075],[.169,.386,s*.094],[.081,.345,s*.095],
      [-.132,.347,s*.09],[-.18,.404,s*.09],[-.181,.462,s*.087]],.018,'stained',0xc3bfb5,31,8)
    b.rod([-.178,.472,s*.094],[-.657,.939,s*.077],.017,'tube',0x9e9b97)
    b.rod([-.144,.81,s*.072],[-.77,.944,s*.06],.014,'aluminum',alloy)
    b.rod([-.162,.49,s*.124],[-.162,.49,s*.15],.031,'aluminum',0xd5d0c7,16,.028)
    b.ring([-.162,.49,s*.152],.021,.004,'polish',0xe0dedb,16)
    b.rod([-.162,.49,s*.152],[-.162,.49,s*.154],.019,'tube',0x413e3d,14)
    b.bolt(-.162,.49,s*.154,.011,s)
    b.bolt(-.148,.685,s*.136,.006,s)
    b.bolt(-.135,.439,s*.131,.006,s)
    // Raised welded seams along aluminum frame.
    for(const [x,y,a] of [[-.15,.635,.38],[-.07,.754,.81],[.069,.855,1.02]]){
      for(let i=0;i<9;i++){
        const dx=(i-4)*.0072*Math.sin(a),dy=(4-i)*.0072*Math.cos(a)
        b.ball([x+dx,y+dy,s*(z(x+dx)+.032)],[.0047,.0049,.0017],'aluminum',0xe1dcd2,6,4)
      }
    }
    const peg:P=[-.18,.378,s*.156]
    b.rod([-.16,.432,s*.11],peg,.017,'aluminum',alloy,9)
    b.box([-.18,.375,s*.182],[.067,.019,.106],'tube',0x85837e,.005)
    b.box([-.18,.385,s*.184],[.054,.004,.085],'tube',0x3a3936)
    for(let i=0;i<7;i++)for(const side of [-1,1]) {
      const x=-.18+side*.029, z=s*(.141+i*.014)
      b.rod([x,.381,z],[x,.395,z],.005,'aluminum',0xc0bfb8,5,.002)
    }
  }
  // Skid plate.
  b.loft([[-.151,.34,.344,.055],[-.143,.324,.347,.101],[.062,.321,.343,.115],
    [.148,.358,.394,.11],[.218,.488,.501,.087],[.228,.511,.515,.055]],'stained',0xb4a498,18,12,.39)
  // Rear coil-over and its preload adjusters.
  const a:P=[-.325,.392,0],e:P=[-.186,.818,0]
  const shock=b.part('rearShock',e)
  const pitch=V(e).sub(V(a)).normalize(),right=new Vector3(0,0,1)
  const across=right.clone().cross(pitch)
  shock.rod(a,e,.031,'polish',bright,14)
  shock.rod(between(a,e,.18),between(a,e,.86),.041,'brass',0x776146,16)
  const helix:P[]=[]
  for(let i=0;i<=144;i++){
    const ang=i*TAU/16
    const v=V(between(a,e,.12+i/144*.722)).addScaledVector(right,.052*Math.cos(ang)).addScaledVector(across,.052*Math.sin(ang))
    helix.push([v.x,v.y,v.z])
  }
  shock.pipe(helix,.0078,'aluminum',ivory,172,7)
  for(const [t,r] of [[.03,.04],[.09,.061],[.84,.061],[.88,.055],[.94,.043]]) {
    shock.rod(between(a,e,t),between(a,e,t+.032),r,'tube',0x98958e,16)
  }
  b.rod([-.186,.818,-.093],[-.186,.818,.093],.019,'aluminum',0xe0ded6,12)
  for(const s of [-1,1])b.bolt(-.186,.818,s*.092,.012,s)
  b.rod([-.112,.717,0],[-.158,.832,0],.031,'brass',0xb28753,12)
}

function chain(arm:Part){
  const c1:P=[-.74,.335,-.066],c2:P=[-.165,.49,-.066],r1=.114,r2=.043
  const a=Math.atan2(c2[1]-c1[1],c2[0]-c1[0]),d=Math.hypot(c2[0]-c1[0],c2[1]-c1[1])
  const phi=Math.acos((r1-r2)/d)
  const circle=(p:P,r:number,t:number):P=>[p[0]+r*Math.cos(t),p[1]+r*Math.sin(t),-.066]
  const ca=circle(c1,r1,a+phi),cb=circle(c2,r2,a+phi),cc=circle(c2,r2,a-phi),cd=circle(c1,r1,a-phi)
  const loop:P[]=[]
  for(let i=0;i<30;i++)loop.push(between(ca,cb,i/30))
  for(let i=0;i<7;i++)loop.push(circle(c2,r2,a+phi-i/7*2*phi))
  for(let i=0;i<30;i++)loop.push(between(cc,cd,i/30))
  for(let i=0;i<21;i++)loop.push(circle(c1,r1,a-phi-i/21*(TAU-phi*2)))
  for(let i=0;i<loop.length;i++){
    const A=loop[i],B=loop[(i+1)%loop.length]
    arm.rod([A[0],A[1],-.074],[A[0],A[1],-.058],.0061,'tube',0x5a5147,6)
    const m=between(A,B,.5),a=Math.atan2(B[1]-A[1],B[0]-A[0])
    for(const z of [-.074,-.058]){
      arm.box([m[0],m[1],z],[.022,i%2?.0105:.009,.0024],'brass',i%2?0xa7773c:0x8c673c,0,a)
    }
  }
}

export function swingarm(arm:Part){
  for(const s of [-1,1]){
    const cross:XY[]=[[-.771,.304],[-.779,.364],[-.574,.446],[-.319,.516],[-.216,.53],[-.158,.519],
      [-.133,.438],[-.254,.417],[-.514,.353]]
    const z=(x:number)=>.081+.006*(x+.74)
    arm.emit(plate(cross,s,.022,z,.024,.0038),'stained',0xd6d0c7)
    arm.emit(plate([[-.755,.316],[-.755,.356],[-.68,.381],[-.672,.341]],s,.005,()=>.11,.011,.002),'tube',0x73706c)
    arm.rod([-.74,.335,s*.027],[-.74,.335,s*.126],.022,'polish',bright,14)
    arm.bolt(-.74,.335,s*.125,.015,s)
    arm.rod([-.689,.354,s*.119],[-.65,.361,s*.119],.005,'tube',bright,6)
    arm.rod([-.696,.352,s*.119],[-.683,.355,s*.119],.007,'tube',0xa2a19d,6)
    for(let i=0;i<8;i++){
      arm.ball([-.65+i*.002,.335+i*.0084,s*.107],[.003,.006,.0023],'aluminum',0xddd8cd,6,4)
    }
  }
  arm.rod([-.309,.446,-.088],[-.309,.446,.088],.026,'aluminum',alloy,12)
  arm.rod([-.325,.392,-.066],[-.325,.392,.066],.017,'tube',alloy,12)
  for(const s of [-1,1]){
    arm.rod([-.309,.446,s*.047],[-.325,.392,s*.047],.016,'tube',alloy,8)
    arm.bolt(-.325,.392,s*.066,.009,s)
  }
  arm.box([-.65,.422,.068],[.076,.042,.044],'tube',0x857f79,.012,-.59)
  arm.bolt(-.629,.421,.087,.007)
  arm.pipe([[-.659,.429,.091],[-.603,.466,.095],[-.351,.517,.113],[-.18,.53,.098]],.004,'rubber',black,16,6)
  chain(arm)
  arm.rod([-.402,.356,-.081],[-.402,.356,-.042],.021,'rubber',charcoal,11)
  arm.emit(plate([[-.443,.357],[-.431,.396],[-.38,.406],[-.362,.347],[-.414,.319]],-1,.012,()=>.079,.012),'tube',0xa6a19a)
  arm.bolt(-.407,.35,-.093,.007,-1)
}

export function engine(b:Part) {
  const caseOutline:XY[]=[[-.148,.397],[-.14,.574],[-.068,.647],[.178,.594],[.20,.505],[.133,.39],[.054,.343],[-.076,.358]]
  b.emit(plate(caseOutline,1,.165,()=>-.082,.03,.008),'aluminum',0x696763)
  // Cylinder, crankcase split lines and paired cam caps.
  const c1:P=[.071,.516,0],c2:P=[.131,.793,0]
  b.rod(c1,c2,.091,'aluminum',0x9d9b96,12,.084)
  b.box([.10,.661,0],[.15,.169,.164],'aluminum',0xa5a29c,.014,-.19)
  for(const f of [.25,.37,.51,.63,.76,.81]){
    b.rod(between(c1,c2,f),between(c1,c2,f+.014),.107,'tube',0x807a71,12)
  }
  b.box([.123,.742,0],[.164,.069,.174],'aluminum',0xa6a29c,.016,-.19)
  for(const x of [.082,.156])b.rod([x,.762,-.077],[x,.762,.077],.029,'tube',0x726e6a,12)
  b.rod([.124,.765,0],[.144,.828,0],.013,'rubber',black,8)
  b.pipe([[.143,.828,0],[.122,.839,.017],[.024,.811,.039],[-.026,.802,.049]],.006,'rubber',charcoal)
  b.rod([.049,.689,0],[-.163,.751,0],.042,'rubber',0x302b28,10,.061)
  b.rod([-.051,.716,0],[-.088,.729,0],.051,'tube',0x716955,12)
  for(const s of [-1,1]){
    const r=s>0?.084:.074, x=s>0?-.044:-.027, y=.485
    b.emit(plate(caseOutline,s,.022,()=>.074,.047,.004),'aluminum',0x918e87)
    b.rod([x,y,s*.098],[x,y,s*.129],r+.018,'aluminum',0x908b83,22,r+.012)
    b.rod([x,y,s*.129],[x,y,s*.132],r+.013,'tube',0x5b564f,22)
    b.rod([x,y,s*.132],[x,y,s*.149],r+.009,'aluminum',0xbfbab1,24,r)
    b.ring([x,y,s*.15],r-.006,.0018,'polish',0xd6d2ca,28,5)
    for(let i=0;i<8;i++){
      const a=i*TAU/8+.20,bx=x+Math.cos(a)*(r+.012),by=y+Math.sin(a)*(r+.012)
      b.rod([bx,by,s*.105],[bx,by,s*.14],.011,'aluminum',alloy,8)
      b.bolt(bx,by,s*.14,.0054,s)
    }
    b.rod([.101,.46,s*.079],[.101,.46,s*.112],.064,'aluminum',0x76736c,14,.045)
    b.rod([.101,.46,s*.113],[.101,.46,s*.121],.041,'aluminum',0x97938a,14,.038)
    b.ring([.101,.46,s*.122],.028,.002,'tube',0x726a61,15,5)
    b.bolt(.101,.46,s*.123,.009,s)
    for(const [xx,yy] of [[.064,.406],[.009,.37],[.111,.409],[.137,.492],[.018,.569],[.081,.553],[.149,.544],[-.101,.392],[.142,.651],[.07,.694],[.176,.705]]) {
      b.bolt(xx,yy,s*(yy>.59?.087:.105),.0057,s)
    }
    b.rod([.032,.557,s*.09],[.065,.726,s*.091],.005,'tube',alloy,7)
    b.rod([.133,.533,s*.076],[.178,.71,s*.076],.005,'tube',alloy,7)
    b.pipe([[.204,.639,s*.093],[.208,.595,s*.095],[.23,.516,s*.119],[.18,.476,s*.127],[.135,.448,s*.108]],.011,'rubber',0x25272a,17,8)
    b.rod([.205,.627,s*.093],[.203,.661,s*.093],.014,'aluminum',0xa09a8d,9)
    b.rod([.204,.631,s*.093],[.202,.637,s*.093],.015,'tube',0x4f514c,9)
    b.rod([.139,.447,s*.105],[.15,.45,s*.12],.015,'tube',0x868275,9)
    b.pipe([[-.19,.449,s*.135],[-.141,.398,s*.165],[-.067,.389,s*.176],[-.025,.38,s*.174]],.009,'aluminum',0xccc9c1,12,7)
    b.rod([-.025,.38,s*.169],[-.025,.38,s*.225],.012,s>0?'aluminum':'rubber',s>0?0x9a958c:charcoal,9)
    // Vertical louvers on two separate oil/tank radiators.
    b.box([.27,.781,s*.094],[.111,.258,.072],'tube',0x343235,.007,-.348)
    for(let i=0;i<10;i++){
      const x=.17+i*.0108
      b.rod([x,.653,s*.133],[x+.084,.88,s*.133],.00214,'tube',0xa5a39d,5)
    }
    for(let i=0;i<9;i++){
      const y=.688+i*.021,x=.267+.31*(y-.66)
      b.rod([x,y,s*.04],[x,y,s*.134],.0031,'tube',0x8a887d,5)
    }
    b.rod([.158,.651,s*.132],[.263,.651,s*.132],.006,'aluminum',0xafaba1,8)
    b.rod([.248,.648,s*.134],[.325,.866,s*.134],.006,'aluminum',alloy,8)
  }
}

export function exhaust(b:Part){
  const pts:P[]=[[.166,.616,.055],[.209,.614,.103],[.263,.602,.153],[.264,.554,.157],[.231,.524,.162],[.184,.531,.162],
    [.058,.587,.169],[-.035,.618,.163],[-.09,.604,.15],[-.157,.589,.069],[-.292,.596,.07],[-.446,.682,.08],[-.658,.805,.074]]
  const curve=new CatmullRomCurve3(pts.map(V))
  const tones=[0x635543,0x866d4c,0x59473f,0x5a6383,0x775944,0xb6824e,0x855239,0x7e6683,0x4d6086,0x816865,0xc48c4e,0x8b633f,0x66523d,0x5a4f3e].map(c=>new Color(c))
  b.emit(new TubeGeometry(curve,68,.025,12,false),'brass',(_x,_y,_z,u)=>{
    const a=Math.min(tones.length-1,u*(tones.length+5)),i=Math.floor(a)
    return tones[i].clone().lerp(tones[Math.min(i+1,tones.length-1)],a-i)
  })
  for(const f of [.028,.17,.214,.266,.311,.405,.463,.706]){
    const center=curve.getPointAt(f)
    const q=new Quaternion().setFromUnitVectors(new Vector3(0,0,1),curve.getTangentAt(f))
    b.emit(new TorusGeometry(.025,.0016,5,14).applyQuaternion(q).translate(center.x,center.y,center.z),'brass',0xb48c65)
  }
  b.rod([.16,.616,.055],[.19,.614,.086],.035,'tube',0x6e6b66,12)
  b.rod([.189,.614,.084],[.198,.614,.091],.038,'tube',0x48423a,12)
  b.bolt(.183,.60,.109,.006)
  // Silencer tapers to a rolled lip and recessed black core.
  const q:P=[-.469,.692,.056],e:P=[-.907,.859,.071]
  const segment=(i:number,j:number,r:number,r2:number,color:number,mat:'aluminum'|'tube'|'polish')=>
    b.rod(between(q,e,i),between(q,e,j),r,mat,color,24,r2)
  segment(0,.2,.031,.058,0x8f8375,'tube')
  segment(.2,.822,.058,.058,0xb9b4ab,'aluminum')
  segment(.81,.93,.058,.037,0xb1aca4,'tube')
  segment(.92,1,.038,.026,0x978d80,'polish')
  segment(.994,1.003,.022,.022,0x191919,'tube')
  segment(.811,.827,.060,.060,0xe2ded5,'polish')
  segment(.239,.256,.059,.059,0x928775,'tube')
  for(const f of [.25,.817]){
    const [x,y,z]=between(q,e,f)
    b.bolt(x,y,z+.059,.0044)
  }
  b.rod([-.712,.811,.063],[-.629,.916,.052],.014,'tube',alloy,9)
  b.box([-.626,.912,.059],[.042,.032,.033],'rubber',black,.005)
  b.rod([-.765,.935,-.069],[-.731,.9,-.069],.009,'abs',red,7)
}
