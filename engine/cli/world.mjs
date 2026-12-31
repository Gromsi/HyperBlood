// world.mjs : what the command line and the server for AI agents share: which folder is a world, what a build needs, building, serving. No dependencies
import { spawn, spawnSync } from 'node:child_process'; import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'; import { basename, dirname, join, resolve, sep } from 'node:path'; import { fileURLToPath } from 'node:url'; import { homedir } from 'node:os'; import { createServer } from 'node:net'
export const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..'), KIT = join(ROOT, 'engine/kit'), read = (f) => readFileSync(f, 'utf8'), VERSION = read(join(ROOT, 'engine/VERSION')).trim(), BLOOD = read(join(ROOT, 'engine/toolchain/VERSION')).trim()
/// a fault somebody can do something about: what is wrong, and what to do instead
export class Wrong extends Error {}
export const wait = (ms) => new Promise((r) => setTimeout(r, ms))
export const isFree = (port) => new Promise((r) => { const s = createServer().once('error', () => r(false)).listen(port, '127.0.0.1', () => s.close(() => r(true))) })
export const freePort = () => new Promise((r) => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)) }) })
const run = (cmd, a) => { const r = spawnSync(cmd, a, { encoding: 'utf8' }); return r.status === 0 ? (r.stdout + r.stderr).trim() : null }
export const chrome = () => [process.env.CHROME, '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', join(homedir(), 'Applications/Google Chrome.app/Contents/MacOS/Google Chrome')].find((f) => f && existsSync(f))

/// the world somebody means: a folder with MODULES in it
export function world(folder) { const p = resolve(String(folder || '.').replace(/^~(?=\/|$)/, homedir())); if (!existsSync(join(p, 'MODULES'))) throw new Wrong(`${p} is no HyperBlood world (it has no file MODULES). Make one with: hyperblood new my-world`); return { at: p, name: basename(p), env: { ...process.env, HYPERBLOOD_SCENES: dirname(p) } } }
export function newWorld(folder) {
  const to = resolve(String(folder ?? '').replace(/^~(?=\/|$)/, homedir())); if (!folder) throw new Wrong('A name, please: hyperblood new my-world'); if (!/^[a-z][a-z0-9-]*$/.test(basename(to))) throw new Wrong('The name: small letters, digits and -, beginning with a letter.')
  if (existsSync(to)) throw new Wrong(to + ' is there already.'); if ((to + sep).startsWith(join(ROOT, 'engine') + sep)) throw new Wrong('Not inside the engine, please.'); mkdirSync(dirname(to), { recursive: true }); cpSync(join(ROOT, 'starter'), to, { recursive: true }); return to
}
/// what is there and what is missing: [name, there, words, needed]
export function doctor() {
  const l = [], add = (name, ok, good, bad, must = true) => l.push([name, ok, ok ? good : bad, must])
  add('Mac', process.platform === 'darwin' && process.arch === 'arm64', 'Apple silicon', `this is ${process.platform} ${process.arch}. HyperBlood was only tried on Macs with Apple silicon`)
  add('Node', Number(process.versions.node.split('.')[0]) >= 22, process.versions.node, process.versions.node + ' is too old: 22 or newer, https://nodejs.org')
  const clang = '/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang'; add('Xcode', !!run(clang, ['--print-targets'])?.includes('wasm32'), 'its clang can build for the web', 'install Xcode from the App Store and open it once (its clang builds the web module)')
  const ld = run(join(ROOT, 'engine/toolchain/wasm-ld'), ['--version']); add('wasm-ld', !!ld, ld?.split('\n')[0], 'no linker for the web: brew install lld')
  const b = run(join(homedir(), `.blood/toolchains/v${BLOOD}/blood`), ['--version']); add('Blood ' + BLOOD, !!b, b, 'not installed: ./hyperblood setup')
  add('Chrome', !!chrome(), 'found', 'not found, only pictures, keys and measurements need it (to play, any browser with WebGPU is fine)', false); return l
}
export const missing = () => doctor().filter(([, ok, , must]) => must && !ok).map(([n, , t]) => `${n}: ${t}`)

