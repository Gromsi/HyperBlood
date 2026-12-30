// What AnimaScript's own library gives a script, written for the Blood compiler.
// A list that grows
export class Array<T> {
	a: StaticArray<T>; n: i32 = 0;
	constructor(n: i32 = 0) { this.a = new StaticArray<T>(n); this.n = n; }
	get length(): i32 { return this.n; }
	set length(n: i32) { this.room(n); this.n = n; }
	private room(n: i32): void { if (this.a.length >= n) return; let m = this.a.length * 2; if (m < 8) m = 8; if (m < n) m = n; const b = new StaticArray<T>(m), a = this.a; for (let i = 0; i < this.n; i++) b[i] = a[i]; this.a = b; }
	@inline __get(i: i32): T { return this.a[i]; }
	@inline __set(i: i32, v: T): void { if (i >= this.n) { this.room(i + 1); this.n = i + 1; } this.a[i] = v; }
	push(v: T): i32 { const n = this.n; this.room(n + 1); this.a[n] = v; this.n = n + 1; return n + 1; }
	pop(): T { this.n--; return this.a[this.n]; }
	splice(at: i32, count: i32): void { const a = this.a, n = this.n; for (let i = at + count; i < n; i++) a[i - count] = a[i]; this.n = n - count; }
	join(sep: string): string { let s = ""; for (let i = 0; i < this.n; i++) { if (i > 0) s = s + sep; s = s + changetype<string>(this.a[i]); } return s; }
}
export function arrayOf<T>(a: StaticArray<T>): Array<T> { const r = new Array<T>(0); r.a = a; r.n = a.length; return r; }

// Objects as keys: by identity. An object gets a number when it first becomes a key and keeps it wherever it moves
export class Map<K, V> {
	keys_: StaticArray<K>; vals: StaticArray<V>; used: i32 = 0;
	constructor() { this.keys_ = new StaticArray<K>(8); this.vals = new StaticArray<V>(8); }
	private spot(k: K): i32 { const a = this.keys_, m = a.length - 1; let h = identity(k) * 2654435769; let i = <i32>(h >> 7) & m; while (changetype<usize>(a[i]) != 0 && changetype<usize>(a[i]) != changetype<usize>(k)) i = (i + 1) & m; return i; }
	getOr(k: K, d: V): V { const i = this.spot(k); return changetype<usize>(this.keys_[i]) == 0 ? d : this.vals[i]; }
	has(k: K): bool { return changetype<usize>(this.keys_[this.spot(k)]) != 0; }
	set(k: K, v: V): void {
		let i = this.spot(k); if (changetype<usize>(this.keys_[i]) != 0) { this.vals[i] = v; return; }
		if (this.used * 2 >= this.keys_.length) { const a = this.keys_, b = this.vals, n = a.length; this.keys_ = new StaticArray<K>(n * 2); this.vals = new StaticArray<V>(n * 2); for (let j = 0; j < n; j++) if (changetype<usize>(a[j]) != 0) { const q = this.spot(a[j]); this.keys_[q] = a[j]; this.vals[q] = b[j]; } i = this.spot(k); }
		this.keys_[i] = k; this.vals[i] = v; this.used++;
	}
	delete(k: K): void {
		const a = this.keys_, b = this.vals, m = a.length - 1; let i = this.spot(k); if (changetype<usize>(a[i]) == 0) return; this.used--;
		a[i] = changetype<K>(<usize>0); let j = (i + 1) & m;
		while (changetype<usize>(a[j]) != 0) { const q = a[j], v = b[j]; a[j] = changetype<K>(<usize>0); const s = this.spot(q); a[s] = q; b[s] = v; j = (j + 1) & m; }
	}
	clear(): void { const a = this.keys_; for (let i = 0; i < a.length; i++) a[i] = changetype<K>(<usize>0); this.used = 0; }
}

