@group(0) @binding(0) var t: texture_2d<f32>;
@group(0) @binding(1) var s: sampler;
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
@fragment fn fs(v: V) -> @location(0) vec4f { return textureSampleLevel(t, s, v.uv, 0.0); }
