import RAPIER from '@dimforge/rapier3d-compat'
import { Euler, Quaternion } from 'three'
import type { BikeSim, Controls, Ride, Sample, Surface, Track } from './contracts'
import { angle, mix, sat, smooth } from './track'

const GRAVITY=9.81
const MASS=184 // kg, machine plus rider
const AXLE=.74
const HUB_HEIGHT=.62 // chassis pivot above the ground at static sag
const SAG=.09, STROKE=.29
// Neutral eye pose in bike coordinates. FOV is controlled by the renderer.
export const riderView={y:1.79,z:.13,pitch:-.37}
const BAR_HEIGHT=1.213, BAR_FORWARD=.377
const IDLE=2050, REDLINE=13200
const SPEEDS=[0,11.8,16.9,22.8,28.5,35.1] // m/s at the rev limiter
const PRESET: Record<Surface,{grip:number;roll:number;damping:number;rough:number}> = {
  soil:   {grip:1,   roll:.36, damping:16, rough:.65},
  gravel: {grip:.84, roll:.56, damping:12, rough:1},
  mud:    {grip:.73, roll:1.1, damping:9,  rough:.8},
  water:  {grip:.63, roll:1.7, damping:7,  rough:.45}
}
const bound=(n:number,limit:number)=>Math.min(limit,Math.max(-limit,n))
const approach=(a:number,b:number,rate:number,dt:number)=>mix(a,b,-Math.expm1(-rate*dt))

let ready:Promise<void>|undefined

/** One world per simulation. Static geometry and WASM stay alive across respawns. */
export async function createSim(track:Track):Promise<BikeSim> {
  ready??=RAPIER.init()
  await ready
  return new Motorcycle(track)
}

/** Each fork/shock has its own ray against the exact course collision mesh. */
class Spring {
  private ray=new RAPIER.Ray({x:0,y:0,z:0},{x:0,y:-1,z:0})
  height=NaN
  compression=SAG
  force=0
  strike=0
  grounded=false
  constructor(readonly offset:number) {}

  reset() {
    this.height=NaN
    this.compression=SAG
    this.grounded=true
    this.force=this.strike=0
  }

  sample(dt:number,terrain:RAPIER.Collider,ride:Ride,vertical:number,pitchRate:number) {
    const arm=this.offset*Math.cos(ride.pitch)
    const y=ride.y+HUB_HEIGHT+this.offset*Math.sin(ride.pitch)
    const origin=this.ray.origin
    origin.x=ride.x+arm*Math.sin(ride.yaw)
    origin.z=ride.z-arm*Math.cos(ride.yaw)
    origin.y=y+.45
    const distance=terrain.castRay(this.ray,9,true)
    const h=distance<0 ? NaN : origin.y-distance
    const delta=Number.isFinite(h+this.height) ? bound((h-this.height)/dt,12) : 0
    this.height=h
    const travel=distance<0 ? 0 : SAG+HUB_HEIGHT+.45-distance
    const closing=delta-(vertical+pitchRate*arm)
    const hadContact=this.grounded
    this.grounded=travel>0
    this.compression=Math.min(STROKE,Math.max(0,travel))
    this.strike=this.grounded&&!hadContact ? Math.max(0,closing) : 0
    // Force per unit sprung mass. The final third of stroke is progressive
    // and compression is more heavily damped than rebound.
    const spring=this.compression*GRAVITY/(2*SAG)+2200*Math.max(0,travel-.185)**2
    const damping=closing*(closing>0 ? 9.1 : 8.25)
    this.force=this.grounded ? Math.max(0,Math.min(88,spring+damping)) : 0
  }
}

class Motorcycle implements BikeSim {
  readonly state:Ride={
    s:0,d:0,speed:0,rpm:IDLE,gear:1,yaw:0,pitch:0,lean:0,steer:0,x:0,y:0,z:0,
    airborne:false,front:SAG,rear:SAG,surface:'soil',crash:false,impact:0,spin:0,slip:0,
    camera:{x:0,y:0,z:0,yaw:0,pitch:0,roll:0}
  }

  private world=new RAPIER.World({x:0,y:-GRAVITY,z:0})
  private events=new RAPIER.EventQueue(true)
  private terrain:RAPIER.Collider
  private body:RAPIER.RigidBody
  private front=new Spring(AXLE)
  private rear=new Spring(-AXLE)
  private rotation=new Quaternion()
  private euler=new Euler(0,0,0,'YXZ')
  private pitchRate=0
  private yawRate=0
  private leanRate=0
  private gearTime=0
  private airtime=0
  private motorPhase=0
  private headPitch=0
  private headBank=0
  private headYaw=0
  private headLift=0
  private headSpeed=0
  private hitRail=false
  private prevVy=0

