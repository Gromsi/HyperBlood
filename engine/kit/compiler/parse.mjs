// AnimaScript parser for the Blood compiler: text -> tree. Only the part of the language the games use.
// Every node carries `at` (offset in the text) so that a refusal can name file and line.

const PUNCT = ['>>>=', '===', '!==', '>>>', '<<=', '>>=', '...', '=>', '==', '!=', '<=', '>=', '&&', '||', '??', '?.', '++', '--', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<', '>>']
const byFirst = {}
for (const p of PUNCT) (byFirst[p[0]] ??= []).push(p)
const ESC = { n: '\n', t: '\t', r: '\r', 0: '\0', b: '\b', f: '\f', v: '\v' }

export class SyntaxRefusal extends Error {}

// Token kinds: 1 name, 2 number, 3 text, 4 sign, 0 end
export function lex(src, file) {
  const kind = [], text = [], at = [], n = src.length
  let i = 0
  const word = /[A-Za-z_$\u0080-\uffff][\w$\u0080-\uffff]*/y, num = /0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:\d[\d_]*)?\.?\d[\d_]*(?:\.(?!\w))?(?:[eE][+-]?\d+)?/y
  const add = (k, t, a) => { kind.push(k); text.push(t); at.push(a) }
  while (i < n) {
    const c = src.charCodeAt(i)
    if (c === 32 || c === 10 || c === 9 || c === 13) { i++; continue }
    if (c === 47 && src[i + 1] === '/') { i = src.indexOf('\n', i); if (i < 0) i = n; continue }
    if (c === 47 && src[i + 1] === '*') { i = src.indexOf('*/', i) + 2; continue }
    word.lastIndex = i
    let m = word.exec(src)
    if (m) { add(1, m[0], i); i += m[0].length; continue }
    if ((c >= 48 && c <= 57) || (c === 46 && src.charCodeAt(i + 1) >= 48 && src.charCodeAt(i + 1) <= 57)) {
      num.lastIndex = i; m = num.exec(src); add(2, m[0].replace(/_/g, ''), i); i += m[0].length; continue
    }
    if (c === 34 || c === 39 || c === 96) {
      const q = src[i], start = i; let s = ''
      for (i++; ;) {
        const d = src[i]
        if (d === undefined) throw new SyntaxRefusal(`${file}: text without an end at ${start}`)
        if (d === q) { i++; break }
        if (d === '\\') {
          const e = src[i + 1]
          if (e === 'u') { if (src[i + 2] === '{') { const z = src.indexOf('}', i); s += String.fromCodePoint(parseInt(src.slice(i + 3, z), 16)); i = z + 1 } else { s += String.fromCharCode(parseInt(src.slice(i + 2, i + 6), 16)); i += 6 } }
          else if (e === 'x') { s += String.fromCharCode(parseInt(src.slice(i + 2, i + 4), 16)); i += 4 }
          else { s += ESC[e] ?? e; i += 2 }
          continue
        }
        s += d; i++
      }
      add(3, s, start); continue
    }
    const start = i; let p = null
    for (const q of byFirst[src[i]] ?? []) if (src.startsWith(q, i)) { p = q; break }
    if (!p) p = src[i]
    add(4, p, start); i += p.length
  }
  add(0, '<end>', n)
  return { kind, text, at }
}

