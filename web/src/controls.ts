import type { Actions, Controls } from './contracts'
import { sat } from './track'

const KEY_ACTIONS: Record<string, keyof Omit<Actions, 'quality'>> = {
  KeyR:'reset', KeyT:'restart', KeyB:'toggle', KeyM:'sound',
  Escape:'pause', KeyP:'pause', Enter:'start', NumpadEnter:'start'
}
const RIDING_KEYS = new Set(['KeyA','KeyD','KeyW','KeyS','Space','ArrowLeft','ArrowRight','ArrowDown','ArrowUp'])
const BUTTON_ACTIONS = [[0,'start'],[2,'reset'],[3,'toggle'],[8,'restart'],[9,'pause']] as const
const DEAD_ZONE = .10

/** The host owns the current phase. Read once per display frame, including in menus. */
export class Input {
  gamepad = false
  private keys = new Set<string>()
  private previousButtons = 0
  private padId = -1

  constructor(private actions:Actions) {
    window.addEventListener('keydown',this.keyDown)
    window.addEventListener('keyup',this.keyUp)
    window.addEventListener('blur',this.release)
    document.addEventListener('visibilitychange',this.release)
  }

  private keyDown = (event:KeyboardEvent) => {
    if(event.defaultPrevented || event.ctrlKey || event.metaKey || event.altKey || event.isComposing) return
    const target = event.target
    if(target instanceof HTMLElement && (target.isContentEditable ||
        target.closest('input,textarea,select,[role=textbox]') ||
        (target.closest('button,a') && ['Space','Enter','NumpadEnter'].includes(event.code)))) return
    const code = event.code
    if(!RIDING_KEYS.has(code) && !Object.hasOwn(KEY_ACTIONS,code)) return
    event.preventDefault()
    if(event.repeat || this.keys.has(code)) return
    this.keys.add(code)
    const action=KEY_ACTIONS[code]
    if(action) this.actions[action]()
  }

  private keyUp = (event:KeyboardEvent) => { this.keys.delete(event.code) }
  private release = () => { this.keys.clear() }

  read():Controls {
    const keys=this.keys
    const down=(code:string,arrow:string) => Number(keys.has(code)||keys.has(arrow))
    const steer = down('KeyD','ArrowRight')-down('KeyA','ArrowLeft')
    const control = {
      gas:down('KeyW','ArrowUp'),
      brake:down('KeyS','ArrowDown'),
      rear:Number(keys.has('Space')),
      steer
    }
    // Permission policy can disable the Gamepad API in an embedded browser.
    let pad:Gamepad|null=null
    try {
      const pads = navigator.getGamepads?.()
      if(pads) {
        pad = pads[this.padId] ?? null
        if(!pad?.connected) pad = pads.find(p=>p?.connected) ?? null
      }
    } catch { /* The keyboard remains available. */ }
    this.gamepad = !!pad
    if(!pad || document.hidden) {
      this.padId=-1
      this.previousButtons=0
      return control
    }
    if(this.padId!==pad.index) this.previousButtons=0
    this.padId=pad.index
    const modal=document.querySelector('dialog.rm-panel[open]')!==null
    const button=(i:number) => sat(pad.buttons[i]?.value || Number(!!pad.buttons[i]?.pressed))
    const x=pad.axes[0] || 0
    const stick=Math.abs(x)<=DEAD_ZONE ? 0 : Math.sign(x)*sat((Math.abs(x)-DEAD_ZONE)/(1-DEAD_ZONE))
    control.steer=steer || (button(15)-button(14)) || stick
    control.gas=Math.max(control.gas,button(7),button(12))
    control.brake=Math.max(control.brake,button(6),button(13))
    control.rear=Math.max(control.rear,button(0))
    let buttons=0
    for(const [index,action] of BUTTON_ACTIONS) {
      const bit=1<<index
      if(button(index)>.55) {
        buttons|=bit
        if(!modal&&!(this.previousButtons&bit)) this.actions[action]()
      }
    }
    this.previousButtons=buttons
    return modal ? {steer:0,gas:0,rear:0,brake:0} : control
  }

  dispose() {
    this.release()
    window.removeEventListener('keydown',this.keyDown)
    window.removeEventListener('keyup',this.keyUp)
    window.removeEventListener('blur',this.release)
    document.removeEventListener('visibilitychange',this.release)
  }
}
