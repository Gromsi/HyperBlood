// Gamepads of the browser, looked at once for each picture, and told to the game exactly as Rive's web player does it (rive.js 2.61, GamepadInteractions):
// a new pad is told first; then every single change by itself, buttons before sticks, each with the state as it is after this change. The two triggers come a second time as axes 5 and 6.
// A button counts as pressed from the value 0.5 on, whatever the browser says. Values have 32 bits. A pad that went and comes back has a new number.
const BUTTONS = 17, STICKS = 4, AXES = 6
export function padReader(send, { device = navigator, onAction, bare = false } = {}) {
  const known = new Map(); let blocked = false, last = 0, next = 1
  // the game has room for one pad: when another one speaks than last time, all of it goes over first
  const button = (was, i) => send('pad_button', null, i, bare && (i === 6 || i === 7) ? 0 : was.values[i], +(was.values[i] >= 0.5)), axis = (was, i) => send('pad_axis', null, i, was.axes[i])
  function speak(was) { if (last === was.id) return; last = was.id; for (let i = 0; i < AXES; i++) axis(was, i); for (let i = 0; i < BUTTONS; i++) button(was, i) }
  function look(was, pad) {
    let act = false
    for (let i = 0; i < BUTTONS; i++) { const v = Math.fround(pad?.buttons[i]?.value ?? 0); if (v === was.values[i] && me.again !== 'b' + i) continue; speak(was); was.values[i] = v; if (v >= 0.5) act = true; button(was, i); send('pad', null, 1, was.id, 0, i + 1, v) }
    for (let i = 0; i < AXES; i++) { if (bare && i >= STICKS) break; const v = i < STICKS ? Math.fround(pad?.axes[i] ?? 0) : was.values[i + 2]; if (v === was.axes[i] && me.again !== 'a' + i) continue; speak(was); was.axes[i] = v; if (Math.abs(v) > 0.3) act = true; axis(was, i); send('pad', null, 1, was.id, 1, i + 1, v) }
    if (act) onAction?.()
  }
  const gone = (k) => { const was = known.get(k); known.delete(k); send('pad', null, 2, was.id, 2, 0, 0) }
  const me = {
    again: '', // only for the proof: this value is told once more though it did not change
    poll() {
      if (blocked || !device?.getGamepads) return; let pads; try { pads = device.getGamepads() } catch { blocked = true; for (const k of [...known.keys()]) gone(k); return }
      for (let k = 0; k < pads.length; k++) { const p = pads[k]; if (!p?.connected || p.mapping !== 'standard') continue; let was = known.get(k); if (was && was.name !== p.id) { gone(k); was = null } if (!was) { known.set(k, was = { id: next++, name: p.id, axes: Array(AXES).fill(0), values: Array(BUTTONS).fill(0) }); send('pad', null, 0, was.id, 2, 0, 0) } look(was, p) }
      for (const k of [...known.keys()]) { const p = pads[k]; if (!p?.connected || p.mapping !== 'standard') gone(k) }
    },
    clear() { for (const was of known.values()) look(was, null) },
    get count() { return known.size },
  }
  return me
}
