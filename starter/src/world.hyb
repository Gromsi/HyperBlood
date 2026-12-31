// A meadow at the edge of a wood, a narrow track between them, a valley behind. All of it is worked out when the demo opens
export const SIDE: i32 = 1024; // metres and cells of the height field
export const HALF: f64 = 512;
/// the track runs from south to north (-z) and swings a little
@inline export function trackX(z: f64): f64 { return 7.5 * Math.sin(z * 0.0121 + 0.35) + 2.1 * Math.sin(z * 0.037 + 1); }
@inline export function trackTurn(z: f64): f64 { return 7.5 * 0.0121 * Math.cos(z * 0.0121 + 0.35) + 2.1 * 0.037 * Math.cos(z * 0.037 + 1); } // how much x changes with z
@inline export function trackY(z: f64): f64 { return 100 + 1.5 * Math.sin(z * 0.0113 + 0.6) + 0.45 * Math.sin(z * 0.043); }
export const TRACK: f64 = 1.42; // half its width
export class Land {
	h: StaticArray<f32> = new StaticArray<f32>(SIDE * SIDE); line: i32 = 0;
	work(): bool { for (let k = 0; k < 128 && this.line < SIDE; k++) this.rowOf(this.line++); return this.line >= SIDE; }
	sideAt(x: f64, z: f64): f64 { const t = trackTurn(z); return (x - trackX(z)) / Math.sqrt(1 + t * t); } // metres from the middle of the track, + to the east
	/// open sky 0..1: 0 deep in the wood
	openAt(x: f64, z: f64): f64 {
		const d = this.sideAt(x, z), wob = 3.4 * noise2(x * 0.055, z * 0.055) + 7 * noise2(z * 0.017 + 4, 1.5); let o = smooth01(-15, -5.5, d + wob); // a few groups of trees stand out in the meadow, and the wood comes round at the far end
		o = Math.min(o, this.away(x, z, 74, -128, 15)); o = Math.min(o, this.away(x, z, 118, -86, 9)); o = Math.min(o, this.away(x, z, 46, -236, 26)); o = Math.min(o, this.away(x, z, 160, -190, 20)); o = Math.min(o, this.away(x, z, 215, -120, 14)); o = Math.min(o, this.away(x, z, 92, 90, 13)); return Math.min(o, 1 - smooth01(268, 300, -z + 0.35 * d + 8 * noise2(x * 0.03, z * 0.03)) * (1 - smooth01(60, 110, d)));
	}
	private away(x: f64, z: f64, cx: f64, cz: f64, r: f64): f64 { const a = x - cx, b = z - cz; return smooth01(r * 0.7, r * 1.25, Math.sqrt(a * a + b * b * 0.6) + 4 * noise2(x * 0.09, z * 0.09)); }
	private rowOf(j: i32): void {
		const z = <f64>j - HALF; for (let i = 0; i < SIDE; i++) {
			const x = <f64>i - HALF, d = this.sideAt(x, z), a = abs<f64>(d), base = trackY(z), free = smooth01(1.8, 9, a); let y = base;
			if (d < 0) { const t = Math.max(0, a - 2.2); y += 0.13 * t + 0.09 * Math.max(0, t - 14) + (0.55 * noise2(x * 0.11, z * 0.11) + 1.9 * noise2(x * 0.033, z * 0.033)) * free; y = Math.min(y, base + 70); }
			else { const t = Math.max(0, a - 2); y += -0.052 * t - 0.00062 * Math.pow(Math.max(0, t - 40), 2) * (1 - smooth01(180, 420, t) * 0.55) + (0.16 * noise2(x * 0.13, z * 0.13) + 1.35 * noise2(x * 0.026 + 5, z * 0.026) * smooth01(6, 50, a)) * free; }
			this.h[j * SIDE + i] = <f32>y;
		}
	}
	heightAt(x: f64, z: f64): f64 { const u = x + HALF, v = z + HALF, i = <i32>Math.min(1022, Math.max(0, Math.floor(u))), j = <i32>Math.min(1022, Math.max(0, Math.floor(v))), a = u - <f64>i, b = v - <f64>j, k = j * SIDE + i, h = this.h; return mix(mix(<f64>h[k], <f64>h[k + 1], a), mix(<f64>h[k + SIDE], <f64>h[k + SIDE + 1], a), b); }
	/// what the picture of the land holds at a place: metres from the track, height of the grass, open sky, how dry the grass is
	about(x: f64, z: f64, to: StaticArray<f64>): void {
		const s = this.sideAt(x, z), a = abs<f64>(s), o = this.openAt(x, z); let g = smooth01(1.5, 3.4, a) * 0.66 * smooth01(0.02, 0.55, o) * (0.8 + 0.45 * noise2(x * 0.045, z * 0.045)) + 0.16 * smooth01(1.3, 2.0, a); if (a < 0.42) g = 0.13; else if (a < 1.4) g = 0; g *= 1 - 0.40 * smooth01(1.2, 2.0, a) * (1 - smooth01(2.0, 3.2, a)); g += 0.10 * (1 - o) * smooth01(1.4, 2.4, a);
		to[0] = Math.max(-60, Math.min(60, s)); to[1] = Math.max(0, g); to[2] = o; to[3] = clamp01(0.52 + 0.55 * noise2(x * 0.021, z * 0.021) + 0.35 * noise2(x * 0.083 + 5, z * 0.083) + (s > 0 ? 0.12 : -0.05) - 0.45 * (1 - smooth01(1, 3.4, a)));
	}
	soilAt(x: f64, z: f64): i32 { return abs<f64>(this.sideAt(x, z)) < 1.9 ? 0 : 4; } // nothing gives way here
	dustAt(x: f64, z: f64): f64 { return 1; }
	givesAt(x: f64, z: f64): f64 { return 0; }
	roomAt(x: f64, z: f64): f64 { return 9; }
	/// where a car that drives by itself goes at a certain z
	wayX(z: f64): f64 { return trackX(z) + 0.25 * Math.sin(z * 0.09); }
	/// the ground as wheels feel it: the same formula as in shaders/_common.wgsl
	groundAt(x: f64, z: f64): f64 { return this.heightAt(x, z) + trackShape(this.sideAt(x, z), x, z); }
}
/// two ruts, a grassy middle, soft shoulders
export function trackShape(d: f64, x: f64, z: f64): f64 { const a = abs<f64>(d); if (a > 3.2) return 0; const n = noise2(x * 0.31, z * 0.31), t = (a - 0.76 - 0.05 * n) / 0.27, m = (a - 1.62) / 0.45; return -0.085 * Math.exp(-t * t) * (0.75 + 0.5 * n) + 0.05 * Math.exp(-m * m) * (0.7 + 0.6 * noise2(x * 0.5 + 9, z * 0.5)) + 0.018 * noise2(x * 1.1, z * 1.1); }
