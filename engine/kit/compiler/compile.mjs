// AnimaScript -> Blood. Works out the type of every expression and writes readable Blood with the same meaning, bit for bit.
//
//   object              typed handle over the engine heap: `rider.speed()`, `rider.set_speed(v)`
//   global              a field of the game `g`, which every function gets first; nothing hidden, several games can live side by side
//   closure             an object with its captured values; a call goes through one `match` for each signature
//   generic class       one body for each kind of content (f64, bool, i32, text, object), handles stay typed
//   text                an object from the literal table, `g.text(K_SNOW)`
//
// Only what the entry points reach is compiled.
import { ADR, T, isRef, isInt, isFloat, isNum, isSigned, bits, sizeOf, memOf, arrOf, fnOf, canon, wider, f64Text, snake, Names, reserved } from './types.mjs'

const NEEDS = 'needs { std.Unsafe, Host }'
export class Refusal extends Error {}
// probes have to know a value of any kind from an object
const exact = (t) => (t.k === 'cls' && t.d.name === 'Dyn' ? t : canon(t))
const ATOM = 20
const PREC = { '*': 12, '/': 12, '%': 12, '+': 11, '-': 11, '<<': 10, '>>': 10, '&': 9, '^': 8, '|': 7, '<': 6, '<=': 6, '>': 6, '>=': 6, '==': 5, '!=': 5, '&&': 3, '||': 2 }
const wrap = (r, p) => (r.p >= p ? r.s : `(${r.s})`)
const atom = (r) => wrap(r, ATOM)
const R = (s, t, p = ATOM, more) => ({ s, t, p, ...more })
const simple = (s) => /^[a-z_]\w*$/i.test(s)
const isLit = (n) => n.k === 'num' || (n.k === 'un' && (n.op === '-' || n.op === '~') && isLit(n.e)) || (n.k === 'bin' && isLit(n.l) && isLit(n.r) && !/^[=!<>&|]{2,3}$|^[<>]=?$/.test(n.op))

export class Compiler {
  constructor(opts = {}) {
    this.opts = opts
    this.files = []; this.global = new Map(); this.errors = []
    this.typeNames = new Names(['G', 'Ref', 'Str', 'Buf', 'Arr', 'Fn', 'Host', 'Vec', 'Box', 'Option', 'Result', 'Map', 'Set', 'Ordering', 'NotFound', 'Eq', 'Copy', 'Storable', 'Shared', 'Mutex', 'Atomic', 'Default', 'Show', 'Hash', 'Ord', 'Discard', 'Clone', 'Unsafe', 'Libc', 'Text', 'Heap'], (n) => n.toUpperCase())
    this.fnNames = new Names(opts.taken ?? []); this.constNames = new Names(['GAME_BYTES', 'ROOTS', 'ROOT_AT', 'KINDS', 'KIND_FROM', 'KIND_AT', 'KIND_SIZE', 'TEXTS', 'TEXT_FROM', 'TEXT_UNITS', 'LAST_WORDS', 'LAST_AT', 'CHECKED', ...(opts.takenConsts ?? [])])
    this.classes = []; this.classKeys = new Map(); this.envs = []; this.sigs = new Map()
    this.work = []; this.funcs = new Map(); this.vcalls = new Map(); this.globals = []; this.gNames = new Names(['p', ...(opts.takenG ?? [])]); this.texts = new Map(); this.textNames = null
    this.structs = new Map(); this.fnValues = new Map(); this.out = new Map(); this.boot = []; this.dataNames = 0; this.arrows = 0; this.natives = new Map()
  }

  // ================================================================ reading
  add(tree, { module, always = false, game = false } = {}) {
    const f = { ...tree, names: new Map(), always, game, index: this.files.length, order: this.files.length }
    // main.as carries all scripts in one text, each under a line with its name
    f.marks = [...tree.src.matchAll(/^\/\/ =+ (\w+)$/gm)].map((m) => [m.index, m[1]])
    f.module = module ?? tree.file; this.files.push(f)
    f.lines = null
    const put = (name, d) => { d.file = f; d.name = name; d.module = this.moduleAt(f, d.node.at); if (f.names.has(name)) { this.errors.push(`${f.file}: ${name} is there twice`); return } f.names.set(name, d); if (!this.global.has(name)) this.global.set(name, d) }
    for (const n of tree.body) {
      if (n.k === 'func') put(n.name, { k: 'func', node: n })
      else if (n.k === 'class' || n.k === 'struct') put(n.name, { k: n.k, node: n })
      else if (n.k === 'alias') put(n.name, { k: 'alias', node: n })
      else if (n.k === 'var') for (const v of n.list) { v.const = n.const; put(v.name, { k: 'var', node: v }) }
      else this.boot.push({ file: f, node: n, at: n.at })
    }
  }
  moduleAt(f, at) { let m = f.module; for (const [i, n] of f.marks) { if (i > at) break; m = n } return m }
  line(f, at) { if (!f.lines) { f.lines = [0]; for (let i = f.src.indexOf('\n'); i >= 0; i = f.src.indexOf('\n', i + 1)) f.lines.push(i + 1) } let a = 0, b = f.lines.length; while (b - a > 1) { const m = (a + b) >> 1; if (f.lines[m] <= at) a = m; else b = m } return a + 1 }
  no(f, node, text) { throw new Refusal(`${f.file}:${this.line(f, node?.at ?? 0)}: ${text}`) }
  // Its own names, what it imports, then the engine's libraries. A game's names are only for the game and its doors: a library that says `clock` never means a function of the game.
  find(f, name) {
    const own = f.names.get(name); if (own) return own
    if (!f.known) f.known = new Map((f.aliases ?? []).map((x) => [x.as, x])); const a = f.known.get(name); if (a) { const d = this.files.find((x) => x.file === a.from)?.names.get(a.name); if (d) return d }
    const d = this.global.get(name); return d && (f.game || !d.file.game) ? d : undefined
  }

  // ================================================================ types
  type(n, env) {
    if (!n) return T.void
    if (n.k === 'fn') return fnOf(n.params.map((p) => this.type(p, env)), this.type(n.ret, env))
    const v = env.tv?.get(n.name); if (v) return v
    switch (n.name) {
      case 'f64': case 'f32': case 'i32': case 'u32': case 'i64': case 'u64': case 'i16': case 'u16': case 'i8': case 'u8': case 'bool': case 'void': return T[n.name]
      case 'usize': return T.u64
      case 'isize': return T.i64
      case 'boolean': return T.bool
      case 'string': case 'String': return T.str
      case 'Object': return T.obj
      case 'ArrayBuffer': return T.buf
      case 'StaticArray': return arrOf(this.type(n.args[0], env))
    }
    const d = this.find(env.file, n.name)
    if (!d) this.no(env.file, n, `unknown type ${n.name}`)
    if (d.k === 'alias') return this.type(d.node.type, { file: d.file, tv: new Map(d.node.tps.map((p, i) => [p, this.type(n.args[i], env)])) })
    if (d.k === 'struct') return this.struct(d)
    if (d.k !== 'class') this.no(env.file, n, `${n.name} is no type`)
    return this.cls(d, n.args.map((a) => this.type(a, env)))
  }
  struct(d) {
    if (d.t) return d.t
    const t = d.t = { k: 'struct', key: 'struct ' + d.name, bt: this.typeNames.fresh(this.typeName(d.name)), d, fields: new Map() }
    for (const f of d.node.fields) t.fields.set(f.name, { name: snake(f.name), t: this.type(f.type, { file: d.file }) })
    this.structs.set(t.key, t); return t
  }
  // `x instanceof Tab<Vec>`: lists share their code, so a list of a kind that is asked for gets a number of its own when it is made
  variant(t) { if (t.variant) return t.variant; const v = t.variant = { name: `${t.ci.bt.toUpperCase()}_${this.typeName(t.args.map((a) => a.d?.name ?? a.key).join('_')).toUpperCase()}` }; (t.ci.variants ??= []).push(v); return v }
  scanAsked() {
    const found = [], look = (n, f) => { if (!n || typeof n !== 'object') return; if (Array.isArray(n)) { for (const x of n) look(x, f); return } if (n.k === 'isa' && n.type.args.length) found.push([n, f]); for (const k in n) { const v = n[k]; if (v && typeof v === 'object' && k !== 'type') look(v, f) } }
    for (const f of this.files) look(f.body, f)
    this.askedKeys = new Set(); for (const [n, f] of found) { try { const t = this.type(n.type, { file: f }); this.askedKeys.add(t.key); this.variant(t) } catch (e) { if (!(e instanceof Refusal)) throw e } }
  }
  typeName(n) { n = n.replace(/[$]/g, '').replace(/_+(\w)/g, (_, c) => c.toUpperCase()).replace(/_/g, ''); return n[0].toUpperCase() + n.slice(1) }
  cls(d, args) {
    if (args.length !== d.node.tps.length) throw new Refusal(`${d.name}: ${d.node.tps.length} type arguments expected, ${args.length} given`)
    const key = d.file.index + ':' + d.name + (args.length ? `<${args.map((a) => a.key).join()}>` : '')
    let t = this.classKeys.get(key); if (t) return t
    t = { k: 'cls', key, d, args }; this.classKeys.set(key, t)
    const c = args.map(canon), ck = d.file.index + ':' + d.name + (c.length ? `<${c.map((a) => a.key).join()}>` : '')
    if (ck === key) { t.ci = this.classInst(d, c, t) } else t.ci = this.cls(d, c).ci
    t.bt = t.ci.bt
    if (args.length && this.askedKeys?.has(key)) this.variant(t)
    return t
  }
  classInst(d, cargs, t) {
    const short = { f64: 'F64', bool: 'Bool', i32: 'I32', str: 'Text', obj: 'Ref', u8: 'U8', u16: 'U16', u32: 'U32', f32: 'F32' }
    const ci = { d, cargs, t, bt: this.typeNames.fresh(this.typeName(d.name) + cargs.map((a) => short[a.k] ?? this.typeName(a.key)).join('')), env: { file: d.file, tv: new Map(d.node.tps.map((p, i) => [p, cargs[i]])) }, base: null, used: new Map(), names: new Names(['of', 'p', 'nn', 'new', 'init', 'at_']), made: false, subs: [] }
    this.classes.push(ci); return ci
  }
  layout(ci) {
    if (ci.fields) return ci.fields
    const b = ci.d.node.base
    ci.fields = new Map(); let end = 0
    if (b) { ci.base = this.type(b, ci.env).ci; if (!ci.base) this.no(ci.d.file, ci.d.node, `base ${b.name} is no class`); ci.base.subs.push(ci); this.layout(ci.base); for (const [n, f] of ci.base.fields) ci.fields.set(n, f); end = ci.base.size }
    const own = []
    const list = [...ci.d.node.fields.filter((f) => !f.static), ...(ci.d.node.ctor?.params.filter((p) => p.field).map((p) => ({ name: p.name, type: p.type, init: null, at: p.at })) ?? [])]
    for (const f of list) { const t = f.type ? this.type(f.type, ci.env) : f.init?.k === 'num' ? (/[.e]/i.test(f.init.v) ? T.f64 : T.i32) : f.init?.k === 'bool' ? T.bool : f.init?.k === 'str' ? T.str : f.init?.k === 'new' ? this.type(f.init.type, ci.env) : this.no(ci.d.file, f, `field ${f.name} has no type`); own.push({ name: f.name, t, node: f, ci }) }
    // big fields first keeps every one on its own boundary
    for (const f of [...own].sort((a, b) => sizeOf(b.t) - sizeOf(a.t))) { const s = sizeOf(f.t); if (!s) this.no(ci.d.file, f.node, `field ${f.name} of type ${f.t.key}`); end = Math.ceil(end / s) * s; f.off = end; end += s }
    for (const f of own) ci.fields.set(f.name, f)
    ci.size = end; if (end > 11000) this.no(ci.d.file, ci.d.node, `${ci.d.name} has ${end} bytes, the pages of the engine take at most 11,000 for one object`)
    return ci.fields
  }
  baseOf(ci) { this.layout(ci); return ci.base }
  isA(ci, other) { for (let c = ci; c; c = this.baseOf(c)) if (c === other) return true; return false }
  // the reading and writing of a field, written only when used
  // `fresh`: the object was made this moment, nothing can be older than it
  accessor(ci, f, write, fresh) {
    fresh = fresh && isRef(f.t) && !this.final(ci)
    const k = (fresh ? 'first ' : write ? 'set ' : 'get ') + f.name; let n = ci.used.get(k)
    if (!n) { const b = snake(f.name); n = ci.names.fresh(fresh ? 'first_' + b : write ? 'set_' + b : b); ci.used.set(k, n); (ci.acc ??= []).push({ n, f, write, fresh }) }
    return n
  }
  method(ci, name) { for (let c = ci; c; c = this.baseOf(c)) { const m = (c.d.methods ??= new Map(c.d.node.methods.map((m) => [(m.getter ? 'get ' : m.setter ? 'set ' : '') + m.name, m]))).get(name); if (m) return { m, ci: c } } return null }
  // Is this method written anew in a class below? (names, over all classes that could be made)
  overridden(ci, name) {
    this.under ??= (() => { const u = new Map(); for (const f of this.files) for (const d of f.names.values()) if (d.k === 'class' && d.node.base) { const b = this.find(f, d.node.base.name); if (b) (u.get(b) ?? u.set(b, []).get(b)).push(d) } return u })()
    const look = (d) => (this.under.get(d) ?? []).some((s) => s.node.methods.some((m) => m.name === name && !m.static) || look(s))
    const memo = (ci.d.over ??= new Map()); if (!memo.has(name)) memo.set(name, look(ci.d)); return memo.get(name)
  }
  text(s) {
    let x = this.texts.get(s)
    if (!x) { const w = s.replace(/[^A-Za-z0-9]+/g, '_').replace(/^_+|_+$/g, '').slice(0, 24).toUpperCase(); x = { i: this.texts.size, n: this.constNames.fresh('T_' + (w || 'SIGN')) }; this.texts.set(s, x) }
    return `g.text(${x.n})`
  }

