import { Shape, ShapeGeometry } from 'three'
import { type P, type XY, Part, plate, smooth, surface, signedPow, mix } from './forge'
import { black, tangerine, red, ivory, charcoal, bright } from './finish'

/** Hand-drawn original race digits. Embossed 0.4 mm above each number plate. */
function raceNumber(part:Part,fn:(u:number,v:number)=>P) {
  const two = new Shape()
  two.moveTo(.018,.67);two.lineTo(.018,.789)
  two.quadraticCurveTo(.018,1,.229,1)
  two.lineTo(.297,1);two.quadraticCurveTo(.485,1,.485,.81)
  two.lineTo(.485,.739);two.quadraticCurveTo(.485,.589,.392,.485)
  two.lineTo(.224,.302);two.quadraticCurveTo(.18,.251,.18,.211)
  two.lineTo(.18,.177);two.lineTo(.484,.177);two.lineTo(.484,.005)
  two.lineTo(.002,.005);two.lineTo(.002,.178);two.quadraticCurveTo(.002,.315,.103,.432)
  two.lineTo(.252,.601);two.quadraticCurveTo(.302,.663,.302,.727)
  two.lineTo(.302,.779);two.quadraticCurveTo(.302,.837,.245,.837)
  two.quadraticCurveTo(.187,.837,.187,.779);two.lineTo(.187,.67)
  two.closePath()
  const seven=new Shape()
  seven.moveTo(.532,.992);seven.lineTo(1,.992);seven.lineTo(1,.814)
  seven.lineTo(.774,.005);seven.lineTo(.571,.005);seven.lineTo(.807,.818)
  seven.lineTo(.532,.818);seven.closePath()
  for (const shape of [two,seven]) {
    const g=new ShapeGeometry(shape,6),pos=g.getAttribute('position')
    for(let i=0;i<pos.count;i++)pos.setXYZ(i,...fn(pos.getX(i),pos.getY(i)))
    g.computeVertexNormals()
    part.emit(g,'abs',0x131417)
  }
}

