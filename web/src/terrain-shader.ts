// Extra channels on the same indexed ribbon that drives the tyre contacts.
// Pebbles, ruts and needle litter are in metre-space, not normalized lap space.
export const terrainVaryings = /* glsl */ `
  varying vec4 mxGround;
  varying vec2 mxTrack;
  varying vec3 mxWorld;
`
export const terrainUniforms = /* glsl */ `
  uniform sampler2D roadColor,soilColor,looseColor,forestColor;
  uniform sampler2D roadArm,soilArm,looseArm;
  uniform sampler2D soilNormal,looseNormal,forestNormal;
  uniform sampler2D mxReflection;
  uniform sampler2D mxCanopyAO;
  uniform float mxHasAO;
  uniform mat4 mxRefProjection;
  uniform float mxClock,mxRefStrength;
  uniform vec4 mxTyres;
  float mxHash(vec2 p) {
    vec3 q=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
    q+=dot(q,q.yzx+19.19);
    return fract((q.x+q.y)*q.z);
  }
  float mxNoise(vec2 p) {
    vec2 f=fract(p);f=f*f*(3.-2.*f);
    vec2 i=floor(p);
    return mix(mix(mxHash(i),mxHash(i+vec2(1.,0.)),f.x),
               mix(mxHash(i+vec2(0.,1.)),mxHash(i+1.),f.x),f.y);
  }
  vec2 drops(vec2 uv) {
    vec2 u=uv*2.75;
    vec2 cell=floor(u);
    float k=mxHash(cell);
    vec2 center=vec2(.22+.56*k,.22+.56*mxHash(cell+7.));
    vec2 v=fract(u)-center;
    float d=length(v);
    float t=fract(mxClock*(1.35+k*.6)+mxHash(cell+5.));
    float radial=d-t*.5;
    float wet=exp(-abs(radial)*17.)*sin(radial*84.)*(1.-t);
    return wet*v/(d+.003)*(1.-smoothstep(.22,.35,d));
  }
`
export const terrainBase = /* glsl */ `
  vec2 ds=mxTrack, wp=mxWorld.xz;
  float clouds=mxNoise(wp*.36);
  float stones=mxNoise(ds*3.5);
  float patchy=mxNoise(wp*1.83);
  float leafEdge=mxGround.x+(.5-clouds)*1.42+(.5-stones)*.61+(.5-patchy)*.44;
  float forest=smoothstep(-.81,.48,leafEdge);
  float loose=smoothstep(.08,.94,mxGround.y+(.5-clouds)*.52);
  float mud=smoothstep(.1,.92,mxGround.z+(.5-clouds)*.56);
  float smallPool=smoothstep(.72,.94,clouds+.09*patchy+.04*stones)*.39;
  float pooled=mxGround.w+(patchy-.5)*.19+(stones-.5)*.12;
  float water=smoothstep(.062,.136,pooled)*(1.-forest)*smoothstep(.0,.085,mxGround.w);
  float damp=(.15+.64*clouds+.2*patchy);
  float lane=ds.x+.37*sin(ds.y*.128)+.61*sin(ds.y*.047+.6);
  vec2 roadUV=vec2(lane/.98,ds.y*.92)/4.7;
  vec2 soilUV=(ds+.08*vec2(sin(ds.y*.8),sin(ds.x*1.1)))/2.84;
  vec2 rockUV=ds/4.95;
  vec2 leafUV=wp*.275;
  float roadBlend=clamp(.2+mud*.42+.53*(mxNoise(wp*.31+67.)-.31),.07,.92);
  vec3 rd=mix(texture2D(roadColor,roadUV).rgb*vec3(1.15,1.28,1.49),
              texture2D(soilColor,soilUV).rgb*vec3(.86,.83,.77),roadBlend);
  vec3 gravel=texture2D(looseColor,rockUV*1.44).rgb*vec3(.85,.785,.707);
  vec3 shade=texture2D(forestColor,leafUV).rgb*vec3(.387,.54,.355);
  vec2 arms=mix(mix(texture2D(roadArm,roadUV).rg,texture2D(soilArm,soilUV).rg,roadBlend),
                texture2D(looseArm,rockUV*1.44).rg,loose);
  arms=mix(arms,vec2(.82,.84),forest);
  // Parallel tyre cuts break into uneven chevrons as the bikes drift off line.
  float bands=abs(fract(lane*.56+.026*cos(ds.y*1.5+lane*3.))-.5);
  float line=1.-smoothstep(.019,.051,bands);
  float tread=(.2+.8*smoothstep(-.4,.12,sin(ds.y*43.+bands*66.)))*line;
  float trackGroove=(1.-smoothstep(.03,.13,bands))*.45+.42*tread;
  trackGroove*=smoothstep(0.,.19,clouds)*(1.-smoothstep(12.,32.,vViewPosition.z));
  vec3 dirt=mix(rd,gravel,loose*(.66+.32*clouds)+.27*smoothstep(-1.9,-.22,leafEdge)*(1.-loose));
  dirt*=mix(1.05,.58,mud)*(.92-.25*trackGroove+.14*clouds+.08*stones);
  float film=max(water,smallPool*(1.-loose)*(1.-forest));
  vec3 base=mix(dirt,shade,forest);
  base*=.72+.28*arms.r;
  base*=.76+.34*mxNoise(wp*.107)+.19*patchy;
  base*=1.-.14*smoothstep(-1.4,.25,leafEdge);
  base*=mix(1.,texture2D(mxCanopyAO,vec2(ds.y/2000.,.5+ds.x/48.)).r,mxHasAO);
  base=mix(base,vec3(.021,.026,.024),film*.79);
  // Occlusion is narrow across the tyres and longer down the wheelbase.
  vec2 toBike=wp-.5*(mxTyres.xy+mxTyres.zw);
  vec2 direction=normalize(mxTyres.xy-mxTyres.zw);
  float axle=abs(dot(toBike,direction));
  float side=dot(toBike,vec2(-direction.y,direction.x));
  float contact=exp(-48.*(axle-.74)*(axle-.74)-82.*side*side);
  float underbody=exp(-1.4*axle*axle-5.8*side*side);
  base*=(1.-.56*contact)*(1.-.47*underbody);
  diffuseColor.rgb*=base;
`
export const terrainRoughness = /* glsl */ `
  float dryRough=.27+arms.g*.38-damp*.15-mud*.14+loose*.14-.092*trackGroove;
  float roughnessFactor=mix(clamp(dryRough,.18,.82),.69,forest);
  roughnessFactor=mix(roughnessFactor,.085,film);
`
export const terrainNormals = /* glsl */ `
  vec3 mxN=mix(mix(texture2D(normalMap,roadUV).xyz,texture2D(soilNormal,soilUV).xyz,roadBlend),
               texture2D(looseNormal,rockUV*1.44).xyz,loose);
  mxN=mix(mxN,texture2D(forestNormal,leafUV).xyz,forest)*2.-1.;
  mxN.xy*=mix(.76,1.06,forest);
  vec2 rings=vec2(0.);
  if(film>.025) {
    rings=drops(wp)+drops(wp*1.2+vec2(17.,31.))*.67;
    mxN=mix(mxN,vec3(rings*.115+vec2(sin(ds.y*17.+mxClock*2.),cos(ds.x*32.+mxClock*1.4))*.006,1.),film);
  }
  normal=normalize(tbn*mxN);
`
export const terrainWater = /* glsl */ `
  if (film>.02 && mxRefStrength>.0) {
    vec4 pos=mxRefProjection*vec4(mxWorld,1.);
    vec2 tex=pos.xy/pos.w*.5+.5+rings*.022+mxN.xy*.009;
    vec2 edges=smoothstep(vec2(.005),vec2(.075),min(tex,vec2(1.)-tex));
    tex=clamp(tex,vec2(.003),vec2(.997));
    vec2 pixel=1./vec2(textureSize(mxReflection,0));
    vec3 reflected=texture2D(mxReflection,tex).rgb*.36;
    vec2 a=pixel*vec2(.87,.52),b=pixel*vec2(-.52,.87);
    reflected+=.16*(texture2D(mxReflection,tex-a).rgb+texture2D(mxReflection,tex+a).rgb
      +texture2D(mxReflection,tex-b).rgb+texture2D(mxReflection,tex+b).rgb);
    float f=pow(1.-max(0.,dot(normal,normalize(vViewPosition))),3.);
    float strength=(.24+.72*f)*film*mxRefStrength*edges.x*edges.y;
    outgoingLight=mix(outgoingLight,reflected*vec3(.78,.86,.89)+diffuseColor.rgb*.31,strength);
  }
  outgoingLight*=(1.-.84*contact)*(1.-.54*underbody);
`
