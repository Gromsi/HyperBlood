// Ink: paths, text and pictures of the sheet painted by the graphics card itself, in the same row of commands as the scene.
// The browser's own 2D canvas has a painter of its own: its work is recorded, sent, painted and handed in apart from the game, for each picture in which anything on the sheet moves.
// Here a shape becomes triangles once and stays on the card. Filling counts how often the outline runs round a dot (stencil), four samples for each dot, as Rive's web player does it.
// Only the spots that changed are painted, into a small working tile, and copied into the sheet. What this painter does not know (blur, letters that the fonts lack) is painted once by the
// browser into a small picture and laid down like any other picture.
const OPEN = 160, WIND = 0x3f // stencil: bit 7 says "inside the clips", the low six bits count windings from 32
const TILE = 384, ITEM = 24, ROOM = 1 << 19 // height of the working tile, numbers of one entry, corners in the store

// ---------- letters: outlines out of a TrueType file
export function ttf(bytes) {
  const d = new DataView(bytes), T = {}; for (let i = 0; i < d.getUint16(4); i++) { const k = 12 + i * 16; T[String.fromCharCode(d.getUint8(k), d.getUint8(k + 1), d.getUint8(k + 2), d.getUint8(k + 3))] = d.getUint32(k + 8) }
  if (!T.glyf || !T.loca || !T.cmap || T.fvar) return null; const upem = d.getUint16(T.head + 18), long = d.getInt16(T.head + 50), count = d.getUint16(T.maxp + 4)
  let best = 0, kind = 0; for (let i = 0; i < d.getUint16(T.cmap + 2); i++) { const o = T.cmap + d.getUint32(T.cmap + 8 + 8 * i), f = d.getUint16(o); if (f === 12 || (f === 4 && kind !== 12)) { best = o; kind = f } } if (!best) return null
  const ids = new Map(), glyphs = new Map(), at = (g) => T.glyf + (long ? d.getUint32(T.loca + 4 * g) : 2 * d.getUint16(T.loca + 2 * g))
  function find(c) {
    if (kind === 12) { for (let i = 0, n = d.getUint32(best + 12); i < n; i++) { const o = best + 16 + 12 * i, a = d.getUint32(o); if (c >= a && c <= d.getUint32(o + 4)) return d.getUint32(o + 8) + c - a } return 0 }
    const n = d.getUint16(best + 6) >> 1; for (let i = 0; i < n; i++) { if (c > d.getUint16(best + 14 + 2 * i)) continue; const s = d.getUint16(best + 16 + 2 * n + 2 * i); if (c < s) return 0; const ro = best + 16 + 6 * n + 2 * i, r = d.getUint16(ro), dl = d.getUint16(best + 16 + 4 * n + 2 * i); if (!r) return (c + dl) & 65535; const g = d.getUint16(ro + r + 2 * (c - s)); return g ? (g + dl) & 65535 : 0 } return 0
  }
  // rings of [x, y, on the outline?], y upwards
  function rings(g, deep = 0) {
    if (g >= count || deep > 5) return []; let p = at(g); if (p === at(g + 1)) return []; const n = d.getInt16(p); p += 10
    if (n < 0) { const out = []; let more = 1; while (more) { const f = d.getUint16(p), q = d.getUint16(p + 2); p += 4; let x, y; if (f & 1) { x = d.getInt16(p); y = d.getInt16(p + 2); p += 4 } else { x = d.getInt8(p); y = d.getInt8(p + 1); p += 2 } if (!(f & 2)) x = y = 0; let a = 1, b = 0, c = 0, e = 1; const F = () => { p += 2; return d.getInt16(p - 2) / 16384 }; if (f & 8) a = e = F(); else if (f & 64) { a = F(); e = F() } else if (f & 128) { a = F(); b = F(); c = F(); e = F() } for (const r of rings(q, deep + 1)) out.push(r.map(([u, v, on]) => [a * u + c * v + x, b * u + e * v + y, on])); more = f & 32 } return out }
    const ends = []; for (let i = 0; i < n; i++, p += 2) ends.push(d.getUint16(p)); p += 2 + d.getUint16(p); const len = ends[n - 1] + 1, fl = []; while (fl.length < len) { const f = d.getUint8(p++); let r = f & 8 ? d.getUint8(p++) : 0; do fl.push(f); while (r-- > 0) }
    const read = (short, same) => { let v = 0; return fl.map((f) => { if (f & short) { const q = d.getUint8(p++); v += f & same ? q : -q } else if (!(f & same)) { v += d.getInt16(p); p += 2 } return v }) }, xs = read(2, 16), ys = read(4, 32), out = []; let s = 0; for (const e of ends) { const r = []; for (let i = s; i <= e; i++) r.push([xs[i], ys[i], fl[i] & 1]); s = e + 1; if (r.length > 1) out.push(r) } return out
  }
  return { upem, idOf(c) { let g = ids.get(c); if (g === undefined) ids.set(c, g = find(c)); return g }, rings(g) { let r = glyphs.get(g); if (!r) glyphs.set(g, r = rings(g)); return r } }
}

