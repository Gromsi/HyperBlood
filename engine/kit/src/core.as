// core.as : what Luau gives every script (tables, strings, numbers, its libraries), for AnimaScript, with the same results.
// Names and meanings: ../DESIGN.md. Proof and known differences: README.md. Tables follow Luau's own (ltable.cpp): the same sizes, the same
// free places, the same moves, so #t of a table with holes and the order of "for k, v in t" come out the same as in Luau.
import { clock, time } from "rive/os";
import { format, FormatArg, formatNumber } from "rive/format";

// ---------------------------------------------------------------- nil
const NILBITS: i64 = 0x7ff8dead00000000;
export const NIL: f64 = reinterpret<f64>(0x7ff8dead00000000);
export const NILB: i32 = -1;
@inline export function isNil(x: f64): bool { return reinterpret<i64>(x) == NILBITS; }
@inline export function orNum(x: f64, d: f64): f64 { return reinterpret<i64>(x) == NILBITS ? d : x; }
/// Luau's ==, where nil == nil is true.
@inline export function eqNum(a: f64, b: f64): bool { return a == b || (reinterpret<i64>(a) == NILBITS && reinterpret<i64>(b) == NILBITS); }
@inline export function nilOf<T>(): T { if (isReference<T>()) return changetype<T>(<usize>0); if (isFloat<T>()) return <T>reinterpret<f64>(0x7ff8dead00000000); if (isBoolean<T>()) return <T>0; return <T>(-1); }
@inline export function isNilT<T>(v: T): bool { if (isReference<T>()) return changetype<usize>(v) == 0; if (isFloat<T>()) return reinterpret<i64>(<f64>v) == NILBITS; if (isBoolean<T>()) return false; return <i32>v == -1; }
/// The whole number next to x, right for every whole number a key or an index can be. Cheaper than a cast, which must first look at the size of x.
@unchecked @inline export function near(x: f64): i32 { return <i32>reinterpret<i64>(x + 6755399441055744.0); }

/// The root of every table: lists, maps and all classes the translator writes. So that one can ask which one lies behind a common name (instanceof).
export class Thing {
    /// puts all keys that have a value into l, in the order Luau visits them (for loops over a table that may be of several classes)
    keys_(l: Tab<Dyn?>): void {}
    /// table.clone of a table that may be of several classes
    copy_(): Thing { return this; }
}

export class Cell<T> { constructor(public v: T) {} }

// ---------------------------------------------------------------- any value
/// A value whose kind changes. nil is null. Never change one after it is made: small numbers and both booleans are shared.
export class Dyn { constructor(public kind: i32, public num: f64, public ref: Object?) {} }
export const DYN_NUM: i32 = 1, DYN_BOOL: i32 = 2, DYN_STR: i32 = 3, DYN_REF: i32 = 4, DYN_FN: i32 = 5;
const dynTrue: Dyn = new Dyn(2, 1, null), dynFalse: Dyn = new Dyn(2, 0, null);
const dynSmall: StaticArray<Dyn?> = new StaticArray<Dyn?>(256);
@unchecked export function dynNum(x: f64): Dyn? {
    let k = near(x);
    if (<u32>k < 256 && <f64>k == x && reinterpret<i64>(x) >= 0) { let d = dynSmall[k]; if (d == null) { d = new Dyn(1, x, null); dynSmall[k] = d; } return d; }
    return isNil(x) ? null : new Dyn(1, x, null);
}
@inline export function dynBool(b: bool): Dyn { return b ? dynTrue : dynFalse; }
export function dynBoolN(b: i32): Dyn? { return b < 0 ? null : b != 0 ? dynTrue : dynFalse; }
export function dynStr(s: string?): Dyn? { return s == null ? null : new Dyn(3, 0, changetype<Object?>(s)); }
export function dynRef<T>(o: T): Dyn? { return changetype<usize>(o) == 0 ? null : new Dyn(4, 0, changetype<Object?>(o)); }
export function dynFn<T>(f: T): Dyn? { return changetype<usize>(f) == 0 ? null : new Dyn(5, 0, changetype<Object?>(f)); }
@inline export function asNum(d: Dyn?): f64 { return d != null && d.kind == 1 ? d.num : NIL; }
@inline export function asBool(d: Dyn?): bool { return d != null && d.kind == 2 && d.num != 0; }
@inline export function asBoolN(d: Dyn?): i32 { return d != null && d.kind == 2 ? <i32>(d.num != 0) : -1; }
@inline export function asStr(d: Dyn?): string? { return d != null && d.kind == 3 ? changetype<string?>(d.ref) : null; }
/// the object in a value of mixed kind, for tables with objects of several kinds as keys
@inline export function dynObj(d: Dyn?): Object? { return d != null && d.kind == 4 ? d.ref : null; }
/// a table that may be of several classes, where one class is wanted
@inline export function asClass<T>(o: Thing?): T? { return changetype<T?>(o); }
@inline export function asRef<T>(d: Dyn?): T? { return d != null && d.kind == 4 ? changetype<T?>(d.ref) : null; }
@inline export function asFn<T>(d: Dyn?): T? { return d != null && d.kind == 5 ? changetype<T?>(d.ref) : null; }
@inline export function truthy(d: Dyn?): bool { return d != null && (d.kind != 2 || d.num != 0); }
export function eqDyn(a: Dyn?, b: Dyn?): bool {
    if (changetype<usize>(a) == changetype<usize>(b)) return a == null || a.kind != 1 || a.num == a.num;
    if (a == null || b == null || a.kind != b.kind) return false;
    if (a.kind <= 2) return a.num == b.num;
    if (a.kind == 3) return changetype<string?>(a.ref) == changetype<string?>(b.ref);
    return changetype<usize>(a.ref) == changetype<usize>(b.ref);
}
export function typeName(d: Dyn?): string { if (d == null) return "nil"; let k = d.kind; return k == 1 ? "number" : k == 2 ? "boolean" : k == 3 ? "string" : k == 4 ? "table" : "function"; }
export function dynText(d: Dyn?): string { if (d == null) return "nil"; let k = d.kind; return k == 1 ? numText(d.num) : k == 2 ? (d.num != 0 ? "true" : "false") : k == 3 ? changetype<string>(d.ref) : k == 4 ? "table" : "function"; }
@inline export function boolText(b: bool): string { return b ? "true" : "false"; }
export function textOr(s: string?): string { return s == null ? "nil" : s; }

/// tostring(number)
@unchecked export function numText(x: f64): string {
    let k = near(x); if (<f64>k == x && (k != 0 || reinterpret<i64>(x) == 0)) return k.toString();
    return isNil(x) ? "nil" : formatNumber(x);
}

// ---------------------------------------------------------------- the part of a table outside its list: Luau's nodes
// what stands in a place: the hash of the key, how far it is to the next place of the same chain (times 2), and in the last bit whether there is a value
@unchecked @inline function sameKey<K>(a: K, b: K): bool { if (isReference<K>()) { if (changetype<usize>(a) == changetype<usize>(b)) return true; if (!isString<K>()) return false; } return a == b; }
@inline function noKey<K>(k: K): bool { return isNilT<K>(k); }
function hashKey<K>(k: K): u32 { if (isFloat<K>()) return numHash(<f64>k); if (isString<K>()) return strHash(changetype<string>(k)); return 0; }
@unchecked function numHash(n: f64): u32 {
    let b = reinterpret<u64>(n), h1 = <u32>b, h2 = <u32>(b >> 32) & 0x7fffffff; const m: u32 = 0x5bd1e995;
    h1 ^= h2 >> 18; h1 *= m; h2 ^= h1 >> 22; h2 *= m; h1 ^= h2 >> 17; h1 *= m; h2 ^= h1 >> 19; h2 *= m; return h2;
}
@inline function log2up(n: i32): i32 { return n <= 1 ? 0 : 32 - clz<i32>(n - 1); }

export class Nodes<K, T> extends Thing {
    keys: StaticArray<K>; vals: StaticArray<T>; meta: StaticArray<u32>;
    /// number of places: 0 or a power of two
    slots: i32 = 0;
    /// number of values
    size: i32 = 0;
    lastfree: i32 = 0;
    constructor(hint: i32) { super(); let n = hint <= 0 ? 0 : 1 << log2up(hint); this.keys = new StaticArray<K>(n); this.vals = new StaticArray<T>(n); this.meta = new StaticArray<u32>(n * 2); this.slots = n; this.lastfree = n; if (isFloat<K>()) for (let i = 0; i < n; i++) unchecked(this.keys[i] = nilOf<K>()); }
    @inline live(i: i32): bool { return (unchecked(this.meta[i * 2 + 1]) & 1) != 0; }
    @inline keyAt(i: i32): K { return unchecked(this.keys[i]); }
    @inline valueAt(i: i32): T { return unchecked(this.vals[i]); }
    /// the place of a key, also of one whose value is gone; -1 without one
    @unchecked slotOf(k: K, h: u32): i32 {
        let n = this.slots; if (n == 0) return -1; let meta = this.meta, i = <i32>(h & <u32>(n - 1));
        while (true) { if (meta[i * 2] == h && sameKey<K>(this.keys[i], k)) return i; let d = <i32>meta[i * 2 + 1] >> 1; if (d == 0) return -1; i += d; }
    }
    @unchecked putAt(i: i32, v: T): void {
        let m = this.meta, was = <i32>(m[i * 2 + 1] & 1), now = <i32>!isNilT<T>(v); m[i * 2 + 1] = (m[i * 2 + 1] & ~1) | <u32>now; this.vals[i] = v; this.size += now - was;
    }
    @unchecked dropAt(i: i32): void { let m = this.meta; this.size -= <i32>(m[i * 2 + 1] & 1); m[i * 2 + 1] &= ~1; this.vals[i] = nilOf<T>(); }
    // a new key: false when no free place is left (newkey in ltable.cpp)
    @unchecked insert(k: K, h: u32, v: T, has: bool): bool {
        let n = this.slots; if (n == 0) return false; let meta = this.meta, keys = this.keys, mask = <u32>(n - 1), at = <i32>(h & mask);
        if (meta[at * 2 + 1] & 1) {
            let f = this.lastfree; while (true) { if (f <= 0) { this.lastfree = 0; return false; } f--; if (noKey<K>(keys[f])) break; } this.lastfree = f;
            let o = <i32>(meta[at * 2] & mask), d = <i32>meta[at * 2 + 1] >> 1;
            if (o != at) { // the one that stands here belongs elsewhere: it moves to the free place
                while (true) { let e = <i32>meta[o * 2 + 1] >> 1; if (o + e == at) break; o += e; }
                meta[o * 2 + 1] = (<u32>(f - o) << 1) | (meta[o * 2 + 1] & 1);
                keys[f] = keys[at]; this.vals[f] = this.vals[at]; meta[f * 2] = meta[at * 2]; meta[f * 2 + 1] = (<u32>(d != 0 ? d + at - f : 0) << 1) | 1; meta[at * 2 + 1] = 0;
            } else { meta[f * 2 + 1] = d != 0 ? <u32>(at + d - f) << 1 : 0; meta[at * 2 + 1] = (<u32>(f - at) << 1) | 1; at = f; }
        }
        keys[at] = k; meta[at * 2] = h; this.vals[at] = v; meta[at * 2 + 1] = (meta[at * 2 + 1] & ~1) | <u32>has; this.size += <i32>has; return true;
    }
    // all places new and empty, as many as asked for (setnodevector)
    @unchecked fresh(want: i32): void {
        let n = want <= 0 ? 0 : 1 << log2up(want); this.keys = new StaticArray<K>(n); this.vals = new StaticArray<T>(n); this.meta = new StaticArray<u32>(n * 2); this.slots = n; this.lastfree = n; this.size = 0;
        if (isFloat<K>()) { let k = this.keys; for (let i = 0; i < n; i++) k[i] = nilOf<K>(); }
    }
    @unchecked wipe(): void {
        let n = this.slots, k = this.keys, v = this.vals, m = this.meta; for (let i = 0; i < n; i++) { k[i] = nilOf<K>(); v[i] = nilOf<T>(); m[i * 2] = 0; m[i * 2 + 1] = 0; } this.size = 0; this.lastfree = n;
    }
    copyFrom(o: Nodes<K, T>): void { this.keys = o.keys.slice<StaticArray<K>>(); this.vals = o.vals.slice<StaticArray<T>>(); this.meta = o.meta.slice<StaticArray<u32>>(); this.slots = o.slots; this.size = o.size; this.lastfree = o.lastfree; }
}

