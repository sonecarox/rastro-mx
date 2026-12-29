import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js'
import { Box3, Mesh, Vector3 } from 'three'
import { Part } from './forge'
import { bodywork, frontBody } from './body'
import { wheel } from './wheel'
import { chassis, engine, exhaust, swingarm } from './chassis'
import { controls, suspension } from './steering'
import { bakeContact } from './ambient'
import { poseRearShock } from './suspension'

export function createNativeBike(){
  const frame=new Part('bike')
  const steering=frame.part('steering',[.415,1.045,0])
  const fork=steering.part('fork',[.415,1.045,0])
  const front=fork.part('frontWheel',[.74,.355,0])
  const arm=frame.part('swingarm',[-.165,.49,0])
  const rear=arm.part('rearWheel',[-.74,.335,0])
  wheel(front,true); wheel(rear,false)
  engine(frame); chassis(frame); exhaust(frame); swingarm(arm)
  bodywork(frame); frontBody(steering)
  suspension(steering,fork); controls(steering)
  const root=frame.finish()
  root.updateMatrixWorld(true)
  root.position.y-=new Box3().setFromObject(root,true).min.y
  bakeContact(root)
  const shock=root.getObjectByName('rearShock')!
  poseRearShock(shock,0)
  for(const child of shock.children)if(child instanceof Mesh)child.geometry.rotateX(-shock.rotation.x)
  root.userData={
    unit:'m',forward:'-Z',wheelbase:1.48,grips:[[-.347,1.223,-.347],[.347,1.223,-.347]],
    steeringAxis:[0,.904,.426],suspensionAxis:[0,.904,.426],spinAxis:[-1,0,0]
  }
  return root
}

export async function exportNative(){
  const start=performance.now()
  const root=createNativeBike()
  const generated=performance.now()
  const glb=await new GLTFExporter().parseAsync(root,{binary:true,onlyVisible:true}) as ArrayBuffer
  const exported=performance.now()
  const box=new Box3().setFromObject(root,true)
  return {glb,buildMs:generated-start,exportMs:exported-generated,
    elapsedMs:exported-start,dimensions:box.getSize(new Vector3()).toArray(),minY:box.min.y}
}
