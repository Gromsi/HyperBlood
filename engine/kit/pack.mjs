#!/usr/bin/env node
// pack.mjs <demo> <dev|3> : game.json, what the page has to know. Programs, pictures, data and fonts by their file names; the demo's own come before the kit's
import { createHash } from 'node:crypto'; import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync, copyFileSync } from 'node:fs'; import { join } from 'node:path'; import { DEMOS, KIT, outOf, programs, whole } from './gather.mjs'
const [, , demo, m = 'dev'] = process.argv, out = join(outOf(demo), m), files = join(out, 'files'), assets = { Blob: {}, Image: {}, Font: {}, Shader: {}, Audio: {}, Picture: {} }, sha = (b) => createHash('sha256').update(b).digest('hex').slice(0, 10); mkdirSync(files, { recursive: true })
for (const p of programs(demo)) { writeFileSync(join(files, p + '.wgsl'), whole(demo, p + '.wgsl')); assets.Shader[p] = p + '.wgsl' }
const want = join(DEMOS, demo, 'FILES'), only = existsSync(want) ? new Set(readFileSync(want, 'utf8').split(/\s+/).filter(Boolean)) : null
const KIND = { bin: 'Blob', webp: 'Picture', png: 'Picture', ttf: 'Font', mp3: 'Audio', m4a: 'Audio' }
for (const dir of [join(KIT, 'assets'), join(DEMOS, demo, 'assets')]) if (existsSync(dir)) for (const f of readdirSync(dir)) { const k = KIND[f.split('.').pop()], n = f.replace(/\.\w+$/, ''); if (!k || (only && !only.has(n))) continue; copyFileSync(join(dir, f), join(files, f)); assets[k][k === 'Font' ? n.replace('-', '@') : n] = f }
// pictures and sounds of motion files lie beside them. They keep their whole name, and the 2D painter draws them
const M = join(DEMOS, demo, 'motions'); if (existsSync(M)) for (const f of readdirSync(M)) { const k = /\.(webp|png|jpe?g)$/i.test(f) ? 'Image' : /\.(mp3|m4a|wav)$/i.test(f) ? 'Audio' : null; if (k) { copyFileSync(join(M, f), join(files, f)); assets[k][f] = f } }
let voice, worklet
const b = readFileSync(join(out, 'demo.wasm')); writeFileSync(join(out, 'game.json'), JSON.stringify({ title: demo, module: 'demo.wasm?' + sha(b), base: 'files/', voice, worklet, assets, revision: sha(b) })); console.log(`${sha(b)}: ${(b.length / 1e6).toFixed(2)} MB, ${Object.entries(assets).map(([k, v]) => Object.keys(v).length + ' ' + k).join(', ')}`)
