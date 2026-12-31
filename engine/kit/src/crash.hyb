/// What a blow leaves behind: dents and bare metal on the body (car.wgsl, dented), flying bark, and what falls out of the tree that was hit.
export class Crash {
	b: GPUBuffer; row: Row = new Row(112); at: StaticArray<f64> = new StaticArray<f64>(24); n: i32 = 0; private last: f64 = 0; private m: StaticArray<f64> = matNew(); blows: i32 = 0;
	constructor() { this.b = uniformBuffer(96); this.clear(); }
	clear(): void { this.n = 0; for (let i = 0; i < 24; i++) this.at[i] = 0; this.send(); }
	private send(): void { const r = this.row; r.reset(); for (let i = 0; i < 24; i++) r.f(this.at[i]); this.b.write(r.b, 0, 0, 96); }
	/// a dent by hand, for tests: place in the car, metres deep
	mark(x: f64, y: f64, z: f64, deep: f64): void { if (this.n > 5) return; const k = this.n++ * 4; this.at[k] = x; this.at[k + 1] = y; this.at[k + 2] = z; this.at[k + 3] = deep; this.send(); }
	/// once a picture, after the car has moved. winter: snow lies on the trees
	watch(c: CarBody, p: Pieces | null, winter: bool, dt: f64): void {
		this.last = Math.max(0, this.last - dt); let new_ = false; const m = this.m; fromQuat(m, c.rotX, c.rotY, c.rotZ, c.rotW, c.posX, c.posY, c.posZ);
		for (let h = 0; h < c.hitCount; h++) { const what = c.hitWith[h], force = c.hitForce[h]; if (force < 1.0 || (what != HIT_TREE && what != HIT_STONE && what != HIT_BOX)) continue;
			const dx = c.hitX[h] - c.posX, dy = c.hitY[h] - c.posY, dz = c.hitZ[h] - c.posZ, x = dx * m[0] + dy * m[1] + dz * m[2], y = Math.max(0.42, Math.min(0.85, dx * m[4] + dy * m[5] + dz * m[6])), z = dx * m[8] + dy * m[9] + dz * m[10], side = Math.abs(x) > 0.70 && Math.abs(z) < 1.65, deepest = side ? 0.065 : 0.24 /* doors are a few large faces: deeper and they tear open */, deep = Math.min(deepest, 0.018 * force); let k = -1, d = 0.30;
			for (let i = 0; i < this.n; i++) { const ex = this.at[i * 4] - x, ez = this.at[i * 4 + 2] - z, e = Math.sqrt(ex * ex + ez * ez); if (e < d) { d = e; k = i; } }
			if (k < 0) { if (this.n < 6) k = this.n++; else { k = 0; for (let i = 1; i < 6; i++) if (this.at[i * 4 + 3] < this.at[k * 4 + 3]) k = i; } this.at[k * 4] = x; this.at[k * 4 + 1] = y; this.at[k * 4 + 2] = z; this.at[k * 4 + 3] = deep; } else this.at[k * 4 + 3] = Math.min(deepest, Math.max(this.at[k * 4 + 3], deep) + 0.25 * Math.min(this.at[k * 4 + 3], deep));
			new_ = true; if (p == null || this.last > 0 || what != HIT_TREE) continue; this.last = 0.4; this.blows++; const q = p.q, X = c.hitX[h], Y = c.hitY[h], Z = c.hitZ[h], hard = Math.min(1, force / 7);
			for (let i = <i32>(14 + 40 * hard); i > 0; i--) p.add(PIECE_EARTH, X + q.range(-0.15, 0.15), Y + q.range(-0.2, 0.5), Z + q.range(-0.15, 0.15), q.range(-2.4, 2.4), q.range(0.4, 3.6), q.range(-2.4, 2.4), p.size(0.002, 0.014, 2.0), q.range(0.6, 2.2)); // bark
			if (winter) for (let i = <i32>(26 + 60 * hard); i > 0; i--) { const a = q.next() * 6.2832, r = 0.3 + 2.4 * Math.sqrt(q.next()), high = 2.2 + 4.5 * q.next(), lump = q.next() < 0.45; p.add(lump ? PIECE_SNOW : PIECE_POWDER, X + Math.cos(a) * r, c.posY + high, Z + Math.sin(a) * r, q.range(-0.3, 0.3), -0.4 - 1.2 * q.next(), q.range(-0.3, 0.3), lump ? p.size(0.004, 0.022, 1.6) : q.range(0.14, 0.42), lump ? 3.0 : q.range(1.4, 3.0)); } // it slides off the branches
		}
		if (new_) this.send(); c.hitCount = 0;
	}
}
