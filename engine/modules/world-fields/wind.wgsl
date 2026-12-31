// The steps that move the air, one after the other (see wind.hyb). Every step draws one triangle over a small picture
//#include common
@group(1) @binding(0) var inA: texture_2d_array<f32>;   // the air
@group(1) @binding(1) var inB: texture_2d_array<f32>;   // pressure, or how much flows out: two layers of four values, one for each height
@group(1) @binding(2) var inC: texture_2d<f32>;         // grass or trees as they were
@group(1) @binding(3) var<uniform> part: vec4f;         // first of the four layers, how much whirls are helped, dots of the far map
@group(1) @binding(4) var inD: texture_2d_array<f32>;   // how strongly the air turned one picture ago, packed like the pressure
@vertex fn vs(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f { return vec4f(f32((i << 1u) & 2u) * 2.0 - 1.0, f32(i & 2u) * 2.0 - 1.0, 0.0, 1.0); }
// pictures are used in a ring: a cell of the world keeps its dot while the window travels
fn worldCell(t: vec2i, mid: vec2f, cell: f32, n: i32) -> vec2i { let base = vec2i(floor(mid / cell)) - n / 2; let r = t - base; return base + (r % n + n) % n; }
fn inWindow(c: vec2i, mid: vec2f, cell: f32, n: i32) -> bool { let r = c - vec2i(floor(mid / cell)) + n / 2; return all(r >= vec2i(0)) && all(r < vec2i(n)); }
fn ring(t: vec2i, n: i32) -> vec2i { return (t % n + n) % n; }

// ---------- far: gusts that travel with the wind, long streaks with a sharp front
fn gusts(p: vec2f) -> vec4f {
  let s = max(W.flow.z, 0.01); let a = W.flow.xy / s; let q = p - W.way.xy; let u = dot(q, a); let v = dot(q, vec2f(-a.y, a.x)); let bow = noise2(v * 0.031 + 3.0, u * 0.007) * 9.0;
  let big = noise2((u + bow) * 0.030, v * 0.0125 + 11.0); let mid = noise2((u + bow * 0.6) * 0.083 + 40.0, v * 0.037); let small = noise2(u * 0.21 + 9.0, v * 0.13 + 70.0);
  let front = smooth01(-0.12, 0.42, big + 0.42 * mid); let k = W.flow.w; let f = 1.0 + k * (front * 1.25 - 0.72 + 0.34 * mid + 0.17 * small); let turn = k * (0.42 * noise2(u * 0.019 + 90.0, v * 0.021) + 0.28 * small); let c = cos(turn); let n = sin(turn);
  return vec4f(vec2f(a.x * c - a.y * n, a.x * n + a.y * c) * s * max(0.06, f), k * s * (0.12 + 0.2 * front), front);
}
@fragment fn fsGust(@builtin(position) pos: vec4f) -> @location(0) vec4f { let n = i32(part.z); let c = W.cell.w / f32(n); let w = worldCell(vec2i(pos.xy), W.mid.xy, c, n); return gusts((vec2f(w) + 0.5) * c); }

// ---------- near: the air as boxes that push each other
fn calm_(p: vec2f, h: f32) -> vec3f { let g = gustAt(p); let r = windRise(h); return vec3f(g.x * r, 0.0, g.y * r); }
struct Body { cover: f32, vel: vec3f, dust: f32 };
fn bodies(p: vec2f, h: f32) -> Body {
  var b: Body; b.cover = 0.0; b.vel = vec3f(0.0); b.dust = 0.0; let cell = W.cell.y;
  for (var i = 0; i < i32(W.how.w); i++) { let m = W.movers[i]; let d = p - m.at.xz; let f = m.ahead.xy; let q = vec3f(dot(d, f), h - m.half_.w, dot(d, vec2f(-f.y, f.x))); let e = abs(q) - m.half_.xyz; if (max(e.x, e.z) > 3.0) { continue; }
    let sd = max(e.x / cell, max(e.y / W.cell.z, e.z / cell)); let c = saturate(0.5 - sd) * m.at.w; if (c > b.cover) { b.cover = c; b.vel = m.vel.xyz; }
    // what the wheels tear out of the ground: two sources behind the rear axle, and a little at the front
    let side = abs(q.z) - m.half_.z * 0.86; let r = vec2f(q.x + m.half_.x * 0.72, side) / vec2f(0.62, 0.30); let r2 = vec2f(q.x - m.half_.x * 0.62, side) / vec2f(0.5, 0.26); let low = exp(-pow(max(h - 0.1, 0.0) / 0.42, 2.0)); let give = (exp(-dot(r, r)) + 0.22 * exp(-dot(r2, r2))) * low; let puff = max(0.0, 0.9 + 2.3 * noise2(W.way.w * 5.3 + sign(q.z) * 31.0, f32(i) * 7.0 + 2.0) + 1.2 * noise2(W.way.w * 13.0 + sign(q.z) * 11.0, 5.0)); b.dust += give * m.ahead.z * puff; // it comes in puffs
    if (give > 0.001 && b.cover < 0.5) { let j = saturate(give * m.ahead.w); b.vel = mix(b.vel, m.vel.xyz * 0.42 + vec3f(-f.x * 0.6, 1.0, -f.y * 0.6) * (1.0 + 0.10 * length(m.vel.xz)) + vec3f(-f.y, 0.0, f.x) * sign(q.z) * (0.5 + 0.05 * length(m.vel.xz)), step(b.cover, 0.01)); b.cover = max(b.cover, j * 0.35); } }
  return b;
}
fn air(c: vec2i, k: i32, n: i32) -> vec4f { return textureLoad(inA, ring(c, n), clamp(k, 0, 7), 0); }
fn carried(p: vec2f, h: f32) -> vec4f { let k = clamp(h / W.cell.z - 0.5, 0.0, LAYERS - 1.001); let i = i32(k); let uv = p / (W.cell.x * W.cell.y); return mix(textureSampleLevel(inA, wrapSmp, uv, i, 0.0), textureSampleLevel(inA, wrapSmp, uv, i + 1, 0.0), k - f32(i)); }
fn crisp(p: vec2f, k: i32) -> vec4f { // a sharper look between the boxes, five reads: whirls live much longer than with the plain one
  let n = W.cell.x; let q = p / W.cell.y; let c = floor(q - 0.5) + 0.5; let f = q - c; let w0 = f * (-0.5 + f * (1.0 - 0.5 * f)); let w1 = 1.0 + f * f * (-2.5 + 1.5 * f); let w2 = f * (0.5 + f * (2.0 - 1.5 * f)); let w3 = f * f * (-0.5 + 0.5 * f); let w12 = w1 + w2; let a = (c - 1.0) / n; let b = (c + w2 / w12) / n; let d = (c + 2.0) / n;
  let m = textureSampleLevel(inA, wrapSmp, b, k, 0.0); let s = m * w12.x * w12.y + textureSampleLevel(inA, wrapSmp, vec2f(b.x, a.y), k, 0.0) * w12.x * w0.y + textureSampleLevel(inA, wrapSmp, vec2f(a.x, b.y), k, 0.0) * w0.x * w12.y + textureSampleLevel(inA, wrapSmp, vec2f(d.x, b.y), k, 0.0) * w3.x * w12.y + textureSampleLevel(inA, wrapSmp, vec2f(b.x, d.y), k, 0.0) * w12.x * w3.y;
  let r = s / (w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y); return vec4f(r.xyz, clamp(r.w, m.w * 0.5, m.w * 1.6 + 0.02));
}
fn turned(t: vec2i, k: i32, n: i32) -> f32 { if (k < 0 || k > 7) { return 0.0; } return textureLoad(inD, ring(t, n), k / 4, 0)[k % 4]; }
fn flowOn(t: vec2i, k: i32) -> vec4f {
  let n = i32(W.cell.x); let cell = W.cell.y; let c = worldCell(t, W.mid.xy, cell, n); let p = (vec2f(c) + 0.5) * cell; let h = (f32(k) + 0.5) * W.cell.z; let rest = calm_(p, h); let dt = W.way.z;
  let e = max(abs(p.x - W.mid.x), abs(p.y - W.mid.y)) / (f32(n) * cell * 0.5); if (W.how.x > 0.5 || e > 0.965 || !inWindow(c, W.mid.zw, cell, n)) { return vec4f(rest, 0.0); }
  let v0 = air(c, k, n).xyz; let v1 = carried(p - v0.xz * dt * 0.5, max(0.04, h - v0.y * dt * 0.5)).xyz; let back = p - v1.xz * dt; let hb = clamp((h - v1.y * dt) / W.cell.z - 0.5, 0.0, LAYERS - 1.001); let i = i32(hb); let plain = carried(back, max(0.02, h - v1.y * dt)); var s = mix(plain, mix(crisp(back, i), crisp(back, i + 1), hb - f32(i)), smooth01(0.6, 2.2, length(plain.xyz - rest) + plain.w * 4.0)); // half a step first, then the whole one; the sharp look only where a wake or dust is
  // whirls are kept from fading: a small push around each of them, towards where the air turns most
  let wx = air(c + vec2i(1, 0), k, n).xyz - air(c - vec2i(1, 0), k, n).xyz; let wz = air(c + vec2i(0, 1), k, n).xyz - air(c - vec2i(0, 1), k, n).xyz; let wy = (air(c, k + 1, n).xyz - air(c, k - 1, n).xyz) * cell / W.cell.z; let curl = vec3f(wy.z - wz.y, wz.x - wx.z, wx.y - wy.x) / (2.0 * cell);
  let g = vec3f(turned(c + vec2i(1, 0), k, n) - turned(c - vec2i(1, 0), k, n), (turned(c, k + 1, n) - turned(c, k - 1, n)) * cell / W.cell.z, turned(c + vec2i(0, 1), k, n) - turned(c - vec2i(0, 1), k, n)); let away = min(length(s.xyz - rest), 6.0); s = vec4f(s.xyz + cross(g / (length(g) + 0.35), curl) * cell * part.y * dt * saturate(away * 0.7 - 0.9), s.w);
  s = vec4f(mix(s.xyz, rest, 1.0 - exp(-dt / W.how.y * (1.0 + 2.5 * smooth01(0.75, 0.96, e)))), s.w * exp(-dt / W.how.z)); if (k == 0) { s = vec4f(s.x * (1.0 - dt * 0.9), s.y, s.z * (1.0 - dt * 0.9), s.w * (1.0 - dt * 0.25)); } // the ground holds the lowest layer back
  let b = bodies(p, h); return vec4f(mix(clamp(s.xyz, vec3f(-45.0), vec3f(45.0)), b.vel, b.cover), clamp(s.w + b.dust * dt, 0.0, 6.0));
}
struct Four { @location(0) a: vec4f, @location(1) b: vec4f, @location(2) c: vec4f, @location(3) d: vec4f };
@fragment fn fsFlow(@builtin(position) pos: vec4f) -> Four { let t = vec2i(pos.xy); let o = i32(part.x); var f: Four; f.a = flowOn(t, o); f.b = flowOn(t, o + 1); f.c = flowOn(t, o + 2); f.d = flowOn(t, o + 3); return f; }

struct Two { @location(0) a: vec4f, @location(1) b: vec4f };
@fragment fn fsOut(@builtin(position) pos: vec4f) -> Four { // a, b: how much more leaves each box than comes in; c, d: how strongly the air turns there
  let n = i32(W.cell.x); let t = vec2i(pos.xy); var here: array<vec3f, 8>; var ex: array<vec3f, 8>; var ez: array<vec3f, 8>; for (var k = 0; k < 8; k++) { here[k] = air(t, k, n).xyz; ex[k] = air(t + vec2i(1, 0), k, n).xyz - air(t - vec2i(1, 0), k, n).xyz; ez[k] = air(t + vec2i(0, 1), k, n).xyz - air(t - vec2i(0, 1), k, n).xyz; }
  var d: array<f32, 8>; var w: array<f32, 8>; for (var k = 0; k < 8; k++) { let above = here[min(k + 1, 7)]; let below = select(here[max(k - 1, 0)], here[0] * vec3f(1.0, -1.0, 1.0), k == 0); let ey = (above - below) / (2.0 * W.cell.z); d[k] = (ex[k].x + ez[k].z) / (2.0 * W.cell.y) + ey.y; let c = 1.0 / (2.0 * W.cell.y); w[k] = length(vec3f(ey.z - ez[k].y * c, (ez[k].x - ex[k].z) * c, ex[k].y * c - ey.x)); }
  var o: Four; o.a = vec4f(d[0], d[1], d[2], d[3]); o.b = vec4f(d[4], d[5], d[6], d[7]); o.c = vec4f(w[0], w[1], w[2], w[3]); o.d = vec4f(w[4], w[5], w[6], w[7]); return o;
}
// pressure that makes up for it, a little better with every round. inB: pressure, inA here: what leaves
@fragment fn fsPress(@builtin(position) pos: vec4f) -> Two {
  let n = i32(W.cell.x); let t = vec2i(pos.xy); let ax = 1.0 / (W.cell.y * W.cell.y); let ay = 1.0 / (W.cell.z * W.cell.z); var o: Two;
  let c = worldCell(t, W.mid.xy, W.cell.y, n); let e = c - vec2i(floor(W.mid.xy / W.cell.y)) + n / 2; if (any(e < vec2i(1)) || any(e > vec2i(n - 2))) { o.a = vec4f(0.0); o.b = vec4f(0.0); return o; }
  let r = ring(t + vec2i(1, 0), n); let l = ring(t - vec2i(1, 0), n); let u = ring(t + vec2i(0, 1), n); let d = ring(t - vec2i(0, 1), n);
  let a0 = textureLoad(inB, t, 0, 0); let b0 = textureLoad(inB, t, 1, 0); let sa = textureLoad(inB, r, 0, 0) + textureLoad(inB, l, 0, 0) + textureLoad(inB, u, 0, 0) + textureLoad(inB, d, 0, 0); let sb = textureLoad(inB, r, 1, 0) + textureLoad(inB, l, 1, 0) + textureLoad(inB, u, 1, 0) + textureLoad(inB, d, 1, 0);
  let ua = vec4f(a0.yzw, b0.x) + vec4f(a0.x, a0.xyz); let ub = vec4f(b0.yzw, 0.0) + vec4f(a0.w, b0.xyz); let q = 1.0 / (4.0 * ax + 2.0 * ay); o.a = mix(a0, (sa * ax + ua * ay - textureLoad(inA, t, 0, 0)) * q, part.x); o.b = mix(b0, (sb * ax + ub * ay - textureLoad(inA, t, 1, 0)) * q, part.x); return o; // part.x: the strength of this round
}
fn pressure(t: vec2i, k: i32, n: i32) -> f32 { if (k > 7) { return 0.0; } let j = max(k, 0); return textureLoad(inB, ring(t, n), j / 4, 0)[j % 4]; }
fn pushed(t: vec2i, k: i32) -> vec4f {
  let n = i32(W.cell.x); let v = air(t, k, n); let c = worldCell(t, W.mid.xy, W.cell.y, n); let p = (vec2f(c) + 0.5) * W.cell.y; let g = vec3f((pressure(t + vec2i(1, 0), k, n) - pressure(t - vec2i(1, 0), k, n)) / (2.0 * W.cell.y), (pressure(t, k + 1, n) - pressure(t, k - 1, n)) / (2.0 * W.cell.z), (pressure(t + vec2i(0, 1), k, n) - pressure(t - vec2i(0, 1), k, n)) / (2.0 * W.cell.y));
  let e = max(abs(p.x - W.mid.x), abs(p.y - W.mid.y)) / (f32(n) * W.cell.y * 0.5); return vec4f(clamp(v.xyz - g * (1.0 - smooth01(0.9, 0.97, e)), vec3f(-45.0), vec3f(45.0)), v.w);
}
@fragment fn fsPush(@builtin(position) pos: vec4f) -> Four { let t = vec2i(pos.xy); let o = i32(part.x); var f: Four; f.a = pushed(t, o); f.b = pushed(t, o + 1); f.c = pushed(t, o + 2); f.d = pushed(t, o + 3); return f; }

// ---------- grass: a springy lean for every quarter of a metre
@fragment fn fsBend(@builtin(position) pos: vec4f) -> @location(0) vec4f {
  let n = i32(textureDimensions(inC).x); let wide = W.cell.x * W.cell.y; let cell = wide / f32(n); let c = worldCell(vec2i(pos.xy), W.mid.xy, cell, n); let p = (vec2f(c) + 0.5) * cell; let w = windAt(p, 0.55); let own = f32((c.x * 7 + c.y * 13) & 15) / 15.0; let q = W.way.w; let v = w.xz + vec2f(noise2(p.x * 0.7 + q * 1.9, p.y * 0.7), noise2(p.y * 0.7 - q * 1.7, p.x * 0.7 + 5.0)) * w.w * 1.1; let far = gustAt(p).xy * windRise(0.55); var goal = leanOf(v + (w.xz - far) * part.w); // what a car does to the air counts more for the grass: a blade feels the short push more than the steady wind
  if (W.how.x > 0.5 || !inWindow(c, W.mid.zw, cell, n)) { return vec4f(goal, 0.0, 0.0); } var s = textureLoad(inC, vec2i(pos.xy), 0); var stiff = 7.0 + 3.5 * own;
  for (var i = 0; i < i32(W.how.w); i++) { let m = W.movers[i]; let d = p - m.at.xz; let f = m.ahead.xy; let u = dot(d, f); let r = vec2f(-f.y, f.x); let k = dot(d, r); let e = max(abs(u) - m.half_.x, abs(k) - m.half_.z); if (e < 0.25 && m.at.w > 0.5) { let on = 1.0 - smooth01(-0.05, 0.25, e); goal = mix(goal, (r * sign(k) * 0.55 + f * 0.95) * 1.25, on); stiff = mix(stiff, 26.0, on); } }
  let dt = W.way.z * 0.5; for (var k = 0; k < 2; k++) { let a = (goal - s.xy) * stiff * stiff - s.zw * 2.0 * 0.24 * stiff; s = vec4f(s.xy, s.zw + a * dt); s = vec4f(s.xy + s.zw * dt, s.zw); } let l = length(s.xy); if (l > 1.5) { s = vec4f(s.xy * 1.5 / l, s.zw * 0.6); } return s;
}
// ---------- trees: heavy, slow, each with its own beat. 1 stands for a strong wind
@fragment fn fsSway(@builtin(position) pos: vec4f) -> @location(0) vec4f {
  let n = i32(textureDimensions(inC).x); let cell = W.cell.w / f32(n); let c = worldCell(vec2i(pos.xy), W.mid.xy, cell, n); let g = gustAt((vec2f(c) + 0.5) * cell).xy; let goal = g * length(g) / 150.0; if (W.how.x > 0.5 || !inWindow(c, W.mid.zw, cell, n)) { return vec4f(goal, 0.0, 0.0); }
  var s = textureLoad(inC, vec2i(pos.xy), 0); let own = f32((c.x * 5 + c.y * 11) & 7) / 7.0; let w = 1.5 + 1.1 * own; let dt = W.way.z; let a = (goal - s.xy) * w * w - s.zw * 2.0 * 0.13 * w; let v = s.zw + a * dt; return vec4f(s.xy + v * dt, v);
}
// ---------- to look at it: the near air from above. Left: speed as colour (red east, green up, blue north; grey is still) at part.y metres; right: dust above, lean of the grass below
struct Seen { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vsShow(@builtin(vertex_index) i: u32) -> Seen { var s: Seen; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); s.uv = vec2f(q.x, 1.0 - q.y); s.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return s; }
@fragment fn fsShow(s: Seen) -> @location(0) vec4f {
  let side = i32(s.uv.x * 3.0); let q = vec2f(fract(s.uv.x * 3.0), s.uv.y); let p = W.mid.xy + (q - 0.5) * W.cell.x * W.cell.y * 0.9; let a = windAt(p, 0.6); if (side == 0) { return vec4f(vec3f(0.5) + a.xyz * vec3f(0.05, 0.12, 0.05), 1.0); }
  if (side == 1) { let b = windAt(p, 1.6); return vec4f(vec3f(length(b.xz) / 18.0, max(b.y, 0.0) / 5.0, max(-b.y, 0.0) / 5.0) , 1.0); } if (q.y < 0.5) { return vec4f(vec3f(dustAt(W.mid.xy + (vec2f(q.x, q.y * 2.0) - 0.5) * W.cell.x * W.cell.y * 0.9, 0.7) * 0.6), 1.0); } return vec4f(vec3f(0.5) + vec3f(bendAt(W.mid.xy + (vec2f(q.x, q.y * 2.0 - 1.0) - 0.5) * W.cell.x * W.cell.y * 0.9), 0.0).xzy * 0.5, 1.0);
}