function panel(side:number,part:Part) {
  // All three fairing surfaces are planar locally. Parallel stripes follow the same projection.
  const tail=(x:number,y:number)=>.151+.125*(x+.51)+.019*(.807-y)
  const prefix=(x:number,y:number)=>.157+.061*(x+.15)+.087*(.855-y)
  const shield=(x:number,y:number)=>.149-.026*(x-.155)+.010*(.804-y)
  const overlay=(pts:XY[],fn:(x:number,y:number)=>number,dz:number,col:number,r=.0009)=>{
    part.emit(plate(pts,side,0,(x,y)=>fn(x,y)+dz,r,0),'paint',col)
  }
  // The white insert seats on a black flange underneath the back of the orange side cover.
  const num:XY[]=[[-.675,.9],[-.629,.918],[-.565,.916],[-.494,.899],[-.382,.840],
    [-.311,.651],[-.366,.646],[-.562,.703],[-.612,.756]]
  part.emit(plate(num,side,.009,(x,y)=>tail(x,y)-.008,.027,.004),'abs',0x34251d)
  part.emit(plate(num,side,.008,tail,.025,.002),'number',ivory)
  raceNumber(part,(u,v)=>{
    const x=-.492+side*.201*(u-.5)+.024*(v-.5),y=.787+.131*(v-.5)-side*.070*(u-.5)
    return [x,y,side*(tail(x,y)+.011)]
  })
  for (const [x,y] of [[-.367,.668],[-.623,.891]])part.bolt(x,y,side*(tail(x,y)+.010),.0063,side)
  // Triangular intake behind rider's knee.
  part.emit(plate([[-.411,.851],[-.151,.857],[-.193,.792],[-.295,.659],[-.338,.651]],side,.017,
    (x,y)=>tail(x,y)-.034,.022),'abs',0x211e1e)
  const rearWing:XY[]=[[-.777,.936],[-.618,.946],[-.557,.938],[-.241,.853],[-.185,.848],[-.182,.811],
    [-.272,.768],[-.322,.708],[-.342,.676],[-.379,.801],[-.409,.839],[-.53,.893],[-.615,.913],[-.682,.903]]
  part.emit(plate(rearWing,side,.009,(x,y)=>tail(x,y)+.002,.012,.002),'paint',tangerine)
  // Return the top of the side panel to the tank so the graphics don't float from above.
  const seam=rearWing.slice(0,5)
  const lip=surface(32,4,(u,v)=>{
    const t=Math.min(.999999,u)*(seam.length-1),i=Math.floor(t)
    const x=mix(seam[i][0],seam[i+1][0],t-i),y=mix(seam[i][1],seam[i+1][1],t-i)
    return [x,y-.007+.011*Math.sin(v*Math.PI)+v*.012,side*mix(tail(x,y)+.008,.057,v)]
  },side<0)
  part.emit(lip,'paint',tangerine)
  overlay([[-.634,.931],[-.527,.902],[-.574,.906]],tail,.014,0x632a10)
  overlay([[-.523,.899],[-.377,.839],[-.356,.814],[-.431,.864]],tail,.014,0x4d170a)
  // Radiator shrouds intersect along the angular break at the front of the tank.
  const flank:XY[]=[[-.203,.841],[-.112,.876],[.116,.962],[.17,.967],[.24,.918],
    [.322,.867],[.339,.807],[.237,.80],[.082,.839],[-.035,.85],[-.093,.848],[-.174,.812]]
  part.emit(plate(flank,side,.049,(x,y)=>prefix(x,y)-.037,.012,.0025),'paint',tangerine)
  // The front piece wraps in behind the projecting side lip.
  const duct:XY[]=[[.093,.959],[.199,.98],[.229,.935],[.359,.861],[.375,.805],[.255,.764],
    [.213,.667],[.173,.686],[.194,.782],[.061,.83],[-.036,.839],[.068,.9]]
  part.emit(plate(duct,side,.009,shield,.015,.0024),'paint',tangerine)
  // Black air slot, a red return and two tapered ivory lightning shapes.
  overlay([[-.182,.838],[.071,.918],[.238,.888],[.331,.813],[.232,.804],[.071,.88]],prefix,.0157,0x15161a)
  overlay([[-.184,.838],[.047,.899],[.086,.909],[.191,.907],[.079,.919]],prefix,.0164,ivory)
  overlay([[.075,.878],[.33,.825],[.332,.813],[.232,.821]],prefix,.0166,ivory)
  overlay([[.081,.873],[.22,.804],[.246,.803],[.259,.813]],prefix,.0162,0x19191c)
  overlay([[.166,.948],[.27,.88],[.286,.864],[.19,.9]],prefix,.0163,0x301d18)
  overlay([[.223,.92],[.323,.866],[.352,.819],[.295,.876]],shield,.0125,0xff6615)
  overlay([[-.172,.828],[-.05,.86],[.075,.859],[-.016,.849],[-.123,.823]],prefix,.0151,0xec3d04)
  part.bolt(.201,.701,side*(shield(.201,.701)+.012),.0058,side)
  part.bolt(.139,.951,side*(prefix(.139,.951)+.014),.0047,side)
}

