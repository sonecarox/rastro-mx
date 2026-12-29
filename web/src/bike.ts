import {
  CanvasTexture, CylinderGeometry, Group, LinearFilter, Matrix4, Mesh, MeshBasicMaterial,
  MeshStandardMaterial, Object3D, PlaneGeometry, SRGBColorSpace, Vector3,
} from 'three'
import {RoundedBoxGeometry} from 'three/addons/geometries/RoundedBoxGeometry.js'
import { meshes, type Library } from './assets'
import { ridingGlove } from './gloves'
import { createProxyBike } from './native/proxy'
import { poseRearShock } from './native/suspension'
import type { RaceView, Ride } from './contracts'

const axis=new Vector3(0,.904,.426).normalize()
function cluster(){
  const root=new Group()
  const black=new MeshStandardMaterial({color:0x13161b,roughness:.37})
  const alloy=new MeshStandardMaterial({color:0x8d8880,metalness:.87,roughness:.26})
  const frame=new Mesh(new RoundedBoxGeometry(.19,.082,.032,2,.009),black)
  const rim=new Mesh(new RoundedBoxGeometry(.163,.071,.004,1,.002),alloy)
  rim.position.z=.016
  const canvas=document.createElement('canvas')
  canvas.width=512;canvas.height=216
  const ctx=canvas.getContext('2d',{alpha:false})!
  const texture=new CanvasTexture(canvas)
  texture.colorSpace=SRGBColorSpace
  texture.minFilter=LinearFilter
  texture.generateMipmaps=false
  const display=new Mesh(new PlaneGeometry(.16,.068),new MeshBasicMaterial({map:texture,toneMapped:false}))
  display.position.z=.0182
  root.add(frame,rim,display)
  for (const side of [-1,1])for(const h of [-1,1]){
    const screw=new Mesh(new CylinderGeometry(.0035,.0035,.003,6),alloy)
    screw.position.set(.087*side,.027*h,.016)
    screw.rotation.x=Math.PI/2
    root.add(screw)
  }
  root.rotation.x=-.61
  root.position.set(0,.177,.078)
  let stamp=-1
  const paint=(r:Ride)=>{
    const speed=Math.round(r.speed*3.6),rpm=Math.round(r.rpm),hot=r.rpm>11600
    const next=(speed*10+r.gear)*20000+rpm
    if(next===stamp)return
    stamp=next
    ctx.fillStyle=hot?'#3e1004':'#0d1718';ctx.fillRect(0,0,512,216)
    ctx.fillStyle='#c8d7c9'
    ctx.font='bold 24px Arial'
    ctx.fillText('RPM',14,33)
    for(let i=0;i<32;i++){
      ctx.fillStyle=i/32<r.rpm/13200?(i>27?'#ff3a08':i>21?'#ffaf21':'#d3f5ce'):'#37403d'
      const h=14+i*.39
      ctx.fillRect(81+i*13.1,35-h,10,h)
    }
    ctx.font='italic 900 156px "Barlow Condensed", Arial'
    ctx.textAlign='right'
    ctx.fillStyle='#effee5'
    ctx.fillText(String(speed).padStart(2,'0'),213,173,201)
    ctx.fillStyle='#adc2b8'
    ctx.font='bold 29px Arial'
    ctx.fillText('km/h',328,172)
    ctx.font='bold 27px "IBM Plex Mono", monospace'
    ctx.fillText(String(rpm),330,88)
    ctx.fillStyle=hot?'#ff3511':'#ff661a';ctx.fillRect(355,52,139,149)
    ctx.fillStyle='#120e0a';ctx.font='italic 900 139px "Barlow Condensed",Arial'
    ctx.textAlign='center'
    ctx.fillText(String(r.gear),422,175)
    ctx.textAlign='left'
    ctx.fillStyle='#43504b';ctx.fillRect(15,192,307,4)
    ctx.fillStyle='#ff6a20';ctx.fillRect(15,192,Math.min(307,r.rpm/13200*307),4)
    texture.needsUpdate=true
  }
  return {root,paint}
}

