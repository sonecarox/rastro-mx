/** Só é necessário para transferir mudanças feitas na pista original.
 * Executar na pasta do Rastro-MX web:
 * node --import tsx ../godot/tools/importar_pista.mjs
 */
import {Circuit,pools,jumps,zones,roadOffsets,marginOffsets,terrainSample} from '../../web/src/track.ts'
import fs from 'node:fs'
const track=new Circuit(), n=track.length, line=track.line
const limits=[]
for(let i=0;i<n;i++) {
 const p=line[i], ax=Math.cos(p.yaw), az=Math.sin(p.yaw)
 let left=95,right=95
 for(let j=0;j<n;j+=3) {
   if(Math.min(Math.abs(i-j),n-Math.abs(i-j))<7)continue
   const dx=line[j].x-p.x,dz=line[j].z-p.z, norm=2*(dx*ax+dz*az), r2=dx*dx+dz*dz
   if(norm>0&&r2<right*norm)right=r2/norm
   if(norm<0&&r2<-left*norm)left=-r2/norm
 }
 limits.push(Math.fround(Math.max(11,left)),Math.fround(Math.max(11,right)))
}
const full={length:n,checkpoints:track.checkpoints,pools,jumps,zones,roadOffsets,marginOffsets,limits,line}
const probes=Array.from({length:101},(_,i)=>{
 const s=i===100?1999.87:i*20.1275-3.21, d=i%5===0?Math.cos(i)*47:Math.sin(i*10)*4.8
 return {s,d,ride:track.sample(s,d),scene:terrainSample(track,s,d)}
})
fs.mkdirSync(new URL('../.work/',import.meta.url),{recursive:true})
fs.writeFileSync(new URL('../projeto/data/course.json',import.meta.url),JSON.stringify(full))
fs.writeFileSync(new URL('../.work/course_qa.json',import.meta.url),JSON.stringify(probes))
console.log(n,'m,',track.checkpoints.length,'postos,',pools.length,'poças,',jumps.length,'saltos')
