// Small stones and lumps of earth the wheels throw
//#include common
@group(1) @binding(0) var depthT: texture_depth_2d;
struct I { @location(0) at: vec4f, @location(1) way: vec4f }; // place + size; way it flies, chance
struct V { @builtin(position) pos: vec4f, @location(0) q: vec2f, @location(1) c: vec3f, @location(2) back: vec3f, @location(3) a: f32, @location(4) tone: vec3f };
@vertex fn vs(@builtin(vertex_index) vi: u32, i: I) -> V {
  var v: V; let k = array<vec2f, 6>(vec2f(-1.0, -1.0), vec2f(1.0, -1.0), vec2f(-1.0, 1.0), vec2f(-1.0, 1.0), vec2f(1.0, -1.0), vec2f(1.0, 1.0))[vi]; let to = normalize(F.eye.xyz - i.at.xyz); let R = normalize(cross(vec3f(0.0, 1.0, 0.0), to)); let U = cross(to, R); let w = i.way.xyz - to * dot(i.way.xyz, to); let l = length(w); let along = select(U, w / max(l, 1e-3), l > 0.1); let across = normalize(cross(to, along));
  let p = i.at.xyz + across * k.x * i.at.w + along * k.y * (i.at.w + l * 0.006); v.q = k; v.pos = F.vp * vec4f(p, 1.0); let s = max(0.0, sunOne(i.at.xyz)); v.c = F.sunCol.rgb * F.sun.w * s / PI; v.back = hemi(vec3f(0.0, 0.7, 0.0), roadAt(i.at.xz).z); v.a = i.at.w / (i.at.w + l * 0.006); v.tone = clodTone(i.at.xz); return v;
}
@fragment fn fs(v: V) -> @location(0) vec4f { let z = textureLoad(depthT, vec2i(v.pos.xy), 0); let edge = 0.72 + 0.28 * sin(atan2(v.q.y, v.q.x) * 3.0 + v.tone.x * 900.0 + v.back.x * 77.0) * cos(atan2(v.q.y, v.q.x) * 2.0 + v.a * 9.0); if (z > v.pos.z || length(v.q) > edge) { discard; } let N = normalize(vec3f(v.q, 0.7)); let a = clamp(v.a * 1.5, 0.35, 1.0); return vec4f(v.tone * (v.c * (0.45 + 0.55 * N.y) + v.back * (0.6 + 0.4 * N.y)) * a, a); }
