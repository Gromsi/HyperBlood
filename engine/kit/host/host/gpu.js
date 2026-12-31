// The graphics card for a Blood game, over WebGPU. Blood writes a whole pass down in its own memory and hands it over in one call;
// here it is read once and passed on. The lists of words stand in the same order as in compiler/lib/host.hyb.
const FORMATS = ['rgba8unorm', 'bgra8unorm', 'depth32float', 'depth16unorm', 'rgba16float', 'rgba32float', 'r8unorm', 'rg8unorm', 'astc-4x4-unorm', 'astc-6x6-unorm', 'astc-8x8-unorm', 'rgb10a2unorm', 'rg11b10ufloat', 'r16float', 'rg16float', 'r32float', 'rg32float', 'depth24plus-stencil8', 'depth32float-stencil8', 'bc1-rgba-unorm', 'bc3-rgba-unorm', 'bc7-rgba-unorm', 'etc2-rgb8unorm', 'etc2-rgba8unorm']
const COMPARES = ['never', 'less', 'equal', 'less-equal', 'greater', 'not-equal', 'greater-equal', 'always']
const VERTICES = ['float32', 'float32x2', 'float32x3', 'float32x4', 'uint8x4', 'sint8x4', 'unorm8x4', 'snorm8x4', 'uint16x2', 'sint16x2', 'unorm16x2', 'snorm16x2', 'uint16x4', 'sint16x4', 'unorm16x4', 'snorm16x4', 'float16x2', 'float16x4', 'uint32', 'uint32x2', 'uint32x3', 'uint32x4', 'sint32', 'sint32x2', 'sint32x3', 'sint32x4', 'unorm10-10-10-2', 'uint8x2', 'unorm8x2', 'snorm8x2', 'sint8x2']
const FACTORS = ['zero', 'one', 'src', 'one-minus-src', 'src-alpha', 'one-minus-src-alpha', 'dst', 'one-minus-dst', 'dst-alpha', 'one-minus-dst-alpha', 'src-alpha-saturated', 'constant', 'one-minus-constant']
const BLENDS = ['add', 'subtract', 'reverse-subtract', 'min', 'max']
const DIMENSIONS = ['2d', 'cube', '3d', '2d-array', 'cube-array'], ASPECTS = ['all', 'depth-only', 'stencil-only']
const TOPOLOGIES = ['triangle-list', 'triangle-strip', 'line-list', 'line-strip', 'point-list'], WRAPS = ['clamp-to-edge', 'repeat', 'mirror-repeat'], FILTERS = ['nearest', 'linear']
const BPP = { r8unorm: 1, rg8unorm: 2, r16float: 2, rg16float: 4, r32float: 4, rg32float: 8, rgba8unorm: 4, bgra8unorm: 4, rgb10a2unorm: 4, rg11b10ufloat: 4, rgba16float: 8, rgba32float: 16, depth16unorm: 2, depth32float: 4 }
const LOADS = ['clear', 'load', 'clear']
const aligned = (n) => Math.ceil(n / 4) * 4

