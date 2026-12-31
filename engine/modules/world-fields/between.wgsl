// between.wgsl : a picture nobody drew. The last finished one is moved on by half a step, along the way each dot is moving (between.hyb). Needs nothing from the game but what is bound here
struct Way { inv: mat4x4f, now: mat4x4f, was: mat4x4f, size: vec4f /* drawn dots, one over them */, opt: vec4f /* depth of the empty sky, number of rugs, part of a step, - */, rug: array<mat4x4f, 8> /* two for each: from the world onto it, from it to where it was */, rim: array<vec4f, 4> /* how wide its soft edge is, one over parts of its half sides */ };
struct Things { box: array<mat4x4f, 384> /* three for each: from its box into the world, back, and from its box to where it was */ };
@group(0) @binding(0) var<uniform> W: Way;
@group(0) @binding(1) var edgeSmp: sampler;
@group(0) @binding(2) var aT: texture_2d<f32>; // the last picture
@group(0) @binding(3) var bT: texture_2d<f32>; // how the world moves (fsCarry)
@group(0) @binding(4) var cT: texture_2d<f32>; // how each dot moves
@group(0) @binding(5) var depthT: texture_depth_2d;
@group(0) @binding(6) var<uniform> T: Things;
@group(0) @binding(7) var nT: texture_2d<f32>; // the large thing nearest to each square of four dots: how it moves, how far it is, in squares
struct Old { eye: mat4x4f /* of the drawn picture before the last one */, opt: vec4f /* 1: there is a small copy of it. yzw: how far the point has moved since then from which the game counts its places */ };
@group(1) @binding(0) var<uniform> O: Old;
@group(1) @binding(1) var keptT: texture_2d<f32>; // the last picture, a quarter as wide and high
@group(1) @binding(2) var olderT: texture_2d<f32>; // the drawn one before it, just as small
@group(1) @binding(3) var mirrorT: texture_2d<f32>; // where the light on the ground is mirrored (fsMirror)
struct V { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) i: u32) -> V { var v: V; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); v.uv = vec2f(q.x, 1.0 - q.y); v.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); return v; }
fn moved(now: vec4f, was: vec4f) -> vec2f { return (now.xy / now.w - was.xy / was.w) * vec2f(0.5, -0.5); }
fn placeOf(i: vec2i) -> vec4f { let d = textureLoad(depthT, i, 0); let z = select(max(d, 2e-6), min(d, 0.999998), W.opt.x > 0.5); let at = (vec2f(i) + 0.5) * W.size.zw; let q = W.inv * vec4f(at.x * 2.0 - 1.0, 1.0 - at.y * 2.0, z, 1.0); return vec4f(q.xyz / q.w, 1.0); }
// only for a game that does not draw its own picture of movement: first the world that stands still, from the depth and the eye
@fragment fn fsMoves(v: V) -> @location(0) vec4f { let p = placeOf(vec2i(v.pos.xy)); return vec4f(moved(W.now * p, W.was * p), 0.0, 1.0); }
// then a box round everything that goes its own way, only where it stands in the picture. What of the depth lies outside the box shows nothing (by blending: `discard` can break Apple's compiler)
struct B { @builtin(position) pos: vec4f, @interpolate(flat) @location(0) k: u32 };
@vertex fn vsThing(@builtin(vertex_index) i: u32, @builtin(instance_index) k: u32) -> B {
  var c = array<u32, 36>(0u, 1u, 3u, 0u, 3u, 2u, 4u, 5u, 7u, 4u, 7u, 6u, 0u, 1u, 5u, 0u, 5u, 4u, 2u, 3u, 7u, 2u, 7u, 6u, 0u, 2u, 6u, 0u, 6u, 4u, 1u, 3u, 7u, 1u, 7u, 5u); let n = c[i]; var v: B;
  v.pos = W.now * (T.box[k * 3u] * vec4f(vec3f(f32(n & 1u), f32((n >> 1u) & 1u), f32((n >> 2u) & 1u)) * 2.0 - 1.0, 1.0)); v.k = k; return v;
}
@fragment fn fsThing(v: B) -> @location(0) vec4f { let p = placeOf(vec2i(v.pos.xy)); let q = T.box[v.k * 3u + 1u] * p; let inside = all(abs(q.xyz) <= vec3f(1.0)); return vec4f(moved(W.now * p, W.was * (T.box[v.k * 3u + 2u] * vec4f(q.xyz, 1.0))), 0.0, select(0.0, 1.0, inside)); }
fn curve(t: texture_2d<f32>, uv: vec2f) -> vec3f { // a sharp look between the dots, 5 reads
  let s = vec2f(textureDimensions(t)); let p = uv * s; let c = floor(p - 0.5) + 0.5; let f = p - c; let w0 = 0.5 * f * (f * (2.0 - f) - 1.0); let w1 = 1.0 + f * f * (-2.5 + 1.5 * f); let w2 = f * (0.5 + f * (2 + -1.5 * f)); let w3 = 0.5 * f * f * (f - 1.0); let w12 = w1 + w2; let q0 = (c - 1.0) / s; let q3 = (c + 2.0) / s; let q12 = (c + w2 / w12) / s;
  let a = textureSampleLevel(t, edgeSmp, vec2f(q12.x, q0.y), 0.0).rgb * w12.x * w0.y + textureSampleLevel(t, edgeSmp, vec2f(q0.x, q12.y), 0.0).rgb * w0.x * w12.y + textureSampleLevel(t, edgeSmp, q12, 0.0).rgb * w12.x * w12.y + textureSampleLevel(t, edgeSmp, vec2f(q3.x, q12.y), 0.0).rgb * w3.x * w12.y + textureSampleLevel(t, edgeSmp, vec2f(q12.x, q3.y), 0.0).rgb * w12.x * w3.y;
  return max(vec3f(0.0), a / (w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y));
}
// a game may add 8 to the first number to mark water: real movement never comes near
fn moveHere(uv: vec2f, o: vec2f) -> vec2f { let i = clamp(vec2i(uv * W.size.xy + o), vec2i(0), vec2i(W.size.xy) - 1); let m = textureLoad(cT, i, 0).xy; return vec2f(m.x - 8.0 * step(4.0, m.x), m.y); }
// how the dot moves, and 1 if that is not what its distance and the eye say: then it goes its own way. Near leaves rush by faster than the wood behind them, that alone is no way of their own
fn goes(uv: vec2f, o: vec2f) -> vec3f { let i = clamp(vec2i(uv * W.size.xy + o), vec2i(0), vec2i(W.size.xy) - 1); let p = placeOf(i); let e = moved(W.now * p, W.was * p); let m = moveHere(uv, o); return vec3f(m, step(least() + 0.30 * length(e * W.size.xy), length((m - e) * W.size.xy))); }
// first, in squares of four dots: how the world that stands still moves past the eye. Worked out from the depth and evened out, so a tuft of grass goes on as one piece and does not fall into sand. What is nearer counts more: a leaf takes the few dots round it along, else it would be torn between its own way and that of the wood behind
// a rug is a piece of ground round a thing: shadow, glow and mirrored lamps lie on it and travel with the thing, not with the street. xy: how the dot moves there, z: how much it counts, soft to the edge
fn onRug(p: vec4f, c: vec4f) -> vec3f { var best = vec3f(0.0); for (var k = 0; k < i32(W.opt.y); k++) { let q = W.rug[k * 2] * p; let e = vec3f(1.0) - abs(q.xyz); if (min(e.x, min(e.y, e.z)) <= 0.0) { continue; } let s = saturate(e.xz * W.rim[k].xy); let t = s * s * (3.0 - 2.0 * s); let w = t.x * t.y; if (w > best.z) { best = vec3f(moved(c, W.was * (W.rug[k * 2 + 1] * vec4f(q.xyz, 1.0))), w); } } return best; } // where two lie over each other the one that counts more
/// how the world that stands still moves at this dot, by its depth; z: 1 if the dot belongs to a thing that goes its own way
fn standsAt(uv: vec2f) -> vec3f { let i = clamp(vec2i(uv * W.size.xy), vec2i(0), vec2i(W.size.xy) - 1); let p = placeOf(i); let e = moved(W.now * p, W.was * p); let m = moveHere(uv, vec2f(0.0)); return vec3f(e, step(least() + 0.30 * length(e * W.size.xy), length((m - e) * W.size.xy))); }
/// the same with the rugs: ground that travels with a thing
fn lies(uv: vec2f) -> vec2f { let i = clamp(vec2i(uv * W.size.xy), vec2i(0), vec2i(W.size.xy) - 1); let p = placeOf(i); let c = W.now * p; let m = moved(c, W.was * p); if (W.opt.y < 0.5) { return m; } let g = onRug(p, c); return mix(m, g.xy, g.z); }
/// how something would move that stands in this line of sight at depth d
fn inLine(uv: vec2f, d: f32) -> vec2f { let q = W.inv * vec4f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, d, 1.0); let p = vec4f(q.xyz / q.w, 1.0); return moved(W.now * p, W.was * p); }
/// twelve dots round a place: how they move on the whole, what is nearer counts more; z: how many neighbours among them (17 pairs) do not go together. A clean edge parts about five, blades and leaves far more
fn crowd(uv: vec2f, m0: vec2f) -> vec3f { let top = vec2i(W.size.xy) - 1; var m: array<vec2f, 12>; var s = vec2f(0.0); var w = 0.0; var nearest = 0.0; var far: array<f32, 12>;
  for (var k = 0; k < 12; k++) { let o = vec2f(f32(k % 4) - 1.5, f32(k / 4) - 1.0) * vec2f(5.0, 6.0); let p = placeOf(clamp(vec2i(uv * W.size.xy + o), vec2i(0), top)); let c = W.now * p; m[k] = moved(c, W.was * p); let real = moveHere(uv, o); let own = length((real - m[k]) * W.size.xy) > least() + 0.30 * length(m[k] * W.size.xy); far[k] = select(1.0 / max(c.w, 0.01), -1.0, own); nearest = max(nearest, far[k]); if (!own && W.opt.y > 0.5) { let g = onRug(p, c); m[k] = mix(m[k], g.xy, g.z); } }
  for (var k = 0; k < 12; k++) { let q = select(pow(max(far[k], 0.0) / max(nearest, 1e-9), 3.0), select(0.0, 1.0, nearest <= 0.0), far[k] < 0.0); s += m[k] * q; w += q; }
  var parted = 0.0; for (var k = 0; k < 12; k++) { if (k % 4 < 3 && !near(m[k], m[k + 1], m0, 1e9)) { parted += 1.0; } if (k < 8 && !near(m[k], m[k + 4], m0, 1e9)) { parted += 1.0; } } return vec3f(s / max(w, 1e-6), parted); }
