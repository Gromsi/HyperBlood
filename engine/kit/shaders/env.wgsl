//#include common
//#include sky
@group(1) @binding(0) var pano: texture_2d<f32>;
@group(1) @binding(1) var panoS: sampler;
@group(1) @binding(2) var<uniform> E: array<vec4f, 4>; // right, up, ahead of this side of the cube; open sky here, sun here
struct V { @builtin(position) pos: vec4f, @location(0) q: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; v.q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)) * 2.0 - 1.0; v.pos = vec4f(v.q, 0.0, 1.0); return v; }
// what paint and glass mirror: sky and valley, the wood in the west, the grass below
@fragment fn fs(v: V) -> @location(0) vec4f {
  let d = normalize(E[2].xyz + E[0].xyz * v.q.x + E[1].xyz * v.q.y); let turn = atan2(d.x, -d.z); let el = asin(clamp(d.y, -1.0, 1.0)); let s = saturate(dot(d, F.sun.xyz)); var c = textureSampleLevel(pano, panoS, panoUv(d), 0.0).rgb; c += F.sunCol.rgb * F.sun.w * 0.7 * pow(s, 60.0) * E[3].y;
  let west = smooth01(0.1, -0.55, d.x / max(length(d.xz), 0.01)); let a = textureSampleLevel(noiseMap, wrapSmp, vec2f(turn * 1.1 + F.eye.z * 0.01, el * 1.1), 0.0); let b = textureSampleLevel(noiseMap, wrapSmp, vec2f(turn * 3.7, el * 2.7), 0.0); let cover = 1.0 - smooth01(0.42, 0.62, el / woodHigh() * 0.5 / max(west, 0.02) + (a.x - 0.5) * 0.5); let trunk = smooth01(0.54, 0.6, textureSampleLevel(noiseMap, wrapSmp, vec2f(turn * 4.1 + F.eye.z * 0.02, el * 0.05), 0.0).y);
  let winter = F.skyLow.w; let wood = mix(mix(mix(vec3f(0.05, 0.07, 0.025), vec3f(0.42, 0.36, 0.10), a.y * b.x + 0.5 * pow(s, 2.0)), mix(vec3f(0.10, 0.095, 0.095), vec3f(0.62, 0.64, 0.68), smooth01(0.35, 0.65, a.y + 0.5 * el)), winter), vec3f(0.03, 0.026, 0.02), trunk * (1.0 - saturate(el * 1.6))); c = mix(c, wood, cover * west * mix(1.0, 0.7, winter)); let g = mix(mix(vec3f(0.20, 0.17, 0.075), vec3f(0.42, 0.33, 0.15), a.z), vec3f(0.20, 0.18, 0.17), winter) * (0.45 + 0.5 * s); c = mix(c, g, smooth01(0.03, -0.05, el)); return vec4f(min(c, vec3f(30.0)), 1.0);
}
