//#include common
@group(1) @binding(0) var depthT: texture_depth_2d;
@group(1) @binding(1) var beamT: texture_2d<f32>;
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
fn worldAt(uv: vec2f, z: f32) -> vec3f { let q = F.inv * vec4f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, max(z, 1e-6), 1.0); return q.xyz / q.w; }
fn phase(c: f32, g: f32) -> f32 { return (1.0 - g * g) / (4.0 * PI * pow(1.0 + g * g - 2.0 * g * c, 1.5)); }
// how thick the dust is: the shared air carries it in boxes of 40 cm, fine curls come from noise that rides along with it
fn dustIn(p: vec3f, fine: bool) -> f32 {
  if (max(abs(p.x - W.mid.x), abs(p.z - W.mid.y)) > W.cell.x * W.cell.y * 0.47) { return 0.0; } let h = p.y - cellHeight(p.xz); if (h > W.cell.z * 7.7 || h < -0.4) { return 0.0; } let a = airAt(p.xz, max(h, 0.02)); if (a.w < 0.004) { return 0.0; } if (!fine) { return a.w; }
  let t = F.eye.w; let q = p - a.xyz * 0.35 * (fract(t * 1.4) - 0.5); let n = textureSampleLevel(noiseMap, wrapSmp, q.xz * 0.16 + vec2f(q.y * 0.21, -t * 0.02), 0.0).x; let m = textureSampleLevel(noiseMap, wrapSmp, vec2f(q.x * 0.37 - q.z * 0.29, q.y * 0.52 + t * 0.03), 0.0).y; let f = textureSampleLevel(noiseMap, wrapSmp, vec2f(q.z * 0.83 + q.y * 0.4, q.x * 0.79 - q.y * 0.6), 0.0).z; let e = 0.50 * n + 0.32 * m + 0.18 * f; return a.w * (0.10 + 2.3 * smooth01(0.33, 0.68, e)) * smooth01(0.0, 0.12, a.w);
}
// the air between the eye and what it sees: looks at the shadow maps, each at another place in every picture. First the dust near by in even steps, then mist into the distance
@fragment fn fsMarch(v: V) -> @location(1) vec4f {
  let z = textureLoad(depthT, vec2i(v.uv * F.size.xy), 0); let end = worldAt(v.uv, z); let way = end - F.eye.xyz; let full = length(way); let d = way / full; let far = min(full, 170.0); let n = 20; let j = ign(v.pos.xy); let c = dot(d, F.sun.xyz); let ph = phase(c, F.air.w) * 0.72 + phase(c, -0.2) * 0.28; let phD = phase(c, 0.62) * 0.62 + phase(c, -0.15) * 0.38;
  var sum = vec3f(0.0); var clear = 1.0; let reach = min(full, 36.0); let nd = 18; if (d.y < 0.35) { let stepL = reach / f32(nd); for (var k = 0; k < nd; k++) { let t0 = (f32(k) + j) * stepL; let p = F.eye.xyz + d * t0; let dens = dustIn(p, true); if (dens < 0.003) { continue; } var s = sunOne(p); if (s < 0.0) { s = 0.8; } let ahead = dustIn(p + F.sun.xyz * 0.32, true) * 0.45 + dustIn(p + F.sun.xyz * 1.2, false) * 0.9; let through = exp(-ahead * 1.9); let sig = dens * 0.80; let out_ = exp(-sig * stepL);
      let alb = dustTone(p.xz); let glow = alb * (F.sunCol.rgb * F.sun.w * s * (phD * through * 1.7 + 0.040 * exp(-ahead * 0.5)) + hemi(vec3f(0.0, 0.8, 0.0), roadAt(p.xz).z) * 0.24 * (0.45 + 0.55 * exp(-ahead))); sum += clear * glow * (1.0 - out_); clear *= out_; if (clear < 0.02) { break; } } }
  var last = 0.0; for (var k = 0; k < n; k++) { let t0 = pow((f32(k) + j) / f32(n), 1.65) * far; let len = max(t0 - last, 0.001); last = t0; let p = F.eye.xyz + d * t0; let r = roadAt(p.xz); let g = noiseAir(p); let dens = F.air.x * exp(-max(0.0, p.y - F.air.z) * F.air.y) * (0.45 + 1.25 * g) * mix(4.6, 0.8, r.z);
    var s = sunOne(p); let mean = mix(0.16, 0.85, r.z); if (s < 0.0) { s = mean; } let lit = max(0.0, mix(mean * 0.12, 1.0, s)); let glow = F.sunCol.rgb * vec3f(1.0, 1.07, 1.22) * F.sun.w * ph * lit + mix(F.skyLow.rgb, F.skyUp.rgb, 0.45) * mix(0.055, 0.26, r.z); let out_ = exp(-dens * len); sum += clear * glow * (1.0 - out_); clear *= out_; }
  if (full > far && z > 0.0) { let t = min(full, 2600.0) - far; let p = F.eye.xyz + d * (far + min(t, 200.0) * 0.5); let dens = F.air.x * 0.62 * exp(-max(0.0, p.y - F.air.z) * F.air.y); let out_ = exp(-dens * t); let glow = F.sunCol.rgb * vec3f(1.0, 1.07, 1.22) * F.sun.w * ph * 0.62 + mix(F.skyLow.rgb, F.skyUp.rgb, 0.4) * 0.36; sum += clear * glow * (1.0 - out_); clear *= out_; }
  return vec4f(sum, clear);
}
fn noiseAir(p: vec3f) -> f32 { let q = p.xz * 0.013 + vec2f(F.eye.w * 0.0021, p.y * 0.021); let a = textureSampleLevel(noiseMap, wrapSmp, q, 0.0).x; let b = textureSampleLevel(noiseMap, wrapSmp, q.yx * 3.1 - vec2f(F.eye.w * 0.006, p.y * 0.05), 0.0).x; return saturate(a * 0.7 + b * 0.55 - 0.12); }
fn line(z: f32) -> f32 { return 1.0 / max(z, 1e-6); }
// softened with regard to depth
@fragment fn fsSoft(v: V) -> @location(0) vec4f {
  let px = 1.0 / vec2f(textureDimensions(beamT)); let z0 = line(textureLoad(depthT, vec2i(v.uv * F.size.xy), 0)); var s = vec4f(0.0); var w = 0.0; for (var y = -2; y <= 2; y++) { for (var x = -2; x <= 2; x++) { if (x * x + y * y > 5) { continue; } /* the corners weigh next to nothing */ let u = v.uv + vec2f(f32(x), f32(y)) * px; let z = line(textureLoad(depthT, vec2i(clamp(u, vec2f(0.0), vec2f(0.999)) * F.size.xy), 0)); let q = exp(-f32(x * x + y * y) * 0.28) / (1.0 + 6.0 * abs(z - z0) / (0.12 * z0 + 0.5)); s += textureSampleLevel(beamT, edgeSmp, u, 0.0) * q; w += q; } } return s / w;
}