  constructor(private track:Track) {
    const world=this.world
    world.timestep=1/120
    const {vertices,indices}=track.collider()
    this.terrain=world.createCollider(RAPIER.ColliderDesc.trimesh(vertices,indices).setFriction(.15))
    for(const b of track.barriers) {
      world.createCollider(RAPIER.ColliderDesc.cuboid(b.w/2,b.h/2,b.l/2)
        .setTranslation(b.x,b.y,b.z)
        .setRotation({x:0,y:-Math.sin(b.yaw/2),z:0,w:Math.cos(b.yaw/2)}))
    }

    // The rider stabilizes roll and the bar sets yaw. Pitch is integrated
    // from the front/rear spring moments. Rapier solves all translation,
    // gravity, CCD, terrain bottom-outs and collisions against the rails.
    this.body=world.createRigidBody(RAPIER.RigidBodyDesc.dynamic()
      .setCanSleep(false).setCcdEnabled(true).lockRotations())
    const shape=(desc:RAPIER.ColliderDesc,mass:number)=>world.createCollider(
      desc.setFriction(.08).setRestitution(0).setMass(mass)
        .setActiveEvents(RAPIER.ActiveEvents.COLLISION_EVENTS),this.body)
    shape(RAPIER.ColliderDesc.roundCuboid(.195,.19,.46,.075),MASS-18)
    for(const z of [-AXLE,AXLE]) {
      shape(RAPIER.ColliderDesc.ball(.195).setTranslation(0,-.225,z),9)
    }
    // Rapier builds its first broad phase for all 2,000 barriers lazily.
    // Run a stationary tick during loading, before any countdown or lap clock.
    this.reset(0)
    this.step(world.timestep,{gas:0,brake:0,rear:0,steer:0})
    this.reset(0)
  }

  private orient() {
    const r=this.state
    this.body.setRotation(this.rotation.setFromEuler(this.euler.set(r.pitch,-r.yaw,-r.lean,'YXZ')),true)
  }

  reset(s:number) {
    const r=this.state, p=this.track.sample(s)
    const f=this.track.sample(s+AXLE), b=this.track.sample(s-AXLE)
    const pitch=Math.atan((f.y-b.y)/(2*AXLE))
    Object.assign(r,{
      s:p.s,d:0,x:p.x,y:(f.y+b.y)*.5,z:p.z,yaw:p.yaw,pitch,lean:0,
      speed:0,steer:0,rpm:IDLE,gear:1,slip:0,spin:0,impact:0,airborne:false,
      front:SAG,rear:SAG,crash:false,surface:p.surface
    })
    this.body.setTranslation({x:p.x,y:r.y+HUB_HEIGHT,z:p.z},true)
    this.body.setLinvel({x:0,y:0,z:0},true)
    this.body.setAngvel({x:0,y:0,z:0},true)
    this.front.reset()
    this.rear.reset()
    this.orient()
    this.events.clear()
    this.leanRate=this.yawRate=this.pitchRate=this.gearTime=this.airtime=this.motorPhase=0
    this.headBank=this.headLift=this.headSpeed=this.prevVy=0
    this.headPitch=pitch*.78
    this.headYaw=p.yaw
    this.hitRail=false
    this.positionEyes(0,0)
  }

  private drive(dt:number,speed:number,gas:number) {
    const r=this.state
    this.gearTime=Math.max(0,this.gearTime-dt)
    const old=r.gear
    const ratio=speed/SPEEDS[old]
    if(this.gearTime===0 && !r.airborne) {
      if(old<5&&ratio>.914) r.gear++
      else if(old>1&&speed<SPEEDS[old-1]*.706) r.gear--
      if(r.gear!==old) this.gearTime=.165
    }
    const clutch=IDLE+gas*3300
    let target=Math.max(clutch,REDLINE*speed/SPEEDS[r.gear])
    if(r.airborne) target=mix(target,REDLINE,gas*.62)
    r.rpm=approach(r.rpm,Math.min(REDLINE,target),17,dt)
    const normalized=r.rpm/REDLINE
    // 250 cc torque plateau, auto-clutch at low speed and brief ignition
    // cut on upshifts. Wheel torque falls with taller gear ratios.
    const torque=19+9*Math.sin(sat((normalized-.16)/.96)*Math.PI)-6*smooth(.85,1,normalized)
    const reduction=REDLINE*Math.PI/30*.337/SPEEDS[r.gear]
    const shift=this.gearTime>.065 ? .18 : 1
    const cutoff=1-smooth(.965,1.005,speed/SPEEDS[r.gear])
    return gas*torque*reduction*.88*shift*cutoff/(MASS*.337)
  }