// ---------------------------------------------------------------- tables with changing string keys
/// A table with strings as keys. Its places stand in the order Luau visits them: for (let i = 0; i < m.slots; i++) if (m.live(i)) { m.keyAt(i)! ... m.valueAt(i) }.
/// `hint`: the number of fields written in the constructor, { a = 1, b = 2 } gives 2, as Luau sizes the table by it.
export class StrMap<T> extends Nodes<string?, T> {
    override copy_(): Thing { return this.clone(); }
    override keys_(l: Tab<Dyn?>): void { for (let i = 0; i < this.slots; i++) if (this.live(i)) l.push(dynStr(this.keyAt(i))); }
    constructor(hint: i32 = 0) { super(hint); }
    @unchecked get(k: string?): T { if (k == null || this.slots == 0) return nilOf<T>(); let i = this.slotOf(k, strHash(k)); return i < 0 ? nilOf<T>() : this.vals[i]; }
    @unchecked has(k: string?): bool { if (k == null) return false; let i = this.slotOf(k, strHash(k)); return i >= 0 && this.live(i); }
    @unchecked set(k: string, v: T): void {
        let h = strHash(k), i = this.slotOf(k, h); if (i >= 0) { this.putAt(i, v); return; }
        if (!this.insert(k, h, v, !isNilT<T>(v))) { this.grow(); this.insert(k, h, v, !isNilT<T>(v)); }
    }
    /// t[k] = nil; a key that was not there takes a place all the same, as in Luau
    delete(k: string?): void { if (k == null) return; let h = strHash(k), i = this.slotOf(k, h); if (i >= 0) this.dropAt(i); else if (!this.insert(k, h, nilOf<T>(), false)) { this.grow(); this.insert(k, h, nilOf<T>(), false); } }
    @unchecked grow(): void {
        let k = this.keys, v = this.vals, m = this.meta, n = this.slots; this.fresh(this.size + 1);
        for (let i = n - 1; i >= 0; i--) if (m[i * 2 + 1] & 1) this.insert(k[i], m[i * 2], v[i], true);
    }
    clear(): void { this.wipe(); }
    clone(): StrMap<T> { let m = new StrMap<T>(0); m.copyFrom(this); return m; }
    /// next(t) for "is there anything"
    @inline get empty(): bool { return this.size == 0; }
    first(): string? { for (let i = 0; i < this.slots; i++) if (this.live(i)) return this.keyAt(i); return null; }
}

// ---------------------------------------------------------------- tables with objects as keys
/// Keeps the order of insertion. (Luau's order follows the address of the object, so it has no fixed one.)
/// Objects move in memory between two frames, so an address is no lasting key; the standard Map knows about that and finds the place.
export class RefMap<K, T> extends Thing {
    override copy_(): Thing { return this.clone(); }
    index: Map<K, i32> = new Map<K, i32>(); keys: StaticArray<K?>; vals: StaticArray<T>; there: StaticArray<bool>;
    slots: i32 = 0; size: i32 = 0;
    constructor(hint: i32 = 0) { super(); let n = hint <= 4 ? 4 : hint; this.keys = new StaticArray<K?>(n); this.vals = new StaticArray<T>(n); this.there = new StaticArray<bool>(n); }
    @unchecked @inline private find(k: K?): i32 { return changetype<usize>(k) == 0 ? -1 : this.index.getOr(changetype<K>(k), 0) - 1; }
    @inline live(i: i32): bool { return unchecked(this.there[i]); }
    @inline keyAt(i: i32): K { return changetype<K>(unchecked(this.keys[i])); }
    @inline valueAt(i: i32): T { return unchecked(this.vals[i]); }
    @unchecked get(k: K?): T { let i = this.find(k); return i < 0 ? nilOf<T>() : this.vals[i]; }
    has(k: K?): bool { return this.find(k) >= 0; }
    @unchecked set(k: K, v: T): void {
        let i = this.find(k); if (i >= 0) { if (isNilT<T>(v)) this.drop(i); else this.vals[i] = v; return; }
        if (isNilT<T>(v)) return; if (this.slots == this.keys.length) this.pack();
        i = this.slots++; this.keys[i] = k; this.vals[i] = v; this.there[i] = true; this.size++; this.index.set(k, i + 1);
    }
    delete(k: K?): void { let i = this.find(k); if (i >= 0) this.drop(i); }
    @unchecked private drop(i: i32): void { this.index.delete(this.keyAt(i)); this.keys[i] = null; this.vals[i] = nilOf<T>(); this.there[i] = false; this.size--; if (this.size == 0) this.slots = 0; }
    // no place left: twice the room, or, when most places are empty, only closing up
    @unchecked private pack(): void {
        let was = this.keys.length, n = this.size + 1 > (was >> 1) ? was * 2 : was, k = this.keys, v = this.vals, t = this.there, m = this.slots, o = 0;
        this.keys = new StaticArray<K?>(n); this.vals = new StaticArray<T>(n); this.there = new StaticArray<bool>(n);
        for (let i = 0; i < m; i++) if (t[i]) { this.keys[o] = k[i]; this.vals[o] = v[i]; this.there[o] = true; o++; if (o != i + 1) this.index.set(changetype<K>(k[i]), o); }
        this.slots = o;
    }
    @unchecked clear(): void { let n = this.slots; for (let i = 0; i < n; i++) { this.keys[i] = null; this.vals[i] = nilOf<T>(); this.there[i] = false; } this.index.clear(); this.slots = 0; this.size = 0; }
    @unchecked clone(): RefMap<K, T> { let m = new RefMap<K, T>(this.size); for (let i = 0; i < this.slots; i++) if (this.there[i]) m.set(this.keyAt(i), this.vals[i]); return m; }
    /// next(t) == nil
    @inline get empty(): bool { return this.size == 0; }
    @unchecked first(): K? { for (let i = 0; i < this.slots; i++) if (this.there[i]) return this.keys[i]; return null; }
}

// ---------------------------------------------------------------- lists and tables with numbers as keys
const counts: StaticArray<i32> = new StaticArray<i32>(27);
/// A table with numbers as keys. a[0 .. n) is its list (key 1 stands at 0), everything else is in `nodes`.
/// the array of every list that has no room yet; never written to
const NONE_LIST: StaticArray<u8> = new StaticArray<u8>(0);
@inline function noList<T>(): StaticArray<T> { return changetype<StaticArray<T>>(NONE_LIST); }
export class Tab<T> extends Thing {
    override copy_(): Thing { return this.clone(); }
    override keys_(l: Tab<Dyn?>): void { for (let i = 0; i < this.n; i++) if (!isNilT<T>(unchecked(this.a[i]))) l.push(dynNum(<f64>(i + 1))); if (this.hasFar) { let f = this.far(); for (let i = 0; i < f.length; i++) l.push(dynNum(f[i])); } }
    a: StaticArray<T>;
    /// length of the list part up to its last value; without holes this is #t
    n: i32 = 0;
    /// the size Luau has given its list part; a.length is never smaller
    cap: i32;
    /// there may be holes, or there are nodes: #t needs the long way
    odd: bool = false;
    /// values outside the list part, see far()
    hasFar: bool = false;
    nodes: Nodes<f64, T>? = null;
    // the end #t found last; with holes Luau looks there first (aboundary in ltable.cpp)
    hint: i32 = 0;
    constructor(cap: i32 = 0) { super(); this.cap = cap; this.a = cap > 0 ? new StaticArray<T>(cap < 4 ? 4 : cap) : noList<T>(); }

    /// {[k] = v, ...}: Luau makes room for all written keys at once, that decides the order of its loops
    hashed(n: i32): Tab<T> { this.nodes = new Nodes<f64, T>(n); this.odd = true; return this; }

    /// t[i]
    @unchecked @inline get(i: f64): T { let k = near(i) - 1; if (<u32>k < <u32>this.n && <f64>(k + 1) == i) return this.a[k]; return this.getFar(i); }
    /// t[i] = v
    @unchecked @inline set(i: f64, v: T): void { let k = near(i) - 1; if (<u32>k < <u32>this.n && <f64>(k + 1) == i && !isNilT<T>(v)) this.a[k] = v; else this.setRare(i, v); }
    /// item i of the list part, from 0, nothing checked
    @unchecked @inline at(i: i32): T { return this.a[i]; }
    @unchecked @inline put(i: i32, v: T): void { this.a[i] = v; }
    /// #t
    @inline len(): f64 { return <f64>this.size(); }
    /// #t as a whole number
    @inline size(): i32 { if (this.odd) return this.count(); let n = this.n; if (n < this.cap) this.hint = n; return n; }
    /// table.insert(t, v)
    @unchecked @inline push(v: T): void { let n = this.n; if (n < this.cap && !this.odd && !isNilT<T>(v)) { this.a[n] = v; this.hint = n; this.n = n + 1; } else this.pushRare(v); }

