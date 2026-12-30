// Mud that wheels threw onto a car: splashes of every size, each its own shape, laid on from three sides, so that nothing smears on the bonnet, the roof or the rear. The more there is, the more splashes, and they run together (//#include dirt)
fn splashes(q: vec2f, size: f32, share: f32, seed: i32) -> f32 {
  let p = q / size; let g = floor(p - 0.5); var best = 0.0;
  for (var k = 0; k < 4; k++) { let c = g + vec2f(f32(k & 1), f32(k >> 1u)); let h = hash2(i32(c.x) + seed * 131, i32(c.y) - seed * 57); let a = vec4f(f32(h & 255u), f32((h >> 8u) & 255u), f32((h >> 16u) & 255u), f32(h >> 24u)) / 255.0; if (a.w >= share) { continue; }
    var d = p - (c + 0.5 + (a.xy - 0.5) * 0.72); let t = a.x * 6.2832; d = vec2f(d.x * cos(t) + d.y * sin(t), (d.y * cos(t) - d.x * sin(t)) * (1.0 + 0.8 * a.y)); let r = mix(0.10, 0.60, a.z * a.z * a.z) * (0.62 + 0.5 * share); best = max(best, 1.0 - smooth01(0.70, 1.0, length(d) / r)); }
  return best;
}
/// o, n: place and way of the surface in the car's own metres. want: 0 clean, 1 full of splashes, above that one coat. Gives back 0 clean to 1 covered. dot_: metres of one dot of the picture there
fn dirtOn(o: vec3f, n: vec3f, want: f32, dot_: f32) -> f32 {
  if (want <= 0.02) { return 0.0; } var w = pow(abs(n), vec3f(4.0)); w /= w.x + w.y + w.z; let share = saturate(want * 0.92); let small = smooth01(0.020, 0.008, dot_); var m = 0.0;
  for (var i = 0; i < 3; i++) { let part = select(select(w.z, w.y, i == 1), w.x, i == 0); if (part < 0.10) { continue; } let q = select(select(o.xy, o.xz, i == 1), o.zy, i == 0) + f32(i) * 3.7;
    let big = textureSampleLevel(noiseMap, wrapSmp, q * 0.8, 0.0); let fine = textureSampleLevel(noiseMap, wrapSmp, q * 3.7 + 0.3, 0.0); let b = q + (fine.xy - 0.5) * 0.014;
    let coat = saturate((want - 0.80 + (big.x - 0.5) * 0.90 + (fine.z - 0.5) * 0.75 + (big.y - 0.5) * 0.35) * 2.3); var s = max(splashes(b, 0.085, share * 0.70, 1), splashes(b, 0.034, share * 0.95, 2) * mix(0.55, 1.0, small)); if (dot_ < 0.006) { s = max(s, splashes(b, 0.013, share, 3) * smooth01(0.006, 0.003, dot_)); } m += part * max(coat, s); }
  return smooth01(0.22, 0.62, m);
}