  private checkImpact=(a:number,b:number,started:boolean)=>{
    if(started&&a!==this.terrain.handle&&b!==this.terrain.handle) this.hitRail=true
  }

  step(dt:number,input:Controls) {
    const r=this.state
    if(r.crash || !(dt>0)) return
    this.world.timestep=dt
    const v=this.body.linvel()
    const p=this.track.sample(r.s,r.d)
    const surface=PRESET[p.surface]
    this.front.sample(dt,this.terrain,r,v.y,this.pitchRate)
    this.rear.sample(dt,this.terrain,r,v.y,this.pitchRate)
    r.front=this.front.compression
    r.rear=this.rear.compression
    const n=Number(this.front.grounded)+Number(this.rear.grounded)
    this.airtime=n ? 0 : this.airtime+dt
    r.airborne=this.airtime>.038
    const landing=Math.max(this.front.strike,this.rear.strike)
    r.impact=Math.max(r.impact*Math.exp(-10*dt),sat((landing-1.2)/6.2))

    const brake=sat(input.brake), rear=sat(input.rear)
    const throttle=sat(input.gas)*(1-brake)
    const steer=bound(input.steer,1)
    r.steer=approach(r.steer,steer,Math.abs(steer)<.05 ? 17 : 11,dt)
    const speed=Math.hypot(v.x,v.z)
    const grip=surface.grip*(1-.29*smooth(p.halfWidth-.65,p.halfWidth+.65,Math.abs(r.d)))
    const bank=bound(-Math.sign(r.steer)*p.bank*GRAVITY,1.6)
    const maxLateral=16*grip+bank
    const rate=Math.min(speed*.29,1.29,maxLateral/Math.max(speed,1))
    const turn=r.steer*rate*(1+.28*rear)
    const airControl=n===0 ? .14 : n===1 ? .68 : 1
    // No path-following force. The steering command alone changes heading.
    this.yawRate=approach(this.yawRate,turn*airControl,n===0 ? 3.5 : 15,dt)
    r.yaw+=this.yawRate*dt
    const sn=Math.sin(r.yaw),cs=Math.cos(r.yaw)
    const forward=v.x*sn-v.z*cs
    const lateral=v.x*cs+v.z*sn
    const torque=this.drive(dt,Math.max(0,forward),throttle)
    const traction=grip*9.2
    const drive=this.rear.grounded ? Math.min(torque,traction)*(1-.93*rear) : 0
    const braking=this.front.grounded ? brake*11.8*grip : 0
    const rearBrake=this.rear.grounded ? Math.max(rear*5.9,brake*2.8)*grip : 0
    const load=braking+rearBrake
    const drag=.0039*speed*speed+(n ? surface.roll+(1-throttle)*1.1+Math.abs(r.steer)*speed*.027 : 0)
    const gradient=this.groundPitch(p.pitch)
    const grade=n ? GRAVITY*Math.sin(gradient) : 0
    // A slipping clutch holds the bike when stopped on a slope.
    const hill=grade*smooth(0,1.3,speed+throttle)
    const acceleration=Math.max(-forward/dt,drive-load-drag-hill)
    const gripSide=maxLateral*(1-.60*rear)*(n===2?1:n===1?.71:0)
    const sideForce=bound(-lateral*surface.damping*(1-.76*rear),gripSide)
    const lift=this.front.force+this.rear.force
    const impulse=MASS*dt
    this.body.applyImpulse({
      x:impulse*(sn*acceleration+cs*sideForce),
      y:impulse*lift,
      z:impulse*(sn*sideForce-cs*acceleration)
    },true)
    r.slip=approach(r.slip,sat(Math.abs(lateral)/4.6 + rear*smooth(1,8,speed)*.7 +
      Math.max(0,torque-traction)/22),12,dt)
    r.spin+=dt*speed/.341*(1-rear*.9)

    this.attitude(dt,speed,acceleration,n,gradient)
    this.orient()
    this.world.step(this.events)
    this.events.drainCollisionEvents(this.checkImpact)
    const pos=this.body.translation(), velocity=this.body.linvel()
    r.x=pos.x
    r.z=pos.z
    r.y=pos.y-HUB_HEIGHT
    r.speed=Math.hypot(velocity.x,velocity.z)
    const near=this.track.nearest(r.x,r.z,r.s)
    r.s=near.s
    r.d=near.d
    const next=this.track.sample(r.s,r.d)
    r.surface=next.surface
    r.crash=this.fallen(next,landing)
    this.positionEyes(dt,velocity.y)
  }