export function parse(src, file) {
  const { kind, text, at } = lex(src, file)
  let p = 0
  const where = (o = at[p]) => { const l = src.slice(0, o).split('\n'); return `${file}:${l.length}:${l.at(-1).length + 1}` }
  const no = (w) => { throw new SyntaxRefusal(`${where()}: ${w}, found "${text[p]}" in: ${src.slice(Math.max(0, at[p] - 60), at[p] + 60).replace(/\n/g, ' | ')}`) }
  const is = (t) => text[p] === t && kind[p] !== 3
  const isAt = (q, t) => text[q] === t && kind[q] !== 3
  const take = (t) => { if (is(t)) { p++; return true } return false }
  const need = (t) => { if (!take(t)) no(`expected "${t}"`) }
  const name = () => { if (kind[p] !== 1) no('expected a name'); return text[p++] }
  // `>>` closes two lists of type arguments
  const closeAngle = () => { const t = text[p]; if (t === '>') { p++; return } if (kind[p] === 4 && t[0] === '>' && t.length > 1) { text[p] = t.slice(1); at[p]++; return } no('expected ">"') }

  // ---------------------------------------------------------------- types
  function type(plain) {  // plain: after `instanceof`, where `?` begins a choice
    const a = at[p]; let t
    if (is('(')) {
      const q = matching(p)
      if (isAt(q + 1, '=>')) {
        p++; const params = []
        while (!is(')')) { take('...'); const save = p; if (kind[p] === 1 && (isAt(p + 1, ':') || (isAt(p + 1, '?') && isAt(p + 2, ':')))) { p++; take('?'); p++ } else p = save; params.push(type()); if (!take(',')) break }
        need(')'); need('=>'); t = { k: 'fn', params, ret: type(), at: a }
        return t
      }
      p++; t = type(); need(')')
    } else {
      let n = name(); while (is('.')) { p++; n += '.' + name() }
      const args = []
      if (is('<')) { p++; do args.push(type()); while (take(',')); closeAngle() }
      t = { k: 'name', name: n, args, at: a }
    }
    while (true) {
      if (!plain && is('?')) { p++; t = { ...t, nul: true } } else if (is('[') && isAt(p + 1, ']')) { p += 2; t = { k: 'name', name: 'Array', args: [t], at: a } } else if (is('|') && isAt(p + 1, 'null')) { p += 2; t = { ...t, nul: true } } else break
    }
    return t
  }
  const PAIR = { '(': ')', '[': ']', '{': '}' }
  const memo = new Map()
  function matching(q) {
    if (memo.has(q)) return memo.get(q)
    const stack = []
    for (let i = q; kind[i] !== 0; i++) {
      if (kind[i] !== 4) continue
      const t = text[i]
      if (PAIR[t]) stack.push(i)
      else if (t === ')' || t === ']' || t === '}') { memo.set(stack.pop(), i); if (!stack.length) return i }
    }
    no('a bracket without its partner')
  }

  // ---------------------------------------------------------------- expressions
  const LEVEL = { '??': 1, '||': 2, '&&': 3, '|': 4, '^': 5, '&': 6, '==': 7, '!=': 7, '===': 7, '!==': 7, '<': 8, '>': 8, '<=': 8, '>=': 8, instanceof: 8, '<<': 9, '>>': 9, '>>>': 9, '+': 10, '-': 10, '*': 11, '/': 11, '%': 11 }
  const ASSIGN = new Set(['=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '<<=', '>>=', '>>>='])
  function expression() {
    const a = at[p]; let e = assign()
    if (is(',')) { const list = [e]; while (take(',')) list.push(assign()); e = { k: 'seq', list, at: a } }
    return e
  }
  function assign() {
    const a = at[p]
    if (is('(') && isArrow(p)) return arrow()
    const l = ternary()
    if (kind[p] === 4 && ASSIGN.has(text[p])) { const op = text[p++]; const r = assign(); return { k: 'assign', op, l, r, at: a } }
    return l
  }
  function isArrow(q) {
    const z = matching(q)
    if (isAt(z + 1, '=>')) return true
    if (!isAt(z + 1, ':')) return false
    if (z === q + 1) return true
    return kind[q + 1] === 1 && (isAt(q + 2, ':') || (isAt(q + 2, '?') && isAt(q + 3, ':')))
  }
  function params() {
    need('('); const out = []
    while (!is(')')) {
      const o = { at: at[p] }
      while (is('public') || is('private') || is('protected') || is('readonly')) { if (isAt(p + 1, ':') || isAt(p + 1, ',')) break; o.field = true; p++ }
      o.name = name(); if (take('?')) o.opt = true
      if (take(':')) o.type = type()
      if (take('=')) o.def = assign()
      out.push(o); if (!take(',')) break
    }
    need(')'); return out
  }
  function arrow() {
    const a = at[p], ps = params(); let ret = null
    if (take(':')) ret = type()
    need('=>')
    const body = is('{') ? block() : { k: 'block', list: [{ k: 'arrowvalue', e: assign(), at: at[p] }], at: at[p] }
    return { k: 'arrow', params: ps, ret, body, at: a }
  }
  function ternary() {
    const a = at[p], c = binary(1)
    if (take('?')) { const x = assign(); need(':'); const y = assign(); return { k: 'cond', c, a: x, b: y, at: a } }
    return c
  }
  function binary(level) {
    const a = at[p]; let l = unary()
    while (true) {
      const op = text[p], lv = kind[p] === 4 || op === 'instanceof' ? LEVEL[op] : undefined
      if (lv === undefined || lv < level || kind[p] === 3) return l
      p++
      if (op === 'instanceof') { l = { k: 'isa', e: l, type: type(true), at: a }; continue }
      const r = binary(lv + 1)
      l = { k: 'bin', op, l, r, at: a }
    }
  }
  function unary() {
    const a = at[p]
    if (kind[p] === 4) {
      const t = text[p]
      if (t === '-' || t === '!' || t === '~' || t === '+') { p++; const e = unary(); if (t === '-' && e.k === 'num') return { k: 'num', v: e.v[0] === '-' ? e.v.slice(1) : '-' + e.v, at: a }; return { k: 'un', op: t, e, at: a } }
      if (t === '++' || t === '--') { p++; return { k: 'step', op: t, pre: true, e: unary(), at: a } }
      if (t === '<') {
        p++; const ty = type(); closeAngle()
        if (is('{')) return postfix(object(ty))
        return { k: 'cast', type: ty, e: unary(), at: a }
      }
    }
    const e = postfix(primary())
    if (is('++') || is('--')) return { k: 'step', op: text[p++], pre: false, e, at: a }
    return e
  }
  function object(ty) {
    const a = at[p]; need('{'); const fields = []
    while (!is('}')) { const n = kind[p] === 3 || kind[p] === 2 ? text[p++] : name(); if (take(':')) fields.push({ name: n, e: assign() }); else fields.push({ name: n, e: { k: 'id', name: n, at: a } }); if (!take(',')) break }
    need('}'); return { k: 'object', type: ty, fields, at: a }
  }
  function list(close) { const out = []; while (!is(close)) { out.push(assign()); if (!take(',')) break } need(close); return out }
  function tryArgs() {  // type arguments before a call: name<T>(...)
    const save = p, saved = []
    try {
      let depth = 0
      for (let q = p; q < p + 400; q++) { if (kind[q] === 0 || kind[q] === 3 || kind[q] === 2 || isAt(q, ';') || isAt(q, '{')) return null; const t = text[q]; if (kind[q] === 4) { if (t === '<') depth++; else if (t[0] === '>' && t !== '>=' && t !== '>>=') { depth -= t.length; if (depth <= 0) break } else if (t === '&&' || t === '||' || t === '+' || t === '-' || t === '*' || t === '/' || t === '==' || t === '!=') return null } }
      for (let q = p; q < p + 400 && kind[q] !== 0; q++) saved.push([text[q], at[q]])
      need('<'); const args = []; do args.push(type()); while (take(',')); closeAngle()
      if (is('(')) return args
    } catch (e) { if (!(e instanceof SyntaxRefusal)) throw e }
    p = save; saved.forEach(([t, a], i) => { text[save + i] = t; at[save + i] = a })
    return null
  }
  function postfix(e) {
    while (kind[p] === 4) {
      const a = at[p]
      if (is('.')) { p++; e = { k: 'field', o: e, name: name(), at: a } }
      else if (is('?.')) no('optional chaining is not used')
      else if (is('(')) { p++; e = { k: 'call', f: e, args: list(')'), at: e.at } }
      else if (is('[')) { p++; const i = expression(); need(']'); e = { k: 'index', o: e, i, at: a } }
      else if (is('!') && !isAt(p + 1, '=')) { p++; e = { k: 'nn', e, at: a } }
      else if (is('<')) { const t = tryArgs(); if (!t) return e; need('('); e = { k: 'call', f: e, targs: t, args: list(')'), at: e.at } }
      else return e
    }
    return e
  }
  function primary() {
    const a = at[p], k = kind[p], t = text[p]
    if (k === 2) { p++; return { k: 'num', v: t, at: a } }
    if (k === 3) { p++; return { k: 'str', v: t, at: a } }
    if (k === 1) {
      p++
      switch (t) {
        case 'true': return { k: 'bool', v: true, at: a }
        case 'false': return { k: 'bool', v: false, at: a }
        case 'null': return { k: 'null', at: a }
        case 'this': return { k: 'this', at: a }
        case 'super': return { k: 'super', at: a }
        case 'new': { const ty = type(); return { k: 'new', type: ty, args: take('(') ? list(')') : [], at: a } }
      }
      return { k: 'id', name: t, at: a }
    }
    if (is('(')) { if (isArrow(p)) return arrow(); p++; const e = expression(); need(')'); return e }
    if (is('[')) { p++; return { k: 'array', list: list(']'), at: a } }
    if (is('{')) return object(null)
    no('expected an expression')
  }

  // ---------------------------------------------------------------- statements
  function block() { const a = at[p]; need('{'); const l = []; while (!is('}')) l.push(statement()); p++; return { k: 'block', list: l, at: a } }
  function variables() {
    const a = at[p], c = text[p++] === 'const', list = []
    do { const o = { name: name(), at: at[p - 1] }; if (take('!')) { /* definite */ } if (take(':')) o.type = type(); if (take('=')) o.init = assign(); list.push(o) } while (take(','))
    return { k: 'var', const: c, list, at: a }
  }
  function statement() {
    const a = at[p]
    if (is('{')) return block()
    if (take(';')) return { k: 'block', list: [], at: a }
    if (kind[p] === 1) switch (text[p]) {
      case 'let': case 'const': { const v = variables(); take(';'); return v }
      case 'if': { p++; need('('); const c = expression(); need(')'); const x = statement(); const y = take('else') ? statement() : null; return { k: 'if', c, a: x, b: y, at: a } }
      case 'while': { p++; need('('); const c = expression(); need(')'); return { k: 'while', c, body: statement(), at: a } }
      case 'do': { p++; const body = statement(); need('while'); need('('); const c = expression(); need(')'); take(';'); return { k: 'do', c, body, at: a } }
      case 'for': {
        p++; need('('); let init = null, c = null, step = null
        if (!is(';')) init = is('let') || is('const') ? variables() : { k: 'expr', e: expression(), at: a }
        need(';'); if (!is(';')) c = expression(); need(';'); if (!is(')')) step = expression(); need(')')
        return { k: 'for', init, c, step, body: statement(), at: a }
      }
      case 'switch': {
        p++; need('('); const e = expression(); need(')'); need('{'); const cases = []
        while (!take('}')) { const c = { list: [], at: at[p] }; if (take('default')) c.e = null; else { need('case'); c.e = expression() } need(':'); while (!is('case') && !is('default') && !is('}')) c.list.push(statement()); cases.push(c) }
        return { k: 'switch', e, cases, at: a }
      }
      case 'return': { p++; const e = is(';') || is('}') ? null : expression(); take(';'); return { k: 'return', e, at: a } }
      case 'break': p++; if (kind[p] === 1) no('labels are not used'); take(';'); return { k: 'break', at: a }
      case 'continue': p++; if (kind[p] === 1) no('labels are not used'); take(';'); return { k: 'continue', at: a }
      case 'throw': { p++; const e = expression(); take(';'); return { k: 'throw', e, at: a } }
    }
    const e = expression(); if (!take(';') && !is('}')) no('expected ";"')
    return { k: 'expr', e, at: a }
  }

  // ---------------------------------------------------------------- top of a file
  function decorators() { const out = {}; while (is('@')) { p++; const n = name(); if (take('(')) out[n] = list(')').map((x) => x.v); else out[n] = true } return out }
  function typeParams() { const out = []; if (take('<')) { do { const n = name(); if (take('extends')) type(); if (take('=')) type(); out.push(n) } while (take(',')); closeAngle() } return out }
  function func(dec) { const a = at[p], n = name(), tps = typeParams(), ps = params(); const ret = take(':') ? type() : null; const body = is('{') ? block() : (take(';'), null); return { k: 'func', name: n, tps, params: ps, ret, body, dec, at: a } }
  function klass(dec, struct) {
    const a = at[p], n = name(), tps = typeParams(); let base = null
    if (take('extends')) base = type()
    if (take('implements')) do type(); while (take(','))
    need('{'); const fields = [], methods = []; let ctor = null
    while (!take('}')) {
      if (take(';')) continue
      const d = decorators(), o = { at: at[p] }
      const D2 = decorators(); Object.assign(d, D2)
      for (; ;) { const t = text[p]; if (kind[p] === 1 && ['public', 'private', 'protected', 'readonly', 'static', 'override', 'abstract', 'get', 'set'].includes(t) && !isAt(p + 1, '(') && !isAt(p + 1, ':') && !isAt(p + 1, '=') && !isAt(p + 1, '<') && !isAt(p + 1, ';') && !isAt(p + 1, '!') && !isAt(p + 1, '?')) { o[t] = true; p++; Object.assign(d, decorators()) } else break }
      const m = name()
      if (is('(') || is('<')) {
        const mt = typeParams(), ps = params(), ret = take(':') ? type() : null, body = is('{') ? block() : (take(';'), null)
        const f = { k: 'func', name: m, tps: mt, params: ps, ret, body, dec: d, at: o.at, static: !!o.static, getter: !!o.get, setter: !!o.set }
        if (m === 'constructor') ctor = f; else methods.push(f)
      } else {
        take('!'); take('?'); let t = null, init = null; if (take(':')) t = type(); if (take('=')) init = assign(); take(';')
        fields.push({ name: m, type: t, init, static: !!o.static, at: o.at })
      }
    }
    return { k: struct ? 'struct' : 'class', name: n, tps, base, fields, methods, ctor, dec, at: a }
  }
  const body = [], aliases = []
  while (kind[p] !== 0) {
    const a = at[p], dec = decorators()
    if (is('import')) { let mod = null; const list = []; while (!is(';')) { if (isAt(p + 1, 'as') && kind[p] === 1) { list.push([text[p + 2], text[p]]); p += 2 } if (kind[p] === 3) mod = text[p]; p++ } p++; for (const [as, n] of list) aliases.push({ as, name: n, from: mod.replace(/^.*\//, '') }); continue }
    if (is('export') && isAt(p + 1, '{')) { while (!is(';')) p++; p++; continue }
    let exported = take('export'); Object.assign(dec, decorators()); take('declare'); take('abstract')
    if (is('function')) { p++; const f = func(dec); body.push(f) }
    else if (is('class')) { p++; body.push(klass(dec, false)) }
    else if (is('struct')) { p++; body.push(klass(dec, true)) }
    else if (is('type')) { p++; const n = name(), tps = typeParams(); need('='); const t = type(); take(';'); body.push({ k: 'alias', name: n, tps, type: t, at: a }) }
    else if (is('let') || is('const')) { const v = variables(); take(';'); v.exported = exported; body.push(v) }
    else body.push(statement())
  }
  return { file, src, body, where, aliases }
}
