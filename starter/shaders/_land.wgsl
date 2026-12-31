// The fine shape of this land, the same as trackShape and Land.groundAt in world.hyb
fn trackShape(d: f32, p: vec2f) -> f32 { // the same as trackShape in world.hyb
  let a = abs(d); if (a > 3.2) { return 0.0; } let n = noise2(p.x * 0.31, p.y * 0.31); let t = (a - 0.76 - 0.05 * n) / 0.27; let m = (a - 1.62) / 0.45; return -0.085 * exp(-t * t) * (0.75 + 0.5 * n) + 0.05 * exp(-m * m) * (0.7 + 0.6 * noise2(p.x * 0.5 + 9.0, p.y * 0.5)) + 0.018 * noise2(p.x * 1.1, p.y * 1.1);
}
fn groundAt(p: vec2f) -> f32 { let r = roadAt(p); return cellHeight(p) + trackShape(r.x, p); }
fn dustTone(p: vec2f) -> vec3f { return vec3f(0.80, 0.60, 0.42); } // colour of what hangs in the air, and of the clods the wheels throw
fn clodTone(p: vec2f) -> vec3f { return vec3f(0.17, 0.125, 0.085); }
fn Q_level() -> f32 { return -1e4; } // no water here
fn woodHigh() -> f32 { return 0.5; } // how high the wood in the west stands, as mirrors see it
const SKY_FINE = false; // true: the sky is worked out for every dot instead of looked up in the round picture