    @unchecked getFar(i: f64): T { let d = this.nodes; if (d == null) return nilOf<T>(); let s = d.slotOf(i, numHash(i)); return s < 0 ? nilOf<T>() : d.vals[s]; }
    @unchecked setRare(i: f64, v: T): void {
        let k = near(i) - 1; if (<f64>(k + 1) == i && <u32>k < <u32>this.cap) { this.setIn(k, v); return; }
        let d = this.nodes; if (d != null) { let s = d.slotOf(i, numHash(i)); if (s >= 0) { d.putAt(s, v); this.hasFar = d.size > 0; return; } }
        if (i != i) { if (isNil(i) && isNilT<T>(v)) return; throw new Error("table index is NaN"); } // t[nil] = nil: an empty place of a loop, see hasNo in loops.as
        this.newKey(i, v);
    }
    pushRare(v: T): void { this.setRare(<f64>(this.size() + 1), v); }
    // key k + 1 lies inside the list part
    @unchecked setIn(k: i32, v: T): void {
        let a = this.a, n = this.n;
        if (isNilT<T>(v)) {
            if (k >= n) return; a[k] = nilOf<T>();
            if (k < n - 1) { this.odd = true; return; }
            n--; if (this.odd) { while (n > 0 && isNilT<T>(a[n - 1])) n--; if (n == 0 && this.nodes == null) this.odd = false; } this.n = n; return;
        }
        if (k >= n) { if (k > n) { for (let j = n; j < k; j++) a[j] = nilOf<T>(); this.odd = true; } this.n = k + 1; }
        a[k] = v;
    }
    @unchecked newKey(i: f64, v: T): void {
        let cap = this.cap;
        if (i == <f64>(cap + 1)) { if (this.n == cap && !this.odd) { this.room(1 << log2up(cap + 1)); this.hint = 0; if (!isNilT<T>(v)) { this.a[cap] = v; this.n = cap + 1; } return; } this.rehash(i); this.place(i, v); return; }
        let d = this.nodes; if (d != null && d.insert(i, numHash(i), v, !isNilT<T>(v))) { this.hasFar = d.size > 0; return; }
        this.rehash(i); this.place(i, v);
    }
    @unchecked place(i: f64, v: T): void { let k = near(i) - 1; if (<f64>(k + 1) == i && <u32>k < <u32>this.cap) this.setIn(k, v); else this.newKey(i, v); }
    // the list part gets this size
    @unchecked room(cap: i32): void {
        this.cap = cap; let a = this.a; if (a.length >= cap) return; let b = new StaticArray<T>(cap < 4 ? 4 : cap), n = this.n;
        if (isReference<T>()) for (let i = 0; i < n; i++) b[i] = a[i]; else memory.copy(changetype<usize>(b), changetype<usize>(a), <usize>n * sizeof<T>());
        this.a = b;
    }
    // luaH_getn
    @unchecked @inline private there(i: i32): bool { return i < this.n && !isNilT<T>(this.a[i]); }
    @unchecked count(): i32 {
        let cap = this.cap, n = this.n, d = this.nodes, b = this.hint, free = d == null || d.lastfree == 0; if (cap == 0 || (n == cap && d == null)) return cap;
        if (b > 0) {
            if (b < cap && !this.there(b - 1)) { if (b >= 2 && this.there(b - 2)) { if (free) this.hint = b - 1; return b - 1; } }
            else if (b < cap && !this.there(b)) return b;
            else if (b + 1 < cap && this.there(b) && !this.there(b + 1)) { if (free) this.hint = b + 1; return b + 1; }
        }
        if (n == cap) return cap; let base = 0, rest = cap; while (true) { let half = rest >> 1; if (half == 0) break; if (this.there(base + half)) base += half; rest -= half; }
        if (this.there(base)) base++; if (free) this.hint = base; return base;
    }
    @unchecked private hasKey(k: i32): bool { if (<u32>(k - 1) < <u32>this.cap) return k <= this.n && !isNilT<T>(this.a[k - 1]); let d = this.nodes; if (d == null) return false; let s = d.slotOf(<f64>k, numHash(<f64>k)); return s >= 0 && d.live(s); }
    @unchecked private adjust(size: i32, ek: i32): i32 { let bound = this.nodes != null || size < this.cap; while (size + 1 == ek || (bound && this.hasKey(size + 1))) size++; return size; }
    @unchecked private rehash(extra: f64): void {
        let c = counts, a = this.a, n = this.n; for (let i = 0; i < 27; i++) c[i] = 0; let ints = 0, all = 0;
        for (let i = 0; i < n; i++) if (!isNilT<T>(a[i])) { c[log2up(i + 1)]++; ints++; } all = ints;
        let d = this.nodes; if (d != null) for (let i = d.slots - 1; i >= 0; i--) if (d.live(i)) { let k = d.keys[i], j = near(k); if (<f64>j == k && j > 0 && j <= (1 << 26)) { c[log2up(j)]++; ints++; } all++; }
        let ek = near(extra); if (<f64>ek != extra) ek = -1; if (ek > 0 && ek <= (1 << 26)) { c[log2up(ek)]++; ints++; } all++;
        let sum = 0, na = 0, size = 0; for (let i = 0, two = 1; two / 2 < ints; i++, two *= 2) { if (c[i] > 0) { sum += c[i]; if (sum > two / 2) { size = two; na = sum; } } if (sum == ints) break; }
        let nh = all - na, wide = this.adjust(size, ek), more = wide - size; if (more != 0) { nh -= more; size = this.adjust(wide + more, ek); }
        this.resize(size, nh);
    }
    @unchecked private resize(size: i32, nh: i32): void {
        let was = this.cap, old = this.nodes; if (size > was) this.room(size);
        this.nodes = nh > 0 ? new Nodes<f64, T>(nh) : null; this.hasFar = false; this.hint = 0;
        if (size < was) { let n = this.n, a = this.a; this.cap = size; if (n > size) { this.n = size; for (let i = size; i < n; i++) if (!isNilT<T>(a[i])) { this.newKey(<f64>(i + 1), a[i]); a[i] = nilOf<T>(); } } while (this.n > 0 && isNilT<T>(a[this.n - 1])) this.n--; }
        if (old != null) for (let i = old.slots - 1; i >= 0; i--) if (old.live(i)) this.place(old.keys[i], old.vals[i]);
        let odd = this.nodes != null; if (!odd) { let a = this.a, n = this.n; for (let i = 0; i < n; i++) if (isNilT<T>(a[i])) { odd = true; break; } } this.odd = odd;
    }
    /// keys outside the list part, in the order Luau visits them
    @unchecked far(): StaticArray<f64> { let d = this.nodes; if (d == null) return new StaticArray<f64>(0); let r = new StaticArray<f64>(d.size), o = 0; for (let i = 0; i < d.slots; i++) if (d.live(i)) r[o++] = d.keys[i]; return r; }
    /// next(t) == nil
    @inline get empty(): bool { return this.n == 0 && !this.hasFar; }
    /// next(t): the first key, nil in an empty table
    first(): f64 { for (let i = 0; i < this.n; i++) if (!isNilT<T>(unchecked(this.a[i]))) return <f64>(i + 1); let d = this.nodes; if (d != null) for (let i = 0; i < d.slots; i++) if (d.live(i)) return d.keyAt(i); return NIL; }

    /// table.insert(t, pos, v)
    @unchecked insert(at: f64, v: T): void {
        let n = this.size(), p = <i32>at; if (p < 1 || p > n) { this.setRare(<f64>p, v); return; }
        if (n + 1 <= this.cap && !this.odd) { let a = this.a; this.shift(a, p - 1, a, p, n - p + 1); a[p - 1] = nilOf<T>(); this.n = n + 1; if (isNilT<T>(v)) this.odd = true; else a[p - 1] = v; return; }
        for (let i = n; i >= p; i--) this.set(<f64>(i + 1), this.get(<f64>i)); this.set(<f64>p, v);
    }
    /// table.remove(t, pos), table.remove(t)
    @unchecked remove(at: f64 = NIL): T {
        let n = this.size(), p = isNil(at) ? n : <i32>at; if (p < 1 || p > n) return nilOf<T>(); let a = this.a, v = a[p - 1];
        if (p < n) this.shift(a, p, a, p - 1, n - p);
        a[n - 1] = nilOf<T>(); if (n == this.n) { n--; if (this.odd) while (n > 0 && isNilT<T>(a[n - 1])) n--; this.n = n; } else this.odd = true; return v;
    }
    // moves count items; for objects the runtime has to see every one
    @unchecked @inline private shift(s: StaticArray<T>, from: i32, d: StaticArray<T>, to: i32, count: i32): void {
        if (!isReference<T>()) memory.copy(changetype<usize>(d) + <usize>to * sizeof<T>(), changetype<usize>(s) + <usize>from * sizeof<T>(), <usize>count * sizeof<T>());
        else if (to <= from || d != s) for (let i = 0; i < count; i++) d[to + i] = s[from + i]; else for (let i = count - 1; i >= 0; i--) d[to + i] = s[from + i];
    }
    /// table.clear
    @unchecked clear(): void { if (isReference<T>()) { let a = this.a, n = this.n; for (let i = 0; i < n; i++) a[i] = nilOf<T>(); } this.n = 0; this.hint = 0; let d = this.nodes; if (d != null) { d.wipe(); this.hasFar = false; } else this.odd = false; }
    /// table.clone
    @unchecked clone(): Tab<T> { let t = new Tab<T>(this.cap), n = this.n; this.shift(this.a, 0, t.a, 0, n); t.n = n; t.odd = this.odd; t.hint = this.hint; let d = this.nodes; if (d != null) { let e = new Nodes<f64, T>(0); e.copyFrom(d); t.nodes = e; t.hasFar = this.hasFar; } return t; }
    /// table.find
    @unchecked find(v: T, from: f64 = 1): f64 {
        let i = <i32>from - 1, a = this.a, n = this.n; if (i < 0) throw new Error("index out of range");
        for (; i < n; i++) { let e = a[i]; if (isNilT<T>(e)) return NIL; if (eqT<T>(e, v)) return <f64>(i + 1); }
        if (this.hasFar) for (; ; i++) { let e = this.get(<f64>(i + 1)); if (isNilT<T>(e)) return NIL; if (eqT<T>(e, v)) return <f64>(i + 1); }
        return NIL;
    }
    /// table.sort
    @unchecked sort(less: ((a: T, b: T) => bool)? = null): void {
        let n = this.size(); if (n < 2) return; if (less == null) sortPlain<T>(this.a, 0, n - 1, n); else sortBy<T>(this.a, 0, n - 1, n, less);
        if (this.odd) { let a = this.a, m = this.n; while (m > 0 && isNilT<T>(a[m - 1])) m--; this.n = m; }
    }
    sortNum(): void { this.sort(null); }
    /// table.move(this, from, to, at, dest)
    @unchecked move(from: f64, to: f64, at: f64, dest: Tab<T>): void {
        let f = <i32>from, e = <i32>to, t = <i32>at; if (e < f) return; let n = e - f + 1;
        if (t > 0 && t - 1 <= dest.cap && t - 1 + n > dest.cap) dest.widen(t - 1 + n);
        if (f >= 1 && e <= this.n && t >= 1 && t - 1 <= dest.n && t - 1 + n <= dest.cap && !this.odd && !dest.odd) { this.shift(this.a, f - 1, dest.a, t - 1, n); if (t - 1 + n > dest.n) dest.n = t - 1 + n; return; }
        if (t > e || t <= f || dest != this) for (let i = 0; i < n; i++) dest.set(<f64>(t + i), this.get(<f64>(f + i))); else for (let i = n - 1; i >= 0; i--) dest.set(<f64>(t + i), this.get(<f64>(f + i)));
    }
    private widen(size: i32): void { let d = this.nodes, nh = d == null ? 0 : d.slots; this.resize(this.adjust(size, -1), nh); }
    /// table.concat
    concat(sep: string = "", from: f64 = 1, to: f64 = NIL): string {
        let i = <i32>from, e = isNil(to) ? this.size() : <i32>to; if (i > e) return ""; if (i == e) return textOf<T>(this.get(<f64>i));
        let parts = new Array<string>(e - i + 1); for (let k = i; k <= e; k++) parts[k - i] = textOf<T>(this.get(<f64>k)); return tidy(parts.join(sep));
    }
}
/// { a, b, c }: takes the array as it is
@unchecked export function tabOf<T>(items: StaticArray<T>): Tab<T> {
    let t = new Tab<T>(0), n = items.length; t.a = items; t.cap = n; while (n > 0 && isNilT<T>(items[n - 1])) n--; t.n = n;
    if (!isBoolean<T>()) for (let i = 0; i < n; i++) if (isNilT<T>(items[i])) { t.odd = true; break; } return t;
}
/// table.create(n, v); table.create(n) is new Tab<T>(n)
@unchecked export function tabCreate<T>(n: f64, v: T): Tab<T> { let k = <i32>n, t = new Tab<T>(k), a = t.a; if (isNilT<T>(v)) return t; for (let i = 0; i < k; i++) a[i] = v; t.n = k; return t; }
export function tabNew<T>(n: f64): Tab<T> { return new Tab<T>(<i32>n); }

function textOf<T>(v: T): string { if (isString<T>()) { let s = changetype<string?>(v); if (s == null) throw new Error("invalid value (nil) in table for 'concat'"); return s; } if (isFloat<T>()) return numText(<f64>v); if (isReference<T>()) return dynText(changetype<Dyn?>(v)); return (<i32>v).toString(); }
@inline function eqT<T>(a: T, b: T): bool { if (isReference<T>() && !isString<T>()) return changetype<usize>(a) == changetype<usize>(b) || eqRef(changetype<Object?>(a), changetype<Object?>(b)); return a == b; }
function eqRef(a: Object?, b: Object?): bool { return a instanceof Dyn && b instanceof Dyn && eqDyn(changetype<Dyn?>(a), changetype<Dyn?>(b)); }