// ---------- numbers as text, as Luau writes them
@native("fixed_text") declare function fixed_text(x: f64, places: i32): string;
@native("short_text") declare function short_text(x: f64): string;
@native("science_text") declare function science_text(x: f64, places: i32): string;
export function formatNumber(x: f64): string {
	if (x != x) return "nan"; if (x == Infinity) return "inf"; if (x == -Infinity) return "-inf"; if (x == 0) return reinterpret<i64>(x) < 0 ? "-0" : "0";
	// all digits that are needed, then the point where Luau puts it
	const s = science_text(x, -1); let i = 0; const minus = s.charCodeAt(0) == 45; if (minus) i = 1;
	const e = s.indexOf("e"); let digits = s.substring(i, e), power = 0, down = false; for (let k = e + 1; k < s.length; k++) { const c = s.charCodeAt(k); if (c == 45) down = true; else if (c != 43) power = power * 10 + c - 48; } if (down) power = -power;
	if (digits.length > 1) digits = digits.substring(0, 1) + digits.substring(2);
	let n = digits.length; while (n > 1 && digits.charCodeAt(n - 1) == 48) n--; digits = digits.substring(0, n);
	const at = power + 1; let r: string;
	if (at >= -5 && at <= 21) { if (at <= 0) r = "0." + "000000".substring(0, -at) + digits; else if (at >= n) { r = digits; for (let k = n; k < at; k++) r = r + "0"; } else r = digits.substring(0, at) + "." + digits.substring(at); }
	else { r = digits.substring(0, 1); if (n > 1) r = r + "." + digits.substring(1); const p = power < 0 ? -power : power; r = r + "e" + (power < 0 ? "-" : "+") + (p < 10 ? "0" : "") + p.toString(); }
	return minus ? "-" + r : r;
}
export class FormatArg {
	constructor(public num: f64, public text: string?) {}
	static number(x: f64): FormatArg { return new FormatArg(x, null); }
	static string(s: string): FormatArg { return new FormatArg(0, s); }
}
function pad(s: string, width: i32, left: bool, zero: bool): string {
	let n = width - s.length; if (n <= 0) return s; let p = ""; for (; n > 0; n--) p = p + (zero && !left ? "0" : " ");
	if (left) return s + p; if (zero && s.length > 0 && (s.charCodeAt(0) == 45 || s.charCodeAt(0) == 43)) return s.substring(0, 1) + p + s.substring(1); return p + s;
}
function general(x: f64, places: i32): string { // %g
	if (x == 0) return "0"; if (places == 0) places = 1; const s = science_text(x, places - 1), e = s.indexOf("e"); let power = 0, down = false; for (let k = e + 1; k < s.length; k++) { const c = s.charCodeAt(k); if (c == 45) down = true; else if (c != 43) power = power * 10 + c - 48; } if (down) power = -power;
	let r = power < -4 || power >= places ? s.substring(0, e) : fixed_text(x, places - 1 - power); if (r.indexOf(".") >= 0) { let n = r.length; while (r.charCodeAt(n - 1) == 48) n--; if (r.charCodeAt(n - 1) == 46) n--; r = r.substring(0, n); }
	if (power < -4 || power >= places) { const p = power < 0 ? -power : power; r = r + "e" + (power < 0 ? "-" : "+") + (p < 10 ? "0" : "") + p.toString(); } return r;
}
function hexText(v: u64, big: bool): string { if (v == 0) return "0"; let r = ""; const d = big ? "0123456789ABCDEF" : "0123456789abcdef"; for (; v != 0; v = v >> 4) { const k = <i32>(v & 15); r = d.substring(k, k + 1) + r; } return r; }
export function format(f: string, args: Array<FormatArg>): string {
	let out = "", from = 0, k = 0; const n = f.length;
	for (let i = 0; i < n; ) {
		if (f.charCodeAt(i) != 37) { i++; continue; }
		out = out + f.substring(from, i); i++; if (f.charCodeAt(i) == 37) { out = out + "%"; i++; from = i; continue; }
		let left = false, zero = false, plus = false, gap = false, width = 0, places = -1;
		while (true) { const c = f.charCodeAt(i); if (c == 45) left = true; else if (c == 48) zero = true; else if (c == 43) plus = true; else if (c == 32) gap = true; else if (c != 35) break; i++; }
		while (f.charCodeAt(i) >= 48 && f.charCodeAt(i) <= 57) { width = width * 10 + f.charCodeAt(i) - 48; i++; }
		if (f.charCodeAt(i) == 46) { places = 0; i++; while (f.charCodeAt(i) >= 48 && f.charCodeAt(i) <= 57) { places = places * 10 + f.charCodeAt(i) - 48; i++; } }
		const c = f.charCodeAt(i); i++; from = i; if (k >= args.length) throw new Error("format: a value is missing"); const a = args[k++]; let s = "";
		if (c == 115) { const t = a.text; s = t != null ? t : formatNumber(a.num); if (places >= 0 && s.length > places) s = s.substring(0, places); zero = false; }
		else if (c == 99) s = String.fromCharCode(<i32>a.num);
		else if (c == 120) s = hexText(<u64><i64>a.num, false); else if (c == 88) s = hexText(<u64><i64>a.num, true);
		else {
			const x = a.num, odd = x != x || x == Infinity || x == -Infinity;
			if (odd) { s = formatNumber(x); zero = false; } else if (c == 100 || c == 105 || c == 117) s = (<i64>x).toString(); else if (c == 102) s = fixed_text(x, places < 0 ? 6 : places); else if (c == 103) s = general(x, places < 0 ? 6 : places);
			else if (c == 101) { s = science_text(x, places < 0 ? 6 : places); const e = s.indexOf("e"); let p = s.substring(e + 1); const sign = p.charCodeAt(0) == 45 ? "-" : "+"; if (p.charCodeAt(0) == 45 || p.charCodeAt(0) == 43) p = p.substring(1); s = s.substring(0, e) + "e" + sign + (p.length < 2 ? "0" : "") + p; } else throw new Error("format: an unknown sign");
			if (plus && s.charCodeAt(0) != 45) s = "+" + s; else if (gap && s.charCodeAt(0) != 45) s = " " + s;
		}
		out = out + pad(s, width, left, zero);
	}
	return out + f.substring(from);
}
