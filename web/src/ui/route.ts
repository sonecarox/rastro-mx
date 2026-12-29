import type { Track, RaceView } from '../contracts'

// One vertex every 4 metres. The path is constructed only once. Progress uses
// pathLength rather than the projected outline's length (s is distance in metres).
export function mountMap(host: HTMLElement, track: Track) {
  const route = Array.from({length: Math.ceil(track.length / 4)}, (_, i) => track.sample(i * 4))
  const minX = Math.min(...route.map(p => p.x)), maxX = Math.max(...route.map(p => p.x))
  const minZ = Math.min(...route.map(p => p.z)), maxZ = Math.max(...route.map(p => p.z))
  const scale = Math.min(172 / Math.max(1,maxX-minX), 153 / Math.max(1,maxZ-minZ))
  const screenX = (x:number) => (104 + (x - (maxX + minX) / 2) * scale).toFixed(2)
  const screenZ = (z:number) => (95 + (z - (maxZ + minZ) / 2) * scale).toFixed(2)
  const path = 'M' + route.map(p => screenX(p.x) + ' ' + screenZ(p.z)).join('L') + 'Z'
  host.innerHTML = `<svg viewBox="0 0 208 190" fill="none" aria-hidden="true">
    <g stroke-linecap="round" stroke-linejoin="round">
      <path d="${path}" stroke="#070e11" stroke-opacity=".75" stroke-width="8.5"/>
      <path d="${path}" stroke="#fffbea" stroke-width="3.35"/>
      <path d="${path}" stroke="#ff581b" stroke-width="4.9" pathLength="1000" stroke-dasharray="1000 1000" stroke-dashoffset="1000" class="rm-route-done"/>
    </g>
    ${track.checkpoints.map((s,i) => {
      const p = track.sample(s)
      const transform = 'translate(' + screenX(p.x) + ' ' + screenZ(p.z) + ')'
      return `<g transform="${transform}" class="rm-marker">
        <circle r="4" fill="#fffbea" stroke="#111515" stroke-width="2"/>
        ${i === 0 ? '<path fill="#101517" stroke="#fffbea" stroke-width=".6" d="M-1-5v-15h15v11H1v4z"/><path fill="#fffbea" d="M1-19h6v5H1zm6 5h6v4H7z"/>' : ''}
      </g>`
    }).join('')}
    <g class="rm-rider">
      <circle r="10.8" fill="#ff581b" fill-opacity=".23"/>
      <path d="M0-11 8 8 0 5-8 8Z" fill="#ff581b" stroke="#171713" stroke-width="4" stroke-linejoin="round"/>
      <path d="M0-11 8 8 0 5-8 8Z" fill="#ff581b" stroke="#fffbea" stroke-width="2" stroke-linejoin="round"/>
    </g>
  </svg>`
  const done = host.querySelector<SVGPathElement>('.rm-route-done')!
  const rider = host.querySelector<SVGGElement>('.rm-rider')!
  const markers = host.querySelectorAll<SVGGElement>('.rm-marker')
  let lastCheckpoint = -1
  return (view: RaceView) => {
    const {ride,checkpoint,progress} = view
    done.setAttribute('stroke-dashoffset', (1000 * (1 - Math.max(0,Math.min(1,progress)))).toFixed(1))
    rider.setAttribute('transform', 'translate(' + screenX(ride.x) + ' ' + screenZ(ride.z) + ') rotate(' + (ride.yaw*180/Math.PI).toFixed(1) + ')')
    if (checkpoint === lastCheckpoint) return
    lastCheckpoint = checkpoint
    markers.forEach((m, i) => {
      m.classList.toggle('rm-next', i === (checkpoint + 1) % markers.length)
      m.classList.toggle('rm-passed', i <= checkpoint && i !== 0)
    })
  }
}
