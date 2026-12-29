import {Box3, Group, Mesh, Quaternion, Vector3} from 'three'

// The IDs below name existing tripo_part_N objects in the segmented P2 export.
// Some supports, cables and spokes share a mesh with another component.
// They remain attached to their source mesh at every pose.
const sets={
  bars:[4,31,32,36,37,39,40,74,83,116,130],
  upper:[15,30,55,57,70,72,84],
  plate:[48],
  fender:[25],
  lower:[8,23,43,45,46,49,50,52,59,60,80,81,93,108,135],
  front:[0,10,19,22,41,54,61,76,112,115,131,139,143],
  arm:[6,26,33,35,38,79,94],
  rear:[2,7,9,16,28,34,78,104,107,117,119,120,121,122,123,124,125,126,127,128,129,136],
}
const v=(x:number,y:number,z:number)=>new Vector3(x,y,z)
const straighten=(normal:Vector3)=>new Quaternion().setFromUnitVectors(normal.normalize(),v(1,0,0))

function pivot(parent:Group,name:string,pos=new Vector3()) {
  const group=new Group()
  group.name=name
  group.position.copy(pos)
  parent.add(group)
  return group
}

function metric(wrapper:Group){
  wrapper.updateMatrixWorld(true)
  const box=new Box3().setFromObject(wrapper,true)
  const center=box.getCenter(new Vector3())
  const length=box.max.z-box.min.z
  if(!(length>0&&Number.isFinite(length)))throw new Error('Comprimento inválido na moto do Studio')
  const k=2.17/length
  wrapper.scale.setScalar(k)
  wrapper.position.set(-center.x*k,-box.min.y*k,-center.z*k)
  wrapper.updateMatrixWorld(true)
}

/** Studio exported this bike with its steering turned to the right. Restore a
 * neutral pose using rigid transforms of complete source nodes. Clone hierarchy
 * only: positions, UVs, index buffers, material objects and maps stay untouched. */
export function prepareStudioBike(src:Group):Group {
  const root=new Group()
  root.name='tripo_bike'
  const assembly=pivot(root,'studio_assembly')
  const shell=pivot(assembly,'studio_frame')
  shell.add(src.clone(true))
  metric(shell)
  const pieces=new Map<number,Mesh>()
  shell.traverse(o=>{
    const match=/^tripo_part_(\d+)$/.exec(o.name)
    if(match&&o instanceof Mesh)pieces.set(Number(match[1]),o)
  })
  if(pieces.size!==138||pieces.get(0)?.geometry.index?.count!==4759*3||
     pieces.get(2)?.geometry.index?.count!==3586*3||
     !Object.values(sets).flat().every(n=>pieces.has(n)))return root

  function mount(parent:Group,name:string,ids:number[],center:Vector3,rotation?:Quaternion,shift?:Vector3) {
    const g=pivot(parent,name)
    g.position.copy(center)
    parent.worldToLocal(g.position)
    for(const id of ids)g.attach(pieces.get(id)!)
    if(rotation)g.quaternion.copy(rotation)
    if(shift)g.position.add(shift)
    return g
  }

  // Measured in the source's 2.17 m rest envelope. The fork ends, front
  // tire and bars have slightly different normals in this reconstruction.
  const spindle=v(-.023,1.045,-.418)
  const frontCenter=v(.0058,.3602,-.7493)
  const rearCenter=v(-.0232,.359,.735)
  const steering=pivot(assembly,'steering',spindle)
  const barCenter=v(-.027,1.228,-.347)
  const steerer=straighten(v(.904,-.154,.398))
  const barRotation=straighten(v(.810,-.100,.396))
  // Grip centers in steering space are (-.454,.183,.071) and (.462,.184,.074).
  mount(steering,'handlebars',sets.bars,barCenter,barRotation,v(.004,0,0))
  mount(steering,'tripleClamp',sets.upper,spindle,steerer)
  mount(steering,'numberPlate',sets.plate,spindle,steerer,v(-.048,0,-.005))
  mount(steering,'fender',sets.fender,v(-.025,.92,-.673),straighten(v(.965,0,.265)),v(.002,0,-.011))
  const fork=pivot(steering,'fork')
  mount(fork,'lowerFork',sets.lower,spindle,steerer)
  const front=mount(fork,'frontWheel',sets.front,frontCenter)
  const hub=frontCenter.clone().sub(spindle).applyQuaternion(steerer)
  front.position.copy(hub)
  front.position.y=frontCenter.y-spindle.y
  // The wheel's local X axis must be the spin axis. Its neutral tire pose
  // belongs one layer below, otherwise wheel animation would erase it.
  const tire=pivot(front,'frontTirePose')
  for(const child of [...front.children])if(child!==tire)tire.add(child)
  tire.quaternion.copy(straighten(v(.89412,.00377,.4478)))
  // Both stanchions end flush with the lower clamp. Set 26 mm of static
  // compression so the fork can rebound without revealing their open ends.
  fork.position.addScaledVector(v(0,.904,.426).normalize(),.026)
  fork.userData.minimumTravel=-.025
  fork.userData.maximumTravel=.086
  // Part 6 includes both the chain and frame tabs. Limit visible travel
  // at the swingarm so its original tabs stay inside the bodywork.
  const swing=pivot(assembly,'swingarm',v(-.023,.492,.17))
  swing.userData.minimumTravel=-.016
  swing.userData.maximumTravel=.023
  mount(swing,'rearArms',sets.arm,swing.position)
  mount(swing,'rearWheel',sets.rear,rearCenter)
  // Lower the nose by the corresponding pitch to seat both tires at y=0.
  assembly.rotation.x=-.016596896
  metric(assembly)
  root.updateMatrixWorld(true)
  return root
}
