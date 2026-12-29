import '@fontsource/barlow/latin-500.css'
import '@fontsource/barlow/latin-700.css'
import '@fontsource/barlow-condensed/latin-900-italic.css'
import '@fontsource/ibm-plex-mono/latin-600.css'
import type { Actions, AssetKey, Benchmark, Phase, RaceView, Surface, Track } from './contracts'
import { layout } from './ui/layout'
import { mountMap } from './ui/route'
import { icon } from './ui/icons'
import type { Music } from './music'
import './ui.css'

const pad = (value: number, digits=2) => String(value).padStart(digits, '0')
function clock(seconds: number | null | undefined) {
  if (seconds == null || !Number.isFinite(seconds)) return '—'
  const ms = Math.max(0, Math.round(seconds * 1000))
  return pad(Math.floor(ms / 60000)) + ':' + pad(Math.floor(ms / 1000) % 60) + '.' + pad(ms % 1000, 3)
}
const names: Record<AssetKey, string> = {
  bike:'moto', glove:'luvas', fern:'samambaias', gate:'arcos', pine:'pinheiros', rock:'rochas', log:'troncos'
}
const surface: Record<Surface, string> = {soil:'Terra',gravel:'Cascalho',water:'Poça',mud:'Lama'}
// Conservative entry speeds for the five blind crests before sharp bends.
// Values in km/h, referenced to the apex distances over the actual centreline.
const blindCrests = [[636,47],[914,47],[1135,46],[1242,42],[1392,48]]
const text = (el:Element, value:string) => { if (el.textContent !== value) el.textContent = value }
const list = new Intl.ListFormat('pt-BR', {type:'conjunction'})

function describeAssets(host: HTMLElement, data: Benchmark) {
  const made = new Set<AssetKey>(data.tripoAssets)
  const local = (Object.keys(names) as AssetKey[]).filter(k => !made.has(k))
  const item = (key:string) => host.querySelector<HTMLElement>('.rm-' + key)!
  item('native-list').textContent = local.length ? 'O jogo também usa ' + list.format(local.map(k => names[k])) + ' em código.' : ''
  item('tripo-list').textContent = made.size ? 'O modo Combo inclui ' + list.format([...made].map(k => names[k])) + '.' : 'Nenhum modelo do Studio disponível nesta versão.'
  item('tripo-model').textContent = data.tripo.available && data.tripo.model ? 'Moto · ' + data.tripo.model : ''
  item('credits').textContent = data.totalCredits?.toLocaleString('pt-BR') ?? 'Não informado'
}