function controls(wide:boolean,tripoGlove?:Group){
  const root=new Group()
  root.name='Piloto'
  const hands:Group[]=[]
  const {palm,arm}=ridingGlove(!!tripoGlove)
  for(const side of [-1,1]){
    const pivot=new Group()
    pivot.name=side<0?'Embreagem':'Acelerador'
    if(wide){
      if(side===1)pivot.position.set(.462,.184,.074)
      else pivot.position.set(-.454,.183,.071)
    }else pivot.position.set(side*.347,.178,.071)
    pivot.rotation.y=wide?(side===1?-.22:.14):-side*.166
    pivot.scale.x=side
    if(tripoGlove){
      // The Studio cuff points diagonally down and back. Place its palm at
      // the bar, rotating the complete export as one piece about the grip.
      const wrist=new Group(),glove=tripoGlove.clone()
      const a=.655,b=Math.sqrt(1-a*a)
      glove.quaternion.setFromRotationMatrix(new Matrix4().makeBasis(
        new Vector3(0,1,0),new Vector3(a,0,-b),new Vector3(-b,0,-a)))
      glove.position.set(-.313*.214,.005,.455*.214)
      wrist.position.set(.006,.010,.013)
      wrist.rotation.set(-.43,-.025,.14,'YXZ')
      wrist.add(glove,arm.clone())
      pivot.add(wrist)
      hands.push(wrist)
    } else {
      const hand=palm.clone()
      pivot.add(arm.clone(),hand)
      hands.push(hand)
    }
    root.add(pivot)
  }
  const meter=cluster()
  if(wide)meter.root.position.set(0,.18,.083)
  root.add(meter.root)
  return {root,meter,hands}
}
function simpleHands(){
  const root=new Group()
  const mat=new MeshStandardMaterial({color:0x2b3032,roughness:.77})
  const cloth=new MeshStandardMaterial({color:0xa9381a,roughness:.64})
  for(const s of [-1,1]){
    const hand=new Mesh(new RoundedBoxGeometry(.112,.092,.129,1,.022),mat)
    hand.position.set(.347*s,.184,.094)
    const wrist=new Vector3(.347*s,.17,.114)
    const elbow=new Vector3(.46*s,.035,.52)
    const axis=wrist.clone().sub(elbow)
    const sleeve=new Mesh(new CylinderGeometry(.049,.089,axis.length(),8),cloth)
    sleeve.quaternion.setFromUnitVectors(new Vector3(0,1,0),axis.normalize())
    sleeve.position.lerpVectors(wrist,elbow,.5)
    root.add(hand,sleeve)
  }
  return root
}
function rig(model:Group){
  const root=model.clone()
  meshes(root,m=>{m.castShadow=m.receiveShadow=true})
  const find=(part:string)=>root.getObjectByName(part)
  let steering=find('steering')
  if(!steering){
    steering=new Group()
    steering.position.set(0,1.045,-.415)
    root.add(steering)
  }
  const front=find('frontWheel'),rear=find('rearWheel'),fork=find('fork')
  const swingarm=find('swingarm'),shock=find('rearShock'),fender=find('fender')
  const origin=fork?.position.clone()
  function move(r:Ride){
    steering!.quaternion.setFromAxisAngle(axis,-r.steer*(.1+.2/(1+r.speed*.4)))
    if(front)front.rotation.x=-r.spin*.96
    if(rear)rear.rotation.x=-r.spin
    if(fork&&origin)fork.position.copy(origin).addScaledVector(axis,Math.max(fork.userData.minimumTravel??-.06,Math.min(fork.userData.maximumTravel??.123,r.front-.09)))
    if(swingarm)swingarm.rotation.x=-Math.max(swingarm.userData.minimumTravel??-.09,Math.min(swingarm.userData.maximumTravel??.20,r.rear-.09))/.575
    if(shock&&swingarm)poseRearShock(shock,swingarm.rotation.x)
    if(fender)fender.position.y=(fender.userData.rest??=fender.position.y)+(r.front-.09)*.13
  }
  return {root,steering,move}
}

export function createBike(library:Library){
  const root=new Group()
  root.name='MX 27'
  const detailed=rig(library.models.bike??library.native??createProxyBike())
  const proxy=rig(createProxyBike())
  const rider=controls(!!library.models.bike,library.models.glove)
  const blocks=simpleHands()
  const small=cluster()
  detailed.steering.add(rider.root);proxy.steering.add(blocks,small.root)
  root.add(detailed.root,proxy.root)
  // Keep the readout steady when switching between different steering pivots.
  root.updateMatrixWorld(true)
  const pose=new Matrix4().copy(proxy.steering.matrixWorld).invert().multiply(rider.meter.root.matrixWorld)
  pose.decompose(small.root.position,small.root.quaternion,small.root.scale)
  let gas=0
  const update=(view:RaceView,t:number,dt:number)=>{
    const {ride:r,phase,detailed:enabled}=view
    root.position.set(r.x,r.y,r.z)
    root.rotation.set(r.pitch,-r.yaw,-r.lean,'YXZ')
    detailed.root.visible=enabled
    proxy.root.visible=!enabled
    const visible=phase!=='menu'
    rider.root.visible=blocks.visible=small.root.visible=visible
    if(enabled)detailed.move(r)
    else proxy.move(r)
    if(!visible)return
    if(enabled){
      gas+=(view.input.gas-gas)*(1-Math.exp(-15*dt))
      rider.hands[1].rotation.x=library.models.glove ? -.43+.055*gas : .24*gas
      rider.hands[0].rotation.x=library.models.glove ? -.43-.04*view.input.rear : .065*view.input.rear
      rider.meter.paint(r)
    } else small.paint(r)
  }
  return {root,update}
}