// ---------------------------------------------------------------- table.sort: ltablib.cpp, comparison for comparison
function wrongOrder(): void { throw new Error("invalid order function for sorting"); }
@unchecked @inline function lessT<T>(a: T, b: T): bool { if (isString<T>()) return strLess(changetype<string>(a), changetype<string>(b)); if (isReference<T>()) return dynLess(changetype<Dyn?>(a), changetype<Dyn?>(b)); return a < b; }
/// a < b of Luau for two values of any kind
export function dynLess(a: Dyn?, b: Dyn?): bool { if (a != null && b != null) { if (a.kind == 1 && b.kind == 1) return a.num < b.num; if (a.kind == 3 && b.kind == 3) return strLess(changetype<string>(a.ref), changetype<string>(b.ref)); } throw new Error("attempt to compare " + typeName(a) + " < " + typeName(b)); }
@unchecked @inline function swap<T>(a: StaticArray<T>, i: i32, j: i32): void { let t = a[i]; a[i] = a[j]; a[j] = t; }
@unchecked function siftBy<T>(a: StaticArray<T>, l: i32, u: i32, less: (a: T, b: T) => bool, root: i32): void {
    let count = u - l + 1;
    while (root * 2 + 2 < count) { let left = root * 2 + 1, right = left + 1, next = root; if (less(a[l + next], a[l + left])) next = left; if (less(a[l + next], a[l + right])) next = right; if (next == root) break; swap<T>(a, l + root, l + next); root = next; }
    let last = root * 2 + 1; if (last == count - 1 && less(a[l + root], a[l + last])) swap<T>(a, l + root, l + last);
}
@unchecked function sortBy<T>(a: StaticArray<T>, l: i32, u: i32, limit: i32, less: (a: T, b: T) => bool): void {
    while (l < u) {
        if (limit == 0) { let count = u - l + 1; for (let i = count / 2 - 1; i >= 0; i--) siftBy<T>(a, l, u, less, i); for (let i = count - 1; i > 0; i--) { swap<T>(a, l, l + i); siftBy<T>(a, l, l + i - 1, less, 0); } return; }
        if (less(a[u], a[l])) swap<T>(a, u, l); if (u - l == 1) break;
        let m = l + ((u - l) >> 1); if (less(a[m], a[l])) swap<T>(a, m, l); else if (less(a[u], a[m])) swap<T>(a, m, u); if (u - l == 2) break;
        let p = u - 1; swap<T>(a, m, p); let i = l, j = p;
        while (true) { while (less(a[++i], a[p])) if (i >= u) wrongOrder(); while (less(a[p], a[--j])) if (j <= l) wrongOrder(); if (j < i) break; swap<T>(a, i, j); }
        swap<T>(a, p, i); limit = (limit >> 1) + (limit >> 2);
        if (i - l < u - i) { sortBy<T>(a, l, i - 1, limit, less); l = i + 1; } else { sortBy<T>(a, i + 1, u, limit, less); u = i - 1; }
    }
}
@unchecked function siftPlain<T>(a: StaticArray<T>, l: i32, u: i32, root: i32): void {
    let count = u - l + 1;
    while (root * 2 + 2 < count) { let left = root * 2 + 1, right = left + 1, next = root; if (lessT<T>(a[l + next], a[l + left])) next = left; if (lessT<T>(a[l + next], a[l + right])) next = right; if (next == root) break; swap<T>(a, l + root, l + next); root = next; }
    let last = root * 2 + 1; if (last == count - 1 && lessT<T>(a[l + root], a[l + last])) swap<T>(a, l + root, l + last);
}
@unchecked function sortPlain<T>(a: StaticArray<T>, l: i32, u: i32, limit: i32): void {
    while (l < u) {
        if (limit == 0) { let count = u - l + 1; for (let i = count / 2 - 1; i >= 0; i--) siftPlain<T>(a, l, u, i); for (let i = count - 1; i > 0; i--) { swap<T>(a, l, l + i); siftPlain<T>(a, l, l + i - 1, 0); } return; }
        if (lessT<T>(a[u], a[l])) swap<T>(a, u, l); if (u - l == 1) break;
        let m = l + ((u - l) >> 1); if (lessT<T>(a[m], a[l])) swap<T>(a, m, l); else if (lessT<T>(a[u], a[m])) swap<T>(a, m, u); if (u - l == 2) break;
        let p = u - 1; swap<T>(a, m, p); let i = l, j = p, v = a[p];
        while (true) { while (lessT<T>(a[++i], v)) if (i >= u) wrongOrder(); while (lessT<T>(v, a[--j])) if (j <= l) wrongOrder(); if (j < i) break; swap<T>(a, i, j); }
        swap<T>(a, p, i); limit = (limit >> 1) + (limit >> 2);
        if (i - l < u - i) { sortPlain<T>(a, l, i - 1, limit); l = i + 1; } else { sortPlain<T>(a, i + 1, u, limit); u = i - 1; }
    }
}

// ---------------------------------------------------------------- math
export const math_pi: f64 = 3.141592653589793, math_huge: f64 = Infinity;
@inline export function math_floor(x: f64): f64 { return floor<f64>(x); }
@inline export function math_ceil(x: f64): f64 { return ceil<f64>(x); }
/// halves go away from 0, as in C
@inline export function math_round(x: f64): f64 { let t = trunc<f64>(x); return abs<f64>(x - t) >= 0.5 ? t + copysign<f64>(1, x) : t; }
@inline export function math_abs(x: f64): f64 { return abs<f64>(x); }
@inline export function math_sqrt(x: f64): f64 { return sqrt<f64>(x); }
@inline export function math_sign(x: f64): f64 { return x > 0 ? 1 : x < 0 ? -1 : 0; }
@inline export function math_min(a: f64, b: f64): f64 { return b < a ? b : a; }
@inline export function math_max(a: f64, b: f64): f64 { return b > a ? b : a; }
@inline export function math_min3(a: f64, b: f64, c: f64): f64 { return math_min(math_min(a, b), c); }
@inline export function math_max3(a: f64, b: f64, c: f64): f64 { return math_max(math_max(a, b), c); }
@inline export function math_min4(a: f64, b: f64, c: f64, d: f64): f64 { return math_min(math_min(math_min(a, b), c), d); }
@inline export function math_max4(a: f64, b: f64, c: f64, d: f64): f64 { return math_max(math_max(math_max(a, b), c), d); }
@inline export function math_clamp(x: f64, lo: f64, hi: f64): f64 { let r = x < lo ? lo : x; return r > hi ? hi : r; }
/// a % b
@inline export function math_mod(a: f64, b: f64): f64 { return a - floor<f64>(a / b) * b; }
/// a // b
@inline export function math_idiv(a: f64, b: f64): f64 { return floor<f64>(a / b); }
/// C's fmod: the sign of a
@unchecked export function math_fmod(a: f64, b: f64): f64 { let m = abs<f64>(b); if (abs<f64>(a) < m) return a; let i = near(a), j = near(b); if (<f64>i == a && <f64>j == b && j > 0) { let r = i % j; return r == 0 ? copysign<f64>(0, a) : <f64>r; } return a % b; }
/// a ^ b. Luau works out x^2, x^3 and x^0.5 itself when the exponent is written as a number in the program; with a fixed b the compiler leaves only that branch here.
@inline export function math_pow(a: f64, b: f64): f64 { return b == 2 ? a * a : b == 0.5 ? sqrt<f64>(a) : b == 3 ? a * a * a : powAny(a, b); }
function powAny(a: f64, b: f64): f64 { return a == 1 || (a == -1 && abs<f64>(b) == Infinity) ? 1 : Math.pow(a, b); }
@inline export function math_sin(x: f64): f64 { return Math.sin(x); }
@inline export function math_cos(x: f64): f64 { return Math.cos(x); }
@inline export function math_tan(x: f64): f64 { return Math.tan(x); }
@inline export function math_asin(x: f64): f64 { return Math.asin(x); }
@inline export function math_acos(x: f64): f64 { return Math.acos(x); }
@inline export function math_atan(x: f64): f64 { return Math.atan(x); }
@inline export function math_atan2(y: f64, x: f64): f64 { return Math.atan2(y, x); }
@inline export function math_tanh(x: f64): f64 { return Math.tanh(x); }
@inline export function math_exp(x: f64): f64 { return Math.exp(x); }
@inline export function math_log(x: f64): f64 { return Math.log(x); }
@inline export function math_log2(x: f64): f64 { return Math.log2(x); }
@inline export function math_log10(x: f64): f64 { return Math.log10(x); }
/// math.log(x, base)
export function math_logb(x: f64, base: f64): f64 { return base == 2 ? Math.log2(x) : base == 10 ? Math.log10(x) : Math.log(x) / Math.log(base); }
@inline export function math_deg(x: f64): f64 { return x / 0.017453292519943295; }
@inline export function math_rad(x: f64): f64 { return x * 0.017453292519943295; }

// math.random: PCG32 as in lmathlib.cpp; the Rive tool starts it like math.randomseed(1) (--seed)
let rng: u64 = 0;
@inline function pcg(): u32 { let o = rng; rng = o * 6364136223846793005 + 105; let x = <u32>(((o >> 18) ^ o) >> 27); return rotr<u32>(x, <u32>(o >> 59)); }
export function math_randomseed(x: f64): void { let s = x >= 2147483647 ? 2147483647 : x <= -2147483648 ? -2147483648 : <i32>x; rng = 0; pcg(); rng += <u64><i64>s; pcg(); }
math_randomseed(1);
/// the start of a game: another row of random numbers each time, as in Luau. seed() is Rive's own start value: with --seed=N it is N, so recorded runs stay the same; in a browser a large number, whose bits are mixed here because math_randomseed holds numbers at 2^31
export function math_randomstart(): void { const s = seed(); if (s >= -2147483648 && s <= 2147483647 && s == Math.floor(s)) { math_randomseed(s); return; } const b = reinterpret<u64>(s); math_randomseed(<f64><i32>(<u32>b ^ <u32>(b >> 32))); }
/// math.random()
export function math_random0(): f64 { let l = <u64>pcg(), h = <u64>pcg(); return <f64>(l | (h << 32)) * 5.421010862427522e-20; }
/// math.random(n)
export function math_random1(n: f64): f64 { return math_random2(1, n); }
/// math.random(a, b). The width in a step of its own: <u64>(a - b) would subtract in 64 bits.
@unchecked export function math_random2(a: f64, b: f64): f64 { let l = <i32>a, u = <i32>b; if (l > u) throw new Error("interval is empty"); let w: u32 = <u32>u - <u32>l; w++; let x = <u64>w * <u64>pcg(); return <f64><i32>(<u32>l + <u32>(x >> 32)); }

// math.noise: Perlin's, in 32 bit numbers
const HASH: StaticArray<u8> = [151,160,137,91,90,15,131,13,201,95,96,53,194,233,7,225,140,36,103,30,69,142,8,99,37,240,21,10,23,190,6,148,247,120,234,75,0,26,197,62,94,252,219,203,117,35,11,32,57,177,33,88,237,149,56,87,174,20,125,136,171,168,68,175,74,165,71,134,139,48,27,166,77,146,158,231,83,111,229,122,60,211,133,230,220,105,92,41,55,46,245,40,244,102,143,54,65,25,63,161,1,216,80,73,209,76,132,187,208,89,18,169,200,196,135,130,116,188,159,86,164,100,109,198,173,186,3,64,52,217,226,250,124,123,5,202,38,147,118,126,255,82,85,212,207,206,59,227,47,16,58,17,182,189,28,42,223,183,170,213,119,248,152,2,44,154,163,70,221,153,101,155,167,43,172,9,129,22,39,253,19,98,108,110,79,113,224,232,178,185,112,104,218,246,97,228,251,34,242,193,238,210,144,12,191,179,162,241,81,51,145,235,249,14,239,107,49,192,214,31,181,199,106,157,184,84,204,176,115,121,50,45,127,4,150,254,138,236,205,93,222,114,67,29,24,72,243,141,128,195,78,66,215,61,156,180,151];
const GX: StaticArray<f32> = [1,-1,1,-1,1,-1,1,-1,0,0,0,0,1,0,-1,0], GY: StaticArray<f32> = [1,1,-1,-1,0,0,0,0,1,-1,1,-1,1,-1,1,-1], GZ: StaticArray<f32> = [0,0,0,0,1,1,-1,-1,1,1,-1,-1,0,1,0,-1];
@inline function fade(t: f32): f32 { return t * t * t * (t * (t * 6 - 15) + 10); }
@inline function lerp(t: f32, a: f32, b: f32): f32 { return a + t * (b - a); }
@unchecked @inline function grad(h: i32, x: f32, y: f32, z: f32): f32 { h &= 15; return GX[h] * x + GY[h] * y + GZ[h] * z; }
@unchecked export function math_noise(a: f64, b: f64 = 0, c: f64 = 0): f64 {
    let x = <f32>a, y = <f32>b, z = <f32>c, fx = floor<f32>(x), fy = floor<f32>(y), fz = floor<f32>(z), xi = <i32>fx & 255, yi = <i32>fy & 255, zi = <i32>fz & 255, xf = x - fx, yf = y - fy, zf = z - fz, u = fade(xf), v = fade(yf), w = fade(zf), p = HASH;
    let A = (<i32>p[xi] + yi) & 255, aa = (<i32>p[A] + zi) & 255, ab = (<i32>p[A + 1] + zi) & 255, B = (<i32>p[xi + 1] + yi) & 255, ba = (<i32>p[B] + zi) & 255, bb = (<i32>p[B + 1] + zi) & 255;
    let la = lerp(u, grad(p[aa], xf, yf, zf), grad(p[ba], xf - 1, yf, zf)), lb = lerp(u, grad(p[ab], xf, yf - 1, zf), grad(p[bb], xf - 1, yf - 1, zf));
    let la1 = lerp(u, grad(p[aa + 1], xf, yf, zf - 1), grad(p[ba + 1], xf - 1, yf, zf - 1)), lb1 = lerp(u, grad(p[ab + 1], xf, yf - 1, zf - 1), grad(p[bb + 1], xf - 1, yf - 1, zf - 1));
    return <f64>lerp(w, lerp(v, la, lb), lerp(v, la1, lb1));
}

