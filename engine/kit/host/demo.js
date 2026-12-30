// The page of a demo as one Blood module. ?silent=1  ?quality=low|medium|high|extra  ?held=1 pictures only when a test asks for them
import { openGame } from './host/player.js'
import { padReader } from './host/pads.js'
const by = (id) => document.getElementById(id), params = new URLSearchParams(location.search); let stopped = false
export function fail(e) { console.error(e?.stack || e?.message || String(e)); if (stopped) return; stopped = true; by('loading').hidden = false; by('progress').hidden = true; by('status').textContent = 'The scene could not open.\n' + (e?.message || String(e)).slice(0, 300) }
addEventListener('error', (e) => fail(e.error || e.message)); addEventListener('unhandledrejection', (e) => fail(e.reason))
const KEYS = { Space: 32, Escape: 256, Enter: 257, Tab: 258, Backspace: 259, Delete: 261, ArrowRight: 262, ArrowLeft: 263, ArrowDown: 264, ArrowUp: 265, ShiftLeft: 340, ShiftRight: 344, ControlLeft: 341, Comma: 44, Period: 46, Minus: 45, Equal: 61, Slash: 47 }
for (let i = 1; i <= 12; i++) KEYS['F' + i] = 289 + i
const READY = 1
async function run() {
  const root = params.get('root') ?? './blood/', info = await (await fetch(root + 'game.json', { cache: 'no-cache' })).json(), t0 = performance.now()
  const word = (value) => { const l = []; return { get value() { return value }, set value(v) { if (v === value) return; value = v; for (const f of [...l]) f() }, listen(f) { l.push(f) } } }
  const words = { quality: word(params.get('quality') ?? ''), test: word(params.get('test') ?? ''), frames: word(params.get('frames') ?? ''), save: word((() => { try { return localStorage.getItem('blood.demo') ?? '' } catch { return '' } })()), touch: word(matchMedia('(pointer: coarse)').matches ? '1' : ''), hint: word('') }
  words.save.listen(() => { try { localStorage.setItem('blood.demo', words.save.value) } catch {} })
  const game = await openGame({
    name: 'demo', module: root + info.module, voice: info.voice ? root + info.voice : undefined, assets: info.assets, base: root + info.base, scene: by('scene'), overlay: by('overlay'), words, fail, onAudioError: (e) => console.warn(String(e?.message ?? e)), back: [0.047, 0.063, 0.051, 1],
    silent: params.get('silent') === '1', patience: 0.4, ink: params.has('ink'), seed: params.has('seed') ? Number(params.get('seed')) : 7, progress: (i, all) => { by('progress').value = 0.6 * i / all }, timing: params.has('timing'), pixelRatioLimit: Number(params.get('dpr') ?? 1.5), workers: 8,
  })
  if (!info.voice) game.sound.prepare?.({ preload: Object.keys(info.assets.Audio ?? {}) }); // the rest is fetched after the first sound
  window.game = game; window.words = words; game.started = t0; game.first = performance.now() - t0
  const send = (kind, hit, ...a) => { if (!stopped) game.send(kind, hit, ...a) }, act = () => game.sound.start(), pressed = new Set(), held = new Map(), pads = padReader(send, { onAction: act })
  const release = () => { pads.clear(); for (const k of pressed) send('key', null, k, 2, 0); pressed.clear(); for (const [id, p] of held) send('pointer', null, 3, id, p.x, p.y); held.clear() }
  const listen = (type, f) => addEventListener(type, (e) => { try { f(e) } catch (x) { fail(x) } }, { passive: false })
  const keyboard = (e) => { if (e.ctrlKey || e.metaKey) return; const k = KEYS[e.code] ?? (/^(Key[A-Z]|Digit[0-9])$/.test(e.code) ? e.code.charCodeAt(e.code.length - 1) : undefined); if (!k) return; e.preventDefault(); if (e.type === 'keydown') { pressed.add(k); act() } else pressed.delete(k); if (!e.repeat) send('key', null, k, e.type === 'keyup' ? 2 : 0, +e.shiftKey) }
  listen('keydown', keyboard); listen('keyup', keyboard); listen('blur', release); listen('resize', game.resize)
  for (const [type, what] of Object.entries({ pointerdown: 0, pointermove: 1, pointerup: 2, pointercancel: 3 })) listen(type, (e) => { if (what === 0) act(); const id = e.pointerType === 'mouse' ? 0 : e.pointerId; if (what < 2) held.set(id, { x: e.clientX, y: e.clientY }); else held.delete(id); send('pointer', () => e.cancelable && e.preventDefault(), what, id, e.clientX, e.clientY) })
  let parked; listen('visibilitychange', () => { if (document.hidden) { release(); parked ??= game.sound.suspend?.() } else if (parked) { parked = undefined; game.sound.start() } })
  let last = 0; game.held = params.has('held'); game.took = []; const open = () => { by('loading').hidden = true }
  const ahead = Number(params.get('ahead') ?? (/Chrome\//.test(navigator.userAgent) ? 0 : 2)); let wait
  const frame = (t) => {
    if (stopped) return; requestAnimationFrame(frame); if (document.hidden || (game.held && game.state(0) & READY)) { last = t; return }
    if (ahead && game.gpu.flying >= ahead && !game.gpu.patient) { wait ??= t; if (t - wait < 1000) return } wait = undefined // the card is behind: no more than two pictures on their way (gpu.js, flying)
    try { pads.poll(); const dt = last ? Math.min(0.1, (t - last) / 1000) : 1 / 60; last = t; const a = performance.now(); game.advance(dt); const b = performance.now(); game.draw(); game.took = [b - a, performance.now() - b]; game.pictures = (game.pictures ?? 0) + 1
      if (!by('loading').hidden) { by('progress').value = 0.6 + 0.4 * game.state(1); if (game.state(0) & READY) open() } } catch (e) { fail(e) }
  }
  requestAnimationFrame(frame)
}
run().catch(fail)
