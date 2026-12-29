import { Part, type P, plate } from './forge'
import { black, ivory, alloy, charcoal, tangerine, bright } from './finish'

export function suspension(steering:Part,fork:Part) {
  for(const s of [-1,1]){
    const point=(h:number):P=>[.74-(h-.355)*.47101449,h,s*.091]
    const stem=(b:Part,h1:number,h2:number,r:number,color:number,m:'brass'|'polish'|'tube'|'aluminum'|'rubber'|'abs',r2=r)=>
      b.rod(point(h1),point(h2),r,m,color,20,r2)
    stem(steering,.644,1.12,.0297,0xd39745,'brass',.0287)
    stem(steering,.653,.68,.0315,0xe8aa56,'brass')
    stem(steering,.645,.656,.032,0x76604d,'tube')
    stem(steering,.634,.648,.03,black,'rubber',.032)
    stem(steering,1.118,1.127,.029,0xbfbcb0,'polish')
    stem(steering,1.127,1.131,.02,0x52545e,'tube')
    stem(steering,1.131,1.139,.012,s<0?0xbf2614:0x3174a2,'brass')
    stem(steering,1.139,1.142,.0064,0xe4e0d6,'polish')
    stem(fork,.376,.663,.0222,bright,'polish')
    stem(fork,.329,.417,.031,0xa8a499,'aluminum',.025)
    stem(fork,.40,.439,.026,bright,'polish')
    for (const y of [.904,.934,1.075,1.097]){
      stem(steering,y,y+.019,.036,0xcbc6be,'aluminum')
      const [x]=point(y)
      steering.bolt(x-.017,y+.013,s*.123,.0061,s)
    }
    // Curved plastic protectors sweep from axle boss to the lower triple-clamp line.
    const guard=[ [.73,.358],[.763,.376],[.642,.655],[.624,.695],[.594,.711],[.579,.677],
      [.592,.603],[.66,.405],[.683,.365] ] as [number,number][]
    fork.emit(plate(guard,s,.01,()=>.117,.014,.002),'stained',ivory)
    fork.pipe([[.751,.376,s*.107],[.713,.486,s*.106],[.653,.596,s*.115],[.611,.685,s*.113]],
      .014,'number',0xfff3dc,13,6)
    fork.rod([.74,.355,0],[.74,.355,s*.129],.016,'polish',bright,16)
    fork.bolt(.74,.355,s*.129,.014,s)
    fork.bolt(.712,.393,s*.129,.0058,s)
    fork.bolt(.624,.634,s*.129,.005,s)
  }
  for(const y of [.925,1.083]){
    const x=.74-(y-.355)*.471
    steering.box([x,y,0],[.057,.039,.19],'aluminum',0xb4b1ac,.008,.441)
  }
  steering.rod([.358,1.089,.030],[.384,1.078,.030],.011,'tube',0x4e4a44,8)
  steering.rod([.355,1.091,.030],[.364,1.087,.030],.008,'rubber',black,9)
  fork.box([.651,.424,-.065],[.056,.074,.037],'tube',0x87847d,.012,-.42)
  fork.bolt(.636,.439,-.085,.006,-1)
  fork.bolt(.663,.398,-.085,.006,-1)
  fork.pipe([[.652,.449,-.084],[.625,.507,-.103],[.574,.644,-.111],[.539,.725,-.086],[.485,.79,-.09]],.0044,'rubber',black,16,6)
  steering.pipe([[.489,.771,-.087],[.469,.867,-.114],[.432,1.023,-.139],[.405,1.138,-.131],
    [.411,1.168,-.094],[.43,1.138,.016],[.425,1.113,.111],[.371,1.207,.23]],.0043,'rubber',0x222126,36,7)
}