// ---------- lines out of curves. s: dots of the screen for one unit; a curve is never farther than a tenth of a dot from its lines
// All of this works in fixed rooms of numbers: P holds the points of the rings (x, y one after the other), Q says which points are corners of the outline, T takes the triangles
const steps = (bend, s) => Math.max(1, Math.min(64, Math.ceil(Math.sqrt(bend * s * 2.5)))), len = (x, y) => Math.sqrt(x * x + y * y)
let P = new Float64Array(1 << 14), Q = new Uint8Array(1 << 13), pn = 0, OX = 0, OY = 0, T = new Float32Array(1 << 16), tn = 0; const R = [] // rings: { a: first point, n, closed }
const moreP = () => { const p = new Float64Array(P.length * 2); p.set(P); P = p; const q = new Uint8Array(Q.length * 2); q.set(Q); Q = q }, moreT = (n) => { const t = new Float32Array(Math.max(T.length * 2, tn + n)); t.set(T); T = t }
function ringsBegin() { R.length = 0; pn = 0 }
function point(r, x, y, corner) { x -= OX; y -= OY; if (r.n) { const k = 2 * pn; if (Math.abs(P[k - 2] - x) < 1e-5 && Math.abs(P[k - 1] - y) < 1e-5) { if (corner) Q[pn - 1] = 1; return } } if (pn + 1 >= Q.length) moreP(); P[2 * pn] = x; P[2 * pn + 1] = y; Q[pn++] = corner; r.n++ }
function linesOf(words, F, s) {
  ringsBegin(); let r = null, x = 0, y = 0, sx = 0, sy = 0; const start = () => { r = { a: pn, n: 0, closed: false }; R.push(r); point(r, x, y, 1) }
  for (let k = 0; k < words.length;) {
    switch (words[k]) {
      case 1: r = null; x = sx = F[k + 1]; y = sy = F[k + 2]; k += 3; break
      case 2: if (!r) start(); x = F[k + 1]; y = F[k + 2]; point(r, x, y, 1); k += 3; break
      case 3: { if (!r) start(); const cx = F[k + 1], cy = F[k + 2], ex = F[k + 3], ey = F[k + 4], n = steps(len(x - 2 * cx + ex, y - 2 * cy + ey), s); for (let i = 1; i <= n; i++) { const t = i / n, u = 1 - t; point(r, u * u * x + 2 * u * t * cx + t * t * ex, u * u * y + 2 * u * t * cy + t * t * ey, i === n ? 1 : 0) } x = ex; y = ey; k += 5; break }
      case 4: { if (!r) start(); const ax = F[k + 1], ay = F[k + 2], bx = F[k + 3], by = F[k + 4], ex = F[k + 5], ey = F[k + 6], n = steps(3 * Math.max(len(x - 2 * ax + bx, y - 2 * ay + by), len(ax - 2 * bx + ex, ay - 2 * by + ey)), s); for (let i = 1; i <= n; i++) { const t = i / n, u = 1 - t, a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, e = t * t * t; point(r, a * x + b * ax + c * bx + e * ex, a * y + b * ay + c * by + e * ey, i === n ? 1 : 0) } x = ex; y = ey; k += 7; break }
      case 5: if (r) { r.closed = true; const a = 2 * r.a, b = 2 * (r.a + r.n - 1); if (r.n > 1 && r.a + r.n === pn && Math.abs(P[a] - P[b]) < 1e-5 && Math.abs(P[a + 1] - P[b + 1]) < 1e-5) { r.n--; pn-- } r = null } x = sx; y = sy; k++; break
      default: throw Error('Unknown word in a path')
    }
  }
}
// Fans of triangles out of the rings, into T. Gives back whether one simple bulge clockwise is all of it: then no counting is needed
function fan() {
  tn = 0; for (const { a, n } of R) { if (n < 3) continue; if (tn + 6 * n > T.length) moreT(6 * n); const x0 = P[2 * a], y0 = P[2 * a + 1]; for (let i = a + 1, e = a + n - 1; i < e; i++) { T[tn++] = x0; T[tn++] = y0; T[tn++] = P[2 * i]; T[tn++] = P[2 * i + 1]; T[tn++] = P[2 * i + 2]; T[tn++] = P[2 * i + 3] } }
  if (R.length !== 1 || R[0].n < 3) return false; const { a, n } = R[0]; let x = P[2 * (a + n) - 2], y = P[2 * (a + n) - 1], lx = x - P[2 * (a + n) - 4], ly = y - P[2 * (a + n) - 3], big = 0, sides = 0, sx = 0
  for (let i = a; i < a + n; i++) { const dx = P[2 * i] - x, dy = P[2 * i + 1] - y, c = lx * dy - ly * dx, m = 1e-4 * len(lx, ly) * len(dx, dy); if (c < -m || (lx * dx + ly * dy < 0 && c <= m)) return false; big += c; const q = dx > 1e-9 ? 1 : dx < -1e-9 ? -1 : 0; if (q && q !== sx) { sides++; sx = q } lx = dx; ly = dy; x = P[2 * i]; y = P[2 * i + 1] }
  return big > 0 && sides <= 3 // a bulge turns round once: its way goes to the right once and to the left once
}
// The surface of a line, for any width: each corner is a point of the line and how far from it, in halves of the width. The card puts the two together, so a line that gets wider with
// the zoom of a map stays the same triangles. Triangles may lie over one another, each dot counts once. hs: half the width in dots of the screen, for the roundness of round corners
function tri(x, y, a, b, u, v, c, d, w, q, e, f) { if (tn + 12 > T.length) moreT(12); T[tn] = x; T[tn + 1] = y; T[tn + 2] = a; T[tn + 3] = b; T[tn + 4] = u; T[tn + 5] = v; T[tn + 6] = c; T[tn + 7] = d; T[tn + 8] = w; T[tn + 9] = q; T[tn + 10] = e; T[tn + 11] = f; tn += 12 }
function stroke(join, cap, hs) {
  tn = 0; const turn = 2 * Math.acos(Math.max(0, 1 - 0.1 / Math.max(0.2, hs))), round = join === 'round', miter = join === 'miter'
  const arc = (x, y, u, v, by) => { const n = Math.max(1, Math.ceil(Math.abs(by) / turn)), c = Math.cos(by / n), q = Math.sin(by / n); for (let i = 0; i < n; i++) { const u2 = u * c - v * q, v2 = u * q + v * c; tri(x, y, 0, 0, x, y, u, v, x, y, u2, v2); u = u2; v = v2 } }
  for (const { a, n, closed } of R) {
    if (n === 1) { const x = P[2 * a], y = P[2 * a + 1]; if (cap === 'round') arc(x, y, 1, 0, 2 * Math.PI); else if (cap === 'square') { tri(x, y, -1, -1, x, y, 1, -1, x, y, 1, 1); tri(x, y, -1, -1, x, y, 1, 1, x, y, -1, 1) } continue }
    const ring = closed && n > 2, m = ring ? n : n - 1; let px = 0, py = 0, fx = 0, fy = 0
    // the corner at a point between the way before and the way after
    const corner = (k, ax, ay, bx, by) => { const cr = ax * by - ay * bx, dt = ax * bx + ay * by; if (cr < 1e-6 && cr > -1e-6 && dt > 0) return; const x = P[2 * k], y = P[2 * k + 1], o = cr > 0 ? -1 : 1, qx = -ay * o, qy = ax * o, rx = -by * o, ry = bx * o
      if (round && Q[k] && !(dt > 0 && hs * (1 - Math.sqrt((1 + dt) / 2)) < 0.1)) { arc(x, y, qx, qy, Math.atan2(cr, dt)); return }
      tri(x, y, 0, 0, x, y, qx, qy, x, y, rx, ry); if (miter && Q[k]) { const half = Math.sqrt((1 + dt) / 2); if (half > 0.25) { const mx = qx + rx, my = qy + ry, w = 1 / half / (len(mx, my) || 1); tri(x, y, qx, qy, x, y, mx * w, my * w, x, y, rx, ry) } } }
    for (let i = 0; i < m; i++) {
      const k = a + i, j = a + (i + 1 === n ? 0 : i + 1), x0 = P[2 * k], y0 = P[2 * k + 1], x1 = P[2 * j], y1 = P[2 * j + 1]; let dx = x1 - x0, dy = y1 - y0, s0 = 0, s1 = 0; const l = len(dx, dy) || 1; dx /= l; dy /= l
      if (i) corner(k, px, py, dx, dy); else { fx = dx; fy = dy; if (!ring) { if (cap === 'round') arc(x0, y0, -dy, dx, Math.PI); else if (cap === 'square') s0 = -1 } }
      if (i === m - 1 && !ring) { if (cap === 'round') arc(x1, y1, dy, -dx, Math.PI); else if (cap === 'square') s1 = 1 }
      const ax = dx * s0, ay = dy * s0, bx = dx * s1, by = dy * s1; tri(x0, y0, ax - dy, ay + dx, x0, y0, ax + dy, ay - dx, x1, y1, bx + dy, by - dx); tri(x0, y0, ax - dy, ay + dx, x1, y1, bx + dy, by - dx, x1, y1, bx - dy, by + dx); px = dx; py = dy
    } if (ring) corner(a, px, py, fx, fy)
  }
}