function saddle(b:Part) {
  // Ribbed seat loft, using the same spline to drape the anti-slip strips.
  const seat:[number,number,number,number][]=[
    [-.619,.962,.963,.007],[-.593,.944,.983,.093],[-.50,.916,.977,.104],
    [-.349,.873,.959,.097],[-.235,.845,.951,.096],[-.126,.877,.964,.092],
    [-.007,.919,.976,.086],[.092,.951,1.004,.078],[.153,.987,1.02,.05],[.16,1.005,1.007,.008]
  ]
  b.loft(seat,'vinyl',0x25252a,44,22,.57)
  const rows=[0,1,2,3].map(i=>seat.map(row=>row[i]))
  for(let i=0;i<16;i++){
    const point=(i+.25)/21+.105
    const g=surface(3,14,(u,v)=>{
      const t=point+(u-.5)*.007
      const [x,bottom,top,w]=rows.map(row=>smooth(row,t))
      const angle=(v-.5)*Math.PI*1.085
      const d=Math.sin(u*Math.PI)*.00245+.00087
      return [x,mix(bottom,top,.5+.5*signedPow(Math.cos(angle),.57))+d*Math.cos(angle),
        (w+d)*signedPow(Math.sin(angle),.57)]
    },true)
    b.emit(g,'vinyl',0x222226)
  }
}
export function bodywork(b:Part) {
  // Short tank, vent line and screw cap.
  b.loft([[-.256,.827,.842,.023],[-.182,.802,.875,.118],[.103,.746,.978,.13],
    [.235,.818,1.025,.098],[.305,.928,1.004,.057],[.318,.969,.972,.006]],'abs',0x222328,25)
  b.rod([.207,1.008,0],[.203,1.038,0],.047,'abs',black,20,.046)
  b.rod([.203,1.037,0],[.201,1.048,0],.045,'abs',charcoal,20,.04)
  for(let i=0;i<12;i++){
    const a=i*Math.PI/6
    b.box([.203+.046*Math.cos(a),1.031,.046*Math.sin(a)],[.006,.019,.011],'abs',0x151619,0,0,-a)
  }
  b.pipe([[.201,1.044,0],[.20,1.09,0],[.245,1.116,0],[.343,1.117,.015],[.364,1.087,.03]],.004,'rubber',black)
  saddle(b)
  b.loft([[-1.023,.972,.977,.022],[-.98,.973,.982,.064],[-.863,.963,.983,.095],
    [-.703,.926,.968,.097],[-.576,.901,.957,.089],[-.412,.847,.913,.10],[-.361,.879,.88,.022]],'paint',tangerine,38,20,.50)
  b.loft([[-1.009,.968,.971,.025],[-.801,.929,.964,.071],[-.667,.875,.943,.078],
    [-.452,.768,.908,.087],[-.332,.667,.787,.086],[-.31,.652,.658,.031]],'abs',0x2c231f,22,14,.53)
  for(const s of [-1,1])panel(s,b)
}

/** Number board, main fender and the molded lower web turn with the top yoke. */
export function frontBody(b:Part) {
  const fender=b.part('fender',[.455,.9,0])
  fender.loft([[.271,.639,.643,.036],[.306,.642,.708,.082],[.349,.69,.797,.091],[.411,.773,.885,.084],
    [.485,.837,.914,.083],[.61,.863,.931,.079],[.728,.888,.941,.091],[.852,.881,.929,.098],
    [.955,.828,.86,.095],[1.035,.795,.805,.063],[1.053,.793,.796,.018]],'number',tangerine,44,22,.51)
  fender.loft([[.297,.646,.65,.018],[.368,.719,.786,.054],[.429,.795,.857,.065],
    [.52,.832,.874,.059],[.631,.861,.882,.036],[.688,.889,.894,.012]],'number',red,20,14)
  for(const s of [-1,1]){
    fender.pipe([[.506,.871,s*.078],[.632,.898,s*.08],[.746,.918,s*.091],[.852,.903,s*.098],
      [.955,.844,s*.094],[1.034,.8,s*.063]],.0025,'number',0xeb3904,21,5)
    fender.pipe([[.615,.927,s*.047],[.705,.939,s*.045],[.785,.939,s*.041],[.856,.924,s*.033],
      [.917,.883,s*.025],[.982,.835,s*.011]],.0029,'number',0xff500a,22,5)
    b.rod([.479,.868,s*.051],[.466,.936,s*.051],.013,'tube',charcoal,9)
  }
  const xy:XY[]=[[-.102,1.142],[-.038,1.146],[0,1.136],[.042,1.146],[.101,1.142],[.124,1.102],
    [.099,.948],[.076,.906],[.032,.884],[0,.894],[-.032,.884],[-.076,.906],[-.099,.948],[-.124,1.102]]
  const forward=(y:number)=>.525-(y-1.02)*.442
  const g=plate(xy,1,.008,(_x,y)=>forward(y),.014,.003)
  g.rotateY(Math.PI*.5)
  b.emit(g,'number',ivory)
  raceNumber(b,(u,v)=>{
    const y=.942+v*.161
    return [forward(y)+.0126,y,-(u-.5)*.167]
  })
  for(const s of [-1,1]){
    b.rod([.474,1.122,s*.084],[.495,1.122,s*.084],.0046,'polish',bright,7)
  }
  b.box([.456,1.137,0],[.024,.072,.037],'paint',ivory,.005,.446)
}