// ---------------------------------------------------------------- bit32
@unchecked @inline function bits(x: f64): u32 { return <u32><i64>x; } // by way of i64: a constant below zero would otherwise stop the script
@inline export function bit32_band(a: f64, b: f64): f64 { return <f64>(bits(a) & bits(b)); }
@inline export function bit32_bor(a: f64, b: f64): f64 { return <f64>(bits(a) | bits(b)); }
@inline export function bit32_bxor(a: f64, b: f64): f64 { return <f64>(bits(a) ^ bits(b)); }
@inline export function bit32_btest(a: f64, b: f64): bool { return (bits(a) & bits(b)) != 0; }
@inline export function bit32_bnot(a: f64): f64 { return <f64>(~bits(a)); }
@unchecked @inline function shl32(x: u32, n: i32): u32 { return n <= -32 || n >= 32 ? 0 : n >= 0 ? x << n : x >>> -n; }
@inline export function bit32_lshift(a: f64, n: f64): f64 { return <f64>shl32(bits(a), near(n)); }
@inline export function bit32_rshift(a: f64, n: f64): f64 { return <f64>shl32(bits(a), -near(n)); }
export function bit32_arshift(a: f64, n: f64): f64 { let x = bits(a), k = near(n); return k < 0 || <i32>x >= 0 ? <f64>shl32(x, -k) : k >= 32 ? 4294967295 : <f64><u32>(<i32>x >> k); }
@inline export function bit32_lrotate(a: f64, n: f64): f64 { return <f64>rotl<u32>(bits(a), <u32>near(n) & 31); }
@inline export function bit32_rrotate(a: f64, n: f64): f64 { return <f64>rotr<u32>(bits(a), <u32>near(n) & 31); }
@inline export function bit32_extract(a: f64, at: f64, width: f64 = 1): f64 { let w = near(width); return <f64>((bits(a) >>> near(at)) & (w >= 32 ? 0xffffffff : (<u32>1 << w) - 1)); }
@inline export function bit32_countrz(a: f64): f64 { return <f64>ctz<u32>(bits(a)); }
@inline export function bit32_countlz(a: f64): f64 { return <f64>clz<u32>(bits(a)); }

// ---------------------------------------------------------------- buffer, on ArrayBuffer
function outside(): void { throw new Error("buffer access out of bounds"); }
@unchecked @inline function whole(x: f64): i32 { let k = near(x); return <f64>k == x ? k : <i32>x; }
@unchecked @inline function spot(b: ArrayBuffer, at: f64, size: i32): usize { let o = whole(at); if (<i64><u32>o + size > <i64>b.byteLength) outside(); return changetype<usize>(b) + <usize>o; }
export function buffer_create(n: f64): ArrayBuffer { return new ArrayBuffer(<i32>n); }
@inline export function buffer_len(b: ArrayBuffer): f64 { return <f64>b.byteLength; }
@inline export function buffer_readu8(b: ArrayBuffer, at: f64): f64 { return <f64>load<u8>(spot(b, at, 1)); }
@inline export function buffer_readi8(b: ArrayBuffer, at: f64): f64 { return <f64>load<i8>(spot(b, at, 1)); }
@inline export function buffer_readu16(b: ArrayBuffer, at: f64): f64 { return <f64>load<u16>(spot(b, at, 2)); }
@inline export function buffer_readi16(b: ArrayBuffer, at: f64): f64 { return <f64>load<i16>(spot(b, at, 2)); }
@inline export function buffer_readu32(b: ArrayBuffer, at: f64): f64 { return <f64>load<u32>(spot(b, at, 4)); }
@inline export function buffer_readi32(b: ArrayBuffer, at: f64): f64 { return <f64>load<i32>(spot(b, at, 4)); }
@inline export function buffer_readf32(b: ArrayBuffer, at: f64): f64 { return <f64>load<f32>(spot(b, at, 4)); }
@inline export function buffer_readf64(b: ArrayBuffer, at: f64): f64 { return load<f64>(spot(b, at, 8)); }
@inline export function buffer_writeu8(b: ArrayBuffer, at: f64, v: f64): void { store<u8>(spot(b, at, 1), <u8>bits(v)); }
@inline export function buffer_writei8(b: ArrayBuffer, at: f64, v: f64): void { store<u8>(spot(b, at, 1), <u8>bits(v)); }
@inline export function buffer_writeu16(b: ArrayBuffer, at: f64, v: f64): void { store<u16>(spot(b, at, 2), <u16>bits(v)); }
@inline export function buffer_writei16(b: ArrayBuffer, at: f64, v: f64): void { store<u16>(spot(b, at, 2), <u16>bits(v)); }
@inline export function buffer_writeu32(b: ArrayBuffer, at: f64, v: f64): void { store<u32>(spot(b, at, 4), bits(v)); }
@inline export function buffer_writei32(b: ArrayBuffer, at: f64, v: f64): void { store<u32>(spot(b, at, 4), bits(v)); }
@inline export function buffer_writef32(b: ArrayBuffer, at: f64, v: f64): void { store<f32>(spot(b, at, 4), <f32>v); }
@inline export function buffer_writef64(b: ArrayBuffer, at: f64, v: f64): void { store<f64>(spot(b, at, 8), v); }
export function buffer_copy(to: ArrayBuffer, at: f64, from: ArrayBuffer, off: f64 = 0, count: f64 = NIL): void {
    let t = whole(at), f = whole(off), n = isNil(count) ? from.byteLength - f : whole(count);
    if (t < 0 || f < 0 || n < 0 || <i64>f + n > <i64>from.byteLength || <i64>t + n > <i64>to.byteLength) outside(); memory.copy(changetype<usize>(to) + t, changetype<usize>(from) + f, n);
}
export function buffer_fill(b: ArrayBuffer, at: f64, v: f64, count: f64 = NIL): void {
    let t = whole(at), n = isNil(count) ? b.byteLength - t : whole(count); if (t < 0 || n < 0 || <i64>t + n > <i64>b.byteLength) outside(); memory.fill(changetype<usize>(b) + t, <u8>bits(v), n);
}
export function buffer_readstring(b: ArrayBuffer, at: f64, count: f64): string { let n = whole(count); if (n < 0) outside(); return decode(spot(b, at, n), n); }
export function buffer_tostring(b: ArrayBuffer): string { return decode(changetype<usize>(b), b.byteLength); }
export function buffer_fromstring(s: string): ArrayBuffer { let i = info(s), b = new ArrayBuffer(i.n); memory.copy(changetype<usize>(b), changetype<usize>(i.b), i.n); return b; }
export function buffer_writestring(b: ArrayBuffer, at: f64, s: string, count: f64 = NIL): void { let i = info(s), n = isNil(count) ? i.n : whole(count); if (n < 0 || n > i.n) outside(); memory.copy(spot(b, at, n), changetype<usize>(i.b), n); }

