//#include common
//#include dirt
struct Car { m: mat4x4f, was: mat4x4f, lo: vec4f, hi: vec4f, paintLo: vec4f, paintHi: vec4f, now: vec4f, dirtA: vec4f, dirtB: vec4f, own: vec4f }; // now: brake, lamps, water on it, ghost. dirt: front rear left right / roof under - -. own: number of the car, colour, open sky, wheel speed
@group(1) @binding(0) var<uniform> C: Car;
@group(2) @binding(0) var<uniform> M: array<vec4f, 128>; // two for each material: colour + kind, metal rough coat -
@group(2) @binding(1) var livery: texture_2d<f32>;
@group(2) @binding(2) var liveS: sampler;
struct I { @location(0) pos: vec4f, @location(1) nor: vec4f, @location(2) uv: vec2f, @location(3) more: vec4f };
struct V { @builtin(position) pos: vec4f, @location(0) p: vec3f, @location(1) n: vec3f, @location(2) o: vec3f, @location(3) on: vec3f, @location(4) more: vec4f, @location(5) now: vec4f, @location(6) was: vec4f };
fn local(i: I) -> vec3f { return mix(C.lo.xyz, C.hi.xyz, i.pos.xyz * 0.5 + 0.5); }
@vertex fn vs(i: I) -> V { var v: V; v.o = local(i); v.on = i.nor.xyz; let w = C.m * vec4f(v.o, 1.0); v.p = w.xyz; v.n = (C.m * vec4f(i.nor.xyz, 0.0)).xyz; v.more = i.more; v.pos = F.vp * w; v.now = F.vpNow * w; v.was = F.vpWas * (C.was * vec4f(v.o, 1.0)); return v; }
@group(3) @binding(0) var<uniform> SM: mat4x4f;
@vertex fn vsShadow(i: I) -> @builtin(position) vec4f { return SM * C.m * vec4f(local(i), 1.0); }
fn seven(q: vec2f) -> f32 { let bar = max(abs(q.x) - 0.30, abs(q.y - 0.40) - 0.075); let p = q - vec2f(0.24, 0.36); let d = vec2f(-0.36, -0.86) / 0.9323; let t = clamp(dot(p, d), 0.0, 0.93); let leg = length(p - d * t) - 0.085; return min(bar, max(leg, -q.y - 0.47)); } // a 7, one unit high
fn paintAt(o: vec3f, n: vec3f) -> vec4f { // white, two red stripes from nose to tail, red sills, a black 7 on nose, tail and doors. Worked out, no picture
  let w = max(length(fwidth(o)), 0.0005); let white = vec3f(0.90, 0.885, 0.85); let red = vec3f(0.72, 0.085, 0.055); let a = abs(n); let x = abs(o.x); let stripe = smoothstep(w, -w, abs(x - 0.235) - 0.095) * step(a.x, 0.75); let sill = smoothstep(w, -w, o.y - 0.40 - 0.035 * sin(o.z * 0.7)) * step(0.55, a.x); var c = mix(white, red, max(stripe, sill)); var q = vec2f(9.0);
  if (a.x > 0.72) { q = vec2f(-sign(n.x) * (o.z - 0.05), o.y - 0.70) / 0.44; } else if (n.z < -0.25 && o.y < 0.98) { q = vec2f(-o.x, o.y - 0.80) / 0.26; } else if (a.y > 0.6 && o.z < -0.8) { q = vec2f(-o.x, -(o.z + 1.35)) / 0.42; } else if (n.z > 0.3) { q = vec2f(o.x, o.y - 0.78) / 0.24; }
  let k = w / 0.4; c = mix(c, white, smoothstep(k, -k, length(q) - 0.78)); c = mix(c, vec3f(0.035), smoothstep(k, -k, seven(q))); return vec4f(c, 1.0);
}
fn mud(o: vec3f, n: vec3f, exposed: f32, dot_: f32) -> f32 { // where the wheels threw it, in splashes (_dirt.wgsl)
  let front = saturate(-o.z / 2.1); let rear = saturate(o.z / 2.1); let side = select(C.dirtA.w, C.dirtA.z, o.x < 0.0); let part = max(max(C.dirtA.x * front, C.dirtA.y * rear), side * saturate(abs(n.x) + 0.3)); let low = 1.0 - smoothstep(0.25, 0.95, o.y);
  return dirtOn(o, n, (0.05 + part) * (0.22 + exposed * 1.0 + low * 0.85), dot_);
}
struct Lit { c: vec3f, amb: f32 };
fn shade(v: V, front: bool) -> Lit {
  let id = u32(v.more.x * 255.0 + 0.5); let A = M[id * 2u]; let B = M[id * 2u + 1u]; let kind = i32(A.w + 0.5); var N = normalize(v.n); let to = F.eye.xyz - v.p; let V_ = normalize(to); if (dot(N, V_) < -0.15 && !front) { N = -N; } var alb = A.rgb; var metal = B.x; var rough = B.y; var coat = B.z; let pt = paintAt(v.o, v.on);
  if (kind == 0) { alb = pow(pt.rgb, vec3f(2.2)); if (pt.a < 0.75) { coat = 0.35; rough = 0.4; } }
  let d = mud(v.o, v.on, v.more.z, length(F.eye.xyz - v.p) / (F.misc.w * F.size.y)) * select(1.0, 0.75, kind == 1); let dry = textureSampleLevel(noiseMap, wrapSmp, v.o.zy * 2.0, 0.0).y; let mudC = mix(vec3f(0.052, 0.040, 0.028), vec3f(0.155, 0.125, 0.088), dry * 0.75); let film = saturate(0.10 + 0.3 * C.dirtA.y) * (0.4 + 0.6 * dry) * select(1.0, 0.45, kind == 1); alb = mix(alb, mudC, max(d * 0.94, film * 0.32)); coat *= 1.0 - max(d, film * 0.55); rough = mix(rough, 0.86, max(d, film * 0.4)); metal *= 1.0 - d;
  let ao = v.more.y; let open = C.own.z; let light = sunAt(v.p, N, ign(v.pos.xy)); let sun = F.sunCol.rgb * F.sun.w * light; let nl = saturate(dot(N, F.sun.xyz)); let f0 = mix(vec3f(0.04), alb, metal); let dif = alb * (1.0 - metal); let amb = hemi(N, open) * ao; let nv = saturate(dot(N, V_)); let R = reflect(-V_, N);
  var c = dif / PI * sun * nl + dif * amb; let fr = f0 + (max(vec3f(1.0 - rough), f0) - f0) * pow(1.0 - nv, 5.0); let occ = saturate(pow(nv + ao, 2.0) - 1.0 + ao); c += envAt(R, rough) * fr * occ * mix(0.55, 1.0, metal) + ggx(N, V_, F.sun.xyz, max(rough, 0.08), f0) * sun;
  if (coat > 0.01) { let fc = (0.04 + 0.96 * pow(1.0 - nv, 5.0)) * coat; c = c * (1.0 - fc) + envAt(R, 0.03) * fc * occ + min(ggx(N, V_, F.sun.xyz, 0.075, vec3f(0.04)) * coat, vec3f(9.0)) * sun; }
  if (kind == 9) { c += vec3f(1.0, 0.03, 0.012) * (0.55 * C.now.y + 7.0 * C.now.x) * (0.35 + 0.65 * nv); } if (kind == 8 && v.o.z < 0.0) { c += vec3f(1.0, 0.92, 0.76) * (2.6 + 16.0 * pow(saturate(dot(V_, normalize((C.m * vec4f(0.0, 0.0, -1.0, 0.0)).xyz))), 6.0)) * C.now.y; }
  var l: Lit; l.c = c; l.amb = saturate(dot(dif * amb, vec3f(0.33)) / (dot(c, vec3f(0.33)) + 1e-5)); return l;
}
@fragment fn fs(v: V, @builtin(front_facing) front: bool) -> Out { if (C.now.w > 0.01 && ign(v.pos.xy) < C.now.w * 0.6) { discard; } let l = shade(v, front); var o: Out; o.color = vec4f(min(l.c, vec3f(60.0)), l.amb); o.move_ = moved(v.now, v.was); return o; }
@fragment fn fsGlass(v: V) -> Out { // what the pane mirrors lies over what is behind it
  let N0 = normalize(v.n); let V_ = normalize(F.eye.xyz - v.p); let N = select(-N0, N0, dot(N0, V_) > 0.0); let nv = saturate(dot(N, V_)); let fr = 0.05 + 0.95 * pow(1.0 - nv, 5.0); let light = sunAt(v.p, N, ign(v.pos.xy)); let sun = F.sunCol.rgb * F.sun.w * light; let id = u32(v.more.x * 255.0 + 0.5); let kind = i32(M[id * 2u].w + 0.5); let d = saturate(mud(v.o, v.on, v.more.z * 0.6, length(F.eye.xyz - v.p) / (F.misc.w * F.size.y)) * 0.55 + 0.05 + 0.10 * C.dirtA.y * textureSampleLevel(noiseMap, wrapSmp, v.o.xy * 3.0, 0.0).x);
  var c = envAt(reflect(-V_, N), 0.0) * fr * 1.25 + min(ggx(N, V_, F.sun.xyz, 0.07, vec3f(0.05)), vec3f(12.0)) * sun; let film = vec3f(0.15, 0.125, 0.09) * (sun * saturate(dot(N, F.sun.xyz)) / PI + hemi(N, C.own.z)); c = mix(c, film, d); var a = saturate(fr + d * 0.85 + 0.22); if (kind == 7) { c += M[id * 2u].rgb * (0.6 + 9.0 * pow(saturate(dot(V_, normalize((C.m * vec4f(0.0, 0.0, -1.0, 0.0)).xyz))), 5.0)) * C.now.y; a = 0.45; } var o: Out; o.color = vec4f(c, a); o.move_ = vec2f(0.0); return o;
}
