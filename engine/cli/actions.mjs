// actions.mjs : look, play with keys, measure. Written once, the command line and the server for AI agents only pass them on
import { join } from 'node:path'; import { Wrong, build, built, facts, fresh, megabytes, whyNot } from './world.mjs'; import { keysOf, open } from './eye.mjs'
const f = (n, d = 1) => String(+n.toFixed(d))
/// builds when something changed, so that nobody looks at an old world. Returns what it did, in words
export async function ready(p) { if (fresh(p)) return ''; const r = await build(p, built(p) ?? '3'); if (!r.ok) throw new Wrong(r.text.slice(-3500) + '\n\n' + whyNot(r)); return `Built first, something had changed (${r.seconds.toFixed(0)} s).` }
const withFaults = (e, says) => e.faults.length ? says + '\nFaults on the page:\n' + e.words() : says
/// a word nobody reads changes nothing, and nobody notices
const unread = (p, test) => { const known = facts(p).words, l = String(test ?? '').split(';').map((x) => x.split('=')[0].trim()).filter((k) => k && !known.has(k) && k !== 'frames'); return l.length ? `\nNo script asks for ${l.map((k) => `"${k}"`).join(', ')} with told(...), so that changed nothing. It asks for: ${[...known.keys()].join(', ')}.` : '' }

/// a picture at a second of the world's time
export async function look(p, { at = 2, test = '', size = '1280x720' } = {}) {
  at = Number(at); if (!(at >= 0 && at <= 120)) throw new Wrong('at= is a second between 0 and 120.'); const first = await ready(p), e = await open(p, { size, test })
  try { await e.to(at); return { ok: !e.faults.length, picture: Buffer.from(await e.shot(), 'base64'), file: join(p.at, '.build/look.jpg'), says: withFaults(e, [first, `"${p.name}" at ${f(at)} s, ${size}.`].filter(Boolean).join('\n') + unread(p, test)) } } finally { await e.close() }
}
/// presses keys and tells what changed: a picture and the world's own numbers after every step
export async function press(p, { keys, test = '', size = '1280x720' } = {}) {
  const steps = keysOf(keys), first = await ready(p), { numbers } = facts(p), list = [...numbers.keys()], e = await open(p, { size, test })
  try {
    await e.to(0.2); const shots = [[await e.shot(), 'start']], lines = []; let old = await e.numbers(list); const start = old; let moved = false
    for (const s of steps) { for (const c of s.codes) await e.key(c, true); await e.to(e.second + s.seconds); shots.push([await e.shot(), s.words]); const now = await e.numbers(list); for (const c of s.codes) await e.key(c, false); if (s.codes.length && now.some((v, i) => Math.abs(v - old[i]) > 1e-3)) moved = true; lines.push(`${s.words}: ${list.map((k, i) => `${numbers.get(k)} ${f(old[i], 2)} -> ${f(now[i], 2)}`).join(', ')}`); old = now }
    const says = [first, `"${p.name}" played, ${f(e.second)} s of its time. One picture for the start and one after each step.`, ...(list.length ? lines : ['The world tells no numbers: let state(k) in main.hyb return some, for example: if (k == 5) return this.z;']), list.length && steps.some((s) => s.codes.length) && !moved ? 'No number changed while a key was down. Does key(k, phase) in main.hyb hear it?' : ''].filter(Boolean).join('\n')
    return { ok: !e.faults.length, picture: Buffer.from(await e.sheet(shots), 'base64'), file: join(p.at, '.build/play.jpg'), says: withFaults(e, says + unread(p, test)), numbers: { start, end: old } }
  } finally { await e.close() }
}
/// what a picture costs on this computer
export async function cost(p, { test = '', size = '1280x720', keys = '' } = {}) {
  const steps = keys ? keysOf(keys) : [], first = await ready(p), e = await open(p, { size, test })
  try {
    await e.to(1); for (const s of steps) { for (const c of s.codes) await e.key(c, true); await e.to(e.second + s.seconds); if (s !== steps.at(-1)) for (const c of s.codes) await e.key(c, false) } // the last keys stay down while it is measured
    const l = []; for (let k = 0; k < 5; k++) l.push(await e.time(60)); l.sort((a, b) => a.all - b.all); const m = l[2], spread = (l[4].all - l[0].all) / m.all
    return { ok: !e.faults.length, ms: m.all, says: withFaults(e, [first, `"${p.name}" at ${size}: one picture takes ${f(m.all)} ms on this computer, enough for ${Math.floor(1000 / m.all)} a second. 60 a second need 16.6 ms or less.`, `Of that the scripts take ${f(m.own, 2)} ms and handing the work to the graphics card ${f(m.tell, 2)} ms; the rest is the card drawing.`, `The program is ${f(megabytes(p), 2)} MB${built(p) === 'dev' ? '. This is a dev build: build the fast one before you judge the scripts' : ''}.`, `The middle of 5 rounds of 60 pictures, fastest ${f(l[0].all)}, slowest ${f(l[4].all)} ms.${spread > 0.25 ? ' They differ a lot: something else was using this computer. Measure again before you believe it.' : ''}`, 'Phones and tablets are slower. Only a measurement on the device itself says how much.'].filter(Boolean).join('\n') + unread(p, test)) }
  } finally { await e.close() }
}
