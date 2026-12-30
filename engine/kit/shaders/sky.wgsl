//#include common
//#include sky
@group(1) @binding(0) var pano: texture_2d<f32>;
@group(1) @binding(1) var panoS: sampler;
struct V { @builtin(position) pos: vec4f, @location(0) q: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; v.q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)) * 2.0 - 1.0; v.pos = vec4f(v.q, 0.0, 1.0); return v; }
@fragment fn fsPano(v: V) -> @location(0) vec4f { return vec4f(min(skyAll(panoDir(vec2f(v.q.x * 0.5 + 0.5, 0.5 - v.q.y * 0.5))), vec3f(60.0)), 1.0); }
@fragment fn fs(v: V) -> Out { let far = F.inv * vec4f(v.q, 0.0005, 1.0); let d = normalize(far.xyz / far.w - F.eye.xyz); var c = textureSampleLevel(pano, panoS, panoUv(d), 0.0).rgb; if (SKY_FINE) { c = min(skyAll(d), vec3f(60.0)); } let s = saturate(dot(d, F.sun.xyz)); c += F.sunCol.rgb * F.sun.w * 150.0 * smoothstep(0.999965, 0.999985, s); var o: Out; o.color = vec4f(min(c, vec3f(60.0)), 0.0); let p = F.eye.xyz + d * 3000.0; o.move_ = moved(F.vpNow * vec4f(p, 1.0), F.vpWas * vec4f(p, 1.0)); return o; }