  // ================================================================ functions
  inst(d, cargs) {
    const key = d.file.index + ':' + d.name + '<' + cargs.map((a) => a.key).join() + '>'
    let f = this.funcs.get(key); if (f) return f
    const short = { obj: 'ref', str: 'text', cls: 'dyn' }
    f = { d, node: d.node, env: { file: d.file, tv: new Map(d.node.tps.map((p, i) => [p, cargs[i]])) }, name: this.fnNames.fresh(snake(d.name) + cargs.map((a) => '_' + (short[a.k] ?? a.k)).join('')), module: d.module }
    this.funcs.set(key, f); f.params = d.node.params.map((p) => this.paramType(p, f.env)); f.ret = this.type(d.node.ret, f.env)
    const x = d.node.dec?.external ?? d.node.dec?.native; if (x || !d.node.body) { f.native = x ?? [d.name]; f.name = f.native.at(-1); return f }
    this.work.push(() => this.compileFunc(f, null)); return f
  }
  paramType(p, env) { if (p.type) return this.type(p.type, env); if (p.def?.k === 'num') return /[.e]/i.test(p.def.v) ? T.f64 : T.i32; if (p.def?.k === 'str') return T.str; if (p.def?.k === 'bool') return T.bool; if (p.def?.k === 'id' && p.def.name === 'NIL') return T.f64; this.no(env.file, p, `parameter ${p.name} has no type`) }
  methodInst(ci, m) {
    const k = 'm ' + (m.getter ? 'get ' : m.setter ? 'set ' : '') + m.name; let f = ci.used.get(k); if (f) return f
    f = { node: m, env: ci.env, ci, own: !m.static, name: ci.names.fresh((m.getter ? 'get_' : m.setter ? 'put_' : '') + snake(m.name)), module: ci.d.module }
    ci.used.set(k, f); f.full = `${ci.bt}.${f.name}`; f.params = m.params.map((p) => this.paramType(p, ci.env)); f.ret = this.type(m.ret, ci.env)
    this.work.push(() => this.compileFunc(f, ci)); return f
  }
  ctorInst(ci) {
    if (ci.ctor) return ci.ctor
    this.layout(ci)
    let c = ci; while (c && !c.d.node.ctor) c = this.baseOf(c)
    const f = ci.ctor = { ci, node: c?.d.node.ctor ?? null, from: c, env: c?.env ?? ci.env, module: ci.d.module }
    f.params = f.node ? f.node.params.map((p) => this.paramType(p, f.env)) : []
    this.work.push(() => this.compileCtor(f)); return f
  }
  emit(module, text) { (this.out.get(module) ?? this.out.set(module, []).get(module)).push(text) }

  compileFunc(f, ci) {
    const c = new Body(this, f.env, f.ret); c.ci = ci
    try {
      const ps = []; if (f.own) { c.names.taken.add('me'); c.me = { s: 'me', t: ci.t }; ps.push(`me: ${ci.bt}`) }
      ps.push('g: G', ...c.params(f.node.params, f.params))
      c.block(f.node.body.list); c.finish(f.node.body)
      const inl = f.node.dec?.inline ? '@inline(always)\n' : f.node.dec?.noinline ? '@inline(never)\n' : ''
      this.emit(f.module, `${inl}@overflow(wrap)\npub fn ${f.full ?? f.name}(${ps.join(', ')})${f.ret === T.void ? '' : ` -> ${f.ret.bt}`} ${NEEDS} {\n${c.text()}}\n`)
    } catch (e) { this.caught(e, f.full ?? f.name) }
  }
  caught(e, name) { if (!(e instanceof Refusal)) { e.message = `${name}: ${e.message}`; if (this.opts.strict) throw e; this.errors.push(`${name}: ${e.stack.split('\n').slice(0, 3).join(' ')}`) } else this.errors.push(`${name}: ${e.message}`) }
  compileCtor(f) {
    const { ci } = f; ci.made = true
    try {
      const c = new Body(this, f.env, T.void); c.ci = ci; c.names.taken.add('me'); c.me = { s: 'me', t: ci.t }
      const ps = c.params(f.node?.params ?? [], f.params), names = f.params.map((_, i) => ps[i].split(':')[0])
      const own = (x) => { const e = new Body(this, x.env, T.void, c); e.me = { s: 'me', t: x.t }; e.ci = x; e.names = c.names; e.lines = c.lines; e.depth = c.depth; for (const q of x.d.node.fields) if (!q.static && q.init) { const fd = this.layout(x).get(q.name); if (zero(q.init)) continue; const v = e.conv(e.E(q.init, fd.t), fd.t, q); e.line(`${ci === x ? 'me' : `${x.bt}.of(me.p)`}.${this.accessor(x, fd, true, true)}(${v.s})`) } }
      const zero = (q) => q.k === 'null' || (q.k === 'num' && Number(q.v) === 0 && !Object.is(Number(q.v), -0)) || (q.k === 'bool' && !q.v)
      const above = (x, args) => { const b = this.baseOf(x); if (b) { const i = this.ctorInst(b); this.needInit(b); c.line(`${b.bt}.init(${b.bt}.of(me.p), g${args.map((a) => ', ' + a).join('')})`) } }
      if (ci.d.node.ctor) {
        const body = ci.d.node.ctor.body.list, hasSuper = body.findIndex((s) => s.k === 'expr' && s.e.k === 'call' && s.e.f.k === 'super')
        c.onSuper = (args) => { above(ci, args); own(ci) }
        if (hasSuper < 0) { above(ci, []); own(ci) }
        ci.d.node.ctor.params.forEach((p, i) => { if (p.field) c.line(`me.${this.accessor(ci, this.layout(ci).get(p.name), true, true)}(${names[i]})`) })
        c.block(body)
      } else { above(ci, names); own(ci) }
      c.finish(null)
      this.emit(ci.d.module, `@overflow(wrap)\npub fn ${ci.bt}.init(me: ${ci.bt}, g: G${ps.map((p) => ', ' + p).join('')}) ${NEEDS} {\n${c.text()}}\n@overflow(wrap)\npub fn ${ci.bt}.new(g: G${ps.map((p) => ', ' + p).join('')}) -> ${ci.bt} ${NEEDS} {\n    let me: ${ci.bt} = ${this.raw(ci)}\n    ${ci.bt}.init(me, g${names.map((n) => ', ' + n).join('')})\n    me\n}\n`)
    } catch (e) { this.caught(e, `new ${ci.bt}`) }
  }
  needInit() {}
  final(ci) { return ci.d.file.file === 'host' && this.opts.finals?.has(ci.d.name) }
  raw(ci) { this.layout(ci); ci.made = true; return `${ci.bt}.of(g.alloc${this.final(ci) ? '_old' : ''}(${ci.size}u32, ID_${ci.bt.toUpperCase()}))` }

