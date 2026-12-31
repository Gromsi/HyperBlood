// Drops, shreds of water, lumps of earth: see drops.hyb
//#include common
@group(1) @binding(0) var depthT: texture_depth_2d;
struct I { @location(0) at: vec4f, @location(1) way: vec4f }; // place + size; way it flies, kind * 4 + chance
struct V { @builtin(position) pos: vec4f, @location(0) q: vec2f, @location(1) c: vec3f, @location(2) back: vec3f, @location(3) how: vec4f, @location(4) to: vec3f };
@vertex fn vs(@builtin(vertex_index) vi: u32, i: I) -> V {
  var v: V; let k = array<vec2f, 6>(vec2f(-1.0, -1.0), vec2f(1.0, -1.0), vec2f(-1.0, 1.0), vec2f(-1.0, 1.0), vec2f(1.0, -1.0), vec2f(1.0, 1.0))[vi]; let kind = floor(i.way.w * 0.25); let luck = fract(i.way.w * 0.25) * 4.0; let to = normalize(F.eye.xyz - i.at.xyz); let R = normalize(cross(vec3f(0.0, 1.0, 0.0), to)); let U = cross(to, R); let w = i.way.xyz - to * dot(i.way.xyz, to); let l = length(w); let along = select(U, w / max(l, 1e-3), l > 0.1); let across = normalize(cross(to, along));
  let dist = length(F.eye.xyz - i.at.xyz); let dot_ = dist / (F.misc.w * F.size.y); let s = max(i.at.w, dot_ * 0.75); let smear = l * select(0.0065, 0.016, kind > 1.5); let p = i.at.xyz + across * k.x * s + along * k.y * (s + smear); v.q = k; v.pos = F.vp * vec4f(p, 1.0); let sh = max(0.0, sunOne(i.at.xyz)); let g = dot(-to, F.sun.xyz); let ph = 0.35 + 5.5 * pow(saturate(g * 0.5 + 0.5), 10.0);
  v.c = F.sunCol.rgb * F.sun.w * sh / PI * select(1.0, ph, kind > 0.5); v.back = hemi(vec3f(0.0, 0.7, 0.0), roadAt(i.at.xz).z); v.how = vec4f(kind, luck, min(1.0, i.at.w / s) * s / (s + smear * 0.6), 0.0); v.to = to; return v;
}
@fragment fn fs(v: V) -> @location(0) vec4f {
  let z = textureLoad(depthT, vec2i(v.pos.xy), 0); if (z > v.pos.z) { discard; } let r = length(v.q); if (r > 1.0) { discard; } let N = normalize(vec3f(v.q, 0.6));
  if (v.how.x < 0.5) { let edge = 0.72 + 0.28 * sin(atan2(v.q.y, v.q.x) * 3.0 + v.how.y * 40.0) * cos(atan2(v.q.y, v.q.x) * 2.0 + v.how.y * 9.0); if (r > edge) { discard; } let a = clamp(v.how.z * 1.5, 0.35, 1.0); return vec4f(clodTone(vec2f(0.0)) * (v.c * (0.45 + 0.55 * N.y) + v.back * (0.6 + 0.4 * N.y)) * a, a); }
  if (v.how.x < 1.5) { let rim = pow(r, 3.0); let a = clamp(v.how.z, 0.1, 1.0) * 0.8; return vec4f((v.back * (0.75 + 0.5 * rim) + v.c * (0.55 + 1.1 * rim)) * a, a * 0.55); }
  let n = textureSampleLevel(noiseMap, wrapSmp, v.q * vec2f(0.21, 0.11) + v.how.y * 13.0, 0.0); let m = textureSampleLevel(noiseMap, wrapSmp, v.q * vec2f(0.62, 0.23) + v.how.y * 29.0, 0.0); let f = textureSampleLevel(noiseMap, wrapSmp, v.q * vec2f(1.7, 0.55) + v.how.y * 41.0, 0.0); let web = abs(m.y - 0.5) * 2.0; let threads = 1.0 - smooth01(0.06, 0.34, web + 0.25 * (f.z - 0.5)); let body = saturate((1.0 - r * r) * 1.5 - (1.0 - n.x) * 0.9 + 0.05); let a = body * (0.14 + 0.86 * threads) * v.how.z * 0.42; return vec4f((v.back * 0.70 + v.c * 0.60) * a, a * 0.55); // a web of threads, no cotton
}
