import type {Group,Object3D,Scene, PerspectiveCamera, WebGLRenderer} from 'three'

export type Quality='low'|'medium'|'high'
export type Surface='soil'|'gravel'|'mud'|'water'
export type Phase='menu'|'countdown'|'running'|'paused'|'crash'|'finish'|'compare'
export interface Sample {
  s:number; x:number; y:number; z:number; yaw:number; pitch:number; bank:number; curve:number;
  surface:Surface; halfWidth:number
}
// s is lap distance in metres. d is positive to the right. Heading 0 looks down -Z,
// positive yaw turns right. pitch positive uphill, bank is dy/dd. Curve is d(yaw)/ds.
export interface Track {
  length:number; checkpoints:number[];
  sample(s:number,d?:number):Sample
  nearest(x:number,z:number,hint?:number):{s:number; d:number}
  collider():{vertices:Float32Array;indices:Uint32Array}
  barriers: {x:number;y:number;z:number;yaw:number;w:number;h:number;l:number}[]
}
export interface Controls {gas:number; brake:number; steer:number; rear:number}
export interface Ride {
  s:number; d:number; speed:number; rpm:number; gear:number; yaw:number; pitch:number; lean:number;
  steer:number; x:number; y:number; z:number; airborne:boolean; front:number; rear:number;
  surface:Surface; crash:boolean; impact:number; spin:number; slip:number;
  // speed in m/s, steer [−1,1], pitch/lean in radians, positive lean right,
  // front/rear are suspension compression in metres, spin wheel radians, impact [0,1].
  camera:{x:number;y:number;z:number;yaw:number;pitch:number;roll:number}
}
export interface BikeSim {
  state:Ride
  step(dt:number,input:Controls):void
  reset(s:number):void
  dispose():void
}
export type AssetKey='bike'|'glove'|'pine'|'fern'|'rock'|'log'|'gate'
export type Models=Partial<Record<AssetKey,Group>>
export interface Forest {
  root:Group
  update(s:number,quality:Quality,detailed:boolean):void
  dispose():void
}
export interface Weather {
  update(t:number,dt:number,ride:Ride,quality:Quality):void
  render():void
  resize():void
  dispose():void
}
export interface RaceView {
  phase:Phase; ride:Ride; input:Controls; remaining:number; elapsed:number; best:number|null;
  split:number|null; splitAt:number; splits:number[]; checkpoint:number; distance:number;
  turn:number; turnDistance:number; progress:number; quality:Quality; detailed:boolean; muted:boolean;
  hasTripo:boolean; newBest:boolean; gamepad:boolean
}
export interface Actions {
  start():void; resume():void; pause():void; reset():void; restart():void;
  menu():void; compare():void; toggle():void; sound():void; quality(q:Quality):void
}
export interface Studio {
  root:Group; dispose():void
}
export interface BenchmarkRow {
  model:string; credits:number|null; elapsedMs:number|null; triangles:number|null;
  bytes:number|null; costUSD:number|null; url:string|null; available:boolean; notes:string
  reviewedBuildMs?:number; generationMs?:number; segmentationMs?:number; exportMs?:number
  rawTriangles?:number; segmentationVersion?:string; sha256?:string
}
export interface Benchmark {
  reference:{source:string;costUSD:number|null;url:string;prompt:string};
  tripo:BenchmarkRow; native:BenchmarkRow; totalCredits:number|null; tripoAssets:AssetKey[]
}
export type BikeModel=Object3D
export type GameScene={renderer:WebGLRenderer;scene:Scene;camera:PerspectiveCamera}