/// when the youngest file of a world was changed
export const newest = (d) => Math.max(...readdirSync(d, { withFileTypes: true }).filter((f) => f.name !== '.build' && f.name !== '.DS_Store').map((f) => f.isDirectory() ? newest(join(d, f.name)) : statSync(join(d, f.name)).mtimeMs), 0)
const wasm = (p, kind) => join(p.at, '.build', kind, 'demo.wasm'), whole = (p, kind) => existsSync(wasm(p, kind)) && existsSync(join(p.at, '.build', kind, 'game.json'))
/// '3' (fast), 'dev' or undefined: the build that was made last
export const built = (p) => ['3', 'dev'].filter((k) => whole(p, k)).sort((a, b) => statSync(wasm(p, b)).mtimeMs - statSync(wasm(p, a)).mtimeMs)[0]
export const fresh = (p, kind = built(p)) => !!kind && whole(p, kind) && newest(p.at) <= statSync(wasm(p, kind)).mtimeMs
export const megabytes = (p) => statSync(wasm(p, built(p))).size / 1e6
const kids = new Set(), stopAll = () => { for (const k of kids) try { process.kill(-k.pid, 'SIGTERM') } catch {} }; process.on('exit', stopAll)
const alive = (pid) => { try { process.kill(pid, 0); return true } catch (e) { return e.code === 'EPERM' } }
/// builds a world: { ok, text, seconds }. `play` in one window and an AI in another may want the same build: the second one waits for the first
export async function build(p, kind = '3') {
  const t = Date.now(), dir = join(p.at, '.build'), busy = join(dir, 'busy'); mkdirSync(dir, { recursive: true }); let waited = false
  for (;;) { try { writeFileSync(busy, String(process.pid), { flag: 'wx' }); break } catch (e) { if (e.code !== 'EEXIST') throw e; let who = 0; try { who = Number(read(busy)) } catch {} if (who && !alive(who)) { rmSync(busy, { force: true }); continue } if (Date.now() - t > 600000) throw new Wrong(`Somebody has been building ${p.name} for ten minutes. If nobody is, delete ${busy}`); waited = true; await wait(300) } }
  try {
    if (waited && fresh(p, kind)) return { ok: true, text: '', seconds: (Date.now() - t) / 1000 }
    return await new Promise((done) => { const k = spawn(join(KIT, 'build.sh'), [p.name, kind], { env: p.env, stdio: ['ignore', 'pipe', 'pipe'], detached: true }); kids.add(k); let text = ''; const hear = (b) => { text += b }; k.stdout.on('data', hear); k.stderr.on('data', hear); const end = (code) => { kids.delete(k); done({ ok: code === 0, text: text.trim(), seconds: (Date.now() - t) / 1000 }) }; k.on('error', (e) => { text += e.message; end(1) }); k.on('close', end) })
  } finally { rmSync(busy, { force: true }) }
}
/// why a build stopped, in words
export const whyNot = (r) => { const m = missing(); return m.length ? 'The build stopped, something it needs is missing:\n' + m.join('\n') : 'The build stopped. The lines above say where: file, then line. Mend the first one, the others often come from it.' }
/// the page of a world on this computer. It ends together with whoever asked for it
export async function serve(p, port, loud) {
  const kid = spawn(process.execPath, [join(KIT, 'serve.mjs'), p.name, String(port), built(p)], { env: { ...p.env, TIED: '1' }, stdio: ['ignore', 'ignore', loud ? 'inherit' : 'ignore'] }), end = () => kid.kill(); process.on('exit', end); kid.on('exit', () => process.off('exit', end))
  for (let k = 0; k < 150; k++) { if (await fetch(`http://127.0.0.1:${port}/`).then((r) => r.ok, () => false)) return kid; await wait(100) } kid.kill(); throw new Wrong('The page did not start.')
}
/// what the scripts say about themselves: words for ?test= and the numbers behind state(k)
export function facts(p) {
  const src = readdirSync(join(p.at, 'src')).filter((f) => f.endsWith('.hyb')).sort(), words = new Map(), numbers = new Map()
  for (const f of src) for (const m of read(join(p.at, 'src', f)).matchAll(/\btold\("([\w-]+)",\s*([^()]*?)\)/g)) if (!words.has(m[1])) words.set(m[1], m[2].trim())
  const main = src.includes('main.hyb') ? read(join(p.at, 'src/main.hyb')) : '', at = main.search(/\bstate\(k\b/); if (at >= 0) for (const m of main.slice(at, at + 4000).matchAll(/k == (\d+)\)\s*return\s+([^;]+);/g)) if (+m[1] > 1) numbers.set(+m[1], m[2].replace(/this\.|<f64>/g, '').trim().slice(0, 40))
  return { scripts: src, programs: existsSync(join(p.at, 'shaders')) ? readdirSync(join(p.at, 'shaders')).filter((f) => f.endsWith('.wgsl')).sort() : [], words, numbers }
}
