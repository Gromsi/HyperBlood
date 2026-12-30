// Fallen and falling leaves as thin plates in the shared wind: they glide, flutter, tumble, lie down, and rise again when a car tears the air away over them
//#include common
@group(1) @binding(0) var placeT: texture_2d<f32>;  // place xyz, turning speed (two numbers in one)
@group(1) @binding(1) var speedT: texture_2d<f32>;  // speed xyz, 1 flying 0 lying
@group(1) @binding(2) var faceT: texture_2d<f32>;   // which way the face looks xyz, turn around that
@group(1) @binding(3) var leafC: texture_2d<f32>;
@group(1) @binding(4) var leafN: texture_2d<f32>;
@group(1) @binding(5) var leafSmp: sampler;
struct State { @location(0) place: vec4f, @location(1) speed: vec4f, @location(2) face: vec4f };
fn axis(n: vec3f) -> vec3f { let s = select(-1.0, 1.0, n.z >= 0.0); let a = -1.0 / (s + n.z); return vec3f(1.0 + s * n.x * n.x * a, s * n.x * n.y * a, -s * n.x); }
fn pack(w: vec2f) -> f32 { let q = clamp(floor(w * 24.0 + 1024.5), vec2f(0.0), vec2f(2047.0)); return q.x * 2048.0 + q.y; }
fn unpack(x: f32) -> vec2f { let a = floor(x / 2048.0); return (vec2f(a, x - a * 2048.0) - 1024.0) / 24.0; }
fn chance(i: vec2i, k: i32) -> vec4f { let h = hash2(i.x * 131 + k * 7919, i.y * 57 + k * 104729); let g = hash2(i.y * 31 + k * 13, i.x * 17 - k); return vec4f(f32(h & 0xffffu), f32(h >> 16u), f32(g & 0xffffu), f32(g >> 16u)) / 65535.0; }
const NEAR = 58.0; // the square around the middle in which leaves live
fn floorAt(p: vec2f, own: f32) -> f32 { let r = roadAt(p); return groundAt(p) + 0.012 + r.y * 0.62 * own * own * step(0.12, r.y); } // some hang in the grass
fn start(i: vec2i, k: i32) -> State { // somewhere on the ground, most of them near the trees and on the track
  var s: State; var p = vec2f(0.0); for (var j = 0; j < 5; j++) { let c = chance(i, k * 8 + j); p = W.mid.xy + (c.xy - 0.5) * NEAR; let r = roadAt(p); let want = 0.10 + 0.9 * exp(-pow((r.x + 5.5) / 7.0, 2.0)) + 0.55 * exp(-pow((abs(r.x) - 1.0) / 1.1, 2.0)); if (c.z < want) { break; } } let c = chance(i, k * 8 + 6);
  s.place = vec4f(p.x, floorAt(p, chance(i, 1).x), p.y, pack(vec2f(0.0))); s.speed = vec4f(0.0); s.face = vec4f(normalize(vec3f(c.x - 0.5, 1.3, c.y - 0.5)), c.z * 6.2832); return s;
}
fn drop(i: vec2i, k: i32) -> State { // lets go of its twig
  var s: State; var p = vec2f(0.0); var ok = false; for (var j = 0; j < 6; j++) { let c = chance(i, k * 8 + j); p = W.mid.xy + (c.xy - 0.5) * NEAR; let r = roadAt(p); if (r.x > -15.0 && r.x < -1.0 && c.z < 0.35 + gustAt(p).z * 0.4) { ok = true; break; } } if (!ok) { return start(i, k); } let c = chance(i, k * 8 + 7);
  s.place = vec4f(p.x, groundAt(p) + 3.5 + 11.0 * c.x, p.y, pack((c.yz - 0.5) * 8.0)); s.speed = vec4f(windAt(p, 6.0).xyz * 0.5, 1.0); s.face = vec4f(normalize(vec3f(c.y - 0.5, c.z - 0.3, c.w - 0.5)), c.x * 6.2832); return s;
}
@vertex fn vsFull(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f { return vec4f(f32((i << 1u) & 2u) * 2.0 - 1.0, f32(i & 2u) * 2.0 - 1.0, 0.0, 1.0); }
@fragment fn fsStep(@builtin(position) pos: vec4f) -> State {
  let i = vec2i(pos.xy); let frame = i32(F.jit.z); if (W.how.x > 0.5) { return start(i, 3); } let place = textureLoad(placeT, i, 0); let was = textureLoad(speedT, i, 0); let face = textureLoad(faceT, i, 0); var p = place.xyz; let me = chance(i, 1); let luck = chance(i, frame + 100);
  let off = p.xz - W.mid.xy; if (any(abs(off) > vec2f(NEAR * 0.5 + 2.0))) { return start(i, frame + 11); }
  var s: State; let low = floorAt(p.xz, me.x); let dt = W.way.z;
  if (was.w < 0.5) { // lying: a strong enough draught lifts it. Its own place in the grass decides how strong
    let h = max(0.12, p.y - groundAt(p.xz) + 0.10); let a = windAt(p.xz, h); let hold = 2.6 + 3.8 * me.y + 5.0 * step(0.12, roadAt(p.xz).y); let pull = length(a.xyz) + 2.5 * max(0.0, a.y); if (pull > hold) { let c = luck - 0.5; s.place = vec4f(p.x, p.y + 0.03, p.z, pack(c.xy * 30.0)); s.speed = vec4f(a.xyz * 0.45 + vec3f(c.x, 0.55 + 0.35 * luck.z, c.y) * min(pull * 0.35, 4.0), 1.0); s.face = face; return s; }
    if (luck.w < dt * 0.030 * (0.4 + W.flow.w) && luck.x < 0.8) { return drop(i, frame + 31); } s.place = place; s.speed = was; s.face = face; return s; }
  var v = was.xyz; var n = face.xyz; let w2 = unpack(place.w); let a1 = axis(n); var w = a1 * w2.x + cross(n, a1) * w2.y; var turn = face.w; let L = 0.055 + 0.03 * me.z; let sub = 3; let h = dt / f32(sub); let ground = groundAt(p.xz);
  let air_ = windAt(p.xz, max(0.05, p.y - ground)); let rough = swirl(p * 1.6, F.eye.w) * (0.10 + 0.55 * air_.w * 0.4); let air = air_.xyz + rough;
  for (var k = 0; k < sub; k++) {
    let rel = air - v; let q = length(rel); let sn = dot(rel, n); let along = rel - n * sn; let lift = n * sn * q * (4.4 + 1.6 * me.w); let slide = along * q * 0.42; v += (lift + slide + vec3f(0.0, -9.81, 0.0)) * h;
    let la = length(along); if (la > 1e-3) { let lead = -along / la; let arm = lead * (0.24 * la / max(q, 1e-3)); w += cross(arm, lift) * (11.0 / L * 0.55) * h; } // the air grips the leading edge first: that is what makes it flutter
    w += cross(n, vec3f(me.x - 0.5, 0.0, me.y - 0.5)) * 5.0 * q * h; let lw = length(w); w -= w * min(0.9, (2.2 + 0.16 * lw + 1.1 * q) * h); if (lw > 38.0) { w *= 38.0 / lw; } w -= n * dot(w, n); n = normalize(n + cross(w, n) * h); turn += (me.z - 0.5) * q * 2.4 * h; p += v * h;
  }
  let lowest = floorAt(p.xz, me.x); if (p.y < lowest) { p.y = lowest; let slow = length(v.xz); let gust = length(air_.xz); if (slow < 1.4 && gust < 2.4 + 2.0 * me.y) { s.place = vec4f(p, pack(vec2f(0.0))); s.speed = vec4f(0.0); s.face = vec4f(normalize(vec3f(n.x * 0.25, abs(n.y) + 0.6, n.z * 0.25)), turn); return s; } v = vec3f(v.x * 0.72, abs(v.y) * 0.25 + 0.15 * gust * luck.x, v.z * 0.72); w = w * 0.6 + (luck.xyz - 0.5) * 14.0; w -= n * dot(w, n); } // skips over the ground
  let a2 = axis(n); s.place = vec4f(p, pack(vec2f(dot(w, a2), dot(w, cross(n, a2))))); s.speed = vec4f(clamp(v, vec3f(-30.0), vec3f(30.0)), 1.0); s.face = vec4f(n, fract(turn / 6.2832) * 6.2832); return s;
}
struct V { @builtin(position) pos: vec4f, @location(0) p: vec3f, @location(1) n: vec3f, @location(2) uv: vec2f, @location(3) now: vec4f, @location(4) was: vec4f, @location(5) own: vec4f };
@vertex fn vs(@builtin(vertex_index) vi: u32, @builtin(instance_index) ii: u32) -> V { // a strip of three pieces, curled a little
  var v: V; let n_ = textureDimensions(placeT).x; let i = vec2i(i32(ii % n_), i32(ii / n_)); let a = textureLoad(placeT, i, 0); let b = textureLoad(speedT, i, 0); let f = textureLoad(faceT, i, 0); let me = chance(i, 1); let six = array<vec2f, 6>(vec2f(0.0, -1.0), vec2f(1.0, -1.0), vec2f(0.0, 1.0), vec2f(0.0, 1.0), vec2f(1.0, -1.0), vec2f(1.0, 1.0))[vi % 6u]; let s = (f32(vi / 6u) + six.x) / 3.0 - 0.5; let c = six.y;
  let n = normalize(f.xyz); let ax = axis(n); let ay = cross(n, ax); let t = ax * cos(f.w) + ay * sin(f.w); let u = cross(n, t); let L = 0.058 + 0.034 * me.z; let curl = (0.5 + me.y) * 0.9; let l = t * s * L + u * c * L * 0.5 * (1.0 - 0.18 * curl) + n * (curl * L * (s * s * 0.9 - 0.10) + abs(c) * L * 0.10 * curl); let far = length(a.xyz - F.eye.xyz); let grow = 1.0 + saturate((far - 14.0) / 30.0) * 0.5;
  v.p = a.xyz + l * grow; v.n = normalize(n - t * s * 1.6 * curl - u * c * 0.12 * curl); let g = array<vec2f, 8>(vec2f(0.19, 0.20), vec2f(0.52, 0.16), vec2f(0.82, 0.22), vec2f(0.17, 0.51), vec2f(0.51, 0.50), vec2f(0.83, 0.54), vec2f(0.32, 0.82), vec2f(0.70, 0.83))[i32(me.w * 7.99)]; /* where the eight leaves lie on their sheet (bake_leaf.wgsl, fallen) */ v.uv = vec2f(0.75, 0.75) + (g + vec2f(s, c * 0.5) * 0.33) * 0.25; v.own = vec4f(me.xy, roadAt(a.xz).z, b.w); v.pos = F.vp * vec4f(v.p, 1.0); v.now = F.vpNow * vec4f(v.p, 1.0); v.was = F.vpWas * vec4f(v.p - b.xyz * F.jit.w, 1.0); return v;
}
@fragment fn fs(v: V) -> Out {
  let c = textureSample(leafC, leafSmp, v.uv); let lod = max(0.0, log2(max(length(dpdx(v.uv)), length(dpdy(v.uv))) * 2048.0)); if (c.a * (1.0 + 0.25 * lod) < 0.4) { discard; } let nn = textureSample(leafN, leafSmp, v.uv); let to = normalize(F.eye.xyz - v.p); var N = normalize(v.n); let s_ = sign(dot(N, to)); N *= s_;
  var alb = pow(c.rgb, vec3f(2.2)) * mix(vec3f(0.95, 0.92, 0.72), vec3f(0.95, 0.66, 0.46), step(0.62, v.own.x)) * 0.85; let light = max(0.0, sunOne(v.p + F.sun.xyz * 0.03)); let sun = F.sunCol.rgb * F.sun.w * light; let nl = dot(N, F.sun.xyz); let back = pow(saturate(dot(-to, F.sun.xyz)), 3.0); let through = pow(alb, vec3f(0.85)) * vec3f(1.2, 0.95, 0.4) * nn.w; let ao = mix(0.55, 1.0, v.own.w); let amb = hemi(N, v.own.z) * ao;
  var col = alb / PI * sun * (saturate(nl) * 0.9 + 0.06) + through / PI * sun * (0.95 * saturate(-nl) + 0.2 + 0.9 * back) + (alb + through * 0.25) * amb + ggx(N, to, F.sun.xyz, 0.4, vec3f(0.04)) * sun * 0.5; var o: Out; o.color = vec4f(col, 0.1); o.move_ = moved(v.now, v.was); return o;
}
