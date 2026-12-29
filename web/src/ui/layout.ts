import type { Track } from '../contracts'
import { icon, type SymbolName } from './icons'
import logoURL from './logo.svg'

type Click = 'start' | 'resume' | 'pause' | 'restart' | 'reset' | 'menu' | 'compare' |
  'sound' | 'settings' | 'assets' | 'toggle' | 'close'

function compact(action:Click, graphic:SymbolName, label:string, hotkey='') {
  const hint = label + (hotkey ? ' (' + hotkey + ')' : '')
  const panel = action==='assets' || action==='settings' ? ' aria-haspopup="dialog" aria-controls="rm-options-panel"' : ''
  return `<button type="button" data-action="${action}" class="rm-square" title="${hint}" aria-label="${label}"${panel}>${icon(graphic)}</button>`
}
function link(action:Click, graphic:SymbolName, label:string, shortcut='') {
  return `<button type="button" data-action="${action}" class="rm-link">${icon(graphic)}<span>${label}</span>${shortcut ? '<kbd>'+shortcut+'</kbd>':''}</button>`
}
function main(action:Click, graphic:SymbolName, label:string) {
  return `<button type="button" class="rm-cta" data-action="${action}" aria-keyshortcuts="Enter" title="${label} (Enter)">${icon(graphic)}<span>${label}</span>${icon('race')}</button>`
}
const soundButton = compact('sound','sound','Silenciar áudio','M')
const assetControls = `<div class="rm-visual">
  <button type="button" data-action="toggle" aria-label="Alternar modelos" title="Alternar modelos (B)"><kbd>B</kbd><span class="rm-detail"></span></button>
  ${compact('assets','layers','Detalhes dos modelos 3D')}
</div>`
const keyMap = [
  ['Acelerar','W / ↑','RT'],
  ['Frear','S / ↓','LT'],
  ['Virar','A · D / ← · →','Analógico E'],
  ['Freio traseiro','Espaço','A / ×'],
  ['Voltar ao posto','R','X / □'],
  ['Reiniciar prova','T','Back'],
  ['Alternar modelos','B','Y / △'],
  ['Pausar e retomar','Esc','Start']
]
function settings() {
  return `<section class="rm-settings">
    <div class="rm-kicker">Rastro MX</div>
    <h2 id="rm-settings-title">Ajustes</h2>
    <h3>Qualidade gráfica</h3>
    <div class="rm-qualities" role="group" aria-label="Qualidade gráfica">
      <button type="button" data-quality="low">Baixa</button>
      <button type="button" data-quality="medium">Média</button>
      <button type="button" data-quality="high">Alta</button>
    </div>
    <button type="button" data-action="sound" class="rm-audio-toggle">
      ${icon('sound')} <span>Áudio</span><b class="rm-audio-label"></b><i></i>
    </button>
    <label class="rm-music">
      ${icon('music')} <span>Música</span>
      <input type="range" min="0" max="100" step="1" data-music aria-label="Volume da música">
      <b data-music-value></b>
    </label>
    <label class="rm-music">
      ${icon('wheels')} <span>Efeitos</span>
      <input type="range" min="0" max="100" step="1" data-effects aria-label="Volume dos efeitos">
      <b data-effects-value></b>
    </label>
    <h3>Controles</h3>
    <table class="rm-keys">
      <thead><tr><th>Ação</th><th>Teclado</th><th>Controle</th></tr></thead>
      <tbody>${keyMap.map(([name,key,pad]) => '<tr><td>'+name+'</td><td>'+key+'</td><td>'+pad+'</td></tr>').join('')}</tbody>
    </table>
    <div class="rm-controls-foot">${icon('gamepad')}<span class="rm-pad-status"></span></div>
  </section>`
}
function assets() {
  return `<section class="rm-assets">
    <div class="rm-kicker">Vibe 3D Router</div>
    <h2 id="rm-assets-title">Modelos 3D</h2>
    <h3>Visual da prova</h3>
    <button type="button" data-action="toggle" class="rm-asset-toggle">${icon('cube')}<span class="rm-detail"></span><kbd>B</kbd></button>
    <h3>Produção</h3>
    <div class="rm-origin">
      <strong>Astra</strong>
      <p>Pista, vegetação complementar, física, chuva, instrumentos, mangas, interface e moto nativa.</p>
      <p class="rm-native-list"></p>
    </div>
    <div class="rm-origin">
      <strong>Tripo 3D Studio</strong>
      <p class="rm-tripo-list"></p>
      <p class="rm-tripo-model"></p>
    </div>
    <div class="rm-credit"><span>Créditos do Tripo</span><b class="rm-credits"></b></div>
    <div class="rm-origin">
      <strong>Áudio · ElevenLabs</strong>
      <p>Serra da Neblina · Music v2.5 via Higgsfield<br>24 efeitos · Sound Effects v3</p>
    </div>
    ${link('compare','compare','Comparar Astra e Tripo')}
  </section>`
}
function raceHUD(track:Track) {
  const n = track.checkpoints.length
  return `<section class="rm-hud">
    <div class="rm-timebox">
      <div class="rm-watch">
        <i class="rm-chip">${icon('timer')}</i>
        <div>
          <b data-telemetry="elapsed">00:00.000</b>
          <small class="rm-target" hidden>Recorde <span class="rm-best"></span></small>
        </div>
      </div>
      <div class="rm-bar" data-telemetry="progress">
        <i></i>
        ${track.checkpoints.slice(1).map(m => '<span style="left:'+m/track.length*100+'%"></span>').join('')}
      </div>
      <div class="rm-post"><span data-name="goal">Posto</span> <b data-telemetry="checkpoint">01</b><span>/${n}</span><strong data-name="metres"></strong></div>
      <div class="rm-split" role="status" hidden>${icon('check')}<span data-name="split"></span></div>
    </div>
    <div class="rm-guide">
      <div class="rm-dir">${icon('corner')}${icon('straight')}${icon('flag')}</div>
      <b data-name="turn"></b>
    </div>
    <div class="rm-caution" hidden>${icon('jump')}<span data-name="caution"></span></div>
    <div class="rm-map" role="img" aria-label="Mapa do circuito"></div>
    <div class="rm-bottom-controls">
      ${compact('pause','pause','Pausar','Esc')}
      ${soundButton}
      ${assetControls}
    </div>
    <div class="rm-speedbox">
      <div class="rm-speed-line">
        <div class="rm-gear"><strong data-telemetry="gear">1</strong><span>Marcha</span></div>
        <b data-telemetry="speed">0</b>
        <small>km/h</small>
      </div>
      <div class="rm-tach"><i></i></div>
      <div class="rm-surface">${icon('wheels')}${icon('jump')}<span data-name="terrain"></span><strong><b data-telemetry="rpm"></b> rpm</strong></div>
    </div>
    <div class="rm-count" hidden><div class="rm-numeral" role="status"></div></div>
    <div class="rm-fall">
      <h2>${icon('alert')} Queda</h2>
      <div class="rm-kicker" data-name="respawn"></div>
      <div class="rm-fall-progress"><i></i></div>
    </div>
  </section>`
}
export function layout(track:Track) {
  const length=(track.length / 1000).toLocaleString('pt-BR',{minimumFractionDigits:1, maximumFractionDigits:2})
  return `
    <section class="rm-home">
      <div class="rm-top">
        <div class="rm-location">
          ${icon('summit')}
          <div><strong>Serra da Neblina</strong>
            <div class="rm-place"><span>${length} km</span><i></i><span>${track.checkpoints.length} setores</span><i></i>${icon('rain')}<span>Chuva</span></div>
          </div>
        </div>
        <div class="rm-options">${soundButton}${compact('settings','settings','Ajustes')}</div>
      </div>
      <div class="rm-start rm-stack">
        <div class="rm-kicker">Contrarrelógio</div>
        <h1><img src="${logoURL}" alt="Rastro MX" width="875" height="132" draggable="false"/></h1>
        <div class="rm-best-line" hidden>${icon('trophy')} Recorde <b class="rm-best"></b></div>
        ${main('start','flag','Largar')}
        ${link('compare','compare','Comparar Astra e Tripo')}
      </div>
      <div class="rm-foot">
        <div class="rm-shortcuts">
          <span><kbd>W</kbd><kbd>S</kbd> Acelerar / frear</span>
          <span><kbd>A</kbd><kbd>D</kbd> Virar</span>
          <span><kbd>Espaço</kbd> Derrapar</span>
          <span><kbd>R</kbd> Voltar ao posto</span>
        </div>
        <div class="rm-pad-foot">
          ${icon('gamepad')}
          <span><kbd>A / ×</kbd> Largar</span>
          <span><kbd>RT</kbd><kbd>LT</kbd> Acelerar / frear</span>
          <span><kbd>Analógico E</kbd> Virar</span>
        </div>
        ${assetControls}
      </div>
    </section>
    ${raceHUD(track)}
    <section class="rm-pause">
      <div class="rm-stack">
        <div class="rm-kicker">Serra da Neblina</div>
        <h2>Em pausa</h2>
        <div class="rm-pause-info"><b data-name="paused-time"></b><i></i><span data-name="paused-post"></span></div>
        ${main('resume','play','Retomar')}
        ${link('reset','pin','Voltar ao posto','R')}
        ${link('restart','refresh','Reiniciar prova','T')}
        ${link('settings','settings','Ajustes')}
        ${link('menu','home','Menu principal')}
      </div>
    </section>
    <section class="rm-finish">
      <div class="rm-summary">
        <div class="rm-stack">
          <div class="rm-kicker">Serra da Neblina · ${length} km</div>
          <h2>Chegada</h2>
          <strong class="rm-result" data-telemetry="total"></strong>
          <div class="rm-record">${icon('trophy')}<span data-name="record"></span><b data-telemetry="best"></b></div>
          ${main('restart','refresh','Correr de novo')}
          ${link('menu','home','Menu principal')}
        </div>
        <div class="rm-times">
          <h3>${icon('flag')}Tempos por setor</h3>
          <ol>${track.checkpoints.map((_,i) => '<li><span>'+String(i+1).padStart(2,'0')+'</span><b></b></li>').join('')}</ol>
          <div class="rm-time-key">Melhor setor</div>
        </div>
      </div>
    </section>
    <dialog class="rm-panel" id="rm-options-panel">
      ${compact('close','close','Fechar','Esc')}
      ${settings()}
      ${assets()}
    </dialog>
  `
}
