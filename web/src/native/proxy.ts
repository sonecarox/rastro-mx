import {
  BoxGeometry, CylinderGeometry, Group, Mesh, MeshStandardMaterial, Object3D, TorusGeometry, Vector3,
} from 'three'

/** Same hard points as the native and imported motorcycles. For the live B switch. */
export function createProxyBike() {
  const bike = new Group()
  bike.name = 'bike'
  const orange = new MeshStandardMaterial({ color: 0xfc5010, roughness: .36 })
  const white = new MeshStandardMaterial({ color: 0xf7e8ce })
  const metal = new MeshStandardMaterial({ color: 0xb0a99f, metalness: .75, roughness: .47 })
  const black = new MeshStandardMaterial({ color: 0x1b1c22, roughness: .66 })
  const part = (parent:Object3D, name:string, x:number, y:number, z:number) => {
    const item = new Group()
    item.name = name
    item.position.set(x,y,z)
    parent.add(item)
    return item
  }
  const block = (p:Object3D,mat:MeshStandardMaterial,x:number,y:number,z:number,w:number,h:number,d:number,tilt=0) => {
    const m = new Mesh(new BoxGeometry(w,h,d),mat)
    m.position.set(x,y,z)
    m.rotation.x = tilt
    p.add(m)
  }
  function bar(p:Object3D,mat:MeshStandardMaterial,a:number[],b:number[],r:number) {
    const dir = new Vector3(...b).sub(new Vector3(...a))
    const m = new Mesh(new CylinderGeometry(r,r,dir.length(),8),mat)
    m.quaternion.setFromUnitVectors(new Vector3(0,1,0),dir.normalize())
    m.position.set(...a as [number,number,number]).lerp(new Vector3(...b),.5)
    p.add(m)
  }
  function wheel(p:Object3D,r:number) {
    const m = new Mesh(new TorusGeometry(r-.051,.051,6,20),black)
    m.rotation.y = Math.PI/2
    p.add(m)
    for(let i=0;i<6;i++){
      const t = Math.PI*i/6
      const y = Math.sin(t)*(r-.04), z=Math.cos(t)*(r-.04)
      bar(p,metal,[0,-y,-z],[0,y,z],.004)
    }
    bar(p,metal,[-.074,0,0],[.074,0,0],.055)
  }
  block(bike,black,0,.848,.166,.182,.112,.785,.046)
  block(bike,orange,0,.756,-.089,.272,.23,.464,-.16)
  block(bike,white,0,.731,.458,.21,.174,.342,-.18)
  block(bike,orange,0,.912,.701,.188,.047,.576,-.198)
  block(bike,metal,0,.529,.02,.215,.302,.304)
  bar(bike,metal,[.14,.658,.448],[.14,.87,.865],.054)
  const arm=part(bike,'swingarm',0,.49,.165)
  const rear=part(arm,'rearWheel',0,-.155,.575)
  const steering=part(bike,'steering',0,1.045,-.415)
  const fender=part(steering,'fender',0,-.145,-.04)
  const fork=part(steering,'fork',0,0,0)
  const front=part(fork,'frontWheel',0,-.69,-.325)
  wheel(rear,.335); wheel(front,.355)
  block(fender,orange,0,.01,-.223,.185,.033,.719,.007)
  block(steering,white,0,.001,-.115,.22,.227,.038,-.36)
  bar(steering,orange,[-.124,.168,.038],[.124,.168,.038],.033)
  for(const sign of [-1,1]){
    bar(arm,metal,[sign*.08,0,0],[sign*.08,-.155,.575],.036)
    bar(bike,metal,[sign*.1,.49,.165],[sign*.1,1.045,-.415],.037)
    bar(fork,metal,[sign*.08,-.69,-.325],[sign*.08,.068,.033],.03)
    bar(steering,black,[sign*.037,.093,.039],[sign*.2,.178,.05],.017)
    bar(steering,black,[sign*.2,.178,.05],[sign*.405,.178,.087],.019)
  }
  return bike
}
