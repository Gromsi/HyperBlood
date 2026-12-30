//#include common
@group(1) @binding(0) var barkC: texture_2d_array<f32>;
@group(1) @binding(1) var barkN: texture_2d_array<f32>;
@group(1) @binding(2) var leafC: texture_2d<f32>;
@group(1) @binding(3) var leafN: texture_2d<f32>;
@group(1) @binding(4) var leafSmp: sampler;
struct I { @location(0) pos: vec3f, @location(1) nor: vec4f, @location(2) uv: vec2f, @location(3) more: vec4f, @location(4) at: vec4f, @location(5) how: vec4f }; // at: place + size; how: turn, tint, fade, seed
struct V { @builtin(position) pos: vec4f, @location(0) p: vec3f, @location(1) n: vec3f, @location(2) uv: vec2f, @location(3) more: vec4f, @location(4) now: vec4f, @location(5) was: vec4f, @location(6) how: vec4f, @location(7) up: f32 };
// The wind reaches a tree in four steps: the stem sways slowly on its spring, limbs nod in their own beat, twigs swing, leaves flutter. Stronger in a gust, and each a little later than the one before
fn sway(p: vec3f, base: vec3f, s: f32, flutter: f32, t: f32, seed: f32, lean: vec2f, g: vec4f) -> vec3f {
  let v = length(g.xy); let a = g.xy / max(v, 0.01); let k = saturate(v / 13.0); let up = max(0.0, p.y - base.y); let stem = lean * (up * up * 0.0034); let limb = floor(vec3f(p.x - base.x, p.y * 0.55, p.z - base.z) * 0.42 + seed * 7.0); let ph = fract(sin(dot(limb, vec3f(12.99, 78.23, 37.72))) * 4375.85) * 6.2832;
  let out_ = length(p.xz - base.xz); let nod = (sin(t * 2.3 + ph) + 0.5 * sin(t * 3.7 + ph * 1.7)) * k * 0.055 * out_; let push = k * k * 0.10 * out_; let f = sin(t * 9.3 + p.x * 5.1 + p.z * 4.3) * 0.6 + sin(t * 14.1 + p.y * 7.0 + p.x * 3.0) * 0.4;
  return p + vec3f(stem.x + a.x * push, -0.02 * dot(lean, lean) * up - abs(nod) * 0.35 + nod * 0.5, stem.y + a.y * push) + vec3f(a.x, 0.25, a.y) * nod * 0.55 + vec3f(f, f * 0.8, -f) * flutter * (0.006 + 0.034 * k);
}
/// what stands between the camera and the car it follows turns transparent, dot by dot (fades): nothing hides the car, nothing is bent. 1: seen as always (only from behind the car, and only close by)
fn between_(p: vec3f) -> f32 { let c = vec3f(F.cars[0].x, F.cars[0].z + 0.5, F.cars[0].y) - F.eye.xyz; let l = length(c); if (l > 16.0) { return 1.0; } let h = c / l; let q = p - F.eye.xyz; let t = dot(q, h); if (t < -1.0 || t > l) { return 1.0; } let r = length(q - h * t); let w = smooth01(0.80, 0.96, dot(normalize(h.xz), F.carDir[0].xy)) * smooth01(-1.0, 0.2, t) * smooth01(l, l - 1.6, t); return 1.0 - w * smooth01(2.5, 1.3, r); }
fn place(i: I) -> V {
  var v: V; let c = cos(i.how.x); let s = sin(i.how.x); let q = i.pos * i.at.w; let l = vec3f(q.x * c + q.z * s, q.y, q.z * c - q.x * s) + i.at.xyz; let n = vec3f(i.nor.x * c + i.nor.z * s, i.nor.y, i.nor.z * c - i.nor.x * s);
  let far = gustAt(i.at.xz + l.xz * 0.0); v.p = sway(l, i.at.xyz, i.more.w, i.nor.w, F.eye.w, i.how.w, swayAt(i.at.xz), far); v.n = n; v.uv = i.uv; v.more = i.more; v.how = i.how; if (v.how.z > 0.999) { v.how.z = between_(v.p); } v.up = q.y; v.pos = F.vp * vec4f(v.p, 1.0); v.now = F.vpNow * vec4f(v.p, 1.0); v.was = F.vpWas * vec4f(sway(l, i.at.xyz, i.more.w, i.nor.w, F.eye.w - F.jit.w, i.how.w, swayBefore(i.at.xz), far), 1.0); return v;
}
@vertex fn vs(i: I) -> V { return place(i); }
fn fades(f: f32, px: vec2f) -> bool { let d = ign(px); return select(d > f, d <= -f, f < 0.0); } // f > 0: share that is drawn; f < 0: the other half of the same pair
fn barkTone(uv: vec2f, seed: f32, k: i32, up: f32) -> vec3f { // streaks of rain, pale lichen, green near the ground: no two trunks alike
  let a = textureSampleLevel(noiseMap, wrapSmp, vec2f(uv.x * 0.50 + seed, uv.y * 0.060), 0.0).x; let b = textureSampleLevel(noiseMap, wrapSmp, vec2f(uv.x * 2.2 - seed, uv.y * 0.30), 0.0).y; let c = textureSampleLevel(noiseMap, wrapSmp, uv * vec2f(1.3, 1.5) + seed * 3.0, 0.0).z; var t = vec3f(mix(0.26, 0.92, smooth01(0.25, 0.75, a * 0.55 + b * 0.45))); if (k == 0) { t = mix(t, vec3f(1.05, 1.08, 0.98), smooth01(0.60, 0.68, c) * 0.55); } return mix(t, t * vec3f(0.62, 0.78, 0.36), smooth01(2.6, 0.2, up + b * 1.4) * 0.8);
}
@fragment fn fsBark(v: V, @builtin(front_facing) front: bool) -> Out {
  let gx = dpdx(v.uv); let gy = dpdy(v.uv); if (v.how.z < 0.999 && fades(v.how.z, v.pos.xy)) { discard; }
  let k = i32(v.more.x * 255.0 + 0.5); let to = F.eye.xyz - v.p; let dist = length(to); let V_ = to / dist; var c = textureSample(barkC, wrapSmp, v.uv, k); var nn = textureSample(barkN, wrapSmp, v.uv, k); let N0 = normalize(v.n);
  let m = saturate(textureSampleLevel(noiseMap, wrapSmp, vec2f(v.uv.x * 0.21 + v.how.w, v.uv.y * 0.16), 0.0).x * 1.5 - 0.15 + 0.55 * saturate(dot(N0, normalize(vec3f(-F.sun.x, 0.2, -F.sun.z)))) - v.up * 0.23) * step(f32(k), 1.5); // moss climbs up on the side away from the sun
  if (m > 0.02) { let c2 = textureSampleGrad(barkC, wrapSmp, v.uv, 3, gx, gy); let n2 = textureSampleGrad(barkN, wrapSmp, v.uv, 3, gx, gy); let w = saturate((m + (c2.a - c.a) * 0.5 - 0.3) * 3.0); c = mix(c, c2, w); nn = mix(nn, n2, w); }
  let T = normalize(cross(vec3f(0.0, 1.0, 0.001), N0)); let B = cross(N0, T); let N = normalize(N0 + (T * (nn.x - 0.5) + B * (nn.y - 0.5)) * 2.4 / (1.0 + dist * 0.02)); let alb = pow(c.rgb, vec3f(2.2)) * mix(0.62, 1.05, v.how.y) * barkTone(v.uv, v.how.w, k, v.up); let open = roadAt(v.p.xz).z;
  let light = sunAt(v.p, N0, ign(v.pos.xy)); let sun = F.sunCol.rgb * F.sun.w * light; let amb = hemi(N, open + 0.12 * saturate(v.up / 14.0)) * nn.w * mix(0.55, 1.0, saturate(v.up * 0.6 + 0.25)) * v.more.y * 1.25; var col = alb / PI * sun * saturate(dot(N, F.sun.xyz)) + alb * amb + ggx(N, V_, F.sun.xyz, max(0.45, nn.z * 0.9), vec3f(0.035)) * sun * 0.6;
  col += envAt(reflect(-V_, N), 0.8) * 0.035 * pow(1.0 - saturate(dot(N, V_)), 3.0) * nn.w; var o: Out; o.color = vec4f(col, saturate(dot(alb * amb, vec3f(0.33)) / (dot(col, vec3f(0.33)) + 1e-5))); o.move_ = moved(v.now, v.was); return o;
}
fn leafAlpha(uv: vec2f, dx: vec2f, dy: vec2f) -> f32 { let a = textureSampleGrad(leafC, leafSmp, uv, dx * 0.6, dy * 0.6).a; let lod = max(0.0, log2(max(length(dx), length(dy)) * 2048.0)); return a * (1.0 + 0.22 * lod); } // small sizes would lose their leaves
fn leafLight(v: V, front: bool, alb0: vec3f, thin: f32, rough: f32, N: vec3f, light: f32, open: f32, ao: f32) -> vec4f {
  let to = F.eye.xyz - v.p; let dist = length(to); let V_ = to / dist; let sun = F.sunCol.rgb * F.sun.w * light; let nl = dot(N, F.sun.xyz); let facing = sign(dot(N, V_)); let same = nl * facing; // the sun on our side of the leaf, or behind it
  let through = calm(alb0, 0.92) * vec3f(1.22, 1.16, 0.45) * thin; let back = pow(saturate(dot(-V_, F.sun.xyz)), 3.0); var col = alb0 / PI * sun * (saturate(same) * 0.85 + 0.15 * saturate(nl * 0.5 + 0.5)); col += through / PI * sun * (saturate(-same) * 0.95 + 0.35 + 1.1 * back);
  let amb = hemi(N * facing, open) * ao; col += (alb0 + through * 0.35) * amb; col += ggx(N * facing, V_, F.sun.xyz, rough, vec3f(0.03)) * sun * 0.45; return vec4f(col, saturate(dot(alb0 * amb, vec3f(0.33)) / (dot(col, vec3f(0.33)) + 1e-5)));
}
@fragment fn fsLeaf(v: V, @builtin(front_facing) front: bool) -> Out {
  let dx = dpdx(v.uv) * keen(); let dy = dpdy(v.uv) * keen(); if (v.how.z < 0.999 && fades(v.how.z, v.pos.xy)) { discard; } let al = leafAlpha(v.uv, dx, dy); if (al < 0.42 + 0.16 * (ign(v.pos.xy + 17.0) - 0.5)) { discard; }
  let c = textureSampleBias(leafC, leafSmp, v.uv, F.carDir[2].w); let nn = textureSampleBias(leafN, leafSmp, v.uv, F.carDir[2].w); let kind = i32(v.more.x * 255.0 + 0.5); if (F.skyLow.w > 0.5 && kind != 15 && textureSampleLevel(leafN, leafSmp, v.uv, 0.0).w > 0.40) { discard; } /* winter: only the wood of the twig stays */ let open = roadAt(v.p.xz).z; var alb = calm(pow(c.rgb, vec3f(2.2)), 0.74) * 0.62; let g = v.how.y * 0.6 + v.more.z * 0.4; // each tree and each twig has its own green, some begin to turn
  let bareTwig = F.skyLow.w > 0.5 && kind != 15; if (bareTwig) { alb = vec3f(0.105, 0.088, 0.074) * (0.7 + 0.6 * v.more.z); } let leafy = select(1.0, 0.0, bareTwig) * f32(kind >= 8 && kind < 24 && kind != 15 && kind != 17); { let gold = smooth01(0.52, 0.80, v.how.y + 0.22 * (v.more.z - 0.5)); let rust = smooth01(0.62, 0.9, fract(v.how.w * 9.7)) * gold; let l_ = dot(alb, vec3f(0.35, 0.55, 0.10)); alb = mix(alb, alb * mix(vec3f(0.66, 0.86, 0.80), vec3f(1.35, 1.12, 0.66), smooth01(0.3, 0.9, g)), leafy); alb = mix(alb, mix(vec3f(2.05, 1.32, 0.24), vec3f(1.75, 0.78, 0.26), rust) * l_, gold * 0.82 * leafy); } if (kind == 17) { alb *= 0.65 + 0.7 * v.how.y; }
  let N0 = normalize(v.n); let N = normalize(N0 + vec3f(nn.x - 0.5, 0.0, 0.5 - nn.y) * 0.9); let light = sunAt(v.p, vec3f(0.0), ign(v.pos.xy)); let ao = v.more.y; let high = saturate(v.up / 22.0) * leafy;
  let q = leafLight(v, front, alb, select(nn.w, 0.0, bareTwig), max(0.35, nn.z), N, light, saturate(open + high * 0.55), ao); var o: Out; o.color = q; o.move_ = moved(v.now, v.was); return o;
}
// ---------- the shadow maps
struct S { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@group(2) @binding(0) var<uniform> SM: mat4x4f;
@vertex fn vsShadow(i: I) -> S { var s: S; let c = cos(i.how.x); let n = sin(i.how.x); let q = i.pos * i.at.w; let l = vec3f(q.x * c + q.z * n, q.y, q.z * c - q.x * n) + i.at.xyz; s.pos = SM * vec4f(sway(l, i.at.xyz, i.more.w, i.nor.w, F.eye.w, i.how.w, swayAt(i.at.xz), gustAt(i.at.xz)), 1.0); s.uv = i.uv; if (i.more.x * 255.0 > 7.5 && i.pos.y > 3.0 && fract(i.more.z * 7.13 + i.how.w * 3.7) < 0.56) { s.pos = vec4f(0.0, 0.0, 0.0, 1.0); } return s; } // a crown lets more light through than flat cards would
@fragment fn fsShadow(s: S) { if (textureSampleLevel(leafC, leafSmp, s.uv, 1.0).a < 0.36) { discard; } if (F.skyLow.w > 0.5 && !(s.uv.x > 0.75 && s.uv.y > 0.25 && s.uv.y < 0.5) && textureSampleLevel(leafN, leafSmp, s.uv, 0.0).w > 0.40) { discard; } }
