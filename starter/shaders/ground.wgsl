//#include common
@group(1) @binding(0) var colors: texture_2d_array<f32>; // 0 pressed earth 1 loose stones 2 fallen leaves 3 rock 4 meadow soil
@group(1) @binding(1) var shapes: texture_2d_array<f32>;
struct V { @builtin(position) pos: vec4f, @location(0) p: vec3f, @location(1) now: vec4f, @location(2) was: vec4f };
const N = 128.0;
@vertex fn vs(@builtin(vertex_index) i: u32, @builtin(instance_index) ring: u32) -> V {
  let cell = F.misc.y * exp2(f32(ring)); let g = vec2f(f32(i % 129u), f32(i / 129u)); let c = floor(F.mid.xz / (2.0 * cell)) * 2.0 * cell; var p = c + (g - N * 0.5) * cell;
  let e = max(abs(g.x - N * 0.5), abs(g.y - N * 0.5)) / (N * 0.5); let k = saturate((e - 0.8) / 0.18); let even = floor(p / (2.0 * cell) + 0.001) * 2.0 * cell; p = mix(p, even, k); let r = roadAt(p); var y = cellHeight(p); if (cell < 1.5) { y += trackShape(r.x, p); }
  if (cell < 0.3) { let on = 1.0 - smooth01(1.3, 1.9, abs(r.x)); y += (textureSampleLevel(colors, wrapSmp, p / 2.6, i32(select(4.0, 1.0, on > 0.5)), 1.0 + f32(ring)).a - 0.5) * mix(0.035, 0.02, on) * (1.0 - smooth01(0.1, 0.3, cell)); }
  var v: V; v.p = vec3f(p.x, y, p.y); v.pos = F.vp * vec4f(v.p, 1.0); v.now = F.vpNow * vec4f(v.p, 1.0); v.was = F.vpWas * vec4f(v.p, 1.0); return v;
}
struct Layer { c: vec4f, n: vec4f };
fn layer(k: i32, p: vec2f, dx: vec2f, dy: vec2f, scale: f32, slow: f32) -> Layer { // each picture twice, turned and larger: no repeat catches the eye
  let u = p / scale; let t = mat2x2f(0.8, 0.6, -0.6, 0.8); let u2 = t * p / (scale * 1.37) + 0.37; let a = textureSampleGrad(colors, wrapSmp, u, k, dx / scale, dy / scale); let b = textureSampleGrad(colors, wrapSmp, u2, k, t * dx / (scale * 1.37), t * dy / (scale * 1.37));
  let na = textureSampleGrad(shapes, wrapSmp, u, k, dx / scale, dy / scale); let nb = textureSampleGrad(shapes, wrapSmp, u2, k, t * dx / (scale * 1.37), t * dy / (scale * 1.37)); let w = smoothstep(0.35, 0.65, slow + (a.a - b.a) * 0.35); var l: Layer; l.c = mix(a, b, w); l.n = vec4f(mix(na.xy - 0.5, transpose(t) * (nb.xy - 0.5), w), mix(na.zw, nb.zw, w)); return l;
}
// stones that lie in the earth, each with its own place, size, turn and colour. xy: slope, z: height 0..1, w: number of the stone
fn stones(p: vec2f, size: f32, share: f32) -> vec4f {
  let q = p / size; let c = vec2i(floor(q)); var best = vec4f(0.0); for (var k = 0; k < 9; k++) { let g = c + vec2i(k % 3 - 1, k / 3 - 1); let h = hash2(g.x + 77, g.y); let a = vec4f(f32(h & 255u), f32((h >> 8u) & 255u), f32((h >> 16u) & 255u), f32(h >> 24u)) / 255.0; if (a.w > share) { continue; }
    let m = vec2f(g) + 0.2 + 0.6 * a.xy; let t = a.z * 6.2832; let d = q - m; let e = vec2f(d.x * cos(t) + d.y * sin(t), d.y * cos(t) - d.x * sin(t)); let r = 0.20 + 0.34 * a.x * a.y + 0.10 * a.z; let s = e / vec2f(r, r * (0.55 + 0.4 * a.y)); let bump = 1.0 + 0.16 * sin(atan2(s.y, s.x) * 3.0 + a.x * 20.0) + 0.10 * sin(atan2(s.y, s.x) * 5.0 + a.y * 20.0); let l = length(s) * bump; if (l < 1.0) { let y = pow(1.0 - l * l, 0.42) * (0.55 + 0.45 * a.z); if (y > best.z) { let n = s * vec2f(1.0, 1.5) * (0.35 + 0.65 * l); best = vec4f(vec2f(n.x * cos(t) - n.y * sin(t), n.y * cos(t) + n.x * sin(t)), y, a.x * 0.6 + a.w * 0.4 + 0.001); } } } return best;
}
@fragment fn fs(v: V) -> Out {
  let p = v.p.xz; let r = roadAt(p); let to = F.eye.xyz - v.p; let dist = length(to); let V_ = to / dist; let dx = dpdx(p) * keen(); let dy = dpdy(p) * keen(); let n1 = textureSampleLevel(noiseMap, wrapSmp, p / 37.0, 0.0); let n2 = textureSampleLevel(noiseMap, wrapSmp, p / 7.3, 0.0); let n3 = textureSampleLevel(noiseMap, wrapSmp, p / 1.9, 0.0);
  let e = max(0.10, min(1.0, dist * 0.012)); let N0 = normalize(vec3f(groundAt(p - vec2f(e, 0.0)) - groundAt(p + vec2f(e, 0.0)), 2.0 * e, groundAt(p - vec2f(0.0, e)) - groundAt(p + vec2f(0.0, e)))); let a = abs(r.x); let open = r.z; let turn = ign(v.pos.xy);
  let edge = a - 1.36 + (n2.x - 0.5) * 0.55 + (n3.x - 0.5) * 0.3; let on = 1.0 - smooth01(-0.2, 0.35, edge); let rut = exp(-pow((a - 0.76) / 0.30, 2.0)); let middle = 1.0 - smooth01(0.25, 0.5, a);
  var w: array<f32, 5>; w[0] = on * (0.45 + rut); w[1] = on * (0.9 - 0.75 * rut) * (0.4 + 0.9 * n2.y) + 0.35 * on * smooth01(0.55, 0.75, n3.y); w[2] = (1.0 - on * 0.85) * (1.0 - open * 0.9) * (0.7 + 0.8 * n2.z) + 0.35 * smooth01(0.6, 0.8, n3.z) * (1.0 - smooth01(4.0, 12.0, a)); w[3] = smooth01(0.3, 0.45, 1.0 - N0.y); w[4] = (1.0 - on) * (0.25 + open) + middle * 0.6;
  var i0 = 0; var i1 = -1; for (var k = 1; k < 5; k++) { if (w[k] > w[i0]) { i0 = k; } } for (var k = 0; k < 5; k++) { if (k != i0 && w[k] > 0.04 && (i1 < 0 || w[k] > w[max(i1, 0)])) { i1 = k; } }
  let sc = array<f32, 5>(2.3, 1.7, 1.9, 3.1, 2.2); let L0 = layer(i0, p, dx, dy, sc[i0], n2.z); var c = L0.c; var nn = L0.n; if (i1 >= 0) { let L = layer(i1, p, dx, dy, sc[i1], n2.z); let m = saturate((w[i1] + L.c.a * 0.7 - w[i0] - c.a * 0.7) / 0.22 + 0.5); c = mix(c, L.c, m); nn = mix(nn, L.n, m); }
  var alb = pow(c.rgb, vec3f(2.2)); let gray = dot(alb, vec3f(0.33)); let earth = mix(vec3f(0.150, 0.108, 0.070), vec3f(0.335, 0.255, 0.175), smooth01(0.03, 0.30, gray)) * (0.75 + 0.5 * n1.z); alb = mix(alb * vec3f(0.95, 0.92, 0.80), earth, on * 0.92); // dry, light brown dust
  let flat_ = 1.0 / (1.0 + dist * 0.03); var N = normalize(N0 + vec3f(nn.x, 0.0, -nn.y) * 2.6 * (0.35 + 0.65 * flat_)); var ao = nn.w * (0.7 + 0.3 * c.a); var rough = nn.z;
  // worn, wet and dry places shine differently: ruts pressed smooth and still damp from the night, loose dust between them, single stones
  let damp = on * smooth01(0.52, 0.72, n1.y * 0.6 + n2.x * 0.4 + 0.20 * rut + 0.10 * (1.0 - open)); alb *= mix(1.0, 0.50, damp); rough = mix(rough, mix(0.72, 0.36, damp), on * rut * 0.9); alb = mix(alb, vec3f(0.42, 0.345, 0.255) * (0.8 + 0.4 * n3.x), on * (1.0 - rut) * (1.0 - damp) * smooth01(0.45, 0.75, n2.z) * 0.55);
  if (dist < 34.0 && a < 3.4) { let fade = 1.0 - smooth01(20.0, 34.0, dist); let loose = (1.0 - 0.72 * rut) * (1.0 - smooth01(1.9, 3.3, a)); let big = stones(p, 0.105, 0.30 * loose + 0.20 * smooth01(0.5, 0.8, n3.x)); let small = stones(p + 3.7, 0.036, 0.62 * loose + 0.12); let tiny = stones(p + 9.1, 0.017, 0.6); let st = select(select(tiny, small, small.z > 0.02), big, big.z > 0.02); let far_ = select(select(1.0 - smooth01(5.0, 9.0, dist), 1.0 - smooth01(9.0, 18.0, dist), small.z > 0.02), 1.0, big.z > 0.02);
    let k = smoothstep(0.0, 0.10, st.z) * fade * far_ * smooth01(0.02, 0.35, on + 0.3 * middle); let tone = fract(st.w * 17.3); let rock = mix(mix(vec3f(0.155, 0.135, 0.115), vec3f(0.40, 0.355, 0.30), tone * tone), vec3f(0.30, 0.20, 0.15), step(0.86, fract(st.w * 5.1))) * mix(1.0, 0.62, damp); alb = mix(alb, rock * (0.72 + 0.36 * st.z), k); N = normalize(mix(N, normalize(vec3f(st.x, 0.75, st.y) + N0 * 0.35), k)); rough = mix(rough, 0.52, k); ao = mix(ao, 0.45 + 0.55 * st.z, k); }
  // where grass stands: dark below it near by, further off the meadow itself, with the waves the wind draws into it
  let grass = r.y; let g = bendAt(p); let l = length(g); let deep = smooth01(0.02, 0.5, grass); let far = smooth01(70.0, 170.0, dist); alb *= mix(1.0, 0.45, deep * (1.0 - far)); ao *= mix(1.0, 0.38, deep * (1.0 - far));
  let light = sunAt(v.p, N0, turn); var sun = F.sunCol.rgb * F.sun.w * light; let nl = saturate(dot(N, F.sun.xyz)); let shade_ = mix(1.0, exp(-grass * 2.6 / max(F.sun.y, 0.15) * 0.55), deep * (1.0 - far)); var col = alb / PI * sun * nl * shade_; var under = 1.0;
  for (var k = 0; k < 1; k++) { let q = p - F.cars[k].xy; let f = F.carDir[k].xy; let b = abs(vec2f(q.x * -f.y + q.y * f.x, dot(q, f))) - vec2f(0.72, 1.85); let d = length(max(b, vec2f(0.0))) + min(max(b.x, b.y), 0.0); under *= mix(0.24, 1.0, smooth01(-0.45, 0.62, d + max(0.0, F.cars[k].z - v.p.y - 0.1) * 0.6)); }
  let amb = hemi(N, open) * ao * under; col += alb * amb + ggx(N, V_, F.sun.xyz, max(rough, 0.35), vec3f(0.035)) * sun * 0.35 * shade_;
  if (far > 0.0 && deep > 0.0) { let M_ = meadow(p, g, l, V_, r, n1, n2, light, open); col = mix(col, M_, far * deep); }
  var o: Out; o.color = vec4f(col, saturate(dot(alb * amb, vec3f(0.33)) / (dot(col, vec3f(0.33)) + 1e-5)) * (1.0 - far)); o.move_ = moved(v.now, v.was); return o;
}
fn meadow(p: vec2f, g: vec2f, l: f32, V_: vec3f, r: vec4f, n1: vec4f, n2: vec4f, light: f32, open: f32) -> vec3f { // a meadow from far away
  let dry = saturate(r.w); let alb = mix(vec3f(0.095, 0.115, 0.038), vec3f(0.36, 0.285, 0.135), dry) * (0.8 + 0.4 * n2.x); let sun = F.sunCol.rgb * F.sun.w * light; let up = normalize(vec3f(g.x, 0.75, g.y)); let back = pow(saturate(dot(-V_, F.sun.xyz)), 2.5);
  let sheen = pow(saturate(dot(up, normalize(V_ + F.sun.xyz))), 6.0) * smooth01(0.15, 0.9, l); return alb / PI * sun * (0.32 + 0.45 * saturate(dot(up, F.sun.xyz)) + 0.9 * back) + alb * hemi(vec3f(0.0, 1.0, 0.0), open) * 0.8 + vec3f(0.55, 0.47, 0.34) / PI * sun * sheen * 0.55;
}