export function createUI(container: HTMLElement, track: Track, actions: Actions, benchmark: Benchmark, music:Music) {
  const root = document.createElement('div')
  root.className = 'rastro-ui'
  root.lang = 'pt-BR'
  root.innerHTML = layout(track)
  container.appendChild(root)
  const get = <T extends HTMLElement = HTMLElement>(q:string) => root.querySelector<T>(q)!
  const named = (id:string) => get('[data-name="' + id + '"]')
  const label = (id:string) => get('[data-telemetry="' + id + '"]')
  const map = mountMap(get('.rm-map'), track)
  describeAssets(root, benchmark)
  const count = get('.rm-count'), numeral = get('.rm-numeral')
  const hud = get('.rm-hud'), recovery = get('.rm-fall-progress i')
  const progress = label('progress'), progressFill = get('.rm-bar i'), rpmFill = get('.rm-tach i')
  const goal = named('goal'), post = label('checkpoint'), distance = named('metres')
  const speed = label('speed'), rpm = label('rpm'), gear = label('gear'), time = label('elapsed')
  const ground = get('.rm-surface'), terrain = named('terrain'), guide = get('.rm-guide'), turn = named('turn')
  const split = get('.rm-split'), splitText = named('split')
  const panel = get<HTMLDialogElement>('.rm-panel')
  let phase: Phase | undefined, returnToRace = false
  let muted: boolean | undefined, quality = '', source = '', best: number | null | undefined
  let padConnected: boolean | undefined
  const steps = track.checkpoints.length
  const caution = get('.rm-caution'), limit = named('caution')
  const lastTurn = (v:RaceView) => v.checkpoint + 1 >= steps && (v.distance < v.turnDistance || v.distance <= 55)

  function closePanel(resume=true) {
    panel.close()
    if (returnToRace && resume) actions.resume()
    returnToRace = false
    const target = document.activeElement
    if (target instanceof HTMLButtonElement && root.contains(target)) target.blur()
  }
  function showPanel(name: 'assets' | 'settings') {
    returnToRace = phase === 'running' || phase === 'countdown'
    if (returnToRace) actions.pause()
    panel.dataset.page = name
    panel.setAttribute('aria-labelledby', 'rm-' + name + '-title')
    panel.showModal()
    panel.scrollTop = 0
  }
  const events = new AbortController()
  const opts = {signal: events.signal}
  music.bind(root,events.signal)
  panel.addEventListener('cancel', event => {
    event.preventDefault()
    closePanel()
  }, opts)
  panel.addEventListener('click', e => {
    if (e.target !== panel) return
    const box = panel.getBoundingClientRect()
    if (e.clientX < box.left || e.clientX > box.right || e.clientY < box.top || e.clientY > box.bottom) closePanel()
  }, opts)
  // Dialog keystrokes never leak into the riding controller.
  document.addEventListener('keydown', event => {
    if (!panel.open || event.ctrlKey || event.metaKey || event.altKey) return
    event.stopPropagation()
    if (event.key === 'Escape') {
      event.preventDefault()
      closePanel()
    } else if (!event.repeat && event.code === 'KeyM') {
      actions.sound()
    } else if (!event.repeat && event.code === 'KeyB' && panel.dataset.page === 'assets') {
      actions.toggle()
    }
  }, {...opts, capture:true})
  root.addEventListener('click', e => {
    const button = e.target instanceof Element ? e.target.closest('button') : null
    if (!button) return
    const {action, quality:q} = button.dataset
    if (e.detail !== 0 || !panel.open) button.blur()
    if (q === 'low' || q === 'medium' || q === 'high') {
      actions.quality(q)
      return
    }
    if (action === 'settings' || action === 'assets') showPanel(action)
    else if (action === 'close') closePanel()
    else if (action && Object.hasOwn(actions, action) && action !== 'quality') {
      if (panel.open && action === 'compare') closePanel(false)
      actions[action as keyof Omit<Actions, 'quality'>]()
    }
  }, opts)

  function preferences(v:RaceView) {
    if (v.muted !== muted) {
      muted = v.muted
      const hint = muted ? 'Ativar áudio' : 'Silenciar áudio'
      root.querySelectorAll<HTMLButtonElement>('[data-action="sound"]').forEach(btn => {
        btn.setAttribute('title', hint + ' (M)')
        btn.setAttribute('aria-label', hint)
        btn.setAttribute('aria-pressed', String(!muted))
        btn.querySelector('svg')!.outerHTML = icon(muted ? 'muted' : 'sound')
      })
      text(get('.rm-audio-label'), muted ? 'Desligado' : 'Ligado')
    }
    if (quality !== v.quality) {
      quality = v.quality
      root.querySelectorAll<HTMLButtonElement>('[data-quality]').forEach(btn => {
        btn.setAttribute('aria-pressed', String(quality === btn.dataset.quality))
      })
    }
    const mode = !v.detailed ? 'Blocos' : v.hasTripo ? 'Combo' : 'Nativo'
    if (source !== mode) {
      source = mode
      root.querySelectorAll<HTMLElement>('.rm-detail').forEach(el => {
        text(el, el.closest('.rm-panel') ? (v.detailed ? (v.hasTripo ? 'Astra + Tripo' : 'Astra detalhado') : 'Astra em blocos') : source)
      })
      root.querySelectorAll<HTMLButtonElement>('[data-action="toggle"]').forEach(el => {
        el.setAttribute('aria-pressed',String(v.detailed))
        el.setAttribute('aria-label','Alternar modelos. Modo atual ' + source)
      })
    }
    if (v.best !== best) {
      best = v.best
      get('.rm-best-line').hidden = get('.rm-target').hidden = v.best == null
      root.querySelectorAll<HTMLElement>('.rm-best').forEach(el => text(el,clock(v.best)))
    }
    if (padConnected !== v.gamepad) {
      padConnected = v.gamepad
      root.classList.toggle('rm-gamepad', padConnected)
      root.querySelectorAll('[data-action="toggle"] kbd').forEach(k => text(k,padConnected ? 'Y' : 'B'))
      text(get('[data-action="reset"] kbd'),padConnected ? 'X' : 'R')
      text(get('[data-action="restart"] kbd'),padConnected ? 'Back' : 'T')
      text(get('.rm-pad-status'), padConnected ? 'Controle conectado' : 'Pressione um botão no controle para conectá-lo.')
    }
  }

  function results(v:RaceView) {
    text(label('total'), clock(v.elapsed))
    text(label('best'), clock(v.best ?? v.elapsed))
    text(named('record'), v.newBest ? 'Novo recorde' : 'Recorde pessoal')
    get('.rm-record').classList.toggle('rm-new',v.newBest)
    const quickest = Math.min(...v.splits.filter(s => s > 0))
    root.querySelectorAll<HTMLElement>('.rm-times li').forEach((entry,i) => {
      text(entry.querySelector('b')!, clock(v.splits[i]))
      entry.classList.toggle('rm-fastest',v.splits[i] === quickest)
    })
  }

  function update(v:RaceView) {
    if (phase !== v.phase) {
      hud.classList.remove('rm-fade')
      phase = v.phase
      root.dataset.phase = phase
      root.hidden = phase === 'compare'
      if (phase === 'compare' && panel.open) closePanel(false)
      if (phase === 'finish') results(v)
      else if (phase === 'paused') {
        text(named('paused-time'),clock(v.elapsed))
        text(named('paused-post'),'Posto ' + pad(Math.min(v.checkpoint + 1, steps)) + ' / ' + steps)
      } else if (phase === 'crash') {
        text(named('respawn'),v.checkpoint ? 'Voltando ao posto ' + pad(v.checkpoint) : 'Voltando à largada')
      }
    }
    if (phase === 'compare') return
    preferences(v)
    if (phase !== 'running' && phase !== 'countdown' && phase !== 'crash') return
    if (phase === 'crash') {
      hud.classList.toggle('rm-fade',v.remaining <= .21)
      recovery.style.transform = 'scaleX(' + Math.max(0,Math.min(1,1 - v.remaining/1.3)).toFixed(3) + ')'
    }
    const r = v.ride
    const next = Math.min(v.checkpoint+1, steps)
    text(time,clock(v.elapsed))
    text(post,pad(next))
    text(goal,next === steps ? 'Chegada' : 'Posto')
    text(distance,Math.max(0,Math.round(v.distance)) + ' m')
    text(speed,String(Math.round(Math.abs(r.speed)*3.6)))
    text(gear,String(r.gear || 'N'))
    text(rpm,String(Math.round(r.rpm)))
    text(terrain,r.airborne ? 'No ar' : surface[r.surface])
    ground.classList.toggle('rm-air',r.airborne)
    const pct = Math.max(0,Math.min(1,v.progress))
    progressFill.style.transform = 'scaleX(' + pct.toFixed(4) + ')'
    progress.dataset.value = pct.toFixed(4)
    rpmFill.style.transform = 'scaleX(' + Math.min(1,r.rpm/13200).toFixed(3) + ')'
    rpmFill.classList.toggle('rm-redline',r.rpm > 11600)
    const ending = lastTurn(v)
    const dir = ending ? 'finish' : Math.abs(v.turn) < .09 ? 'straight' : v.turn > 0 ? 'right' : 'left'
    if (dir !== guide.dataset.dir) {
      guide.dataset.dir = dir
      guide.setAttribute('aria-label', {finish:'Chegada',straight:'Em frente',left:'Esquerda',right:'Direita'}[dir])
    }
    const metres = Math.max(0,Math.round(ending ? v.distance : v.turnDistance))
    text(turn,metres > 0 || ending ? metres + ' m' : dir === 'straight' ? 'Siga' : 'Agora')
    const advisory = blindCrests.find(([s]) => s >= r.s && s - r.s <= 48)
    caution.hidden = phase !== 'running' || !advisory
    if (advisory) {
      text(limit,advisory[1] + ' km/h')
      caution.classList.toggle('rm-brake',r.speed * 3.6 > advisory[1] + 2)
    }
    split.hidden = v.split == null || v.elapsed - v.splitAt > 3 || phase !== 'running'
    if (!split.hidden) text(splitText,'Setor ' + pad(v.checkpoint) + '  ' + clock(v.split))
    const digit = phase === 'countdown' ? String(Math.max(1,Math.ceil(v.remaining))) :
      phase === 'running' && v.elapsed < .75 ? 'GO!' : ''
    count.hidden = digit === ''
    if (digit !== numeral.textContent) {
      text(numeral,digit)
      count.classList.toggle('rm-go',digit === 'GO!')
      if (digit && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
        numeral.animate([{transform:'scale(1.28)',opacity:.25},{transform:'scale(1)',opacity:1}],
          {duration:175,easing:'cubic-bezier(.2,.8,.1,1)'})
      }
    }
    map(v)
  }
  return { update, dispose() { events.abort(); if (panel.open) panel.close(); root.remove() } }
}