const CODE = `struct Item { m: vec4f, t: vec4f, color: vec4f, line: vec4f, box: vec4f, stops: vec4u }
struct Stop { color: vec4f, at: vec4f }
@group(0) @binding(0) var<uniform> spot: vec4f; @group(0) @binding(1) var<storage, read> items: array<Item>; @group(0) @binding(2) var<storage, read> stops: array<Stop>;
struct V { @builtin(position) at: vec4f, @location(0) p: vec2f, @location(1) @interpolate(flat) k: u32 }
fn place(p: vec2f, k: u32) -> V { let i = items[k]; let q = i.m.xy * p.x + i.m.zw * p.y + i.t.xy; return V(vec4f((q - spot.xy) * spot.zw * vec2f(2, -2) + vec2f(-1, 1), 0, 1), p, k); }
@vertex fn shape(@location(0) p: vec2f, @builtin(instance_index) k: u32) -> V { return place(p, k); }
@vertex fn wide(@location(0) p: vec2f, @location(1) n: vec2f, @builtin(instance_index) k: u32) -> V { return place(p + n * items[k].t.w, k); }
@vertex fn quad(@builtin(vertex_index) n: u32, @builtin(instance_index) k: u32) -> V { var c = array(vec2f(0, 0), vec2f(1, 0), vec2f(0, 1), vec2f(0, 1), vec2f(1, 0), vec2f(1, 1)); let b = items[k].box; return place(mix(b.xy, b.zw, c[n]), k); }
@fragment fn paint(v: V) -> @location(0) vec4f {
  let i = items[v.k]; var c = i.color;
  if (i.stops.y > 0u) {
    var t: f32; if (i.stops.z == 1u) { t = length(v.p - i.line.xy) / max(i.line.z, 1e-6); } else { let d = i.line.zw - i.line.xy; t = dot(v.p - i.line.xy, d) / max(dot(d, d), 1e-12); }
    let a = i.stops.x; let n = i.stops.y; c = stops[a].color; for (var q = 1u; q < n; q++) { let l = stops[a + q - 1u]; let r = stops[a + q]; if (t > l.at.x) { c = mix(l.color, r.color, clamp((t - l.at.x) / max(r.at.x - l.at.x, 1e-6), 0, 1)); } }
  }
  let a = c.a * i.t.z; return vec4f(c.rgb * a, a);
}
@group(1) @binding(0) var pic: texture_2d<f32>; @group(1) @binding(1) var sam: sampler;
struct W { @builtin(position) at: vec4f, @location(0) uv: vec2f, @location(1) @interpolate(flat) a: f32 }
@vertex fn bent(@location(0) p: vec2f, @location(1) uv: vec2f, @builtin(instance_index) k: u32) -> W { return W(place(p, k).at, uv, items[k].t.z); }
@vertex fn flat_(@builtin(vertex_index) n: u32, @builtin(instance_index) k: u32) -> W { var c = array(vec2f(0, 0), vec2f(1, 0), vec2f(0, 1), vec2f(0, 1), vec2f(1, 0), vec2f(1, 1)); let b = items[k].box; return W(place(mix(b.xy, b.zw, c[n]), k).at, c[n], items[k].t.z); }
@fragment fn look(w: W) -> @location(0) vec4f { return textureSample(pic, sam, w.uv) * w.a; }`
const HALF = `@group(0) @binding(0) var pic: texture_2d<f32>; @group(0) @binding(1) var sam: sampler; struct V { @builtin(position) at: vec4f, @location(0) uv: vec2f }
@vertex fn up(@builtin(vertex_index) n: u32) -> V { let p = vec2f(f32(n & 1u) * 2, f32(n >> 1u) * 2); return V(vec4f(p * 2 - 1, 0, 1), vec2f(p.x, 1 - p.y)); } @fragment fn half_(v: V) -> @location(0) vec4f { return textureSample(pic, sam, v.uv); }`

