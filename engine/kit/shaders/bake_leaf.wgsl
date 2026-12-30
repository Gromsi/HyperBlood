// bake_leaf.wgsl: twigs, ferns, grass and fallen leaves, worked out by the graphics card when the game opens. Built by materials/scripts/build.sh from materials/wgsl
// c: albedo as sRGB numbers, alpha (colour of the nearest leaf bled under it) · n: normal xy (0.5 flat, y up = towards smaller v), roughness, translucency (blade 0.9, vein 0.6, twig 0)
struct Bake { cell: vec4f }; // x: number of the cell or layer, y: pixels wide, z: pixels high, w: seed
@group(0) @binding(0) var<uniform> B: Bake;
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
struct Baked { @location(0) c: vec4f, @location(1) n: vec4f };
const PI = 3.14159265;
fn mixbits(a: u32) -> u32 { var h = a; h = (h ^ (h >> 16u)) * 0x7feb352du; h = (h ^ (h >> 15u)) * 0x846ca68bu; return h ^ (h >> 16u); }
fn h2(a: i32, b: i32) -> u32 { return mixbits(bitcast<u32>(a) * 0x9e3779b1u + mixbits(bitcast<u32>(b) * 0x85ebca77u + 0x5bd1e995u)); }
fn u4(h: u32) -> vec4f { let a = mixbits(h + 0x9e3779b9u); let b = mixbits(h + 0x3c6ef372u); return vec4f(f32(a & 0xffffu), f32(a >> 16u), f32(b & 0xffffu), f32(b >> 16u)) / 65536.0; }
fn rnd(a: i32, b: i32) -> vec4f { return u4(h2(a, b)); }
fn sm(a: f32, b: f32, x: f32) -> f32 { let t = saturate((x - a) / (b - a)); return t * t * (3.0 - 2.0 * t); }
fn wrapi(a: i32, n: i32) -> i32 { return ((a % n) + n) % n; }
// noise 0..1 that repeats after per cells
fn vnoise(p: vec2f, per: vec2i, s: i32) -> f32 {
  let i = vec2i(floor(p)); let f = p - floor(p); let u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); let x0 = wrapi(i.x, per.x); let x1 = wrapi(i.x + 1, per.x); let y0 = wrapi(i.y, per.y) + s * 7919; let y1 = wrapi(i.y + 1, per.y) + s * 7919;
  let g = vec4f(f32(h2(x0, y0) & 0xffffu), f32(h2(x1, y0) & 0xffffu), f32(h2(x0, y1) & 0xffffu), f32(h2(x1, y1) & 0xffffu)) / 65535.0; return mix(mix(g.x, g.y, u.x), mix(g.z, g.w, u.x), u.y);
}
fn fbm(p: vec2f, per: vec2i, oct: i32, s: i32) -> f32 { var a = 0.5; var r = 0.0; var q = p; var n = per; var w = 0.0; for (var k = 0; k < oct; k++) { r += a * vnoise(q, n, s + k); w += a; a *= 0.5; q *= 2.0; n *= 2; } return r / w; }
fn turn(p: vec2f, a: f32) -> vec2f { let c = cos(a); let s = sin(a); return vec2f(p.x * c + p.y * s, p.y * c - p.x * s); } // p seen from an axis turned by a
fn dirOf(a: f32) -> vec2f { return vec2f(cos(a), sin(a)); }

