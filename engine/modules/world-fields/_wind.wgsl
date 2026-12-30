// ---------- the wind everything shares. Needs from the game: group 0 with `wrapSmp` (repeating, linear) and the functions noise2, smooth01
struct Mover { at: vec4f, ahead: vec4f, half_: vec4f, vel: vec4f }; // middle xyz + how strong; ahead xz, dust a second, spin of the wheels; half length, height, width, height of the middle over the ground; speed xyz, -
struct WindU {
  flow: vec4f,  // the mean wind 10 m up: xz in metres a second, its speed, how gusty 0..1
  mid: vec4f,   // middle of the near air xz, middle one picture ago xz
  cell: vec4f,  // near air: cells a side, metres of a cell, metres of a layer, how far the far map reaches (metres)
  way: vec4f,   // how far the gusts have travelled xz, seconds of this picture, time
  how: vec4f,   // first picture 1, seconds until a wake has died down, seconds until dust has gone, number of movers
  movers: array<Mover, 6>,
};
@group(0) @binding(9) var<uniform> W: WindU;
@group(0) @binding(10) var airMap: texture_2d_array<f32>;  // near air, 8 layers: speed xyz in metres a second, dust
@group(0) @binding(11) var gustMap: texture_2d<f32>;       // far: wind 10 m up xz, how rough, -
@group(0) @binding(12) var bendMap: texture_2d<f32>;       // grass: how far it leans xz (radians), how fast it moves xz
@group(0) @binding(13) var swayMap: texture_2d<f32>;       // trees: the same, slow
const LAYERS = 8.0;
/// how much slower the wind is near the ground (h: metres above it)
fn windRise(h: f32) -> f32 { return clamp(log(max(h, 0.06) / 0.03) * 0.17213, 0.0, 1.25); }
fn gustAt(p: vec2f) -> vec4f { return textureSampleLevel(gustMap, wrapSmp, p / W.cell.w, 0.0); }
/// 1 in the middle of the near air, 0 where only the far map knows the wind
fn airHere(p: vec2f, h: f32) -> f32 { let e = max(abs(p.x - W.mid.x), abs(p.y - W.mid.y)) / (W.cell.x * W.cell.y * 0.5); return (1.0 - smooth01(0.8, 0.94, e)) * (1.0 - smooth01(LAYERS - 2.0, LAYERS - 0.3, h / W.cell.z)); }
fn airAt(p: vec2f, h: f32) -> vec4f {
  let k = clamp(h / W.cell.z - 0.5, 0.0, LAYERS - 1.001); let i = i32(k); let uv = p / (W.cell.x * W.cell.y);
  return mix(textureSampleLevel(airMap, wrapSmp, uv, i, 0.0), textureSampleLevel(airMap, wrapSmp, uv, i + 1, 0.0), k - f32(i));
}
/// the wind at a place: xyz metres a second, w how rough it is there. h: metres above the ground
fn windAt(p: vec2f, h: f32) -> vec4f {
  let g = gustAt(p); let r = windRise(h); let far = vec4f(g.x * r, 0.0, g.y * r, g.z); let k = airHere(p, h); if (k <= 0.0) { return far; }
  let a = airAt(p, h); return mix(far, vec4f(a.xyz, g.z + 0.35 * length(a.xyz - far.xyz)), k);
}
/// dust in the air, 0 outside the near air
fn dustAt(p: vec2f, h: f32) -> f32 { let k = airHere(p, h); if (k <= 0.0) { return 0.0; } return airAt(p, h).w * k; }
/// how grass leans here: xz in radians
fn bendAt(p: vec2f) -> vec2f {
  let e = max(abs(p.x - W.mid.x), abs(p.y - W.mid.y)) / (W.cell.x * W.cell.y * 0.5); let g = gustAt(p).xy; let far = leanOf(g * windRise(0.5));
  let k = 1.0 - smooth01(0.86, 0.96, e); if (k <= 0.0) { return far; } return mix(far, textureSampleLevel(bendMap, wrapSmp, p / (W.cell.x * W.cell.y), 0.0).xy, k);
}
/// the same one picture ago, from the speed that stands beside it
fn bendBefore(p: vec2f, now: vec2f) -> vec2f { let e = max(abs(p.x - W.mid.x), abs(p.y - W.mid.y)) / (W.cell.x * W.cell.y * 0.5); let k = 1.0 - smooth01(0.86, 0.96, e); if (k <= 0.0) { return now; } return now - textureSampleLevel(bendMap, wrapSmp, p / (W.cell.x * W.cell.y), 0.0).zw * W.way.z * k; }
/// how far a wind bends grass when it blows for a while
fn leanOf(v: vec2f) -> vec2f { let s = length(v); return v / max(s, 1e-3) * 1.32 * (1.0 - exp(-pow(s * 0.27, 1.5))); }
fn swayAt(p: vec2f) -> vec2f { let n = vec2f(textureDimensions(swayMap)); let t = vec2i(floor(fract(p / W.cell.w) * n)); return textureLoad(swayMap, t, 0).xy; }
fn swayBefore(p: vec2f) -> vec2f { let n = vec2f(textureDimensions(swayMap)); let s = textureLoad(swayMap, vec2i(floor(fract(p / W.cell.w) * n)), 0); return s.xy - s.zw * W.way.z; }
/// a field of noise in space with its slope: xyz slope, w value
fn noiseSlope(p: vec3f) -> vec4f {
  let i = vec3i(floor(p)); let f = p - floor(p); let u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); let d = 30.0 * f * f * (f * (f - 2.0) + 1.0); var c: array<f32, 8>;
  for (var k = 0; k < 8; k++) { let q = i + vec3i(k & 1, (k >> 1u) & 1, k >> 2u); c[k] = f32(hash2(q.x + q.y * 1619, q.z + q.y * 31337) >> 8u) / 8388608.0 - 1.0; }
  let x0 = c[0]; let x1 = c[1] - c[0]; let x2 = c[2] - c[0]; let x3 = c[4] - c[0]; let x4 = c[0] - c[1] - c[2] + c[3]; let x5 = c[0] - c[2] - c[4] + c[6]; let x6 = c[0] - c[1] - c[4] + c[5]; let x7 = c[1] + c[2] + c[4] + c[7] - c[0] - c[3] - c[5] - c[6];
  return vec4f(d.x * (x1 + x4 * u.y + x6 * u.z + x7 * u.y * u.z), d.y * (x2 + x4 * u.x + x5 * u.z + x7 * u.x * u.z), d.z * (x3 + x5 * u.y + x6 * u.x + x7 * u.x * u.y), x0 + x1 * u.x + x2 * u.y + x3 * u.z + x4 * u.x * u.y + x5 * u.y * u.z + x6 * u.z * u.x + x7 * u.x * u.y * u.z);
}
/// swirls that neither gather nor scatter anything (the cross product of two slopes has no sources): for leaves, flakes and sparks. About 1 in size
fn swirl(p: vec3f, t: f32) -> vec3f { return cross(noiseSlope(p + vec3f(0.0, t * 0.35, 0.0)).xyz, noiseSlope(p.zxy * 0.9 + vec3f(17.3, -t * 0.28, 5.1)).xyz) * 0.55; }
