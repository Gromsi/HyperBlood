struct Frame {
  vp: mat4x4f, vpNow: mat4x4f, vpWas: mat4x4f, inv: mat4x4f,
  eye: vec4f,      // xyz, time
  sun: vec4f,      // towards the sun, strength
  sunCol: vec4f,   // rgb, wetness 0..1
  skyUp: vec4f, skyLow: vec4f,   // light of the open sky from above and from the side
  air: vec4f,      // density at the ground, falling with height, height of the ground, forward scattering
  sh0: mat4x4f, sh1: mat4x4f, sh2: mat4x4f,
  size: vec4f,     // drawn dots, and one over them
  jit: vec4f,      // jitter in clip space, number of the picture, seconds
  cars: array<vec4f, 4>, carDir: array<vec4f, 4>,  // place xz, height; ahead xz, speed
  misc: vec4f,     // exposure, first ring's cell, how fine 0..1, -
  mid: vec4f,      // middle of the rings xz, one over the sharp distance, shutter
  look: vec4f,     // sharpness, light in the blacks, contrast, colour
  look2: vec4f,    // how bright the middle of the picture is wanted, warmth of the lights, coolness of the shade, grain
};
@group(0) @binding(0) var<uniform> F: Frame;
@group(0) @binding(1) var shadowMap: texture_depth_2d_array;
@group(0) @binding(2) var shadowSmp: sampler_comparison;
@group(0) @binding(3) var wrapSmp: sampler;
@group(0) @binding(4) var edgeSmp: sampler;
@group(0) @binding(5) var heights: texture_2d<f32>;
@group(0) @binding(6) var roadMap: texture_2d<f32>;   // metres from the middle of the track (+ east), height of the grass, open sky 0..1, how dry the grass is
@group(0) @binding(7) var noiseMap: texture_2d<f32>;
@group(0) @binding(8) var envMap: texture_cube<f32>;
const PI = 3.14159265;
const HALF = 512.0; // half the side of the land, metres
fn hash2(x: i32, y: i32) -> u32 { var h = bitcast<u32>(x) * 374761393u + bitcast<u32>(y) * 668265263u; h = (h ^ (h >> 13u)) * 1274126177u; return h ^ (h >> 16u); }
fn rnd2(x: i32, y: i32) -> f32 { return f32(hash2(x, y) >> 8u) / 16777216.0; }
fn gradAt(ix: i32, iy: i32, x: f32, y: f32) -> f32 { let h = (hash2(ix, iy) >> 5u) & 7u; let u = select(y, x, h < 4u); let v = select(x, y, h < 4u); return select(u, -u, (h & 1u) != 0u) + select(2.0 * v, -2.0 * v, (h & 2u) != 0u); }
fn noise2(x: f32, y: f32) -> f32 {
  let fx = floor(x); let fy = floor(y); let ix = i32(fx); let iy = i32(fy); let dx = x - fx; let dy = y - fy; let u = dx * dx * dx * (dx * (dx * 6.0 - 15.0) + 10.0); let v = dy * dy * dy * (dy * (dy * 6.0 - 15.0) + 10.0);
  let a = gradAt(ix, iy, dx, dy); let b = gradAt(ix + 1, iy, dx - 1.0, dy); let c = gradAt(ix, iy + 1, dx, dy - 1.0); let d = gradAt(ix + 1, iy + 1, dx - 1.0, dy - 1.0); return mix(mix(a, b, u), mix(c, d, u), v) * 0.507;
}
fn keen() -> f32 { return exp2(F.carDir[2].w); } // fewer dots are drawn than shown: slopes for reading pictures are made smaller by this
fn ign(p: vec2f) -> f32 { return fract(52.9829189 * fract(dot(p + 5.588238 * (F.jit.z % 64.0), vec2f(0.06711056, 0.00583715)))); }
fn smooth01(a: f32, b: f32, x: f32) -> f32 { let t = saturate((x - a) / (b - a)); return t * t * (3.0 - 2.0 * t); }
// ---------- the ground: a field of heights a metre apart, and on it the fine shape each demo writes down in _land.wgsl (the same formula as Land.groundAt in its world.hyb)
fn cellHeight(p: vec2f) -> f32 {
  let q = clamp(p + HALF, vec2f(0.0), vec2f(2.0 * HALF - 1.01)); let i = vec2i(floor(q)); let f = q - floor(q);
  let a = textureLoad(heights, i, 0).r; let b = textureLoad(heights, i + vec2i(1, 0), 0).r; let c = textureLoad(heights, i + vec2i(0, 1), 0).r; let d = textureLoad(heights, i + vec2i(1, 1), 0).r; return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
fn roadAt(p: vec2f) -> vec4f { return textureSampleLevel(roadMap, edgeSmp, (p + HALF + 0.5) / (2.0 * HALF), 0.0); }
//#include land
// ---------- light
fn shadowIn(m: mat4x4f, layer: i32, p: vec3f, spread: f32, turn: f32, bias: f32) -> vec2f { // light 0..1, and whether this map knows the place
  let q = m * vec4f(p, 1.0); let uv = vec2f(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); let e = 0.5 - max(abs(uv.x - 0.5), abs(uv.y - 0.5)); if (e < 0.004 || q.z < 0.0 || q.z > 1.0) { return vec2f(1.0, 0.0); }
  let c = cos(turn * 6.2832); let s = sin(turn * 6.2832); let r = mat2x2f(c, s, -s, c) * (spread / f32(textureDimensions(shadowMap).x)); var l = 0.0; let z = q.z - bias;
  l += textureSampleCompareLevel(shadowMap, shadowSmp, uv + r * vec2f(0.0, 0.35), layer, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, uv + r * vec2f(0.95, 0.1), layer, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, uv + r * vec2f(-0.6, 0.8), layer, z);
  l += textureSampleCompareLevel(shadowMap, shadowSmp, uv + r * vec2f(-0.75, -0.55), layer, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, uv + r * vec2f(0.35, -0.95), layer, z); return vec2f(l * 0.2, smooth01(0.004, 0.03, e));
}
// the car has a small map of its own: it lies as the near one does, around the car, 12 to 2.9 times closer (stage.hyb, camera)
fn carPlace(p: vec3f) -> vec3f { let v = (F.sh0 * vec4f(p - vec3f(F.cars[0].x, F.cars[0].z, F.cars[0].y), 0.0)).xyz; return vec3f(vec2f(v.x, -v.y) * 2.0689655 + 0.5, v.z + 0.6538462); }
fn carFar(p: vec3f) -> bool { let d = p - vec3f(F.cars[0].x, F.cars[0].z, F.cars[0].y); return dot(d, d) > 150.0; } // its shadow ends here even in low sun: most dots stop at this line
fn carOne(p: vec3f) -> f32 { if (carFar(p)) { return 1.0; } let q = carPlace(p); if (max(abs(q.x - 0.5), abs(q.y - 0.5)) > 0.49) { return 1.0; } return textureSampleCompareLevel(shadowMap, shadowSmp, q.xy, 3, q.z - 0.0004); }
fn carShade(p: vec3f, turn: f32) -> f32 { if (carFar(p)) { return 1.0; } let q = carPlace(p); if (max(abs(q.x - 0.5), abs(q.y - 0.5)) > 0.49) { return 1.0; } let c = cos(turn * 6.2832); let s = sin(turn * 6.2832); let r = mat2x2f(c, s, -s, c) * (6.5 / f32(textureDimensions(shadowMap).x)); let z = q.z - 0.00010; var l = 0.0; l += textureSampleCompareLevel(shadowMap, shadowSmp, q.xy + r * vec2f(0.0, 0.35), 3, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, q.xy + r * vec2f(0.95, 0.1), 3, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, q.xy + r * vec2f(-0.6, 0.8), 3, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, q.xy + r * vec2f(-0.75, -0.55), 3, z); l += textureSampleCompareLevel(shadowMap, shadowSmp, q.xy + r * vec2f(0.35, -0.95), 3, z); return l * 0.2; }
fn sunAt(p: vec3f, n: vec3f, turn: f32) -> f32 { let k = carShade(p + n * 0.02, turn); if (k <= 0.0) { return 0.0; } return k * sunStill(p, n, turn); }
fn sunStill(p: vec3f, n: vec3f, turn: f32) -> f32 { // the finest map that knows the place answers; the next one is asked only where it fades out (5 looks instead of 15)
  let a = shadowIn(F.sh0, 0, p + n * 0.025, 2.4, turn, 0.00012); if (a.y > 0.999) { return a.x; } let b = shadowIn(F.sh1, 1, p + n * 0.07, 1.9, turn, 0.0003); if (b.y > 0.999) { return mix(b.x, a.x, a.y); }
  let c = shadowIn(F.sh2, 2, p + n * 0.25, 1.6, turn, 0.0009); return mix(mix(mix(1.0, c.x, c.y), b.x, b.y), a.x, a.y);
}
fn sunOne(p: vec3f) -> f32 { let s = stillOne(p); if (s <= 0.0) { return s; } return s * carOne(p); }
fn stillOne(p: vec3f) -> f32 { // one look, for the air
  var q = F.sh0 * vec4f(p, 1.0); var uv = vec2f(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); var k = 0; if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.495) { q = F.sh1 * vec4f(p, 1.0); uv = vec2f(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); k = 1; }
  if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.495) { q = F.sh2 * vec4f(p, 1.0); uv = vec2f(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5); k = 2; } if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.495 || q.z > 1.0) { return -1.0; }
  return textureSampleCompareLevel(shadowMap, shadowSmp, uv, k, q.z - 0.0008);
}
fn hemi(n: vec3f, open: f32) -> vec3f { // light from everywhere but the sun; under the roof of leaves it is less and greener
  let up = n.y * 0.5 + 0.5; let sky = mix(F.skyLow.rgb, F.skyUp.rgb, up); let roof = mix(vec3f(0.84, 0.90, 0.64), vec3f(1.0), open); let warm = max(0.0, dot(normalize(vec3f(F.sun.x, 0.15, F.sun.z)), n)) * F.sunCol.rgb * 0.035;
  return (sky * roof * mix(0.36, 1.0, open) + warm * mix(0.8, 1.6, open) + vec3f(0.16, 0.11, 0.055) * (1.0 - up) * 0.5);
}
fn ggx(n: vec3f, v: vec3f, l: vec3f, rough: f32, f0: vec3f) -> vec3f {
  let h = normalize(v + l); let a = rough * rough; let nh = saturate(dot(n, h)); let nv = max(dot(n, v), 1e-3); let nl = saturate(dot(n, l)); let vh = saturate(dot(v, h)); let d = nh * nh * (a * a - 1.0) + 1.0; let D = a * a / (PI * d * d + 1e-6); let k = a * 0.5; let G = 0.25 / ((nv * (1.0 - k) + k) * (nl * (1.0 - k) + k)); return (f0 + (1.0 - f0) * pow(1.0 - vh, 5.0)) * D * G * nl;
}
fn envAt(r: vec3f, rough: f32) -> vec3f { return textureSampleLevel(envMap, edgeSmp, r, rough * 5.0).rgb; }
fn calm(c: vec3f, k: f32) -> vec3f { let l = dot(c, vec3f(0.2126, 0.7152, 0.0722)); return mix(vec3f(l), c, k); }
struct Out { @location(0) color: vec4f, @location(1) move_: vec2f };
fn moved(now: vec4f, was: vec4f) -> vec2f { return (now.xy / now.w - was.xy / was.w) * vec2f(0.5, -0.5); }

//#include wind