// first, in squares of four dots: what can stand in this line of sight half a step later? All of it lies on one line in the last picture, from where the infinitely far was to where the near was. Walk along it and see what arrives here. xy: movement of the nearest that does, zw: of the farthest. Where nothing arrives a near thing has just uncovered the ground: xy is that thing, zw what lies behind it
@fragment fn fsCarry(v: V) -> @location(0) vec4f {
  let x = v.uv; let z = W.opt.z; let rev = W.opt.x > 0.5; let m0 = inLine(x, select(2e-6, 0.999998, rev)); let m1 = inLine(x, select(0.004, 0.996, rev)); let dir = (m1 - m0) * W.size.xy; let l = length(dir); var N = m0; var F = m0; let stepN = 4.0; let c = crowd(x - z * crowd(x, m0).xy, m0); if (c.z > 6.5) { return vec4f(c.xy, c.x + 8.0, c.y); } /* grass and leaves go on softly together, each for itself they would fall into sand. The 8 says so */
  if (l > 1e-4) { let e = dir / l * sign(z); /* a game that hands over the eye of this very moment counts backwards */ var hi = -1e9; var lo = 1e9; var gLow = 0.0; var wasA = 0.0; var wasM = m0; var wasV = 0.0; var been = false; var gN = m0; var gF = m0; var gap = -1e9;
    var f = -stepN; for (var k = 0; k < 32; k++) { let d = max(stepN, 0.10 * f); f += d; /* what is near moves far, and is large */ let q = x - z * m0 - e * f * W.size.zw; if (any(q < vec2f(0.0)) || any(q > vec2f(1.0))) { break; } let t = standsAt(q); if (t.z > 0.5) { been = false; continue; } let val = dot(z * (t.xy - m0) * W.size.xy, e); let a = val - f;
      if (abs(a) <= 0.62 * d) { if (val > hi) { hi = val; N = t.xy; } if (val < lo) { lo = val; F = t.xy; } } else if (been && wasA > 0.0 && a < 0.0 && wasV > gap) { gap = wasV; gLow = val; gN = wasM; gF = t.xy; }
      been = true; wasA = a; wasM = t.xy; wasV = val; }
    if (hi < -1e8 && gap > -1e8) { N = gN; F = gF; hi = gap; lo = gLow; } if (hi - lo < max(4.0, 0.25 * hi) || hi < -1e8) { return vec4f(c.xy, c.x + 8.0, c.y); } } /* only one thing here, or two that go nearly together: softly too. The exact way is for a near thing before a far one */
  if (W.opt.y > 0.5) { for (var k = 0; k < 2; k++) { let i = clamp(vec2i((x - z * F) * W.size.xy), vec2i(0), vec2i(W.size.xy) - 1); let p = placeOf(i); let g = onRug(p, W.now * p); let same = length((N - F) * W.size.xy) < 0.5; F = mix(F, g.xy, g.z); if (same) { N = F; } if (g.z <= 0.0) { break; } } }
  return vec4f(N, F);
}
// does something at this place go its own way? xy: how it moves, z: 1 yes. far: how many dots around are asked
fn ownWay(uv: vec2f, far: f32) -> vec3f { for (var k = 0; k < 9; k++) { let o = array<vec2f, 9>(vec2f(0.0), vec2f(0.6, 0.0), vec2f(-0.6, 0.0), vec2f(0.0, 0.6), vec2f(0.0, -0.6), vec2f(0.7, 0.7), vec2f(-0.7, 0.7), vec2f(0.7, -0.7), vec2f(-0.7, -0.7))[k] * far; let g = goes(uv, o); if (g.z > 0.5) { return g; } } return vec3f(0.0); }
// squares of four dots that belong to a large thing which goes its own way (not leaves and drops, they go with the world): how it moves; third number 0, or 99 where there is none; fourth: how many of its dots go their own way, a wire one dot wide is in it too
@fragment fn fsOwn(v: V) -> @location(0) vec4f { var s = vec2f(0.0); var n = 0.0; for (var k = 0; k < 16; k++) { let g = goes(v.uv, vec2f(f32(k % 4) - 1.5, f32(k / 4) - 1.5)); if (g.z > 0.5) { s += g.xy; n += 1.0; } } let way = s / max(n, 1.0); var round = 0.0; if (n > 8.5) { for (var k = 0; k < 16; k++) { let a = f32(k) * 0.7854 + select(0.0, 0.39, k > 7); let g = goes(v.uv, vec2f(cos(a), sin(a)) * select(10.0, 20.0, k > 7)); if (g.z > 0.5 && alike(g.xy, way)) { round += 1.0; } } } return vec4f(way, select(99.0, 0.0, round > 5.5), n / 16.0); } // and what lies round it goes the same way: a leaf or a stone is alone
// the nearest of them within 14 squares, first along the row, then along the column
fn nearest(at: vec2i, way: vec2i) -> vec4f { let top = vec2i(textureDimensions(aT)) - 1; let here = textureLoad(aT, at, 0); var best = here.xyz; for (var k = 1; k < 15; k++) { let f = f32(k); if (f >= best.z) { break; } for (var g = -1; g < 2; g += 2) { let t = textureLoad(aT, clamp(at + way * k * g, vec2i(0), top), 0).xyz; let d = sqrt(t.z * t.z + f * f); if (d < best.z) { best = vec3f(t.xy, d); } } } return vec4f(best, here.w); }
@fragment fn fsNearX(v: V) -> @location(0) vec4f { return nearest(vec2i(v.pos.xy), vec2i(1, 0)); }
@fragment fn fsNearY(v: V) -> @location(0) vec4f { let at = vec2i(v.pos.xy); let t = nearest(at, vec2i(0, 1)); let o = textureLoad(bT, at, 0); return vec4f(t.xyz, select(0.0, o.w, t.z < 40.0 && alike(o.xy, t.xy))); } // of its own dots only those count that go the way of the thing: an aerial does, a stone beside the car does not
fn nearAt(uv: vec2f) -> vec3f { let n = vec2f(textureDimensions(nT)); return textureLoad(nT, clamp(vec2i(uv * n), vec2i(0), vec2i(n) - 1), 0).xyz; }
fn alike(a: vec2f, b: vec2f) -> bool { return length((a - b) * W.size.xy) < 0.67 * least() + 0.35 * length(b * W.size.xy); }
// a window or a gap in a thing: the thing stands on at least three of its four sides. What one sees through it goes with the thing for this one picture, that is far less wrong than a torn frame
fn framed(uv: vec2f) -> bool { let e = 4.0 * W.size.zw; var n = 0; for (var k = 0; k < 4; k++) { let d = array<vec2f, 4>(vec2f(1.0, 0.0), vec2f(-1.0, 0.0), vec2f(0.0, 1.0), vec2f(0.0, -1.0))[k] * e; if (nearAt(uv + d * 3.0).z < 1.0 || nearAt(uv + d * 8.0).z < 1.0 || nearAt(uv + d * 16.0).z < 1.0 || nearAt(uv + d * 26.0).z < 1.0) { n += 1; } } return n > 2; }
fn least() -> f32 { return max(1.0, 3.0 * W.size.y / 1080.0); }
/// where this dot of the standing world was in the last picture. Decided for each dot by the depth itself, so an edge is a clean line and has no teeth
fn worldWas(x: vec2f) -> vec2f { let z = W.opt.z; let n = vec2f(textureDimensions(bT)); let top = vec2i(n) - 1; var a: array<vec4f, 5>; for (var k = 0; k < 5; k++) { let o = array<vec2f, 5>(vec2f(0.0), vec2f(3.0, 3.0), vec2f(-3.0, 3.0), vec2f(3.0, -3.0), vec2f(-3.0, -3.0))[k]; a[k] = textureLoad(bT, clamp(vec2i((x + o * W.size.zw) * n), vec2i(0), top), 0); if (a[k].z > 4.0) { if (k == 0) { return x - z * textureSampleLevel(bT, edgeSmp, x, 0.0).xy; } a[k].z -= 8.0; } }
  let m0 = inLine(x, select(2e-6, 0.999998, W.opt.x > 0.5)); var N = a[0].xy; var F = a[0].zw; var hi = -1.0; var lo = 1e9; for (var k = 0; k < 5; k++) { let p = length((a[k].xy - m0) * W.size.xy); if (p > hi) { hi = p; N = a[k].xy; } let q = length((a[k].zw - m0) * W.size.xy); if (q < lo) { lo = q; F = a[k].zw; } }
  let gap = length((N - F) * z * W.size.xy); if (gap <= 1.4) { return x - z * textureSampleLevel(bT, edgeSmp, x, 0.0).xy; } let limit = select(1e9, max(0.5 * gap, 0.7), gap > 1.4);
  let pN = x - z * N; let mN = lies(pN); if (near(mN, N, m0, limit)) { return x - z * mN; } // the nearest that can stand here does
  let pF = x - z * F; let mF = lies(pF); if (gap > 1.4 && near(mF, F, m0, limit)) { let rim = z * (N - F) * W.size.xy; let q = pF + rim / max(length(rim), 1e-3) * 1.6 * W.size.zw; if (near(lies(q), F, m0, limit) || near(lies(pF - (q - pF)), N, m0, limit)) { return x - z * mF; } return pN - (q - pF); } // the farther one, seen beside it
  let p3 = x - z * mN; let m3 = lies(p3); if (near(m3, mN, m0, 1e9)) { return x - z * m3; } // or what lies where the near one would have been
  let deep = length(mN - m0) > length(m3 - m0); let P = select(pN, p3, deep); let away = z * (select(N, mN, deep) - select(F, m3, deep)) * W.size.xy; return P - away / max(length(away), 1e-3) * 1.5 * W.size.zw; } // just uncovered: nobody has seen it. What lay beside the near thing goes on here, the same along the whole edge
