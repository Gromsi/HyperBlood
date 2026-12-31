// ---------- ground that remembers (ground.hyb). Needs `wrapSmp`
@group(0) @binding(14) var marksWide: texture_2d<f32>;   // height to add (m), how loose, how wet, tread: 0 none, else 1 + way it was rolled 0..119
@group(0) @binding(17) var<uniform> G: array<vec4f, 3>;  // wide window: middle xz, metres, metres of a cell; the same for the fine one; how wet everything is
@group(0) @binding(18) var marksNear: texture_2d<f32>;
fn marksIn(p: vec2f, w: vec4f) -> f32 { return 1.0 - smoothstep(0.44, 0.485, max(abs(p.x - w.x), abs(p.y - w.y)) / w.z); }
/// height to add, loose 0..1, wet 0..1. fine: how much of it comes from the fine window
fn marksAt(p: vec2f) -> vec4f {
  let a = marksIn(p, G[0]); if (a <= 0.0) { return vec4f(0.0, 0.0, G[2].x, 0.0); } var m = textureSampleLevel(marksWide, wrapSmp, p / G[0].z, 0.0) * vec4f(a, a, 1.0, 0.0); let b = marksIn(p, G[1]);
  if (b > 0.0) { m = mix(m, vec4f(textureSampleLevel(marksNear, wrapSmp, p / G[1].z, 0.0).xyz, 0.0), b); } m.z = max(m.z, G[2].x); m.w = b; return m;
}
fn markHeight(p: vec2f) -> f32 { return marksAt(p).x; }
