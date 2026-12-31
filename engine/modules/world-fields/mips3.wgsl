// the next smaller copy of three pictures at once: one pass instead of three (relief.hyb)
@group(0) @binding(0) var a: texture_2d<f32>;
@group(0) @binding(1) var b: texture_2d<f32>;
@group(0) @binding(2) var c: texture_2d<f32>;
@group(0) @binding(3) var s: sampler;
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
struct Three { @location(0) a: vec4f, @location(1) b: vec4f, @location(2) c: vec4f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
@fragment fn fs(v: V) -> Three { var o: Three; o.a = textureSampleLevel(a, s, v.uv, 0.0); o.b = textureSampleLevel(b, s, v.uv, 0.0); o.c = textureSampleLevel(c, s, v.uv, 0.0); return o; }