// ---------------------------------------------------------------- strings
// Luau's strings are bytes, these here 16 bit signs. All places and lengths below are counted in bytes, as in Luau. A byte that is no part of
// a whole UTF-8 sign (a cut "é") stands in the text as the sign 0xDC00 + byte, so nothing gets lost; info() and decode() turn both ways.
class Bytes { constructor(public s: string, public ascii: bool, public n: i32, public b: StaticArray<u8>) {} }
const known: StaticArray<Bytes?> = new StaticArray<Bytes?>(64);
let cuts: bool = false; // a text with a cut sign has been made
@unchecked function plain(s: string): bool {
    let p = changetype<usize>(s), n = s.length, i = 0; if (n < 4) { for (; i < n; i++) if (load<u16>(p + (<usize>i << 1)) > 127) return false; return true; }
    for (; i + 4 <= n; i += 4) if (load<u64>(p + (<usize>i << 1)) & 0xff80ff80ff80ff80) return false; return (load<u64>(p + (<usize>(n - 4) << 1)) & 0xff80ff80ff80ff80) == 0;
}
// the bytes of a text; the last ones asked for are kept, so walking through a long text does not turn it round again at every step
@unchecked function info(s: string): Bytes {
    let k = <i32>((changetype<usize>(s) >> 4) & 63), e = known[k]; if (e != null && changetype<usize>(e.s) == changetype<usize>(s)) return e;
    let f = known[k ^ 1]; if (f != null && changetype<usize>(f.s) == changetype<usize>(s)) return f; known[k ^ 1] = e; // two places for each: two long texts read by turns must not push each other out
    let n = s.length, p = changetype<usize>(s), all = true, m = n; for (let i = 0; i < n; i++) { let c = <i32>load<u16>(p + (<usize>i << 1)); if (c > 127) { all = false; m += c < 0x800 || (c >= 0xdc00 && c < 0xe000 && !(i > 0 && (load<u16>(p + (<usize>(i - 1) << 1)) & 0xfc00) == 0xd800)) ? 1 : 2; } }
    let b = new StaticArray<u8>(m), o = 0;
    for (let i = 0; i < n; i++) {
        let c = <i32>load<u16>(p + (<usize>i << 1));
        if (c < 128) b[o++] = <u8>c; else if (c < 0x800) { b[o++] = <u8>(0xc0 | (c >> 6)); b[o++] = <u8>(0x80 | (c & 63)); }
        else if ((c & 0xfc00) == 0xd800 && i + 1 < n && (load<u16>(p + (<usize>(i + 1) << 1)) & 0xfc00) == 0xdc00) { c = 0x10000 + ((c & 1023) << 10) + (<i32>load<u16>(p + (<usize>++i << 1)) & 1023); b[o++] = <u8>(0xf0 | (c >> 18)); b[o++] = <u8>(0x80 | ((c >> 12) & 63)); b[o++] = <u8>(0x80 | ((c >> 6) & 63)); b[o++] = <u8>(0x80 | (c & 63)); }
        else if (c >= 0xdc80 && c < 0xdd00) b[o++] = <u8>(c & 255);
        else { b[o++] = <u8>(0xe0 | (c >> 12)); b[o++] = <u8>(0x80 | ((c >> 6) & 63)); b[o++] = <u8>(0x80 | (c & 63)); }
    }
    if (o != m) { let w = new StaticArray<u8>(o); memory.copy(changetype<usize>(w), changetype<usize>(b), min(o, m)); b = w; }
    e = new Bytes(s, all, o, b); known[k] = e; return e;
}
let units: StaticArray<u16> = new StaticArray<u16>(256);
@unchecked function decode(p: usize, n: i32): string {
    if (n == 0) return ""; if (units.length < n) units = new StaticArray<u16>(n * 2); let u = units, o = 0, i = 0;
    while (i < n) {
        let c = <i32>load<u8>(p + i); if (c < 128) { u[o++] = <u16>c; i++; continue; }
        let need = c >= 0xc2 && c < 0xe0 ? 1 : c >= 0xe0 && c < 0xf0 ? 2 : c >= 0xf0 && c < 0xf5 ? 3 : 0, v = need == 1 ? c & 31 : need == 2 ? c & 15 : c & 7, ok = need > 0 && i + need < n;
        if (ok) { for (let k = 1; k <= need; k++) { let d = <i32>load<u8>(p + i + k); if ((d & 0xc0) != 0x80) { ok = false; break; } v = (v << 6) | (d & 63); } if (need == 2 && (v < 0x800 || (v >= 0xd800 && v < 0xe000)) || need == 3 && (v < 0x10000 || v > 0x10ffff)) ok = false; }
        if (!ok) { u[o++] = <u16>(0xdc00 | c); i++; cuts = true; } else { if (v < 0x10000) u[o++] = <u16>v; else { v -= 0x10000; u[o++] = <u16>(0xd800 | (v >> 10)); u[o++] = <u16>(0xdc00 | (v & 1023)); } i += need + 1; }
    }
    return String.UTF16.decodeUnsafe(changetype<usize>(u), <usize>o << 1);
}
// parts of cut signs that came together again become one sign
@unchecked function tidy(s: string): string { if (!cuts) return s; let n = s.length, p = changetype<usize>(s); for (let i = 0; i < n; i++) { let c = <i32>load<u16>(p + (<usize>i << 1)); if (c >= 0xdc80 && c < 0xdd00 && (i == 0 || (load<u16>(p + (<usize>(i - 1) << 1)) & 0xfc00) != 0xd800)) { let b = info(s); return decode(changetype<usize>(b.b), b.n); } } return s; }
// luaS_hash. The last texts asked for are kept with their number: keys are mostly the same few constants.
const hashed: StaticArray<string?> = new StaticArray<string?>(256), hashes: StaticArray<u32> = new StaticArray<u32>(256);
@unchecked function strHash(s: string): u32 { let k = <i32>((changetype<usize>(s) >> 4) & 255); if (changetype<usize>(hashed[k]) == changetype<usize>(s)) return hashes[k]; let h = rawHash(s); hashed[k] = s; hashes[k] = h; return h; }
@unchecked function rawHash(s: string): u32 {
    let n = s.length, h = <u32>n; if (n < 32) { let p = changetype<usize>(s), all: u32 = 0; for (let q = p + (<usize>n << 1); q > p;) { q -= 2; let c = <u32>load<u16>(q); all |= c; h ^= (h << 5) + (h >> 2) + c; } if (all < 128) return h; }
    return longHash(info(s));
}
@unchecked function longHash(i: Bytes): u32 {
    let n = i.n, h = <u32>n, a: u32 = 0, b: u32 = 0, p = changetype<usize>(i.b);
    while (n >= 32) { a += load<u32>(p); b += load<u32>(p + 4); h += load<u32>(p + 8); a ^= h; a -= rotr<u32>(h, 14); b ^= a; b -= rotr<u32>(a, 11); h ^= b; h -= rotr<u32>(b, 25); p += 12; n -= 12; }
    for (let k = n; k > 0; k--) h ^= (h << 5) + (h >> 2) + <u32>load<u8>(p + k - 1); return h;
}
/// a < b for texts: byte by byte
@unchecked export function strLess(a: string, b: string): bool {
    let n = min(a.length, b.length), p = changetype<usize>(a), q = changetype<usize>(b); for (let i = 0; i < n; i++) { let c = load<u16>(p + (<usize>i << 1)), d = load<u16>(q + (<usize>i << 1)); if (c != d) { if ((c >= 0xd800 && d > 127) || (d >= 0xd800 && c > 127)) return bytesLess(info(a), info(b)); return c < d; } } return a.length < b.length;
}
@unchecked function bytesLess(a: Bytes, b: Bytes): bool { let n = min(a.n, b.n); for (let i = 0; i < n; i++) if (a.b[i] != b.b[i]) return a.b[i] < b.b[i]; return a.n < b.n; }
@inline function short(s: string): bool { return s.length <= 24 ? plain(s) : info(s).ascii; }
/// #s
export function string_len(s: string): f64 { return short(s) ? <f64>s.length : <f64>info(s).n; }
@inline function relative(p: i32, n: i32): i32 { return p >= 0 ? p : p + n + 1 >= 0 ? p + n + 1 : 0; }
const ones: StaticArray<string?> = new StaticArray<string?>(128);
@unchecked function one(c: i32): string { let s = ones[c]; if (s == null) { s = String.fromCharCode(c); ones[c] = s; } return s; }
export function string_sub(s: string, from: f64, to: f64 = -1): string {
    let easy = short(s), n = easy ? s.length : info(s).n, a = relative(whole(from), n), b = relative(whole(to), n); if (a < 1) a = 1; if (b > n) b = n; if (a > b) return ""; if (a == 1 && b == n) return s;
    if (easy) return a == b ? one(s.charCodeAt(a - 1)) : s.substring(a - 1, b); return decode(changetype<usize>(info(s).b) + (a - 1), b - a + 1);
}
/// string.byte(s, i): nil outside
export function string_byte(s: string, at: f64 = 1): f64 { let easy = short(s), n = easy ? s.length : info(s).n, p = relative(whole(at), n); if (p < 1 || p > n) return NIL; return easy ? <f64>s.charCodeAt(p - 1) : <f64>unchecked(info(s).b[p - 1]); }
/// string.byte(s, i, j): all of them
export function string_bytes(s: string, from: f64, to: f64): Tab<f64> { let i = info(s), a = relative(whole(from), i.n), b = relative(whole(to), i.n), t = new Tab<f64>(0); if (a < 1) a = 1; if (b > i.n) b = i.n; for (; a <= b; a++) t.push(<f64>unchecked(i.b[a - 1])); return t; }
const few: StaticArray<u8> = new StaticArray<u8>(4);
@unchecked export function string_char(a: f64): string { let c = <i32>a; if (<u32>c < 128) return one(c); if (<u32>c > 255) throw new Error("invalid value"); few[0] = <u8>c; return decode(changetype<usize>(few), 1); }
@unchecked export function string_char2(a: f64, b: f64): string { few[0] = <u8><i32>a; few[1] = <u8><i32>b; return decode(changetype<usize>(few), 2); }
@unchecked export function string_char3(a: f64, b: f64, c: f64): string { few[0] = <u8><i32>a; few[1] = <u8><i32>b; few[2] = <u8><i32>c; return decode(changetype<usize>(few), 3); }
export function string_rep(s: string, n: f64): string { return n < 1 ? "" : tidy(s.repeat(<i32>n)); }
@unchecked function cased(s: string, from: i32, to: i32): string { let n = s.length, i = 0; for (; i < n; i++) { let c = s.charCodeAt(i); if (c >= from && c <= to) break; } if (i == n) return s; let u = new StaticArray<u16>(n); for (i = 0; i < n; i++) { let c = s.charCodeAt(i); u[i] = <u16>(c >= from && c <= to ? c ^ 32 : c); } return String.UTF16.decodeUnsafe(changetype<usize>(u), <usize>n << 1); }
export function string_lower(s: string): string { return cased(s, 65, 90); }
export function string_upper(s: string): string { return cased(s, 97, 122); }
@unchecked export function string_reverse(s: string): string { let i = info(s), n = i.n, b = new StaticArray<u8>(n); for (let k = 0; k < n; k++) b[k] = i.b[n - 1 - k]; return decode(changetype<usize>(b), n); }
export function string_split(s: string, sep: string = ","): Tab<string?> {
    let t = new Tab<string?>(0), m = sep.length; if (m == 0) { let i = info(s); for (let k = 1; k <= i.n; k++) t.push(string_sub(s, <f64>k, <f64>k)); return t; }
    let from = 0; while (true) { let at = s.indexOf(sep, from); if (at < 0) break; t.push(s.substring(from, at)); from = at + m; } t.push(from == 0 ? s : s.substring(from)); return t;
}
/// utf8.len: nil when the text is not whole
export function utf8_len(s: string): f64 { let n = s.length, r = 0; for (let i = 0; i < n; i++) { let c = s.charCodeAt(i); if ((c & 0xfc00) == 0xd800 && i + 1 < n) i++; else if (c >= 0xdc80 && c < 0xdd00) return NIL; r++; } return <f64>r; }
/// utf8.offset(s, n): the byte at which sign n begins
@unchecked export function utf8_offset(s: string, at: f64): f64 {
    let b = info(s), n = whole(at), len = b.n, i = n >= 0 ? 0 : len, d = b.b; if (n == 0) { while (i > 0 && i < len && (d[i] & 0xc0) == 0x80) i--; return <f64>(i + 1); }
    if (i < len && (d[i] & 0xc0) == 0x80) throw new Error("initial position is a continuation byte");
    if (n < 0) { while (n < 0 && i > 0) { do i--; while (i > 0 && (d[i] & 0xc0) == 0x80); n++; } } else { n--; while (n > 0 && i < len) { do i++; while (i < len && (d[i] & 0xc0) == 0x80); n--; } }
    return n == 0 ? <f64>(i + 1) : NIL;
}
export function utf8_char(c: f64): string { return String.fromCodePoint(<i32>c); }

/// tonumber(text): nil when it is no number
@inline function space(c: i32): bool { return c == 32 || (c >= 9 && c <= 13); }
const TENS: StaticArray<f64> = [1, 1e1, 1e2, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8, 1e9, 1e10, 1e11, 1e12, 1e13, 1e14, 1e15, 1e16, 1e17, 1e18, 1e19, 1e20, 1e21, 1e22];
@unchecked export function tonumber(s: string?): f64 {
    if (s == null) return NIL; let i = 0, n = s.length; while (i < n && space(s.charCodeAt(i))) i++; while (n > i && space(s.charCodeAt(n - 1))) n--; if (i == n) return NIL;
    let a = i, c = s.charCodeAt(i), minus = c == 45; if (minus || c == 43) i++; if (i == n) return NIL;
    if (s.charCodeAt(i) == 48 && i + 2 < n && (s.charCodeAt(i + 1) | 32) == 120) { let v: f64 = 0; for (i += 2; i < n; i++) { let d = digit(s.charCodeAt(i)); if (d > 15) return NIL; v = v * 16 + <f64>d; } return minus ? -v : v; }
    let m: u64 = 0, seen = 0, used = 0, e = 0, point = false;
    for (; i < n; i++) { c = s.charCodeAt(i); if (c == 46) { if (point) return NIL; point = true; continue; } if (c < 48 || c > 57) break; seen++; if (used > 0 || c != 48) { if (used < 19) { m = m * 10 + <u64>(c - 48); if (point) e--; } else if (!point) e++; used++; } else if (point) e--; }
    if (seen == 0) { let w = s.substring(minus || s.charCodeAt(a) == 43 ? a + 1 : a, n).toLowerCase(); return w == "nan" ? NaN : w == "inf" || w == "infinity" ? (minus ? -Infinity : Infinity) : NIL; }
    if (i < n) { if ((s.charCodeAt(i) | 32) != 101) return NIL; i++; let down = false; if (i < n) { c = s.charCodeAt(i); if (c == 45 || c == 43) { down = c == 45; i++; } } if (i == n) return NIL; let x = 0; for (; i < n; i++) { c = s.charCodeAt(i); if (c < 48 || c > 57) return NIL; if (x < 100000) x = x * 10 + c - 48; } e += down ? -x : x; }
    let v: f64; if (m == 0) v = 0; else if (used <= 19 && m <= 9007199254740992 && e >= -22 && e <= 22) v = e < 0 ? <f64>m / TENS[-e] : <f64>m * TENS[e]; else return parseFloat(s.substring(a, n));
    return minus ? -v : v;
}
@inline function digit(c: i32): i32 { return c >= 48 && c <= 57 ? c - 48 : (c | 32) >= 97 && (c | 32) <= 122 ? (c | 32) - 87 : 99; }
/// tonumber(text, base)
@unchecked export function tonumberBase(s: string?, base: f64): f64 {
    if (base == 10) return tonumber(s); if (s == null) return NIL; let i = 0, n = s.length, b = <i32>base; while (i < n && space(s.charCodeAt(i))) i++; while (n > i && space(s.charCodeAt(n - 1))) n--; let minus = i < n && s.charCodeAt(i) == 45; if (minus || i < n && s.charCodeAt(i) == 43) i++;
    if (b == 16 && i + 2 < n && s.charCodeAt(i) == 48 && (s.charCodeAt(i + 1) | 32) == 120) i += 2; if (i >= n) return NIL; let v: u64 = 0, full = false; for (; i < n; i++) { let d = digit(s.charCodeAt(i)); if (d >= b) return NIL; if (v > (~(<u64>0) - <u64>d) / <u64>b) full = true; v = v * <u64>b + <u64>d; } return full ? 18446744073709551615.0 : <f64>(minus ? <u64>0 - v : v);
}
export function tonumberDyn(d: Dyn?): f64 { return d == null ? NIL : d.kind == 1 ? d.num : d.kind == 3 ? tonumber(changetype<string?>(d.ref)) : NIL; }

