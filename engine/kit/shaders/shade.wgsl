//#include common
@group(1) @binding(0) var depthT: texture_depth_2d;
@group(1) @binding(1) var aT: texture_2d<f32>;
@group(1) @binding(2) var bT: texture_2d<f32>;
@group(1) @binding(3) var cT: texture_2d<f32>;
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
fn worldAt(uv: vec2f) -> vec3f { let t = clamp(floor(uv * F.size.xy + 0.02), vec2f(0.0), F.size.xy - 1.0); let z = textureLoad(depthT, vec2i(t), 0); let c = (t + 0.5) * F.size.zw; let q = F.inv * vec4f(c.x * 2.0 - 1.0, 1.0 - c.y * 2.0, max(z, 1e-6), 1.0); return q.xyz / q.w; }
// light that small hollows do not get: rays over the depth picture, half size
@fragment fn fsHollow(v: V) -> @location(0) vec4f {
  let px = F.size.zw; let p = worldAt(v.uv); let to = F.eye.xyz - p; let dist = length(to); if (dist > 160.0) { return vec4f(1.0); } var touch = 1.0; { let long = clamp(dist * 0.045, 0.12, 0.8); let j = ign(v.pos.xy + 9.0); for (var k = 0; k < 10; k++) { let t = (f32(k) + j) / 10.0; let s = p + F.sun.xyz * long * t * t + normalize(to) * dist * 0.0012; let c = F.vp * vec4f(s, 1.0); let uv = vec2f(c.x / c.w * 0.5 + 0.5, 0.5 - c.y / c.w * 0.5); if (any(uv < vec2f(0.0)) || any(uv > vec2f(1.0))) { break; } let z = textureLoad(depthT, vec2i(uv * F.size.xy), 0); let gap = c.w - 0.12 / max(z, 1e-6); if (gap > 0.004 * dist && gap < 0.10 + long * 0.5) { touch = smoothstep(0.5, 1.0, t); break; } } } /* a short way towards the sun: what stands on the ground gets its shadow where it touches */ let r = worldAt(v.uv + vec2f(px.x, 0.0)); let l = worldAt(v.uv - vec2f(px.x, 0.0)); let u = worldAt(v.uv - vec2f(0.0, px.y)); let d = worldAt(v.uv + vec2f(0.0, px.y));
  let ax = select(r - p, p - l, length(l - p) < length(r - p)); let ay = select(u - p, p - d, length(d - p) < length(u - p)); var n = normalize(cross(ax, ay)); if (dot(n, to) < 0.0) { n = -n; } let turn = ign(v.pos.xy) * 6.2832; let wide = clamp(1.15 / dist * F.misc.w, 4.0 * px.y, 0.2); var sum = 0.0; var w = 0.0;
  for (var k = 0; k < 12; k++) { let a = turn + f32(k) * 2.39996; let q = sqrt((f32(k) + 0.5 + ign(v.pos.yx)) / 12.5) * wide; let s = worldAt(v.uv + vec2f(cos(a) * F.size.w / F.size.z * 0.0 + cos(a) * F.size.y * F.size.z, sin(a)) * q); let e = s - p; let l2 = dot(e, e) + 1e-4; let near = saturate(1.0 - l2 / 2.6); sum += saturate(dot(e, n) / sqrt(l2) - 0.07) * near; w += 1.0; } return vec4f(saturate(1.0 - 2.1 * sum / w), touch, 0.0, 1.0);
}
@fragment fn fsJoin(v: V) -> @location(0) vec4f { // colour, hollows, air
  let c = textureLoad(aT, vec2i(v.pos.xy), 0); let px = 2.0 * F.size.zw; let j = (ign(v.pos.xy) - 0.5) * px; let hh = (textureSampleLevel(bT, edgeSmp, v.uv + vec2f(px.x, px.y) * 0.5 + j, 0.0) + textureSampleLevel(bT, edgeSmp, v.uv + vec2f(-px.x, px.y) * 0.5 + j, 0.0) + textureSampleLevel(bT, edgeSmp, v.uv + vec2f(px.x, -px.y) * 0.5 + j, 0.0) + textureSampleLevel(bT, edgeSmp, v.uv - vec2f(px.x, px.y) * 0.5 + j, 0.0)) * 0.25; let h = hh.r;
  let b = textureSampleLevel(cT, edgeSmp, v.uv, 0.0); let lit = c.rgb * mix(1.0, h, c.a * 0.95) * mix(1.0, h, (1.0 - c.a) * 0.18) * mix(1.0, mix(0.25, 1.0, hh.g), 1.0 - c.a); return vec4f(lit * b.a + b.rgb, 1.0);
}
