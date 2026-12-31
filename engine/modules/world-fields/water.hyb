// Water that flows. The truth lies in the game's own memory, like the ground: physics reads it at once, the card gets a copy each picture.
// A window of square boxes travels with the player. Each knows how deep the water stands in it and how fast it runs to its neighbours (shallow water on a staggered net): rain fills hollows, water runs down the crown of a road,
// waves go out from wheels and hulls, come back from the shore and die away. Squares of 16 x 16 boxes without water sleep and cost nothing.
const LONG: StaticArray<f64> = [8.3, 5.9, 4.1, 2.9, 1.9, 1.25, 0.8], STEEP: StaticArray<f64> = [0.0060, 0.0066, 0.0075, 0.0090, 0.0115, 0.0130, 0.0130], SIDEWAYS: StaticArray<f64> = [0.10, -0.42, 0.55, -0.16, 0.83, -0.75, 0.31];
const TICK: f64 = 0.008333333333333333;
/// what lies under the water: a game gives its own
export class Bed { at(x: f64, z: f64): f64 { return 0; } }
export class Water {
	n: i32; cell: f64; mask: i32; ground: StaticArray<f32>; deep: StaticArray<f32>; u: StaticArray<f32>; v: StaticArray<f32>; foam: StaticArray<f32>; private awake: StaticArray<u8>; private tiles: i32; midX: i32 = 0; midZ: i32 = 0; first: bool = true; image: GPUTexture; ubo: GPUBuffer; private row: Row = new Row(48); busy: i32 = 0;
	lake: f64 = -1e9; soak: f64 = 0; rain: f64 = 0; calm: f64 = 0.35; foamLife: f64 = 2.6; private buf: ArrayBuffer; private rest: f64 = 0; t: f64 = 0; bed: Bed;
	/// boxes a side (a power of two), metres of a box, height of the ground at a place
	constructor(n: i32, cell: f64, bed: Bed) { this.n = n; this.cell = cell; this.mask = n - 1; this.bed = bed; const m = n * n; this.ground = new StaticArray<f32>(m); this.deep = new StaticArray<f32>(m); this.u = new StaticArray<f32>(m); this.v = new StaticArray<f32>(m); this.foam = new StaticArray<f32>(m); this.tiles = n / 16; this.awake = new StaticArray<u8>(this.tiles * this.tiles); this.image = textureNew(n, n, "rgba16float", false); this.ubo = uniformBuffer(48); this.buf = new ArrayBuffer(m * 8); }
	/// bindings 19 and 20 of the shared group
	join(b: Bind): Bind { return b.tex(19, this.image.view()).ubo(20, this.ubo); }
	@inline at(i: i32, j: i32): i32 { return (j & this.mask) * this.n + (i & this.mask); }
	@inline private inside(i: i32, j: i32): bool { const h = this.n >> 1, a = i - this.midX + h, b = j - this.midZ + h; return a > 1 && b > 1 && a < this.n - 2 && b < this.n - 2; }
	private fill(i0: i32, j0: i32, i1: i32, j1: i32): void { for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const k = this.at(i, j), g = this.bed.at((<f64>i + 0.5) * this.cell, (<f64>j + 0.5) * this.cell); this.ground[k] = <f32>g; this.deep[k] = <f32>Math.max(0, this.lake - g); this.u[k] = 0; this.v[k] = 0; this.foam[k] = 0; if (this.lake > g) this.wake(i, j); } }
	@inline private wake(i: i32, j: i32): void { this.awake[((j & this.mask) >> 4) * this.tiles + ((i & this.mask) >> 4)] = 60; }
	/// the ground has changed here (a rut): the water follows
	reground(x: f64, z: f64, r: f64): void { const c = this.cell, i0 = <i32>Math.floor((x - r) / c), i1 = <i32>Math.floor((x + r) / c), j0 = <i32>Math.floor((z - r) / c), j1 = <i32>Math.floor((z + r) / c); for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) if (this.inside(i, j)) this.ground[this.at(i, j)] = <f32>this.bed.at((<f64>i + 0.5) * c, (<f64>j + 0.5) * c); }
	move(x: f64, z: f64): void {
		const n = this.n, h = n >> 1, mx = <i32>Math.floor(x / this.cell / 8) * 8, mz = <i32>Math.floor(z / this.cell / 8) * 8; if (this.first) { this.first = false; this.midX = mx; this.midZ = mz; this.fill(mx - h, mz - h, mx + h - 1, mz + h - 1); return; } const ax = mx - this.midX, az = mz - this.midZ; if (ax == 0 && az == 0) return; const ox = this.midX, oz = this.midZ; this.midX = mx; this.midZ = mz;
		if (abs<i32>(ax) >= n || abs<i32>(az) >= n) { this.fill(mx - h, mz - h, mx + h - 1, mz + h - 1); return; } if (ax > 0) this.fill(ox + h, mz - h, mx + h - 1, mz + h - 1); else if (ax < 0) this.fill(mx - h, mz - h, ox - h - 1, mz + h - 1); if (az > 0) this.fill(mx - h, oz + h, mx + h - 1, mz + h - 1); else if (az < 0) this.fill(mx - h, mz - h, mx + h - 1, oz - h - 1);
	}
	/// works in steps of 1/120 s
	step(dt: f64): void { this.t += dt; this.rest = Math.min(this.rest + dt, 0.05); while (this.rest >= TICK - 1e-9) { this.rest -= TICK; this.once(<f32>TICK); } }
	private once(dt: f32): void {
		const n = this.n, m = this.mask, T = this.tiles, g = this.ground, d = this.deep, U = this.u, V = this.v, F = this.foam, A = this.awake, c = <f32>this.cell, k1 = <f32>(9.81 * <f64>dt / this.cell), flow = dt / c, hold = <f32>Math.exp(-<f64>dt * this.calm), rain = <f32>(this.rain * <f64>dt), soak = <f32>(this.soak * <f64>dt), fade = <f32>Math.exp(-<f64>dt / this.foamLife), most = c * <f32>0.45 / dt, h = n >> 1, li = (this.midX - h) & m, lj = (this.midZ - h) & m; let busy = 0;
		if (this.rain > 0) for (let q = 0; q < T * T; q++) A[q] = 60; for (let q = 0; q < T * T; q++) if (A[q] > 0) busy++; this.busy = busy;
		// speeds: downhill, held back by a rough bed where it is shallow. u[k] runs from box k to its eastern neighbour, v[k] to the southern one
		for (let tj = 0; tj < T; tj++) for (let ti = 0; ti < T; ti++) { if (A[tj * T + ti] == 0) continue; for (let j = tj * 16; j < tj * 16 + 16; j++) { const r = j * n, below = ((j + 1) & m) * n, edgeJ = ((j + 1) & m) == lj; for (let i = ti * 16; i < ti * 16 + 16; i++) { const k = r + i, e = r + ((i + 1) & m), s = below + i, dk = d[k], H = g[k] + dk;
			const de = d[e], He = g[e] + de; let x = U[k]; if (((i + 1) & m) == li || (dk <= 0 && H < He && de <= 0) || (H > He && dk < 0.0006) || (He > H && de < 0.0006)) x = 0; else { const w = max<f32>(dk, de); x = (x + k1 * (H - He)) * hold; x /= 1 + dt * abs<f32>(x) * <f32>0.012 / (w * w + <f32>0.0004) * c; x = max<f32>(-most, min<f32>(most, x)); } U[k] = x;
			const ds = d[s], Hs = g[s] + ds; let y = V[k]; if (edgeJ || (H > Hs && dk < 0.0006) || (Hs > H && ds < 0.0006) || (dk <= 0 && ds <= 0)) y = 0; else { const w = max<f32>(dk, ds); y = (y + k1 * (H - Hs)) * hold; y /= 1 + dt * abs<f32>(y) * <f32>0.012 / (w * w + <f32>0.0004) * c; y = max<f32>(-most, min<f32>(most, y)); } V[k] = y; } } }
		// depths: what comes in less what goes out; never more than there is
		for (let tj = 0; tj < T; tj++) for (let ti = 0; ti < T; ti++) { const q = tj * T + ti; if (A[q] == 0) continue; let alive = false; for (let j = tj * 16; j < tj * 16 + 16; j++) { const r = j * n, above = ((j - 1) & m) * n, below = ((j + 1) & m) * n; for (let i = ti * 16; i < ti * 16 + 16; i++) { const k = r + i, w = r + ((i - 1) & m), e = r + ((i + 1) & m), a = above + i, s = below + i; const ux = U[k], uw = U[w], vy = V[k], va = V[a];
			const inn = max<f32>(uw, 0) * d[w] + max<f32>(-ux, 0) * d[e] + max<f32>(va, 0) * d[a] + max<f32>(-vy, 0) * d[s], out = max<f32>(ux, 0) + max<f32>(-uw, 0) + max<f32>(vy, 0) + max<f32>(-va, 0); const was = d[k]; let x = was + flow * (inn - was * min<f32>(out, 1 / flow)) + rain; if (x > 0) x = max<f32>(0, x - soak); this.next[k] = x; if (x > 0.0004) alive = true;
			// white water: where it breaks or runs together fast; it drifts along and goes out
			const st = abs<f32>(ux - uw) + abs<f32>(vy - va), f = F[k]; if (f > 0.002 || st > 0.4) { const steep = abs<f32>(g[e] + d[e] - g[w] - d[w]) + abs<f32>(g[s] + d[s] - g[a] - d[a]); let z = f * fade + (max<f32>(0, st - <f32>1.0) * <f32>2.2 + (x > <f32>0.25 ? max<f32>(0, steep - <f32>0.26) * <f32>9.0 : 0)) * dt * min<f32>(1, x * 12); const push = flow * <f32>0.9; z += push * (max<f32>(uw, 0) * (F[w] - f) + max<f32>(-ux, 0) * (F[e] - f) + max<f32>(va, 0) * (F[a] - f) + max<f32>(-vy, 0) * (F[s] - f)); F[k] = max<f32>(0, min<f32>(1, z)); } } } if (alive) { A[q] = 60; this.rouse(ti, tj); } else A[q]--; }
		for (let tj = 0; tj < T; tj++) for (let ti = 0; ti < T; ti++) { if (A[tj * T + ti] == 0) continue; for (let j = tj * 16; j < tj * 16 + 16; j++) memory.copy(changetype<usize>(d) + <usize>((j * n + ti * 16) * 4), changetype<usize>(this.next) + <usize>((j * n + ti * 16) * 4), 64); }
	}
	private next: StaticArray<f32> = new StaticArray<f32>(0);
	private rouse(ti: i32, tj: i32): void { const T = this.tiles, A = this.awake; for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) { const q = ((tj + b + T) % T) * T + (ti + a + T) % T; if (A[q] == 0) A[q] = 8; } }
	/// height of the still surface near what pushes, and how high above it water can be pushed (m)
	still: f64 = 1e9; crest: f64 = 0.30;
	/// call once after the constructor
	open(): Water { this.next = new StaticArray<f32>(this.n * this.n); return this; }
	/// something pushes the water: a wheel, a hull. away: metres a second it is pushed outwards, vx, vz: carried along, press: metres it is pushed down (it comes up around it)
	push(x: f64, z: f64, r: f64, vx: f64, vz: f64, away: f64, press: f64, white: f64): void {
		const c = this.cell, R = <i32>Math.ceil(r * 1.6 / c), ci = <i32>Math.floor(x / c), cj = <i32>Math.floor(z / c); if (!this.inside(ci - R, cj - R) || !this.inside(ci + R, cj + R)) return; let took: f64 = 0, ring: f64 = 0;
		for (let j = cj - R; j <= cj + R; j++) for (let i = ci - R; i <= ci + R; i++) { const k = this.at(i, j), dk = <f64>this.deep[k]; if (dk < 0.001) continue; const a = (<f64>i + 0.5) * c - x, b = (<f64>j + 0.5) * c - z, q = Math.sqrt(a * a + b * b) / r; if (q > 1.6) continue; const w = q < 1 ? 1 - q * q : 0; if (w > 0) { const l = 1 / Math.max(0.2, q * r); const high = Math.max(0, <f64>this.ground[k] + dk - this.still), give = w * 0.35 * Math.max(0, 1 - high / this.crest); this.u[k] = <f32>(<f64>this.u[k] + (vx + a * l * away - <f64>this.u[k]) * give); this.v[k] = <f32>(<f64>this.v[k] + (vz + b * l * away - <f64>this.v[k]) * give); const t = Math.min(dk * 0.5, press * w); this.deep[k] = <f32>(dk - t); took += t; this.foam[k] = <f32>Math.min(1, <f64>this.foam[k] + white * w); this.wake(i, j); } else ring += 1.6 - q; }
		if (took > 0 && ring > 0) for (let j = cj - R; j <= cj + R; j++) for (let i = ci - R; i <= ci + R; i++) { const k = this.at(i, j); if (this.deep[k] < 0.001) continue; const a = (<f64>i + 0.5) * c - x, b = (<f64>j + 0.5) * c - z, q = Math.sqrt(a * a + b * b) / r; if (q < 1 || q > 1.6) continue; this.deep[k] = <f32>(<f64>this.deep[k] + took * (1.6 - q) / ring); }
	}
	/// how deep the water stands (m), and afterwards in x, z how fast it runs
	depthAt(px: f64, pz: f64): f64 { const s = this.levelAt(px, pz); return s < -1e8 ? 0 : this.depth; }
	depth: f64 = 0; x: f64 = 0; z: f64 = 0;
	/// height of the surface, smooth between the boxes; -1e9 where it is dry
	levelAt(px: f64, pz: f64): f64 {
		const u = px / this.cell - 0.5, v = pz / this.cell - 0.5, i = <i32>Math.floor(u), j = <i32>Math.floor(v); this.depth = 0; this.x = 0; this.z = 0; if (!this.inside(i, j) || !this.inside(i + 1, j + 1)) { const g = this.bed.at(px, pz); if (this.lake > g) { this.depth = this.lake - g; return this.lake; } return -1e9; }
		const a = u - <f64>i, b = v - <f64>j; let s: f64 = 0, w: f64 = 0, q: f64 = 0; for (let k = 0; k < 4; k++) { const o = this.at(i + (k & 1), j + (k >> 1)), d = <f64>this.deep[o], f = ((k & 1) == 0 ? 1 - a : a) * ((k >> 1) == 0 ? 1 - b : b); q += d * f; if (d > 0.0008) { s += (<f64>this.ground[o] + d) * f; w += f; this.x += <f64>this.u[o] * f; this.z += <f64>this.v[o] * f; } } this.depth = q; return w > 0.02 ? s / w : -1e9;
	}
	/// once a picture: the copy for the card. x: height of the surface, y: depth, z: foam, w: how fast it runs
	send(): void { const n = this.n, m = n * n; let p = changetype<usize>(this.buf); const base = this.bed0; for (let k = 0; k < m; k++) { const d = <f64>this.deep[k], u = <f64>this.u[k], v = <f64>this.v[k]; store<u16>(p, <u16>halfOf(<f64>this.ground[k] + d - base)); store<u16>(p + 2, <u16>halfOf(d)); store<u16>(p + 4, <u16>halfOf(<f64>this.foam[k])); store<u16>(p + 6, <u16>halfOf(Math.sqrt(u * u + v * v))); p += 8; } const e = new UploadDesc(); e.data = this.buf; this.image.upload(e); const r = this.row; r.reset(); r.v4(<f64>this.midX * this.cell, <f64>this.midZ * this.cell, <f64>n * this.cell, this.cell); r.v4(base, this.lake - base, this.shower, this.t); r.v4(this.waves, this.waveWay, this.damp, 0); this.ubo.write(r.b); }
	// ---------- waves the wind makes on open water, the same sum as in _water.wgsl: a boat rides on what one sees
	waves: f64 = 0; waveWay: f64 = 0; slopeX: f64 = 0; slopeZ: f64 = 0;
	swellAt(x: f64, z: f64, deep: f64): f64 { this.slopeX = 0; this.slopeZ = 0; const calm = smooth01(0.015, 0.55, deep); if (calm <= 0 || this.waves <= 0) return 0; let h: f64 = 0; for (let i = 0; i < 7; i++) { const k = 6.2831853 / LONG[i], a = this.waveWay + SIDEWAYS[i], dx = Math.cos(a), dz = Math.sin(a), A = this.waves * LONG[i] * STEEP[i], f = (dx * x + dz * z) * k - Math.sqrt(9.81 * k) * this.t + <f64>i * 1.7; h += A * Math.sin(f); this.slopeX += dx * k * A * Math.cos(f); this.slopeZ += dz * k * A * Math.cos(f); } this.slopeX *= calm; this.slopeZ *= calm; return h * calm; }
	shower: f64 = 0; damp: f64 = 0; // what one sees of the rain (millimetres an hour), and how wet everything still is 0..1
	bed0: f64 = 0; // heights go to the card relative to this one, so that millimetres survive
}
