// hyperblood <command> : doctor, setup, new, build, play, look, press, cost, mcp
import { spawnSync } from 'node:child_process'; import { mkdirSync, writeFileSync } from 'node:fs'; import { dirname, join, resolve } from 'node:path'; import { BLOOD, ROOT, VERSION, Wrong, build, built, doctor, isFree, newWorld, newest, serve, whyNot, world } from './world.mjs'
const [, , command = 'help', ...args] = process.argv, o = Object.fromEntries(args.filter((a) => a.includes('=')).map((a) => [a.slice(0, a.indexOf('=')), a.slice(a.indexOf('=') + 1)])), names = args.filter((a) => !a.includes('=')), say = (...a) => console.log(...a)
for (const k of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(k, () => process.exit(1)) // leaving this way closes Chrome and the page too
/// builds and says in one line how it went. soft: a fault is told and we go on
async function make(p, kind = '3', soft = false) { const r = await build(p, kind); if (o.verbose || !r.ok) say(r.text); if (r.ok) { say(`built ${p.name} in ${r.seconds.toFixed(0)} s`); return true } if (!soft) throw new Wrong('\n' + whyNot(r)); say('Not built. Mend the first line above and save again.'); return false }
const picture = (r) => { const file = resolve(o.out ?? r.file); mkdirSync(dirname(file), { recursive: true }); writeFileSync(file, r.picture); say(r.says + '\nPicture: ' + file); return r.ok ? 0 : 1 }
const list = () => { const l = doctor(); for (const [n, ok, t, must] of l) say(`${ok ? 'ok     ' : must ? 'MISSING' : 'extra  '} ${n.padEnd(13)} ${t}`); const bad = l.some(([, ok, , must]) => must && !ok); say(bad ? '\nSomething is missing, see above.' : '\nEverything is there. Next: ./hyperblood new my-world'); return bad ? 1 : 0 }
const HELP = `HyperBlood ${VERSION}, worlds that look like a film, in the browser

  ./hyperblood doctor             is everything there that HyperBlood needs?
  ./hyperblood setup              installs Blood ${BLOOD} into ~/.blood (from its makers' release)
  ./hyperblood new my-world       a new project: a track between a meadow and a wood
  ./hyperblood play my-world      builds it when something changed and serves it: open the address in a browser
  ./hyperblood build my-world     only builds. dev: quicker to build, slower to run

Without opening a window:
  ./hyperblood look my-world      a picture. at=3 seconds, test="wind=14;turn=40", size=1600x900, out=picture.jpg
  ./hyperblood press my-world     presses keys, shows what happens. keys="W 2s, W+A 1s"
  ./hyperblood cost my-world      how long one picture takes on this computer

  ./hyperblood mcp                the server for AI agents. You do not start it yourself, see docs/AI.md

A project is a folder of your own, anywhere. Guides: docs/`
const DO = {
  doctor: async () => list(),
  setup: async () => { if (spawnSync(join(ROOT, 'engine/toolchain/install.sh'), { stdio: 'inherit' }).status) throw new Wrong('Blood could not be installed.'); return list() },
  new: async () => { const to = newWorld(names[0]); say(`${to} is ready.\nNext: ./hyperblood play ${names[0]}`) },
  build: async () => { await make(world(names[0]), names[1] === 'dev' ? 'dev' : '3') },
  play: async () => {
    const p = world(names[0]); let port = Number(o.port ?? 18970); if (o.port && !await isFree(port)) throw new Wrong(`Port ${port} is taken by another program. Without port= a free one is found.`); while (!await isFree(port)) port++
    await (await import('./actions.mjs')).ready(p); const kid = await serve(p, port, true); say(`Playing: http://127.0.0.1:${port}/\nArrow keys or WASD, a finger, or a controller. Whenever you save a file it is built again: reload the page then. Ctrl+C ends it.`); kid.on('exit', (c) => process.exit(c ?? 0))
    let seen = newest(p.at); for (;;) { await new Promise((r) => setTimeout(r, 1000)); const n = newest(p.at); if (n <= seen) continue; seen = n; if (await make(p, built(p) ?? '3', true)) say('Reload the page.') }
  },
  look: async () => picture(await (await import('./actions.mjs')).look(world(names[0]), { size: '1600x900', ...o })),
  press: async () => picture(await (await import('./actions.mjs')).press(world(names[0]), o)),
  cost: async () => { const r = await (await import('./actions.mjs')).cost(world(names[0]), o); say(r.says); return r.ok ? 0 : 1 },
  version: async () => say(VERSION), help: async () => say(HELP),
}
if (command === 'mcp') await import('../agent/mcp.mjs')
else if (!Object.hasOwn(DO, command)) { say(HELP); process.exitCode = 1 }
else try { process.exit(await DO[command]() ?? 0) } catch (e) { console.error(e instanceof Wrong ? e.message : e?.stack ?? String(e)); process.exit(1) }
