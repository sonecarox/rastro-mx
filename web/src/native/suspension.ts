import type { Object3D } from 'three'

/** Axis in model space. Top eye y=.818, z=.186. Bottom eye y=.392, z=.325.
 *  Swingarm pivot y=.490, z=.165. The local -Y axis runs down the damper. */
export const rearShockLength=Math.hypot(.426,.139)
export function poseRearShock(shock:Object3D,armAngle:number) {
  const cos=Math.cos(armAngle),sin=Math.sin(armAngle)
  const y=-.328-.098*cos-.16*sin
  const z=-.021-.098*sin+.16*cos
  shock.rotation.x=-Math.atan2(z,-y)
  shock.scale.y=Math.hypot(y,z)/rearShockLength
}
