// Paths, text and pictures of the instruments and menus, on a canvas above the scene.
// The game says everything it wants to see in every picture. The sheet remembers what it was told last time and paints only the spots
// where something changed: most of a menu or of the instruments stands still, and then it costs next to nothing.
import { fontContours } from '../stage/contours.js'
import { inkPainter, ttf } from './ink.js'
const JOINS = ['miter', 'round', 'bevel'], CAPS = ['butt', 'round', 'square']
const MIX = ['source-over', 'lighter', 'multiply', 'screen', 'overlay', 'darken', 'lighten', 'color-dodge', 'color-burn', 'hard-light', 'soft-light', 'difference', 'exclusion', 'hue', 'saturation', 'color', 'luminosity']
const colors = new Map()
function color(n) { let v = colors.get(n); if (v === undefined) { v = '#' + (((n << 8) | (n >>> 24)) >>> 0).toString(16).padStart(8, '0'); if (colors.size === 512) colors.clear(); colors.set(n, v) } return v }

// words of a path: 1 move, 2 line, 3 quadratic, 4 cubic, 5 close; how long each is
const SIZES = [0, 3, 3, 5, 7, 1]
// A shape. The browser's own paths are made only when the browser has to paint it
class Shape {
  constructor(words, rings, x0, y0, x1, y1) { this.words = words; this.rings = rings; this.x0 = x0; this.y0 = y0; this.x1 = x1; this.y1 = y1; this.whole = null; this.clock = null }
  path(from, to, q) { const W = this.words, F = new Float32Array(W.buffer, W.byteOffset, W.length); for (let k = from; k < to; k += SIZES[W[k]]) switch (W[k]) { case 1: q.moveTo(F[k + 1], F[k + 2]); break; case 2: q.lineTo(F[k + 1], F[k + 2]); break; case 3: q.quadraticCurveTo(F[k + 1], F[k + 2], F[k + 3], F[k + 4]); break; case 4: q.bezierCurveTo(F[k + 1], F[k + 2], F[k + 3], F[k + 4], F[k + 5], F[k + 6]); break; default: q.closePath() } return q }
  get p() { return (this.whole ??= this.path(0, this.words.length, new Path2D())) }
  // Rive's rule: a shape is filled where its outline runs clockwise. What runs the other way cuts a hole into others and is nothing by itself
  get fill() {
    if (this.clock) return this.clock; const { rings } = this; if (!rings.some((r) => r.area < 0)) return (this.clock = this.p)
    const good = rings.filter((r) => r.area >= 0), kept = rings.filter((r) => r.area >= 0 || good.some((g) => g.x0 < r.x1 && g.x1 > r.x0 && g.y0 < r.y1 && g.y1 > r.y0)); if (kept.length === rings.length) return (this.clock = this.p); const q = new Path2D(); if (good.length) for (const r of kept) this.path(r.at, r.end, q); return (this.clock = q)
  }
}

