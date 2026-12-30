// hyperblood <command> : doctor, setup, new, build, play, look
import { spawn, spawnSync } from 'node:child_process'; import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, readdirSync, writeFileSync } from 'node:fs'; import { basename, dirname, join, resolve } from 'node:path'; import { fileURLToPath } from 'node:url'; import { homedir, tmpdir } from 'node:os'; import { createServer } from 'node:net'
const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '../..'), KIT = join(ROOT, 'engine/kit'), VERSION = readFileSync(join(ROOT, 'engine/VERSION'), 'utf8').trim(), BLOOD = readFileSync(join(ROOT, 'engine/toolchain/VERSION'), 'utf8').trim(), [, , command = 'help', ...args] = process.argv
const o = Object.fromEntries(args.filter((a) => a.includes('=')).map((a) => [a.slice(0, a.indexOf('=')), a.slice(a.indexOf('=') + 1)])), names = args.filter((a) => !a.includes('='))
const say = (...a) => console.log(...a), stop = (text, code = 1) => { console.error(text); process.exit(code) }
/// the project somebody means: a folder with MODULES in it
const project = () => { const p = resolve(names[0] ?? '.'); if (!existsSync(join(p, 'MODULES'))) stop(`${p} is no HyperBlood project (it has no file MODULES). Make one with: hyperblood new my-world`); return { at: p, name: basename(p), env: { ...process.env, HYPERBLOOD_SCENES: dirname(p) } } }
const run = (cmd, a) => { const r = spawnSync(cmd, a, { encoding: 'utf8' }); return r.status === 0 ? (r.stdout + r.stderr).trim() : null }
export const chrome = () => [process.env.CHROME, '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', join(homedir(), 'Applications/Google Chrome.app/Contents/MacOS/Google Chrome')].find((f) => f && existsSync(f))
const isFree = (port) => new Promise((r) => { const s = createServer().once('error', () => r(false)).listen(port, '127.0.0.1', () => s.close(() => r(true))) })
const freePort = () => new Promise((r) => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)) }) }), wait = (ms) => new Promise((r) => setTimeout(r, ms))
/// quiet: says nothing, gives back only what is missing
function doctor(quiet) {
  const l = [], add = (name, ok, good, bad, must = true) => l.push([name, ok, ok ? good : bad, must])
  add('Mac', process.platform === 'darwin' && process.arch === 'arm64', 'Apple silicon', `this is ${process.platform} ${process.arch}. HyperBlood was only tried on Macs with Apple silicon`)
  add('Node', Number(process.versions.node.split('.')[0]) >= 22, process.versions.node, process.versions.node + ' is too old: 22 or newer, https://nodejs.org')
  const clang = '/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang'; add('Xcode', !!run(clang, ['--print-targets'])?.includes('wasm32'), 'its clang can build for the web', 'install Xcode from the App Store and open it once (its clang builds the web module)')
  const ld = run(join(ROOT, 'engine/toolchain/wasm-ld'), ['--version']); add('wasm-ld', !!ld, ld?.split('\n')[0], 'no linker for the web: brew install lld')
  const b = run(join(homedir(), `.blood/toolchains/v${BLOOD}/blood`), ['--version']); add('Blood ' + BLOOD, !!b, b, 'not installed: ./hyperblood setup')
  add('Chrome', !!chrome(), 'found', 'not found, only `look` needs it (to play, any browser with WebGPU is fine)', false)
  if (quiet) return l.filter(([, ok, , must]) => must && !ok).map(([n, , t]) => `${n}: ${t}`)
  for (const [n, ok, t, must] of l) say(`${ok ? 'ok     ' : must ? 'MISSING' : 'extra  '} ${n.padEnd(13)} ${t}`); const bad = l.some(([, ok, , must]) => must && !ok); say(bad ? '\nSomething is missing, see above.' : '\nEverything is there. Next: ./hyperblood new my-world'); return !bad
}
/// builds a project and says in one line how it went
function build(p, kind = '3', soft = false) { const t = Date.now(), r = spawnSync(join(KIT, 'build.sh'), [p.name, kind], { env: p.env, encoding: 'utf8' }); const text = (r.stdout + r.stderr).trim(); if (o.verbose || r.status !== 0) say(text); if (r.status !== 0) { if (soft) { say('Not built. Mend the first line above and save again.'); return false } const m = doctor(true); stop('\n' + (m.length ? 'The build stopped, something it needs is missing:\n' + m.join('\n') : 'The build stopped. The lines above say where: file, then line.')) } say(`built ${p.name} in ${((Date.now() - t) / 1000).toFixed(0)} s`); return true }
const built = (p) => ['3', 'dev'].map((k) => [k, join(p.at, '.build', k, 'game.json')]).filter(([, f]) => existsSync(f)).sort((a, b) => statSync(b[1]).mtimeMs - statSync(a[1]).mtimeMs)[0]?.[0]
const newest = (d) => Math.max(...readdirSync(d, { withFileTypes: true }).filter((f) => f.name !== '.build').map((f) => f.isDirectory() ? newest(join(d, f.name)) : statSync(join(d, f.name)).mtimeMs), 0)
const ready = (p) => { const k = built(p); if (!k || newest(p.at) > statSync(join(p.at, '.build', k, 'demo.wasm')).mtimeMs) build(p, k ?? '3'); return built(p) }
const serve = async (p, port, quiet) => { const kid = spawn(process.execPath, [join(KIT, 'serve.mjs'), p.name, String(port), built(p)], { env: { ...p.env, TIED: '1' }, stdio: ['ignore', 'ignore', quiet ? 'ignore' : 'inherit'] }); for (let k = 0; k < 80; k++) { if (await fetch(`http://127.0.0.1:${port}/`).then(() => 1, () => 0)) return kid; await wait(100) } kid.kill(); stop('The page did not start.') }
/// a picture of the scene, taken in a Chrome without window and sound
async function look() {
  const p = project(), exe = chrome(); if (!exe) stop('`look` needs Google Chrome. Set CHROME=/path/to/it if it lies somewhere else'); ready(p); const port = await freePort(), debug = await freePort(), kid = await serve(p, port, true), dir = mkdtempSync(join(tmpdir(), 'hyperblood-chrome-')) // a profile of its own for each picture
  const b = spawn(exe, ['--headless=new', `--remote-debugging-port=${debug}`, `--user-data-dir=${dir}`, '--no-first-run', '--no-default-browser-check', '--mute-audio', '--enable-gpu', '--use-angle=metal', '--enable-unsafe-webgpu', '--hide-scrollbars', `--window-size=${(o.size ?? '1600x900').replace('x', ',')}`, 'about:blank'], { stdio: 'ignore' }); const end = (text, code) => { b.kill('SIGKILL'); kid.kill(); try { rmSync(dir, { recursive: true, force: true, maxRetries: 5, retryDelay: 100 }) } catch {} text && (code ? console.error(text) : say(text)); process.exit(code) }; setTimeout(() => end('No picture after 90 s.', 2), 90000); for (const k of ['uncaughtException', 'unhandledRejection', 'SIGINT', 'SIGTERM']) process.on(k, (e) => end(String(e?.stack ?? 'stopped'), 1)) // never leave a Chrome behind
  let tab; for (let k = 0; k < 100 && !tab; k++) { tab = await fetch(`http://127.0.0.1:${debug}/json`).then((r) => r.json()).then((l) => l.find((x) => x.type === 'page'), () => null); if (!tab) await wait(100) } if (!tab) end('Chrome did not start.', 2)
  const ws = new WebSocket(tab.webSocketDebuggerUrl), open = new Map(), errors = []; let id = 0; await new Promise((r) => { ws.onopen = r }); ws.onmessage = (e) => { const m = JSON.parse(e.data); if (m.id) { open.get(m.id)?.(m); open.delete(m.id) } else if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text); else if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') errors.push(m.params.args.map((a) => a.value ?? a.description ?? '').join(' ')) }
  const ask = (method, params = {}) => new Promise((r) => { const n = ++id; open.set(n, r); ws.send(JSON.stringify({ id: n, method, params })) }), value = async (expression) => (await ask('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true })).result?.result?.value
  const [w, h] = (o.size ?? '1600x900').split('x').map(Number); await ask('Runtime.enable'); await ask('Page.enable'); await ask('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false }); await ask('Page.navigate', { url: `http://127.0.0.1:${port}/?silent=1&dpr=1&test=${encodeURIComponent(o.test ?? '')}` })
  for (;;) { if (await value('window.game ? game.state(0) : 0')) break; if (errors.length) end('The scene could not open:\n' + errors.slice(0, 3).join('\n'), 1); await wait(200) } await wait(1000 * Number(o.at ?? 2)); const shot = await ask('Page.captureScreenshot', { format: 'jpeg', quality: 92 }), file = resolve(o.out ?? join(p.at, '.build', 'look.jpg')); mkdirSync(dirname(file), { recursive: true }); writeFileSync(file, Buffer.from(shot.result.data, 'base64')); end((errors.length ? 'Faults on the page:\n' + errors.slice(0, 3).join('\n') + '\n' : '') + 'Picture: ' + file, errors.length ? 1 : 0)
}
const HELP = `HyperBlood ${VERSION}, worlds that look like a film, in the browser

  ./hyperblood doctor             is everything there that HyperBlood needs?
  ./hyperblood setup              installs Blood ${BLOOD} into ~/.blood (from its makers' release)
  ./hyperblood new my-world       a new project: a track between a meadow and a wood
  ./hyperblood play my-world      builds it when something changed and serves it: open the address in a browser
  ./hyperblood build my-world     only builds. dev: quicker to build, slower to run
  ./hyperblood look my-world      a picture without opening a window. at=3 seconds, test="wind=14;turn=40", size=1600x900, out=picture.jpg

A project is a folder of your own, anywhere. Guides: docs/`
if (command === 'doctor') process.exit(doctor() ? 0 : 1)
else if (command === 'setup') { const r = spawnSync(join(ROOT, 'engine/toolchain/install.sh'), { stdio: 'inherit' }); if (r.status) stop('Blood could not be installed.'); doctor() }
else if (command === 'new') { const n = names[0]; if (!n) stop('A name, please: hyperblood new my-world'); const to = resolve(n); if (!/^[a-z][a-z0-9-]*$/.test(basename(to))) stop('The name: small letters, digits and -, beginning with a letter.'); if (existsSync(to)) stop(to + ' is there already.'); if (to.startsWith(join(ROOT, 'engine'))) stop('Not inside the engine, please.'); cpSync(join(ROOT, 'starter'), to, { recursive: true }); say(`${to} is ready.\nNext: ./hyperblood play ${n}`) }
else if (command === 'build') build(project(), names[1] === 'dev' ? 'dev' : '3')
else if (command === 'play') { const p = project(); let port = Number(o.port ?? 18970); if (o.port && !await isFree(port)) stop(`Port ${port} is taken by another program. Without port= a free one is found.`); while (!await isFree(port)) port++; ready(p); const kid = await serve(p, port); say(`Playing: http://127.0.0.1:${port}/\nArrow keys or WASD, a finger, or a controller. Whenever you save a file it is built again: reload the page then. Ctrl+C ends it.`); kid.on('exit', (c) => process.exit(c ?? 0))
  let seen = newest(p.at); setInterval(() => { const n = newest(p.at); if (n <= seen) return; seen = n; if (build(p, built(p), true)) say('Reload the page.') }, 1000) }
else if (command === 'look') await look()
else if (command === 'version') say(VERSION)
else { say(HELP); process.exit(command === 'help' ? 0 : 1) }
