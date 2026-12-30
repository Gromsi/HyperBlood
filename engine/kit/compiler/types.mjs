// Types of the Blood compiler. A type is one shared object for each key, so `===` compares types.
// `bt` is how the type is written in Blood. Everything that lives on the heap is a typed handle: struct { p: u64 }.
export const PRIMS = ['f64', 'f32', 'i32', 'u32', 'i64', 'u64', 'i16', 'u16', 'i8', 'u8', 'bool', 'void']
export const T = {}
for (const k of PRIMS) T[k] = { k, key: k, bt: k }
T.usize = T.u64
T.isize = T.i64
T.str = { k: 'str', key: 'str', bt: 'Str' }
T.buf = { k: 'buf', key: 'buf', bt: 'Buf' }
T.obj = { k: 'obj', key: 'obj', bt: 'Ref' }
T.null = { k: 'null', key: 'null', bt: 'Ref' }

// An object's address: 32 bits on the web, 64 bits in the apps. Set once, before anything is compiled
export const ADR = { bt: 'u32', size: 4, zero: '0u32' }
export const setWide = (on) => Object.assign(ADR, on ? { bt: 'u64', size: 8, zero: '0u64' } : { bt: 'u32', size: 4, zero: '0u32' })
const SIZE = { f64: 8, i64: 8, u64: 8, f32: 4, i32: 4, u32: 4, i16: 2, u16: 2, i8: 1, u8: 1, bool: 1 }
export const isRef = (t) => t.k === 'cls' || t.k === 'str' || t.k === 'buf' || t.k === 'obj' || t.k === 'null' || t.k === 'fn' || t.k === 'arr'
export const isInt = (t) => /^[iu](8|16|32|64)$/.test(t.k)
export const isFloat = (t) => t.k === 'f64' || t.k === 'f32'
export const isNum = (t) => isInt(t) || isFloat(t)
export const isSigned = (t) => t.k[0] === 'i'
export const bits = (t) => +t.k.slice(1)
export const sizeOf = (t) => (isRef(t) ? ADR.size : SIZE[t.k])
// What a load or store of this type is called in rt/mem.blood
export const memOf = (t) => (isRef(t) ? ADR.bt : t.k)

const arrs = new Map(), fns = new Map()
export function arrOf(e) { let t = arrs.get(e.key); if (!t) arrs.set(e.key, t = { k: 'arr', e, key: `arr<${e.key}>`, bt: 'Arr' }); return t }
export function fnOf(params, ret) { const key = `fn(${params.map((p) => p.key).join()})${ret.key}`; let t = fns.get(key); if (!t) fns.set(key, t = { k: 'fn', params, ret, key, bt: 'Fn' }); return t }
// Code is shared between all kinds of objects: a list of trees and a list of riders run the same functions
export const canon = (t) => (t.k === 'str' ? T.str : isRef(t) ? T.obj : t)

// The type two numbers are worked out in
export function wider(a, b) {
  if (a === b) return isInt(a) && bits(a) < 32 ? T.i32 : a
  if (a.k === 'f64' || b.k === 'f64') return T.f64
  if (a.k === 'f32' || b.k === 'f32') return T.f32
  const n = Math.max(bits(a), bits(b), 32)
  const u = (!isSigned(a) && bits(a) === n) || (!isSigned(b) && bits(b) === n)
  return T[(u ? 'u' : 'i') + n]
}

export function f64Text(v) {
  if (Number.isNaN(v)) return 'std.f64.NAN'
  if (v === Infinity) return 'std.f64.INFINITY'
  if (v === -Infinity) return 'std.f64.NEG_INFINITY'
  let s = Object.is(v, -0) ? '-0' : String(v)
  const m = /^(-?\d+)(\.\d+)?(?:e([+-]?\d+))?$/.exec(s)
  s = m[1] + (m[2] ?? '.0')
  return m[3] ? s + 'e' + String(+m[3]) : s
}

const WORDS = new Set(('Self all assert break bundle catch const continue copy defer dyn else ensures enum errdefer extern fail fails false fn for fork from if impl import in is layer let linear loop match move mut namespace needs priv provide pub race recur region requires return scope self service static struct test trait true try type use view where while yield as and or not error effect ' +
  'up down adr aged clone to_owned bool str buf u8 u16 u32 u64 i8 i16 i32 i64 f16 f32 f64 simd g me std rt dbg').split(' '))
export const reserved = (n) => WORDS.has(n)
export function snake(n) {
  let s = n.replace(/\$/g, '_').replace(/([a-z0-9])([A-Z])/g, '$1_$2').replace(/([A-Z]+)([A-Z][a-z])/g, '$1_$2').toLowerCase().replace(/_{2,}/g, '_').replace(/^_+(?=[a-z])/, '')
  if (!/^[a-z_]/.test(s)) s = 'n' + s
  if (/^_+\d*$/.test(s)) s = 'v' + s.replace(/_/g, '')
  return s
}
export class Names {
  // `same`: how two names are compared. Types are told apart without regard to capitals, their numbers are written in capitals.
  constructor(taken = [], same = (n) => n) { this.same = same; this.taken = new Set(taken.map(same)) }
  fresh(base) { let n = base, k = 2; while (this.taken.has(this.same(n)) || reserved(n)) n = base + (/\d$/.test(base) ? '_' : '') + k++; this.taken.add(this.same(n)); return n }
}