export function controls(b:Part) {
  // Handlebar load path continues through the rubber riser bushings to the triple clamp.
  b.pipe([[.335,1.223,-.405],[.358,1.223,-.275],[.37,1.219,-.187],[.381,1.155,-.09],
    [.384,1.148,0],[.381,1.155,.09],[.37,1.219,.187],[.358,1.223,.275],[.335,1.223,.405]],
    .0142,'tube',0x222125,48,10)
  b.rod([.377,1.213,-.196],[.377,1.213,.196],.009,'tube',0x222126,10)
  b.rod([.377,1.213,-.122],[.377,1.213,.122],.033,'paint',tangerine,24)
  for(const s of [-1,1]){
    b.box([.384,1.119,s*.055],[.041,.058,.032],'tube',0x514e4e,.007)
    b.box([.384,1.154,s*.055],[.054,.022,.033],'aluminum',0x8d8c89,.005)
    for(const dx of [-1,1]){
      b.rod([.384+dx*.019,1.164,s*.055],[.384+dx*.019,1.172,s*.055],.0054,'polish',bright,6)
    }
    b.rod([.377,1.213,s*.119],[.377,1.213,s*.127],.033,'rubber',0x25232a,22,.031)
    b.rod([.377,1.213,s*.127],[.377,1.213,s*.129],.028,'rubber',0x161619,22,.027)
    b.ring([.377,1.213,s*.116],.033,.001,'abs',0xf6752f,22,4)
    const grip=(w:number):P=>[.347-(w-.347)*.166,1.223,s*w]
    const section=(i:number,j:number,r:number,col:number,m:'rubber'|'tube'|'polish'|'abs'|'brass'|'aluminum'='rubber',r2=r,n=14)=>
      b.rod(grip(i),grip(j),r,m,col,n,r2)
    section(.282,.408,.0172,0x272729,'rubber',.0166,20)
    section(.28,.288,.029,0x201f24,'rubber',.025,20)
    section(.287,.296,.022,0x1d1d20,'rubber',.017,20)
    section(.405,.412,.018,0x1f1e22,'rubber',.016,18)
    section(.411,.413,.012,0x141318,'rubber')
    section(.412,.4135,.005,0x413f3e,'tube')
    for(let i=0;i<17;i++){
      section(.297+i*.006,.298+i*.006,.01768-.00003*i,0x19191a,'rubber',.01768-.00003*i,10)
    }
    section(.265,.28,.022,0x1b1b1e,'abs')
    section(.256,.265,.024,0x2d2e32,'tube')
    section(.242,.254,.0188,0xb9b7b6,'polish')
    section(.221,.242,.021,0x222325,'tube')
    section(.206,.219,.0151,0x62625e,'tube')
    b.box([.367,1.24,s*.236],[.035,.044,.045],'aluminum',0x89847b,.007)
    b.box([.365,1.259,s*.236],[.037,.003,.047],'polish',0xada99f,.001)
    b.box([.365,1.264,s*.236],[.039,.009,.049],'rubber',0x232326,.004)
    b.box([.365,1.268,s*.236],[.021,.002,.023],'abs',0x28272a,.001)
    for(const side of [-1,1])b.box([.365+side*.005,1.269,s*.236],[.0011,.0008,.014],'rubber',0x201f20)
    for(const z of [.221,.251]){
      b.rod([.365,1.269,s*z],[.365,1.271,s*z],.003,'tube',alloy,6)
    }
    b.box([.337,1.222,s*.25],[.016,.025,.031],'rubber',charcoal,.003)
    b.box([.327,1.225,s*.252],[.012,.013,.016],'abs',s>0?0xed2e12:0x434347,.003)
    b.rod([.373,1.222,s*.235],[.401,1.224,s*.256],.013,'aluminum',alloy,8)
    b.rod([.405,1.214,s*.256],[.405,1.238,s*.256],.008,'polish',bright,8)
    b.pipe([[.397,1.226,s*.255],[.408,1.222,s*.268],[.411,1.221,s*.301],
      [.404,1.214,s*.335],[.387,1.201,s*.378],[.381,1.197,s*.386]],.0057,'polish',0xc6c5c3,16,7)
    b.ball([.38,1.197,s*.388],[.009,.008,.01],'polish',bright,10,6)
    b.rod([.37,1.245,s*.218],[.388,1.249,s*.194],.006,'tube',0x514f4d,8)
    b.pipe([[.381,1.245,s*.205],[.383,1.25,s*.174],[.349,1.213,s*.118],
      [.344,1.157,s*.072],[.337,1.126,s*.047],[.345,1.044,s*.071],[.415,1.029,s*.054],
      [.431,.967,s*.023]],.0042,'rubber',black,26,7)
    b.rod([.337,1.131,s*.051],[.337,1.109,s*.046],.0057,'tube',0x535251,7)
    b.pipe([[.365,1.236,s*.233],[.382,1.274,s*.197],[.429,1.257,s*.132],[.456,1.171,s*.076],
      [.458,1.078,s*.04],[.412,.982,s*.066]],.0033,'rubber',0x2e2c2a,21,6)
  }
}
