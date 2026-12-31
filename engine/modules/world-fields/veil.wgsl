// Clouds are drawn with half as many dots a side (pieces.hyb, before) and laid over the picture here. Each dot takes the four nearest ones, but only those that lay in front of the same thing: no halo around the car
//#include common
@group(1) @binding(0) var depthT: texture_depth_2d;
@group(1) @binding(1) var veilT: texture_2d<f32>;
struct Air { a: vec4f, b: vec4f, c: vec4f, n: vec4f, s: vec4f, m: vec4f };
@group(1) @binding(2) var<uniform> A_: Air;
struct V { @builtin(position) pos: vec4f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; v.pos = vec4f(vec2f(f32((i << 1u) & 2u), f32(i & 2u)) * 2.0 - 1.0, 0.0, 1.0); return v; }
fn far_(i: vec2i) -> f32 { return 1.0 / max(textureLoad(depthT, i, 0), 1e-6); }
/// a cloud is not cotton wool: its edge is torn into lace, thin places glow, and one sees that it is made of grains. All of it hangs in the air where the folds hang (folds in pieces.wgsl)
fn lace(s: vec4f, at: vec2f) -> vec4f {
  let g = F.inv * vec4f((at * F.size.zw * 2.0 - 1.0) * vec2f(1.0, -1.0), 0.01, 1.0); let e = g.xyz / g.w - F.eye.xyz; let q = e * (A_.n.w / max(dot(e, A_.n.xyz), 1e-4)) - (A_.c.xyz - F.eye.xyz); let uf_ = vec2f(dot(q, A_.a.xyz), dot(q, A_.b.xyz)); let u = vec2f(dot(uf_, A_.s.zw) + A_.a.w, dot(uf_, vec2f(-A_.s.w, A_.s.z)) + A_.b.w);
  let b = u + (textureSampleLevel(noiseMap, wrapSmp, u * 0.23, 0.0).xx - 0.5) * vec2f(0.5, -0.4); let n0 = 1.0 - textureSampleLevel(noiseMap, wrapSmp, b * vec2f(0.105, 0.13) + 0.6, 0.0).z; let n1 = 1.0 - textureSampleLevel(noiseMap, wrapSmp, b * 0.37, 0.0).z; let n2 = 1.0 - textureSampleLevel(noiseMap, wrapSmp, b * 1.05 + 0.3, 0.0).z; let n3 = textureSampleLevel(noiseMap, wrapSmp, b * 1.9 + 0.7, 0.0).x;
  let t = 0.24 * n0 + 0.32 * n1 + 0.24 * n2 + 0.20 * n3; /* what hangs in the air for a while goes soft: how long ago the car was here follows from how far it is now */ let here = F.eye.xz + e.xz * (A_.n.w / max(dot(e, A_.n.xyz), 1e-4)); let ago = length(here - F.cars[0].xy) / max(abs(F.carDir[0].z), 5.0); let fresh = 1.0 - smoothstep(0.45, 1.25, ago); let k = A_.m.z * mix(0.16, 1.0, fresh); let a = mix(s.a, saturate((s.a - (1.0 - t) * 0.56) * 1.26), k); let c = s.rgb / max(s.a, 1e-4);
  let rim = smoothstep(0.02, 0.14, a) * (1.0 - smoothstep(0.18, 0.55, a)); let hill = smoothstep(0.30, 0.66, 0.55 * n0 + 0.45 * n1);
  let fine = exp2(floor(log2(max(F.size.y * F.misc.w * 0.95 / max(A_.n.w, 0.5), 1.0)))); let g2 = vec2f(u.x * 0.42, u.y) * fine; let h = rnd2(i32(floor(g2.x)), i32(floor(g2.y))); let d2 = fract(g2) - 0.5; let speck = step(0.86, h) * smoothstep(0.50, 0.10, length(d2)) * pow((h - 0.86) * 7.1, 2.0); /* single grains, about two dots large */
  return vec4f(c * (1.0 + k * (0.60 * rim - 0.34 + 0.52 * (hill - 0.30) * mix(0.35, 1.0, fresh))) * a + c * k * smoothstep(0.55, 0.95, A_.m.z) * speck * 0.85 * smoothstep(0.02, 0.35, s.a), a); }
@fragment fn fs(v: V) -> @location(0) vec4f {
  let q = v.pos.xy / 3.0 - 0.5; let b = vec2i(floor(q)); let f = q - floor(q); let top = vec2i(textureDimensions(veilT)) - 1; let full = vec2i(F.size.xy) - 1; let z0 = far_(vec2i(v.pos.xy)); var s = vec4f(0.0); var w = 0.0;
  for (var k = 0; k < 4; k++) { let o = vec2i(k & 1, k >> 1); let i = clamp(b + o, vec2i(0), top); let c = textureLoad(veilT, i, 0); let near = mix(1.0 - f.x, f.x, f32(o.x)) * mix(1.0 - f.y, f.y, f32(o.y)); let g = (near + 0.02) / (1.0 + 60.0 * abs(far_(min(i * 3 + 1, full)) - z0) / z0); s += c * g; w += g; }
  s /= w; if (s.a < 0.0005) { discard; } if (A_.m.z > 0.0) { s = lace(s, v.pos.xy); if (s.a < 0.0005) { discard; } } return s * (1.0 - A_.m.x * s.a); /* the ruts stay visible through the thickest dust */
}