export function sheetHost({ card = null, letters: known, upload = () => {}, element, scene, memory, things, keep, textAt, show }) {
  // The sheet on top lies in the page. Others are only there while a canvas lies over something drawn before it; the card lays those together
  // card: the graphics card paints the sheet itself (ink.js); the page's canvas is then a surface of the card, and a small canvas aside only measures letters and paints what ink does not know
  const surface = card ? element.getContext('webgpu') : null; surface?.configure({ device: card.device, format: card.format, alphaMode: 'premultiplied', usage: GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT })
  const top = { element, ctx: card ? new OffscreenCanvas(8, 8).getContext('2d') : element.getContext('2d'), whole: true, from: 0, to: 0 }, under = []; let ctx = top.ctx, now0 = 0, now1 = 0
  const fonts = new Map(), outlines = new Map(); let scale = 1, U32 = new Uint32Array(0), F32
  // What was said in this picture and in the one before. An entry: what is drawn, with which pen, where, how strong, inside which clips, and the spot it covers
  const page = () => ({ list: [], n: 0, pens: new Uint32Array(4096), used: 0 }); let now = page(), old = page(), serial = 0, clips = []
  const M = new Float64Array(6 * 128), A = new Float64Array(128), C = new Array(128).fill(null); let depth = 0
  const stats = { said: 0, painted: 0, spots: 0, share: 0 }
  const words = () => { if (U32.buffer !== memory.buffer) { U32 = new Uint32Array(memory.buffer); F32 = new Float32Array(memory.buffer) } }
  function readPaint(at, W = U32, F = F32) {
    let p = at; const o = { style: W[p], join: JOINS[W[p + 1]], cap: CAPS[W[p + 2]], blend: W[p + 3], color: W[p + 4], thickness: F[p + 5], feather: F[p + 6], stops: null }, n = W[p + 7]
    if (n) { p += 8; o.x0 = F[p]; o.y0 = F[p + 1]; o.x1 = F[p + 2]; o.y1 = F[p + 3]; p += 4; o.stops = []; for (let k = 0; k < n; k++, p += 2) o.stops.push([F[p], W[p + 1]]) } return o
  }
  const penOf = (at) => { words(); return readPaint(at >>> 2) }
  // ---------- something that moves, smeared like in a film camera: what is said between begin and end goes onto a page of its own (one entry of kind 6), is painted once and then laid over itself along its way
  const groups = [], pages = [], pools = []; let pagesUsed = 0, stop = undefined, offX = 0, offY = 0
  function smearBegin() { groups.push({ was: now, clip: C[depth], stop }); const p = (pages[pagesUsed++] ??= page()); p.n = 0; p.used = 0; now = p; stop = C[depth] ?? undefined }
  const times = (p, q) => [p[0] * q[0] + p[2] * q[1], p[1] * q[0] + p[3] * q[1], p[0] * q[2] + p[2] * q[3], p[1] * q[2] + p[3] * q[3], p[0] * q[4] + p[2] * q[5] + p[4], p[1] * q[4] + p[3] * q[5] + p[5]]
  // half of a movement: done twice it is the whole. A turn stays a turn, so what spins is smeared round
  function halfOf(t) { const det = t[0] * t[3] - t[1] * t[2], s = det > 0 ? Math.sqrt(det) : 0, u = t[0] + t[3] + 2 * s; if (!(det > 1e-9) || !(u > 1e-6)) return [(1 + t[0]) / 2, t[1] / 2, t[2] / 2, (1 + t[3]) / 2, t[4] / 2, t[5] / 2]; const v = Math.sqrt(u), a = (t[0] + s) / v, b = t[1] / v, c = t[2] / v, d = (t[3] + s) / v, w = (a + 1) * (d + 1) - b * c; return [a, b, c, d, ((d + 1) * t[4] - c * t[5]) / w, ((a + 1) * t[5] - b * t[4]) / w] }
  function smearEnd(a, b, c, d, e, f) {
    const g = groups.pop(), p = now; now = g.was; stop = g.stop; let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity; for (let k = 0; k < p.n; k++) { const l = p.list[k]; if (l.x1 <= l.x0 || l.y1 <= l.y0) continue; x0 = Math.min(x0, l.x0); y0 = Math.min(y0, l.y0); x1 = Math.max(x1, l.x1); y1 = Math.max(y1, l.y1) } if (!(x1 > x0)) return
    // the movement as the dots of the picture see it
    const m = depth * 6, S = [M[m], M[m + 1], M[m + 2], M[m + 3], M[m + 4], M[m + 5]], det = S[0] * S[3] - S[1] * S[2], back = [S[3] / det, -S[1] / det, -S[2] / det, S[0] / det, (S[2] * S[5] - S[3] * S[4]) / det, (S[1] * S[4] - S[0] * S[5]) / det]; let way = Math.abs(det) < 1e-9 ? [1, 0, 0, 1, 0, 0] : times(times(S, [a, b, c, d, e, f]), back), far = 0, X0 = x0, Y0 = y0, X1 = x1, Y1 = y1
    const mid = halfOf(way); for (const t of [mid, way]) for (const [x, y] of [[x0, y0], [x1, y0], [x0, y1], [x1, y1]]) { const u = t[0] * x + t[2] * y + t[4], v = t[1] * x + t[3] * y + t[5]; if (t === way) far = Math.max(far, Math.hypot(u - x, v - y)); X0 = Math.min(X0, u); X1 = Math.max(X1, u); Y0 = Math.min(Y0, v); Y1 = Math.max(Y1, v) } if (!(far < 1e5)) { way = [1, 0, 0, 1, 0, 0]; far = 0; X0 = x0; X1 = x1; Y0 = y0; Y1 = y1 }
    // only what can come into the picture
    const more = Math.min(far, 400) + 4; X0 = Math.max(Math.floor(X0) - 3, -more); Y0 = Math.max(Math.floor(Y0) - 3, -more); X1 = Math.min(Math.ceil(X1) + 3, element.width + more); Y1 = Math.min(Math.ceil(Y1) + 3, element.height + more); if (X1 <= X0 || Y1 <= Y0) return
    const steps = [], n = far < 0.7 ? 0 : Math.max(1, Math.min(5, Math.ceil(Math.log2(far / 1.5)))); let t = way; for (let k = 0; k < n; k++) steps.push((t = halfOf(t)))
    const l = (now.list[now.n] ??= {}); now.n++; l.kind = 6; l.ref = { page: p, stop: g.clip ?? undefined, steps, x: Math.floor(X0), y: Math.floor(Y0), w: Math.ceil(X1) - Math.floor(X0), h: Math.ceil(Y1) - Math.floor(Y0), done: null }; l.id = ++serial; l.a = l.d = 1; l.b = l.c = l.e = l.f = 0; l.alpha = 1; l.clip = g.clip; l.pen = -1; l.words = 0; l.soft = true; l.mesh = null; l.x0 = l.ref.x; l.y0 = l.ref.y; l.x1 = l.ref.x + l.ref.w; l.y1 = l.ref.y + l.ref.h
    for (let q = l.clip; q && q !== stop; q = q.parent) { l.x0 = Math.max(l.x0, q.x0); l.y0 = Math.max(l.y0, q.y0); l.x1 = Math.min(l.x1, q.x1); l.y1 = Math.min(l.y1, q.y1) }
  }
  // two sheets for every smeared thing of a picture; they grow and are kept
  function sheetsOf(k, w, h) { const q = (pools[k] ??= [0, 1].map(() => { const e = new OffscreenCanvas(8, 8); return { e, c: e.getContext('2d') } })); for (const o of q) if (o.e.width < w || o.e.height < h) { o.e.width = Math.max(o.e.width, Math.ceil(w / 64) * 64); o.e.height = Math.max(o.e.height, Math.ceil(h / 64) * 64) } return q }
  let smears = 0
  function smeared(g) {
    if (g.done) return g.done; const [p, q] = sheetsOf(smears++, g.w, g.h), was = [ctx, now, offX, offY], clean = (c) => { c.setTransform(1, 0, 0, 1, 0, 0); c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1; c.clearRect(0, 0, g.w, g.h) }; clean(p.c); p.c.textRendering = 'geometricPrecision'; p.c.textBaseline = 'alphabetic'; ctx = p.c; now = g.page; offX = g.x; offY = g.y; let inside = null
    for (let k = 0; k < now.n; k++) { const l = now.list[k]; if (l.kind === 4 || l.x1 <= l.x0 || l.y1 <= l.y0) continue; const clip = l.clip === g.stop ? null : l.clip; if (clip !== inside) { if (inside) ctx.restore(); inside = clip; if (inside) { ctx.save(); clipTo(inside, g.stop) } } paint(l) } if (inside) ctx.restore(); [ctx, now, offX, offY] = was
    // half of it stays, half of it is laid where it was a little earlier: after five rounds it stands in 32 places
    let from = p, to = q; for (const t of g.steps) { const c = to.c; clean(c); c.imageSmoothingEnabled = true; c.globalAlpha = 0.5; c.drawImage(from.e, 0, 0, g.w, g.h, 0, 0, g.w, g.h); c.globalCompositeOperation = 'lighter'; c.setTransform(t[0], t[1], t[2], t[3], t[0] * g.x + t[2] * g.y + t[4] - g.x, t[1] * g.x + t[3] * g.y + t[5] - g.y); c.drawImage(from.e, 0, 0, g.w, g.h, 0, 0, g.w, g.h); [from, to] = [to, from] } return (g.done = from.e)
  }
  // ---------- one entry
  function say(kind, ref, id, pen, x0, y0, x1, y1, grow) {
    const m = depth * 6, a = M[m], b = M[m + 1], c = M[m + 2], d = M[m + 3], e = M[m + 4], f = M[m + 5], l = (now.list[now.n] ??= {}); now.n++
    l.kind = kind; l.ref = ref; l.id = id; l.a = a; l.b = b; l.c = c; l.d = d; l.e = e; l.f = f; l.alpha = A[depth]; l.clip = C[depth]; l.pen = -1; l.words = 0; l.soft = false; l.mesh = null; let blur = 2
    if (pen) {
      words(); const p = pen >>> 2, n = U32[p + 7], size = n ? 12 + n * 2 : 8; if (now.used + size > now.pens.length) { const more = new Uint32Array(now.pens.length * 2); more.set(now.pens); now.pens = more; now.floats = null }
      now.pens.set(U32.subarray(p, p + size), now.used); l.pen = now.used; l.words = size; now.used += size
      if (U32[p]) grow += F32[p + 5] * (U32[p + 1] === 0 && kind === 1 ? 5 : 0.6) || 1; if (F32[p + 6] > 0) { const r = F32[p + 6] * Math.hypot(a, b); blur += r * 1.7; l.soft = r >= 1 }
    }
    const hw = (x1 - x0) / 2 + grow, hh = (y1 - y0) / 2 + grow, x = (x0 + x1) / 2, y = (y0 + y1) / 2, cx = a * x + c * y + e, cy = b * x + d * y + f, w = Math.abs(a) * hw + Math.abs(c) * hh + blur, h = Math.abs(b) * hw + Math.abs(d) * hh + blur
    l.x0 = Math.floor(cx - w); l.y0 = Math.floor(cy - h); l.x1 = Math.ceil(cx + w); l.y1 = Math.ceil(cy + h)
    for (let q = l.clip; q && q !== stop; q = q.parent) { l.x0 = Math.max(l.x0, q.x0); l.y0 = Math.max(l.y0, q.y0); l.x1 = Math.min(l.x1, q.x1); l.y1 = Math.min(l.y1, q.y1) }
  }
  function alike(p, q) {
    if (p.id !== q.id || p.kind !== q.kind || p.e !== q.e || p.f !== q.f || p.a !== q.a || p.b !== q.b || p.c !== q.c || p.d !== q.d || p.alpha !== q.alpha || p.clip !== q.clip || p.words !== q.words) return false
    const u = now.pens, v = old.pens; for (let k = 0, i = p.pen, j = q.pen; k < p.words; k++) if (u[i + k] !== v[j + k]) return false; return true
  }
  function use(p) {
    let s; if (p.stops) { s = p.y1 === p.y1 ? ctx.createLinearGradient(p.x0, p.y0, p.x1, p.y1) : ctx.createRadialGradient(p.x0, p.y0, 0, p.x0, p.y0, Math.max(0, p.x1)); for (const [at, c] of p.stops) s.addColorStop(Math.min(1, Math.max(0, at)), color(c)) } else s = color(p.color)
    if (p.style) { ctx.strokeStyle = s; ctx.lineJoin = p.join; ctx.lineCap = p.cap; ctx.lineWidth = p.thickness || 1 } else ctx.fillStyle = s
  }
  const css = (o) => (o.css ??= o.font.weight + ' ' + o.size + 'px "' + o.font.family + '",sans-serif')
  function fontOf(name, weight) {
    const id = name + weight; let f = fonts.get(id); if (f) return f
    // name: under which our tables know the font; family: what the browser calls it, without the @ that iPadOS 26.0 refuses
    const own = name + '@' + weight, seen = name + '-' + weight; let family = name; if (document.fonts.check('16px "' + seen + '"') && [...document.fonts].some((x) => x.family.replace(/"/g, '') === seen)) { name = own; family = seen; weight = 400 }
    const em = 2048; ctx.font = weight + ' ' + em + 'px "' + family + '"'; const g = ctx.measureText('H'), x = ctx.measureText('x')
    f = { name, family, weight, metrics: [(g.fontBoundingBoxAscent ?? g.actualBoundingBoxAscent) / em, (g.fontBoundingBoxDescent ?? 0) / em, -g.actualBoundingBoxAscent / em, -x.actualBoundingBoxAscent / em] }; f.metrics[4] = f.metrics[0] + f.metrics[1]; f.h = keep(f); fonts.set(id, f); return f
  }
  const texts = new Map(), meshes = new Map()
  // How wide some letters are, as Rive has it: HarfBuzz works in whole steps of 1/2048 of the size of the letters, a letter and the room to the next one together; added up in 32 bits
  const EM = 2048, SCRIPTS = [/\p{Script=Latin}|[\ue000-\ue0ff]/u, /\p{Script=Cyrillic}/u, /\p{Script=Armenian}/u, /\p{Script=Greek}/u, /[^\p{Script=Common}\p{Script=Inherited}]/u], scripts = new Map()
  const scriptOf = (c) => { let k = scripts.get(c); if (k === undefined) scripts.set(c, k = SCRIPTS.findIndex((r) => r.test(c)) + 1); return k }
  function letters(f, v) {
    if (!f.ones && known?.[f.name]) { const { ones, rows, sets, joined = [] } = known[f.name], o = f.ones = new Map(), w = f.twos = new Map(); [...ones[0]].forEach((c, i) => o.set(c, ones[1][i])); for (const [a, ...r] of rows) for (let i = 0; i < r.length; i += 2) for (const x of a) for (const y of sets[r[i + 1]]) w.set(x + y, r[i]); f.known = new Set(o.keys()); f.joined = joined.map((t, k) => [t, String.fromCharCode(0xe000 + k)]).sort((a, b) => b[0].length - a[0].length) }
    const kept = f.wides ??= new Map(), old = kept.get(v); if (old) return old
    const one = f.ones ??= new Map(), two = f.twos ??= new Map(); let t = v; if (f.joined) for (const [a, b] of f.joined) if (t.includes(a)) t = t.replaceAll(a, b); const l = [...t], out = new Int32Array(l.length), was = ctx.font; let set = false; const wide = (t) => { if (!set) { ctx.font = f.weight + ' ' + EM + 'px "' + f.family + '",sans-serif'; set = true } return ctx.measureText(t).width }
    let kind = 0; for (let i = 0; i < l.length; i++) { const c = l[i]; let n = l[i + 1]; kind = scriptOf(c) || kind; if (n !== undefined) { const k = scriptOf(n); if (k && k !== kind) n = undefined } /* a word in another script, or the first word after signs and numbers, is shaped by itself */ let w = one.get(c); if (w === undefined) one.set(c, w = wide(c)); let k = 0; if (n !== undefined) { const p = c + n; k = two.get(p); if (k === undefined && f.known?.has(c) && f.known.has(n)) two.set(p, k = 0); if (k === undefined) { let m = one.get(n); if (m === undefined) one.set(n, m = wide(n)); two.set(p, k = Math.round(wide(p) - w - m)) } } out[i] = Math.round(w) + k }
    if (set) ctx.font = was; if (kept.size > 4096) kept.clear(); out.text = l; kept.set(v, out); return out
  }
  const f32 = Math.fround; function wideOf(o, v) { const l = letters(o.font, v), k = f32(o.size / EM); let x = 0; for (let i = 0; i < l.length; i++) x = f32(x + f32(l[i] * k)); return x }
  // Lines of a text: words go to the next line when there is a width, the last line that fits ends in "…" when asked for
  function layout(s) {
    if (s.layout) return s.layout
    const out = [], width = s.maxWidth || Infinity, height = s.maxHeight || Infinity; let x = 0, y = 0, asc = 0, desc = 0, wide = 0, lines = 1
    for (const o of s.runs) {
      const { value } = o, m = o.font.metrics; ctx.font = css(o); const line = o.lineHeight >= 0 ? o.lineHeight : m[4] * o.size, top = m[0] * o.size, bottom = m[1] * o.size, baseline = s.origin ? 0 : top + (line - top - bottom) / 2
      asc = Math.max(asc, top - baseline); desc = Math.max(desc, bottom + baseline)
      const put = (v) => { out.push({ value: v, run: o, x, y: y + baseline }); x = f32(x + wideOf(o, v)); wide = Math.max(wide, x) }
      if (!s.maxWidth && !value.includes('\n')) { put(value); continue }
      const parts = value.split('\n'); let done = false
      for (let i = 0; i < parts.length && !done; i++) {
        let t = ''; const endLine = () => { if (y + line * 2 > height) { if (s.overflow === 3) { while (t && wideOf(o, t + '…') > width - x) t = t.slice(0, -1); t += '…' } put(t); done = true } else { put(t); x = 0; y += line; lines++ } }
        for (const w of parts[i].split(' ')) { const next = t ? t + ' ' + w : w; if (t && wideOf(o, next) > width - x) { endLine(); if (done) break; t = w } else t = next }
        if (done) break; if (i + 1 < parts.length) endLine(); else put(t)
      }
      if (done) break
    }
    // lines in the middle or at the right of the width they were given
    if (s.align && s.maxWidth) { const ends = new Map(); for (const o of out) ends.set(o.y, Math.max(ends.get(o.y) ?? 0, o.x + wideOf(o.run, o.value))); for (const o of out) o.x += (s.maxWidth - ends.get(o.y)) * (s.align === 2 ? 0.5 : 1) }
    // the same words in the same look are the same text, whoever says them
    const key = [s.align ?? 0, s.maxWidth, s.maxHeight, s.overflow, s.origin, ...s.runs.flatMap((o) => [css(o), o.lineHeight, o.value, o.paint ? JSON.stringify(o.paint) : ''])].join('\u0001'); let id = texts.get(key); if (!id) { if (texts.size > 4096) texts.clear(); texts.set(key, id = ++serial) }
    return (s.layout = { out, id, box: [0, -asc, wide, y + desc, lines], big: Math.max(0, ...s.runs.map((o) => o.size)) })
  }
  // A picture whose unpacked form was given back after it went to the card: unpacked once more, seen a picture or two later
  function fetchAgain(image) { if (image.again && !image.coming) { image.coming = true; image.again().then((b) => { image.bitmap = b; image.id = ++serial }, () => {}).finally(() => { image.coming = false }) } return false }
  // Shapes by their content: a game often builds the same plate anew in one path object for every picture. The same words are the same shape, and what has not changed is not painted again
  let shapes = new Map(), older = new Map()
  function known_(p, n) {
    let a = 0x811c9dc5 ^ n, b = 0x1000193; for (let k = p, e = p + n; k < e; k++) { const v = U32[k]; a = Math.imul(a ^ v, 0x01000193); b = Math.imul(b + v ^ b >>> 13, 0x5bd1e995) }
    const key = (a >>> 0) * 0x100000 + (b >>> 12); let m = shapes.get(key); if (!m && (m = older.get(key))) shapes.set(key, m)
    if (m) { let k = 0; if (m.words.length === n) while (k < n && m.words[k] === U32[p + k]) k++; if (k === n) return m }
    return key
  }
  const host = {
    draw_state(op, a, b, c, d, e, f) {
      const m = depth * 6
      if (op === 2) { const A0 = M[m], B0 = M[m + 1], C0 = M[m + 2], D0 = M[m + 3]; M[m + 4] += A0 * e + C0 * f; M[m + 5] += B0 * e + D0 * f; M[m] = A0 * a + C0 * b; M[m + 1] = B0 * a + D0 * b; M[m + 2] = A0 * c + C0 * d; M[m + 3] = B0 * c + D0 * d }
      else if (op === 4) smearBegin(); else if (op === 5) smearEnd(a, b, c, d, e, f)
      else if (op === 0) { if (depth === 127) throw Error('Too many states of the pen inside one another'); M.copyWithin(m + 6, m, m + 6); A[depth + 1] = A[depth]; C[depth + 1] = C[depth]; depth++ } else if (op === 1) { if (depth > 0) depth-- } else A[depth] *= Math.max(0, Math.min(1, a))
    },
    path_set(h, at, n) {
      words(); let p = at >>> 2; const end = p + n, o = h ? things[h] : null
      if (o && o.words.length === n) { let k = 0; while (k < n && o.words[k] === U32[p + k]) k++; if (k === n) return h }
      const there = known_(p, n); if (typeof there === 'object') { if (o) { Object.assign(o, there); return h } return keep({ ...there }) }
      const copy = U32.slice(p, end), from = p, rings = []; let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity, ring = null, lx = 0, ly = 0
      const near = (k) => { ring ??= open(p); for (let i = p + 1; i < p + 1 + k; i += 2) { const x = F32[i], y = F32[i + 1]; ring.area += lx * y - x * ly; lx = x; ly = y; if (x < ring.x0) ring.x0 = x; if (x > ring.x1) ring.x1 = x; if (y < ring.y0) ring.y0 = y; if (y > ring.y1) ring.y1 = y } p += k + 1 }
      const open = (at) => { const r = { at: at - from, end: 0, area: 0, sx: lx, sy: ly, x0: Infinity, y0: Infinity, x1: -Infinity, y1: -Infinity }; rings.push(r); return r }, shut = () => { if (ring) { ring.area += lx * ring.sy - ring.sx * ly; ring.end = p - from; if (ring.x0 < x0) x0 = ring.x0; if (ring.x1 > x1) x1 = ring.x1; if (ring.y0 < y0) y0 = ring.y0; if (ring.y1 > y1) y1 = ring.y1; ring = null } }
      while (p < end) { const k = SIZES[U32[p]]; if (!k) throw Error('Unknown word in a path'); if (U32[p] === 1) { shut(); lx = F32[p + 1]; ly = F32[p + 2]; ring = open(p) } if (k > 1) near(k - 1); else p++ } shut()
      const made = { ref: new Shape(copy, rings, x0, y0, x1, y1), words: copy, id: ++serial, x0, y0, x1, y1 }; if (shapes.size > 3000) { older = shapes; shapes = new Map() } shapes.set(there, made); if (o) { Object.assign(o, made); return h } return keep(made)
    },
    draw_path(h, at) { const q = things[h]; if (A[depth] >= 0.5 / 255 && q.x1 >= q.x0) say(1, q.ref, q.id, at, q.x0, q.y0, q.x1, q.y1, 0) },
    clip_path(h) {
      const q = things[h], m = depth * 6, parent = C[depth]; let c = clips.find((c) => c.id === q.id && c.parent === parent && c.a === M[m] && c.b === M[m + 1] && c.c === M[m + 2] && c.d === M[m + 3] && c.e === M[m + 4] && c.f === M[m + 5])
      if (!c) {
        const a = M[m], b = M[m + 1], cc = M[m + 2], d = M[m + 3], e = M[m + 4], f = M[m + 5], hw = Math.max(0, q.x1 - q.x0) / 2, hh = Math.max(0, q.y1 - q.y0) / 2, x = (q.x0 + q.x1) / 2 || 0, y = (q.y0 + q.y1) / 2 || 0, cx = a * x + cc * y + e, cy = b * x + d * y + f, w = Math.abs(a) * hw + Math.abs(cc) * hh + 1, z = Math.abs(b) * hw + Math.abs(d) * hh + 1
        c = { parent, id: q.id, ref: q.ref, a, b, c: cc, d, e, f, x0: Math.floor(cx - w), y0: Math.floor(cy - z), x1: Math.ceil(cx + w), y1: Math.ceil(cy + z) }; clips.push(c); if (clips.length > 96) clips = clips.slice(48)
      } C[depth] = c
    },
    draw_image(h, sampler, blend, opacity) {
      const image = things[h]; if (!image) return; if (!image.bitmap && !image.ink && !image.screen && !fetchAgain(image)) return; image.flat = true
      if (A[depth] * opacity < 0.5 / 255) return; if (image.screen) { say(4, image, image.id ??= ++serial, 0, 0, 0, image.width, image.height, 0); now.list[now.n - 1].alpha *= opacity; return }
      image.id ??= ++serial; say(3, image, image.id, 0, 0, 0, image.width, image.height, 0); const l = now.list[now.n - 1]; l.alpha *= opacity; l.id += (blend * 64 + sampler) / 4096; l.blend = blend; l.sampler = sampler
    },
    // A picture bent over triangles
    draw_mesh(h, sampler, blend, opacity, corners, places, n, faces, m) {
      const image = things[h]; if (!image || A[depth] * opacity < 0.5 / 255 || !n || !m) return; if (!image.bitmap && !image.ink && !image.screen && !fetchAgain(image)) return; image.flat = true; words(); const c = corners >>> 2, p = places >>> 2, f = faces >>> 2
      let a = 0x811c9dc5, b = 0x1000193; const mix = (v) => { a = Math.imul(a ^ v, 0x01000193); b = Math.imul(b + v ^ b >>> 13, 0x5bd1e995) }; for (let k = 0; k < n; k++) { mix(U32[c + k]); mix(U32[p + k]) } for (let k = 0; k < m; k++) mix(U32[f + k])
      const id = (image.id ??= ++serial) + ((a >>> 0) * 0x100000 + (b >>> 12)) / 0x10000000000000; let mesh = meshes.get(id)
      if (!mesh) { let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity; for (let k = 0; k < n; k += 2) { const x = F32[c + k], y = F32[c + k + 1]; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y } mesh = { image, corners: F32.slice(c, c + n), places: F32.slice(p, p + n), faces: U32.slice(f, f + m), x0, y0, x1, y1 }; if (meshes.size > 3000) meshes.clear(); meshes.set(id, mesh) }
      say(image.screen ? 4 : 5, image.screen ? image : mesh, id, 0, mesh.x0, mesh.y0, mesh.x1, mesh.y1, 0); const l = now.list[now.n - 1]; l.alpha *= opacity; l.blend = blend; l.sampler = sampler; l.mesh = mesh
    },
    font(at, n, weight) { return fontOf(textAt(at, n), weight || 400).h },
    font_metric(h, k) { return things[h].metrics[k] },
    text_new() { return keep({ runs: [], layout: null, maxWidth: 0, maxHeight: 0, overflow: 0, origin: 0 }) },
    text_clear(h) { const s = things[h]; s.runs = []; s.layout = null },
    text_append(h, at, n, font, size, lineHeight, spacing, paint) { const s = things[h]; s.runs.push({ value: textAt(at, n), font: things[font], size, lineHeight, paint: paint ? penOf(paint) : null }); s.layout = null },
    text_shape(h, maxWidth, maxHeight, sizing, overflow, align, wrap, origin) { const s = things[h]; if (s.maxWidth !== maxWidth || s.maxHeight !== maxHeight || s.overflow !== overflow || s.origin !== origin || (s.align ?? 0) !== (align < 3 ? align : 0)) { s.align = align < 3 ? align : 0; s.maxWidth = maxWidth; s.maxHeight = maxHeight; s.overflow = overflow; s.origin = origin; s.layout = null } },
    text_paint(h, k, paint) {
      const s = things[h], r = s.runs[k]; if (!r) return; words(); const p = paint >>> 2, n = U32[p + 7] ? 12 + U32[p + 7] * 2 : 8; let same = r.words?.length === n; for (let i = 0; same && i < n; i++) same = r.words[i] === U32[p + i]; if (same) return
      // another colour: the letters stay where they are
      const q = s.runs[k] = { ...r, paint: readPaint(p), words: U32.slice(p, p + n) }, l = s.layout; if (l) s.layout = { ...l, id: ++serial, out: l.out.map((o) => (o.run === r ? { ...o, run: q } : o)) }
    },
    text_measure(h, k) { return layout(things[h]).box[k] },
    text_draw(h, paint) { if (A[depth] < 0.5 / 255) return; const q = layout(things[h]); if (q.out.length) say(2, q, q.id, paint, q.box[0], q.box[1], q.box[2], q.box[3], q.big * 0.35) },
    image_pixels(w, h, at, bytes) {
      const src = new Uint8Array(memory.buffer, at >>> 0, w * h * 4), image = new ImageData(w, h), px = image.data; px.set(src)
      for (let i = 0; i < src.length; i += 4) { const a = src[i + 3]; if (a === 255 || a === 0) continue; px[i] = src[i] * 255 / a; px[i + 1] = src[i + 1] * 255 / a; px[i + 2] = src[i + 2] * 255 / a }
      const canvas = new OffscreenCanvas(w, h); canvas.getContext('2d').putImageData(image, 0, 0); return keep({ bitmap: canvas, width: w, height: h })
    },
  }
  // ---------- boards: small sheets of their own, painted at once when their picture ends; what was painted is a picture like any other
  let aside = null
  Object.assign(host, {
    board_new(w, h) { const e = new OffscreenCanvas(w, h), c = e.getContext('2d'); c.textRendering = 'geometricPrecision'; return keep({ bitmap: e, ctx: c, width: w, height: h, loaded: true, page: page() }) },
    board_resize(h, w, hh) { const b = things[h]; if (b.width !== w || b.height !== hh) { b.bitmap.width = b.width = w; b.bitmap.height = b.height = hh; b.ctx.textRendering = 'geometricPrecision'; b.renew = true } },
    board_begin(h, ground) { if (aside) throw Error('A sheet is begun inside another one'); const b = things[h]; aside = { b, ground, now, depth, scale, M: M.slice(0, depth * 6 + 6), A: A.slice(0, depth + 1), C: C.slice(0, depth + 1) }; now = b.page; now.n = 0; now.used = 0; depth = 0; scale = 1; M[0] = M[3] = 1; M[1] = M[2] = M[4] = M[5] = 0; A[0] = 1; C[0] = null },
    board_end(h) {
      const q = aside, { b } = q, was = [ctx, now0, now1]; if (b !== things[h]) throw Error('Another sheet was begun'); ctx = b.ctx; now0 = 0; now1 = now.n; repaint(0, 0, b.width, b.height, q.ground); [ctx, now0, now1] = was
      now = q.now; depth = q.depth; scale = q.scale; M.set(q.M); A.set(q.A); q.C.forEach((c, k) => { C[k] = c }); aside = null; b.id = ++serial; upload(b)
    },
  })
  // ---------- painting
  // Two triangles that make one straight piece of a picture are drawn as that piece; anything else goes triangle by triangle
  function plan(q) {
    const c = q.corners, p = q.places, f = q.faces, w = q.image.width, h = q.image.height, parts = []
    for (let k = 0; k + 2 < f.length; k += 3) {
      const [i, j, l] = [f[k], f[k + 1], f[k + 2]], u0 = p[i * 2] * w, v0 = p[i * 2 + 1] * h, u1 = p[j * 2] * w - u0, v1 = p[j * 2 + 1] * h - v0, u2 = p[l * 2] * w - u0, v2 = p[l * 2 + 1] * h - v0, d = u1 * v2 - u2 * v1; if (Math.abs(d) < 1e-9) continue
      const x0 = c[i * 2], y0 = c[i * 2 + 1], x1 = c[j * 2] - x0, y1 = c[j * 2 + 1] - y0, x2 = c[l * 2] - x0, y2 = c[l * 2 + 1] - y0, a = (x1 * v2 - x2 * v1) / d, b = (y1 * v2 - y2 * v1) / d, e = (u1 * x2 - u2 * x1) / d, g = (u1 * y2 - u2 * y1) / d
      parts.push({ m: [a, b, e, g, x0 - a * u0 - e * v0, y0 - b * u0 - g * v0], uv: [u0, v0, u0 + u1, v0 + v1, u0 + u2, v0 + v2], xy: [x0, y0, x0 + x1, y0 + y1, x0 + x2, y0 + y2] })
    }
    // one piece: every triangle has the same matrix and together they fill the box
    const near = (x, y) => Math.abs(x - y) < 1e-3 * (1 + Math.abs(x)); let one = parts.length === 2 && parts[0].m.every((v, k) => near(v, parts[1].m[k]) || Math.abs(v - parts[1].m[k]) < 0.02)
    if (one) { const us = [...parts[0].uv, ...parts[1].uv], u = us.filter((_, k) => k % 2 === 0), v = us.filter((_, k) => k % 2), a = Math.min(...u), b = Math.min(...v), c1 = Math.max(...u), d = Math.max(...v); if (us.every((x, k) => (k % 2 ? near(x, b) || near(x, d) : near(x, a) || near(x, c1)))) return { m: parts[0].m, box: [a, b, c1 - a, d - b] } }
    return { parts }
  }
  function bent(l) {
    const q = l.ref, t = (q.plan ??= plan(q)), src = q.image.bitmap; if (l.blend) ctx.globalCompositeOperation = MIX[l.blend]; ctx.imageSmoothingEnabled = l.sampler < 9
    if (t.box) { ctx.transform(...t.m); let [x, y, w, h] = t.box; ctx.drawImage(src, x, y, w, h, x, y, w, h) }
    else for (const p of t.parts) { ctx.save(); const [x0, y0, x1, y1, x2, y2] = p.xy, mx = (x0 + x1 + x2) / 3, my = (y0 + y1 + y2) / 3, more = 0.6 / Math.max(1e-6, Math.hypot(l.a, l.b)), out = (x, y) => { const dx = x - mx, dy = y - my, n = Math.hypot(dx, dy) || 1; return [x + dx / n * more, y + dy / n * more] }; ctx.beginPath(); ctx.moveTo(...out(x0, y0)); ctx.lineTo(...out(x1, y1)); ctx.lineTo(...out(x2, y2)); ctx.closePath(); ctx.clip(); ctx.transform(...p.m); ctx.drawImage(src, 0, 0); ctx.restore() }
    if (l.blend) ctx.globalCompositeOperation = 'source-over'
  }
  const floats = (o) => (o.floats?.buffer === o.pens.buffer ? o.floats : (o.floats = new Float32Array(o.pens.buffer)))
  function paint(l) {
    if (l.kind === 6) { const g = l.ref, e = smeared(g); ctx.setTransform(1, 0, 0, 1, l.e - offX, l.f - offY); ctx.globalAlpha = l.alpha; ctx.drawImage(e, 0, 0, g.w, g.h, g.x, g.y, g.w, g.h); return }
    ctx.setTransform(l.a, l.b, l.c, l.d, l.e - offX, l.f - offY); ctx.globalAlpha = l.alpha; const pen = l.pen < 0 ? null : readPaint(l.pen, now.pens, floats(now))
    if (l.kind === 5) return l.ref.image.bitmap ? bent(l) : undefined
    if (l.kind === 3) { if (!l.ref.bitmap) return; if (l.blend) ctx.globalCompositeOperation = MIX[l.blend]; ctx.imageSmoothingEnabled = l.sampler < 9; ctx.drawImage(l.ref.bitmap, 0, 0); if (l.blend) ctx.globalCompositeOperation = 'source-over'; return }
    const radius = pen ? pen.feather * Math.hypot(l.a, l.b) : 0, soft = radius >= 1 // less than a dot of blur is none, as in Rive
    const soften = (p) => {
      ctx.save()
      if ('filter' in ctx) ctx.filter = 'blur(' + radius * 0.5 + 'px)'
      else { const offset = element.width * 2 + radius * 4; ctx.shadowBlur = radius; ctx.shadowColor = color((p.color & 0xffffff) | (Math.round((p.color >>> 24) * ctx.globalAlpha) << 24)); ctx.globalAlpha = 1; ctx.shadowOffsetX = offset; if (p.style) ctx.strokeStyle = '#fff'; else ctx.fillStyle = '#fff'; ctx.setTransform(l.a, l.b, l.c, l.d, l.e - offset - offX, l.f - offY) }
    }
    if (l.kind === 2) {
      if (pen?.blend) ctx.globalCompositeOperation = MIX[pen.blend]
      for (const r of l.ref.out) {
        const o = r.run, p = pen ?? o.paint; if (!p) continue; use(p); if (soft) soften(p)
        if (!r.path) { ctx.font = css(o); if (r.path === undefined) r.path = outlines.get(o.font.name)?.(ctx, r.value, { font: o.font, size: o.size }, r.x, r.y) ?? null }
        if (r.path) { if (p.style) ctx.stroke(r.path); else ctx.fill(r.path) } else if (p.style) ctx.strokeText(r.value, r.x, r.y); else ctx.fillText(r.value, r.x, r.y); if (soft) ctx.restore()
      } if (pen?.blend) ctx.globalCompositeOperation = 'source-over'; return
    }
    const p = pen, q = l.ref; use(p); if (p.blend) ctx.globalCompositeOperation = MIX[p.blend]
    if (soft) soften(p)
    if (p.style) ctx.stroke(q.p); else ctx.fill(q.fill); if (soft) ctx.restore(); if (p.blend) ctx.globalCompositeOperation = 'source-over'
  }
  function clipTo(c, end) { if (c.parent && c.parent !== end) clipTo(c.parent, end); ctx.setTransform(c.a, c.b, c.c, c.d, c.e - offX, c.f - offY); ctx.clip(c.ref.fill) }
  function repaint(x0, y0, x1, y1, ground = 0) {
    ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.beginPath(); ctx.rect(x0, y0, x1 - x0, y1 - y0); ctx.clip(); ctx.clearRect(x0, y0, x1 - x0, y1 - y0); if (ground >>> 24) { ctx.fillStyle = color(ground >>> 0); ctx.fillRect(x0, y0, x1 - x0, y1 - y0) } ctx.textBaseline = 'alphabetic'; let inside = null
    for (let k = now0; k < now1; k++) { const l = now.list[k]; if (l.x0 >= x1 || l.x1 <= x0 || l.y0 >= y1 || l.y1 <= y0) continue; if (l.clip !== inside) { if (inside) ctx.restore(); inside = l.clip; if (inside) { ctx.save(); clipTo(inside) } } paint(l); stats.painted++ }
    if (inside) ctx.restore(); ctx.restore()
  }
  // ---------- the card as painter
  const ttfs = new Map(), floatsOf = (o) => (o.pens ? floats(o) : (o.f32 ??= new Float32Array(o.words.buffer, o.words.byteOffset, o.words.length)))
  // The letters of some words as glyphs of our font and their places; null when the font lacks one
  function runOf(o, v) { const font = ttfs.get(o.font.name); if (!font) return null; const l = letters(o.font, v), k = f32(o.size / EM), glyphs = [], xs = []; let x = 0; for (let i = 0; i < l.length; i++) { const c = l.text[i], n = c.codePointAt(0), g = n >= 0xe000 && n < 0xe100 ? known?.[o.font.name]?.glyphs?.[n - 0xe000] ?? 0 : font.idOf(n); if (!g && !/\s/.test(c)) return null; if (g) { glyphs.push(g); xs.push(x) } x = f32(x + f32(l[i] * k)) } return { font, glyphs, xs } }
  // One entry painted by the browser into a picture of its own; its clips are left to the card
  let aside2d = null; function browser(l, x, y, w, h) { const c = (aside2d ??= new OffscreenCanvas(w, h)); if (c.width !== w || c.height !== h) { c.width = w; c.height = h } const was = ctx, { e, f } = l; ctx = c.getContext('2d'); ctx.textRendering = 'geometricPrecision'; ctx.textBaseline = 'alphabetic'; ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.clearRect(0, 0, w, h); l.e -= x; l.f -= y; try { paint(l) } finally { l.e = e; l.f = f; ctx = was } return c }
  const ink = card ? inkPainter({ ...card, readPaint, floatsOf, runOf, browser }) : null
  // Which spots differ from the picture before: entries that went, came or changed. Spots that touch become one
  const spots = []
  function spot(l) {
    let x0 = Math.max(0, l.x0), y0 = Math.max(0, l.y0), x1 = Math.min(element.width, l.x1), y1 = Math.min(element.height, l.y1); if (x0 >= x1 || y0 >= y1) return
    for (let k = 0; k < spots.length; k++) { const s = spots[k]; if (s[0] <= x1 && s[2] >= x0 && s[1] <= y1 && s[3] >= y0) { x0 = Math.min(x0, s[0]); y0 = Math.min(y0, s[1]); x1 = Math.max(x1, s[2]); y1 = Math.max(y1, s[3]); spots.splice(k, 1); k = -1 } } spots.push([x0, y0, x1, y1])
  }
  function compare(sheet) {
    spots.length = 0; let i = now0, j = sheet.from; const p = now.list, q = old.list, n = now1, m = sheet.to, far = 40
    while (i < n && j < m) {
      if (alike(p[i], q[j])) { i++; j++; continue }
      let k = 1; while (k <= far && !((j + k < m && alike(p[i], q[j + k])) || (i + k < n && alike(p[i + k], q[j])))) k++
      if (k > far) { spot(p[i++]); spot(q[j++]) } else if (j + k < m && alike(p[i], q[j + k])) while (k--) spot(q[j++]); else while (k--) spot(p[i++])
    }
    while (i < n) spot(p[i++]); while (j < m) spot(q[j++])
  }
  const forget = () => { top.whole = true; for (const s of under) s.whole = true }; element.addEventListener('contextrestored', forget); document.addEventListener('visibilitychange', forget)
  const sheetOf = (w, h) => { if (ink) return { ink: true, ctx: top.ctx, whole: true, from: 0, to: 0, changed: false }; const e = new OffscreenCanvas(w, h), c = e.getContext('2d'); c.textRendering = 'geometricPrecision'; return { element: e, ctx: c, whole: true, from: 0, to: 0, changed: true } }
  const covers = (l, w, h) => { const cw = l.ref.width, ch = l.ref.height; if (Math.abs(l.b) + Math.abs(l.c) > 1e-6) return false; const x0 = Math.min(l.e, l.e + l.a * cw), x1 = Math.max(l.e, l.e + l.a * cw), y0 = Math.min(l.f, l.f + l.d * ch), y1 = Math.max(l.f, l.f + l.d * ch); return x0 < 1 && y0 < 1 && x1 > w - 1 && y1 > h - 1 }
  // Paints what is new in one sheet. True when anything was
  function draw(sheet, from, to) {
    const w = element.width, h = element.height; ctx = sheet.ctx; now0 = from; now1 = to
    if (sheet.whole) { spots.length = 0; spots.push([0, 0, w, h]); sheet.whole = false } else compare(sheet)
    // A blur comes out a little different when only a piece of it is painted: soft things are painted whole
    if (spots.length) for (let k = from, more = 0; k < to; k++) { const l = now.list[k]; if (!l.soft || l.x0 >= l.x1 || l.y0 >= l.y1) continue; const n = spots.length; let hit = false; for (const s of spots) if (l.x0 < s[2] && l.x1 > s[0] && l.y0 < s[3] && l.y1 > s[1] && !(l.x0 >= s[0] && l.x1 <= s[2] && l.y0 >= s[1] && l.y1 <= s[3])) { hit = true; break } if (hit) { spot(l); if (++more < 40) k = from - 1; else break } }
    sheet.from = from; sheet.to = to; let area = 0; for (const s of spots) area += (s[2] - s[0]) * (s[3] - s[1]); if (area > w * h * 0.7) { spots.length = 0; spots.push([0, 0, w, h]) }
    if (ink) { if (spots.length) { ink.paint(sheet, spots, now, from, to, w, h); if (sheet === top) card.commands().copyTextureToTexture({ texture: top.tex }, { texture: surface.getCurrentTexture() }, [w, h]) } } else for (const s of spots) repaint(s[0], s[1], s[2], s[3]); stats.spots += spots.length; stats.share += Math.min(1, area / (w * h)); ctx = top.ctx; return spots.length > 0
  }
  return {
    host, ink, tex: () => top.tex, font: (name, bytes) => { if (card) { const f = ttf(bytes); if (f) ttfs.set(name, f) } }, contours: (name, bytes) => outlines.set(name, fontContours(bytes)),
    stats, forget,
    uses() { const u = {}; const up = (k) => { u[k] = (u[k] ?? 0) + 1 }; for (let i = 0; i < now.n; i++) { const l = now.list[i]; up('kind' + l.kind); if (l.pen >= 0) { const p = readPaint(l.pen, now.pens, floats(now)); if (p.style) up('stroke ' + p.join + ' ' + p.cap); if (p.feather) up('soft ' + (p.feather * Math.hypot(l.a, l.b)).toFixed(1)); if (p.blend) up('blend' + p.blend); if (p.stops) up((p.y1 === p.y1 ? 'line' : 'round') + ' colours ' + p.stops.length) } if (l.blend) up('blend' + l.blend); let d = 0; for (let q = l.clip; q; q = q.parent) d++; if (d) up('clips' + d); if (l.alpha < 1) up('alpha') } return u },
    // for the check: the top sheet painted anew from what was said last
    again() { const to = top.to, from = top.from; ctx = top.ctx; const a = now0, b = now1; now0 = from; now1 = to; repaint(0, 0, element.width, element.height); now0 = a; now1 = b },
    // the same check for the card as painter: the sheet as it is, then painted whole from what was said last, both read back
    async twice() {
      const w = element.width, h = element.height, row = Math.ceil(w * 4 / 256) * 256, take = () => { const b = card.device.createBuffer({ size: row * h, usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST }); card.commands().copyTextureToBuffer({ texture: top.tex }, { buffer: b, bytesPerRow: row }, [w, h]); return b }
      const a = take(); card.submit(); ink.paint(top, [[0, 0, w, h]], now, top.from, top.to, w, h); const b = take(); card.submit(); await Promise.all([a.mapAsync(1), b.mapAsync(1)]); const x = new Uint8Array(a.getMappedRange()), y = new Uint8Array(b.getMappedRange()); let n = 0, most = 0, box = [w, h, 0, 0]
      for (let i = 0; i < x.length; i++) { const d = Math.abs(x[i] - y[i]); if (d) { n++; if (d > most) most = d; const X = (i % row) >> 2, Y = Math.floor(i / row); box = [Math.min(box[0], X), Math.min(box[1], Y), Math.max(box[2], X), Math.max(box[3], Y)] } } a.destroy(); b.destroy(); return { n, most, box: n ? box : null }
    },
    // for looking into it: the spots painted last, and what is new, moved or went away
    look() { const same = (p, L, n) => { for (let k = 0; k < n; k++) if (alike(p, L[k])) return true; return false }, say = (l) => [l.kind, l.id, [l.x0, l.y0, l.x1 - l.x0, l.y1 - l.y0], l.kind === 2 ? l.ref.out.map((o) => o.value).join('|') : '', l.words], out = { spots: spots.map((s) => [...s]), said: now.n, fresh: [], gone: 0, canvases: now.list.slice(0, now.n).filter((l) => l.kind === 4).map((l) => ({ m: [l.a, l.b, l.c, l.d, l.e, l.f], size: [l.ref.width, l.ref.height], texture: l.ref.texture && [l.ref.texture.width, l.ref.texture.height], where: l.ref.where, alpha: l.alpha, box: [l.x0, l.y0, l.x1, l.y1], mesh: l.mesh && [l.mesh.x0, l.mesh.y0, l.mesh.x1, l.mesh.y1, l.mesh.corners.length, l.mesh.faces.length] })) }; for (let k = 0; k < now.n; k++) if (!same(now.list[k], old.list, old.n)) out.fresh.push(say(now.list[k])); return out },
    resize(w, h, dpr, sharp = 1) { const more = sharp === 2 && dpr === 1 && w * h * 16 <= 16 * 1024 * 1024; scale = more ? 2 : dpr; element.width = Math.round(w * scale); element.height = Math.round(h * scale); under.length = 0; top.whole = true },
    begin() { ctx = top.ctx; ctx.textRendering = 'geometricPrecision'; [now, old] = [old, now]; now.n = 0; now.used = 0; depth = 0; pagesUsed = 0; smears = 0; groups.length = 0; stop = undefined; M[0] = M[3] = scale; M[1] = M[2] = M[4] = M[5] = 0; A[0] = 1; C[0] = null },
    end() {
      const w = element.width, h = element.height, list = now.list, n = now.n; stats.said += n
      // Where canvases lie in the row of things said. One that covers everything hides what came before it
      let u = 0; const rest = () => { for (let k = u; k < under.length; k++) under[k].whole = true }
      let first = 0, count = 0, only = -1; for (let k = 0; k < n; k++) if (list[k].kind === 4) { count++; only = k; if (!list[k].mesh && list[k].alpha > 0.998 && !list[k].clip && covers(list[k], w, h)) { first = k; count = 1 } }
      if (!count) { scene.hidden = true; show([], false, w, h, scale); rest(); draw(top, 0, n); return }
      scene.hidden = false; const l = list[only]; let at = first
      if (count === 1 && !l.mesh && l.alpha > 0.998 && !l.clip && only === first) { show([{ canvas: l.ref, m: [l.a, l.b, l.c, l.d, l.e, l.f], alpha: 1, box: [0, 0, w, h] }], true, w, h, scale); rest(); draw(top, only + 1, n); return }
      const items = []
      for (let k = first; k <= only; k++) if (list[k].kind === 4) {
        if (k > at) { const s = (under[u] ??= sheetOf(w, h)); u++; if (draw(s, at, k)) s.changed = true; items.push({ sheet: s, m: [1, 0, 0, 1, 0, 0], alpha: 1, box: [0, 0, w, h] }) }
        const q = list[k]; items.push({ canvas: q.ref, m: [q.a, q.b, q.c, q.d, q.e, q.f], alpha: q.alpha, box: [q.x0, q.y0, q.x1, q.y1], mesh: q.mesh }); at = k + 1
      }
      rest(); show(items, false, w, h, scale); draw(top, at, n)
    },
  }
}