// ---------- the leaf. Along the midrib x from 0 (stalk) to 1 (tip), y to the side, everything in leaf lengths
const BEECH = 0; const HORNBEAM = 1; const OAK = 2; const NETTLE = 3;
struct Leaf { at: vec2f, ang: f32, len: f32, kind: i32, age: f32, wide: f32, bend: f32, fold: vec2f, lift: vec2f, r: vec4f }; // fold: width of the left and the right half as seen from above; lift: how far the whole blade is tilted
struct Look { c: vec3f, n: vec2f, rough: f32, thin: f32, d: f32, hole: f32 };
fn saw(x: f32) -> f32 { let f = fract(x); return select(f / 0.72, (1.0 - f) / 0.28, f > 0.72); }
fn outline(kind: i32, x: f32, ay: f32, r: f32) -> f32 { // half the width at x
  if (x <= 0.0 || x >= 1.0) { return 0.0; } let y = 1.0 - x;
  if (kind == BEECH) { return 0.90 * pow(x, 0.62) * pow(y, 0.80) * (1.0 - 0.30 * sm(0.80, 1.0, x)) + 0.0085 * sin((x * 7.4 + r) * 2.0 * PI) * sm(0.0, 0.15, x) * sm(0.0, 0.12, y); }
  if (kind == HORNBEAM) { return 0.69 * pow(x, 0.45) * pow(y, 0.78) * (1.0 - 0.25 * sm(0.80, 1.0, x)) + (0.021 * (saw(x * 10.5 + r) - 0.5) + 0.009 * (saw(x * 31.5) - 0.5)) * sm(0.0, 0.08, x) * sm(0.0, 0.10, y); }
  if (kind == NETTLE) { return 0.88 * pow(x, 0.42) * pow(y, 0.98) + 0.040 * (saw(x * 12.0 + r) - 0.45) * sm(0.02, 0.12, x) * sm(0.0, 0.2, y); }
  let e = 0.92 * pow(x, 0.86) * pow(y, 0.50); let l = 0.5 + 0.5 * cos((x - 0.20 * ay - 0.13 + 0.05 * (r - 0.5)) * 4.6 * 2.0 * PI); return e * (1.0 - 0.46 * pow(l, 2.0) * sm(0.02, 0.2, x) * (1.0 - 0.8 * sm(0.78, 0.95, x))) + 0.010 * sin(x * 47.0 + r * 9.0) * sm(0.1, 0.3, x) * sm(0.0, 0.1, y);
}
fn leafColour(kind: i32, age: f32, r: vec4f, e: f32, w: f32) -> vec3f { // e: 0 at the midrib, 1 at the edge; w: slow blotches 0..1
  var g = mix(vec3f(0.382, 0.440, 0.120), vec3f(0.500, 0.545, 0.165), r.x); g = mix(g, vec3f(0.440, 0.465, 0.205), r.y * 0.5); if (kind == HORNBEAM) { g *= vec3f(0.95, 0.97, 1.0); } if (kind == OAK) { g = mix(vec3f(0.290, 0.332, 0.115), vec3f(0.430, 0.465, 0.165), r.x * r.x); } if (kind == NETTLE) { g = mix(vec3f(0.390, 0.475, 0.200), vec3f(0.490, 0.570, 0.260), r.x); }
  let yellow = mix(vec3f(0.640, 0.520, 0.135), vec3f(0.760, 0.560, 0.150), r.z); let copper = mix(vec3f(0.520, 0.300, 0.125), vec3f(0.420, 0.225, 0.105), r.w); let t = age * 1.55 + e * 0.42 * saturate(age * 2.0) + (w - 0.5) * 0.75 * saturate(age * 2.5);
  var c = mix(g, mix(g, yellow, 0.55) * 1.04, sm(0.42, 0.75, t)); c = mix(c, yellow, sm(0.72, 1.15, t)); c = mix(c, copper, sm(1.25, 1.85, t + (r.w - 0.5) * 0.5)); return c;
}
fn leafAt(p: vec2f, L: Leaf, px: f32) -> Look { // px: size of one picture point in the units of p
  var o: Look; let q = turn(p - L.at, L.ang) / L.len; let x = q.x; var y = q.y - L.bend * (x * x - 0.35 * x); let s = select(-1.0, 1.0, y > 0.0); let ay = abs(y); let f = select(L.fold.y, L.fold.x, y > 0.0) * L.wide; let one = px / L.len;
  let cx = clamp(x, 0.0, 1.0); let hw = outline(L.kind, cx, ay / f, L.r.w) * f; let e2 = 0.02; let sl = (outline(L.kind, min(cx + e2, 1.0), ay / f, L.r.w) - outline(L.kind, max(cx - e2, 0.0), ay / f, L.r.w)) * f / (2.0 * e2);
  var d = (ay - hw) / sqrt(1.0 + sl * sl); if (x < 0.0) { d = max(length(vec2f(x, ay)), d); } if (x > 1.0) { d = length(vec2f(x - 1.0, ay)); } let e = saturate(ay / max(hw, 0.02));
  // the side veins leave the midrib at 45 degrees and bend up before the edge; left and right are half a step apart
  let many = select(select(7.0, 5.0, L.kind == OAK), 11.0, L.kind == HORNBEAM); let yy = ay / f; let k = (cx - yy * 0.86 - yy * yy * 0.55) * many + select(0.0, 0.5, s > 0.0) + L.r.y; let w = fract(k) - 0.5; let away = abs(abs(w) - 0.5) / many * 0.72; // distance to the nearest vein
  let vein = (1.0 - sm(0.0, max(0.011, one * 0.9), away)) * min(1.0, 0.011 / one * 1.3) * (1.0 - 0.5 * e); let rib = 1.0 - sm(0.0, max(0.017 * (1.2 - cx), one * 0.8), ay); let bulge = cos(w * 2.0 * PI);
  let slow = vnoise(vec2f(x, y) * 3.6 + L.r.xy * 40.0, vec2i(1024), 3) * 0.65 + vnoise(vec2f(x, y) * 9.0 + L.r.zw * 40.0, vec2i(1024), 4) * 0.35; let fine = vnoise(vec2f(x, y) * 34.0 + L.r.yz * 60.0, vec2i(4096), 5);
  var c = leafColour(L.kind, L.age, L.r, e, slow); let lightVein = mix(c * 1.16 + vec3f(0.04, 0.04, 0.02), c * 0.72, sm(0.75, 1.1, L.age)); c = mix(c, lightVein, max(vein * 0.55, rib * 0.70)); c *= 0.93 + 0.10 * bulge * 0.6 + 0.16 * (fine - 0.5) + 0.16 * (slow - 0.5);
  // brown specks, brown rim, holes
  let sp = vec2f(x, y) * 13.0 + L.r.wx * 90.0; let sr = rnd(i32(floor(sp.x)), i32(floor(sp.y)) + 991); let sd = length(fract(sp) - 0.25 - sr.xy * 0.5); let ss = 0.06 + 0.34 * sr.w * sr.w; let speck = step(0.965 - 0.10 * saturate(L.age) - 0.10 * step(0.82, L.r.z), sr.z) * (1.0 - sm(ss * 0.5, ss + 0.05, sd)); c = mix(c, vec3f(0.30, 0.20, 0.11), speck * 0.75); c = mix(c, vec3f(0.36, 0.23, 0.12), sm(0.80, 1.0, e + (slow - 0.5) * 0.5) * sm(0.25, 0.8, L.age) * step(0.35, L.r.y) * 0.8);
  let hp = vec2f(0.25 + 0.5 * L.r.x, (L.r.z - 0.5) * 0.30); let hd = length(vec2f(x, y) - hp) - 0.018 - 0.020 * L.r.y; o.hole = select(1.0, hd, L.r.w > 0.80);
  // the shape of the blade: two halves against each other, curl along the length, bulges between the veins
  let gone = acos(clamp(select(L.fold.y, L.fold.x, s > 0.0), 0.2, 1.0)); let up = select(-1.0, 1.0, L.r.z > 0.35); var nl = vec2f((cx - 0.45) * (L.r.x - 0.4) * 0.9, -s * up * sin(gone) * 0.75 + s * e * e * 0.35 * (L.r.y - 0.3)); let g = sin(w * 2.0 * PI) * 0.34 * (1.0 - e * 0.5) * saturate(0.09 / one / many * 3.0 - 0.2); nl += vec2f(1.0, -s * (0.86 + 1.1 * yy)) * g * 0.75; nl += vec2f(0.0, -s) * rib * 0.35; nl += vec2f(vnoise(vec2f(x, y) * 7.0 + L.r.xz * 30.0, vec2i(1024), 6) - 0.5, vnoise(vec2f(x, y) * 7.0 + L.r.yw * 30.0, vec2i(1024), 7) - 0.5) * 0.55;
  let m = dirOf(L.ang); let n = m * nl.x + vec2f(-m.y, m.x) * nl.y + L.lift; o.n = n / sqrt(1.0 + dot(n, n)); o.c = c; o.rough = mix(0.60, 0.74, fine) + 0.10 * saturate(L.age - 0.5) + 0.08 * vein; o.thin = (0.93 - 0.30 * vein - 0.45 * rib - 0.35 * speck) * (1.0 - 0.45 * sm(1.1, 1.5, L.age)); o.d = d * L.len; return o;
}
// ---------- what is painted so far at this point, from the back to the front
var<private> gC: vec3f; var<private> gN: vec2f; var<private> gR: f32; var<private> gT: f32; var<private> gA: f32; var<private> nD: f32; var<private> nC: vec3f; var<private> nT: f32; var<private> px: f32; var<private> cellNo: i32; var<private> gS: f32;
fn put(c: vec3f, n: vec2f, rough: f32, thin: f32, d: f32, cover: f32, soft: f32) { // d: distance to the edge, minus inside; soft: width of the shadow on what lies below
  if (d < nD) { nD = d; nC = c; nT = thin; } if (d > soft) { return; } let sh = 1.0 - gS * (1.0 - sm(0.0, soft, d)); gC *= sh; let a = saturate(0.5 - d / px) * cover; if (a <= 0.0) { return; }
  gC = gC * (1.0 - a) + c * a; gN = gN * (1.0 - a) + n * a; gR = gR * (1.0 - a) + rough * a; gT = gT * (1.0 - a) + thin * (1.0 - 0.38 * gA) * a; gA = gA + a * (1.0 - gA);
}
fn leaf(p: vec2f, L: Leaf) {
  let m = dirOf(L.ang); let c = L.at + m * L.len * 0.5; let far = length(p - c) - L.len * 0.56; if (far > 0.03) { if (far < nD) { nD = far; nC = leafColour(L.kind, L.age, L.r, 0.8, 0.5); nT = 0.9; } return; }
  let tip = c + m * L.len * 0.5; let b = max(abs(tip - 0.5), abs(c - 0.5) + L.len * 0.18); if (max(b.x, b.y) > 0.471) { return; } // nothing may touch the border
  let o = leafAt(p, L, px); var d = o.d; if (o.hole < 0.05) { d = max(d, -o.hole * L.len); } put(o.c, o.n, o.rough, o.thin, d, 1.0, 0.016);
}
// a twig: a zigzag line that bends. Point, direction and drawing
struct Twig { at: vec2f, ang: f32, len: f32, curve: f32, zig: f32, step_: f32, w0: f32, w1: f32, seed: i32 };
fn tri(z: f32) -> f32 { return 1.0 - 2.0 * abs(fract(z * 0.5) * 2.0 - 1.0); }
fn sideOff(T: Twig, x: f32) -> f32 { return T.curve * x * x / T.len + T.zig * tri(x / T.step_ - 0.6) * sm(0.0, T.step_, x); }
fn onTwig(T: Twig, x: f32) -> vec2f { let m = dirOf(T.ang); return T.at + m * x + vec2f(-m.y, m.x) * sideOff(T, x); }
fn headAt(T: Twig, x: f32) -> f32 { return T.ang + atan(2.0 * T.curve * x / T.len); }
fn wood(p: vec2f, T: Twig, c: vec3f) {
  let q = turn(p - T.at, T.ang); if (q.x < -0.01 || q.x > T.len + 0.01 || abs(q.y - T.curve * q.x * q.x / T.len) > 0.04) { return; } let x = clamp(q.x, 0.0, T.len); let e = 0.002; let sl = (sideOff(T, x + e) - sideOff(T, x - e)) / (2.0 * e); let off = (q.y - sideOff(T, x)) / sqrt(1.0 + sl * sl);
  let node = 1.0 + 0.45 * (1.0 - sm(0.0, 0.006, abs(fract(x / T.step_ - 0.6 + 0.5) - 0.5) * T.step_)); let w = mix(T.w0, T.w1, x / T.len) * node; let d = max(abs(off) - w, max(-q.x, q.x - T.len)); let cover = min(1.0, w * 2.0 / px); let t = clamp(off / w, -1.0, 1.0); let m = dirOf(T.ang + atan(sl)); let n = vec2f(-m.y, m.x) * t * 0.75;
  let r = vnoise(vec2f(x * 260.0, off * 500.0), vec2i(4096), T.seed & 15); put(c * (0.80 + 0.35 * r) * (1.0 - 0.25 * t * t), n, 0.86, 0.0, max(abs(off) - max(w, px * 0.5), max(-q.x, q.x - T.len)), cover, 0.008);
}
fn grow(p: vec2f, T: Twig, kind: i32, size: f32, age: f32, spread: f32, bark: vec3f, first: f32) { // a twig with its leaves, left and right in turns, one at the tip
  let q = turn(p - T.at, T.ang); let near = vec2f(clamp(q.x, 0.0, T.len), T.curve * clamp(q.x, 0.0, T.len) * clamp(q.x, 0.0, T.len) / T.len); let away = length(q - near) - size * 1.25; if (away > max(nD, 0.0)) { wood(p, T, bark); return; }
  let n = i32(floor((T.len - first) / T.step_ + 0.4)); for (var pass_ = 0; pass_ < 2; pass_++) { if (pass_ == 1) { wood(p, T, bark); }
    for (var j = 0; j <= n; j++) {
      let r = rnd(T.seed * 131 + j, cellNo * 17 + i32(B.cell.w)); if ((r.x < 0.55) != (pass_ == 0)) { continue; } let last = j == n; var x = min(first + (f32(j) + 0.0) * T.step_, T.len); if (last) { x = T.len; } let s = select(1.0, -1.0, (j & 1) == 0); let t = x / T.len; let q4 = rnd(T.seed * 131 + j + 7000, cellNo * 17 + i32(B.cell.w));
      let a = headAt(T, x) + select(s * mix(spread, spread * 0.62, t) + (r.y - 0.5) * 0.55, (r.y - 0.5) * 0.4, last); let len = size * mix(0.72, 1.12, q4.x) * select(mix(0.80 + 0.35 * sin(t * 2.6), 0.82, t * t), 0.92, last); let stalk = len * 0.085; let at = onTwig(T, x) + dirOf(a) * stalk * 0.8;
      var L: Leaf; L.at = at; L.ang = a; L.len = len; L.kind = kind; L.age = saturate(age + (q4.y - 0.5) * 0.55 * saturate(age * 3.0 + 0.25)) + select(0.0, 0.42, q4.w > 0.93); L.wide = mix(0.92, 1.12, q4.z); L.bend = (r.z - 0.5) * 0.30; let f = r.w; L.fold = vec2f(mix(0.70, 1.0, fract(f * 7.13)), mix(0.70, 1.0, fract(f * 13.7))); L.lift = (vec2f(fract(f * 31.7), fract(f * 53.3)) - 0.5) * 0.62; L.r = rnd(T.seed * 131 + j + 14000, cellNo * 17 + i32(B.cell.w));
      let st = turn(p - onTwig(T, x), a); if (abs(st.y) < 0.006 && st.x > -0.004 && st.x < len * 0.12) { put(bark * 1.15 + vec3f(0.02, 0.05, 0.0), vec2f(0.0), 0.8, 0.15, max(abs(st.y) - max(0.0011, px * 0.5), st.x - len * 0.12), min(1.0, 0.0022 / px), 0.004); }
      leaf(p, L);
    }
  }
}
fn twigCell(p: vec2f, kind: i32, plan: i32, size: f32, age: f32, bark: vec3f) { // a branched twig that starts in the middle of the lower edge
  var M: Twig; M.at = vec2f(0.5, 0.026); M.ang = PI * 0.5; M.len = 0.84; M.curve = 0.05; M.zig = 0.007; M.step_ = 0.066; M.w0 = 0.0052; M.w1 = 0.0014; M.seed = 3 + plan * 50; var arms = 10; var long = 0.47; var lean = 1.05; var from_ = 0.13; var one = 0.0; var bare = 0.44;
  if (plan == 1) { arms = 11; long = 0.31; lean = 0.88; M.curve = -0.07; M.len = 0.87; } if (plan == 2) { arms = 10; long = 0.46; M.ang = PI * 0.5 + 0.42; M.curve = -0.42; M.len = 0.84; one = 0.40; lean = 0.90; } if (plan == 3) { arms = 8; long = 0.36; M.ang = PI * 0.5 - 0.36; M.curve = 0.10; M.len = 0.80; from_ = 0.24; lean = 0.92; }
  if (plan == 4) { arms = 6; long = 0.36; M.len = 0.76; from_ = 0.26; M.w0 = 0.0068; lean = 1.05; bare = 0.50; M.step_ = 0.085; }
  let sd = cellNo * 1000 + i32(B.cell.w) * 77;
  if (plan == 3) { var F = M; F.at = onTwig(M, 0.16); F.ang = PI * 0.5 + 0.62; F.len = 0.68; F.curve = -0.15; F.w0 = 0.0040; F.seed = 777; for (var i = 0; i < 6; i++) { let r = rnd(sd + 400 + i, 5); let x = 0.10 + 0.46 * (f32(i) + r.x * 0.5) / 6.0; let s = select(1.0, -1.0, (i & 1) == 0); var T: Twig; T.at = onTwig(F, x); T.ang = headAt(F, x) + s * (0.85 + 0.25 * (r.y - 0.5)); T.len = 0.24 * (1.0 - 0.55 * x / F.len) * mix(0.8, 1.2, r.z); T.curve = -s * 0.10; T.zig = 0.005; T.step_ = 0.056; T.w0 = 0.0026; T.w1 = 0.0012; T.seed = 200 + i; grow(p, T, kind, size, age, 0.95, bark, 0.045); } grow(p, F, kind, size, age, 0.92, bark, 0.30); }
  for (var i = 0; i < arms; i++) {
    let r = rnd(sd + i, 3); let u = (f32(i) + 0.15 + r.x * 0.6) / f32(arms); let x = M.len * mix(from_, 0.90, u); let s = select(1.0, -1.0, (i & 1) == 0); let shape = mix(0.70, 1.0, sm(0.0, 0.25, u)) * (1.0 - 0.62 * sm(0.30, 1.0, u)); var T: Twig; T.at = onTwig(M, x); T.ang = headAt(M, x) + s * (lean + (r.y - 0.5) * 0.28 - 0.20 * u);
    T.len = max(0.10, long * shape * mix(0.82, 1.14, r.z) * (1.0 - one * step(s, 0.0) * 0.9)); T.curve = -s * mix(0.03, 0.22, r.w); T.zig = 0.0055; T.step_ = select(0.062, 0.085, plan == 4); T.w0 = 0.0026; T.w1 = 0.0011; T.seed = 20 + i; grow(p, T, kind, size, age, 1.0, bark, 0.052);
  }
  grow(p, M, kind, size, age, 0.95, bark, bare);
}
// ---------- pine: shoots set with pairs of long needles
fn seg(p: vec2f, a: vec2f, b: vec2f) -> vec2f { let d = b - a; let t = saturate(dot(p - a, d) / dot(d, d)); return vec2f(length(p - a - d * t), t); }
fn needles(p: vec2f, T: Twig, long: f32) {
  let q = turn(p - T.at, T.ang); let c = T.curve / T.len; let xx = clamp(q.x, 0.0, T.len); let away = length(vec2f(q.x - xx, q.y - c * xx * xx)) - long * 1.05; if (away > 0.0) { if (away < nD) { nD = away; nC = vec3f(0.30, 0.35, 0.22); nT = 0.35; } return; }
  let den = 105.0; for (var lay = 0; lay < 3; lay++) { if (lay == 2) { wood(p, T, vec3f(0.42, 0.29, 0.19)); } for (var s = -1.0; s < 2.0; s += 2.0) {
    let y = (q.y - c * q.x * q.x) * s; let open = 0.70; let guess = (q.x - max(y, 0.0) / tan(open) * 0.8) * den; let k0 = i32(floor(guess)); for (var j = -9; j <= 9; j++) {
      let k = k0 + j; let x = (f32(k) + 0.5) / den; if (x < 0.02 || x > T.len) { continue; } let r = rnd(k * 6 + lay * 2 + i32(s), T.seed + cellNo * 100 + i32(B.cell.w)); let end = sm(T.len - 0.07, T.len, x); let a = headAt(T, x) + s * (mix(0.80, 0.20, end) + (r.x - 0.5) * 0.66); let l = long * mix(0.72, 1.05, r.y); let o = onTwig(T, x); let m = dirOf(a); let e = o + m * l + vec2f(-m.y, m.x) * (r.z - 0.5) * l * 0.10;
      let h = seg(p, o, e); let w = 0.00125 * (1.0 - 0.6 * h.y * h.y); let g = mix(vec3f(0.315, 0.370, 0.200), vec3f(0.520, 0.565, 0.375), r.w) * (0.80 + 0.12 * f32(lay)) * mix(0.82, 1.10, h.y); if (max(abs(e.x - 0.5), abs(e.y - 0.5)) < 0.474) { put(g, vec2f(-m.y, m.x) * (r.z - 0.5) * 0.9, 0.52, 0.32, h.x - max(w, px * 0.5), min(1.0, w * 2.0 / px), 0.005); }
    } } }
}
fn pineCell(p: vec2f) {
  var M: Twig; M.at = vec2f(0.5, 0.026); M.ang = PI * 0.5; M.len = 0.80; M.curve = 0.03; M.zig = 0.0; M.step_ = 0.05; M.w0 = 0.0115; M.w1 = 0.0050; M.seed = 5; wood(p, M, vec3f(0.42, 0.30, 0.21));
  for (var i = 0; i < 8; i++) { let r = rnd(i, 71 + i32(B.cell.w)); let u = (f32(i) + 0.3 * r.x) / 8.0; let x = mix(0.12, 0.70, u); let s = select(1.0, -1.0, (i & 1) == 0); var T: Twig; T.at = onTwig(M, x); T.ang = PI * 0.5 + s * (1.22 - 0.50 * u + 0.2 * (r.y - 0.5)); T.len = mix(0.40, 0.17, u) * mix(0.88, 1.10, r.z); T.curve = -s * 0.24; T.zig = 0.0; T.step_ = 0.03; T.w0 = 0.0052; T.w1 = 0.0036; T.seed = 30 + i; needles(p, T, 0.088); }
  var E = M; E.at = onTwig(M, 0.34); E.ang = headAt(M, 0.34); E.len = 0.48; E.curve = 0.01; E.w0 = 0.0065; E.seed = 90; needles(p, E, 0.088);
}
// ---------- fern: a frond of pinnae, each cut into pinnules
fn fern(p: vec2f, bent: f32, wide: f32, pairs: f32, age: f32, tri_: f32) {
  let at = vec2f(0.5 - bent * 0.10, 0.026); let q0 = p - at; let len = 0.935; var x = q0.y; var y = q0.x; if (bent != 0.0) { let R = 1.0 / (bent * 1.15); let c = q0 - vec2f(R, 0.0); y = R - length(c) * sign(R); x = atan2(q0.y, abs(c.x)) * abs(R); } // straight, or on a circle
  let t = x / len; let s = select(-1.0, 1.0, y > 0.0); let ay = abs(y); let bare = mix(0.12, 0.20, tri_); let dx = (len - bare) / pairs; let beta = mix(1.40, 1.22, tri_);
  // the rachis
  let rw = mix(0.0052, 0.0010, saturate(t)); let rd = max(ay - max(rw, px * 0.5), max(-x, x - len)); let rc = vec3f(0.40, 0.44, 0.20);
  for (var j = 3; j >= -2; j--) {
    let k = floor((x - ay / tan(beta) - bare) / dx + 0.5) + f32(j); if (k < 0.0 || k >= pairs - 0.5) { continue; } let r = rnd(i32(k) * 2 + i32(s > 0.0), cellNo * 31 + i32(B.cell.w)); let u = (k + 0.5) / pairs; let prof = mix(sm(-0.25, 0.32, u) * pow(1.0 - u, 0.72) * 1.18, pow(1.0 - u, 0.86) * 0.98, tri_); let l = wide * prof * mix(0.93, 1.05, r.x) + 0.004;
    let b = beta + (r.y - 0.5) * 0.20 - 0.34 * u; let x0 = bare + (k + 0.5 + s * 0.22) * dx; let v = vec2f(x - x0, ay); let cb = cos(b); let sb = sin(b); var a = (v.x * cb + v.y * sb) / l; var w = (v.y * cb - v.x * sb) / l; w += 0.16 * a * a * (0.6 + 0.8 * r.z); // tips turn up; w > 0 is the outer side
    if (a < -0.1 || a > 1.12 || abs(w) > 0.45) { let d = max(max(-a, a - 1.0), abs(w) - 0.3) * l; if (d < nD) { nD = d; nC = vec3f(0.33, 0.42, 0.15); nT = 0.85; } continue; }
    let n = max(5.0, l / mix(0.0125, 0.0200, tri_)); let sw = select(1.0, -1.0, w > 0.0); let aw = abs(w); let lob = min(dx / l * mix(0.60, 0.68, tri_), 0.34) * pow(saturate(1.0 - a), 0.88) * sm(-0.06, 0.03, a) * (0.9 + 0.2 * r.w); var best = 1e3; var shade = 0.0; var ridge = 0.0;
    for (var i = -1; i <= 1; i++) { let m = floor(a * n - aw * n * 0.42 + 0.5) + f32(i); if (m < 0.0 || m > n) { continue; } let c = (m + 0.25) / n; let al = (a - c - aw * 0.42) * 0.92; let out_ = aw / max(lob, 1e-3); let hw = 0.50 / n * pow(max(1.0 - pow(saturate(out_), 2.2), 0.0), 0.6) * (1.0 + 0.16 * cos(out_ * 19.0)); var d = abs(al) - hw; if (out_ > 1.0) { d = max(d, aw - lob); } if (d < best) { best = d; shade = m; ridge = abs(al) * n; } }
    let d = max(best, a - 1.0) * l; let rr = rnd(i32(shade) + 40, i32(k) * 4 + i32(s)); let age2 = saturate(age + (r.w - 0.62) * 0.5) * sm(0.35, 1.0, a) ; var g = mix(vec3f(0.375, 0.465, 0.150), vec3f(0.480, 0.565, 0.215), r.z * 0.6 + rr.x * 0.4); g = mix(g, vec3f(0.66, 0.54, 0.16), sm(0.25, 0.7, age2 + 0.15 * (rr.y - 0.5))); g = mix(g, vec3f(0.42, 0.25, 0.12), sm(0.72, 1.0, age2 + 0.2 * (rr.z - 0.5)));
    let vein = 1.0 - sm(0.0, 0.16, ridge); g *= 0.90 + 0.16 * vein + 0.12 * (rr.w - 0.5); let ax = vec2f(sb * s, cb); let ny = (rr.y - 0.5) * 0.5 + sw * 0.35 * (aw / max(lob, 1e-3) - 0.3); put(g, vec2f(-ax.y * s, ax.x * s) * ny + ax * (0.55 * (ridge - 0.25) + (r.x - 0.5) * 0.5), 0.68, 0.88 - 0.25 * vein, d, 1.0, 0.007);
    let mid = max(aw * l - max(0.0011 * (1.2 - a), px * 0.5), max(-a, a - 0.96) * l); put(rc * 0.95, vec2f(0.0), 0.7, 0.3, mid, min(1.0, 0.0022 * (1.2 - a) / px), 0.0015);
  } put(rc * (0.85 + 0.3 * vnoise(vec2f(x * 200.0, y * 900.0), vec2i(4096), 2)), vec2f(clamp(y / rw, -1.0, 1.0) * 0.7, 0.0), 0.62, 0.08, rd, min(1.0, rw * 2.0 / px), 0.005);
}
// ---------- grass: thin blades that bow over
fn blade(p: vec2f, a: vec2f, c: vec2f, b: vec2f) -> vec3f { // distance to the curve a c b, place on it, side
  let lo = min(a, min(b, c)) - 0.02; let hi = max(a, max(b, c)) + 0.02; if (any(p < lo) || any(p > hi)) { return vec3f(max(max(lo.x - p.x, p.x - hi.x), max(lo.y - p.y, p.y - hi.y)) + 0.02, 0.5, 1.0); }
  var best = 1e9; var t = 0.0; var at = a; var side = 1.0; for (var i = 1; i <= 11; i++) { let u = f32(i) / 11.0; let q = mix(mix(a, c, u), mix(c, b, u), u); let d = q - at; let w = p - at; let h = saturate(dot(w, d) / max(dot(d, d), 1e-9)); let e = w - d * h; let l = dot(e, e); if (l < best) { best = l; t = u - (1.0 - h) / 11.0; side = sign(d.x * w.y - d.y * w.x); } at = q; }
  return vec3f(sqrt(best), t, side);
}
fn tuft(p: vec2f, many: i32, green: vec3f, green2: vec3f, dry: f32, wide: f32, heads: i32, low: f32) {
  for (var i = 0; i < many; i++) {
    let r = rnd(i + 300, cellNo * 13 + i32(B.cell.w)); let q = rnd(i + 900, cellNo * 13 + i32(B.cell.w)); let u = f32(i) / f32(many); let head = i >= many - heads; let side = (r.x - 0.5) * 2.0; let a = vec2f(0.5 + side * 0.036 + (r.y - 0.5) * 0.03, 0.026 + 0.012 * r.z); var reach = clamp(side * 0.62 + (tan((r.w - 0.5) * 2.2)) * 0.30, -1.0, 1.0) * mix(0.26, 0.47, q.y); var high = mix(low, 0.94, pow(q.x, 0.75)) * mix(1.0, 0.70, side * side); if (head) { reach = side * 0.22; high = mix(0.80, 0.93, q.x); }
    let bow = saturate(q.y * 1.10) * select(1.0, 0.25, head); var b = vec2f(clamp(0.5 + reach * (1.0 + 0.35 * bow), 0.035, 0.965), max(high * (1.0 - bow * 0.62), 0.05)); let c = vec2f(a.x + (b.x - a.x) * mix(0.18, 0.50, q.z), min(high * mix(0.80, 1.08, q.w), 0.962)); let k = blade(p, a, c, b); let t = k.y; let w = wide * mix(0.70, 1.25, r.z) * pow(max(1.0 - t, 0.0), 0.55) * (0.65 + 0.35 * sm(0.0, 0.25, t)) * select(1.0, 0.45, head) + 0.0002;
    let cross_ = clamp(k.x / w, 0.0, 1.0) * k.z; let tone_ = rnd(i + 1500, cellNo * 13); var g = mix(green, green2, tone_.x); g = mix(g, vec3f(0.62, 0.53, 0.30), sm(0.55, 1.0, tone_.y * 0.8 + dry + 0.45 * t * tone_.z)); g = mix(g * vec3f(0.95, 0.80, 0.62), g, sm(0.0, 0.14, t)); g *= 0.80 + 0.28 * sm(0.0, 0.5, t) + 0.10 * (tone_.w - 0.5); let fold = 1.0 - sm(0.0, 0.35, abs(cross_)); g *= 1.0 - 0.14 * fold + 0.10 * cross_; g *= 0.95 + 0.12 * vnoise(vec2f(t * 60.0, cross_ * 2.5 + f32(i) * 7.0), vec2i(4096), 8);
    let dir = normalize(mix(c - a, b - c, t) + vec2f(1e-4)); put(g, vec2f(-dir.y, dir.x) * (cross_ * 0.45 + 0.22 * k.z) + vec2f((tone_.x - 0.5) * 0.4, 0.15), 0.58, mix(0.55, 0.82, t) * (1.0 - 0.3 * fold), k.x - max(w, px * 0.5), min(1.0, w * 2.0 / px), 0.007);
    if (head && length(p - b) < 0.24) { let hc = vec3f(0.60, 0.49, 0.31); for (var j = 0; j < 22; j++) { let e = rnd(i * 40 + j, 77 + cellNo); let v = 0.74 + 0.26 * f32(j) / 22.0; let o = mix(mix(a, c, v), mix(c, b, v), v); let sd = select(1.0, -1.0, (j & 1) == 0); let an = atan2(b.y - c.y, b.x - c.x) + sd * mix(0.85, 0.30, f32(j) / 22.0) + (e.w - 0.5) * 0.5; let l = 0.20 * (1.05 - v) * mix(0.4, 1.1, e.x) + 0.005; let z = o + dirOf(an) * l; let s1 = seg(p, o, z); put(hc, vec2f(0.0), 0.8, 0.4, s1.x - px * 0.5, 0.45, 0.002); let g2 = turn(p - z, an); put(hc * mix(0.8, 1.2, e.y), g2 * 60.0, 0.8, 0.4, (length(g2 * vec2f(0.36, 1.0)) - 0.0021), 1.0, 0.003); let z3 = turn(p - mix(o, z, 0.55) - 0.004 * dirOf(an + 1.57 * sd), an + 0.3 * sd); put(hc * mix(0.8, 1.2, e.z), z3 * 60.0, 0.8, 0.4, (length(z3 * vec2f(0.36, 1.0)) - 0.0020), 1.0, 0.003); } }
  }
}
fn nettle(p: vec2f) {
  var M: Twig; M.at = vec2f(0.5, 0.026); M.ang = PI * 0.5; M.len = 0.90; M.curve = 0.02; M.zig = 0.0; M.step_ = 0.13; M.w0 = 0.0085; M.w1 = 0.0040; M.seed = 9; let green = vec3f(0.40, 0.47, 0.24); wood(p, M, green);
  for (var j = 0; j < 8; j++) { let u = f32(j) / 7.0; let x = mix(0.14, 0.885, pow(u, 0.86)); let size = mix(0.250, 0.075, u * u) * select(1.0, 0.8, j == 0); let turned = (j & 1) == 1; for (var s = -1.0; s < 2.0; s += 2.0) { let r = rnd(j * 2 + i32(s > 0.0) + 50, 9 + i32(B.cell.w)); let o = onTwig(M, x); let out_ = select(1.0, 0.38, turned); let a0 = PI * 0.5 - s * mix(0.95, 0.55, u); let stalk = size * 0.34 * out_ + 0.008; let e = o + dirOf(a0) * stalk; let h = seg(p, o, e); put(green * 0.95, vec2f(0.0), 0.7, 0.2, h.x - 0.0024, 1.0, 0.004);
    var L: Leaf; L.at = e; L.ang = select(PI * 0.5 - s * mix(2.35, 1.10, u) + (r.x - 0.5) * 0.55, PI * 0.5 - s * mix(2.85, 1.5, u) + (r.x - 0.5) * 0.45, turned); L.len = size * mix(0.88, 1.1, r.y); L.kind = NETTLE; L.age = select(0.0, 0.30, j < 2) * r.z; L.wide = 0.88 * select(1.0, 0.66, turned) * mix(0.88, 1.08, r.z); L.bend = -s * 0.42; L.fold = vec2f(mix(0.7, 1.0, r.w), mix(0.7, 1.0, fract(r.w * 9.0))); L.lift = vec2f(s * 0.25, -0.1) + (r.xy - 0.5) * 0.3; L.r = rnd(j * 2 + i32(s > 0.0) + 90, 11); leaf(p, L); } }
}
fn shoot(p: vec2f) { // a young beech: an upright stem with a few thin arms
  var M: Twig; M.at = vec2f(0.5, 0.026); M.ang = PI * 0.5 + 0.05; M.len = 0.86; M.curve = -0.05; M.zig = 0.010; M.step_ = 0.105; M.w0 = 0.0085; M.w1 = 0.0020; M.seed = 4; let bark = vec3f(0.38, 0.31, 0.23);
  for (var i = 0; i < 6; i++) { let r = rnd(i + 20, 401 + i32(B.cell.w)); let u = (f32(i) + r.x * 0.4) / 6.0; let x = mix(0.18, 0.66, u); let s = select(1.0, -1.0, (i & 1) == 0); var T: Twig; T.at = onTwig(M, x); T.ang = headAt(M, x) + s * (1.0 - 0.3 * u); T.len = mix(0.30, 0.15, u) * mix(0.9, 1.15, r.z); T.curve = -s * 0.12; T.zig = 0.007; T.step_ = 0.082; T.w0 = 0.0034; T.w1 = 0.0015; T.seed = 60 + i; grow(p, T, BEECH, 0.142, 0.10, 0.92, bark, 0.055); }
  grow(p, M, BEECH, 0.142, 0.10, 0.90, bark, 0.30);
}
fn fallen(p: vec2f) { for (var i = 0; i < 8; i++) { let r = rnd(i + 5, 601 + i32(B.cell.w)); let q = rnd(i + 25, 601 + i32(B.cell.w)); let g = array<vec2f, 8>(vec2f(0.19, 0.80), vec2f(0.52, 0.84), vec2f(0.82, 0.78), vec2f(0.17, 0.49), vec2f(0.51, 0.50), vec2f(0.83, 0.46), vec2f(0.32, 0.18), vec2f(0.70, 0.17))[i]; let a = r.x * 2.0 * PI; let l = mix(0.27, 0.325, r.y); var L: Leaf; L.at = g - dirOf(a) * l * 0.5; L.ang = a; L.len = l; L.kind = BEECH; L.age = array<f32, 8>(1.0, 0.62, 0.92, 1.05, 0.30, 0.70, 0.98, 0.85)[i]; L.wide = mix(0.88, 1.08, r.z); L.bend = (r.w - 0.5) * 0.45; L.fold = vec2f(mix(0.62, 1.0, q.x), mix(0.62, 1.0, q.y)); L.lift = (q.zw - 0.5) * 0.5; L.r = rnd(i + 45, 601); let st = turn(p - L.at, a); put(vec3f(0.36, 0.25, 0.15), vec2f(0.0), 0.8, 0.1, max(abs(st.y - 0.25 * L.bend * st.x) - 0.0024, max(st.x - 0.01, -st.x - l * 0.16)), 1.0, 0.003); leaf(p, L); } }
@fragment fn fs(v: V) -> Baked {
  px = 1.0 / B.cell.y; cellNo = i32(B.cell.x + 0.5); gC = vec3f(0.0); gN = vec2f(0.0); gR = 0.0; gT = 0.0; gA = 0.0; nD = 1e3; nC = vec3f(0.35, 0.40, 0.15); nT = 0.9; gS = select(0.30, 0.13, cellNo == 7 || (cellNo > 11 && cellNo < 15)); let p = vec2f(v.uv.x, 1.0 - v.uv.y); let bark = vec3f(0.375, 0.305, 0.235);
  switch (cellNo) {
    case 0, 1, 2, 3: { twigCell(p, BEECH, cellNo, 0.106, array<f32, 4>(0.05, 0.0, 0.10, 0.02)[cellNo], bark); }
    case 4: { twigCell(p, HORNBEAM, 0, 0.108, 0.03, bark * vec3f(0.95, 0.95, 0.95)); }
    case 5: { twigCell(p, OAK, 4, 0.158, 0.16, vec3f(0.35, 0.31, 0.26)); }
    case 6: { twigCell(p, BEECH, 3, 0.108, 0.62, bark); }
    case 7: { pineCell(p); }
    case 8: { fern(p, 0.0, 0.245, 21.0, 0.10, 0.0); }
    case 9: { fern(p, 0.70, 0.430, 11.0, 0.50, 1.0); }
    case 10: { nettle(p); }
    case 11: { shoot(p); }
    case 12: { tuft(p, 84, vec3f(0.330, 0.420, 0.105), vec3f(0.480, 0.560, 0.175), 0.0, 0.0035, 0, 0.30); }
    case 13: { tuft(p, 46, vec3f(0.400, 0.460, 0.140), vec3f(0.540, 0.560, 0.215), 0.18, 0.0033, 2, 0.34); }
    case 14: { tuft(p, 58, vec3f(0.620, 0.505, 0.310), vec3f(0.760, 0.650, 0.450), 0.0, 0.0030, 3, 0.30); }
    default: { fallen(p); }
  }
  var o: Baked; let a = gA; o.c = vec4f(saturate(gC + nC * (1.0 - a)), a); o.n = vec4f(gN * 0.5 + 0.5, gR + 0.7 * (1.0 - a), gT + nT * (1.0 - a)); return o;
}
