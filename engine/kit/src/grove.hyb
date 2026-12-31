// Trees grown by rules (trunk, limbs, twigs), stones, ferns, grass
export const KINDS: i32 = 8; // 0, 1 tall beeches  2 hornbeam  3 beech at the edge of the road  4 young beech  5 pine  6 bush  7 old beech
export class Shape { // a mesh while it is made. 28 bytes a corner: place 3 f32, normal 3 + flutter snorm8, uv 2 f32, layer, light, tint, sway unorm8
	v: Row = new Row(1 << 18); i: Row = new Row(1 << 17); n: i32 = 0; count: i32 = 0;
	corner(x: f64, y: f64, z: f64, nx: f64, ny: f64, nz: f64, u: f64, w: f64, layer: i32, light: f64, tint: f64, sway: f64, flutter: f64): i32 {
		const r = this.v; r.grow(28); r.f(x); r.f(y); r.f(z); r.s(nx); r.s(ny); r.s(nz); r.s(flutter); r.f(u); r.f(w); r.c(<f64>layer / 255); r.c(light); r.c(tint); r.c(sway); return this.n++;
	}
	tri(a: i32, b: i32, c: i32): void { const r = this.i; r.grow(12); r.u(<u32>a); r.u(<u32>b); r.u(<u32>c); this.count += 3; }
}
export class Mesh { // on the card: bark first, then leaves
	v!: GPUBuffer; i!: GPUBuffer; barkN: i32 = 0; leafN: i32 = 0; high: f64 = 0; wide: f64 = 0;
}
export let lastV: Row? = null, lastI: Row? = null; // treelab writes the shapes into a file with these
export function meshOf(bark: Shape, leaf: Shape, high: f64, wide: f64): Mesh {
	const m = new Mesh(), v = new Row(bark.v.n + leaf.v.n), i = new Row(bark.i.n + leaf.i.n); memory.copy(changetype<usize>(v.b), changetype<usize>(bark.v.b), <usize>bark.v.n); memory.copy(changetype<usize>(v.b) + <usize>bark.v.n, changetype<usize>(leaf.v.b), <usize>leaf.v.n);
	memory.copy(changetype<usize>(i.b), changetype<usize>(bark.i.b), <usize>bark.i.n); for (let k = 0; k < leaf.count; k++) store<u32>(changetype<usize>(i.b) + <usize>(bark.i.n + k * 4), load<u32>(changetype<usize>(leaf.i.b) + <usize>(k * 4)) + <u32>bark.n);
	lastV = v; lastI = i; m.v = vertexBuffer(v.size, v.b); m.i = indexBuffer(i.size, i.b); m.barkN = bark.count; m.leafN = leaf.count; m.high = high; m.wide = wide; return m;
}
class Twig { x: f64 = 0; y: f64 = 0; z: f64 = 0; dx: f64 = 0; dy: f64 = 0; dz: f64 = 0; r: f64 = 0; long: f64 = 0; }
/// One tree. fine 0: near, 1: middle distance
class Grower {
	c: Chance; bark: Shape = new Shape(); leaf: Shape = new Shape(); kind: i32; fine: i32; high: f64 = 20; wide: f64 = 0; crownY: f64 = 12; crownR: f64 = 4; layer: i32 = 0; px: StaticArray<f64> = new StaticArray<f64>(40); py: StaticArray<f64> = new StaticArray<f64>(40); pz: StaticArray<f64> = new StaticArray<f64>(40); pr: StaticArray<f64> = new StaticArray<f64>(40);
	constructor(kind: i32, fine: i32) { this.kind = kind; this.fine = fine; this.c = new Chance(<u32>(kind * 977 + 31)); }
	/// a bent round limb through the first n points of px..pr
	tube(n: i32, sides: i32, flare: f64, sway0: f64, sway1: f64, light: f64): void {
		const s = this.bark, first = s.n, L = this.layer; let long: f64 = 0; let ux: f64 = 1, uy: f64 = 0, uz: f64 = 0; const turns = Math.max(1, Math.floor(this.pr[0] * 6.2832 / 0.9 + 0.5));
		for (let k = 0; k < n; k++) {
			const a = k > 0 ? k - 1 : 0, b = k < n - 1 ? k + 1 : n - 1; let dx = this.px[b] - this.px[a], dy = this.py[b] - this.py[a], dz = this.pz[b] - this.pz[a]; let l = 1 / Math.sqrt(dx * dx + dy * dy + dz * dz); dx *= l; dy *= l; dz *= l;
			if (k > 0) { const ex = this.px[k] - this.px[k - 1], ey = this.py[k] - this.py[k - 1], ez = this.pz[k] - this.pz[k - 1]; long += Math.sqrt(ex * ex + ey * ey + ez * ez); }
			let q = ux * dx + uy * dy + uz * dz; if (k == 0 && abs<f64>(q) > 0.9) { ux = 0; uz = 1; q = dz; } ux -= dx * q; uy -= dy * q; uz -= dz * q; l = 1 / Math.sqrt(ux * ux + uy * uy + uz * uz); ux *= l; uy *= l; uz *= l; const vx = dy * uz - dz * uy, vy = dz * ux - dx * uz, vz = dx * uy - dy * ux;
			for (let j = 0; j <= sides; j++) { const t = <f64>(j % sides) / <f64>sides * 6.283185307, cs = Math.cos(t), sn = Math.sin(t); let r = this.pr[k]; const y = this.py[k]; if (flare > 0) { const root = Math.exp(-y * 1.55); r *= 1 + flare * root * (0.55 + 0.75 * Math.max(0, Math.sin(t * 3 + <f64>this.kind * 1.7) + 0.5 * Math.sin(t * 5 + 1.3))) + 0.05 * noise2(t * 1.3 + 7, y * 0.7); }
				const nx = ux * cs + vx * sn, ny = uy * cs + vy * sn, nz = uz * cs + vz * sn; s.corner(this.px[k] + nx * r, this.py[k] + ny * r, this.pz[k] + nz * r, nx, ny, nz, <f64>j / <f64>sides * turns, long / 1.8, L, light, this.c.s % 97 / 97.0, mix(sway0, sway1, <f64>k / <f64>(n - 1)), 0); }
		}
		for (let k = 0; k < n - 1; k++) for (let j = 0; j < sides; j++) { const a = first + k * (sides + 1) + j, b = a + sides + 1; s.tri(a, b, a + 1); s.tri(a + 1, b, b + 1); }
	}
	/// a twig with leaves: a slightly bent card that begins at a point and goes along a direction. cell: 0 to 15 of the leaf picture
	card(x: f64, y: f64, z: f64, dx: f64, dy: f64, dz: f64, size: f64, cell: i32, up: f64): void {
		const c = this.c, s = this.leaf; let l = 1 / Math.sqrt(dx * dx + dy * dy + dz * dz + 1e-9); dx *= l; dy *= l; dz *= l; // side: across, near level, turned by chance
		let sx = -dz, sy: f64 = 0, sz = dx; l = 1 / Math.sqrt(sx * sx + sz * sz + 1e-6); sx *= l; sz *= l; const roll = c.range(-up, up), cr = Math.cos(roll), sr = Math.sin(roll); let nx = sy * dz - sz * dy, ny = sz * dx - sx * dz, nz = sx * dy - sy * dx; if (ny < 0) { nx = -nx; ny = -ny; nz = -nz; }
		const ax = sx * cr + nx * sr, ay = sy * cr + ny * sr, az = sz * cr + nz * sr; nx = nx * cr - sx * sr; ny = ny * cr - sy * sr; nz = nz * cr - sz * sr; const u0 = <f64>(cell & 3) * 0.25, v0 = <f64>(cell >> 2) * 0.25, flip = c.next() < 0.5, tint = c.next(), hw = size * 0.5;
		// light inside the crown: the middle and the underside get less
		const ox = x + dx * size * 0.5, oy = y + dy * size * 0.5, oz = z + dz * size * 0.5, rr = Math.sqrt(ox * ox + oz * oz) / this.crownR, hh = (oy - this.crownY) / Math.max(1, this.high - this.crownY), light = clamp01(0.22 + 0.5 * rr * rr + 0.45 * hh), sway = clamp01(0.25 + 0.6 * oy / 26);
		const b = s.n; for (let k = 0; k < 3; k++) { const t = <f64>k * 0.5, bend = -0.16 * size * t * t; for (let j = 0; j < 2; j++) { const q = j == 0 ? -hw : hw; const wx = nx * 0.55 + ox * 0.45 / (this.crownR + 0.1), wy = ny * 0.55 + 0.35 + hh * 0.2, wz = nz * 0.55 + oz * 0.45 / (this.crownR + 0.1); l = 1 / Math.sqrt(wx * wx + wy * wy + wz * wz);
			s.corner(x + dx * size * t + ax * q + nx * bend, y + dy * size * t + ay * q + ny * bend, z + dz * size * t + az * q + nz * bend, wx * l, wy * l, wz * l, u0 + ((j == 0) == flip ? 0.248 : 0.002), v0 + 0.248 - t * 0.246, 8 + cell, light, tint, sway, 0.35 + 0.6 * t); } }
		s.tri(b, b + 1, b + 2); s.tri(b + 2, b + 1, b + 3); s.tri(b + 2, b + 3, b + 4); s.tri(b + 4, b + 3, b + 5);
		if (ox * ox + oz * oz > this.wide * this.wide) this.wide = Math.sqrt(ox * ox + oz * oz) + size * 0.5;
	}
	cellOf(): i32 { const k = this.kind, r = this.c.next(); if (k == 5) return 7; if (k == 2) return r < 0.5 ? 4 : r < 0.92 ? 5 : 6; if (k == 6 || k == 4) return r < 0.2 ? 11 : <i32>(this.c.next() * 4); return r < 0.05 ? 6 : <i32>(this.c.next() * 4); }
	grow(): Mesh {
		const c = this.c, k = this.kind, near = this.fine == 0; let H: f64 = 24, R: f64 = 0.25, bare: f64 = 0.42, spread: f64 = 4.6, limbs = 26, leafSize: f64 = 1.25, lean: f64 = 0.7;
		if (k == 1) { H = 27; R = 0.31; bare = 0.5; spread = 5.2; } else if (k == 2) { H = 19; R = 0.2; bare = 0.3; spread = 4.2; this.layer = 1; lean = 1.5; } else if (k == 3) { H = 20; R = 0.29; bare = 0.16; spread = 6.6; limbs = 28; lean = 1.4; } else if (k == 4) { H = 8.5; R = 0.055; bare = 0.18; spread = 1.9; limbs = 16; leafSize = 0.95; lean = 0.6; }
		else if (k == 5) { H = 25; R = 0.24; bare = 0.55; spread = 3.4; limbs = 24; leafSize = 1.15; this.layer = 2; lean = 0.5; } else if (k == 6) { H = 2.8; R = 0.025; bare = 0.05; spread = 1.5; limbs = 11; leafSize = 0.8; lean = 0.5; } else if (k == 7) { H = 26; R = 0.5; bare = 0.27; spread = 8; limbs = 30; lean = 2; }
		this.high = H; this.crownY = H * bare; this.crownR = spread;
		// the trunk wanders a little; trees on a slope begin a bit below the ground
		const steps = near ? 15 : 7, ph = c.range(0, 6.28), bend = c.range(0.4, 1) * lean; const tx = new StaticArray<f64>(33), tz = new StaticArray<f64>(33), tr = new StaticArray<f64>(33);
		for (let i = 0; i <= 32; i++) { const t = <f64>i / 32; tx[i] = Math.cos(ph) * bend * t * t + 0.13 * lean * Math.sin(t * 9 + ph) * t; tz[i] = Math.sin(ph) * bend * t * t + 0.13 * lean * Math.cos(t * 7.3 + ph * 2) * t; tr[i] = R * (1 - 0.82 * Math.pow(t, 0.9)) + 0.006; }
		if (k == 6) { for (let q = 0; q < 5; q++) { const a = <f64>q * 1.2566 + c.range(-0.4, 0.4), f = c.range(0.7, 1.05); for (let i = 0; i < 5; i++) { const t = <f64>i / 4; this.px[i] = Math.cos(a) * spread * 0.55 * t * f; this.pz[i] = Math.sin(a) * spread * 0.55 * t * f; this.py[i] = -0.15 + (H * f * 0.92 + 0.15) * Math.pow(t, 0.8); this.pr[i] = R * (1 - 0.75 * t); } this.tube(5, near ? 5 : 3, 0, 0, 0.35, 0.6);
				const m = near ? 26 : 9; for (let j = 0; j < m; j++) { const t = c.range(0.12, 1), g = c.range(0, 6.28), i = <i32>Math.min(3, t * 4), u = t * 4 - <f64>i; this.card(mix(this.px[i], this.px[i + 1], u), mix(this.py[i], this.py[i + 1], u), mix(this.pz[i], this.pz[i + 1], u), Math.cos(g), c.range(-0.15, 0.7), Math.sin(g), (near ? leafSize : leafSize * 1.6) * c.range(0.7, 1.1), this.cellOf(), 0.9); } }
			return meshOf(this.bark, this.leaf, H, this.wide); }
		for (let i = 0; i <= steps; i++) { const t = Math.pow(<f64>i / <f64>steps, 1.25), f = t * 32, a = <i32>Math.min(31, f), u = f - <f64>a; this.px[i] = mix(tx[a], tx[a + 1], u); this.pz[i] = mix(tz[a], tz[a + 1], u); this.py[i] = -0.7 + t * (H + 0.7); this.pr[i] = mix(tr[a], tr[a + 1], u); }
		this.tube(steps + 1, near ? (R > 0.15 ? 14 : 7) : 6, R > 0.1 ? 0.75 : 0.2, 0, 0.5, 0.75);
		// limbs, longest at the foot of the crown, each with side twigs
		let turn = c.range(0, 6.28); const l1 = near ? limbs : <i32>(<f64>limbs * 0.62);
		for (let q = 0; q < l1; q++) {
			const t = <f64>q / <f64>l1, at = bare + (1 - bare) * Math.pow(t, 0.85) * 0.965, f = at * 32, a = <i32>Math.min(31, f), u = f - <f64>a, bx = mix(tx[a], tx[a + 1], u), bz = mix(tz[a], tz[a + 1], u), by = at * H, br = mix(tr[a], tr[a + 1], u); turn += 2.39996 + c.range(-0.5, 0.5);
			let long = spread * (1.02 - 0.72 * t) * c.range(0.72, 1.12); if (k == 5) long = spread * Math.sin(3.14 * Math.min(1, 0.25 + t * 0.8)) * c.range(0.6, 1.1); const rise = k == 5 ? c.range(-0.12, 0.35) : 0.35 + 0.75 * t + c.range(-0.15, 0.2), droop = k == 3 || k == 7 ? 0.42 : 0.22, cx = Math.cos(turn), cz = Math.sin(turn), seg = near ? 6 : 4, r0 = Math.min(br * 0.62, 0.02 + long * 0.0125);
			for (let i = 0; i < seg; i++) { const w = <f64>i / <f64>(seg - 1), wob = 0.1 * long * Math.sin(w * 5 + turn) * w; this.px[i] = bx + cx * long * w - cz * wob; this.pz[i] = bz + cz * long * w + cx * wob; this.py[i] = by + long * (rise * w - droop * w * w * (0.6 + rise * 0.5)); this.pr[i] = r0 * (1 - 0.8 * w) + 0.004; }
			this.tube(seg, near ? 5 : 3, 0, 0.3 + 0.3 * at, 0.75, 0.5);
			const qx = new StaticArray<f64>(8), qy = new StaticArray<f64>(8), qz = new StaticArray<f64>(8); for (let i = 0; i < seg; i++) { qx[i] = this.px[i]; qy[i] = this.py[i]; qz[i] = this.pz[i]; }
			const side = near ? <i32>Math.max(3, long * 1.7) : 3;
			for (let g = 0; g <= side; g++) {
				const w = 0.22 + 0.78 * (<f64>g + c.range(0, 0.5)) / <f64>(side + 0.5), e = Math.min(0.999, w) * <f64>(seg - 1), i = <i32>e, v = e - <f64>i, sx = mix(qx[i], qx[i + 1], v), sy = mix(qy[i], qy[i + 1], v), sz = mix(qz[i], qz[i + 1], v), hand = (g & 1) == 0 ? 1.0 : -1.0, an = turn + hand * c.range(0.45, 1.05) * (g == side ? 0.2 : 1), ex = Math.cos(an), ez = Math.sin(an), ls = long * (g == side ? 0.3 : 0.42) * (1.1 - w * 0.5) * c.range(0.75, 1.2), up = c.range(-0.05, 0.4) + rise * 0.25;
				if (near) { for (let j = 0; j < 4; j++) { const o = <f64>j / 3; this.px[j] = sx + ex * ls * o; this.pz[j] = sz + ez * ls * o; this.py[j] = sy + ls * (up * o - 0.28 * o * o); this.pr[j] = 0.004 + 0.011 * (1 - o) * Math.min(1.4, ls); } this.tube(4, 3, 0, 0.5, 0.85, 0.42); }
				const m = near ? <i32>Math.max(2, ls * (k == 5 ? 4.6 : 3.4)) : 2; for (let j = 0; j < m; j++) { const o = (<f64>j + 0.6) / <f64>m, h2 = (j & 1) == 0 ? 1.0 : -1.0, bn = an + h2 * c.range(0.25, 1.1); this.card(sx + ex * ls * o, sy + ls * (up * o - 0.28 * o * o), sz + ez * ls * o, Math.cos(bn), c.range(-0.35, 0.25) + (k == 5 ? 0.35 : 0), Math.sin(bn), (near ? leafSize : leafSize * 1.95) * c.range(0.75, 1.12), this.cellOf(), k == 5 ? 1.5 : 0.62); }
			}
		}
		return meshOf(this.bark, this.leaf, H, this.wide);
	}
}
export function growTree(kind: i32, fine: i32): Mesh { return new Grower(kind, fine).grow(); }
/// every shape of the forest by its number: 0 to 7 near trees, 8 to 15 the same for the middle distance, then ferns, grass, stones, logs. Only treelab calls this; the game reads assets/Trees.bin
export function growShape(k: i32): Mesh { if (k < 16) return growTree(k & 7, k >> 3); if (k == 16) return growGrass(26, 0.34, 0.2, 5); if (k == 17) return growFern(); if (k == 18) return growLitter(); if (k == 19) return growTuft(10, 3, 0.62, 0.62, 9); if (k == 20) return growStone(1, 2.2, 0.25, 0.7); if (k == 21) return growGrass(34, 0.62, 0.3, 21); if (k == 22) return growTuft(11, 2, 0.75, 0.7, 31); if (k == 23) return growStone(7, 1.3, 0.34, 0.72); if (k == 24) return growStone(3, 4.1, 0.3, 0.8); return growLog(14); }
export const SHAPES: i32 = 26;
/// a finished shape out of the file
export function shapeFrom(b: ArrayBuffer, k: i32): Mesh { const h = changetype<usize>(b) + <usize>(8 + k * 32), m = new Mesh(); m.barkN = <i32>load<u32>(h); m.leafN = <i32>load<u32>(h + 4); m.high = <f64>load<f32>(h + 8); m.wide = <f64>load<f32>(h + 12); const vo = <i32>load<u32>(h + 16), vn = <i32>load<u32>(h + 20), io = <i32>load<u32>(h + 24), n = <i32>load<u32>(h + 28), v = new ArrayBuffer(vn), i = new ArrayBuffer(n); memory.copy(changetype<usize>(v), changetype<usize>(b) + <usize>vo, <usize>vn); memory.copy(changetype<usize>(i), changetype<usize>(b) + <usize>io, <usize>n); m.v = vertexBuffer(vn, v); m.i = indexBuffer(n, i); return m; }