  // a signature: how the machine sees it, all objects alike
  sig(params, ret) {
    const m = (t) => (isRef(t) ? '@' : t.bt), key = params.map(m).join() + '>' + m(ret); let s = this.sigs.get(key)
    if (!s) { const sh = (x) => ({ '@': 'o', f64: 'n', bool: 'b', i32: 'i', void: 'v' }[x] ?? snake(x)); this.sigs.set(key, s = { key, name: this.fnNames.fresh(`call_${params.map((p) => sh(m(p))).join('') || '0'}_${sh(m(ret))}`), params: params.map((t) => (isRef(t) ? ADR.bt : t.bt)), ret: isRef(ret) ? ADR.bt : ret.bt, envs: [] }) }
    return s
  }
  // a named function used as a value: one closure without captures, made once
  fnValue(d, node, f, want) {
    const i = this.inst(d, []), params = want?.k === 'fn' ? want.params : i.params, ret = want?.k === 'fn' ? want.ret : i.ret, key = i.name + '|' + this.sig(params, ret).key
    let v = this.fnValues.get(key)
    if (!v) {
      const n = this.arrows++, env = { caps: [], bt: this.typeNames.fresh('Fn' + this.typeName(d.name)), fn: this.fnNames.fresh('fn_' + i.name), params, ret, module: d.module }
      this.envs.push(env); this.sig(params, ret).envs.push(env); v = { env, slot: this.slot('fn_' + i.name, T.obj, null) }; this.fnValues.set(key, v)
      this.work.push(() => {
        const c = new Body(this, { file: d.file, tv: new Map() }, ret); const ps = params.map((p, k) => `a${k}: ${p.bt}`)
        const r = c.direct(i, params.map((p, k) => R(`a${k}`, p)), [], node)
        const s = ret === T.void ? `    ${r.t === T.void ? '' : 'let _ = '}${r.s}\n` : `    ${c.conv(r, ret, node).s}\n`
        this.emit(env.module, `@overflow(wrap)\npub fn ${env.fn}(me: ${env.bt}, g: G${ps.map((p) => ', ' + p).join('')})${ret === T.void ? '' : ` -> ${ret.bt}`} ${NEEDS} {\n${s}}\n`)
      })
    }
    return R(`Fn.of(g.${v.slot.get}().p)`, fnOf(params, ret))
  }
  slot(name, t, d) { const n = this.gNames.fresh(snake(name)), s = { get: n, set: this.gNames.fresh('set_' + n), t, d }; this.globals.push(s); return s }
  globalVar(d) {
    if (d.g) return d.g
    const env = { file: d.file, tv: new Map() }, n = d.node
    let t = n.type ? this.type(n.type, env) : null
    if (n.const && n.init && (!t || isNum(t) || t === T.bool)) {
      const lit = isLit(n.init) || n.init.k === 'bool'
      if (lit) { const c = new Body(this, env, T.void), v = t ? c.conv(c.E(n.init, t), t, n) : c.E(n.init, null); if (!/[({]/.test(v.s) || v.p < ATOM) { { let k = snake(d.name).toUpperCase(); while (this.typeNames.taken.has(k)) k += '_'; this.typeNames.taken.add(k); d.g = { konst: this.constNames.fresh(k), t: v.t } }; this.emit(d.module, `pub const ${d.g.konst}: ${v.t.bt} = ${v.s}\n`); return d.g } }
    }
    if (!t) t = this.guess(n.init, env)
    d.g = this.slot(d.name, t, d); if (n.init) this.boot.push({ file: d.file, d, node: n, at: n.at }); return d.g
  }
  guess(n, env) { const c = new Body(this, env, T.void); c.dry = true; return c.E(n, null).t }

  // ================================================================ everything together
  run(roots) {
    this.scanAsked()
    for (const r of roots) {
      const [a, b] = r.split('.'), d = this.global.get(a); if (!d) throw new Error('no ' + a)
      if (d.k === 'func') this.inst(d, []); else { const ci = this.cls(d, []).ci; if (b === 'new') this.ctorInst(ci); else { const m = this.method(ci, b); if (!m) throw new Error('no ' + r); this.methodInst(m.ci, m.m) } }
    }
    const boots = [], seen = new Set()
    const drain = () => {
      while (true) {
        while (this.work.length) this.work.pop()()
        const b = this.boot.filter((x) => !seen.has(x)); let more = b.length > 0
        for (const x of b) {
          seen.add(x); const c = new Body(this, { file: x.file, tv: new Map() }, T.void); c.depth = 1
          try { if (x.d) { const v = c.conv(c.E(x.node.init, x.d.g.t), x.d.g.t, x.node); c.line(`g.${x.d.g.set}(${v.s})`) } else c.S(x.node); boots.push({ ...x, text: c.text() }) } catch (e) { this.caught(e, `start of ${x.d?.name ?? x.file.file}`) }
        }
        for (const v of this.vcalls.values()) for (const ci of [...this.classes]) if (ci.made && !v.arms.has(ci) && this.isA(ci, v.ci)) { const m = this.method(ci, v.name); v.arms.set(ci, this.methodInst(m.ci, m.m)); more = true }
        if (!more && !this.work.length) return
      }
    }
    drain()
    boots.sort((a, b) => a.file.order - b.file.order || a.at - b.at)
    return this.assemble(boots)
  }
  assemble(boots) {
    const files = new Map(), H = 'namespace game\n\n'
    // numbers of the classes: a class and all below it lie side by side, so `instanceof` is one comparison
    let id = 1; const roots = this.classes.filter((c) => !this.baseOf(c)); for (const c of this.classes) this.layout(c)
    const all = this.classes; const number = (c) => { c.lo = c.id = id++; for (const v of c.variants ?? []) v.id = id++; for (const s of all) if (s.base === c) number(s); c.hi = id - 1 }; roots.forEach(number)
    const FIRST = 8, sizes = new Map() // the kinds below are texts, buffers and lists, see rt/heap.blood
    let t = H + '// Handles of all kinds of objects, with the reading and writing of their fields. Made by the compiler.\n\n'
    const handle = (n) => `@derive(Copy, Eq)\npub struct ${n} { pub p: ${ADR.bt} }\n@inline(always)\npub fn ${n}.of(p: ${ADR.bt}) -> ${n} { ${n} { p } }\n`
    const refsAt = [], refs = []; const desc = new Map()
    const put = (i, offs) => { desc.set(i, offs) }
    for (const c of [...this.classes].sort((a, b) => a.id - b.id)) {
      t += handle(c.bt); if (this.opts.checked) t += `@inline(always)\npub fn ${c.bt}.nn(me: ${c.bt}, at: u32) -> ${c.bt} needs { Host } {\n    if me.p == ${ADR.zero} { nothing_there(at) }\n    me\n}\n`
      t += `pub const ID_${c.bt.toUpperCase()}: u32 = ${c.id + FIRST - 1}\n`
      for (const v of c.variants ?? []) { t += `pub const ID_${v.name}: u32 = ${v.id + FIRST - 1}\n`; put(v.id + FIRST - 1, [...c.fields.values()].filter((f) => isRef(f.t)).map((f) => f.off).sort((a, b) => a - b)) }
      if (c.asked) t += `pub const HI_${c.bt.toUpperCase()}: u32 = ${c.hi + FIRST - 1}\n`
      for (const a of c.acc ?? []) t += this.accessorText(c.bt, a.n, a.f.t, a.f.off, a.write, a.fresh)
      for (const x of [c, ...(c.variants ?? [])]) sizes.set(x.id + FIRST - 1, c.size)
      put(c.id + FIRST - 1, [...c.fields.values()].filter((f) => isRef(f.t)).map((f) => f.off).sort((a, b) => a - b)); t += '\n'
    }
    let e = H + '// Closures: what each one has captured.\n\n', k = id + FIRST - 1
    // closures that are called the same way get numbers side by side: the call through a value becomes one jump through a table instead of a search
    const inRow = [...new Set([...[...this.sigs.values()].flatMap((s) => s.envs), ...this.envs])]
    for (const v of inRow) {
      let off = 0; v.id = k++; for (const c of [...v.caps].sort((a, b) => sizeOf(b.t) - sizeOf(a.t))) { const s = sizeOf(c.t); off = Math.ceil(off / s) * s; c.off = off; off += s } v.size = off; sizes.set(v.id, off)
      e += handle(v.bt) + `pub const ID_${v.bt.toUpperCase()}: u32 = ${v.id}\n`; if (v.caps.length) e += this.rowText(v.bt, [...v.caps].sort((a, b) => a.off - b.off).map((c) => [c.n, c.t])); for (const c of v.caps) e += this.accessorText(v.bt, c.n, c.t, c.off, false, false, c.n)
      put(v.id, v.caps.filter((c) => isRef(c.t)).map((c) => c.off).sort((a, b) => a - b))
      e += `pub fn ${v.bt}.new(g: G${v.caps.map((c) => `, ${c.n}: ${c.t.bt}`).join('')}) -> Fn needs { std.Unsafe, Host } {\n    let place__: ${ADR.bt} = g.alloc(${off}u32, ID_${v.bt.toUpperCase()})\n${v.caps.length ? `    std.ffi.MutPtr.from_raw<${this.rowName(v.bt)}>(up(place__)).write(${this.rowName(v.bt)} { ${v.caps.map((c) => `${c.n}: ${isRef(c.t) ? c.n + '.p' : c.t === T.bool ? `byte_of(${c.n})` : c.n}`).join(', ')} })\n` : ''}    Fn.of(place__)\n}\n\n`
    }
    e += '// Calls through a value, one door for each signature.\n\n'
    for (const s of this.sigs.values()) {
      const ps = s.params.map((p, i) => `a${i}: ${p}`), ret = s.ret === 'void' ? '' : ` -> ${s.ret}`, z = this.zeroOf(s.ret)
      e += `@overflow(wrap)\npub fn ${s.name}(f: Fn, g: G${ps.map((p) => ', ' + p).join('')})${ret} ${NEEDS} {\n    match id_of(f.p) {\n`
      for (const v of s.envs) { const call = `${v.fn}(${v.bt}.of(f.p), g${v.params.map((p, i) => ', ' + (isRef(p) ? `${p.bt}.of(a${i})` : `a${i}`)).join('')})`; e += `        ID_${v.bt.toUpperCase()} => ${isRef(v.ret) ? call + '.p' : call},\n` }
      e += `        _ => ${z === '' ? 'no_function(f.p)' : `{ no_function(f.p)\n            ${z} }`},\n    }\n}\n\n`
    }
    for (const v of this.vcalls.values()) {
      const f = v.f, ps = f.params.map((p, i) => `a${i}: ${p.bt}`), by = new Map(); for (const [ci, m] of v.arms) (by.get(m) ?? by.set(m, []).get(m)).push(ci)
      e += `@overflow(wrap)\npub fn ${v.full}(me: ${v.ci.bt}, g: G${ps.map((p) => ', ' + p).join('')})${f.ret === T.void ? '' : ` -> ${f.ret.bt}`} ${NEEDS} {\n    match id_of(me.p) {\n`
      for (const [m, cs] of by) for (let names = cs.flatMap((c) => [c.bt, ...(c.variants ?? []).map((v) => v.name)].map((x) => 'ID_' + x.toUpperCase())), i = 0; i < names.length; i += 40) { const call = `${m.full}(${m.ci.bt}.of(me.p), g${f.params.map((p, j) => ', ' + (isRef(p) && m.params[j].bt !== p.bt ? `${m.params[j].bt}.of(a${j}.p)` : `a${j}`)).join('')})`; e += `        ${names.slice(i, i + 40).join(' | ')} => ${isRef(f.ret) && m.ret.bt !== f.ret.bt ? `${f.ret.bt}.of(${call}.p)` : call},\n` }
      const z = this.zeroOf(f.ret === T.void ? 'void' : isRef(f.ret) ? f.ret.bt : f.ret.bt); e += `        _ => ${z === '' ? 'no_function(me.p)' : `{ no_function(me.p)\n            ${z} }`},\n    }\n}\n\n`
    }
    // the game: all globals in one block behind the engine's own words
    let off = 4096, q = H + '// The game: every global of every script, one field each.\n\n'
    const roots2 = []
    for (const s of [...this.globals].sort((a, b) => sizeOf(b.t) - sizeOf(a.t))) { const z = sizeOf(s.t); if (!z) { this.errors.push(`global ${s.get} of type ${s.t.key}`); continue } off = Math.ceil(off / z) * z; s.off = off; off += z; if (isRef(s.t)) roots2.push(s.off) }
    for (const s of this.globals) q += this.accessorText('G', s.get, s.t, s.off, false) + this.accessorText('G', s.set, s.t, s.off, true)
    q += `pub const GAME_BYTES: u32 = ${Math.ceil(off / 8) * 8}\n`
    const table = (n, l, ty) => `pub const ${n}: [${ty}; ${l.length || 1}] = [${(l.length ? l : [0]).join(', ')}]\n`
    roots2.sort((a, b) => a - b); q += `pub const ROOTS: u32 = ${roots2.length}\n` + table('ROOT_AT', roots2, 'u32')
    for (let i = 0; i < k; i++) { refsAt.push(refs.length); refs.push(...(desc.get(i) ?? [])) } refsAt.push(refs.length)
    q += '// where the objects of each kind hold other objects, for the collector\n' + `pub const KINDS: u32 = ${k}\n` + table('KIND_FROM', refsAt, 'u32') + table('KIND_AT', refs, 'u16') + '// how many bytes an object of each kind has\n' + table('KIND_SIZE', Array.from({ length: k }, (_, i) => sizes.get(i) ?? 0), 'u16')
    const list = [...this.texts.keys()], units = [], at = [0]; for (const s of list) { for (let i = 0; i < s.length; i++) units.push(s.charCodeAt(i)); at.push(units.length) }
    let x = H + '// All fixed texts.\n\n' + `pub const TEXTS: u32 = ${list.length}\n` + table('TEXT_FROM', at, 'u32')
    // in pieces: one table of millions of letters is more than the compiler keeps in one place
    const PIECE = 32768, pieces = Math.max(1, Math.ceil(units.length / PIECE)); for (let i = 0; i < pieces; i++) x += table('TEXT_UNITS_' + i, units.slice(i * PIECE, (i + 1) * PIECE), 'u16')
    x += `pub fn text_unit(i: u32) -> u16 {\n    let k: u32 = i & ${PIECE - 1}u32\n    match i >> 15u32 {\n${Array.from({ length: pieces }, (_, i) => `        ${i === pieces - 1 ? '_' : i + 'u32'} => TEXT_UNITS_${i}[k],\n`).join('')}    }\n}\n`
    for (const [s, v] of this.texts) x += `pub const ${v.n}: u32 = ${v.i} // ${JSON.stringify(s.slice(0, 60))}\n`
    let st = ''; for (const s of this.structs.values()) st += `@derive(Copy)\npub struct ${s.bt} {\n${[...s.fields.values()].map((f) => `    pub ${f.name}: ${f.t.bt}\n`).join('')}}\n`
    files.set('kinds', t + st); files.set('closures', e); files.set('globals', q); files.set('texts', x)
    let bt = H + '// Runs once, in the order of the scripts.\n\n', n = 0, part = '', size = 0; const flush = () => { if (part) { bt += `@inline(never)\n@overflow(wrap)\npub fn start__${n++}(g: G) ${NEEDS} {\n${part}}\n`; part = ''; size = 0 } }
    for (const v of this.fnValues.values()) { part += `    g.${v.slot.set}(Ref.of(${v.env.bt}.new(g).p))\n`; if (++size > 60) flush() } flush()
    for (const b of boots) { part += b.text; if ((size += b.text.length) > 4000) flush() } flush()
    bt += `pub fn start__(g: G) ${NEEDS} {\n${Array.from({ length: n }, (_, i) => `    start__${i}(g)\n`).join('')}}\n`; files.set('start', bt)
    for (const [m, l] of this.out) { const k = 'm_' + snake(m); files.set(k, (files.get(k) ?? H) + l.join('\n') + '\n') }
    return files
  }
  zeroOf(bt) { return bt === 'void' ? '' : bt === 'bool' ? 'false' : bt === 'f64' || bt === 'f32' ? '0.0' : /^[iu]\d+$/.test(bt) ? `0${bt}` : (() => { const s = [...this.structs.values()].find((q) => q.bt === bt); return s ? `${bt} { ${[...s.fields.values()].map((f) => `${f.name}: ${this.zeroOf(f.t.bt)}`).join(', ')} }` : `${bt}.of(${ADR.zero})` })() }
  // the row of a kind may not take the name of another kind
  rowName(cls) { return (this.rows ??= new Map()).get(cls) ?? (this.rows.set(cls, this.typeNames.fresh(cls + 'Row')), this.rows.get(cls)) }
  rowText(cls, list) { return `@repr(C)\n@derive(Copy)\npub struct ${this.rowName(cls)} { ${list.map(([n, t]) => `pub ${n}: ${isRef(t) ? ADR.bt : t === T.bool ? 'u8' : t.bt}`).join(', ')} }\n` }
  // One field: address and distance, nothing else. (A whole row read and written back came to the same machine code, but only after the optimiser had taken thousands of lines apart at every place of use.)
  accessorText(cls, n, t, off, write, fresh) {
    const m = memOf(t)
    if (!write) return `@inline(always)\npub fn ${cls}.${n}(me: ${cls}) -> ${t.bt} needs { std.Unsafe } { ${isRef(t) ? `${t.bt}.of(peek_${m}(me.p, ${off}u32))` : `peek_${m}(me.p, ${off}u32)`} }\n`
    return `@inline(always)\npub fn ${cls}.${n}(me: ${cls}, v: ${t.bt}) needs { std.Unsafe } {\n    poke_${m}(me.p, ${off}u32, v${isRef(t) ? '.p' : ''})\n${isRef(t) && !fresh && cls !== 'G' ? `    if v.p != ${ADR.zero} { aged(me.p, v.p) }\n` : ''}}\n`
  }
}

// ================================================================ the inside of one function
const FOLD = { isReference: (t) => isRef(t), isFloat: (t) => isFloat(t), isInteger: (t) => isInt(t), isBoolean: (t) => t === T.bool, isString: (t) => t.k === 'str', isFunction: (t) => t.k === 'fn', isNullable: (t) => isRef(t), isDyn: (t) => t.k === 'cls' && t.d.name === 'Dyn' }
const TR = R('true', T.bool, ATOM, { konst: true }), FA = R('false', T.bool, ATOM, { konst: false })
class Body {
  constructor(cc, env, ret, up) { this.cc = cc; this.env = env; this.ret = ret; this.up = up; this.names = new Names(); this.scopes = [new Map()]; this.lines = []; this.depth = 1; this.caps = null; this.loops = []; this.narrow = [] }
  no(n, t) { this.cc.no(this.env.file, n, t) }
  type(n) { return this.cc.type(n, this.env) }
  line(s) { this.lines.push('    '.repeat(this.depth) + s) }
  text() { return this.lines.map((l) => l + '\n').join('') }
  // statements inside an expression: `({ ... value })`
  inner(f) { const l = this.lines, d = this.depth; this.lines = []; this.depth++; const r = f(); const s = this.lines; this.lines = l; this.depth = d; const pad = '    '.repeat(d + 1); if (!s.length) return r; return R(`({ ${s.map((x) => x.trimStart()).join(`\n${pad}`)}\n${pad}${r.s} })`, r.t) }
  declare(name, t) { const s = snake(name), v = { s: this.names.fresh(s), t }; this.scopes.at(-1).set(name, v); return v }
  temp(b = 't') { return this.names.fresh(b + '_') }
  look(name) { for (let i = this.scopes.length - 1; i >= 0; i--) { const v = this.scopes[i].get(name); if (v) return v } if (this.caps) { let c = this.caps.get(name); if (c) return c; const o = this.outer.look(name); if (o) { c = { s: this.names.fresh(o.s), t: o.t, from: o, captured: true }; this.caps.set(name, c); return c } } return null }
  self() { if (this.me) return this.me; if (this.caps) { let c = this.caps.get('this'); if (c) return c; const o = this.outer.self(); if (o) { c = { s: this.names.fresh('own'), t: o.t, from: o, captured: true }; this.caps.set('this', c); return c } } return null }
  params(list, types) {
    const set = new Set(), out = []; const body = (n) => { if (!n || typeof n !== 'object') return; if (Array.isArray(n)) { n.forEach(body); return } if (n.k === 'assign' && n.l.k === 'id') set.add(n.l.name); if (n.k === 'step' && n.e.k === 'id') set.add(n.e.name); for (const k in n) if (typeof n[k] === 'object' && k !== 'type') body(n[k]) }
    if (this.bodyNode) body(this.bodyNode)
    list.forEach((p, i) => { const v = this.declare(p.name, types[i]); out.push(`${v.s}: ${types[i].bt}`); v.param = true })
    return out
  }
  // a parameter that is written to becomes a local first
  writable(v) { if (v.captured) return v.s; if (v.param) { v.param = false; const n = this.names.fresh(v.s); this.lines.splice(this.head ?? 0, 0, `    let ${n}: ${v.t.bt} = ${v.s}`); const old = v.s; v.s = n; v.was = old; this.renamed = true } return v.s }
  finish(node) { if (this.ret !== T.void && !(node && this.ends(node))) this.line(this.cc.zeroOf(this.ret.bt)) }
  ends(n) { if (!n) return false; if (n.k === 'return' || n.k === 'throw' || n.k === 'arrowvalue') return true; if (n.k === 'block') return n.list.length > 0 && this.ends(n.list.at(-1)); if (n.k === 'if') return !!n.b && this.ends(n.a) && this.ends(n.b); return false }

  // ---------------------------------------------------------------- statements
  block(list) { this.scopes.push(new Map()); this.writes(list); for (const s of list) if (this.S(s) === 'end') break; this.scopes.pop() }
  writes(list) { // parameters written to anywhere get their local before the first line
    if (this.checked_) return; this.checked_ = true; const names = new Set(), seen = (n) => { if (!n || typeof n !== 'object') return; if (Array.isArray(n)) { for (const x of n) seen(x); return } if (n.k === 'assign' && n.l.k === 'id') names.add(n.l.name); else if (n.k === 'step' && n.e.k === 'id') names.add(n.e.name); if (n.k === 'arrow') return; for (const k in n) { const v = n[k]; if (v && typeof v === 'object' && k !== 'type' && k !== 'targs') seen(v) } }; seen(list)
    for (const s of this.scopes) for (const [n, v] of s) if (v.param && names.has(n)) { const old = v.s; v.s = this.names.fresh(old); v.param = false; this.line(`let ${v.s}: ${v.t.bt} = ${old}`) }
  }
  S(n) {
    switch (n.k) {
      case 'block': this.block(n.list); return this.ends(n) ? 'end' : undefined
      case 'var': for (const v of n.list) {
        const want = v.type ? this.type(v.type) : null
        if (!v.init) { const l = this.declare(v.name, want); this.line(`let ${l.s}: ${want.bt} = ${this.cc.zeroOf(want.bt)}`); continue }
        const r = this.E(v.init, want), t = want ?? (r.t.k === 'null' ? this.no(v, 'null without a type') : r.t), c = this.conv(r, t, v), l = this.declare(v.name, t); this.line(`let ${l.s}: ${t.bt} = ${c.s}`)
      } return
      case 'expr': this.X(n.e); return
      case 'arrowvalue': if (this.ret === T.void) { this.X(n.e); return } // falls through
      case 'return': if (!n.e) { this.line('return'); return 'end' } if (this.ret === T.void) { this.X(n.e); this.line('return'); return 'end' } this.line(`return ${this.conv(this.E(n.e, this.ret), this.ret, n).s}`); return 'end'
      case 'throw': { const a = n.e.k === 'new' || n.e.k === 'call' ? n.e.args[0] : null; if (n.e.k === 'call' && n.e.f.k === 'id' && n.e.f.name !== 'Error') { this.X(n.e); this.line('stop_here(g)') } else this.line(`stop_with(g, ${a ? this.conv(this.E(a, T.str), T.str, n).s : this.cc.text('')})`); this.line(this.ret === T.void ? 'return' : `return ${this.cc.zeroOf(this.ret.bt)}`); return 'end' }
      case 'if': return this.If(n)
      case 'while': { const c = this.C(n.c); if (c.konst === false) return; this.line(`while ${c.s} {`); this.loop(n.body); this.line('}'); return c.konst === true && !this.breaks(n.body) ? 'end' : undefined }
      case 'do': { const f = this.temp('once'); this.line(`let ${f}: bool = true`); const has = this.has(n.body, 'continue'); if (has) { const c = this.C(n.c); this.line(`while ${f} || ${wrap(c, 3)} {`); this.line(`    ${f} = false`); this.loop(n.body); this.line('}') } else { this.line(`while ${f} {`); this.depth++; this.loops.push('loop'); this.scopes.push(new Map()); for (const s of n.body.k === 'block' ? n.body.list : [n.body]) this.S(s); this.line(`${f} = ${this.C(n.c).s}`); this.scopes.pop(); this.loops.pop(); this.depth--; this.line('}') } return }
      case 'for': {
        this.scopes.push(new Map()); if (n.init) this.S(n.init)
        if (this.has(n.body, 'continue') && n.step) {
          const f = this.temp('later'); this.line(`let ${f}: bool = false`); this.line('while true {'); this.depth++; this.line(`if ${f} {`); this.depth++; this.X(n.step); this.depth--; this.line('}'); this.line(`${f} = true`)
          if (n.c) { const c = this.C(n.c); this.line(`if !${wrap(c, 13)} { break }`) } this.depth--; this.loop(n.body); this.line('}')
        } else { const c = n.c ? this.C(n.c) : TR; this.line(`while ${c.s} {`); this.loop(n.body, n.step); this.line('}') }
        this.scopes.pop(); return
      }
      case 'break': if (this.loops.at(-1) === 'switch') { this.no(n, 'break out of the middle of a switch') } this.line('break'); return 'end'
      case 'continue': if (this.loops.includes('wrapped')) this.no(n, 'continue out of a switch'); this.line('continue'); return 'end'
      case 'switch': return this.Switch(n)
      case 'func': this.no(n, 'a function inside a function')
    }
    this.no(n, `statement ${n.k}`)
  }
  loop(body, step) { this.depth++; this.loops.push('loop'); this.scopes.push(new Map()); let end; for (const s of body.k === 'block' ? body.list : [body]) if ((end = this.S(s)) === 'end') break; if (step && end !== 'end') this.X(step); this.scopes.pop(); this.loops.pop(); this.depth-- }
  has(n, k) { if (!n || typeof n !== 'object') return false; if (Array.isArray(n)) return n.some((x) => this.has(x, k)); if (n.k === k) return true; if (n.k === 'while' || n.k === 'for' || n.k === 'do' || n.k === 'arrow' || (k === 'break' && n.k === 'switch')) return false; return ['list', 'a', 'b', 'body', 'cases'].some((q) => n[q] && this.has(n[q], k)) }
  breaks(n) { return this.has(n, 'break') }
  If(n) {
    const c = this.C(n.c)
    if (c.konst === true) return this.S(n.a)
    if (c.konst === false) return n.b ? this.S(n.b) : undefined
    const arm = (s, nar) => { this.depth++; if (nar) this.narrow.push(nar); this.scopes.push(new Map()); for (const x of s.k === 'block' ? s.list : [s]) if (this.S(x) === 'end') break; this.scopes.pop(); if (nar) this.narrow.pop(); this.depth-- }
    this.line(`if ${c.s} {`); arm(n.a, this.narrowed(n.c))
    let b = n.b
    while (b && b.k === 'if') { const d = this.C(b.c); if (d.konst !== undefined || d.s.includes('\n')) break; this.line(`} else if ${d.s} {`); arm(b.a, this.narrowed(b.c)); b = b.b }
    if (b && !(b.k === 'block' && !b.list.length)) { this.line('} else {'); arm(b) } this.line('}')
    return this.ends(n) ? 'end' : undefined
  }
  narrowed(c) { while (c.k === 'bin' && c.op === '&&') { const l = this.narrowed(c.l); if (l) return l; c = c.r } return c.k === 'isa' && c.e.k === 'id' ? [c.e.name, this.type(c.type)] : null }
  Switch(n) {
    const v = this.E(n.e, null); let s = v.s; if (!simple(s)) { const t = this.temp('pick'); this.line(`let ${t}: ${v.t.bt} = ${v.s}`); s = t }
    const groups = []; let keys = [], dflt = false
    for (const c of n.cases) { if (c.e) keys.push(c.e); else dflt = true; if (!c.list.length) continue; groups.push({ keys, dflt, list: c.list }); keys = []; dflt = false }
    // each part must leave by itself, a trailing `break` is that
    const strip = (l) => { if (!l.length) return [l, false]; const z = l.at(-1); if (z.k === 'break') return [l.slice(0, -1), true]; if (z.k === 'block') { const [m, ok] = strip(z.list); return [[...l.slice(0, -1), { ...z, list: m }], ok] } return [l, this.ends(z) || z.k === 'continue'] }
    groups.forEach((g, i) => { const [l, ok] = strip(g.list); g.list = l; if (!ok && i < groups.length - 1) this.no(n, 'a case runs on into the next') })
    const inside = groups.some((g) => this.has(g.list, 'break'))
    if (inside) { if (groups.some((g) => this.has(g.list, 'continue'))) this.no(n, 'break and continue in one switch'); this.line('while true {'); this.depth++; this.loops.push('loop') }
    const last = groups.find((g) => g.dflt); let first = true
    for (const g of groups) { if (g === last) continue; const c = g.keys.map((k) => { const q = this.conv(this.E(k, v.t), v.t, k); return v.t.k === 'str' ? `same_text(${s}, ${q.s})` : `${s} == ${wrap(q, 6)}` }).join(' || '); this.line(`${first ? '' : '} else '}if ${c} {`); first = false; this.depth++; this.block(g.list); this.depth-- }
    if (last?.list.length) { if (!first) this.line('} else {'); this.depth += first ? 0 : 1; this.block(last.list); this.depth -= first ? 0 : 1 } if (!first) this.line('}')
    if (inside) { this.line('break'); this.loops.pop(); this.depth--; this.line('}') }
    return undefined
  }
  // an expression whose value nobody wants
  X(n) {
    if (n.k === 'assign') return this.assign(n, false)
    if (n.k === 'step') return this.step(n, false)
    if (n.k === 'seq') { for (const e of n.list) this.X(e); return }
    if (n.k === 'nn' || n.k === 'null') return n.e && this.X(n.e)
    if (n.k === 'id' || n.k === 'num') return
    if (n.k === 'call' && n.f.k === 'super') { const p = this.cc.ctorInst(this.cc.baseOf(this.ci)).params; this.onSuper(this.args(this.cc.ctorInst(this.cc.baseOf(this.ci)), n.args, n)); return }
    const r = this.E(n, null); if (r.konst !== undefined) return; this.line(r.t === T.void ? r.s : `let _: ${r.t.bt} = ${r.s}`)
  }

  // ---------------------------------------------------------------- conversions
  conv(r, to, node) {
    const f = r.t; if (f === to) return r
    if (to === T.void) this.no(node, 'a value where none is wanted')
    if (isRef(f) && isRef(to)) { if (f.k === 'null') return R(`${to.bt}.of(${ADR.zero})`, to); if (f.bt === to.bt) return { ...r, t: to }; return R(`${to.bt}.of(${atom(r)}.p)`, to) }
    if (isNum(f) && isNum(to)) { if (isFloat(f) && isInt(to)) this.no(node, `${f.k} does not fit ${to.k}`); return R(`${this.recv(r)}.to_${to.k}()`, to) }
    if (f === T.bool && isNum(to)) return isFloat(to) ? R(`if ${r.s} { 1.0 } else { 0.0 }`, to, 0) : R(`if ${r.s} { 1${to.k} } else { 0${to.k} }`, to, 0)
    this.no(node, `${f.key} where ${to.key} is wanted`)
  }
  recv(r) { return /^-?\d[\w.]*$/.test(r.s) ? `(${r.s}${/[a-z]\d+$/.test(r.s) ? '' : r.t.k})` : atom(r) }
  cast(r, to, node) {
    const f = r.t; if (f === to) return r
    if (isNum(f) && isNum(to)) return R(`${this.recv(r)}.to_${to.k}()`, to)
    if (to === T.bool && isNum(f)) return R(`${wrap(r, 6)} != ${isFloat(f) ? '0.0' : '0' + f.k}`, to, 5)
    if (isRef(f) && to === T.u64) return R(`up(${atom(r)}.p)`, to)
    return this.conv(r, to, node)
  }
  C(n) { // a condition
    const r = this.E(n, null)
    if (r.t === T.bool) return r
    if (isRef(r.t)) return R(`${atom(r)}.p != ${ADR.zero}`, T.bool, 5)
    if (isInt(r.t)) return R(`${wrap(r, 6)} != 0${r.t.k}`, T.bool, 5)
    if (isFloat(r.t)) return R(`is_yes(${r.s})`, T.bool)
    this.no(n, `${r.t.key} as a condition`)
  }

  // ---------------------------------------------------------------- expressions
  E(n, want) {
    switch (n.k) {
      case 'num': return this.num(n, want)
      case 'str': return R(this.cc.text(n.v), T.str)
      case 'bool': return n.v ? TR : FA
      case 'null': return want && isRef(want) ? R(`${want.bt}.of(${ADR.zero})`, want) : R(`Ref.of(${ADR.zero})`, T.null)
      case 'this': { const m = this.self(); if (!m) this.no(n, 'this outside a class'); return R(m.s, m.t) }
      case 'nn': { const r = this.E(n.e, want); if (this.cc.opts.checked && r.t.k === 'cls') return R(`${atom(r)}.nn(${this.env.file.index * 1000000 + this.cc.line(this.env.file, n.at)}u32)`, r.t); return r }
      case 'id': return this.id(n, want)
      case 'un': return this.unary(n, want)
      case 'bin': return this.binary(n, want)
      case 'cond': return this.choice(n, want)
      case 'seq': return this.inner(() => { for (const e of n.list.slice(0, -1)) this.X(e); return this.E(n.list.at(-1), want) })
      case 'assign': return this.assign(n, true)
      case 'step': return this.step(n, true)
      case 'cast': { const t = this.type(n.type); if (n.e.k === 'num' && isNum(t)) { if (isInt(t) && /[.e]/i.test(n.e.v) && !/^0x/i.test(n.e.v)) return this.cast(this.E(n.e, T.f64), t, n); return this.num(n.e, t) } return this.cast(this.E(n.e, isRef(t) ? t : null), t, n) }
      case 'isa': { const r = this.E(n.e, null), t = this.type(n.type); if (t.k === 'obj') return R(`${atom(r)}.p != ${ADR.zero}`, T.bool, 5); if (t.k !== 'cls') this.no(n, `instanceof ${t.key}`); if (t.args.length) { const v = this.cc.variant(t); return R(`is_kind(${atom(r)}.p, ID_${v.name}, ID_${v.name})`, T.bool) } t.ci.asked = true; const N = t.bt.toUpperCase(); return R(`is_kind(${atom(r)}.p, ID_${N}, HI_${N})`, T.bool) }
      case 'new': return this.make(n)
      case 'object': return this.object(n, want)
      case 'array': return this.array(n, want)
      case 'arrow': return this.arrow(n, want)
      case 'field': return this.field(n)
      case 'index': { const o = this.E(n.o, null), i = this.E(n.i, null); return this.at(o, i, n) }
      case 'call': return this.call(n, want)
    }
    this.no(n, `expression ${n.k}`)
  }
  num(n, want) {
    const v = n.v, hex = /^-?0[xb]/i.test(v)
    let t = want && isNum(want) ? want : hex ? (BigInt(v.replace('-', '')) > 0x7fffffffn ? (BigInt(v.replace('-', '')) > 0xffffffffn ? T.i64 : T.u32) : T.i32) : /[.e]/i.test(v) ? T.f64 : (Math.abs(+v) > 2147483647 && +v !== -2147483648 ? T.i64 : T.i32)
    if (isInt(t) && !hex && /[.e]/i.test(v)) t = T.f64
    if (isFloat(t)) { const x = hex ? Number(BigInt(v)) : Number(v); const s = f64Text(x); return R(t === T.f32 ? (/^-?\d/.test(s) ? s + 'f32' : `${s}.to_f32()`) : want ? s : s + (/^-?\d/.test(s) ? 'f64' : ''), t, s[0] === '-' ? 13 : ATOM, { lit: x }) }
    let b = hex ? BigInt(v.replace('-', '')) * (v[0] === '-' ? -1n : 1n) : BigInt(v); if (!isSigned(t)) b = BigInt.asUintN(bits(t), b); else if (b >= 1n << BigInt(bits(t) - 1)) b = BigInt.asIntN(bits(t), b)
    return R(`${b}${t.k}`, t, b < 0n ? 13 : ATOM)
  }
  id(n, want) {
    const nar = this.narrow.findLast((x) => x[0] === n.name), v = this.look(n.name)
    if (v) { if (nar && nar[1] !== v.t) return R(`${nar[1].bt}.of(${v.s}.p)`, nar[1]); return R(v.s, v.t) }
    if (n.name === 'ASC_FEATURE_SIMD') return FA
    if (n.name === 'NaN') return R(want === T.f32 ? 'std.f32.NAN' : 'std.f64.NAN', want === T.f32 ? T.f32 : T.f64)
    if (n.name === 'Infinity') return R(want === T.f32 ? 'std.f32.INFINITY' : 'std.f64.INFINITY', want === T.f32 ? T.f32 : T.f64)
    const d = this.cc.find(this.env.file, n.name); if (!d) this.no(n, `unknown name ${n.name}`)
    if (d.name === 'NIL' && d.k === 'var') return R('NIL', T.f64)
    if (d.k === 'func') return this.cc.fnValue(d, n, this, want)
    if (d.k !== 'var') this.no(n, `${n.name} is no value`)
    const g = this.cc.globalVar(d); return g.konst ? R(g.konst, g.t) : R(`g.${g.get}()`, g.t)
  }
  unary(n, want) {
    if (n.op === '!') { const c = this.C(n.e); if (c.konst !== undefined) return c.konst ? FA : TR; return R(`!${wrap(c, 13)}`, T.bool, 13) }
    const r = this.E(n.e, want && isNum(want) && isLit(n.e) ? want : null); if (!isNum(r.t)) this.no(n, `${n.op} on ${r.t.key}`)
    if (n.op === '+') return r
    if (n.op === '~') { const t = bits(r.t) < 32 ? T.i32 : r.t, q = this.conv(r, t, n); return R(`~${wrap(q, 14)}`, t, 13) }
    if (isInt(r.t) && !isSigned(r.t)) return R(`(0${r.t.k} - ${wrap(r, 12)})`, r.t)
    return R(`-${wrap(r, 14)}`, r.t, 13)
  }
  binary(n, want) {
    const { op } = n
    if (op === '&&' || op === '||') {
      const a = this.C(n.l); if (a.konst !== undefined) return op === '&&' ? (a.konst ? this.C(n.r) : FA) : (a.konst ? TR : this.C(n.r))
      const nar = op === '&&' ? this.narrowed(n.l) : null; if (nar) this.narrow.push(nar); const b = this.C(n.r); if (nar) this.narrow.pop()
      if (b.konst !== undefined && b.konst === (op === '&&')) return a
      return R(`${wrap(a, PREC[op])} ${op} ${wrap(b, PREC[op] + 1)}`, T.bool, PREC[op])
    }
    if (op === '??') { const a = this.E(n.l, want); return this.inner(() => { let s = a.s; if (!simple(s)) { s = this.temp('or'); this.line(`let ${s}: ${a.t.bt} = ${a.s}`) } const b = this.conv(this.E(n.r, a.t), a.t, n); return R(`(if ${s}.p != ${ADR.zero} { ${s} } else { ${b.s} })`, a.t) }) }
    const eq = op === '==' || op === '!=' || op === '===' || op === '!==', cmp = eq || op === '<' || op === '>' || op === '<=' || op === '>='
    if (eq && (n.l.k === 'null' || n.r.k === 'null')) { const r = this.E(n.l.k === 'null' ? n.r : n.l, null); if (r.t.k === 'null') return op[0] === '=' ? TR : FA; if (!isRef(r.t)) this.no(n, `${r.t.key} compared with null`); return R(`${atom(r)}.p ${op[0]}= ${ADR.zero}`, T.bool, 5) }
    let a, b; const w = cmp ? null : want && isNum(want) ? want : null
    if (isLit(n.l) && !isLit(n.r)) { b = this.E(n.r, null); a = this.E(n.l, isNum(b.t) ? b.t : null) } else { a = this.E(n.l, isLit(n.l) ? w : null); b = this.E(n.r, isLit(n.r) && isNum(a.t) ? a.t : a.t.k === 'null' ? null : isRef(a.t) ? a.t : null) }
    if (eq) {
      const no = op[0] === '!'
      if (a.t.k === 'str' && b.t.k === 'str' && op.length === 2) return no ? R(`!same_text(${a.s}, ${b.s})`, T.bool, 13) : R(`same_text(${a.s}, ${b.s})`, T.bool)
      if (isRef(a.t) && isRef(b.t)) return R(`${atom(a)}.p ${op.slice(0, 2)} ${atom(b)}.p`, T.bool, 5)
      if (a.t === T.bool && b.t === T.bool) { if (a.konst !== undefined && b.konst !== undefined) return (a.konst === b.konst) !== no ? TR : FA; return R(`${wrap(a, 6)} ${op.slice(0, 2)} ${wrap(b, 6)}`, T.bool, 5) }
    }
    if (op === '+' && a.t.k === 'str') { const q = b.t.k === 'str' ? b : isInt(b.t) ? R(`int_text(g, ${this.cast(b, T.i64).s})`, T.str) : this.no(n, `text + ${b.t.key}`); return R(`join_text(g, ${a.s}, ${q.s})`, T.str) }
    if (a.t === T.bool && b.t === T.bool && /^[&|^]$/.test(op)) return R(op === '&' ? `${wrap(a, 3)} && ${wrap(b, 4)}` : op === '|' ? `${wrap(a, 2)} || ${wrap(b, 3)}` : `${wrap(a, 6)} != ${wrap(b, 6)}`, T.bool, op === '&' ? 3 : op === '|' ? 2 : 5)
    if (a.t === T.bool) a = this.conv(a, isNum(b.t) ? b.t : T.i32, n); if (b.t === T.bool) b = this.conv(b, isNum(a.t) ? a.t : T.i32, n)
    if (!isNum(a.t) || !isNum(b.t)) this.no(n, `${a.t.key} ${op} ${b.t.key}`)
    if (op === '<<' || op === '>>' || op === '>>>') {
      let t = bits(a.t) < 32 ? T.i32 : a.t; a = this.conv(a, t, n)
      if (op === '>>>' && isSigned(t)) { const u = T['u' + bits(t)]; return R(`(${wrap(this.cast(a, u), 10)} >> ${wrap(this.cast(b, u), 11)}).to_${t.k}()`, t) }
      return R(`${wrap(a, 10)} ${op.slice(0, 2)} ${wrap(this.cast(b, t), 11)}`, t, 10)
    }
    const t = wider(a.t, b.t); a = this.conv(a, t, n); b = this.conv(b, t, n)
    if (op === '%' && isFloat(t)) return R(`remainder(${a.s}, ${b.s})`, t)
    const p = PREC[op.slice(0, 2)] ?? PREC[op]; return R(`${wrap(a, cmp ? p + 1 : p)} ${eq ? op.slice(0, 2) : op} ${wrap(b, p + 1)}`, cmp ? T.bool : t, p)
  }
  choice(n, want) {
    const c = this.C(n.c); if (c.konst !== undefined) return this.E(c.konst ? n.a : n.b, want)
    const nar = this.narrowed(n.c); let a, b
    const A = (w) => { if (nar) this.narrow.push(nar); const r = this.arm(n.a, w); if (nar) this.narrow.pop(); return r }
    if (want && want !== T.void && !(isNum(want) && !isLit(n.a) && !isLit(n.b))) { a = A(want); b = this.arm(n.b, want) } else if (isLit(n.a) || n.a.k === 'null') { b = this.arm(n.b, null); a = A(b.t) } else { a = A(null); b = this.arm(n.b, a.t.k === 'null' ? null : a.t) }
    let t = want && isRef(want) ? want : a.t.k === 'null' ? b.t : a.t; if (isNum(a.t) && isNum(b.t)) t = a.t === b.t ? a.t : wider(a.t, b.t); else if (a.t === T.bool && b.t !== T.bool) t = b.t; else if (a.t.k === 'cls' && b.t.k === 'cls' && !(want && isRef(want)) && a.t.ci !== b.t.ci && this.cc.isA(a.t.ci, b.t.ci)) t = b.t
    if (a.t === T.void) return R(`if ${c.s} { ${a.s} } else { ${b.s} }`, T.void, 0)
    return R(`if ${c.s} { ${this.conv(a, t, n).s} } else { ${this.conv(b, t, n).s} }`, t, 0)
  }
  arm(n, w) { return this.E(n, w) }
  at(o, i, n) {
    if (o.t.k === 'arr') return R(`${o.t.e === T.str || isRef(o.t.e) ? `${o.t.e.bt}.of(item_ref(${o.s}, ${this.cast(i, T.i32, n).s}))` : `item_${memOf(o.t.e)}(${o.s}, ${this.cast(i, T.i32, n).s})`}`, o.t.e)
    if (o.t.k === 'cls') { const m = this.cc.method(o.t.ci, '__get'); if (m) return this.callMethod(o, m, [i], [], n) }
    this.no(n, `[ ] on ${o.t.key}`)
  }

  // ---------------------------------------------------------------- places
  place(n) {
    if (n.k === 'nn') return this.place(n.e)
    const keep = (r, b) => { if (simple(r.s) || /^-?[\d.]+\w*$/.test(r.s)) return r; const t = this.temp(b); this.line(`let ${t}: ${r.t.bt} = ${r.s}`); return R(t, r.t) }
    if (n.k === 'id') {
      const v = this.look(n.name); if (v) { if (v.captured) this.no(n, `${n.name} is written inside a closure without a cell`); return { t: v.t, get: () => R(v.s, v.t), set: (s) => `${v.s} = ${s}` } }
      const d = this.cc.find(this.env.file, n.name); if (d?.k !== 'var') this.no(n, `${n.name} cannot be written`); const g = this.cc.globalVar(d); if (g.konst) this.no(n, `${n.name} is constant`)
      return { t: g.t, get: () => R(`g.${g.get}()`, g.t), set: (s) => `g.${g.set}(${s})` }
    }
    if (n.k === 'field') {
      const o0 = this.E(n.o, null)
      if (o0.t.k === 'struct') { const f = o0.t.fields.get(n.name); if (!f || !simple(o0.s)) this.no(n, `field ${n.name} of a value`); return { t: f.t, get: () => R(`${o0.s}.${f.name}`, f.t), set: (s) => `${o0.s}.${f.name} = ${s}` } }
      if (o0.t.k !== 'cls') this.no(n, `field ${n.name} of ${o0.t.key}`)
      const f = this.cc.layout(o0.t.ci).get(n.name)
      if (!f) { const m = this.cc.method(o0.t.ci, 'set ' + n.name); if (!m) this.no(n, `${o0.t.key} has no field ${n.name}`); const o = keep(o0, 'on'); return { t: this.cc.methodInst(m.ci, m.m).params[0], get: () => this.field({ ...n, ready: o }), set: (s) => this.callMethod(o, m, [R(s, this.cc.methodInst(m.ci, m.m).params[0])], [], n).s } }
      const t = this.fieldType(o0.t, n.name), late = { o: null }
      return { t, once: () => { late.o = keep(o0, 'on') }, get: () => this.readField(late.o ?? o0, f, t), set: (s) => `${atom(late.o ?? o0)}.${this.cc.accessor(o0.t.ci, f, true)}(${f.t.bt === t.bt ? s : `${f.t.bt}.of(${/^[\w.]+(\(.*\))?$/.test(s) ? s : `(${s})`}.p)`})` }
    }
    if (n.k === 'index') {
      const o0 = this.E(n.o, null), i0 = this.E(n.i, null), late = { o: null, i: null }
      if (o0.t.k === 'cls') { const m = this.cc.method(o0.t.ci, '__set'); if (!m) this.no(n, `[ ] = on ${o0.t.key}`); const o = keep(o0, 'on'), i = keep(i0, 'at'), t = this.at(o, i, n).t; return { t, get: () => this.at(o, i, n), set: (s) => this.callMethod(o, m, [i, R(s, t)], [], n).s } }
      if (o0.t.k !== 'arr') this.no(n, `[ ] on ${o0.t.key}`)
      return { t: o0.t.e, once: () => { late.o = keep(o0, 'on'); late.i = keep(i0, 'at') }, get: () => this.at(late.o ?? o0, late.i ?? i0, n), set: (s) => `set_item_${isRef(o0.t.e) ? 'ref' : memOf(o0.t.e)}(${(late.o ?? o0).s}, ${this.cast(late.i ?? i0, T.i32, n).s}, ${s}${isRef(o0.t.e) ? '.p' : ''})` }
    }
    this.no(n, `cannot write to ${n.k}`)
  }
  assign(n, value) {
    if (value) return this.inner(() => { const p = this.place(n.l); p.once?.(); const v = this.value(n, p), t = this.temp('now'); this.line(`let ${t}: ${p.t.bt} = ${v.s}`); this.line(p.set(t)); return R(t, p.t) })
    const p = this.place(n.l); if (n.op !== '=') p.once?.(); const v = this.value(n, p); const s = p.set(isRef(p.t) && v.p < ATOM ? `(${v.s})` : v.s); this.line(s)
  }
  value(n, p) { if (n.op === '=') return this.conv(this.E(n.r, p.t), p.t, n); return this.calc(p, n.op.slice(0, -1), n.r, n) }
  calc(p, op, rn, n) { const a = p.get(), b = this.E(rn, isLit(rn) && isNum(a.t) ? a.t : null); const r = this.two(a, op, b, n); return r.t === p.t ? r : this.cast(r, p.t, n) }
  two(a, op, b, n) { const key = Symbol(); this.ready ??= new Map(); const A = { k: 'ready', r: a, at: n.at }, B = { k: 'ready', r: b, at: n.at }; const E = this.E; this.E = (x, w) => (x.k === 'ready' ? x.r : E.call(this, x, w)); try { return this.binary({ k: 'bin', op, l: A, r: B, at: n.at }, null) } finally { this.E = E } }
  step(n, value) {
    const op = n.op[0], one = { k: 'num', v: '1', at: n.at }
    if (!value) { const p = this.place(n.e); p.once?.(); this.line(p.set(this.calc(p, op, one, n).s)); return }
    return this.inner(() => { const p = this.place(n.e); p.once?.(); const t = this.temp('was'); if (n.pre) { this.line(`let ${t}: ${p.t.bt} = ${this.calc(p, op, one, n).s}`); this.line(p.set(t)) } else { this.line(`let ${t}: ${p.t.bt} = ${p.get().s}`); this.line(p.set(this.calc({ t: p.t, get: () => R(t, p.t) }, op, one, n).s)) } return R(t, p.t) })
  }
  fieldType(t, name) { // the field as this very class sees it, with its own type arguments
    for (let c = t; c;) { const d = c.d, env = { file: d.file, tv: new Map(d.node.tps.map((p, i) => [p, c.args[i]])) }, f = d.node.fields.find((q) => q.name === name) ?? d.node.ctor?.params.find((q) => q.field && q.name === name); if (f) return f.type ? this.cc.type(f.type, env) : this.cc.layout(c.ci).get(name).t; c = d.node.base ? this.cc.type(d.node.base, env) : null }
    return null
  }
  readField(o, f, t) { return this.conv(R(`${atom(o)}.${this.cc.accessor(o.t.ci, f, false)}()`, f.t), t) }
  field(n) {
    if (n.o.k === 'id' && !this.look(n.o.name) && !n.ready) { const r = this.constant(n); if (r) return r }
    const o = n.ready ?? this.E(n.o, null), x = n.name
    if (o.t.k === 'struct') { const f = o.t.fields.get(x); if (!f) this.no(n, `no ${x} in ${o.t.key}`); return R(`${atom(o)}.${f.name}`, f.t) }
    if (o.t.k === 'str' && x === 'length') return R(`text_len(${o.s})`, T.i32)
    if (o.t.k === 'arr' && x === 'length') return R(`arr_len_${memOf(o.t.e)}(${o.s})`, T.i32)
    if (o.t.k === 'buf' && x === 'byteLength') return R(`buf_len(${o.s})`, T.i32)
    if (o.t.k !== 'cls') this.no(n, `field ${x} of ${o.t.key}`)
    const f = this.cc.layout(o.t.ci).get(x); if (f) return this.readField(o, f, this.fieldType(o.t, x))
    const m = this.cc.method(o.t.ci, 'get ' + x); if (m) return this.callMethod(o, m, [], [], n)
    this.no(n, `${o.t.key} has no field ${x}`)
  }
  constant(n) {
    const k = `${n.o.name}.${n.name}`, d = this.cc.find(this.env.file, n.o.name)
    if (d?.k === 'class') { const f = d.node.fields.find((q) => q.static && q.name === n.name); if (f) { const q = (d.statics ??= new Map()); let v = q.get(n.name); if (!v) { v = { k: 'var', node: { ...f, const: false }, file: d.file, name: d.name + '_' + n.name, module: d.module }; q.set(n.name, v) } const g = this.cc.globalVar(v); return R(`g.${g.get}()`, g.t) } }
    if (d) return null
    if (n.o.name === 'Math' && n.name === 'PI') return R('std.f64.PI', T.f64)
    return null
  }

  // ---------------------------------------------------------------- making things
  make(n) {
    const t = this.type(n.type)
    if (t.k === 'arr') return R(`new_arr_${isRef(t.e) ? 'ref' : memOf(t.e)}(g, ${this.cast(this.E(n.args[0], T.i32), T.i32, n).s})`, t)
    if (t.k === 'buf') return R(`new_buf(g, ${this.cast(this.E(n.args[0], T.i32), T.i32, n).s})`, t)
    if (t.k !== 'cls') this.no(n, `new ${t.key}`)
    const c = this.cc.ctorInst(t.ci); return this.stamp(R(`${t.bt}.new(g${this.args(c, n.args, n, this.preciseEnv(t, c)).map((a) => ', ' + a).join('')})`, t))
  }
  preciseEnv(t, c) { return null }
  stamp(r) { const v = r.t.k === 'cls' && r.t.variant; return v ? R(`${r.t.bt}.of(stamp(${atom(r)}.p, ID_${r.t.bt.toUpperCase()}, ID_${v.name}))`, r.t) : r }
  // the arguments of a call as text, defaults filled in
  args(f, list, n, precise) {
    const ps = f.node?.params ?? []; if (list.length > f.params.length) this.no(n, `${list.length} arguments, ${f.params.length} parameters`)
    return f.params.map((t, i) => { const w = precise?.[i] ?? t; let r; if (i < list.length) { const a = list[i]; r = a.t ? this.conv(a, w, n) : this.conv(this.E(a, w), w, n) } else { const p = ps[i]; if (!p.def) { if (isRef(t)) return `${t.bt}.of(${ADR.zero})`; if (p.opt) return this.cc.zeroOf(t.bt); this.no(n, `argument ${p.name} is missing`) } const b = new Body(this.cc, f.env, T.void, this); b.names = this.names; b.lines = this.lines; b.depth = this.depth; r = b.conv(b.E(p.def, t), t, n) } return this.conv(r, t, n).s })
  }
  object(n, want) {
    const t = n.type ? this.type(n.type) : want; if (!t || t.k !== 'cls') this.no(n, 'an object without a class')
    const ci = t.ci, fs = this.cc.layout(ci), given = new Map(n.fields.map((f) => [f.name, f.e]))
    return this.inner(() => {
      const o = this.temp('o'); const vals = n.fields.map((f) => { const d = fs.get(f.name); if (!d) this.no(n, `${t.key} has no field ${f.name}`); const ft = this.fieldType(t, f.name); return [d, this.conv(this.conv(this.E(f.e, ft), ft, n), d.t, n)] })
      const plain = this.cc.baseOf(ci)?.d.node.fields.length !== 0 || ci.d.node.ctor
      if (plain) { this.cc.ctorInst(ci); this.line(`let ${o}: ${t.bt} = ${t.bt}.new(g)`) } else {
        this.line(`let ${o}: ${t.bt} = ${this.cc.raw(ci)}`)
        for (const f of ci.d.node.fields) if (!f.static && f.init && !given.has(f.name) && !(f.init.k === 'null' || (f.init.k === 'num' && Number(f.init.v) === 0) || (f.init.k === 'bool' && !f.init.v))) { const b = new Body(this.cc, ci.env, T.void, this); b.names = this.names; b.lines = this.lines; b.depth = this.depth; const d = fs.get(f.name); this.line(`${o}.${this.cc.accessor(ci, d, true, true)}(${b.conv(b.E(f.init, d.t), d.t, n).s})`) }
      }
      for (const [d, v] of vals) this.line(`${o}.${this.cc.accessor(ci, d, true, true)}(${v.s})`)
      return R(o, t)
    })
  }
  array(n, want) {
    let t = want; if (t?.k === 'cls' && t.d.name === 'Array') { const a = this.array(n, arrOf(t.args[0])); const d = this.cc.find(this.env.file, 'arrayOf'); return this.conv(this.direct(this.cc.inst(d, [canon(t.args[0])]), [a], [], n), t, n) }
    if (!t || t.k !== 'arr') { const f = n.list.length ? this.E(n.list[0], null) : this.no(n, 'an empty list without a type'); t = arrOf(f.t) }
    const e = t.e, m = isRef(e) ? 'ref' : memOf(e)
    if (!n.list.length) return R(`new_arr_${m}(g, 0i32)`, t)
    const all = n.list.every((x) => x.k === 'num' || x.k === 'bool' || (x.k === 'null')), v = n.list.map((x) => { const r = this.conv(this.E(x, e), e, n); return isRef(e) ? `${atom(r)}.p` : r.s })
    if (all && v.length > 48) { const c = this.cc.constNames.fresh(`LIST_${++this.cc.dataNames}`); this.cc.emit(this.cc.moduleAt(this.env.file, n.at), `const ${c}: [${isRef(e) ? ADR.bt : e.bt}; ${v.length}] = [${v.join(', ')}]\n`); return R(`arr_of_${m}(g, ${c})`, t) }
    return R(`arr_of_${m}(g, [${v.join(', ')}])`, t)
  }
  arrow(n, want) {
    const cc = this.cc, w = want?.k === 'fn' ? want : null, params = n.params.map((p, i) => (p.type ? this.type(p.type) : w?.params[i] ?? this.no(n, 'a parameter without a type'))), ret = n.ret ? this.type(n.ret) : w?.ret ?? T.void
    const mod = cc.moduleAt(this.env.file, n.at), num = ++cc.arrows, base = this.owner ?? snake(mod)
    const c = new Body(cc, this.env, ret); c.outer = this; c.caps = new Map(); c.narrow = [...this.narrow]; c.names = new Names(['me']); c.ci = this.ci
    const ps = c.params(n.params, params)
    c.block(n.body.list); c.finish(n.body)
    // The captured values are read once at the start: they are copies, as in the source
    const caps = [...c.caps.values()], head = caps.map((v) => `    let ${v.s}: ${v.t.bt} = me.${v.s}()\n`).join('')
    const env = { caps: caps.map((v) => ({ n: v.s, t: v.t })), bt: cc.typeNames.fresh(cc.typeName(mod) + 'Do' + num), fn: cc.fnNames.fresh(`${snake(mod)}_do_${num}`), params, ret, module: mod }
    if (!this.dry) { cc.envs.push(env); cc.sig(params, ret).envs.push(env); cc.emit(mod, `@overflow(wrap)\npub fn ${env.fn}(me: ${env.bt}, g: G${ps.map((p) => ', ' + p).join('')})${ret === T.void ? '' : ` -> ${ret.bt}`} ${NEEDS} {\n${head}${c.text()}}\n`) }
    return R(`${env.bt}.new(g${caps.map((v) => ', ' + v.from.s).join('')})`, fnOf(params, ret))
  }

  // ---------------------------------------------------------------- calls
  call(n, want) {
    let f = n.f; while (f.k === 'nn') f = f.e
    if (f.k === 'id' && !this.look(f.name)) {
      const d = this.cc.find(this.env.file, f.name)
      if (!d) return this.builtin(n, f.name, want)
      if (d.k === 'func') return this.named(d, n, want)
      if (d.k === 'struct') { const t = this.cc.struct(d); if (!n.args.length) return R(this.cc.zeroOf(t.bt), t); return R(`${t.bt} { ${[...t.fields.values()].map((q, i) => `${q.name}: ${this.conv(this.E(n.args[i], q.t), q.t, n).s}`).join(', ')} }`, t) }
    }
    if (f.k === 'field') {
      if (f.o.k === 'id' && !this.look(f.o.name)) { const d = this.cc.find(this.env.file, f.o.name); if (!d) return this.library(n, f, want); if (d.k === 'class') { const ci = this.cc.cls(d, d.node.tps.map(() => T.obj)).ci, m = this.cc.method(ci, f.name); if (m?.m.static) { const i = this.cc.methodInst(m.ci, m.m); return R(`${i.full}(g${this.args(i, n.args, n).map((a) => ', ' + a).join('')})`, i.ret) } } }
      if (f.o.k === 'field' && f.o.o.k === 'id' && f.o.o.name === 'String') return this.library(n, { o: { name: 'String.UTF16' }, name: f.name }, want)
      if (f.o.k === 'super') { const m = this.cc.method(this.cc.baseOf(this.ci), f.name), me = this.self(); return this.callMethod(R(`${m.ci.bt}.of(${me.s}.p)`, m.ci.t), m, n.args, n.targs, n, true) }
      const o = this.E(f.o, null)
      if (o.t.k === 'str') return this.textCall(o, f.name, n)
      if (o.t.k === 'arr') { if (f.name === 'slice') return R(`arr_copy_${isRef(o.t.e) ? 'ref' : memOf(o.t.e)}(g, ${o.s})`, o.t); if (f.name === 'fill') return R(`arr_fill_${memOf(o.t.e)}(${o.s}, ${this.conv(this.E(n.args[0], o.t.e), o.t.e, n).s})`, T.void); this.no(n, `list.${f.name}`) }
      if (isNum(o.t) && f.name === 'toString') return R(isInt(o.t) ? `int_text(g, ${this.cast(o, T.i64).s})` : `number_text(g, ${o.s})`, T.str)
      if (o.t.k === 'cls') { const m = this.cc.method(o.t.ci, f.name); if (m) return this.callMethod(o, m, n.args, n.targs, n) }
      const r = this.field({ ...f, ready: o }); return this.through(r, n)
    }
    return this.through(this.E(f, null), n)
  }
  through(r, n) {
    if (r.t.k !== 'fn') this.no(n, `${r.t.key} is called`); const t = r.t, s = this.cc.sig(t.params, t.ret); if (n.args.length > t.params.length) this.no(n, 'too many arguments')
    const a = t.params.map((p, i) => { if (i >= n.args.length) return isRef(p) ? ADR.zero : p === T.f64 ? 'NIL' : this.no(n, 'an argument is missing'); const v = this.conv(this.E(n.args[i], p), p, n); return isRef(p) ? `${atom(v)}.p` : v.s })
    const q = `${s.name}(${r.s}, g${a.map((x) => ', ' + x).join('')})`; return isRef(t.ret) ? R(`${t.ret.bt}.of(${q})`, t.ret) : R(q, t.ret)
  }
  named(d, n, want) {
    const tps = d.node.tps; if (!tps.length) return this.direct(this.cc.inst(d, []), n.args, null, n)
    let tv = new Map(), ready = null
    if (n.targs) tps.forEach((p, i) => tv.set(p, this.type(n.targs[i]))); else {
      ready = []; const env = { file: d.file, tv }
      const open = (q) => q.k === 'fn' ? q.params.some(open) || open(q.ret) : (tps.includes(q.name) && !tv.has(q.name)) || q.args.some(open)
      const match = (q, t) => { if (!q || !t) return; if (q.k === 'fn') { if (t.k === 'fn') { q.params.forEach((x, i) => match(x, t.params[i])); match(q.ret, t.ret) } return } if (tps.includes(q.name)) { if (!tv.has(q.name) && t.k !== 'null') tv.set(q.name, t); return } if (q.name === 'StaticArray' && t.k === 'arr') return match(q.args[0], t.e); if (t.k !== 'cls') return; let c = t; while (c && c.d.name !== q.name) c = c.d.node.base ? this.cc.type(c.d.node.base, { file: c.d.file, tv: new Map(c.d.node.tps.map((p, i) => [p, c.args[i]])) }) : null; if (c) q.args.forEach((x, i) => match(x, c.args[i])) }
      const order = n.args.map((a, i) => i).sort((a, b) => isLit(n.args[a]) - isLit(n.args[b]))
      for (const i of order) { const p = d.node.params[i], w = p.type && !open(p.type) ? this.cc.type(p.type, env) : null; const r = this.E(n.args[i], w); ready[i] = r; if (p.type) match(p.type, r.t) }
      if (want) match(d.node.ret, want)
      for (const p of tps) if (!tv.has(p)) this.no(n, `${d.name}: ${p} stays unknown`)
    }
    const env = { file: d.file, tv }, precise = d.node.params.map((p) => this.cc.paramType(p, env)), ret = this.cc.type(d.node.ret, env), f = this.cc.inst(d, tps.map((p) => (d.file.file === 'probe' ? exact : canon)(tv.get(p))))
    return this.stamp(this.conv(this.direct(f, ready ?? n.args, null, n, precise), ret, n))
  }
  direct(f, list, _, n, precise) {
    if (f.native) { const a = this.args(f, list, n, precise), host = f.native[0] === 'host'; return R(host ? `Host.${f.name}(${a.map((x, i) => (isRef(f.params[i]) ? `adr(up((${x}).p))` : f.node.params[i].type?.name === 'usize' ? `adr(${x})` : f.params[i] === T.bool ? `flag(${x})` : x)).join(', ')})${f.node.ret?.name === 'usize' ? '.to_u64()' : ''}` : `${f.name}(g${a.map((x) => ', ' + x).join('')})`, f.ret) }
    return R(`${f.name}(g${this.args(f, list, n, precise).map((x) => ', ' + x).join('')})`, f.ret)
  }
  callMethod(o, { m, ci }, list, targs, n, exact) {
    const cc = this.cc, f = cc.methodInst(ci, m)
    // how this object's own type arguments see parameters and result
    let c = o.t; while (c.ci !== ci) c = cc.type(c.d.node.base, { file: c.d.file, tv: new Map(c.d.node.tps.map((p, i) => [p, c.args[i]])) })
    const env = { file: ci.d.file, tv: new Map(ci.d.node.tps.map((p, i) => [p, c.args[i]])) }, own = ci.d.node.tps.length > 0
    const precise = own ? m.params.map((p) => cc.paramType(p, env)) : null, ret = own ? cc.type(m.ret, env) : f.ret
    let name = f.full; const key = (m.getter ? 'get ' : m.setter ? 'set ' : '') + m.name
    if (!exact && cc.overridden(ci, m.name)) { const k = ci.bt + ' ' + key; let v = cc.vcalls.get(k); if (!v) cc.vcalls.set(k, v = { ci, name: key, f, full: `${ci.bt}.${ci.names.fresh('any_' + f.name)}`, arms: new Map() }); name = v.full }
    const a = this.args(f, list, n, precise), me = ci.bt === o.t.bt ? o : R(`${ci.bt}.of(${atom(o)}.p)`, ci.t), short = name.slice(name.indexOf('.') + 1)
    const q = this.conv(R(`${atom(me)}.${short}(g${a.map((x) => ', ' + x).join('')})`, f.ret), ret, n); return own && /^(clone|copy)/.test(m.name) ? this.stamp(q) : q
  }
  textCall(o, name, n) {
    const i = (k) => this.cast(this.E(n.args[k], T.i32), T.i32, n).s, s = (k) => this.conv(this.E(n.args[k], T.str), T.str, n).s
    switch (name) {
      case 'charCodeAt': return R(`unit_at(${o.s}, ${i(0)})`, T.i32)
      case 'substring': return R(`part_text(g, ${o.s}, ${i(0)}, ${n.args.length > 1 ? i(1) : '2147483647i32'})`, T.str)
      case 'indexOf': return R(`find_text(${o.s}, ${s(0)}, ${n.args.length > 1 ? i(1) : '0i32'})`, T.i32)
      case 'repeat': return R(`repeat_text(g, ${o.s}, ${i(0)})`, T.str)
      case 'toLowerCase': return R(`lower_text(g, ${o.s})`, T.str)
    }
    this.no(n, `text.${name}`)
  }
  library(n, f, want) {
    const lib = f.o.name, x = f.name, num = (k) => this.conv(this.E(n.args[k], T.f64), T.f64, n)
    if (lib === 'Math') {
      if (x === 'tanh') return R(`tanh_25(${num(0).s})`, T.f64) // as exp below: the old bits
      if (x === 'exp') return R(`exp_25(${num(0).s})`, T.f64) // the same bits as with Blood 0.0.25; 0.0.27 has another exp, and physics would part from the approved numbers
      const one = { sin: 'sin', cos: 'cos', tan: 'tan', asin: 'asin', acos: 'acos', atan: 'atan', tanh: 'tanh', exp: 'exp', log: 'ln', log2: 'log2', log10: 'log10', floor: 'floor', ceil: 'ceil', trunc: 'trunc', sqrt: 'sqrt', abs: 'abs' }[x]
      if (x === 'sin' || x === 'cos') return R(`fast_${x}(${num(0).s})`, T.f64)
      if (one) return R(`${this.recv(num(0))}.${one}()`, T.f64)
      if (x === 'atan2') return R(`std.f64.atan2(${num(0).s}, ${num(1).s})`, T.f64); if (x === 'pow') return R(`std.f64.pow(${num(0).s}, ${num(1).s})`, T.f64)
      if (x === 'min' || x === 'max') return R(`js_${x}(${num(0).s}, ${num(1).s})`, T.f64)
    }
    if (lib === 'memory') { const a = n.args.map((e, k) => this.cast(this.E(e, k === 1 && x === 'fill' ? T.u8 : T.u64), k === 1 && x === 'fill' ? T.u8 : T.u64, n).s); if (x === 'copy') return R(`copy_bytes(${a.join(', ')})`, T.void); if (x === 'fill') return R(`fill_bytes(${a.join(', ')})`, T.void) }
    if (lib === 'String') { const i = this.cast(this.E(n.args[0], T.i32), T.i32, n).s; if (x === 'fromCharCode') return R(`unit_text(g, ${i})`, T.str); if (x === 'fromCodePoint') return R(`sign_text(g, ${i})`, T.str) }
    if (lib === 'String.UTF16' && x === 'decodeUnsafe') return R(`units_text(g, ${this.cast(this.E(n.args[0]), T.u64, n).s}, ${this.cast(this.E(n.args[1]), T.u64, n).s})`, T.str)
    if (lib === 'Mathf') { const v = (k) => this.conv(this.E(n.args[k], T.f32), T.f32, n), q = { exp: 'exp', log: 'ln', sin: 'sin', cos: 'cos', tan: 'tan', sqrt: 'sqrt' }[x]; if (q) return R(`${this.recv(v(0))}.${q}()`, T.f32); if (x === 'pow') return R(`std.f32.pow(${v(0).s}, ${v(1).s})`, T.f32) }
    if (lib === 'console') return R(`say(g, ${this.conv(this.E(n.args[0], T.str), T.str, n).s})`, T.void)
    this.no(n, `${lib}.${x}`)
  }
  builtin(n, name, want) {
    const ty = n.targs?.length ? this.type(n.targs[0]) : null, a = n.args
    if (FOLD[name]) return FOLD[name](ty) ? TR : FA
    const V = (k, t) => { const w = t ?? ty; return w ? this.conv(this.E(a[k], w), w, n) : this.E(a[k], want && isNum(want) ? want : null) }
    switch (name) {
      case 'identity': return R(`name_of(g, ${atom(this.E(a[0], null))}.p)`, T.u32)
      case 'unchecked': return this.E(a[0], want)
      case 'changetype': { const r = this.E(a[0], isRef(ty) ? null : T.u64); if (ty === T.u64) return isRef(r.t) ? R(`up(${atom(r)}.p)`, T.u64) : this.cast(r, T.u64, n); if (isRef(ty)) return isRef(r.t) ? this.conv(r, ty, n) : R(`${ty.bt}.of(down(${this.cast(r, T.u64, n).s}))`, ty); return r }
      case 'reinterpret': { const r = this.E(a[0], isFloat(ty) ? T.u64 : null); if (ty === T.f64) return R(`std.f64.from_bits(${this.cast(r, T.u64, n).s})`, T.f64); if (ty === T.u64) return R(`${this.recv(r)}.to_bits()`, T.u64); if (ty === T.i64) return R(`${this.recv(r)}.to_bits().to_i64()`, T.i64); if (ty === T.f32) return R(`std.f32.from_bits(${this.cast(r, T.u32, n).s})`, T.f32); return R(`${this.recv(r)}.to_bits()${ty === T.u32 ? '' : `.to_${ty.k}()`}`, ty) }
      case 'floor': case 'ceil': case 'trunc': case 'sqrt': case 'abs': { const v = V(0); return isInt(v.t) ? R(`int_abs(${v.s})`, v.t) : R(`${this.recv(v)}.${name}()`, v.t) }
      case 'copysign': { const x = V(0), y = V(1, x.t); return R(`std.${x.t.k}.copysign(${x.s}, ${y.s})`, x.t) }
      case 'min': case 'max': { let x, y; if (ty) { x = V(0); y = V(1) } else if (isLit(a[0])) { y = this.E(a[1], null); x = this.conv(this.E(a[0], y.t), y.t, n) } else { x = this.E(a[0], null); y = this.conv(this.E(a[1], x.t), x.t, n) } return R(isFloat(x.t) ? `js_${name}${x.t === T.f32 ? '_f32' : ''}(${x.s}, ${y.s})` : `std.num.${name}(${x.s}, ${y.s})`, x.t) }
      case 'clz': return R(`${this.recv(this.cast(V(0), T['u' + bits(ty)], n))}.leading_zeros()${isSigned(ty) ? `.to_${ty.k}()` : ''}`, ty)
      case 'ctz': return R(`${this.recv(this.cast(V(0), T['u' + bits(ty)], n))}.trailing_zeros()${isSigned(ty) ? `.to_${ty.k}()` : ''}`, ty)
      case 'rotl': case 'rotr': { const x = V(0); return R(`${this.recv(x)}.rotate_${name === 'rotl' ? 'left' : 'right'}(${this.cast(this.E(a[1], ty), ty, n).s})`, ty) }
      case 'isNaN': { const v = V(0); return R(`${this.recv(v)}.is_nan()`, T.bool) }
      case 'isFinite': { const v = V(0); return R(`${this.recv(v)}.is_finite()`, T.bool) }
      case 'sizeof': return R(`${sizeOf(ty)}u64`, T.u64)
      case 'load': { const p = this.cast(this.E(a[0], T.u64), T.u64, n), off = a[1] ? ` + ${this.cast(this.E(a[1], T.u64), T.u64, n).s}` : ''; const s = `get_${memOf(ty)}(${p.s}${off})`; return isRef(ty) ? R(`${ty.bt}.of(${s})`, ty) : R(s, ty) }
      case 'store': { const p = this.cast(this.E(a[0], T.u64), T.u64, n), v = this.cast(this.E(a[1], ty), ty, n), off = a[2] ? ` + ${this.cast(this.E(a[2], T.u64), T.u64, n).s}` : ''; return R(`put_${memOf(ty)}(${p.s}${off}, ${v.s}${isRef(ty) ? '.p' : ''})`, T.void) }
      case 'parseFloat': return R(`parse_number(${this.conv(this.E(a[0], T.str), T.str, n).s})`, T.f64)
      case 'clock': return R('Host.clock()', T.f64)
      case 'time': return R('Host.time()', T.f64)
      case 'seed': return R('Host.seed()', T.f64)
      case '__collect': return R('g.want_collect()', T.void)
      case '__setMajorBudget': return R('g.budget(' + this.cast(this.E(a[0], T.u32), T.u32, n).s + ')', T.void)
    }
    if (T[name] && a.length === 1) return this.cast(this.E(a[0], null), T[name], n)
    this.no(n, `unknown function ${name}`)
  }
}
