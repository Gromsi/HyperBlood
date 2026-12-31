#!/usr/bin/env node
// gather.mjs <demo> : puts the scripts and drawing programs of a demo together. A name is looked for in the demo, then in modules/world-fields and modules/motion, then in this kit
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'; import { dirname, join, resolve } from 'node:path'; import { fileURLToPath } from 'node:url'
export const KIT = dirname(fileURLToPath(import.meta.url)), DEMOS = resolve(process.env.HYPERBLOOD_SCENES ?? '.'), WORLD = resolve(KIT, '../modules/world-fields'), MOTION = resolve(KIT, '../modules/motion') // DEMOS: the folder in which the project lies
export const outOf = (demo) => join(DEMOS, demo, '.build')
export function places(demo, kind) { return [join(DEMOS, demo, kind), WORLD, MOTION, join(KIT, kind)] }
export function find(demo, kind, file) { for (const p of places(demo, kind)) if (existsSync(join(p, file))) return join(p, file); throw Error(`${demo}: ${file} is nowhere`) }
/// a program with everything it includes; `lines` says for each line where it stands
export function whole(demo, file, lines = []) {
  const at = find(demo, 'shaders', file), out = []; readFileSync(at, 'utf8').split('\n').forEach((l, i) => { const m = /^\/\/#include (\w+)$/.exec(l); if (m) out.push(...whole(demo, '_' + m[1] + '.wgsl', lines).split('\n')); else { out.push(l); lines.push(file + ':' + (i + 1)) } }); return out.join('\n')
}
/// PROGRAMS lists the drawing programs of a demo; without it all of its own are taken
export function programs(demo) { const words = join(DEMOS, demo, 'PROGRAMS'); if (existsSync(words)) return readFileSync(words, 'utf8').split(/\s+/).filter(Boolean); return readdirSync(join(DEMOS, demo, 'shaders')).filter((f) => f.endsWith('.wgsl') && !f.startsWith('_')).map((f) => f.slice(0, -5)) }
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const demo = process.argv[2], src = join(outOf(demo), 'src'); mkdirSync(src, { recursive: true }); const mods = readFileSync(join(DEMOS, demo, 'MODULES'), 'utf8').split(/\s+/).filter(Boolean)
  copyFileSync(find(demo, 'src', 'core.hyb'), join(src, 'core.hyb')); for (const m of mods) copyFileSync(find(demo, 'src', m + '.hyb'), join(src, m + '.hyb')); writeFileSync(join(src, 'MODULES'), mods.join('\n') + '\n')
}