// The bindings of a program are read from the program itself, so there is no second list to keep right
export function reflect(source) {
  const groups = [], plain = source.replace(/\/\/.*$/gm, '').replace(/\/\*[\s\S]*?\*\//g, '')
  const re = /@(group|binding)\s*\((\d+)\)\s*@(group|binding)\s*\((\d+)\)\s*var\s*(<\s*uniform\s*>)?\s*(\w+)\s*:\s*([^;]+);/g
  const sampled = new Set(plain.replace(re, '').replace(/\btexture(?:Load|Dimensions|NumLevels|NumLayers|NumSamples)\s*\(\s*\w+\b/g, '').match(/\w+/g))
  for (const [, kind, a, , b, u, name, t] of plain.matchAll(re)) {
    const id = +(kind === 'group' ? a : b), binding = +(kind === 'binding' ? a : b), entry = { binding, visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT }
    if (u) entry.buffer = { type: 'uniform' }
    else if (t.startsWith('sampler')) entry.sampler = { type: t.includes('comparison') ? 'comparison' : 'filtering' }
    else if (t.startsWith('texture')) entry.texture = { viewDimension: t.includes('2d_array') ? '2d-array' : t.includes('3d') ? '3d' : t.includes('cube') ? 'cube' : '2d', sampleType: t.includes('depth') ? 'depth' : t.includes('u32') ? 'uint' : t.includes('i32') ? 'sint' : sampled.has(name) ? 'float' : 'unfilterable-float' }
    else throw Error('Unknown WGSL binding ' + name + ' ' + t)
    ;(groups[id] ??= []).push(entry)
  }
  return groups
}

// What one entry of a program really touches: from it through every function it calls, with local names kept apart from global ones.
// A layout made from this is the one a program gets by itself, but it may be shared between programs, as games written for Rive do
function walk(plain, from, params) { // from: the first `{` of a function. Names it uses that are nobody's own
  const used = new Set(), scopes = [new Set(params)], re = /\d[\w.]*|[A-Za-z_]\w*|[{}();.]/g; re.lastIndex = from; let m, last = '', late = null, declaring = false, loop = 0; const loops = []
  while ((m = re.exec(plain))) {
    const t = m[0], c = t.charCodeAt(0)
    if (t === '{') { scopes.push(new Set()); if (loop === 2) { loops.push(scopes.length); loop = 0 } } else if (t === '}') { if (loops.at(-1) === scopes.length) { loops.pop(); scopes.pop() } scopes.pop(); if (scopes.length === 1) return [used, re.lastIndex] }
    else if (t === ';') { if (late) { scopes.at(-1).add(late); late = null } }
    else if (c > 64) {
      if (last === '.') { /* a part of something */ }
      else if (declaring) { if (plain[re.lastIndex - t.length - 1] === '<' || /^(function|private|workgroup)$/.test(t)) { last = t; continue } late = t; declaring = false }
      else if (t === 'let' || t === 'var' || t === 'const') declaring = true
      else if (t === 'for') { scopes.push(new Set()); loop = 2 }
      else if (!scopes.some((q) => q.has(t))) used.add(t)
    }
    last = t
  }
  return [used, plain.length]
}
export function reach(s) {
  if (s.reach) return s.reach
  const plain = s.code.replace(/\/\/.*$/gm, '').replace(/\/\*[\s\S]*?\*\//g, ''), fns = new Map(), re = /\bfn\s+(\w+)\s*\(/g; let m
  while ((m = re.exec(plain))) { let i = re.lastIndex, d = 1; for (; d; i++) { const c = plain[i]; if (c === '(') d++; else if (c === ')') d-- } const params = [...plain.slice(re.lastIndex, i - 1).matchAll(/(\w+)\s*:/g)].map((x) => x[1]), before = plain.slice(Math.max(0, m.index - 80), m.index), [words, end] = walk(plain, plain.indexOf('{', i), params); fns.set(m[1], { words, stage: /@(vertex|fragment|compute)\b[^;{}]*$/.exec(before)?.[1] }); re.lastIndex = end }
  const vars = new Map(); for (const [, kind, a, , b, , name] of plain.matchAll(/@(group|binding)\s*\((\d+)\)\s*@(group|binding)\s*\((\d+)\)\s*var\s*(<[^>]*>)?\s*(\w+)\s*:/g)) vars.set(name, kind === 'group' ? [+a, +b] : [+b, +a])
  const seen = new Map()
  return (s.reach = (entry, stage) => {
    entry ||= [...fns].find(([, f]) => f.stage === stage)?.[0]; if (seen.has(entry)) return seen.get(entry); const out = new Map(), todo = [entry], done = new Set(todo)
    while (todo.length) { const f = fns.get(todo.pop()); if (!f) continue; for (const w of f.words) { if (vars.has(w)) { const v = vars.get(w); out.set(v.join(), v) } if (fns.has(w) && !done.has(w)) { done.add(w); todo.push(w) } } }
    seen.set(entry, out); return out
  })
}

// Only what the given entries need of a long program text: functions, kinds, numbers and bindings they reach. A game keeps many programs in one text of hundreds of kilobytes,
// and browsers read and translate all of it again for each of them, Safari above all
export function shake(s, entries) {
  if (!s.parts) {
    const t = s.code.replace(/\/\/.*$/gm, '').replace(/\/\*[\s\S]*?\*\//g, ''), parts = (s.parts = { always: [], by: new Map() }); let i = 0; const n = t.length
    while (i < n) {
      while (i < n && t.charCodeAt(i) <= 32) i++; if (i >= n) break; const from = i; let deep = 0, body = false
      for (; i < n; i++) { const c = t[i]; if (c === '{' || c === '(' || c === '[') { deep++; if (c === '{') body = true } else if (c === '}' || c === ')' || c === ']') { deep--; if (!deep && c === '}' && body) { i++; break } } else if (c === ';' && !deep) { i++; break } }
      const text = t.slice(from, i); if (text === ';') continue
      const m = /^(?:@\w+(?:\s*\([^)]*\))?\s*)*(fn|struct|alias|const|override|var(?:\s*<[^>]*>)?)\s+(\w+)/.exec(text); if (!m) { parts.always.push(text); continue } let words; if (m[1] === 'fn') { const b = text.indexOf('{'), head = text.slice(0, b); words = new Set([...head.matchAll(/[:>(,<]\s*([A-Za-z_]\w*)/g)].map((x) => x[1])); const own = [...head.slice(head.indexOf(m[2]) + m[2].length).matchAll(/(\w+)\s*:/g)].map((x) => x[1]); for (const w of walk(text, b, own)[0]) words.add(w) } else words = new Set(text.match(/[A-Za-z_]\w*/g)); parts.by.set(m[2], { text, words, at: from })
    }
  }
  const want = new Set(), todo = [...entries]; while (todo.length) { const w = todo.pop(); if (want.has(w)) continue; const p = s.parts.by.get(w); if (!p) continue; want.add(w); for (const x of p.words) if (!want.has(x) && s.parts.by.has(x)) todo.push(x) }
  return s.parts.always.join('\n') + '\n' + [...want].map((w) => s.parts.by.get(w)).sort((a, b) => a.at - b.at).map((p) => p.text).join('\n')
}

export async function openCard({ element, fail, forgive = false, powerPreference = 'high-performance' }) {
  // a test build opened with ?profile=1: the profiler (modules/profiler) steps in between before the card is asked for. A public package does not have the file and goes on without
  if (/[?&]profile=/.test(globalThis.location?.search ?? '') && !globalThis.bloodProfiler) await import(new URL(globalThis.bloodProfilerAt ?? './blood/profiler/start.js', location.href).href).catch(() => {})
  if (!navigator.gpu) throw Error('This game needs a WebGPU browser.')
  const adapter = await navigator.gpu.requestAdapter({ powerPreference }); if (!adapter) throw Error('No WebGPU adapter is available.')
  const requiredFeatures = ['float32-filterable', 'texture-compression-astc', 'timestamp-query'].filter((k) => adapter.features.has(k))
  const device = await adapter.requestDevice({ requiredFeatures })
  const told = { short: 0, wrong: 0 }
  // short of memory for one job of the card is told and played on, as other players do; a wrong call stops the game
  device.addEventListener('uncapturederror', (e) => { e.preventDefault(); if (globalThis.GPUOutOfMemoryError && e.error instanceof GPUOutOfMemoryError) { if (++told.short === 1) console.warn('The graphics card is short of memory. ' + e.error.message) } else if (forgive) { /* one picture is lost, the game goes on, as in Rive; tests are strict */ if (++told.wrong < 6) console.error('The graphics card: ' + e.error.message) } else fail(e.error) })
  device.lost.then((info) => { if (info.reason !== 'destroyed') fail(Error('WebGPU device lost. ' + info.message)) })
  return { device, screen: element.getContext('webgpu'), element }
}

export function cardHost({ card, memory, things, keep, workers = 6, largest = Infinity, gentle = false, fail, timing = false, screenPrograms = new Set(), clearVolumes = 1, back = [0, 0, 0, 1], format = null, patient = false, belt = null }) {
  const { device, screen, element } = card, { queue } = device, screenFormat = format ?? navigator.gpu.getPreferredCanvasFormat()
  const BACK = back, stats = { first: 0, modules: 0, skipped: 0, pictures: 0, composed: 0, copies: 0, pipelines: 0, compiling: 0, blocking: 0, bindGroups: 0, passes: 0, draws: 0, uploads: 0, submits: 0, calls: 0 }
  const programs = new Map(), jobs = [], modules = new Map(), offsets = new Uint32Array(16), heldGroup = new Uint32Array(8), heldCount = new Uint32Array(8), heldAt = new Uint32Array(128)
  let encoder = null, active = null, compiling = 0, target = null, U32 = new Uint32Array(0), F32 = null
  const words = () => { if (U32.buffer !== memory.buffer) { U32 = new Uint32Array(memory.buffer); F32 = new Float32Array(memory.buffer) } }
  const commands = () => (encoder ??= device.createCommandEncoder())
  // timing: when each pass began and ended, read back after the picture
  const ROOM = 256, clock = timing && device.features.has('timestamp-query') ? { set: device.createQuerySet({ type: 'timestamp', count: ROOM }), n: 0, free: [], list: [] } : null
  function submit() { const first = beltOff(); if (encoder) { queue.submit(first ? [first, encoder.finish()] : [encoder.finish()]); encoder = null; stats.submits++ } else if (first) queue.submit([first]); if (first) beltBack() }
  // ---------- small pieces of memory for the card
  // `writeBuffer` costs Chrome about 0.01 ms for each piece. Here the pieces of a picture go one behind the other into memory the card can read, and one row of copies puts them in their places before the first pass.
  // The order is that of writeBuffer: ahead of everything not handed in yet, one write after the other.
  const belts = typeof belt === 'boolean' ? belt : /Chrome\//.test(globalThis.navigator?.userAgent ?? ''), MOST = 1 << 20, ready = [], full = []; let strip = null, copies = null, asked = 0, usual = 1 << 18
  function stripOf() { const s = ready.pop(); if (s) return s; const g = device.createBuffer({ label: 'belt', size: MOST, usage: GPUBufferUsage.MAP_WRITE | GPUBufferUsage.COPY_SRC, mappedAtCreation: true }); stats.belts = (stats.belts ?? 0) + 1; return { g, m: new Uint8Array(g.getMappedRange()), at: 0 } }
  const beltWrite = (raw, to, data, n) => beltPut(raw, to, new Uint8Array(memory.buffer, data, n))
  function beltPut(raw, to, from) {
    const n = from.length, size = n + 3 & ~3; if (!belts || size > MOST >> 1) return false
    if (strip && strip.at + size > strip.m.length) { full.push(strip); strip = null; if (full.length > 5) beltFirst() } if (!strip) { strip = stripOf(); if (size > strip.m.length) { ready.unshift(strip); strip = null; return false } }
    const at = strip.at; strip.m.set(from, at); if (size > n) strip.m.fill(0, at + n, at + size); (copies ??= device.createCommandEncoder({ label: 'belt' })).copyBufferToBuffer(strip.g, at, raw, to, size); strip.at += size; asked += size; return true
  }
  function beltOff() { if (!copies) return null; if (strip) { full.push(strip); strip = null } for (const s of full) s.g.unmap(); const c = copies.finish(); copies = null; usual = Math.min(MOST, Math.max(usual * 0.98, asked * 1.25, 1 << 16)); asked = 0; return c }
  // only as much as a picture usually needs is mapped again: all of it travels
  function beltBack() { const size = Math.ceil(usual / 4096) * 4096; for (const s of full.splice(0)) s.g.mapAsync(GPUMapMode.WRITE, 0, size).then(() => { s.m = new Uint8Array(s.g.getMappedRange(0, size)); s.at = 0; ready.push(s) }, () => {}) }
  // before something goes that a copy still needs, or a large piece goes the other way
  const beltFirst = () => { const c = beltOff(); if (c) { queue.submit([c]); beltBack() } }
  // While a loading page covers the picture nothing has to be complete: what is not ready is left out instead of holding everything up. Ends for good when three pictures in a row had all they needed
  let calm = 0, left = 0, listed = false, seen = 0, since = 0 // never longer than a minute: then a missing program holds one picture up instead
  let flying = 0 // pictures handed over that the card has not finished. Safari on an iPad Pro painted 80 a second and 19 were seen: who paints waits when two are on their way
  function endPicture() { flying++; paint(); const down = () => { flying-- }; queue.onSubmittedWorkDone().then(down, down) }
  function paint() {
    if (patient && stats.passes > seen) { seen = stats.passes; calm = stats.skipped !== left || stats.first || (!listed && stats.compiling) ? 0 : calm + 1; left = stats.skipped; if (calm === 3 || performance.now() - (since ||= performance.now()) > 60000) { patient = false; stats.whole = Math.round(performance.now()); grace = performance.now() + 20000 } }
    if (direct && direct.where === 'screen' && direct.painted === stats.pictures && active === direct && (stats.pictures < armed || stats.pictures % 30 === 0)) keepCopy(direct)
    stats.pictures++
    if (!clock || !clock.n) { submit(); return }
    const n = clock.n, b = clock.free.pop() ?? { a: device.createBuffer({ size: ROOM * 8, usage: GPUBufferUsage.QUERY_RESOLVE | GPUBufferUsage.COPY_SRC }), r: device.createBuffer({ size: ROOM * 8, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }) }, row = { passes: n / 2 }; clock.n = 0; clock.list.push(row)
    const e = commands(); e.resolveQuerySet(clock.set, 0, n, b.a, 0); e.copyBufferToBuffer(b.a, 0, b.r, 0, n * 8); submit()
    b.r.mapAsync(GPUMapMode.READ).then(() => { const t = new BigInt64Array(b.r.getMappedRange(0, n * 8)), l = []; for (let i = 0; i < n; i += 2) { (row.each ??= []).push(Number(t[i + 1] - t[i]) / 1e6); if (t[i + 1] > t[i] && t[i] > 0n) l.push([Number(t[i]), Number(t[i + 1])]) } b.r.unmap(); clock.free.push(b); if (!l.length) return; l.sort((x, y) => x[0] - y[0]); let busy = 0, end = 0; for (const [x, y] of l) { if (y > end) { busy += y - Math.max(x, end); end = y } } row.busy = busy / 1e6; row.span = (end - l[0][0]) / 1e6 }).catch(() => {})
  }
  // ---------- drawing programs. Each is described by names and numbers alone (its recipe), so a list written down in one session can be made ready in the next before the game has asked for the first
  // the browser keeps the parsed text of every module for as long as somebody holds it. Once nothing is being built any more they are let go; a program that comes later has its text read again
  let rest = 0; const forget = () => { if (compiling || jobs.length) return; for (const s of modules.values()) { s.small.clear(); s.whole = null } stats.forgotten = stats.modules }
  let load = 0 // letters of program text being built right now
  const compiled = new Map(), pump = () => {
    // the largest texts take seconds and a lot of memory each: Safari's engine loses its whole graphics process when five of them are built at once
    while (compiling < workers && jobs.length) { let i = 0; if (load) { while (i < jobs.length && load + jobs[i].size > largest) i++; if (i === jobs.length) return } const e = jobs.splice(i, 1)[0]; if (e.raw) continue; compiling++; load += e.size; device.createRenderPipelineAsync(e.desc()).then((raw) => { e.raw ??= raw; e.done() }, (x) => { /* the system's own compiler gives up now and then when the machine is very busy: the same text is asked for again before it counts as wrong */ if ((e.tries = (e.tries ?? 0) + 1) < 4) { stats.again = (stats.again ?? 0) + 1; setTimeout(() => { jobs.push(e); pump() }, 700 * e.tries); console.warn(e.label + ' is made again: ' + x.message.slice(-300)); return } fail(Error(e.label + ' · ' + x.message.slice(-1200))) }).finally(() => { compiling--; load -= e.size; pump(); if (!compiling && !jobs.length) { clearTimeout(rest); rest = setTimeout(forget, 3000) } }) }
  }
  function layoutById(id) {
    let l = made.get(id); if (l) return l; let entries, label
    if (id[0] === 'S') { const [name, group, ...slots] = id.slice(1).split('|'), on = slots[0] ? slots[0].split(',').map(Number) : []; label = name + ' group ' + group; entries = (modules.get(name).groups[+group] ?? []).map((e) => (e.buffer ? { ...e, buffer: { ...e.buffer, hasDynamicOffset: on.includes(e.binding) } } : e)) } else { label = 'own'; entries = JSON.parse(id.slice(1)) }
    l = { raw: device.createBindGroupLayout({ label, entries }), id }; l.h = keep(l); made.set(id, l); return l
  }
  // what a picture waits for right now goes ahead of everything that is only getting ready
  const hurry = (e) => { e.wanted = true; if (e.sleeping) { e.sleeping = false; jobs.unshift(e); pump(); return } const i = jobs.indexOf(e); if (i > 0) { jobs.splice(i, 1); jobs.unshift(e) } }
  function compile(r, asked, first, size = 0) {
    const key = JSON.stringify(r); let e = compiled.get(key)
    if (!e) {
      const [vs, ve, fs, fe, groups, buffers, targets, depthStencil, primitive, count] = r, label = vs + ' ' + ve + ' ' + fe
      e = { key, label, size, raw: null, asked: false, drawn: 0, format: targets[0]?.format, done() { if (e.asked) { e.asked = false; stats.compiling-- } if (e.first) { e.first = false; stats.first-- } },
        desc() { const v = modules.get(vs), f = fs ? modules.get(fs) : null, both = f === v; return { label, layout: device.createPipelineLayout({ bindGroupLayouts: groups.map((g) => layoutById(g).raw) }), vertex: { module: moduleOf(v, both ? [ve, fe] : [ve]), entryPoint: ve || undefined, buffers }, fragment: f ? { module: moduleOf(f, both ? [ve, fe] : [fe]), entryPoint: fe || undefined, targets } : undefined, primitive, depthStencil: depthStencil ?? undefined, multisample: { count } } },
        obtain() { if (!e.raw) { e.raw = device.createRenderPipeline(e.desc()); stats.blocking++; e.done() } return e.raw } }
      compiled.set(key, e); if (asked) jobs.unshift(e); else { e.known = true; if (first) { e.first = true; stats.first++ } if (first === null) e.sleeping = true; else jobs.push(e) } pump()
    }
    if (asked) { e.used = true; if (!e.raw && !e.asked && !e.sleeping) { e.asked = true; stats.compiling++ } } return e
  }
  // list: { first: what is drawn where players begin (the loading picture stays until it is there), next: what is drawn elsewhere, rest: only asked for, never seen drawn }, each the longest text first. Eight of the rest take five seconds each on a first visit
  const prepare = (list) => { const all = Array.isArray(list) ? { first: list } : list; listed = !!all.first?.length; for (const k of ['first', 'next', 'rest']) (all[k] ?? []).forEach((r, i) => { if (modules.has(r[0]) && (!r[2] || modules.has(r[2]))) compile(r, false, k === 'first' || (gentle && k === 'next') ? true : gentle && k === 'rest' ? null : false, all.sizes?.[k]?.[i]) }) }
  const sizeOf = ([vs, ve, fs, fe]) => { const v = modules.get(vs), f = fs && modules.get(fs); return v === f ? shake(v, [ve, fe].filter(Boolean)).length : shake(v, [ve].filter(Boolean)).length + (f ? shake(f, [fe].filter(Boolean)).length : 0) }, now_ = () => performance.now(); let grace = 0
  function shader(name, code) {
    let s = modules.get(name); if (s) return s.h
    s = { name, code, small: new Map(), groups: reflect(code), layouts: new Map() }; s.h = keep(s); modules.set(name, s); return s.h
  }
  function moduleOf(s, entries) {
    entries = [...new Set(entries.filter(Boolean))].sort(); if (!entries.length) return (s.whole ??= make(s.name, s.code)); const key = entries.join(); let m = s.small.get(key); if (!m) s.small.set(key, m = make(s.name + ' ' + key, shake(s, entries))); return m
    function make(label, code) { stats.modules++; const module = device.createShaderModule({ label, code }); module.getCompilationInfo().then((info) => { for (const m of info.messages) if (m.type === 'error') fail(Error(label + ':' + m.lineNum + ' ' + m.message)) }); return module }
  }
  // The layouts of a program that names none: only what its entries touch, the same as the browser would make, but others may use them too
  const made = new Map()
  function ownLayouts(vs, ve, fs, fe) {
    const need = new Map(); for (const [s, v] of [[vs, reach(vs)(ve, 'vertex')], ...(fs ? [[fs, reach(fs)(fe, 'fragment')]] : [])]) for (const [k, [g, b]] of v) if (!need.has(k)) need.set(k, [g, s.groups[g]?.find((e) => e.binding === b)])
    const groups = []; for (const [g, e] of need.values()) if (e) (groups[g] ??= []).push(e)
    return Array.from({ length: groups.length }, (_, g) => { const entries = (groups[g] ?? []).sort((a, b) => a.binding - b.binding), id = 'O' + JSON.stringify(entries); return layoutById(id) })
  }
  function textureOf(d) { const raw = device.createTexture(d); return { raw, width: d.size[0], height: d.size[1], layers: d.size[2] ?? 1, format: d.format, dim: d.dimension ?? '2d', mips: d.mipLevelCount ?? 1, lastUse: -1 } }
  // ---------- canvases. A game may have several and lay them over one another, turned, half clear or bent (blur at speed, a map under the fingers).
  // Usually one of them simply is the picture: then it is drawn straight to the screen. Otherwise each has a texture of its own and one last pass lays them together.
  let direct = null, shown = '', lastCanvas = null
  function configure(c) { if (active !== c || c.fresh) { submit(); /* what was painted to the old surface goes first, setting it up anew takes it away */ c.fresh = false; element.width = c.width; element.height = c.height; screen.configure({ device, format: screenFormat, alphaMode: 'opaque', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.COPY_SRC }); active = c } }
  function own(c) { if (!c.texture || c.texture.width !== c.width || c.texture.height !== c.height) { c.texture?.raw.destroy(); c.texture = textureOf({ label: 'canvas', size: [Math.max(1, c.width), Math.max(1, c.height), 1], format: screenFormat, usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.COPY_SRC | GPUTextureUsage.RENDER_ATTACHMENT }); c.look = c.texture.raw.createView(); c.group = null } return c }
  // what lies on the screen comes back into the canvas's own texture
  function bring(c) {
    if (c.where !== 'screen') return own(c); own(c); c.where = 'own'; if (c.painted === stats.pictures) keepCopy(c) // otherwise the copy of a moment ago stands for it: no browser but Safari gives back a picture that was shown
    return c
  }
  // A picture that went to the screen is lost for the page. When a game lays something over a canvas it no longer draws, its last picture is needed: after every press a copy is kept
  // for a second and a half (that is when such things happen), and one every half second in between
  let armed = 0; const arm = () => { armed = stats.pictures + 90 }
  const keepCopy = (c) => { own(c); commands().copyTextureToTexture({ texture: screen.getCurrentTexture() }, { texture: c.texture.raw }, [c.width, c.height, 1]); stats.copies++ }
  const place = (m) => { const t = 'matrix(' + m.join(',') + ')'; if (t !== shown) { shown = t; element.style.transform = t } }
  let layer = null, blank = null
  function layers() {
    if (layer) return layer
    const module = device.createShaderModule({ label: 'layers', code: `struct V { @builtin(position) at: vec4f, @location(0) uv: vec2f, @location(1) @interpolate(flat) k: f32 }
@group(0) @binding(0) var pic: texture_2d<f32>; @group(0) @binding(1) var sam: sampler;
@vertex fn up(@location(0) p: vec2f, @location(1) uv: vec2f, @location(2) k: f32) -> V { return V(vec4f(p, 0, 1), uv, k); }
@fragment fn lay(v: V) -> @location(0) vec4f { return textureSample(pic, sam, v.uv) * v.k; }` })
    const pipeline = device.createRenderPipeline({ label: 'layers', layout: 'auto', vertex: { module, entryPoint: 'up', buffers: [{ arrayStride: 20, attributes: [{ format: 'float32x2', shaderLocation: 0, offset: 0 }, { format: 'float32x2', shaderLocation: 1, offset: 8 }, { format: 'float32', shaderLocation: 2, offset: 16 }] }] }, fragment: { module, entryPoint: 'lay', targets: [{ format: screenFormat, blend: { color: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' }, alpha: { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' } } }] } })
    return (layer = { pipeline, sampler: device.createSampler({ minFilter: 'linear', magFilter: 'linear' }), corners: new Float32Array(5 * 1024), buffer: null, size: 0 })
  }
  // items: { canvas | sheet, m: [a b c d e f] to dots of the screen, alpha, box: [x0 y0 x1 y1], mesh }. Back to front
  function compose(items, width, height, scale) {
    const l = layers(), parts = []; let n = 0; if (!blank || blank.width !== width || blank.height !== height) blank = { width, height, fresh: true }
    const put = (x, y, u, v, k) => { if ((n + 1) * 5 > l.corners.length) { const more = new Float32Array(l.corners.length * 2); more.set(l.corners); l.corners = more } const c = l.corners, i = n++ * 5; c[i] = x / width * 2 - 1; c[i + 1] = 1 - y / height * 2; c[i + 2] = u; c[i + 3] = v; c[i + 4] = k }
    for (const q of items) {
      let group; if (q.canvas) { const c = bring(q.canvas); group = (c.group ??= device.createBindGroup({ layout: l.pipeline.getBindGroupLayout(0), entries: [{ binding: 0, resource: c.look }, { binding: 1, resource: l.sampler }] })); c.texture.lastUse = stats.submits }
      else if (q.sheet.ink) { const h = q.sheet; if (!h.tex) continue; if (h.look !== h.tex) { h.look = h.tex; h.group = device.createBindGroup({ layout: l.pipeline.getBindGroupLayout(0), entries: [{ binding: 0, resource: h.tex.createView() }, { binding: 1, resource: l.sampler }] }) } group = h.group }
      else { const h = q.sheet; if (!h.texture || h.texture.width !== width || h.texture.height !== height) { h.texture?.raw.destroy(); h.texture = textureOf({ label: 'sheet', size: [width, height, 1], format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT }); h.group = device.createBindGroup({ layout: l.pipeline.getBindGroupLayout(0), entries: [{ binding: 0, resource: h.texture.raw.createView() }, { binding: 1, resource: l.sampler }] }); h.changed = true } if (h.changed) { submit(); queue.copyExternalImageToTexture({ source: h.element }, { texture: h.texture.raw, premultipliedAlpha: true }, [width, height]); h.changed = false } group = h.group }
      const first = n, [a, b, c, d, e, f] = q.m, w = q.canvas ? q.canvas.width : width, hh = q.canvas ? q.canvas.height : height
      if (q.mesh) for (const i of q.mesh.faces) { const x = q.mesh.corners[i * 2], y = q.mesh.corners[i * 2 + 1]; put(a * x + c * y + e, b * x + d * y + f, q.mesh.places[i * 2], q.mesh.places[i * 2 + 1], q.alpha) }
      else for (const [u, v] of [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]) put(a * u * w + c * v * hh + e, b * u * w + d * v * hh + f, u, v, q.alpha)
      parts.push({ group, first, count: n - first, box: q.box })
    }
    const bytes = n * 20; if (l.size < bytes) { l.buffer?.destroy(); l.size = Math.max(8192, bytes * 2); l.buffer = device.createBuffer({ size: l.size, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST }) } if (n) queue.writeBuffer(l.buffer, 0, l.corners.buffer, 0, bytes)
    configure(blank); place([1 / scale, 0, 0, 1 / scale, 0, 0]); const target = { colorAttachments: [{ view: screen.getCurrentTexture().createView(), loadOp: 'clear', storeOp: 'store', clearValue: BACK }] }
    const pass = commands().beginRenderPass(clock && clock.n + 2 <= ROOM ? { ...target, timestampWrites: { querySet: clock.set, beginningOfPassWriteIndex: clock.n++, endOfPassWriteIndex: clock.n++ } } : target); stats.passes++; stats.composed++
    if (n) { pass.setPipeline(l.pipeline); pass.setVertexBuffer(0, l.buffer) }
    for (const q of parts) { const x0 = Math.max(0, Math.min(width, q.box[0])), y0 = Math.max(0, Math.min(height, q.box[1])), x1 = Math.max(x0, Math.min(width, q.box[2])), y1 = Math.max(y0, Math.min(height, q.box[3])); if (x1 <= x0 || y1 <= y0 || !q.count) continue; pass.setScissorRect(x0, y0, x1 - x0, y1 - y0); pass.setBindGroup(0, q.group); pass.draw(q.count, 1, q.first); stats.draws++ }
    pass.end()
  }
  // After everything was said: how the canvases lie over one another. `alone`: one canvas and nothing under it, plain as it is
  function show(items, alone, width, height, scale) {
    if (!items.length) { direct = null; return false }
    if (alone) {
      const c = items[0].canvas, m = items[0].m.map((v) => v / scale)
      if (c.where === 'screen' && active === c) { place(m); return true }
      const key = m.join(); if (c.painted === stats.pictures || direct !== c || c.key !== key) compose(items, width, height, scale); c.key = key; direct = c; return true
    }
    compose(items, width, height, scale); direct = null; return true
  }

  function canvasView(c, more) {
    if (more && c.where !== (direct === c ? 'screen' : 'own') && c.painted !== stats.pictures) { if (direct === c) direct = null; bring(c) } // it goes on with what lies there
    c.painted = stats.pictures; if (direct === c) { configure(c); c.where = 'screen'; return screen.getCurrentTexture().createView() }
    own(c); c.where = 'own'; c.texture.lastUse = stats.submits; return c.look
  }
  const host = {
    buffer_new(usage, size, data, bytes) {
      data >>>= 0; const flags = [GPUBufferUsage.VERTEX, GPUBufferUsage.INDEX, GPUBufferUsage.UNIFORM][usage], raw = device.createBuffer({ size: aligned(Math.max(size >>> 0, 4)), usage: flags | GPUBufferUsage.COPY_DST })
      const n = Math.min(size >>> 0, bytes >>> 0)
      if (n) { if (n % 4) { const p = new Uint8Array(aligned(n)); p.set(new Uint8Array(memory.buffer, data, n)); queue.writeBuffer(raw, 0, p) } else queue.writeBuffer(raw, 0, memory.buffer, data, n); stats.uploads += n }
      return keep({ raw, buffer: true })
    },
    buffer_write(h, offset, data, n) {
      data >>>= 0; n >>>= 0; if (!n) return; const { raw } = things[h]; stats.uploads += n; if (beltWrite(raw, offset >>> 0, data, n)) return; beltFirst()
      if (n % 4) { const p = new Uint8Array(aligned(n)); p.set(new Uint8Array(memory.buffer, data, n)); queue.writeBuffer(raw, offset >>> 0, p) } else queue.writeBuffer(raw, offset >>> 0, memory.buffer, data, n)
    },
    texture_new(width, height, format, kind, render, mips, layers, samples) {
      const f = FORMATS[format], dim = kind === 2 ? '3d' : '2d'
      return keep(textureOf({ size: [width, height, layers], format: f, dimension: dim, mipLevelCount: mips, sampleCount: samples, usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.COPY_SRC | (render ? GPUTextureUsage.RENDER_ATTACHMENT : 0) }))
    },
    texture_upload(h, data, bytes, mipLevel, z, x, y, w, hh) {
      const t = things[h]; data >>>= 0; w ||= Math.max(1, t.width >> mipLevel); hh ||= Math.max(1, t.height >> mipLevel)
      const block = t.format.includes('astc-') ? +t.format[5] : 1, bytesPerRow = block > 1 ? Math.ceil(w / block) * 16 : w * BPP[t.format], rowsPerImage = Math.ceil(hh / block), size = rowsPerImage * bytesPerRow
      if (size > bytes >>> 0) throw Error(`Upload of ${size} bytes from ${bytes} into ${t.format} ${t.width}x${t.height}`)
      // Writes go straight to the queue, ahead of passes not handed in yet: only a pass of this very picture that reads the old contents has to go first
      if (encoder && t.lastUse === stats.submits) submit()
      queue.writeTexture({ texture: t.raw, mipLevel, origin: [x, y, z] }, new Uint8Array(memory.buffer, data, size), { bytesPerRow, rowsPerImage }, [Math.ceil(w / block) * block, rowsPerImage * block, clearVolumes]); stats.uploads += size
    },
    texture_view(h, dimension, aspect, mip, mips, layer, layers) { const t = things[h]; t.views = (t.views ?? 0) + 1; return keep({ raw: t.raw.createView({ dimension: DIMENSIONS[dimension], aspect: ASPECTS[aspect], baseMipLevel: mip, mipLevelCount: mips || undefined, baseArrayLayer: layer, arrayLayerCount: layers || undefined }), texture: t }) },
    texture_copy(from, to, level, layer, sx, sy, dx, dy, width, height) { const a = things[from], b = things[to]; commands().copyTextureToTexture({ texture: a.raw, mipLevel: level, origin: [sx, sy, 0] }, { texture: b.raw, mipLevel: 0, origin: [dx, dy, layer] }, [width, height, 1]); a.lastUse = b.lastUse = stats.submits },
    sampler_new(min, mag, mip, u, v, compare, maxAnisotropy) { return keep(device.createSampler({ minFilter: FILTERS[min], magFilter: FILTERS[mag], mipmapFilter: FILTERS[mip], addressModeU: WRAPS[u], addressModeV: WRAPS[v], compare: COMPARES[compare], maxAnisotropy })) },
    layout_new(s, group, at, n) {
      words(); const slots = U32.subarray(at >>> 2, (at >>> 2) + n); return layoutById('S' + things[s].name + '|' + group + '|' + slots.join()).h
    },
    bind_new(layout, at, n) {
      words(); const entries = [], uses = []; let p = at >>> 2; const end = p + n
      for (; p < end; p += 5) { const kind = U32[p], binding = U32[p + 1], o = things[U32[p + 2]]; if (kind === 0) entries.push({ binding, resource: { buffer: o.raw, offset: U32[p + 3], size: U32[p + 4] || undefined } }); else if (kind === 1) { entries.push({ binding, resource: o.surface ? bring(o.surface).look : o.raw }); if (o.texture) uses.push(o.texture) } else entries.push({ binding, resource: o }) }
      stats.bindGroups++; const l = things[layout]; return keep({ raw: device.createBindGroup({ layout: l.raw, entries }), uses })
    },
    pipeline_layout(h, i) { const p = things[h]; if (!p.groups[i]) throw Error(p.label + ' has no group ' + i); return p.groups[i].h },
    pipeline_new(at, n) {
      words(); let p = at >>> 2; const next = () => U32[p++], part = () => F32[p++], text = () => { let s = ''; for (let k = next(); k > 0; k--) s += String.fromCharCode(next()); return s }
      const vs = things[next()], ve = text(), fsH = next(), fe = text(), fs = things[fsH] ?? vs, buffers = []
      for (let k = next(); k > 0; k--) { const arrayStride = next(), stepMode = next() ? 'instance' : 'vertex', attributes = []; for (let j = next(); j > 0; j--) attributes.push({ format: VERTICES[next()], shaderLocation: next(), offset: next() }); buffers.push({ arrayStride, stepMode, attributes }) }
      const gn = next(), groups = []; for (let k = 1; k < gn; k++) groups.push(things[next()])
      const targets = []; for (let k = next(); k > 0; k--) { const format = FORMATS[next()], writeMask = next(), t = { format, writeMask }; if (next()) { const c = { srcFactor: FACTORS[next()], dstFactor: FACTORS[next()], operation: BLENDS[next()] }, a = { srcFactor: FACTORS[next()], dstFactor: FACTORS[next()], operation: BLENDS[next()] }; t.blend = { color: c, alpha: a } } targets.push(t) }
      let depthStencil; if (next()) { const format = FORMATS[next()], depthCompare = COMPARES[next()], depthWriteEnabled = !!next(), depthBias = next() | 0, depthBiasSlopeScale = part(); part(); depthStencil = { format, depthCompare, depthWriteEnabled, depthBias, depthBiasSlopeScale } }
      const cullMode = ['none', 'front', 'back'][next()], frontFace = next() ? 'cw' : 'ccw', topology = TOPOLOGIES[next()], count = next()
      const stage = fsH || targets.length, mine = gn ? groups : ownLayouts(vs, ve, stage ? fs : null, fe), recipe = [vs.name, ve, stage ? fs.name : null, stage ? fe : '', mine.map((g) => g.id), buffers, targets, depthStencil ?? null, { topology, cullMode, frontFace }, count]
      const e = compile(recipe, true); let p2 = programs.get(e); if (p2) return p2.h; stats.pipelines++
      p2 = { entry: e, groups: mine, label: e.label, get raw() { return e.raw }, format: targets[0]?.format, screen: null, onScreen() { return (this.screen ??= compile([...recipe.slice(0, 6), [{ ...targets[0], format: screenFormat }], ...recipe.slice(7)], true)) } }
      p2.h = keep(p2); programs.set(e, p2); if (screenFormat !== 'rgba8unorm' && targets.length === 1 && targets[0].format === 'rgba8unorm' && screenPrograms.has(fs.name)) p2.onScreen(); return p2.h
    },
    pass_begin(at) {
      words(); let p = at >>> 2; const colorAttachments = []; let surface = false
      for (let k = U32[p++]; k > 0; k--, p += 8) {
        const v = things[U32[p]] ?? { surface: lastCanvas }, w = U32[p + 1] ? things[U32[p + 1]] : null; let view = v.raw, into = w?.raw
        if (v.surface) { view = canvasView(v.surface, U32[p + 2] === 1); surface = true } if (w?.surface) { into = canvasView(w.surface, false); surface = true }
        colorAttachments.push({ view, resolveTarget: into, loadOp: LOADS[U32[p + 2]], storeOp: U32[p + 3] ? 'discard' : 'store', clearValue: [F32[p + 4], F32[p + 5], F32[p + 6], F32[p + 7]] }); if (v.texture) v.texture.lastUse = stats.submits
      }
      let depthStencilAttachment; if (U32[p++]) { const v = things[U32[p]], l = U32[p + 1]; depthStencilAttachment = { view: v.raw, depthLoadOp: LOADS[l], depthStoreOp: U32[p + 2] ? 'discard' : 'store', depthClearValue: F32[p + 3] }; if (v.texture) v.texture.lastUse = stats.submits }
      target = { colorAttachments, depthStencilAttachment, surface }
    },
    pass_run(at, n) {
      words(); const u = U32, f = F32, { surface } = target, pass = commands().beginRenderPass(clock && clock.n + 2 <= ROOM ? { ...target, timestampWrites: { querySet: clock.set, beginningOfPassWriteIndex: clock.n++, endOfPassWriteIndex: clock.n++ } } : target), now = stats.submits; stats.passes++; let p = at >>> 2, late = null, now__ = null; const end = p + n; heldGroup.fill(0)
      while (p < end) switch (u[p]) {
        case 1: { const q = things[u[p + 1]], e = surface && q.format !== screenFormat ? q.onScreen() : q.entry; now__ = e; if (e.raw) { pass.setPipeline(e.raw); late = null } else late = e; p += 2; break }
        case 2: { const g = things[u[p + 2]], k = u[p + 3], l = g.uses, slot = u[p + 1]; // a third of these change nothing: the same materials for the next piece
          if (heldGroup[slot] === u[p + 2] && heldCount[slot] === k) { let i = 0; while (i < k && heldAt[slot * 16 + i] === u[p + 4 + i]) i++; if (i === k) { p += 4 + k; break } } heldGroup[slot] = u[p + 2]; heldCount[slot] = k; for (let i = 0; i < k; i++) heldAt[slot * 16 + i] = u[p + 4 + i]
          for (let i = 0; i < l.length; i++) l[i].lastUse = now; if (k) { for (let i = 0; i < k; i++) offsets[i] = u[p + 4 + i]; pass.setBindGroup(u[p + 1], g.raw, offsets, 0, k) } else pass.setBindGroup(u[p + 1], g.raw); p += 4 + k; break }
        case 3: pass.setVertexBuffer(u[p + 1], things[u[p + 2]].raw); p += 3; break
        case 4: pass.setIndexBuffer(things[u[p + 1]].raw, u[p + 2] ? 'uint32' : 'uint16'); p += 3; break
        case 5: pass.setViewport(f[p + 1], f[p + 2], f[p + 3], f[p + 4], 0, 1); p += 5; break
        case 6: pass.setScissorRect(u[p + 1], u[p + 2], u[p + 3], u[p + 4]); p += 5; break
        case 7: if (late) { if (patient || (late.known && (gentle || now_() < grace))) { if (!late.wanted) hurry(late); p += 5; stats.skipped++; break } pass.setPipeline(late.obtain()); late = null } pass.draw(u[p + 1], u[p + 2], u[p + 3], u[p + 4]); now__.drawn++; stats.draws++; p += 5; break
        case 8: if (late) { if (patient || (late.known && (gentle || now_() < grace))) { if (!late.wanted) hurry(late); p += 6; stats.skipped++; break } pass.setPipeline(late.obtain()); late = null } pass.drawIndexed(u[p + 1], u[p + 2], u[p + 3], u[p + 4] | 0, u[p + 5]); now__.drawn++; stats.draws++; p += 6; break
        case 9: pass.setBlendConstant([f[p + 1], f[p + 2], f[p + 3], f[p + 4]]); p += 5; break
        case 10: pass.setStencilReference(u[p + 1]); p += 2; break
        default: throw Error('Unknown word in a pass: ' + u[p])
      }
      pass.end(); target = null
    },
    segment() {}, counter() {}, mark() {}, // names and numbers of a game's own (modules/profiler/segment.hyb). Only the profiler listens
    canvas_new(width, height) { return keep(lastCanvas = { screen: true, width, height, fresh: true, where: '', painted: -1 }) },
    canvas_view(h) { const c = things[h]; return (c.view ??= keep({ surface: c, shared: true })) },
    canvas_image(h) { return h },
    canvas_resize(h, width, height) { const c = things[h]; if (c.width !== width || c.height !== height) { c.width = width; c.height = height; c.fresh = true; c.where = '' } },
    feature(k) { const l = device.limits; return k === 21 ? +(screenFormat === 'bgra8unorm') : k === 3 ? +device.features.has('texture-compression-astc') : k === 4 || k === 20 ? 1 : k === 5 ? 0 : k === 10 ? l.maxTextureDimension2D : k === 11 ? l.maxTextureDimension3D : k === 12 ? l.maxColorAttachments : k === 13 ? l.maxUniformBufferBindingSize : k === 14 ? l.maxSamplersPerShaderStage : k === 15 ? l.minUniformBufferOffsetAlignment : 0 },
  }
  const blankOf = (width, height) => textureOf({ size: [width, height, 1], format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.COPY_SRC | GPUTextureUsage.RENDER_ATTACHMENT }), fill = (t, bitmap) => queue.copyExternalImageToTexture({ source: bitmap }, { texture: t.raw, premultipliedAlpha: true }, [bitmap.width, bitmap.height])
  function image(bitmap) { const t = textureOf({ size: [bitmap.width, bitmap.height, 1], format: 'rgba8unorm', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.COPY_SRC | GPUTextureUsage.RENDER_ATTACHMENT }); queue.copyExternalImageToTexture({ source: bitmap }, { texture: t.raw, premultipliedAlpha: true }, [bitmap.width, bitmap.height]); return t }
  // a picture that was painted anew: programs that look at it see the new one from now on
  function renewed(b) { if (!b.texture) return; if (b.renew) { b.renew = false; b.texture.raw.destroy(); b.texture = image(b.bitmap); return } if (encoder && b.texture.lastUse === stats.submits) submit(); queue.copyExternalImageToTexture({ source: b.bitmap }, { texture: b.texture.raw, premultipliedAlpha: true }, [b.width, b.height]) }
  // numbers of the page's own side for a buffer of the card, on the same way as the game's
  function put(raw, to, a, n = a.length) { const bytes = new Uint8Array(a.buffer, a.byteOffset, n * a.BYTES_PER_ELEMENT); if (!beltPut(raw, to, bytes)) { beltFirst(); queue.writeBuffer(raw, to, bytes) } }
  return { put, commands, queue, format: screenFormat, renewed, beltFirst, host, stats, show, arm, prepare, get patient() { return patient }, get building() { return compiling }, get flying() { return flying }, recipes: () => [...compiled.values()].filter((e) => e.used || e.drawn).map((e) => ({ r: JSON.parse(e.key), drawn: e.drawn, label: e.label, size: sizeOf(JSON.parse(e.key)) })), shader, submit, endPicture, times: clock?.list, image, blank: blankOf, fill, device }
}