  private groundPitch(fallback:number) {
    const rise=this.front.height-this.rear.height
    return Number.isFinite(rise) ? Math.atan(rise/(2*AXLE)) : fallback
  }

  private attitude(dt:number,speed:number,acceleration:number,contacts:number,grade:number) {
    const r=this.state
    // The rider bends at the hips on hard landings. This limits the moment
    // transmitted by one front-wheel hit and keeps both tires near the dirt.
    const pitchMoment=bound((this.front.force-this.rear.force)*AXLE,15)+bound(acceleration,13)*.34
    if(contacts) {
      const balance=contacts===1 ? 35*(grade-r.pitch)-5*this.pitchRate : 0
      this.pitchRate+=(pitchMoment/.49-2.5*this.pitchRate+balance)*dt
    } else this.pitchRate+=(-.38-3.1*this.pitchRate)*dt
    this.pitchRate=bound(this.pitchRate,1.38)
    r.pitch=bound(r.pitch+this.pitchRate*dt,.59)
    const lean=bound(Math.atan2(this.yawRate*speed,GRAVITY)*.78,.73)
    const target=contacts ? lean : r.lean*.88
    this.leanRate+=((target-r.lean)*88-this.leanRate*15)*dt
    r.lean+=this.leanRate*dt
  }

  private fallen(p:Sample,landing:number) {
    const r=this.state
    return this.hitRail || Math.abs(r.d)>p.halfWidth+1.38 ||
      r.y<p.y-.48 || landing>13 || !Number.isFinite(r.x+r.y+r.z)
  }

  private positionEyes(dt:number,vertical:number) {
    const r=this.state, c=r.camera
    // The anchor is the actual steering stem. Rotate it with the chassis
    // (Three.js YXZ) before adding the rider's independently damped head.
    this.headPitch=approach(this.headPitch,r.pitch*.78,10,dt)
    this.headBank=approach(this.headBank,r.lean*.46,12,dt)
    this.headYaw+=angle(r.yaw-this.headYaw)*(-Math.expm1(-26*dt))
    const vy=bound(vertical-this.prevVy,1.8)
    this.prevVy=vertical
    this.headSpeed+=(-this.headLift*180-this.headSpeed*21)*dt-vy*.18
    this.headLift=bound(this.headLift+this.headSpeed*dt,.054)
    this.motorPhase+=r.rpm*Math.PI*dt/120
    const vibration=.0012*Math.sin(this.motorPhase)+.001*PRESET[r.surface].rough*Math.sin(r.spin*2)
    const yBody=BAR_HEIGHT*Math.cos(r.lean)
    const xBar=BAR_HEIGHT*Math.sin(r.lean)
    const yBar=yBody*Math.cos(r.pitch)+BAR_FORWARD*Math.sin(r.pitch)
    const zBar=yBody*Math.sin(r.pitch)-BAR_FORWARD*Math.cos(r.pitch)
    const eyeRise=riderView.y-BAR_HEIGHT, eyeBack=riderView.z+BAR_FORWARD
    const xDelta=eyeRise*Math.sin(this.headBank)
    const yDelta=eyeRise*Math.cos(this.headBank)+this.headLift+vibration
    const yHead=yDelta*Math.cos(this.headPitch)-eyeBack*Math.sin(this.headPitch)
    const zHead=yDelta*Math.sin(this.headPitch)+eyeBack*Math.cos(this.headPitch)
    c.x=r.x+Math.cos(r.yaw)*xBar-Math.sin(r.yaw)*zBar +
        Math.cos(this.headYaw)*xDelta-Math.sin(this.headYaw)*zHead
    c.y=r.y+yBar+yHead
    c.z=r.z+Math.sin(r.yaw)*xBar+Math.cos(r.yaw)*zBar +
        Math.sin(this.headYaw)*xDelta+Math.cos(this.headYaw)*zHead
    c.pitch=this.headPitch+riderView.pitch
    c.roll=this.headBank
    c.yaw=this.headYaw
  }

  dispose() {
    this.events.free()
    this.world.free()
  }
}