fn near(a: vec2f, b: vec2f, m0: vec2f, limit: f32) -> bool { return length((a - b) * W.opt.z * W.size.xy) < min(limit, 1.0 + 0.15 * length((b - m0) * W.opt.z * W.size.xy)); }
// what comes in over the edge nobody has seen: the picture is folded back there, a stretched edge would show as stripes
fn inside(u: vec2f) -> vec2f { return clamp(1.0 - abs(1.0 - abs(u)), vec2f(0.0005), vec2f(0.9995)); }
// how much here, or up to 9 dots beside it, goes its own way: read softly between the squares, so no seam has teeth
fn shareOf(uv: vec2f) -> f32 { var n = 0.0; for (var k = 0; k < 9; k++) { let a = f32(k) * 0.7854; n = max(n, textureSampleLevel(nT, edgeSmp, uv + select(vec2f(cos(a), sin(a)) * 5.0, vec2f(0.0), k == 8) * W.size.zw, 0.0).w); } return n; }
// a small copy of the last picture, kept until the next one
@fragment fn fsKeep(v: V) -> @location(0) vec4f { var c = vec3f(0.0); for (var k = 0; k < 4; k++) { c += textureSampleLevel(aT, edgeSmp, v.uv + vec2f(f32(k & 1) * 2.0 - 1.0, f32(k >> 1) * 2.0 - 1.0) * W.size.zw, 0.0).rgb; } return vec4f(c * 0.25, 1.0); }
/// a point in this line of sight, t times as near as what one sees there (0: infinitely far). What a wet street mirrors seems to lie as far behind the street as it stands above it
fn behind(uv: vec2f, d: f32, t: f32) -> vec4f { let e = select(max(d * t, 2e-6), min(1.0 - (1.0 - d) * t, 0.999998), W.opt.x > 0.5); let q = W.inv * vec4f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, e, 1.0); return vec4f(q.xyz / q.w, 1.0); }
/// where a point stood in the drawn picture before the last one
fn older(p: vec4f) -> vec4f { var s = O.opt.yzw; if (O.opt.x > 1.5) { let a = vec3f(W.was[0].x, W.was[1].x, W.was[2].x); let b = vec3f(W.was[0].y, W.was[1].y, W.was[2].y); let c = vec3f(W.was[0].w, W.was[1].w, W.was[2].w); let t = -vec3f(W.was[3].x, W.was[3].y, W.was[3].w); s = (t.x * cross(b, c) + t.y * cross(c, a) + t.z * cross(a, b)) / dot(a, cross(b, c)) * -1.0 / W.opt.z; if (W.opt.z < 0.0) { s *= 2.0; } } return O.eye * vec4f(p.xyz + s, 1.0); }
// does the light on this ground lie on it, or is it mirrored in it? The last two drawn pictures tell: the one of the two movements is right that leads to the same light. x: how much is mirrored, yz: how much farther along it has to be fetched, times x
@fragment fn fsMirror(v: V) -> @location(0) vec4f {
  let x = v.uv; let i = clamp(vec2i(x * W.size.xy), vec2i(0), vec2i(W.size.xy) - 1); let d = textureLoad(depthT, i, 0); let p = placeOf(i); if (O.opt.x < 0.5 || standsAt(x).z > 0.5) { return vec4f(0.0); }
  let a = placeOf(clamp(i + vec2i(6, 0), vec2i(0), vec2i(W.size.xy) - 1)).xyz - p.xyz; let b = placeOf(clamp(i + vec2i(0, -6), vec2i(0), vec2i(W.size.xy) - 1)).xyz - p.xyz; let n = cross(a, b); if (abs(n.y) < 0.94 * length(n)) { return vec4f(0.0); } // only ground
  let road = moved(W.now * p, older(p)); let step_ = moved(W.now * p, W.was * p); var eR = 0.0; var eM = 1e9; var best = vec2f(0.0); var size = 0.0; var I: array<vec3f, 9>;
  for (var k = 0; k < 9; k++) { let o = (vec2f(f32(k % 3), f32(k / 3)) - 1.0) * 9.0 * W.size.zw; I[k] = textureSampleLevel(keptT, edgeSmp, x + o, 0.0).rgb; let q = x + o - road; if (any(q < vec2f(0.0)) || any(q > vec2f(1.0))) { return vec4f(0.0); } let e = abs(I[k] - textureSampleLevel(olderT, edgeSmp, q, 0.0).rgb); eR += e.x + e.y + e.z; size += I[k].x + I[k].y + I[k].z; }
  for (var j = 0; j < 4; j++) { let t = array<f32, 4>(0.03, 0.25, 0.45, 0.65)[j]; let g = behind(x, d, t); let m = moved(W.now * g, older(g)); if (length((road - m) * W.size.xy) < 2.0) { continue; } var e = 0.0; for (var k = 0; k < 9; k++) { let o = (vec2f(f32(k % 3), f32(k / 3)) - 1.0) * 9.0 * W.size.zw; let c = abs(I[k] - textureSampleLevel(olderT, edgeSmp, x + o - m, 0.0).rgb); e += c.x + c.y + c.z; } if (e < eM) { eM = e; best = step_ - moved(W.now * g, W.was * g); } }
  var w = smoothstep(0.30, 0.62, (eR - eM) / (eR + 0.020 * size + 0.02)); if (W.opt.y > 0.5) { w *= 1.0 - onRug(p, W.now * p).z; } return vec4f(w, best * W.opt.z * w, 1.0);
}
/// what to add to the ground at u, because its light belongs to something mirrored
fn mirrored(u: vec2f) -> vec3f { var m = vec3f(0.0); let e = 5.0 * W.size.zw; for (var k = 0; k < 4; k++) { m += textureSampleLevel(mirrorT, edgeSmp, u + e * vec2f(f32(k & 1) * 2.0 - 1.0, f32(k >> 1) * 2.0 - 1.0), 0.0).xyz * 0.25; } if (m.x < 0.02) { return vec3f(0.0); } let q = inside(u + m.yz / m.x); return (textureSampleLevel(keptT, edgeSmp, q, 0.0).rgb - textureSampleLevel(keptT, edgeSmp, u, 0.0).rgb) * m.x; }
@fragment fn fsBetween(v: V) -> @location(0) vec4f { // aT the last picture, bT how the world moves (fsCarry), nT the things that go their own way
  let near = nearAt(v.uv); let by = near.z < 40.0; let way = near.xy; let from_ = v.uv - W.opt.z * way; // leaves, stones and drops are no large things: they go with the world for this one picture
  if (by) { let there = ownWay(from_, 2.6); if ((there.z > 0.5 && alike(there.xy, way)) || nearAt(from_).z < 1.0 || framed(from_)) { return vec4f(curve(aT, inside(from_)), 1.0); } } // the car, or whatever moves by itself, arrives here
  let u = worldWas(v.uv); let still = (v.uv - u) / W.opt.z;
  var c = max(vec3f(0.0), curve(aT, inside(u)) + mirrored(inside(u))); if (!by) { return vec4f(c, 1.0); }
  let apart = length((u - from_) * W.size.xy); let hid = smoothstep(0.01, 0.14, shareOf(u)) * smoothstep(0.7, 2.5, apart); if (hid <= 0.0) { return vec4f(c, 1.0); } // this ground was hidden behind the thing, or behind a thin part of it like an aerial: take what lay beside it, never a second bumper. Softly: the last pass sharpens, a hard seam would become a line
  let d = normalize((way - still) * W.size.xy + vec2f(1e-6)) * 9.0 * W.size.zw; /* along the way the thing goes against the ground: a car in the middle of the picture hardly moves there itself */ let s0 = shareOf(from_); let s1 = shareOf(from_ - d); let s2 = shareOf(from_ + d); var side = from_; if (min(s1, s2) < s0) { side = from_ + select(d, -d, s1 <= s2) * smoothstep(0.0, 0.3, s0 - min(s1, s2)); } // a little further away from the thing, where its rim is not
  let clean = 1.0 - smoothstep(0.35, 0.9, shareOf(side)); return vec4f(mix(c, curve(aT, inside(side)), hid * clean), 1.0);
}
