/// Trees you cannot drive through, and a camera that does not lose the car behind them.
/// `thick` is the radius of the trunk for every kind of tree at size 1; 0 is soft (bushes, young trees: only the camera avoids them), kinds beyond the list are ignored.
export class Trunks {
	solid: Obstacles; veil: Obstacles; share: f64 = 1;
	constructor(w: Wood, thick: StaticArray<f64>) {
		let n = 0; for (let i = 0; i < w.n; i++) { const k = <i32>w.kind[i]; if (k < thick.length && thick[k] > 0) n++; } const a = new Obstacles(n, 1, 0), b = new Obstacles(w.n, 1, 0); this.solid = a; this.veil = b;
		for (let i = 0; i < w.n; i++) { const k = <i32>w.kind[i]; if (k >= thick.length) continue; const s = <f64>w.size[i], x = <f64>w.x[i], y = <f64>w.y[i], z = <f64>w.z[i], r = thick[k]; if (r > 0) a.addTree(x, z, Math.max(0.05, r * s), y, 9 * s); b.addTree(x, z, r > 0 ? r * s + 0.35 : 1.0 * s, y, 9 * s); }
		a.seal(); b.seal();
	}
	/// from the car to the eye: which part of the way is free of trees, 0.36 to 1; quick to come closer, slow to go back
	free(cx: f64, cz: f64, ex: f64, ez: f64, dt: f64, cut: bool): f64 {
		const o = this.veil, dx = ex - cx, dz = ez - cz, l = Math.sqrt(dx * dx + dz * dz) + 1e-6, n = o.treesNear((cx + ex) * 0.5, (cz + ez) * 0.5, l * 0.5 + 2.5); let goal: f64 = 1;
		for (let m = 0; m < n; m++) { const i = o.near[m], px = o.tv[i] - cx, pz = -o.tu[i] - cz, t = (px * dx + pz * dz) / l, q = (px * dz - pz * dx) / l, r = o.tr[i] + 0.25; if (t < 1.8 || q * q > r * r) continue; const from = (t - Math.sqrt(r * r - q * q)) / l; if (from < goal) goal = from; }
		goal = Math.max(0.36, goal); this.share = cut ? goal : this.share + (goal - this.share) * (1 - Math.exp(-dt * (goal < this.share ? 14.0 : 1.6))); return this.share;
	}
}
