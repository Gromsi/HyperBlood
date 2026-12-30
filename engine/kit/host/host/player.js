// Plays a game that is one Blood module. Everything that decides or moves is inside the module; this file only fetches files,
// passes keys and fingers in, and hands pictures and sound to the browser.
import { openCard, cardHost } from './gpu.js'
import { sheetHost } from './sheet.js'
import { stageSound } from './audio.js'

const ok = async (url, priority = 'auto') => { const r = await fetch(url, { priority }); if (!r.ok) throw Error('Cannot load ' + url + ' (' + r.status + ')'); return r }

export const sumOf = (b) => { let h = b.length >>> 0; const k = Math.max(1, Math.floor(b.length / 997)); for (let i = 0; i < b.length; i += k) h = Math.imul(h ^ b[i], 16777619) >>> 0; return b.length + ':' + h }
export async function openGame({ instant, forgive = false, workers, largest, gentle, letters: lettersOf,  module: url, voice: voiceUrl, worklet: workletUrl, name = 'snow', assets, base, scene, overlay, words, fail, onAudioError, silent = false, pixelRatioLimit = 1.5, sharpness = 1, first = [], packs = {}, startPacks = [], seed, clock, screenPrograms, program, progress, shaderSource, feature, timing, onSay, lengths = null, quiet = false, recipes = null, patient = false, lazy = false, given = null, size = null, back, format, belt = null, ink = false, patience = 0 }) {
  const things = [null], free = [], decoder = new TextDecoder('utf-16le')
  const keep = (o) => { const h = free.length ? free.pop() : things.length; things[h] = o; return h }
  const memory = { get buffer() { return wasm.memory.buffer } }
  let wasm = null, g = 0n, fault = null
  const textAt = (at, n) => decoder.decode(new Uint8Array(memory.buffer, at >>> 0, n * 2))
  const [card, compiled] = await Promise.all([openCard({ element: scene, fail, forgive }), ok(url, 'high').then((r) => (r.headers.get('content-type')?.startsWith('application/wasm') ? WebAssembly.compileStreaming(r) : r.arrayBuffer().then((b) => WebAssembly.compile(b))))])
  const gpu = cardHost({ workers, largest, gentle, card, memory, things, keep, fail, screenPrograms, timing, back, format, patient, belt })
  const sheet = sheetHost({ card: ink ? { device: gpu.device, queue: gpu.queue, format: gpu.format, commands: gpu.commands, put: gpu.put, submit: gpu.submit, stats: gpu.stats, fail } : null, letters: lettersOf, upload: (b) => gpu.renewed(b), element: overlay, scene, memory, things, keep, textAt, show: gpu.show })
  // quiet: a probed copy without a sound engine of its own
  const own = null // a sound thread of a game would stand here
  const sound = own || stageSound(assets.Audio ?? {}, (f, p) => ok(base + f, p).then((r) => r.arrayBuffer()), onAudioError, { virtualOnly: silent, patience })

  // ---------- files
  // given: a page that brings the files itself keeps them in these
  const blobs = given?.Blob ?? new Map(), images = given?.Image ?? new Map(), shaders = new Map(), wordOf = new Map(), numbers = new Map()
  const read = async (f, p) => { const r = await ok(base + f, p); return f.endsWith('.gz') ? new Response(r.body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer() : r.arrayBuffer() }
  const fetchBlob = async (k, p) => { if (!blobs.has(k)) { const b = await read(assets.Blob[k], p); blobs.set(k, b) } }
  const have = new Map(); let said = ''
  function tell() { const list = []; for (const [k, v] of have) list.push(v === 1 ? k : v < 0 ? '!' + k : '~' + k + '=' + Math.floor(v * 100)); const w = words.packHave; if (w && (said = list.join('|')) !== w.value) w.value = said }
  async function fetchPack(k) {
    if (have.get(k) >= 0) return; have.set(k, 0); tell(); const list = packs[k] ?? []; let done = 0, at = 0
    const one = async () => { while (at < list.length) { await fetchBlob(list[at++]); have.set(k, ++done / list.length * 0.999); tell() } }
    try { await Promise.all([one(), one(), one(), one()]); have.set(k, 1) } catch (e) { have.set(k, -1); console.warn(String(e)) } tell()
  }
  let queue = Promise.resolve(); const wish = () => { const list = words.packWant.value.split('|').slice(1); for (const k of list) if (!(have.get(k) >= 0)) queue = queue.then(() => fetchPack(k)) }

  // ---------- the functions Blood calls
  // Pictures of games nobody has opened stay as packed as they came. The first time the game asks for one it is unpacked; until then `holding` is not 0, and whoever drives the pictures waits with painting
  let holding = 0; const wake = (i) => { i.asleep = false; i.waking = true; holding++; const t0 = performance.now(); i.again().then((b) => { if (i.empty) { i.empty = false; gpu.fill(i.texture, b); if (!i.flat) { b.close?.(); return } } i.bitmap = b }, (e) => console.warn('picture: ' + e)).finally(() => { i.waking = false; holding--; gpu.stats.woken = (gpu.stats.woken ?? 0) + 1; gpu.stats.wakeMs = Math.round((gpu.stats.wakeMs ?? 0) + performance.now() - t0) }) }
  let voice = null, waiting = 0; const exp = () => wasm, call = (f, ...a) => { try { return wasm[name + '_' + f](g, ...a) } catch (e) { throw fault ?? e } }
  const voices = { play(h, when) { const v = sound.Audio.play(things[h].name, when < 0 ? undefined : when); return v ? keep(v) : 0 } }
  const other = {
    fault(kind, a, b) { const what = ['', `nothing there, script place ${a}`, `no such function ${a}`, 'stopped', kind === 4 ? textAt(Number(a), Number(b)) : '', `place ${BigInt.asIntN(32, a)} of ${b}`][kind] ?? 'fault'; fault = Error('Blood: ' + what); throw fault },
    // Blood no longer uses this thing. A picture stays as long as somebody looks at it through a view.
    release(kind, h) {
      const o = things[h]; if (!o || o.shared || (kind === 7 && !o.loaded)) return; things[h] = null; free.push(h)
      if (kind === 1) { gpu.beltFirst(); o.raw.destroy() } else if (kind === 2) { o.gone = true; if (!o.views) o.raw.destroy() } else if (kind === 3 && o.texture && --o.texture.views === 0 && o.texture.gone) o.texture.raw.destroy(); else if (kind === 7 && o.again) { o.bitmap?.close?.(); o.bitmap = null; o.again = null }
    },
    say(at, n) { (onSay ?? console.log)(textAt(at, n)) },
    clock: clock ?? (() => performance.now() / 1000), time: () => (clock ? 1766534400 : Math.floor(Date.now() / 1000)), seed: () => seed ?? Date.now() / 1000,
    shader(at, n) { const k = textAt(at, n), s = shaders.get(k); return s ? gpu.shader(k, s) : 0 },
    blob(at, n) { const k = textAt(at, n); if (!blobs.has(k) && !(lazy && now_(k))) return 0; let h = numbers.get('b' + k); if (!h) numbers.set('b' + k, h = keep({ get blob() { return blobs.get(k) } })); return h },
    blob_size: (h) => things[h].blob.byteLength, // the game keeps the thing, the bytes behind it may go (packTaken)
    blob_read(h, at, to, n) { new Uint8Array(memory.buffer, to >>> 0, n >>> 0).set(new Uint8Array(things[h].blob, at >>> 0, n >>> 0)) },
    image(at, n) { const k = textAt(at, n), i = images.get(k); if (!i) return 0; if (i.asleep) wake(i); let h = numbers.get('i' + k); if (!h) numbers.set('i' + k, h = keep(i)); return h },
    image_width: (h) => things[h].width, image_height: (h) => things[h].height,
    image_view(h) { const i = things[h]; if (!i.texture && !i.bitmap && !i.again) return 0; if (!i.texture && !i.bitmap) { i.texture = gpu.blank(i.width, i.height); i.empty = true; if (!i.waking) wake(i) } if (!i.texture) { i.texture = gpu.image(i.bitmap); if (i.again && !i.flat) { i.bitmap.close?.(); i.bitmap = null } /* it lies on the card now; whoever wants it on the 2D sheet later gets it unpacked again */ } return gpu.host.texture_view(keepTexture(i), 99, 0, 0, 0, 0, 0) },
    image_load(at, n, ticket) { const sum = instant && sumOf(new Uint8Array(memory.buffer, at >>> 0, n >>> 0)), there = instant?.get(sum); if (instant && !there) (instant.unknown ??= new Map()).set(sum, new Blob([new Uint8Array(memory.buffer, at >>> 0, n >>> 0).slice()])); /* only the proof has `instant` */ if (there) { call('loaded', ticket, keep({ bitmap: there, width: there.width, height: there.height, loaded: true })); return } waiting++; const b = new Blob([new Uint8Array(memory.buffer, at >>> 0, n >>> 0).slice()]), again = () => createImageBitmap(b, { premultiplyAlpha: 'premultiply', colorSpaceConversion: 'none' }); again().then((bitmap) => call('loaded', ticket, keep({ bitmap, width: bitmap.width, height: bitmap.height, loaded: true, again })), () => call('loaded', ticket, 0)).catch(fail).finally(() => waiting--) },
    image_decode(at, n, ticket) { waiting++; const b = new Blob([new Uint8Array(memory.buffer, at >>> 0, n >>> 0).slice()]); createImageBitmap(b, { premultiplyAlpha: 'none', colorSpaceConversion: 'none' }).then((m) => pixels(m, ticket), () => call('decode_failed', ticket)).catch(fail).finally(() => waiting--) },
    word(at, n) { const k = textAt(at, n), w = words[k]; if (!w) return 0; let h = wordOf.get(k); if (!h) wordOf.set(k, h = keep(w)); return h },
    word_length: (h) => String(things[h].value).length,
    word_read(h, to) { const s = String(things[h].value), a = new Uint16Array(memory.buffer, to >>> 0, s.length); for (let k = 0; k < s.length; k++) a[k] = s.charCodeAt(k) },
    word_write(h, at, n) { things[h].value = n ? textAt(at, n) : '' },
    word_listen(h, ticket) { things[h].listen(() => call('word_changed', ticket)) },
    audio(at, n) { const k = textAt(at, n); if (!sound.audio(null, k)) return 0; let h = numbers.get('a' + k); if (!h) numbers.set('a' + k, h = keep({ name: k })); return h },
    audio_length: (h) => ((l) => l ? l[4] ?? l[0] : 0)(lengths?.[things[h]?.name]), audio_play: voices.play, audio_volume(h, v) { things[h].volume = v }, audio_stop(h, fade) { const v = things[h]; v.stop(v, fade) }, audio_done: () => 0,
    audio_clock: (k) => (k === 0 ? sound.Audio.time() : sound.Audio.sampleRate()),
    sound_want: () => 0, // a scene with sound also runs where nobody brought the recordings
    // the snow under the board: a second, small Blood module on the sound thread
    sound_start(seed) { voice?.end(); voice = voiceUrl ? sound.thread(silent ? null : ok(voiceUrl).then((r) => r.arrayBuffer()), name, seed) : null }, sound_row(at, n) { voice?.send(new Float32Array(memory.buffer, at >>> 0, n)) },
    event_hit() { hit?.() },
    // a picture file goes straight into one layer of a texture on the card, so what lies in its alpha (heights) stays exact
    picture_to(h, at, n, layer) { const k = textAt(at, n), f = assets.Picture?.[k]; if (!f) throw Error('no picture ' + k); left++; ok(base + f).then((r) => r.blob()).then((b) => createImageBitmap(b, { premultiplyAlpha: 'none', colorSpaceConversion: 'none' })).then((m) => { gpu.device.queue.copyExternalImageToTexture({ source: m }, { texture: things[h].raw, origin: [0, 0, layer], premultipliedAlpha: false }, [m.width, m.height]); m.close() }).catch(fail).finally(() => left--) },
    pictures_left: () => left, pipes_left: () => gpu.building,
  }
  // for tests on this Mac: a file that is not here yet is fetched on the spot
  const now_ = (k) => { if (!assets.Blob[k]) return false; const r = new XMLHttpRequest(); r.open('GET', base + assets.Blob[k], false); r.overrideMimeType('text/plain; charset=x-user-defined'); r.send(); if (r.status !== 200) return false; const t = r.responseText, b = new Uint8Array(t.length); for (let i = 0; i < b.length; i++) b[i] = t.charCodeAt(i); blobs.set(k, b.buffer); return true }
  let left = 0; let hit = null; const keepTexture = (i) => (i.textureNumber ??= keep(i.texture))
  let room = null
  function pixels(bitmap, ticket) {
    const { width, height } = bitmap; if (!room || room.canvas.width < width || room.canvas.height < height) room = new OffscreenCanvas(Math.max(width, room?.canvas.width ?? 0), Math.max(height, room?.canvas.height ?? 0)).getContext('2d', { willReadFrequently: true }); else room.clearRect(0, 0, width, height)
    room.drawImage(bitmap, 0, 0); bitmap.close(); const d = room.getImageData(0, 0, width, height).data, at = Number(call('decoded_room', width, height)); new Uint8Array(memory.buffer, at, d.length).set(d); call('decoded', ticket, width, height)
  }
  if (feature) { const f = gpu.host.feature; gpu.host.feature = (k) => feature[k] ?? f(k) }
  other.let_go = (kind, h) => other.release(kind, h)
  if (own) { Object.assign(other, own.host); other.audio = (at, n) => own.numberOf(textAt(at, n)) }
  const env = {}; for (const t of [gpu.host, sheet.host, other]) for (const k in t) env['ubh_' + k] = t[k]
  for (const i of WebAssembly.Module.imports(compiled)) if (i.kind === 'function' && !env[i.name]) throw Error('This player does not know ' + i.name)
  wasm = (await WebAssembly.instantiate(compiled, { env })).exports; wasm.__wasm_call_ctors?.()

  // ---------- the first files
  const work = []; let programs = Object.keys(assets.Shader ?? {}).length // when the last text is here all programs known from before are made, while the rest still loads
  for (const [k, f] of Object.entries(assets.Image ?? {})) work.push(async () => { const bitmap = await createImageBitmap(new Blob([await read(f)]), { premultiplyAlpha: 'premultiply', colorSpaceConversion: 'none' }); images.set(k, { bitmap, width: bitmap.width, height: bitmap.height }) })
  for (const [k, f] of Object.entries(assets.Font ?? {})) work.push(async () => { const data = await read(f); document.fonts.add(await new FontFace(k.replace('@', '-') /* iPadOS 26.0 allows no @ in a name */, data, k.includes('@') ? {} : { weight: '100 1000' }).load()); sheet.font(k, data); if (sharpness === 2) sheet.contours(k, data) })
  for (const [k, f] of Object.entries(assets.Shader ?? {})) work.push(async () => { const t = await (await ok(base + f)).text(); const code = shaderSource ? shaderSource(k, t) : t; shaders.set(k, code); if (recipes) { gpu.shader(k, code); if (!--programs) gpu.prepare(await recipes) } })
  const packed = new Set(Object.values(packs ?? {}).flat()), now = new Set(lazy ? first : [...Object.keys(assets.Blob).filter((k) => !packed.has(k)), ...first, ...startPacks.flatMap((p) => packs[p])]); for (const k of now) work.push(() => fetchBlob(k, 'high'))
  let at = 0, done = 0; const worker = async () => { while (at < work.length) { await work[at++](); progress?.(++done, work.length) } }; await Promise.all(Array.from({ length: 8 }, worker)); for (const p of startPacks) have.set(p, 1); tell()
  if (packs) words.packWant?.listen(wish)

  g = wasm[name + '_new'](); call('init')
  const resize = () => { const [w, h, dpr] = size ? size() : [innerWidth, innerHeight, Math.min(devicePixelRatio || 1, pixelRatioLimit)]; sheet.resize(w, h, dpr, sharpness); call('resize', w, h, dpr) }; resize()
  const state = (k) => call('state', k)
  // timing: what each part of a picture takes
  const parts = timing ? { begin: 0, draw: 0, end: 0, submit: 0, tidy: 0, n: 0 } : null
  const draw = parts ? () => { const p = performance, a = p.now(); sheet.begin(); const b = p.now(); call('draw'); const c = p.now(); sheet.end(); const d = p.now(); gpu.endPicture(); const e = p.now(); call('tidy', 1); const f = p.now(); parts.begin += b - a; parts.draw += c - b; parts.end += d - c; parts.submit += e - d; parts.tidy += f - e; parts.n++ }
    : () => { sheet.begin(); call('draw'); sheet.end(); gpu.endPicture(); call('tidy', 1) }
  return {
    get block() { return g }, wasm, call, state, parts, gpu, sheet, sound, things, draw, resize, words, blobs, get waiting() { return waiting }, get holding() { return holding }, get fault() { return fault },
    advance: (dt) => call('advance', dt), step(dt = 1 / 60) { call('advance', dt); draw() },
    send(kind, onHit, ...a) { if ((kind === 'key' && a[1] === 0) || (kind === 'pointer' && a[0] !== 1) || kind === 'pad') gpu.arm(); hit = onHit; try { return call(kind, ...a) } finally { hit = null } },
    heap: () => ({ made: call('heap', 0), live: call('heap', 1), rounds: call('heap', 2), pages: call('heap', 3), big: call('heap', 4), marked: call('heap', 5), memory: memory.buffer.byteLength }),
  }
}
export { ok }
