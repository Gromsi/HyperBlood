#!/usr/bin/env node
// serve.mjs <demo> [port] [dev|3] : a demo on this Mac
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { KIT, outOf } from './gather.mjs'
const demo = process.argv[2], port = Number(process.argv[3] ?? 18970), PACK = path.join(outOf(demo), process.argv[4] ?? (fs.existsSync(path.join(outOf(demo), '3/game.json')) ? '3' : 'dev'))
const TYPE = { html: 'text/html; charset=utf-8', js: 'text/javascript', mjs: 'text/javascript', json: 'application/json', wasm: 'application/wasm', wgsl: 'text/plain', css: 'text/css', mp3: 'audio/mpeg', png: 'image/png', webp: 'image/webp', jpg: 'image/jpeg', ttf: 'font/ttf' }, roots = [['/blood/', PACK], ['/', path.join(KIT, 'host')]]
http.createServer((q, r) => {
  const u = decodeURIComponent(new URL(q.url, 'http://x').pathname), [at, dir] = roots.find(([k]) => u.startsWith(k)), rel = path.normalize(u.slice(at.length) || 'play.html'), f = path.join(dir, rel)
  if (rel.startsWith('..') || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return }
  r.writeHead(200, { 'content-type': TYPE[path.extname(f).slice(1)] ?? 'application/octet-stream', 'content-length': fs.statSync(f).size, 'cache-control': 'no-cache', 'cross-origin-opener-policy': 'same-origin', 'cross-origin-embedder-policy': 'require-corp' }); fs.createReadStream(f).pipe(r)
}).listen(port, '127.0.0.1', () => console.log('http://127.0.0.1:' + port + '/'))
if (process.env.TIED) { const p = process.ppid; setInterval(() => { if (process.ppid !== p) process.exit(0) }, 3000) }