/// string.format: string_format("%d of %s", [fmtNum(3), fmtStr("x")])
export function string_format(f: string, a: Array<FormatArg>): string { return format(f, a); }
@inline export function fmtNum(x: f64): FormatArg { return FormatArg.number(x); }
@inline export function fmtStr(s: string?): FormatArg { return FormatArg.string(s == null ? "nil" : s); }
export function fmtDyn(d: Dyn?): FormatArg { return d != null && d.kind == 1 ? FormatArg.number(d.num) : FormatArg.string(dynText(d)); }

// ---------------------------------------------------------------- patterns: lstrlib.cpp
function wrongPattern(): void { throw new Error("malformed pattern"); }
/// What a search found. Its texts: cap(1), cap(2) ...; without captures in the pattern cap(1) is the whole match. After a miss `ok` is false and every cap is null.
export class Found {
    ok: bool = false; at: i32 = 0; end: i32 = 0; level: i32 = 0; src: Bytes; pat: StaticArray<u8>; from: StaticArray<i32> = new StaticArray<i32>(32); size: StaticArray<i32> = new StaticArray<i32>(32); next_: i32 = 0;
    constructor(s: string, p: string) { this.src = info(s); this.pat = info(p).b; }
    piece(a: i32, n: i32): string { let s = this.src; return s.ascii ? (n == 1 ? one(<i32>unchecked(s.b[a])) : s.s.substring(a, a + n)) : decode(changetype<usize>(s.b) + a, n); }
    /// capture i, from 1
    cap(i: i32): string? { if (!this.ok) return null; if (i > this.level) return i == 1 && this.level == 0 ? this.piece(this.at, this.end - this.at) : null; let n = unchecked(this.size[i - 1]); if (n < 0) throw new Error("place captures are not supported"); return this.piece(unchecked(this.from[i - 1]), n); }
    /// for a in string.gmatch(s, p): while (m.next()) { let a = m.cap(1); ... }
    next(): bool { let n = this.src.n; for (let i = this.next_; i <= n; i++) { this.level = 0; let e = this.match(i, 0); if (e >= 0) { this.at = i; this.end = e; this.next_ = e == i ? e + 1 : e; this.ok = true; return true; } } this.next_ = n + 1; this.ok = false; return false; }
    search(from: i32): bool {
        let p = this.pat, anchor = p.length > 0 && unchecked(p[0]) == 94, i = from; while (true) { this.level = 0; let e = this.match(i, anchor ? 1 : 0); if (e >= 0) { this.at = i; this.end = e; this.ok = true; return true; } i++; if (i > this.src.n || anchor) break; } this.ok = false; return false;
    }
    tryAt(s: i32, p: i32): i32 { return this.match(s, p); }
    @unchecked private classEnd(p: i32): i32 {
        let P = this.pat, n = P.length; if (p >= n) wrongPattern(); let c = P[p++]; if (c == 37) { if (p >= n) wrongPattern(); return p + 1; }
        if (c == 91) { if (p < n && P[p] == 94) p++; do { if (p >= n) wrongPattern(); if (P[p++] == 37 && p < n) p++; } while (p >= n || P[p] != 93); return p + 1; } return p;
    }
    @unchecked private set(c: i32, p: i32, e: i32): bool { let P = this.pat, sig = true; if (P[p + 1] == 94) { sig = false; p++; } while (++p < e) { let q = <i32>P[p]; if (q == 37) { p++; if (kindOf(c, P[p])) return sig; } else if (p + 2 < e && P[p + 1] == 45) { p += 2; if (q <= c && c <= <i32>P[p]) return sig; } else if (q == c) return sig; } return !sig; }
    @unchecked private single(s: i32, p: i32, ep: i32): bool { let S = this.src; if (s >= S.n) return false; let c = <i32>S.b[s], q = <i32>this.pat[p]; return q == 46 ? true : q == 37 ? kindOf(c, this.pat[p + 1]) : q == 91 ? this.set(c, p, ep - 1) : q == c; }
    @unchecked private match(s: i32, p: i32): i32 {
        let P = this.pat, n = P.length, S = this.src.b, end = this.src.n;
        while (p < n) {
            let c = P[p];
            if (c == 40) { let l = this.level; if (l >= 32) wrongPattern(); let here = p + 1 < n && P[p + 1] == 41; this.from[l] = s; this.size[l] = here ? -2 : -1; this.level = l + 1; let r = this.match(s, here ? p + 2 : p + 1); if (r < 0) this.level--; return r; }
            if (c == 41) { let l = this.level - 1; while (l >= 0 && this.size[l] != -1) l--; if (l < 0) wrongPattern(); this.size[l] = s - this.from[l]; let r = this.match(s, p + 1); if (r < 0) this.size[l] = -1; return r; }
            if (c == 36 && p + 1 == n) return s == end ? s : -1;
            if (c == 37 && p + 1 < n) { let d = P[p + 1];
                if (d == 98) { if (p + 3 >= n) wrongPattern(); if (s >= end || S[s] != P[p + 2]) return -1; let b = P[p + 2], e = P[p + 3], cont = 1, q = s; s = -1; while (++q < end) { let x = S[q]; if (x == e) { if (--cont == 0) { s = q + 1; break; } } else if (x == b) cont++; } if (s < 0) return -1; p += 4; continue; }
                if (d == 102) { p += 2; if (p >= n || P[p] != 91) wrongPattern(); let ep = this.classEnd(p), was = s == 0 ? 0 : <i32>S[s - 1]; if (this.set(was, p, ep - 1) || !this.set(s < end ? <i32>S[s] : 0, p, ep - 1)) return -1; p = ep; continue; }
                if (d >= 48 && d <= 57) { let l = <i32>d - 49; if (l < 0 || l >= this.level || this.size[l] == -1) wrongPattern(); let len = this.size[l]; if (end - s < len || sameBytes(changetype<usize>(S) + this.from[l], changetype<usize>(S) + s, len) != 0) return -1; s += len; p += 2; continue; } }
            let ep = this.classEnd(p), m = ep < n ? <i32>P[ep] : 0;
            if (m == 63) { if (this.single(s, p, ep)) { let r = this.match(s + 1, ep + 1); if (r >= 0) return r; } p = ep + 1; continue; }
            if (m == 43 || m == 42) { let i = 0; if (m == 43) { if (!this.single(s, p, ep)) return -1; s++; } while (this.single(s + i, p, ep)) i++; if (ep + 1 >= n) return s + i; while (i >= 0) { let r = this.match(s + i, ep + 1); if (r >= 0) return r; i--; } return -1; }
            if (m == 45) { while (true) { let r = this.match(s, ep + 1); if (r >= 0) return r; if (this.single(s, p, ep)) s++; else return -1; } }
            if (!this.single(s, p, ep)) return -1; s++; p = ep;
        }
        return s;
    }
}
function kindOf(c: i32, k: i32): bool {
    let l = k | 32, r: bool, low = c >= 97 && c <= 122, up = c >= 65 && c <= 90, num = c >= 48 && c <= 57; if (!(k >= 65 && k <= 90 || k >= 97 && k <= 122)) return k == c;
    if (l == 97) r = low || up; else if (l == 100) r = num; else if (l == 108) r = low; else if (l == 115) r = space(c); else if (l == 117) r = up; else if (l == 119) r = low || up || num; else if (l == 120) r = num || (c | 32) >= 97 && (c | 32) <= 102; else if (l == 112) r = c > 32 && c < 127 && !low && !up && !num; else if (l == 99) r = c < 32 || c == 127; else if (l == 103) r = c > 32 && c < 127; else return k == c;
    return k == l ? r : !r;
}
/// where string.find found it; `from` is nil after a miss
export struct Span { from: f64; to: f64; }
function hasSigns(p: string): bool { for (let i = 0; i < p.length; i++) { let c = p.charCodeAt(i); if (c == 94 || c == 36 || c == 42 || c == 43 || c == 63 || c == 46 || c == 40 || c == 91 || c == 37 || c == 45) return true; } return false; }
/// string.find(s, p, init, plain): both places. Captures are not given.
export function string_find(s: string, p: string, init: f64 = 1, exact: bool = false): Span {
    let r: Span; r.from = NIL; r.to = NIL; let easy = short(s), n = easy ? s.length : info(s).n, a = relative(whole(init), n); if (a < 1) a = 1; if (a > n + 1) return r;
    if (exact || !hasSigns(p)) {
        if (easy) { let i = p.length == 0 ? a - 1 : s.indexOf(p, a - 1); if (i >= 0) { r.from = <f64>(i + 1); r.to = <f64>(i + p.length); } return r; }
        let S = info(s).b, P = info(p).b, m = P.length; for (let i = a - 1; i + m <= n; i++) if (sameBytes(changetype<usize>(S) + i, changetype<usize>(P), m) == 0) { r.from = <f64>(i + 1); r.to = <f64>(i + m); return r; } return r;
    }
    let f = new Found(s, p); if (f.search(a - 1)) { r.from = <f64>(f.at + 1); r.to = <f64>f.end; } return r;
}
/// string.match(s, p, init): let m = string_match(s, p), a = m.cap(1), b = m.cap(2)
export function string_match(s: string, p: string, init: f64 = 1): Found { let f = new Found(s, p), a = relative(whole(init), f.src.n); if (a < 1) a = 1; if (a <= f.src.n + 1) f.search(a - 1); return f; }
export function string_gmatch(s: string, p: string): Found { return new Found(s, p); }
/// string.gsub: the text and how often
export class Replaced { constructor(public text: string, public count: f64) {} }
@unchecked function sameBytes(p: usize, q: usize, n: i32): i32 { for (let i = 0; i < n; i++) if (load<u8>(p + i) != load<u8>(q + i)) return 1; return 0; }
let out: StaticArray<u8> = new StaticArray<u8>(512), outN: i32 = 0;
@unchecked function put(p: usize, n: i32): void { if (outN + n > out.length) { let b = new StaticArray<u8>((outN + n) * 2); memory.copy(changetype<usize>(b), changetype<usize>(out), outN); out = b; } memory.copy(changetype<usize>(out) + outN, p, n); outN += n; }
// how: 0 text, 1 table, 2 function
@unchecked function replace(s: string, p: string, how: i32, r: string, t: StrMap<string?>?, f: ((m: Found) => string?)?, most: i32): Replaced {
    let m = new Found(s, p), S = changetype<usize>(m.src.b), n = m.src.n, src = 0, count = 0, anchor = m.pat.length > 0 && m.pat[0] == 94, R = info(r), start = outN;
    while (count < most) {
        m.level = 0; let e = m.tryAt(src, anchor ? 1 : 0);
        if (e >= 0) {
            count++; m.at = src; m.end = e; m.ok = true;
            if (how == 0) { let b = R.b, k = R.n; for (let i = 0; i < k; i++) { let c = b[i]; if (c != 37) put(changetype<usize>(b) + i, 1); else { i++; let d = i < k ? <i32>b[i] : 0; if (d == 48) put(S + src, e - src); else if (d >= 49 && d <= 57) { let l = d - 49; if (l >= m.level) { if (l != 0) throw new Error("invalid capture index"); put(S + src, e - src); } else put(S + m.from[l], m.size[l]); } else if (d == 37) put(changetype<usize>(b) + i, 1); else throw new Error("invalid use of '%' in replacement string"); } } }
            else { let w = how == 1 ? t!.get(m.cap(1)) : f!(m); if (w == null) put(S + src, e - src); else { let i = info(w); put(changetype<usize>(i.b), i.n); } }
        }
        if (e >= 0 && e > src) src = e; else if (src < n) { put(S + src, 1); src++; } else break;
        if (anchor) break;
    }
    if (count == 0) { outN = start; return new Replaced(s, 0); } put(S + src, n - src); let text = decode(changetype<usize>(out) + start, outN - start); outN = start; return new Replaced(text, <f64>count);
}
export function string_gsub(s: string, p: string, r: string, most: f64 = 2147483647): Replaced { return replace(s, p, 0, r, null, null, <i32>most); }
export function string_gsubMap(s: string, p: string, t: StrMap<string?>, most: f64 = 2147483647): Replaced { return replace(s, p, 1, "", t, null, <i32>most); }
export function string_gsubFn(s: string, p: string, f: (m: Found) => string?, most: f64 = 2147483647): Replaced { return replace(s, p, 2, "", null, f, <i32>most); }

