// where the trees of the meadow stand
export function plantWood(wood: Wood, land: Land): void {
	for (let pass = 0; pass < 2; pass++) { const gap = pass == 0 ? 4.6 : 2.5, m = <i32>(980 / gap); for (let j = 0; j < m; j++) for (let i = 0; i < m; i++) { if (wood.n > 39990) break; const h = hash2(i + pass * 20000, j), a = <f64>(h & 1023) / 1023, b = <f64>(h >> 10 & 1023) / 1023, c = <f64>(h >> 20 & 1023) / 1023, x = (<f64>i + 0.1 + 0.8 * a) * gap - 490, z = (<f64>j + 0.1 + 0.8 * b) * gap - 490, d = land.sideAt(x, z), o = land.openAt(x, z); if (d > -4.4 && d < 5) continue; const e = rnd2(i + 7000 + pass, j), s = rnd2(i, j + 9000 + pass);
		if (pass == 0) { if (o > 0.42 + 0.3 * c) continue; if (x < -260 && c > 0.45) continue; const rim = o > 0.08; let k = rim ? (e < 0.46 ? 3 : e < 0.62 ? 7 : e < 0.80 ? 2 : e < 0.92 ? 0 : 5) : (e < 0.34 ? 0 : e < 0.58 ? 1 : e < 0.74 ? 2 : e < 0.86 ? 3 : e < 0.94 ? 7 : 5); if (rim && c < 0.25 && d > -12) continue; wood.add(land, x, z, (rim ? 0.66 : 0.8) + 0.34 * s, a * 6.28, 0.16 + 0.62 * b + 0.5 * noise2(x * 0.035, z * 0.035 + 9), k); }
		else { if (d < -60 || (d > 6 && o > 0.8)) continue; const p = o > 0.12 && o < 0.86 ? 0.44 : o <= 0.12 ? 0.10 : 0.004; if (c > p) continue; if (d > -5.6 && d < 6) continue; wood.add(land, x, z, 0.45 + 0.7 * s, a * 6.28, 0.3 + 0.7 * b, e < 0.84 ? 6 : 4); } } }
	// a few old ones reach over the track
	const Z: StaticArray<f64> = [7, -11, -31, -52, -78, -103, -131, 32, 58], D: StaticArray<f64> = [-6.4, -7.6, -6.1, -7.8, -6.6, -7.2, -6.3, -6.9, -7.4]; for (let k = 0; k < Z.length; k++) { const z = Z[k], t = trackTurn(z), x = trackX(z) + D[k] * Math.sqrt(1 + t * t); wood.add(land, x, z, 0.72 + 0.1 * rnd2(k, 5), <f64>k * 2.1, 0.55 + 0.4 * rnd2(k, 9), (k & 1) == 0 ? 3 : 7); }
	wood.seal();
}
