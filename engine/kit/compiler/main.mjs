#!/usr/bin/env node
// HyBlood scripts -> a Blood package:   node main.mjs <folder with main.hyb> <out package> [checked=1] [probe=1] [entry=entry-snow.hyb] [doors=sound_] [name=snow]
import { readFileSync, writeFileSync, mkdirSync, readdirSync, rmSync, existsSync, copyFileSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parse } from './parse.mjs'
import { Compiler } from './compile.mjs'
import { ADR, T, isRef, setWide } from './types.mjs'
// which Blood builds the game: one line for all games in engine/toolchain/VERSION; BLOOD_PIN=0.0.27 for a trial. `blood` starts the version its package names
const BLOOD = process.env.BLOOD_PIN || ((d) => readFileSync(join(d, '../../toolchain/VERSION'), 'utf8').trim())(dirname(fileURLToPath(import.meta.url)))
setWide(process.argv.includes('wide=1')) // the apps have addresses of 64 bits

const here = dirname(fileURLToPath(import.meta.url)), [, , from, to, ...rest] = process.argv, o = Object.fromEntries(rest.map((a) => a.split('=')))
const NAME = o.name ?? 'world', t0 = Date.now(), say = (w) => console.log(`${((Date.now() - t0) / 1000).toFixed(1)} s  ${w}`)
const runtime = readdirSync(join(here, 'blood')).filter((f) => f.endsWith('.blood') && f !== (process.argv.includes('wide=1') ? 'adr32.blood' : 'adr64.blood')), taken = [], takenG = [], takenConsts = []; taken.push('main', 'adr')
for (const f of runtime) for (const m of readFileSync(join(here, 'blood', f), 'utf8').matchAll(/^(?:pub |priv )?fn ([a-z_]\w*)\(/gm)) taken.push(m[1])
for (const f of runtime) { const s = readFileSync(join(here, 'blood', f), 'utf8'); for (const m of s.matchAll(/fn G\.(\w+)\(/g)) takenG.push(m[1]); for (const m of s.matchAll(/^(?:pub |priv )?const (\w+)/gm)) takenConsts.push(m[1]) }
const FINAL = ['GPUBuffer', 'GPUTexture', 'GPUTextureView', 'GPUBindGroup', 'Path', 'Text', 'Image', 'AudioSound'] // things of the host that are given back when nobody holds them
const cc = new Compiler({ finals: new Set(FINAL), checked: o.checked === '1', taken, takenG, takenConsts, strict: o.strict === '1' })
const read = (p) => readFileSync(p, 'utf8'), lib = (f) => read(join(here, 'lib', f)), game = (f) => read(join(from, f))
const add = (text, file, more) => cc.add(parse(text, file), { module: file, ...more })

add(lib('prelude.hyb'), 'prelude')
add(game('core.hyb'), 'core')
if (existsSync(join(from, 'twinmath.hyb'))) add(game('twinmath.hyb'), 'twinmath')
if (existsSync(join(from, 'rets.hyb'))) add(game('rets.hyb'), 'rets')
add(lib('host.hyb'), 'host')
if (existsSync(join(from, 'copies.hyb'))) add(game('copies.hyb'), 'copies')
const CITY = o.game === 'city' // a game with a sound engine of its own for everything it plays
const HAS = existsSync(join(from, 'Sound.hyb')) // the probed copy of a game is silent and has none
if (CITY && !HAS) { add(lib('player.hyb'), 'player'); add(lib('quiet.hyb'), 'quiet'); add(lib('city.hyb'), 'city') }
else add(lib('player.hyb'), 'player')
if (!CITY && existsSync(join(from, 'Sound.hyb'))) {
  let s = game('Sound.hyb'); const once = (a, b) => { if (s.split(a).length !== 2) throw new Error('Sound.hyb: ' + a); s = s.replace(a, () => b) }
  once('knobs: Snapshot<StaticArray<f32>> = Snapshot.create<StaticArray<f32>>(256);', 'knobs: Knobs = new Knobs();')
  once('Audio.start(() => new SoundEngine(), s)', 'soundStart(s.seed)')
  add(lib('sound.hyb'), 'sound'); add(s, 'Sound'); add(read(join(here, 'entry-sound.hyb')), 'entry_sound')
}
if (o.probe === '1') add(lib('probe.hyb'), 'probe')
// A function and a variable of the same name (the readers of the data file): a call without `!` always means the function
function oneName(src) {
  const vars = new Set([...src.matchAll(/^(?:export )?let (\w+)/gm)].map((m) => m[1])), twice = [...src.matchAll(/^(?:export )?function (\w+)\(/gm)].map((m) => m[1]).filter((n) => vars.has(n)); if (!twice.length) return src
  const set = new Set(twice); say(twice.length + ' functions share their name with a variable'); return src.replace(/(?<![.\w$])(\w+)\(/g, (all, n) => (set.has(n) ? n + '$f(' : all))
}
for (const f of read(join(from, 'MODULES')).split(/\s+/).filter(Boolean)) add(oneName(game(f + '.hyb')), f, { game: true }) // small files, in this order
if (cc.errors.length) { console.log(cc.errors.join('\n')); process.exit(1) }
say(`${cc.global.size} names read`)

// doors: functions with @entry
const doors = []; for (const f of cc.files) for (const d of f.names.values()) if (d.k === 'func' && d.node.dec?.entry && (!o.doors || d.node.dec.entry[0].startsWith(o.doors))) doors.push(d) // doors=sound_ : a small module of its own for the audio thread
const files = cc.run(doors.map((d) => d.name))
say(`${cc.funcs.size} functions, ${cc.classes.length} kinds, ${cc.envs.length} closures, ${cc.globals.length} globals, ${cc.texts.size} texts`)
if (cc.errors.length) {
  const by = new Map(); for (const e of cc.errors) { const k = e.replace(/^[^:]*(:\w*)?: /, '').replace(/\b\w+:\d+: /, '').replace(/[\w.<>]+/g, (w) => (/\d|_/.test(w) ? '#' : w)).slice(0, 90); (by.get(k) ?? by.set(k, []).get(k)).push(e) }
  console.log(`${cc.errors.length} REFUSED`); for (const [, l] of [...by].sort((a, b) => b[1].length - a[1].length).slice(0, +(o.show ?? 40))) console.log(`${l.length}  ${l[0].slice(0, 260)}`)
  if (o.go !== '1') process.exit(1)
}

// the host as Blood sees it
const natives = [...cc.funcs.values()].filter((f) => f.native?.[0] === 'host').sort((a, b) => (a.name < b.name ? -1 : 1)), raw = (t, n) => (n.type?.name === 'usize' ? 'std.ffi.CSize' : isRef(t) ? 'std.ffi.CSize' : t === T.bool ? 'u32' : t.bt)
let host = `namespace game\n\n// Everything the engine asks of the machine it runs on. On the website JavaScript answers, on the iPhone Metal, on Android Vulkan.\n\npub extern service Host {\n    fn memory(bytes: u64) -> u64 = "ubh_memory";\n    fn give_back(at: u64, bytes: u64) = "ubh_give_back";\n    fn fault(kind: u32, a: u64, b: u64) = "ubh_fault";\n    fn release(kind: u32, h: u32) = "ubh_release";\n    fn say_(at: std.ffi.CSize, n: u32) = "ubh_say";\n    fn clock() -> f64 = "ubh_clock";\n    fn time() -> f64 = "ubh_time";\n    fn seed() -> f64 = "ubh_seed";\n`
for (const f of natives) host += `    fn ${f.name}(${f.node.params.map((p, i) => `${p.name.toLowerCase()}: ${raw(f.params[i], p)}`).join(', ')})${f.ret === T.void ? '' : ' -> ' + raw(f.ret, { type: f.node.ret })} = "ubh_${f.name}";\n`
host += '}\n@inline(always)\npub fn adr(p: u64) -> std.ffi.CSize { std.ffi.CSize.from_u64(p) }\n'
let door = `namespace game\n\n// The doors: what the page or the app calls. ${NAME}_new comes first and gives the game that all others want.\n\n@export("${NAME}_new")\npub fn door__new() -> u64 {\n    provide { std.Unsafe, Host } {\n        let g: G = new_game()\n        start__(g)\n        up(g.p)\n    }\n}\n@export("${NAME}_tidy")\npub fn door__tidy(g: u64, may_collect: u32) {\n    provide { std.Unsafe, Host } { G { p: down(g) }.tidy(may_collect != 0u32) }\n}\n@export("${NAME}_heap")\npub fn door__heap(g: u64, k: u32) -> f64 {\n    provide { std.Unsafe, Host } { G { p: down(g) }.heap(k) }\n}\n`
for (const d of doors) { const f = cc.inst(d, []), b = f.ret === T.bool; door += `@export("${NAME}_${d.node.dec.entry[0]}")\npub fn door__${d.node.dec.entry[0]}(g: u64${f.params.map((t, i) => `, a${i}: ${t === T.bool ? 'u32' : t.bt}`).join('')})${f.ret === T.void ? '' : ` -> ${b ? 'u32' : f.ret.bt}`} {\n    provide { std.Unsafe, Host } { ${b ? 'flag(' : ''}${f.name}(G { p: down(g) }${f.params.map((t, i) => `, a${i}${t === T.bool ? ' != 0u32' : ''}`).join('')})${b ? ')' : ''} }\n}\n` }
door += '\npub fn main() -> u8 { 0 }\n'
// which kinds must tell the host when they go: things of the graphics card
const last = new Map(); let n = 1; for (const k of FINAL) { const c = cc.classes.find((q) => q.d.name === k && q.d.file.file === 'host'); if (c) last.set(c, [n, cc.layout(c).get('h').off]); n++ }
const kinds = +/KINDS: u32 = (\d+)/.exec(files.get('globals'))[1], words = Array(kinds).fill(0), ats = Array(kinds).fill(0); for (const [c, [k, at]] of last) { words[c.id + 7] = k; ats[c.id + 7] = at }
files.set('globals', files.get('globals') + `// things the host has to let go of when their object is no longer used\npub const LAST_WORDS: [u8; ${kinds}] = [${words.join(', ')}]\npub const LAST_AT: [u16; ${kinds}] = [${ats.join(', ')}]\npub const CHECKED: bool = ${o.checked === '1'}\n`)
files.set('host', host); files.set('doors', door)
files.set('kinds', files.get('kinds').replace(/= NaN$/gm, '= 4294967295')) // a kind of the host this small game never makes

mkdirSync(join(to, 'src'), { recursive: true }); for (const f of readdirSync(join(to, 'src'))) if (f.endsWith('.blood')) rmSync(join(to, 'src', f))
let bytes = 0, lines = 0; for (const [f, s] of files) { writeFileSync(join(to, 'src', f + '.blood'), s); bytes += s.length; lines += s.split('\n').length }
for (const f of runtime) writeFileSync(join(to, 'src', 'rt_' + f), readFileSync(join(here, 'blood', f), 'utf8').replace(/\bAdr\b/g, ADR.bt).replace(/\bADR0\b/g, ADR.zero)); copyFileSync(join(here, 'blood', 'bridge.c'), join(to, 'bridge.c'))
writeFileSync(join(to, 'package.blood'), `Package {\n    name: "game"\n    toolchain: "${BLOOD}"\n    entry: "game.main"\n    caps: [.Stdio, .Env]\n    ffi: Ffi {\n        symbols: ["ubh_*", "${NAME}_*"]\n        common: Link {\n            c_sources: ["bridge.c"]\n            c_flags: ["-std=c11", "-O2", "-Wall", "-Wextra"]\n        }\n    }\n}\n`)
say(`written: ${files.size + runtime.length} files, ${lines} lines, ${(bytes / 1e6).toFixed(2)} MB`)