// gpu: device, queue, format, commands() (the row of commands of this picture), put(buffer, at, numbers), stats. browser(entry, x, y, w, h): lets the browser's own painter make a small picture of an entry
export function inkPainter({ device, queue, format, commands, put, submit, stats, readPaint, floatsOf, runOf, browser, fail }) {
  const module = device.createShaderModule({ label: 'ink', code: CODE }), B = GPUShaderStage, one = { format, blend: { color: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' }, alpha: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' } } }, none = { format, writeMask: 0 }
  const L0 = device.createBindGroupLayout({ label: 'ink', entries: [{ binding: 0, visibility: B.VERTEX, buffer: { type: 'uniform', hasDynamicOffset: true, minBindingSize: 16 } }, { binding: 1, visibility: B.VERTEX | B.FRAGMENT, buffer: { type: 'read-only-storage' } }, { binding: 2, visibility: B.FRAGMENT, buffer: { type: 'read-only-storage' } }] }), L1 = device.createBindGroupLayout({ label: 'ink picture', entries: [{ binding: 0, visibility: B.FRAGMENT, texture: {} }, { binding: 1, visibility: B.FRAGMENT, sampler: {} }] })
  const plain = device.createPipelineLayout({ bindGroupLayouts: [L0] }), withPic = device.createPipelineLayout({ bindGroupLayouts: [L0, L1] }), xy = [{ arrayStride: 8, attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x2' }] }], xyuv = [{ arrayStride: 16, attributes: [{ shaderLocation: 0, offset: 0, format: 'float32x2' }, { shaderLocation: 1, offset: 8, format: 'float32x2' }] }]
  const same = (o) => ({ stencilFront: o, stencilBack: o }), keep = { compare: 'always', failOp: 'keep', depthFailOp: 'keep' }, make = (label, vs, buffers, fs, target, stencil, layout = plain) => device.createRenderPipeline({ label: 'ink ' + label, layout, vertex: { module, entryPoint: vs, buffers }, fragment: { module, entryPoint: fs, targets: [target] }, primitive: { topology: 'triangle-list', cullMode: 'none', frontFace: 'cw' }, depthStencil: { format: 'stencil8', stencilReadMask: 0xff, stencilWriteMask: 0xff, ...stencil }, multisample: { count: 4 } })
  const inside = { ...same({ compare: 'less-equal', failOp: 'keep', depthFailOp: 'keep', passOp: 'keep' }), stencilWriteMask: 0 }, up = { ...keep, passOp: 'increment-wrap' }, down = { ...keep, passOp: 'decrement-wrap' }
  const PIPE = {
    wind: make('wind', 'shape', xy, 'paint', none, { stencilFront: up, stencilBack: down, stencilWriteMask: WIND }), back: make('wind back', 'shape', xy, 'paint', none, { stencilFront: down, stencilBack: up, stencilWriteMask: WIND }), mark: make('mark', 'wide', xyuv, 'paint', none, { ...same({ ...keep, passOp: 'replace' }), stencilWriteMask: WIND }),
    cover: make('cover', 'quad', [], 'paint', one, { ...same({ compare: 'less', failOp: 'replace', depthFailOp: 'keep', passOp: 'replace' }), stencilWriteMask: WIND }), direct: make('direct', 'shape', xy, 'paint', one, inside),
    open: make('open', 'quad', [], 'paint', none, same({ ...keep, passOp: 'replace' })), shut: make('shut', 'quad', [], 'paint', none, same({ compare: 'less', failOp: 'zero', depthFailOp: 'keep', passOp: 'replace' })),
    pic: make('picture', 'flat_', [], 'look', one, inside, withPic), mesh: make('bent picture', 'bent', xyuv, 'look', one, inside, withPic),
  }
  const samplers = ['linear', 'nearest'].map((f) => device.createSampler({ magFilter: f, minFilter: f, mipmapFilter: 'nearest' })), U = GPUBufferUsage, X = GPUTextureUsage
  // ---------- the store of corners. Each shape has its place there until the store is full; then all begin anew
  let store = null, room = ROOM, top = 0, from = 0, fresh = new Float32Array(1 << 15), used = 0, born = new Map(), bend = new Map(), again = false
  const spare = []; let seen = null // for looking into it: which shapes are new
  function lay(m) { const n = m / 2, at = top; if (top + n > room) { again = true; return 0 } if (used + m > fresh.length) { const more = new Float32Array(Math.max(fresh.length * 2, used + m)); more.set(fresh); fresh = more } fresh.set(m === T.length ? T : T.subarray(0, m), used); used += m; top += n; return at } // the first m numbers of T
  // the same for corners of four numbers; a line and a bent picture count in those
  function lay4() { if (top & 1) { top++; used += 2; if (used > fresh.length) { const more = new Float32Array(fresh.length * 2); more.set(fresh); fresh = more } } const n = tn / 4; return { at: lay(tn) >> 1, n } }
  // ---------- entries of this picture
  let items = new Float32Array(ITEM * 256), words = new Uint32Array(items.buffer), count = 0, stops = new Float32Array(8 * 64), stopped = 0, itemBuf = null, stopBuf = null, spotBuf = device.createBuffer({ label: 'ink spots', size: 256 * 64, usage: U.UNIFORM | U.COPY_DST }), spots = new Float32Array(64 * 64), group = null
  function item(a, b, c, d, e, f, alpha, x0, y0, x1, y1) { if ((count + 1) * ITEM > items.length) { const more = new Float32Array(items.length * 2); more.set(items); items = more; words = new Uint32Array(items.buffer) } const p = count * ITEM, I = items; I[p] = a; I[p + 1] = b; I[p + 2] = c; I[p + 3] = d; I[p + 4] = e; I[p + 5] = f; I[p + 6] = alpha; I[p + 16] = x0; I[p + 17] = y0; I[p + 18] = x1; I[p + 19] = y1; words[p + 20] = 0; words[p + 21] = 0; words[p + 22] = 0; return count++ }
  function pen(k, o, strength = 1, r = null) {
    const p = k * ITEM, c = o.color; items[p + 6] *= strength; items[p + 8] = (c >>> 16 & 255) / 255; items[p + 9] = (c >>> 8 & 255) / 255; items[p + 10] = (c & 255) / 255; items[p + 11] = (c >>> 24) / 255
    if (o.stops) { const n = o.stops.length; while ((stopped + n) * 8 > stops.length) { const more = new Float32Array(stops.length * 2); more.set(stops); stops = more } words[p + 20] = stopped; words[p + 21] = n; words[p + 22] = o.y1 === o.y1 ? 0 : 1; const ox = r?.ox ?? 0, oy = r?.oy ?? 0, line = o.y1 === o.y1; items[p + 12] = o.x0 - ox; items[p + 13] = o.y0 - oy; items[p + 14] = line ? o.x1 - ox : o.x1; items[p + 15] = line ? o.y1 - oy : 0; for (const [at, col] of o.stops) { const q = stopped++ * 8; stops[q] = (col >>> 16 & 255) / 255; stops[q + 1] = (col >>> 8 & 255) / 255; stops[q + 2] = (col & 255) / 255; stops[q + 3] = (col >>> 24) / 255; stops[q + 4] = at } }
  }
  const scaleOf = (l) => Math.max(Math.hypot(l.a, l.b), Math.hypot(l.c, l.d)), step = (s) => Math.ceil(Math.log2(Math.max(1e-4, s)) * 2 - 0.01), scaleAt = (k) => 2 ** (k / 2)
  // ---------- shapes
  // The same shape at another place is the same triangles: its corners count from its first point. Equal means equal to a 256th of a dot
  function rel(ref, k) {
    const had = ref.rel; if (had && had.k === k) return had; const W = ref.words, F = floatsOf(ref), n = W.length, q = 256 * Math.max(1, scaleAt(k)), ox = W[0] === 1 ? F[1] : 0, oy = W[0] === 1 ? F[2] : 0; let a = 0x811c9dc5 ^ n, b = 0x1000193
    for (let i = 0; i < n;) { const op = W[i++]; a = Math.imul(a ^ op, 0x01000193); for (let m = op === 3 ? 2 : op === 4 ? 3 : op === 5 ? 0 : 1; m > 0; m--) { const x = Math.round((F[i] - ox) * q) | 0, y = Math.round((F[i + 1] - oy) * q) | 0; i += 2; a = Math.imul(a ^ x, 0x01000193); b = Math.imul(b + x ^ b >>> 13, 0x5bd1e995); a = Math.imul(a ^ y, 0x01000193); b = Math.imul(b + y ^ b >>> 13, 0x5bd1e995) } }
    return (ref.rel = { k, ox, oy, key: ((a >>> 0) * 0x100000 + (b >>> 12)) + ':' + k })
  }
  const outline = (ref, r, k) => { OX = r.ox; OY = r.oy; linesOf(ref.words, floatsOf(ref), scaleAt(k)); OX = OY = 0 }
  // an entry for a shape: moved to where its first point lies
  const itemAt = (l, r, alpha, x0, y0, x1, y1) => item(l.a, l.b, l.c, l.d, l.e + l.a * r.ox + l.c * r.oy, l.f + l.b * r.ox + l.d * r.oy, alpha, x0 - r.ox, y0 - r.oy, x1 - r.ox, y1 - r.oy)
  function fillOf(ref, s) { const k = step(s), r = rel(ref, k); let g = born.get(r.key); if (g) return g; outline(ref, r, k); const direct = fan(), n = tn / 2; if (seen) seen.push(['fill', stats.pictures, tn / 6, R.length, pn, 0, '', '', k, r.key]); g = { at: lay(tn), n, direct }; if (!again) born.set(r.key, g); return g }
  function lineOf(ref, s, o, h) { const k = step(s), r = rel(ref, k), w = o.join === 'round' || o.cap === 'round' ? Math.max(-1, Math.ceil(Math.log2(Math.max(1e-3, h * s)))) : 0, key = r.key + ':' + w + o.join + o.cap; let g = born.get(key); if (g) return g; outline(ref, r, k); stroke(o.join, o.cap, 2 ** w); if (seen) seen.push(['line', stats.pictures, tn / 12, R.length, pn, h, o.join, o.cap, k, r.key]); g = lay4(); if (!again) born.set(key, g); return g }
  function textOf(q, i, s) {
    const k = step(s), e = q.out[i], key = 't' + e.run.font.h + ':' + e.run.size + ':' + k + ':' + e.x + ',' + e.y + ':' + e.value; let g = born.get(key); if (g !== undefined) return g; const run = runOf(e.run, e.value); if (!run) { born.set(key, null); return null }
    const { font, glyphs, xs } = run, u = e.run.size / font.upem, S = scaleAt(k); ringsBegin(); let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
    for (let j = 0; j < glyphs.length; j++) { const X = e.x + xs[j], Y = e.y; for (const r of font.rings(glyphs[j])) { // from quadratics with left-out points to lines
      const q = { a: pn, n: 0, closed: true }, n = r.length, on = r.findIndex((v) => v[2]); let sx, sy, first; if (on >= 0) { [sx, sy] = r[on]; first = on + 1 } else { sx = (r[0][0] + r[n - 1][0]) / 2; sy = (r[0][1] + r[n - 1][1]) / 2; first = 0 } let x = X + sx * u, y = Y - sy * u; const bx = x, by = y; R.push(q); point(q, x, y, 1); let cx = 0, cy = 0, open = false; const curve = (ex, ey) => { const m = steps(len(x - 2 * cx + ex, y - 2 * cy + ey), S); for (let i = 1; i <= m; i++) { const t = i / m, w = 1 - t; point(q, w * w * x + 2 * w * t * cx + t * t * ex, w * w * y + 2 * w * t * cy + t * t * ey, 0) } x = ex; y = ey }
      for (let i = 0; i < (on >= 0 ? n - 1 : n); i++) { const v = r[(first + i) % n], px = X + v[0] * u, py = Y - v[1] * u; if (v[2]) { if (open) { curve(px, py); open = false } else { point(q, px, py, 1); x = px; y = py } } else { if (open) curve((cx + px) / 2, (cy + py) / 2); cx = px; cy = py; open = true } } if (open) curve(bx, by) } } for (let i = 0; i < 2 * pn; i += 2) { if (P[i] < x0) x0 = P[i]; if (P[i] > x1) x1 = P[i]; if (P[i + 1] < y0) y0 = P[i + 1]; if (P[i + 1] > y1) y1 = P[i + 1] } fan()
    g = { at: lay(tn), n: tn / 2, x0, y0, x1, y1 }; if (!again) born.set(key, g); return g
  }
  // ---------- pictures: with smaller copies, so that a small one is calm
  let half = null; const HALF_FORMAT = 'rgba8unorm'
  function pictureOf(image) {
    if (image.ink && image.ink.of === image.bitmap && image.ink.id === (image.page ? image.id : 0)) return image.ink; if (!image.bitmap) return image.ink ?? null
    const w = image.bitmap.width, h = image.bitmap.height, mips = image.page ? 1 : 1 + Math.floor(Math.log2(Math.max(w, h))); let t = image.ink?.t; if (!t || t.width !== w || t.height !== h) { if (t) spare.push([t, stats.pictures]); t = device.createTexture({ label: 'ink picture', size: [w, h], format: HALF_FORMAT, mipLevelCount: mips, usage: X.TEXTURE_BINDING | X.COPY_DST | X.RENDER_ATTACHMENT }) } else if (image.ink.last === stats.pictures) submit()
    queue.copyExternalImageToTexture({ source: image.bitmap }, { texture: t, premultipliedAlpha: true }, [w, h])
    if (mips > 1) { half ??= device.createRenderPipeline({ label: 'ink half', layout: 'auto', vertex: { module: device.createShaderModule({ code: HALF }), entryPoint: 'up' }, fragment: { module: device.createShaderModule({ code: HALF }), entryPoint: 'half_', targets: [{ format: HALF_FORMAT }] } }); const e = commands(); for (let k = 1; k < mips; k++) { const pass = e.beginRenderPass({ colorAttachments: [{ view: t.createView({ baseMipLevel: k, mipLevelCount: 1 }), loadOp: 'clear', storeOp: 'store' }] }); pass.setPipeline(half); pass.setBindGroup(0, device.createBindGroup({ layout: half.getBindGroupLayout(0), entries: [{ binding: 0, resource: t.createView({ baseMipLevel: k - 1, mipLevelCount: 1 }) }, { binding: 1, resource: samplers[0] }] })); pass.draw(3); pass.end() } }
    const old = image.ink; image.ink = { t, of: image.bitmap, id: image.page ? image.id : 0, groups: old?.t === t ? old.groups : [null, null], last: stats.pictures }
    // it lies on the card now, the unpacked form can go
    if (image.again && !image.page) { const b = image.bitmap; image.ink.of = null; image.bitmap = null; b.close?.() } return image.ink
  }
  const groupOf = (p, near) => (p.groups[near] ??= device.createBindGroup({ layout: L1, entries: [{ binding: 0, resource: p.t.createView() }, { binding: 1, resource: samplers[near] }] }))
  // ---------- what the browser paints: blur, letters that no font of ours has. Kept as small pictures
  const stamps = new Map(); let stampBytes = 0
  function stampOf(l, key) {
    const x = l.x0, y = l.y0, w = Math.min(4096, l.x1 - x), h = Math.min(4096, l.y1 - y); key += '|' + [l.kind, l.id, l.a, l.b, l.c, l.d, l.e - x, l.f - y, l.alpha, w, h].join(); let s = stamps.get(key); if (s) { s.used = stats.pictures; return s }
    s = stampIn(key, w, h, browser(l, x, y, w, h)); return s
  }
  function stampIn(key, w, h, c) {
    const t = device.createTexture({ label: 'ink stamp', size: [w, h], format: HALF_FORMAT, usage: X.TEXTURE_BINDING | X.COPY_DST | X.RENDER_ATTACHMENT }); queue.copyExternalImageToTexture({ source: c }, { texture: t, premultipliedAlpha: true }, [w, h]); const s = { t, groups: [null, null], used: stats.pictures, bytes: w * h * 4 }; stamps.set(key, s); stampBytes += s.bytes; stats.stamps = (stats.stamps ?? 0) + 1
    if (stampBytes > 32e6 || stamps.size > 120) for (const [k, o] of [...stamps].sort((a, b) => a[1].used - b[1].used)) { if (o.used >= stats.pictures - 1 || (stampBytes < 16e6 && stamps.size < 60)) break; stamps.delete(k); stampBytes -= o.bytes; spare.push([o.t, stats.pictures]) } return s
  }
  // A blurred shape: painted once in its own measure, then moved, turned, faded and made a little larger or smaller like any picture. The softer it is, the fewer dots it needs
  function softOf(l, o, page) {
    const s = scaleOf(l), k = Math.ceil(Math.log2(s) * 8) / 8, S = 2 ** k * Math.min(1, 8 / Math.max(1, o.feather * s)), ref = l.ref, r = rel(ref, step(s)), g = o.feather * 1.8 + (o.style ? (o.thickness || 1) * (o.join === 'miter' ? 2 : 0.8) : 0) + 2 / S
    const x0 = ref.x0 - g, y0 = ref.y0 - g, w = Math.max(1, Math.min(2048, Math.ceil((ref.x1 + g - x0) * S))), h = Math.max(1, Math.min(2048, Math.ceil((ref.y1 + g - y0) * S))), key = 's' + r.key + '|' + penKey(l, page) + '|' + S + (o.stops ? '|' + r.ox + ',' + r.oy : '')
    let q = stamps.get(key); if (!q) q = stampIn(key, w, h, browser({ kind: 1, ref, pen: l.pen, words: l.words, a: S, b: 0, c: 0, d: S, e: -x0 * S, f: -y0 * S, alpha: 1, clip: null }, 0, 0, w, h)); q.used = stats.pictures
    return { p: 'pic', k: item(l.a, l.b, l.c, l.d, l.e, l.f, l.alpha, x0, y0, x0 + w / S, y0 + h / S), g: groupOf(q, 0), n: 6 }
  }
  // ---------- one entry: what has to be drawn for it. Made once for a picture, used in every spot it lies in
  const stamp_ = (l, key, out) => { const s = stampOf(l, key); out.push({ p: 'pic', k: item(1, 0, 0, 1, 0, 0, 1, l.x0, l.y0, l.x0 + Math.min(4096, l.x1 - l.x0), l.y0 + Math.min(4096, l.y1 - l.y0)), g: groupOf(s, 1), n: 6 }) }
  const penKey = (l, page) => (l.pen < 0 ? '' : page.pens.slice(l.pen, l.pen + l.words).join())
  function orders(l, page) {
    const out = [], turned = l.a * l.d - l.b * l.c < 0
    if (l.kind === 1) {
      const o = readPaint(l.pen, page.pens, floatsOf(page)), ref = l.ref, s = scaleOf(l); if (l.soft) { out.push(softOf(l, o, page)); return out }
      if (o.style) { let h = (o.thickness || 1) / 2, strength = 1; if (h * 2 * s < 1) { strength = Math.max(0, h * 2 * s); h = 0.5 / s } const g = lineOf(ref, s, o, h), r = h * (o.join === 'miter' ? 4 : 1.5); if (!g.n) return out; const k = itemAt(l, ref.rel, l.alpha, ref.x0 - r, ref.y0 - r, ref.x1 + r, ref.y1 + r); pen(k, o, strength, ref.rel); items[k * ITEM + 7] = h; out.push({ p: 'mark', k, at: g.at, n: g.n }, { p: 'cover', k, n: 6 }) }
      else { const g = fillOf(ref, s); if (!g.n) return out; const r = 1 / s, k = itemAt(l, ref.rel, l.alpha, ref.x0 - r, ref.y0 - r, ref.x1 + r, ref.y1 + r); pen(k, o, 1, ref.rel); if (g.direct) out.push({ p: 'direct', k, at: g.at, n: g.n }); else out.push({ p: turned ? 'back' : 'wind', k, at: g.at, n: g.n }, { p: 'cover', k, n: 6 }) }
    } else if (l.kind === 2) {
      const q = l.ref, given = l.pen < 0 ? null : readPaint(l.pen, page.pens, floatsOf(page)), s = scaleOf(l); for (let i = 0; i < q.out.length; i++) { const o = given ?? q.out[i].run.paint; if (!o || !q.out[i].value) continue; const g = o.style || o.feather * s >= 1 ? null : textOf(q, i, s); if (again) return out; if (!g) { out.length = 0; stamp_(l, penKey(l, page), out); return out } if (!g.n) continue; const r = 1 / s, k = item(l.a, l.b, l.c, l.d, l.e, l.f, l.alpha, g.x0 - r, g.y0 - r, g.x1 + r, g.y1 + r); pen(k, o); out.push({ p: turned ? 'back' : 'wind', k, at: g.at, n: g.n }, { p: 'cover', k, n: 6 }) }
    } else if (l.kind === 3) { const p = pictureOf(l.ref); if (p) { p.last = stats.pictures; out.push({ p: 'pic', k: item(l.a, l.b, l.c, l.d, l.e, l.f, l.alpha, 0, 0, l.ref.width, l.ref.height), g: groupOf(p, l.sampler >= 9 ? 1 : 0), n: 6 }) } }
    else if (l.kind === 6) stamp_(l, 'smear' + l.id, out)
    else if (l.kind === 6) stamp_(l, 'smear' + l.id, out)
    else if (l.kind === 5) { const q = l.ref, p = pictureOf(q.image); if (p) { p.last = stats.pictures; let g = bend.get(l.id); if (!g) { tn = 0; if (4 * q.faces.length > T.length) moreT(4 * q.faces.length); for (const i of q.faces) { T[tn++] = q.corners[i * 2]; T[tn++] = q.corners[i * 2 + 1]; T[tn++] = q.places[i * 2]; T[tn++] = q.places[i * 2 + 1] } g = lay4(); if (!again) bend.set(l.id, g) } out.push({ p: 'mesh', k: item(l.a, l.b, l.c, l.d, l.e, l.f, l.alpha, 0, 0, 1, 1), g: groupOf(p, l.sampler >= 9 ? 1 : 0), at: g.at, n: g.n }) } }
    return out
  }
  function clipOrders(c) { const list = []; for (let q = c; q; q = q.parent) list.unshift(q); return list.map((q) => { const s = Math.max(Math.hypot(q.a, q.b), Math.hypot(q.c, q.d)), g = fillOf(q.ref, s); return { k: itemAt(q, q.ref.rel, 1, 0, 0, 1, 1), at: g.at, n: g.n, turned: q.a * q.d - q.b * q.c < 0 } }) }
  // ---------- the working tiles, a few sizes: the card clears and hands out all of a tile, so a small spot gets a small one
  const tiles = new Map(); let tile = null
  function tileOf(w, h) {
    const W = w <= 256 ? 256 : w <= 512 ? 512 : Math.ceil(w / 256) * 256, H = h <= 128 ? 128 : h <= 256 ? 256 : Math.max(TILE, Math.ceil(h / 64) * 64), key = W * 65536 + H; let t = tiles.get(key); if (t) { t.used = stats.pictures; return (tile = t) }
    for (const [k, o] of tiles) if (tiles.size > 4 && o.used < stats.pictures - 120) { for (const x of [o.many, o.count, o.out]) spare.push([x, stats.pictures]); tiles.delete(k) }
    const T = (label, format, sampleCount, usage) => device.createTexture({ label, size: [W, H], format, sampleCount, usage }), many = T('ink tile', format, 4, X.RENDER_ATTACHMENT), count = T('ink count', 'stencil8', 4, X.RENDER_ATTACHMENT), out = T('ink out', format, 1, X.RENDER_ATTACHMENT | X.COPY_SRC); t = { w: W, h: H, many, count, out, used: stats.pictures, views: [many, count, out].map((t) => t.createView()) }; tiles.set(key, t); return (tile = t)
  }
  // sheet.tex: the sheet as a texture of the card. list[from..to]: what was said. rects: the spots that changed
  // Two sheets in one picture (the map of one half of a split screen, a page over the drive): what the second one writes would reach the card before the first one is drawn, so the first goes ahead
  let handed = -1; function paint(sheet, rects, page, a, b, w, h) { if (handed === stats.submits) { submit(); stats.twice = (stats.twice ?? 0) + 1 } sheetOnly(sheet, rects, page, a, b, w, h); handed = stats.submits }
  function sheetOnly(sheet, rects, page, a, b, w, h) {
    for (let k = 0; k < spare.length; k++) if (spare[k][1] < stats.pictures - 2) { spare[k][0].destroy(); spare.splice(k--, 1) }
    if (!sheet.tex || sheet.tex.width !== w || sheet.tex.height !== h) { if (sheet.tex) spare.push([sheet.tex, stats.pictures]); sheet.tex = device.createTexture({ label: 'ink sheet', size: [w, h], format, usage: X.COPY_DST | X.COPY_SRC | X.TEXTURE_BINDING | X.RENDER_ATTACHMENT }); sheet.look = null; rects = [[0, 0, w, h]] }
    if (top > room * 0.8) clear(); for (let round = 0; ; round++) { again = false; count = 0; stopped = 0; if (!work(sheet, rects, page, a, b, w, h)) return; if (round > 3) { fail(Error('Too much on the sheet')); return } if (round) grow(); clear() }
  }
  function clear() { born.clear(); bend.clear(); top = 0; from = 0; used = 0 }
  function grow() { room *= 2; if (store) { spare.push([store, stats.pictures]); store = null } }
  // gives true when the store of corners was too small and all has to begin again
  function work(sheet, rects, page, a, b, w, h) {
    // pieces no higher than the working tile, one beside or below the other
    const pieces = []; for (const [x0, y0, x1, y1] of rects) for (let y = y0; y < y1; y += TILE) pieces.push([x0, y, x1, Math.min(y1, y + TILE)]); pieces.sort((p, q) => q[3] - q[1] - (p[3] - p[1])); const passes = []; let row = null, W = 0, H = 0; const wide = Math.max(256, ...pieces.map((p) => p[2] - p[0])), high = Math.min(TILE, h)
    for (const p of pieces) { const pw = p[2] - p[0], ph = p[3] - p[1]; let q = passes.at(-1); if (!q || (row.x + pw > wide && row.y + row.h + ph > high)) { q = []; passes.push(q); row = { x: 0, y: 0, h: 0 } } if (row.x + pw > wide) row = { x: 0, y: row.y + row.h, h: 0 }; q.push({ r: p, x: row.x, y: row.y }); row.x += pw; row.h = Math.max(row.h, ph); W = Math.max(W, row.x); H = Math.max(H, row.y + row.h) }
    // everything that lies in one of them becomes entries and corners first; then the passes
    const list = page.list, todo = new Map(), clips = new Map(), full = item(1, 0, 0, 1, 0, 0, 1, 0, 0, w, h), hits = (l, p) => l.x0 < p[2] && l.x1 > p[0] && l.y0 < p[3] && l.y1 > p[1] && l.x0 < l.x1 && l.y0 < l.y1
    for (let k = a; k < b; k++) { const l = list[k]; if (!pieces.some((p) => hits(l, p))) continue; const o = orders(l, page); if (again) return true; if (!o.length) continue; todo.set(k, o); if (l.clip && !clips.has(l.clip)) { clips.set(l.clip, clipOrders(l.clip)); if (again) return true } }
    const t = tileOf(W, H); let n = 0; for (const q of passes) for (const p of q) { p.slot = n++; const s = p.slot * 64; if (s + 4 > spots.length) { const more = new Float32Array(spots.length * 2); more.set(spots); spots = more } spots[s] = p.r[0]; spots[s + 1] = p.r[1]; spots[s + 2] = 1 / (p.r[2] - p.r[0]); spots[s + 3] = 1 / (p.r[3] - p.r[1]) }
    // to the card: new corners, entries, colours, spots
    const size = (b, need, usage, label) => (b && b.size >= need ? b : (b && spare.push([b, stats.pictures]), (group = null), device.createBuffer({ label, size: Math.max(4096, need * 2 & ~255), usage: usage | U.COPY_DST }))); if (!store) { store = device.createBuffer({ label: 'ink corners', size: room * 8, usage: U.VERTEX | U.COPY_DST }) }
    itemBuf = size(itemBuf, count * ITEM * 4, U.STORAGE, 'ink entries'); stopBuf = size(stopBuf, Math.max(1, stopped) * 32, U.STORAGE, 'ink colours'); spotBuf = size(spotBuf, n * 256, U.UNIFORM, 'ink spots')
    if (used) { put(store, from * 8, fresh, used); from = top; used = 0 } put(itemBuf, 0, items, count * ITEM); if (stopped) put(stopBuf, 0, stops, stopped * 8); put(spotBuf, 0, spots, (n - 1) * 64 + 4)
    group ??= device.createBindGroup({ layout: L0, entries: [{ binding: 0, resource: { buffer: spotBuf, size: 16 } }, { binding: 1, resource: { buffer: itemBuf } }, { binding: 2, resource: { buffer: stopBuf } }] })
    const e = commands(); for (const q of passes) {
      const pass = e.beginRenderPass({ label: 'ink', colorAttachments: [{ view: t.views[0], resolveTarget: t.views[2], loadOp: 'clear', storeOp: 'discard', clearValue: [0, 0, 0, 0] }], depthStencilAttachment: { view: t.views[1], stencilLoadOp: 'clear', stencilStoreOp: 'discard', stencilClearValue: OPEN } }); stats.passes++
      let now = '', ref = -1, pic = null, buf = 0; const set = (p) => { if (now !== p) { pass.setPipeline(PIPE[p]); now = p } }, level = (v) => { if (ref !== v) { pass.setStencilReference(v); ref = v } }, corners = () => { if (!buf) { pass.setVertexBuffer(0, store); buf = 1 } }; level(OPEN)
      for (const { r, x, y, slot } of q) {
        const sw = r[2] - r[0], sh = r[3] - r[1]; pass.setViewport(x, y, sw, sh, 0, 1); pass.setScissorRect(x, y, sw, sh); pass.setBindGroup(0, group, [slot * 256]); let clip = null
        for (const [k, o] of todo) {
          const l = list[k]; if (!hits(l, r)) continue
          if (l.clip !== clip) { level(OPEN); if (clip) { set('open'); pass.draw(6, 1, 0, full) } clip = l.clip; if (clip) for (const c of clips.get(clip)) { corners(); set(c.turned ? 'back' : 'wind'); if (c.n) pass.draw(c.n, 1, c.at, c.k); set('shut'); pass.draw(6, 1, 0, full) } }
          for (const d of o) { if (d.p === 'mark') { corners(); set('mark'); level(OPEN + 1); pass.draw(d.n, 1, d.at, d.k); level(OPEN) } else { set(d.p); if (d.g) { if (pic !== d.g) { pass.setBindGroup(1, d.g); pic = d.g } } if (d.at !== undefined) corners(); pass.draw(d.n, 1, d.at ?? 0, d.k) } stats.ink = (stats.ink ?? 0) + 1 }
        }
      }
      pass.end(); for (const { r, x, y } of q) e.copyTextureToTexture({ texture: t.out, origin: [x, y] }, { texture: sheet.tex, origin: [r[0], r[1]] }, [r[2] - r[0], r[3] - r[1]])
    }
    return false
  }
  return { paint, clear, watch(on) { const l = seen; seen = on ? [] : null; return l }, get size() { return { corners: top, room, shapes: born.size, stamps: stamps.size, stampMB: +(stampBytes / 1e6).toFixed(1), tile: tile && [tile.w, tile.h] } } }
}
