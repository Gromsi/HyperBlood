// Sky, clouds and far ridges, by numbers alone. d: direction, S: towards the sun
fn fbm3(x: f32, y: f32) -> f32 { return noise2(x, y) * 0.55 + noise2(x * 2.03 + 7.0, y * 2.03) * 0.28 + noise2(x * 4.1, y * 4.1 + 3.0) * 0.15 + noise2(x * 8.3 + 1.0, y * 8.3) * 0.08; }
fn skyBare(d: vec3f) -> vec3f { // a clear morning
  let s = saturate(dot(d, F.sun.xyz)); let y = max(d.y, 0.0); let low = exp(-y * 5.5); let near = 0.5 + 0.5 * dot(normalize(d.xz + 1e-4), normalize(F.sun.xz));
  var c = mix(vec3f(0.26, 0.47, 0.92), vec3f(1.02, 1.18, 1.36), low) * mix(0.8, 1.35, low); c = mix(c, vec3f(4.2, 3.2, 2.2), low * pow(near, 3.0) * 0.80); c += vec3f(1.0, 0.84, 0.62) * (1.1 * pow(s, 5.0) + 2.6 * pow(s, 28.0) + 7.0 * pow(s, 260.0)); return c;
}
fn skyWith(d: vec3f) -> vec3f { // with thin high clouds
  var c = skyBare(d); let y = d.y; if (y < 0.004) { return c; } let q = d.xz / (y + 0.10); let s = saturate(dot(d, F.sun.xyz)); let w = vec2f(q.x * 0.92 + q.y * 0.38, q.y * 0.92 - q.x * 0.38); let warp = vec2f(noise2(w.x * 0.6, w.y * 0.6 + 4.0), noise2(w.y * 0.6, w.x * 0.6 - 9.0)) * 0.55;
  let veil = fbm3(w.x * 0.42 + warp.x, w.y * 1.25 + warp.y * 1.4); let hair = fbm3(w.x * 0.85 + warp.x * 1.6 + 30.0, w.y * 4.8 + warp.y * 3.2); let k = smooth01(-0.05, 0.75, veil + 0.42 * hair + 0.12) * smooth01(0.0, 0.09, y); let lit = vec3f(2.3, 2.15, 2.0) + vec3f(5.0, 3.9, 2.7) * pow(s, 7.0); return mix(c, lit * 0.92, k * 0.66);
}
fn around(turn: f32, k: f32, off: f32) -> f32 { return noise2(sin(turn) * k + off, cos(turn) * k - off * 1.7); } // noise that closes after one turn
fn ridge(turn: f32, k: f32, base: f32, up: f32, fine: f32) -> f32 { return base + up * (0.6 * around(turn, k, k * 3.1) + 0.3 * around(turn, k * 2.3, 5.0 + k) + 0.13 * around(turn, k * 5.1, 8.0 + k)) + fine * abs(around(turn, k * 70.0, 2.0) + 0.6 * around(turn, k * 163.0, 5.0)); }
fn farLand(d0: vec3f) -> vec4f { // ridges behind the valley, each paler than the one before; a: how much of the sky they hide
  let turn = atan2(d0.x, -d0.z); let el = asin(clamp(d0.y, -1.0, 1.0)); let s = saturate(dot(normalize(d0.xz), normalize(F.sun.xz))); let glow = mix(vec3f(0.50, 0.63, 0.80), vec3f(1.35, 1.02, 0.74), pow(s, 5.0)); var c = vec4f(0.0);
  for (var i = 0; i < 6; i++) { let f = f32(i); let top = ridge(turn + f * 1.7, 2.3 - 0.22 * f, 0.066 - 0.029 * f, 0.055 - 0.0045 * f, 0.0006 + 0.0007 * f); let cover = saturate((top - el) / 0.0016 + 0.5); if (cover > 0.0) { let far = exp(-f * 0.52); let depth = max(0.0, top - el) / 0.05; let tex = around(turn, 60.0 + 45.0 * f, el * (150.0 + 60.0 * f)) * 0.5 + 0.5 * around(turn, 21.0 + 9.0 * f, el * 50.0 + f);
      let slope = around(turn, 9.0 + 3.0 * f, el * 26.0 + f * 3.0); let wood = mix(vec3f(0.030, 0.042, 0.030), vec3f(0.085, 0.080, 0.035), smooth01(-0.2, 0.7, tex + 0.4 * slope)) * (0.75 + 0.7 * smooth01(-0.3, 0.5, slope)) * (1.0 + 1.2 * pow(s, 3.0)); let mist = smooth01(0.2, 1.4, depth + 0.35 * around(turn, 11.0, f * 5.0)); let haze = saturate(far * 0.93 + 0.05 + 0.30 * mist); let here = mix(wood, glow * 0.62, haze); c = vec4f(mix(select(here, c.rgb, c.a > 0.0), here, cover), max(c.a, cover)); } }
  return c;
}
fn skyAll(d: vec3f) -> vec3f { let l = farLand(d); return mix(skyWith(vec3f(d.x, max(d.y, 0.0), d.z)), l.rgb, l.a); }
/// the panorama: x turns once around, y from 30 degrees below to straight up
fn panoUv(d: vec3f) -> vec2f { let el = asin(clamp(d.y, -1.0, 1.0)); let e = el / (PI * 0.5); return vec2f(fract(atan2(d.x, -d.z) / 6.2831853 + 0.5), select(0.75 + -e * 0.75, 0.75 * (1.0 - sqrt(max(e, 0.0))), e > 0.0)); }
fn panoDir(uv: vec2f) -> vec3f { let t = (uv.x - 0.5) * 6.2831853; var e = 0.0; if (uv.y < 0.75) { let q = 1.0 - uv.y / 0.75; e = q * q; } else { e = -(uv.y - 0.75) / 0.75; } let el = e * PI * 0.5; return vec3f(sin(t) * cos(el), sin(el), -cos(t) * cos(el)); }