// ---------------------------------------------------------------- os
export function os_clock(): f64 { return clock(); }
export function os_time(): f64 { return time(); }

// loops.as : small pieces the translator uses that are not one of Luau's own functions
/// Asked once before a loop over all of a table. Only tables of yes and no, which cannot tell nil from false, need it: how long the list is now, then all keys outside it. For the others null.
@inline export function farKeys<T>(t: Tab<T>): StaticArray<f64>? { if (isBoolean<T>()) return t.hasFar ? startKeys<T>(t) : null; return null; }
@unchecked function startKeys<T>(t: Tab<T>): StaticArray<f64> { let f = t.far(), r = new StaticArray<f64>(f.length + 1); r[0] = <f64>t.n; for (let i = 0; i < f.length; i++) r[i + 1] = f[i]; return r; }
/// key of place i; nil when the place is empty, and t.set(nil, nil) does nothing
@unchecked @inline export function keyNo<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): f64 { return i < t.n && !t.odd ? <f64>(i + 1) : lateKey<T>(t, i, far); }
@unchecked function lateKey<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): f64 { if (far != null) { let n = <i32>far[0]; return i < n ? <f64>(i + 1) : far[i - n + 1]; } if (i < t.cap) return i < t.n && !isNilT<T>(t.a[i]) ? <f64>(i + 1) : NIL; let d = t.nodes; i -= t.cap; return d != null && i < d.slots && d.live(i) ? d.keys[i] : NIL; }
/// what the original program counts as "yes": not nil, false, 0 or ""
@inline export function jsNum(x: f64): bool { return x != 0 && !isNil(x); }
@inline export function jsStr(s: string?): bool { return s != null && s.length > 0; }
export function jsDyn(d: Dyn?): bool { return d != null && (d.kind == 1 ? d.num != 0 : d.kind == 2 ? d.num != 0 : d.kind == 3 ? changetype<string>(d.ref).length > 0 : true); }
@inline export function math_sq(x: f64): f64 { return x * x; }
@inline export function math_trunc(x: f64): f64 { return Math.trunc(x); }
export function tab_max(t: Tab<f64>): f64 { let m = t.at(0); for (let i = 1; i < t.n; i++) { let v = t.at(i); if (v > m) m = v; } return m; }
export function tab_min(t: Tab<f64>): f64 { let m = t.at(0); for (let i = 1; i < t.n; i++) { let v = t.at(i); if (v < m) m = v; } return m; }
export function fail(text: string): void { throw new Error(text); }
/// A map that looks further when it has no value of its own: in one or two other maps, setmetatable({ ... }, { __index = parent }), or by asking a function, { __index = function(t, k) ... end }.
export class ProtoMap<T> extends StrMap<T> {
    up: ProtoMap<T>? = null; next: ProtoMap<T>? = null; miss: ((t: ProtoMap<T>?, k: string?) => T)? = null;
    constructor(hint: i32 = 0) { super(hint); }
    under(p: ProtoMap<T>?, q: ProtoMap<T>? = null): ProtoMap<T> { this.up = p; this.next = q; return this; }
    ask(f: (t: ProtoMap<T>?, k: string?) => T): ProtoMap<T> { this.miss = f; return this; }
    look(k: string?): T {
        let m: ProtoMap<T>? = this; while (m != null) {
            let v = m.get(k); if (!isNilT<T>(v)) return v; if (m.miss != null) return m.miss!(m, k);
            if (m.next != null && m.up != null) { v = m.up!.look(k); if (!isNilT<T>(v)) return v; m = m.next; } else m = m.up;
        } return nilOf<T>();
    }
    override copy_(): Thing { return this.cloneMap(); }
    cloneMap(): ProtoMap<T> { let o = new ProtoMap<T>(0); o.copyFrom(this); o.up = this.up; o.next = this.next; o.miss = this.miss; return o; }
}
/// A list, or a table with numbers as keys, that asks a function for what it does not have.
export class ProtoTab<T> extends Tab<T> {
    miss: ((t: ProtoTab<T>?, k: f64) => T)? = null;
    constructor(cap: i32 = 0) { super(cap); }
    ask(f: (t: ProtoTab<T>?, k: f64) => T): ProtoTab<T> { this.miss = f; return this; }
    look(k: f64): T { let v = this.get(k); return isNilT<T>(v) && this.miss != null ? this.miss!(this, k) : v; }
    override copy_(): Thing { return this.cloneTab(); }
    // with its holes and its far keys
    cloneTab(): ProtoTab<T> { let o = new ProtoTab<T>(this.cap), n = this.n, d = this.nodes; for (let i = 0; i < n; i++) o.a[i] = this.a[i]; o.n = n; o.odd = this.odd; o.hint = this.hint; if (d != null) { let e = new Nodes<f64, T>(0); e.copyFrom(d); o.nodes = e; o.hasFar = this.hasFar; } o.miss = this.miss; return o; }
}
/// list helpers of the program with a fixed meaning; a list that is not there counts as empty
@unchecked export function appendTab<T>(to: Tab<T>, from: Tab<T>?): Tab<T> { if (from != null) for (let i = 0; i < from.n; i++) { let v = from.at(i); if (isNilT<T>(v)) break; to.push(v); } return to; }
export function pushTab<T>(t: Tab<T>, v: T): f64 { t.push(v); return t.len(); }
export function unshiftTab<T>(t: Tab<T>, v: T): f64 { t.insert(1, v); return t.len(); }
/// takes n things out of a list from the place at, counted from 0, and gives them back
/// A.slice of the scripts: from and to count from 0, negative ones from the end
export function sliceTab<T>(t: Tab<T>, from: f64 = 0, to: f64 = NIL): Tab<T> { let len = t.len(), o = new Tab<T>(0); if (isNil(from)) from = 0; if (isNil(to)) to = len; if (from < 0) from += len; if (to < 0) to += len; let end = Math.min(to, len); for (let i = from + 1; i <= end; i++) o.push(t.get(i)); return o; }
export function spliceTab<T>(t: Tab<T>, at: f64, n: f64 = NIL): Tab<T> { let len = t.len(); if (at < 0) at = Math.max(0, len + at); let k = Math.min(isNil(n) ? len : n, len - at), out = new Tab<T>(0); for (let i: f64 = 1; i <= k; i++) out.push(t.remove(at + 1)); return out; }
export function copyMap<T>(to: StrMap<T>, from: StrMap<T>?): StrMap<T> { if (from != null) for (let i = 0; i < from.slots; i++) if (from.live(i)) to.set(from.keyAt(i)!, from.valueAt(i)); return to; }
export function keysOf<T>(m: StrMap<T>?): Tab<string?> { let o = new Tab<string?>(0); if (m != null) for (let i = 0; i < m.slots; i++) if (m.live(i)) o.push(m.keyAt(i)); return o; }
@inline export function isKind(d: Dyn?, k: i32): bool { return d != null && d.kind == k; }
/// stands where the original program uses something that is never there
export function gone<T>(): T { throw new Error("a value that is not there is used"); return changetype<T>(<usize>0); }
@inline export function dynKind(d: Dyn?): i32 { return d == null ? 0 : d.kind; }
/// { table.unpack(t, from, to) }
export function tab_part<T>(t: Tab<T>, from: f64, to: f64 = NIL): Tab<T> { let e = isNil(to) ? t.len() : to, r = new Tab<T>(e >= from ? <i32>(e - from) + 1 : 0); for (let i = from; i <= e; i += 1.0) r.set(i - from + 1.0, t.get(i)); return r; }
/// assert(...)
export function failed(text: string): bool { throw new Error(text); return false; }
@inline export function mustNum(x: f64, text: string): f64 { if (isNil(x)) failed(text); return x; }
@inline export function mustDyn(d: Dyn?, text: string): Dyn? { if (d == null || (d.kind == 2 && d.num == 0)) failed(text); return d; }
/// the values of ... where the type of the function gives some of them a place of their own
export function withFront<T>(front: Tab<T>, rest: Tab<T>): Tab<T> { for (let i = 0; i < rest.n; i++) front.push(rest.at(i)); return front; }

/// the first key of a table that may be of any class (next(t)), and all its names (Object.keys)
export function firstKey(o: Thing?): Dyn? { if (o == null) return null; const l = new Tab<Dyn?>(); o.keys_(l); return l.get(1); }
export function textKeys(o: Thing?): Tab<string?> { const r = new Tab<string?>(); if (o == null) return r; const l = new Tab<Dyn?>(); o.keys_(l); for (let i = 0; i < l.n; i++) { const k = l.at(i); if (k != null && k.kind == 3) r.push(asStr(k)); } return r; }

/// a list with every value in another kind
export function dynTab<T>(t: Tab<T>, f: (q: T) => Dyn?): Tab<Dyn?> { const r = new Tab<Dyn?>(0); for (let i = 0; i < t.n; i++) r.push(f(t.at(i))); return r; }
/// for k, v in from do to[k] = v end
@unchecked export function copyTab<T>(to: Tab<T>, from: Tab<T>?): Tab<T> { if (from != null) { for (let i = 0; i < from.n; i++) { let v = from.at(i); if (!isNilT<T>(v)) to.set(<f64>(i + 1), v); } if (from.hasFar) { let k = from.far(); for (let i = 0; i < k.length; i++) to.set(k[i], from.get(k[i])); } } return to; }

/// next(t, k)
export function nextKey<T>(t: Tab<T>, k: f64): f64 { if (isNil(k)) return t.first(); let i = 0; if (k == <f64><i32>k && k >= 1 && k <= t.n) i = <i32>k; else if (t.hasFar) { let f = t.far(); for (let j = 0; j < f.length; j++) if (f[j] == k) return j + 1 < f.length ? f[j + 1] : NIL; return NIL; } else return NIL; for (; i < t.n; i++) if (!isNilT<T>(t.at(i))) return <f64>(i + 1); return t.hasFar ? t.far()[0] : NIL; }
/// for k, v in t, place i of it: hasNo tells whether to go on, itemNo gives the value (nil: an empty place, skip it), keyNo the key. The list part is read without looking anything up.
/// The places are those of the table as it is at that moment, as in Luau: first the whole list part (t.cap; t.n gets smaller when the body takes the last things out), then the nodes. So a body that takes things out, also things
/// that are not there (Luau may then rebuild the table), sees the same keys in the same order.
@unchecked @inline export function hasNo<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): bool { return i < t.n && far == null ? true : lateHas<T>(t, i, far); }
@unchecked @inline export function itemNo<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): T { return i < t.n && far == null ? t.at(i) : lateItem<T>(t, i, far); }
@unchecked function lateHas<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): bool { return far != null ? i < <i32>far[0] + far.length - 1 : t.hasFar && i < t.cap + t.nodes!.slots; }
@unchecked function lateItem<T>(t: Tab<T>, i: i32, far: StaticArray<f64>?): T { if (far != null) { let n = <i32>far[0]; return i >= n ? t.get(far[i - n + 1]) : i < t.n ? t.at(i) : t.get(<f64>(i + 1)); } let d = t.nodes; i -= t.cap; return d != null && i >= 0 && i < d.slots && d.live(i) ? d.vals[i] : nilOf<T>(); }

/// stands in functions that the type finder holds for never called: when one of them is called after all, the log says so (a replay with such a line has failed)
export function unused(name: string): void { console.log("NOT TRANSLATED, held for unused: " + name); }