// ---------- small things on the ground
/// a fern: fronds that rise and bend over
export function growFern(): Mesh {
	const s = new Shape(), c = new Chance(77); for (let q = 0; q < 9; q++) { const a = <f64>q * 0.698 + c.range(-0.25, 0.25), long = c.range(0.62, 0.95), rise = c.range(0.55, 1.0), hw = 0.2, cx = Math.cos(a), cz = Math.sin(a), cell = 8 + (q & 1), u0 = <f64>(cell & 3) * 0.25, v0 = 0.5, b = s.n, tint = c.next();
		for (let k = 0; k < 5; k++) { const t = <f64>k / 4, y = long * (rise * t * 1.25 - 0.95 * rise * t * t * 0.92), r = long * (0.18 * t + 0.82 * t * t * 0.55 + 0.35 * t), slope = rise * 1.25 - 1.75 * rise * t, l = 1 / Math.sqrt(1 + slope * slope); for (let j = 0; j < 2; j++) { const w = (j == 0 ? -hw : hw) * long; s.corner(cx * r - cz * w, y - 0.02 + 0.035 * abs<f64>(w), cz * r + cx * w, -cx * slope * l * 0.7, 0.85, -cz * slope * l * 0.7, u0 + (j == 0 ? 0.03 : 0.22), v0 + 0.247 - t * 0.243, 16, 0.35 + 0.65 * t, tint, 0.15 + 0.5 * t, 0.3 * t); } }
		for (let k = 0; k < 4; k++) { const p = b + k * 2; s.tri(p, p + 1, p + 2); s.tri(p + 2, p + 1, p + 3); } }
	return meshOf(new Shape(), s, 0.9, 0.9);
}
/// a tuft: crossed, bent cards. cell of the leaf picture, how many, how high and wide
export function growTuft(cell: i32, cards: i32, high: f64, wide: f64, seed: u32): Mesh {
	const s = new Shape(), c = new Chance(seed), u0 = <f64>(cell & 3) * 0.25, v0 = <f64>(cell >> 2) * 0.25; for (let q = 0; q < cards; q++) { const a = <f64>q * 3.14159 / <f64>cards + c.range(-0.3, 0.3), cx = Math.cos(a), cz = Math.sin(a), h = high * c.range(0.75, 1.1), w = wide * 0.5 * c.range(0.8, 1.1), ox = c.range(-0.3, 0.3) * wide * 0.5, oz = c.range(-0.3, 0.3) * wide * 0.5, out = c.range(-0.35, 0.35) * high, b = s.n, tint = c.next(), flip = c.next() < 0.5;
		for (let k = 0; k < 3; k++) { const t = <f64>k * 0.5; for (let j = 0; j < 2; j++) { const e = j == 0 ? -w : w; s.corner(ox + cx * e - cz * out * t * t, h * t - 0.03, oz + cz * e + cx * out * t * t, cz * 0.25, 0.95, -cx * 0.25, u0 + ((j == 0) == flip ? 0.247 : 0.003), v0 + 0.247 - t * 0.243, 16, 0.3 + 0.7 * t, tint, 0.1 + 0.6 * t, 0.45 * t); } }
		s.tri(b, b + 1, b + 2); s.tri(b + 2, b + 1, b + 3); s.tri(b + 2, b + 3, b + 4); s.tri(b + 4, b + 3, b + 5); }
	return meshOf(new Shape(), s, high, wide);
}
/// a clump of grass: single blades, each folded and bent its own way
export function growGrass(blades: i32, high: f64, wide: f64, seed: u32): Mesh {
	const s = new Shape(), c = new Chance(seed); for (let q = 0; q < blades; q++) { const a = c.range(0, 6.2832), r = wide * Math.sqrt(c.next()), bx = Math.cos(a) * r, bz = Math.sin(a) * r, h = high * c.range(0.45, 1.05) * (1.1 - 0.4 * r / wide), out = a + c.range(-0.9, 0.9), lean = h * c.range(0.15, 0.75), cx = Math.cos(out), cz = Math.sin(out), w = c.range(0.0022, 0.0046) * (1 + high), tint = c.next(), b = s.n;
		for (let k = 0; k < 4; k++) { const t = <f64>k / 3, e = w * (1 - 0.35 * t) * (k == 3 ? 0.12 : 1), y = h * (t - 0.22 * t * t * lean / h) - 0.02, o = lean * t * t; for (let j = 0; j < 2; j++) { const n = j == 0 ? -1.0 : 1.0; s.corner(bx + cx * o - cz * e * n, y, bz + cz * o + cx * e * n, -cx * 0.35 - cz * n * 0.45, 0.85, -cz * 0.35 + cx * n * 0.45, 0.5 + n * 0.5, t, 18, 0.28 + 0.72 * t, tint, 0.1 + 0.75 * t, 0.6 * t); } }
		for (let k = 0; k < 3; k++) { const p = b + k * 2; s.tri(p, p + 1, p + 2); s.tri(p + 2, p + 1, p + 3); } }
	return meshOf(new Shape(), s, high, wide);
}
/// fallen leaves: one flat card
export function growLitter(): Mesh { const s = new Shape(), u0 = 0.75, v0 = 0.75; s.corner(-0.5, 0.012, -0.5, 0, 1, 0, u0 + 0.002, v0 + 0.002, 17, 1, 0.5, 0, 0); s.corner(0.5, 0.03, -0.5, 0, 1, 0, u0 + 0.248, v0 + 0.002, 17, 1, 0.5, 0, 0); s.corner(-0.5, 0.03, 0.5, 0, 1, 0, u0 + 0.002, v0 + 0.248, 17, 1, 0.5, 0, 0); s.corner(0.5, 0.012, 0.5, 0, 1, 0, u0 + 0.248, v0 + 0.248, 17, 1, 0.5, 0, 0); s.tri(0, 2, 1); s.tri(1, 2, 3); return meshOf(new Shape(), s, 0.1, 0.7); }
/// a stone: a ball of triangles pushed in and out. parts: how often the 20 faces are cut
export function growStone(parts: i32, seed: f64, rough: f64, flat: f64): Mesh {
	const s = new Shape(), g = 1.618033988749895, P: StaticArray<f64> = [-1, g, 0, 1, g, 0, -1, -g, 0, 1, -g, 0, 0, -1, g, 0, 1, g, 0, -1, -g, 0, 1, -g, g, 0, -1, g, 0, 1, -g, 0, -1, -g, 0, 1], F: StaticArray<i32> = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1];
	for (let f = 0; f < 20; f++) { const a = F[f * 3] * 3, b = F[f * 3 + 1] * 3, c = F[f * 3 + 2] * 3, first = s.n; for (let i = 0; i <= parts; i++) for (let j = 0; j <= parts - i; j++) { const u = <f64>i / <f64>parts, v = <f64>j / <f64>parts, w = 1 - u - v; let x = P[a] * w + P[b] * u + P[c] * v, y = P[a + 1] * w + P[b + 1] * u + P[c + 1] * v, z = P[a + 2] * w + P[b + 2] * u + P[c + 2] * v; const l = 1 / Math.sqrt(x * x + y * y + z * z); x *= l; y *= l; z *= l;
			const r = stoneR(x, y, z, seed, rough), e = 0.05; let ex = x + e, l2 = 1 / Math.sqrt(ex * ex + y * y + z * z); const rx = stoneR(ex * l2, y * l2, z * l2, seed, rough); ex = y + e; l2 = 1 / Math.sqrt(x * x + ex * ex + z * z); const ry = stoneR(x * l2, ex * l2, z * l2, seed, rough); ex = z + e; l2 = 1 / Math.sqrt(x * x + y * y + ex * ex); const rz = stoneR(x * l2, y * l2, ex * l2, seed, rough);
			let nx = x - (rx - r) / e, ny = (y - (ry - r) / e) / flat, nz = z - (rz - r) / e; const l3 = 1 / Math.sqrt(nx * nx + ny * ny + nz * nz); s.corner(x * r, y * r * flat, z * r, nx * l3, ny * l3, nz * l3, 0, 0, 20, clamp01(0.55 + 0.6 * y), 0.5, 0, 0); }
		let row = first; for (let i = 0; i < parts; i++) { const m = parts - i + 1; for (let j = 0; j < m - 1; j++) { const p = row + j, q = row + m + j; s.tri(p, q, p + 1); if (j < m - 2) s.tri(p + 1, q, q + 1); } row += m; } }
	return meshOf(s, new Shape(), 1, 1);
}
function stoneR(x: f64, y: f64, z: f64, seed: f64, rough: f64): f64 { let r = 1 + rough * (noise2(x * 1.3 + seed, y * 1.3 + z * 1.7) + 0.5 * noise2(x * 2.9 + z * 1.1, y * 2.7 + seed * 2)); for (let k = 0; k < 7; k++) { const a = <f64>k * 2.4 + seed, h = Math.sin(<f64>k * 1.9 + seed) * 0.8, q = Math.sqrt(1 - h * h), d = x * Math.cos(a) * q + y * h + z * Math.sin(a) * q; r = Math.min(r, (0.8 + 0.16 * Math.sin(<f64>k * 3.1 + seed)) / Math.max(0.2, d)); } return r; }
/// a log lying along x, one metre long, with its cut ends
export function growLog(sides: i32): Mesh {
	const s = new Shape(), e = new Shape(); for (let k = 0; k < 2; k++) for (let j = 0; j <= sides; j++) { const t = <f64>j / <f64>sides * 6.283185307, y = Math.cos(t), z = Math.sin(t); s.corner(k == 0 ? -0.5 : 0.5, y, z, 0, y, z, <f64>j / <f64>sides * 2, <f64>k * 2.2, 1, 0.8, 0.5, 0, 0); } for (let j = 0; j < sides; j++) { const a = j, b = j + sides + 1; s.tri(a, a + 1, b); s.tri(a + 1, b + 1, b); }
	for (let k = 0; k < 2; k++) { const m = s.n, n = k == 0 ? -1.0 : 1.0; s.corner(n * 0.5, 0, 0, n, 0, 0, 0, 0, 21, 1, 0.5, 0, 0); for (let j = 0; j <= sides; j++) { const t = <f64>j / <f64>sides * 6.283185307, y = Math.cos(t), z = Math.sin(t); s.corner(n * 0.5, y, z, n, 0, 0, y, z, 21, 1, 0.5, 0, 0); } for (let j = 1; j <= sides; j++) { if (k == 0) s.tri(m, m + j + 1, m + j); else s.tri(m, m + j, m + j + 1); } }
	return meshOf(s, e, 1, 1);
}

