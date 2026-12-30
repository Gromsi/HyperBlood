// car.as : a complete car on four independent struts: springs and dampers with their own unsprung wheels, anti-roll bars, brush-curve tyres,
// engine, clutch, gearbox and differentials on one rigid body; and what happens when it hits something.
//
// A port of the solvers in
// KinetiForge-Vehicle-System (commit 7b918af), https://github.com/myoozy/KinetiForge-Vehicle-System
//
// MIT License. Copyright (c) 2025 Zhengyi Miao (github.com/myoozy)
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the
// following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
// Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
//
// Metres, kilograms, newtons, seconds and radians. INSIDE (all short names: px, qx, vx, fx ...) X is ahead, Y to the right and Z up, as in the
// source, and a heading counts to the right. OUTSIDE (posX, rotX, velX ...) the game's axes: x right, y up, z back, a heading counts to the left.
// With loose, drag, water and assist at 0 every step is the original's.

const CAR_SMALL: f64 = 1e-8, CAR_RPM: f64 = 9.549296585513721, CAR_PI: f64 = 3.141592653589793, CAR_TAU: f64 = 6.283185307179586, CAR_DEG: f64 = 57.29577951308232, CAR_RAD: f64 = 0.017453292519943295;
export const CAR_TICK: f64 = 0.008333333333333333, CAR_SUB: f64 = 0.004166666666666667;

@inline function carClamp(x: f64, lo: f64, hi: f64): f64 { return x < lo ? lo : x > hi ? hi : x; }
@inline function carMix(a: f64, b: f64, t: f64): f64 { return a + (b - a) * t; }
@inline function carSign(x: f64): f64 { return x > 0 ? 1.0 : x < 0 ? -1.0 : 0.0; }
@inline function carOver(a: f64, b: f64): f64 { return abs(b) > CAR_SMALL ? a / b : 0.0; }
@inline function carRamp(a: f64, b: f64, c: f64, d: f64, x: f64): f64 { return a == b ? (x >= b ? d : c) : c + (d - c) * carClamp((x - a) / (b - a), 0, 1); }
// Both land on the goal once they are within a ten-thousandth of it
@inline function carToward(from: f64, to: f64, dt: f64, speed: f64): f64 { const d = to - from; return d * d < CAR_SMALL ? to : from + carClamp(d, -speed * dt, speed * dt); }
@inline function carEase(from: f64, to: f64, dt: f64, speed: f64): f64 { const d = to - from; return speed <= 0 || d * d < CAR_SMALL ? to : from + d * carClamp(dt * speed, 0, 1); }
@inline function carSmooth(a: f64, b: f64, x: f64): f64 { const t = carClamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }

// ---------------------------------------------------------------- curves
// Seven numbers a key: time, value, arriving slope, leaving slope, shape (0 a straight line), length of the leaving and of the arriving handle (-1: plain)
export const CURVE_FX: StaticArray<f64> = [0.0, 0.0, 15.0679, 15.0679, 2.0, -1.0, -1.0, 0.15, 1.0, 0.0, 0.0, 2.0, -1.0, -1.0, 0.2, 1.0, -0.00599488, -0.00599488, 2.0, -1.0, -1.0, 1.0, 0.8, 0.0, 0.0, 0.0, -1.0, -1.0];
export const CURVE_FY: StaticArray<f64> = [0.0, 0.0, 0.353688, 0.353688, 2.0, -1.0, -1.0, 9.0, 1.0, 0.000137459, 0.000137459, 2.0, -1.0, -1.0, 30.0, 1.0, -0.000102808, -0.000102808, 2.0, -1.0, -1.0, 90.0, 0.8, -0.000524731, -0.000524731, 2.0, -1.0, -1.0];
export const CURVE_DRIFT: StaticArray<f64> = [0.0, 0.0, 0.0016271, 0.0016271, 2.0, -1.0, -1.0, 90.0, 0.05, 0.0, 0.0, 2.0, -1.0, -1.0];
export const CURVE_TORQUE: StaticArray<f64> = [0.0, 0.5, 0.0, 0.0, 0.0, -1.0, -1.0, 900.0, 0.8, 0.000122167, 0.000122167, 2.0, -1.0, -1.0, 4000.0, 1.0, -9.39839e-6, -9.39839e-6, 2.0, -1.0, -1.0, 10000.0, 0.7, -7.65915e-5, -7.65915e-5, 2.0, -1.0, -1.0];
export const CURVE_HIGHREV: StaticArray<f64> = [0.0, 0.5, 0.0, 0.0, 0.0, -1.0, -1.0, 1000.0, 0.7, 9.0152e-5, 9.0152e-5, 2.0, -1.0, -1.0, 8000.0, 1.0, 9.29404e-8, 9.29404e-8, 2.0, -1.0, -1.0, 10000.0, 0.98, -3.0369e-5, -3.0369e-5, 2.0, -1.0, -1.0, 15000.0, 0.6, 0.0, 0.0, 0.0, -1.0, -1.0];
export const CURVE_STEER: StaticArray<f64> = [0.0, 1.0, -5.93508, -5.93508, 2.0, 0.710664, 0.710664, 100.0, 0.1, -3.0843e-5, -3.0843e-5, 2.0, -1.0, -1.0];
export const CURVE_SHIFT: StaticArray<f64> = [0.0, 0.0, 0.0, 0.0, 0.0, -1.0, -1.0, 0.8, 0.2, 0.0, 0.0, 0.0, -1.0, -1.0, 1.0, 1.0, 0.0, 0.0, 0.0, -1.0, -1.0];

export function carCurve(keys: StaticArray<f64>, t: f64): f64 {
	const n = keys.length; if (t <= keys[0]) return keys[1]; if (t >= keys[n - 7]) return keys[n - 6];
	let i = 0; while (keys[i + 7] <= t) i += 7;
	const a0 = keys[i], a1 = keys[i + 1], a3 = keys[i + 3], b0 = keys[i + 7], b1 = keys[i + 8], b2 = keys[i + 9], d = b0 - a0; let u = (t - a0) / d;
	if (keys[i + 4] == 0) return carMix(a1, b1, u);
	let p1 = a1 + a3 * d / 3, p2 = b1 - b2 * d / 3; const ha = keys[i + 5], hb = keys[i + 12];
	if (ha >= 0 || hb >= 0) {
		const la = Math.atan(a3), wa = ha >= 0 ? ha : sqrt(d * d + a3 * d * a3 * d) / 3, lb = Math.atan(b2), wb = keys[i + 13] >= 0 ? keys[i + 13] : sqrt(d * d + b2 * d * b2 * d) / 3;
		const x1 = Math.cos(la) * wa / d, x2 = 1 - Math.cos(lb) * wb / d; p1 = a1 + Math.sin(la) * wa; p2 = b1 - Math.sin(lb) * wb;
		let lo: f64 = 0, hi: f64 = 1; const goal = u;
		for (let k = 0; k < 40; k++) { u = (lo + hi) * 0.5; const v = 1 - u; if (3 * v * v * u * x1 + 3 * v * u * u * x2 + u * u * u < goal) lo = u; else hi = u; }
	}
	const v = 1 - u; return v * v * v * a1 + 3 * v * v * u * p1 + 3 * v * u * u * p2 + u * u * u * b1;
}
function carSample(keys: StaticArray<f64>, n: i32, from: f64, to: f64): StaticArray<f64> {
	const out = new StaticArray<f64>(n), step = (to - from) / <f64>(n - 1); for (let i = 0; i < n; i++) out[i] = carCurve(keys, from + step * <f64>i); return out;
}
@inline function carLook(lut: StaticArray<f64>, p: f64): f64 {
	const last = lut.length - 1, f = carClamp(p, 0, 1) * <f64>last, i = <i32>(f), a = lut[i], b = i < last ? lut[i + 1] : a; return a + (b - a) * (f - <f64>i);
}
// Slip scale of the sideways curve against the lengthwise one on the way up to the first peak: a geometric mean over 256 force levels
function carRising(lut: StaticArray<f64>): StaticArray<f64> {
	let peak: f64 = 0, at = 0; for (let i = 0; i < lut.length; i++) if (lut[i] > peak) { peak = lut[i]; at = i; }
	const out = new StaticArray<f64>(at + 1); let run: f64 = 0; for (let i = 0; i <= at; i++) { run = max(max(run, lut[i]), 0.0); out[i] = run; } return out;
}
function carSlipAt(up: StaticArray<f64>, fraction: f64, samples: i32): f64 {
	const goal = fraction * up[up.length - 1]; let lo = 0, hi = up.length - 1; while (lo < hi) { const mid = (lo + hi) >> 1; if (up[mid] >= goal) hi = mid; else lo = mid + 1; }
	if (lo == 0) return 0; const a = up[lo - 1], b = up[lo], at = b > a ? <f64>(lo - 1) + carClamp((goal - a) / (b - a), 0, 1) : <f64>lo; return at / <f64>(samples - 1);
}
function carStiffness(fx: StaticArray<f64>, fy: StaticArray<f64>): f64 {
	const x = carRising(fx), y = carRising(fy); if (x.length < 2 || y.length < 2) return 1; let total: f64 = 0;
	for (let i = 1; i <= 256; i++) { const f = (<f64>i - 0.5) / 256; total += Math.log(max(carSlipAt(x, f, fx.length), 1e-6) / max(carSlipAt(y, f, fy.length), 1e-6)); } return Math.exp(total / 256);
}
const LUT_FX: StaticArray<f64> = carSample(CURVE_FX, 64, 0, 1), LUT_FY: StaticArray<f64> = carSample(CURVE_FY, 64, 0, 90), LUT_DRIFT: StaticArray<f64> = carSample(CURVE_DRIFT, 64, 0, 90);
const TYRE_RATIO: f64 = carStiffness(LUT_FX, LUT_FY);

// ---------------------------------------------------------------- the ground, written by the world
export const SURF_GRAVEL = 0, SURF_LOOSE = 1, SURF_MUD = 2, SURF_GRASS = 3, SURF_LEAVES = 4, SURF_WATER = 5, SURF_ROCK = 6;
// Grip as the original counts it (friction = (1.5 + grip) / 2; .42 is its gravel), looseness, drag as a share of the load
const SURF_GRIP: StaticArray<f64> = [0.42, 0.33, -0.12, -0.10, -0.22, 0.20, 0.18];
const SURF_SOFT: StaticArray<f64> = [0.0, 0.6, 0.8, 0.25, 0.35, 0.3, 0.0];
const SURF_DRAG: StaticArray<f64> = [0.010, 0.030, 0.090, 0.055, 0.045, 0.030, 0.010];
export class Ground {
	height: f64 = 0; nx: f64 = 0; ny: f64 = 1; nz: f64 = 0; grip: f64 = 0.42; loose: f64 = 0; drag: f64 = 0; water: f64 = 0; kind: i32 = 0;
	probe(x: f64, z: f64): void {}
	@inline setKind(k: i32): void { this.kind = k; this.grip = SURF_GRIP[k]; this.loose = SURF_SOFT[k]; this.drag = SURF_DRAG[k]; }
}

// ---------------------------------------------------------------- what the hands do
export class CarInput { throttle: f64 = 0; brake: f64 = 0; steer: f64 = 0; handbrake: f64 = 0; gear: i32 = -9; /* -9: the box shifts by itself */ }

// ---------------------------------------------------------------- set-ups
export class TyreSetup {
	radius: f64 = 0.33; width: f64 = 0.2; inertia: f64 = 1; rolling: f64 = 5;
	wishbones: bool = false; topX: f64 = 0; topY: f64 = 0.45; topZ: f64 = 0.35; stroke: f64 = 0.2; minStrut: f64 = 0.4;
	armX: f64 = 0; armY: f64 = 0; armZ: f64 = -0.12; axisX: f64 = 1; axisY: f64 = 0; axisZ: f64 = 0; arm: f64 = 0.5;
	upX: f64 = 0; upY: f64 = 0; upZ: f64 = 0.14; upAxisX: f64 = 1; upAxisY: f64 = 0; upAxisZ: f64 = 0; upArm: f64 = 0.48; knuckle: f64 = 0.3;
	hubX: f64 = 0; hubY: f64 = 0.05; hubZ: f64 = 0.1; camber: f64 = 5; unsprung: f64 = 20;
	spring: f64 = 35000; bump: f64 = 0.4; rebound: f64 = 0.6; preload: f64 = 0; bottom: f64 = 0.8;
	grip: f64 = 1.5; relaxX: f64 = 0.1; relaxY: f64 = 0.2; loadScale: f64 = 0.8; bias: f64 = 0.5; toLateral: f64 = 1; toLong: f64 = 1; maxX: f64 = 1; maxY: f64 = 1;
	ray: bool = false; // meets the ground as a plain ray instead of a ball
}
export class AxleSetup {
	x: f64 = 1.3; z: f64 = 0.3; track: f64 = 1.6; shaft: f64 = 0.1; stiffness: f64 = 5000; torque: f64 = 1; bar: f64 = 20000; brake: f64 = 2500; handbrake: f64 = 0;
	steer: f64 = 0; ackermann: f64 = 1; tcs: bool = false; ratio: f64 = 3; lockDrive: f64 = 0; lockCoast: f64 = 0; tyre: TyreSetup = new TyreSetup();
}
export class CarSetup {
	name: string = "car"; mass: f64 = 1200; comX: f64 = 0; comZ: f64 = 0.45; length: f64 = 4; width: f64 = 1.75; height: f64 = 1.05; middle: f64 = 0; shell: bool = true; drag: f64 = 0; lift: f64 = 0;
	engine: f64 = 400; idle: f64 = 900; redline: f64 = 6000; flywheel: f64 = 0.2; startFriction: f64 = 50; friction: f64 = 0.005; pumping: f64 = 0.005; idleRate: f64 = 1; limiter: f64 = 0.05;
	torque: StaticArray<f64> = CURVE_TORQUE; clutch: f64 = 1.5; clutchStiffness: f64 = 10000; clutchDamping: f64 = 0.1;
	gears: i32 = 6; first: f64 = 3.636; top: f64 = 0.842; gearBias: f64 = 0.5; efficiency: f64 = 0.9; shift: f64 = 0.2; sequential: bool = false;
	sport: bool = false; refresh: f64 = 0.5; cooldown: f64 = 1; up: f64 = 0.95; down: f64 = 0.9; upSteps: i32 = 1; downSteps: i32 = 2; instant: bool = false;
	caseRatio: f64 = 1; caseDrive: f64 = 0; caseCoast: f64 = 0; droop: f64 = 1;
	clutchLow: f64 = 1200; clutchHigh: f64 = 2500; revMatch: f64 = 0.6; assist: f64 = 0.5; assistRate: f64 = 30; assistSpeed: f64 = 0.5; assistAngle: f64 = 1;
	abs: bool = true; throttleRate: f64 = 5; brakeRate: f64 = 5; clutchRate: f64 = 5; steerRate: f64 = 2.5; handRate: f64 = 15; speedSteer: bool = true;
	front: AxleSetup = new AxleSetup(); rear: AxleSetup = new AxleSetup();
	constructor() { this.front.steer = 35; this.rear.x = -1.3; this.rear.handbrake = 2500; }
}
// The approved car, number for number (without the rear wing, which the approved build had switched off)
export function setupRally(): CarSetup {
	const s = new CarSetup(), f = s.front, r = s.rear, a = f.tyre, b = r.tyre;
	s.name = "car"; s.mass = 1200; s.comX = 0.30 - 0.05; s.comZ = 0.46; s.length = 3.95; s.width = 1.75; s.height = 1.1; s.clutch = 2; s.clutchLow = 2000; s.clutchHigh = 3000; s.sport = true; s.refresh = 0.1; s.cooldown = 0.5; s.downSteps = 4; s.caseDrive = 1; s.caseCoast = 1;
	f.x = 1.3; f.z = 0.3; f.track = 1.6; f.bar = 10000; f.brake = 1700; f.steer = 35; f.lockDrive = 0.1; a.radius = 0.28; a.topX = -0.05; a.stroke = 0.25; a.minStrut = 0.35; a.axisZ = -0.05; a.spring = 25000; a.bump = 0.2; a.preload = 500;
	r.x = -1.3; r.z = 0.3; r.track = 1.6; r.bar = 5000; r.brake = 1000; r.handbrake = 2500; r.lockDrive = 0.3; r.lockCoast = 0.3;
	b.radius = 0.28; b.wishbones = true; b.stroke = 0.25; b.minStrut = 0.35; b.axisZ = 0.05; b.camber = 4; b.spring = 22000; b.bump = 0.2; b.preload = 500; return s;
}

// ---------------------------------------------------------------- one wheel
export class CarWheel {
	c: TyreSetup; side: f64; x: f64; y: f64; z: f64;
	length: f64 = 0; speed: f64 = 0; limit: f64 = 0; hit: bool = false; ground: bool = false; distance: f64 = 0;
	nx: f64 = 0; ny: f64 = 0; nz: f64 = 0; px: f64 = 0; py: f64 = 0; pz: f64 = 0; mu: f64 = 1; ux: f64 = 0; uy: f64 = 0; uz: f64 = 0; loose: f64 = 0; drag: f64 = 0; water: f64 = 0; surface: i32 = 0;
	mass: f64 = 0; massN: f64 = 0; massX: f64 = 0; massY: f64 = 0; force: f64 = 0; load: f64 = 0;
	omega: f64 = 0; alpha: f64 = 0; slipX: f64 = 0; slipY: f64 = 0; slipRatio: f64 = 0; slipAngle: f64 = 0; predicted: f64 = 0; slide: f64 = 0;
	drive: f64 = 0; braking: f64 = 0; brakeB: f64 = 0; hand: f64 = 0; inertia: f64 = 1; locked: bool = false; abs: bool = false; extra: f64 = 0;
	fx: f64 = 0; fy: f64 = 0; tx: f64 = 0; ty: f64 = 0; tz: f64 = 0; sumX: f64 = 0; sumY: f64 = 0; steer: f64 = 0; spin: f64 = 0; friction: f64 = 1.5;
	axX: f64 = 0; axY: f64 = 1; axZ: f64 = 0; lastX: f64 = 0; lastY: f64 = 0; lastZ: f64 = 0; seeded: bool = false;
	topX: f64 = 0; topY: f64 = 0; topZ: f64 = 0; ballX: f64 = 0; ballY: f64 = 0; ballZ: f64 = 0; legX: f64 = 0; legY: f64 = 0; legZ: f64 = 0; pivX: f64 = 0; pivY: f64 = 0; pivZ: f64 = 0; armAX: f64 = 0; armAY: f64 = 0; armAZ: f64 = 0;
	upX: f64 = 0; upY: f64 = 0; upZ: f64 = 0; upPX: f64 = 0; upPY: f64 = 0; upPZ: f64 = 0; upAX: f64 = 0; upAY: f64 = 0; upAZ: f64 = 0;
	rotX: f64 = 0; rotY: f64 = 0; rotZ: f64 = 0; rotW: f64 = 1; offX: f64 = 0; offY: f64 = 0; offZ: f64 = 0; hubX: f64 = 0; hubY: f64 = 0; hubZ: f64 = 0; axleX: f64 = 0; axleY: f64 = 1; axleZ: f64 = 0;
	reach: f64 = 0; from: f64 = 0; fromHub: f64 = 0; lean: f64 = 0; wasLimit: f64 = 0; rate: f64 = 0; unsprung: f64 = 0; outDamp: f64 = 0; inDamp: f64 = 0; sx: f64 = 0; sy: f64 = 0; sz: f64 = 0; steady: f64 = 0; touched: bool = false;
	gx: f64 = 0; gy: f64 = 0; gz: f64 = 0; hx: f64 = 0; hy: f64 = 0; hz: f64 = 0; scaleX: f64 = 0; scaleY: f64 = 0; long: f64 = 0; late: f64 = 0; slopeX: f64 = 0; slopeY: f64 = 0; grip: f64 = 0; camber: f64 = 0; leanSlip: f64 = 0; spinX: f64 = 0; spinY: f64 = 0; spinZ: f64 = 0;
	spanX: f64 = 1; spanY: f64 = 1; bulk: f64 = 0; // how far a loose ground stretches the way to the full force, and what it piles up beyond it
	// ----- for picture and sound, in the game's axes
	hubRight: f64 = 0; hubUp: f64 = 0; hubBack: f64 = 0; quatX: f64 = 0; quatY: f64 = 0; quatZ: f64 = 0; quatW: f64 = 1; spinAngle: f64 = 0; steerAngle: f64 = 0; radius: f64 = 0.3; width: f64 = 0.2; travel: f64 = 0; stroke: f64 = 0.2;
	onGround: bool = false; slipLong: f64 = 0; slipSide: f64 = 0; contactX: f64 = 0; contactY: f64 = 0; contactZ: f64 = 0; sink: f64 = 0; throwing: f64 = 0; throwX: f64 = 0; throwY: f64 = 0; throwZ: f64 = 0;

	constructor(c: TyreSetup, side: f64, a: AxleSetup) {
		this.c = c; this.side = side; this.x = a.x; this.y = side * a.track * 0.5; this.z = a.z; this.inertia = c.inertia; this.radius = c.radius; this.width = c.width; this.stroke = c.stroke;
		// The hub sits at the wheel's place in the plan with the strut half out
		this.settle(0.5); this.x -= this.hubX - a.x; this.y -= this.hubY - side * a.track * 0.5; this.z -= this.hubZ - a.z; this.settle(1); this.length = c.stroke; this.limit = c.stroke;
	}
	mount(): void { const c = this.c; this.topX = this.x + c.topX; this.topY = this.y + c.topY * this.side; this.topZ = this.z + c.topZ; }
	settle(extension: f64): void { this.mount(); this.ballX = this.topX; this.ballY = this.topY; this.ballZ = this.topZ - this.c.minStrut - this.c.stroke; this.length = extension * this.c.stroke; this.geometry(this.length, 0); }
	// Suspension geometry in body axes. The strut is the leg from its top mount to the ball joint at the end of the lower arm; its length places the hub
	private lowerArm(length: f64): void {
		const c = this.c, side = this.side, px = this.x + c.armX, py = this.y + c.armY * side, pz = this.z + c.armZ; let ax = c.axisX, ay = c.axisY * side, az = c.axisZ, n = ax * ax + ay * ay + az * az;
		if (n < CAR_SMALL) { ax = 0; ay = 0; az = 0; } else { n = 1 / sqrt(n); ax *= n; ay *= n; az *= n; }
		this.pivX = px; this.pivY = py; this.pivZ = pz; this.armAX = ax; this.armAY = ay; this.armAZ = az;
		const dx = px - this.topX, dy = py - this.topY, dz = pz - this.topZ, r = c.arm, k = (length * length - r * r - dx * dx - dy * dy - dz * dz) * 0.5, along = dx * ax + dy * ay + dz * az;
		let ux = dx - along * ax, uy = dy - along * ay, uz = dz - along * az; n = sqrt(ux * ux + uy * uy + uz * uz);
		if (n > 1e-6) {
			ux /= n; uy /= n; uz /= n; const du = k / n;
			if (du * du <= r * r) {
				let dv = sqrt(r * r - du * du), vx = ay * uz - az * uy, vy = az * ux - ax * uz, vz = ax * uy - ay * ux, m = vx * vx + vy * vy + vz * vz;
				if (m < CAR_SMALL) { vx = 0; vy = 0; vz = 0; } else { m = 1 / sqrt(m); vx *= m; vy *= m; vz *= m; }
				const ex = px + du * ux - this.ballX, ey = py + du * uy - this.ballY, ez = pz + du * uz - this.ballZ; if ((ex * vx + ey * vy + ez * vz) * dv >= 0) dv = -dv;
				this.ballX = px + du * ux + dv * vx; this.ballY = py + du * uy + dv * vy; this.ballZ = pz + du * uz + dv * vz;
			} else { const s = r * carSign(du); this.ballX = px + s * ux; this.ballY = py + s * uy; this.ballZ = pz + s * uz; }
		}
		this.aimLeg();
	}
	aimLeg(): void { const x = this.topX - this.ballX, y = this.topY - this.ballY, z = this.topZ - this.ballZ; let n = x * x + y * y + z * z; if (n < CAR_SMALL) n = 0; else n = 1 / sqrt(n); this.legX = x * n; this.legY = y * n; this.legZ = z * n; }
	private upperArm(): void {
		const c = this.c, side = this.side, px = this.x + c.upX, py = this.y + c.upY * side, pz = this.z + c.upZ; let nx = c.upAxisX, ny = c.upAxisY, nz = c.upAxisZ, n = nx * nx + ny * ny + nz * nz;
		if (n < CAR_SMALL) { nx = 0; ny = 0; nz = 0; } else { n = 1 / sqrt(n); nx *= n; ny *= n; nz *= n; } ny *= side;
		this.upPX = px; this.upPY = py; this.upPZ = pz; this.upAX = nx; this.upAY = ny; this.upAZ = nz;
		const lx = this.ballX - px, ly = this.ballY - py, lz = this.ballZ - pz, dist = sqrt(lx * lx + ly * ly + lz * lz), r = c.upArm, k = c.knuckle, d = lx * nx + ly * ny + lz * nz, rp = sqrt(max(0.0, k * k - d * d));
		let vx = lx - d * nx, vy = ly - d * ny, vz = lz - d * nz; const flat = sqrt(vx * vx + vy * vy + vz * vz);
		if (dist >= r + k || dist <= abs(r - k) || d * d > k * k || flat > r + rp || flat < abs(r - rp) || flat < 1e-6) { const s = dist > 1e-6 ? r / dist : 0.0; this.upX = px + lx * s; this.upY = py + ly * s; this.upZ = pz + lz * s; return; }
		vx /= flat; vy /= flat; vz /= flat; const a = (r * r - rp * rp + flat * flat) / (2 * flat); let h = sqrt(max(0.0, r * r - a * a));
		const sx = ny * vz - nz * vy, sy = nz * vx - nx * vz, sz = nx * vy - ny * vx, mx = px + a * vx, my = py + a * vy, mz = pz + a * vz;
		// The joint above the lower one, seen along the strut
		if ((sx * this.legX + sy * this.legY + sz * this.legZ) * h < 0) h = -h; this.upX = mx + h * sx; this.upY = my + h * sy; this.upZ = mz + h * sz;
	}
	geometry(length: f64, steer: f64): void {
		const c = this.c; this.lowerArm(c.minStrut + length); let kx = this.legX, ky = this.legY, kz = this.legZ;
		if (c.wishbones) { this.upperArm(); kx = this.upX - this.ballX; ky = this.upY - this.ballY; kz = this.upZ - this.ballZ; let n = kx * kx + ky * ky + kz * kz; if (n < CAR_SMALL) { kx = 0; ky = 0; kz = 0; } else { n = 1 / sqrt(n); kx *= n; ky *= n; kz *= n; } }
		// Lean the upright with the steering axis, steer about it, add the static camber of the spindle
		let bw = 1 + kz, bx = -ky, by = kx, n = 1 / sqrt(bx * bx + by * by + bw * bw); bx *= n; by *= n; bw *= n;
		const s = Math.sin(steer * 0.5), aw = Math.cos(steer * 0.5), ax = kx * s, ay = ky * s, az = kz * s;
		const q0 = aw * bx + ax * bw + ay * 0 - az * by, q1 = aw * by - ax * 0 + ay * bw + az * bx, q2 = aw * 0 + ax * by - ay * bx + az * bw, q3 = aw * bw - ax * bx - ay * by - az * 0;
		const roll = c.camber * this.side * (CAR_PI / 360), rx = -Math.sin(roll), rw = Math.cos(roll);
		let qx = q3 * rx + q0 * rw, qy = q1 * rw + q2 * rx, qz = -q1 * rx + q2 * rw, qw = q3 * rw - q0 * rx; n = 1 / sqrt(qx * qx + qy * qy + qz * qz + qw * qw); qx *= n; qy *= n; qz *= n; qw *= n;
		this.rotX = qx; this.rotY = qy; this.rotZ = qz; this.rotW = qw;
		const x = c.hubX, y = c.hubY * this.side, z = c.hubZ, tx = 2 * (qy * z - qz * y), ty = 2 * (qz * x - qx * z), tz = 2 * (qx * y - qy * x);
		this.offX = x + qw * tx + qy * tz - qz * ty; this.offY = y + qw * ty + qz * tx - qx * tz; this.offZ = z + qw * tz + qx * ty - qy * tx; this.hubX = this.ballX + this.offX; this.hubY = this.ballY + this.offY; this.hubZ = this.ballZ + this.offZ;
		const vx = -2 * qz, vz = 2 * qx; this.axleX = qw * vx + qy * vz; this.axleY = 1 + qz * vx - qx * vz; this.axleZ = qw * vz - qy * vx;
	}
	// One tyre for a part of the step: force from the slip, on one ellipse for both ways
	private outX: f64 = 0; private outY: f64 = 0;
	private tyre(h: f64, macro: f64): void {
		const c = this.c, r = c.radius, vx = this.long, vy = this.late, rim = this.omega * r;
		if (!this.ground) { this.slipRatio = 0; this.slipX = 0; this.slipY = 0; this.slipAngle = 0; this.slide = 0; this.outX = 0; this.outY = 0; return; }
		const q = this.leanSlip, m = sqrt(1 + q * q), slipVX = rim / m - vx, slipVY = abs(rim) * q / m - vy; this.slipRatio = (rim - vx) / max(max(abs(vx), abs(rim)), 1.0);
		const ax = max(max(abs(vx), abs(rim)), 0.1), ay = max(abs(vx), 0.1); this.slipX = (this.slipX + slipVX * h / c.relaxX) / (1 + ax * h / c.relaxX); this.slipY = (this.slipY + slipVY * h / c.relaxY) / (1 + ay * h / c.relaxY);
		const sx = this.slipX, sy = Math.atan(this.slipY) / (CAR_PI * 0.5);
		// At a crawl the angle is read off the sideways speed alone
		const speed = vx * vx + vy * vy, angle = speed > CAR_SMALL ? CAR_DEG * Math.asin(carClamp(-vy / sqrt(speed), -1, 1)) : 0.0; this.slipAngle = carClamp(carMix(-(CAR_DEG * vy), angle, carClamp((speed - 0.01) / 0.09, 0, 1)), -90, 90); this.slide = sqrt(slipVX * slipVX + slipVY * slipVY);
		// Force which would stop the slip within the step
		const drive = this.drive / r, free = this.inertia * (this.omega - vx / r) / h / r, halt = -(vx / macro * this.massX + drive + free), most = this.braking / r, wantX = drive + carClamp(halt, -most, most) + free + this.slopeX, wantY = slipVY / macro * this.massY + this.slopeY;
		// Combined slip on one ellipse with the stiffness ratio of the curves
		const ratio = TYRE_RATIO, px = abs(sx) * this.spanX, py = abs(sy) * this.spanY, ny = py * ratio, slip = sqrt(px * px + ny * ny); let wx = px * (1 - c.bias) / c.maxX, wy = ny * c.bias / c.maxY, n = wx * wx + wy * wy;
		if (n > CAR_SMALL) { n = 1 / sqrt(n); wx *= n; wy *= n; } else { wx = 0; wy = 0; }
		const input = c.grip / this.friction * slip, mx = c.maxX * this.grip * this.scaleX, my = c.maxY * this.grip * this.scaleY, pile = 1 + this.bulk * carClamp(slip - 0.12, 0, 0.6);
		const fx = abs(mx * carMix(carLook(LUT_FX, px), carLook(LUT_FX, input) * wx, c.toLong)) * pile, fy = abs(my * carMix(carLook(LUT_FY, py), carLook(LUT_FY, input / ratio) * wy, c.toLateral)) * pile;
		this.outX = sx * wantX > 0 ? carClamp(wantX, -fx, fx) : 0.0; this.outY = sy * wantY > 0 ? carClamp(wantY, -fy, fy) : 0.0;
	}
	step(antilock: bool, h: f64, macro: f64, drive: f64, brake: f64, hand: f64, reflected: f64): void {
		const c = this.c, r = c.radius; this.inertia = c.inertia + reflected; this.drive = drive; brake += this.extra;
		// Anti-lock from the speed this wheel is about to have
		const next = (this.omega + this.alpha * h) * r, predicted = this.ground ? (next - this.long) / max(max(abs(this.long), abs(next)), 1.0) : 0.0; this.predicted = predicted;
		this.abs = antilock && brake > CAR_SMALL && this.ground && abs(this.long) > 5 && abs(predicted) > 0.1 && predicted * this.long < 0;
		this.brakeB = this.abs ? brake * carClamp(1 - (abs(predicted) - 0.1) * 5, 0, 1) : brake; this.hand = hand; this.braking = this.brakeB + c.rolling + hand;
		this.tyre(h, macro); const fx = this.outX, fy = this.outY;
		// Friction must not turn the slip round; brakes take the surplus
		const before = this.omega, most = abs((this.omega - this.long / r) * this.inertia / h + drive), rub = fx * r, held = carClamp(rub, -most, most), spare = carClamp(rub - held, -this.braking, this.braking);
		this.omega += h / this.inertia * (drive - held); const way = carSign(this.omega); this.omega += h / this.inertia * (-this.braking * way - spare); this.locked = way * this.omega <= 0 && this.braking > CAR_SMALL;
		if (this.locked) this.omega = 0; this.alpha = (this.omega - before) / h; this.sumX += fx * h; this.sumY += fy * h;
	}
}
export class CarAxle {
	set: AxleSetup; wl: CarWheel; wr: CarWheel; assist: f64 = 0; left: f64 = 0; right: f64 = 0; speed: f64 = 0; inertia: f64 = 0; drive: f64 = 0; tcs: bool = false; down: f64 = 0; forward: f64 = 0; lateral: f64 = 0; roadX: f64 = 0; roadY: f64 = 0;
	constructor(set: AxleSetup) { this.set = set; this.wl = new CarWheel(set.tyre, -1, set); this.wr = new CarWheel(set.tyre, 1, set); this.inertia = set.shaft; }
}

// ---------------------------------------------------------------- the car
export const PART_FRONT = 0, PART_REAR = 1, PART_LEFT = 2, PART_RIGHT = 3, PART_FRONT_LEFT = 4, PART_FRONT_RIGHT = 5, PART_REAR_LEFT = 6, PART_REAR_RIGHT = 7, PART_ROOF = 8, PART_UNDER = 9, PARTS = 10;
export const HIT_GROUND = 0, HIT_TREE = 1, HIT_STONE = 2, HIT_BOX = 3, HIT_CAR = 4, HIT_BUSH = 5, HITS = 12;
// Bumpers, sills, bonnet, boot and roof against the ground: ahead, across, up (shares of the box) and rubbing
const HULL: StaticArray<f64> = [1.0, 0.86, -0.42, 0.35, 1.0, 0.8, 0.02, 0.35, -1.0, 0.86, -0.40, 0.35, -1.0, 0.8, 0.16, 0.35, 0.3, 1.0, -0.36, 0.4, -0.3, 1.0, -0.36, 0.4, 0.3, 1.0, 0.05, 0.4, -0.3, 1.0, 0.05, 0.4, 0.12, 0.66, 0.62, 0.45, -0.42, 0.66, 0.6, 0.45];
const HULL_N = 10;
// a place where the body touches the ground: 9 numbers each (arm, normal, gap, sum, rubbing)
const hullC: StaticArray<f64> = new StaticArray<f64>(HULL_N * 2 * 9), hullPart: StaticArray<i32> = new StaticArray<i32>(HULL_N * 2);
// where the ball of a wheel met the ground
let swT: f64 = 0, swX: f64 = 0, swY: f64 = 0, swZ: f64 = 1, swMu: f64 = 1, swDeep: f64 = 0;

// The slope along which the tyre force is carried by the arms rather than by the spring, from the instant centre of the linkage
function carSwing(ax: f64, ay: f64, bx: f64, by: f64, cx: f64, cy: f64, dx: f64, dy: f64, px: f64, py: f64): f64 {
	let ux = bx - ax, uy = by - ay, n = sqrt(ux * ux + uy * uy); if (n < 1e-8) return 0; ux /= n; uy /= n; let vx = dx - cx, vy = dy - cy; n = sqrt(vx * vx + vy * vy); if (n < 1e-8) return 0; vx /= n; vy /= n;
	if (abs(ux * vy - uy * vx) < 1e-4) { const sx = ux + vx, sy = uy + vy; n = sqrt(sx * sx + sy * sy); return n > 1e-8 && abs(sx / n) > 1e-4 ? sy / sx : 0.0; }
	const det = (ax - bx) * (cy - dy) - (ay - by) * (cx - dx); if (abs(det) * 1e4 <= 1e-8) return 0;
	const s = ax * by - ay * bx, t = cx * dy - cy * dx, ix = (s * (cx - dx) - (ax - bx) * t) / det, iy = (s * (cy - dy) - (ay - by) * t) / det; return abs(ix - px) * 100 > 1e-4 ? (iy - py) / (ix - px) : 0.0;
}

export class CarBody {
	setup: CarSetup; mass: f64; g: f64 = 9.81; comX: f64; comZ: f64;
	px: f64 = 0; py: f64 = 0; pz: f64 = 0; qx: f64 = 0; qy: f64 = 0; qz: f64 = 0; qw: f64 = 1; vx: f64 = 0; vy: f64 = 0; vz: f64 = 0; wx: f64 = 0; wy: f64 = 0; wz: f64 = 0;
	lvx: f64 = 0; lvy: f64 = 0; lvz: f64 = 0; lwx: f64 = 0; lwy: f64 = 0; lwz: f64 = 0; ax: f64 = 0; ay: f64 = 0; az: f64 = 0; awx: f64 = 0; awy: f64 = 0; awz: f64 = 0; tx: f64 = 0; ty: f64 = 0; tz: f64 = 0;
	fx: f64 = 1; fy: f64 = 0; fz: f64 = 0; rx: f64 = 0; ry: f64 = 1; rz: f64 = 0; ux: f64 = 0; uy: f64 = 0; uz: f64 = 1; ox: f64 = 0; oy: f64 = 0; oz: f64 = 0;
	ix: f64; iy: f64; iz: f64; wheel: StaticArray<CarWheel>; front: CarAxle; rear: CarAxle; clock: f64 = 0; torqueCurve: StaticArray<f64>; ratios: StaticArray<f64>; base: f64;
	rpm: f64 = 0; engineSpeed: f64 = 0; realThrottle: f64 = 0; limiterClock: f64 = 0; engineOn: bool = true; angle: f64 = 0; clutchTorque: f64 = 0; engineTorque: f64 = 0; fuel: bool = false; driven: bool = false;
	gear: i32 = 0; target: i32 = 0; ratio: f64 = 0; inGear: bool = true; shiftClock: f64 = 0; autoClock: f64 = 0; revMatch: bool = false; cut: bool = false;
	throttle: f64 = 0; brake: f64 = 0; steer: f64 = 0; hand: f64 = 0; clutch: f64 = 0; finalSteer: f64 = 0; forward: f64 = 0; lateral: f64 = 0; wheelsDown: i32 = 0; air: bool = false; airTime: f64 = 0; scrape: f64 = 0;
	assist: f64 = 0; restZ: f64 = 0; caseSum: f64 = 0; held: bool = false; // held: the marshal has a hand on it, nothing moves before green
	power: f64 = 1; // share of the engine's torque
	// ----- for picture and sound
	posX: f64 = 0; posY: f64 = 0; posZ: f64 = 0; rotX: f64 = 0; rotY: f64 = 0; rotZ: f64 = 0; rotW: f64 = 1; heading: f64 = 0; velX: f64 = 0; velY: f64 = 0; velZ: f64 = 0; speed: f64 = 0;
	wasX: f64 = 0; wasY: f64 = 0; wasZ: f64 = 0; wasQx: f64 = 0; wasQy: f64 = 0; wasQz: f64 = 0; wasQw: f64 = 1;
	redline: f64 = 6000; idle: f64 = 900; gasNow: f64 = 0; brakeNow: f64 = 0; clutchNow: f64 = 0; handNow: f64 = 0; steerNow: f64 = 0; boost: f64 = 0; limiter: bool = false; splash: f64 = 0; slipSound: f64 = 0; rollSound: f64 = 0;
	damage: StaticArray<f64> = new StaticArray<f64>(PARTS); dirt: StaticArray<f64> = new StaticArray<f64>(PARTS);
	hitCount: i32 = 0; hitX: StaticArray<f64> = new StaticArray<f64>(HITS); hitY: StaticArray<f64> = new StaticArray<f64>(HITS); hitZ: StaticArray<f64> = new StaticArray<f64>(HITS); hitForce: StaticArray<f64> = new StaticArray<f64>(HITS); hitWith: StaticArray<i32> = new StaticArray<i32>(HITS); hitWhich: StaticArray<i32> = new StaticArray<i32>(HITS); hitPart: StaticArray<i32> = new StaticArray<i32>(HITS);
	// ----- for the contacts: the outline seen from above and where it was one step ago
	index: i32 = 0; ghost: f64 = 0; flatC: f64 = 1; flatS: f64 = 0; halfL: f64 = 2; halfW: f64 = 0.9; low: f64 = 0; high: f64 = 1; midX: f64 = 0; midY: f64 = 0; memId: StaticArray<i32> = new StaticArray<i32>(4); memX: StaticArray<f64> = new StaticArray<f64>(4); memY: StaticArray<f64> = new StaticArray<f64>(4); touching: i32 = 0; rub: f64 = 0; // rub: m/s along something it leans on, for the sound

	constructor(s: CarSetup) {
		this.setup = s; this.mass = s.mass; this.comX = s.comX; this.comZ = s.comZ; this.torqueCurve = carSample(s.torque, 32, s.idle, s.redline); this.redline = s.redline; this.idle = s.idle;
		const n = s.gears; this.ratios = new StaticArray<f64>(n); for (let i = 0; i < n; i++) { const f = n > 1 ? Math.pow(<f64>i / <f64>(n - 1), 1 - s.gearBias) : 0.0; this.ratios[i] = s.first + (s.top - s.first) * f; }
		// A box with a little of its mass moved to the ends, as in a real shell
		this.ix = s.mass / 12 * (s.width * s.width + s.height * s.height); this.iy = s.mass / 12 * (s.length * s.length + s.height * s.height); this.iz = s.mass / 12 * (s.length * s.length + s.width * s.width);
		this.front = new CarAxle(s.front); this.rear = new CarAxle(s.rear); this.wheel = new StaticArray<CarWheel>(4); this.wheel[0] = this.front.wl; this.wheel[1] = this.front.wr; this.wheel[2] = this.rear.wl; this.wheel[3] = this.rear.wr;
		const base = s.front.x - s.rear.x; this.base = base; const f = s.mass * (s.comX - s.rear.x) / base * 0.5; this.wheel[0].mass = f; this.wheel[1].mass = f; this.wheel[2].mass = s.mass * 0.5 - f; this.wheel[3].mass = s.mass * 0.5 - f;
		this.put(0, 0, 0, 0);
	}
	// Puts the car down on its wheels at a place in the game's axes, at rest in neutral with the engine idling. `a` counts to the right here
	put(x: f64, y: f64, z: f64, a: f64): void {
		const s = this.setup; this.qx = 0; this.qy = 0; this.qz = Math.sin(a * 0.5); this.qw = Math.cos(a * 0.5); this.px = -z; this.py = x;
		this.vx = 0; this.vy = 0; this.vz = 0; this.wx = 0; this.wy = 0; this.wz = 0; this.lvx = 0; this.lvy = 0; this.lvz = 0; this.lwx = 0; this.lwy = 0; this.lwz = 0;
		this.rpm = s.idle; this.engineSpeed = s.idle / CAR_RPM; this.realThrottle = 0; this.limiterClock = s.limiter; this.engineOn = true; this.angle = 0; this.clutchTorque = 0; this.engineTorque = 0;
		this.gear = 0; this.target = 0; this.ratio = 0; this.inGear = true; this.shiftClock = 0; this.autoClock = 0; this.revMatch = false; this.cut = false;
		this.throttle = 0; this.brake = 0; this.steer = 0; this.hand = 0; this.clutch = 0; this.finalSteer = 0; this.forward = 0; this.lateral = 0; this.wheelsDown = 0; this.air = false; this.airTime = 0; this.scrape = 0; this.boost = 0;
		for (let k = 0; k < 2; k++) { const v = k == 0 ? this.front : this.rear; v.assist = 0; v.left = 0; v.right = 0; v.speed = 0; v.inertia = v.set.shaft; v.drive = 0; v.tcs = false; v.down = 0; v.forward = 0; v.lateral = 0; v.roadX = 0; v.roadY = 0; }
		let rest: f64 = 0;
		for (let i = 0; i < 4; i++) {
			const w = this.wheel[i], c = w.c; w.omega = 0; w.alpha = 0; w.slipX = 0; w.slipY = 0; w.fx = 0; w.fy = 0; w.tx = 0; w.ty = 0; w.tz = 0; w.predicted = 0; w.slipRatio = 0; w.slipAngle = 0; w.slide = 0; w.force = 0; w.steer = 0; w.spin = 0; w.extra = 0; w.seeded = false; w.locked = false; w.abs = false;
			// Where the spring carries its share of the body
			w.settle(1); const length = carClamp(c.stroke - (w.mass * this.g - c.preload) / c.spring, 0, c.stroke); w.geometry(length, 0); w.length = length; w.limit = length; w.speed = 0; rest += w.hubZ - c.radius;
		}
		rest /= 4; this.restZ = rest;
		// Body origin above the road, then the centre of mass
		this.pz = y - rest + this.comZ; const fx = Math.cos(a), fy = Math.sin(a); this.px += fx * this.comX; this.py += fy * this.comX;
		this.basis(); this.remember(); this.show(1); for (let k = 0; k < 4; k++) this.memId[k] = 0; this.outline();
	}
	// The same on sloping ground, in the game's heading (positive to the left)
	place(ground: Ground, x: f64, z: f64, heading: f64): void {
		const a = -heading; ground.probe(x, z); const y = ground.height; this.put(x, y, z, a);
		// the plane through the four tyres
		const c = Math.cos(a), s = Math.sin(a), f = this.setup.front.x, r = this.setup.rear.x, t = this.setup.front.track * 0.5; let hf: f64 = 0, hr: f64 = 0, hl: f64 = 0, hh: f64 = 0;
		for (let i = 0; i < 4; i++) { const ax = i < 2 ? f : r, ay = (i & 1) == 0 ? -t : t, X = c * ax - s * ay, Y = s * ax + c * ay; ground.probe(x + Y, z - X); const h = ground.height; if (i < 2) hf += h * 0.5; else hr += h * 0.5; if ((i & 1) == 0) hl += h * 0.5; else hh += h * 0.5; }
		const pitch = Math.atan((hf - hr) / (f - r)), roll = -Math.atan((hh - hl) / (2 * t)), sp = Math.sin(-pitch * 0.5), cp = Math.cos(pitch * 0.5), sr = Math.sin(-roll * 0.5), cr = Math.cos(roll * 0.5), sy = this.qz, cy = this.qw;
		// yaw, then pitch about Y (nose up is negative there), then roll about X
		const ay = cy * sp, ax = -sy * sp, az = sy * cp, aw = cy * cp; this.qx = aw * sr + ax * cr; this.qy = ay * cr + az * sr; this.qz = -ay * sr + az * cr; this.qw = aw * cr - ax * sr;
		this.px = -z; this.py = x; this.pz = 0; this.basis(); const mid = (hf * -r + hr * f) / (f - r), dz = this.comZ - this.restZ; this.px += this.fx * this.comX + this.ux * dz; this.py += this.fy * this.comX + this.uy * dz; this.pz = mid + this.fz * this.comX + this.uz * dz; this.basis(); this.remember(); this.show(1); this.outline();
	}
	basis(): void {
		const x = this.qx, y = this.qy, z = this.qz, w = this.qw; this.fx = 1 - 2 * (y * y + z * z); this.fy = 2 * (x * y + w * z); this.fz = 2 * (x * z - w * y); this.rx = 2 * (x * y - w * z); this.ry = 1 - 2 * (x * x + z * z); this.rz = 2 * (y * z + w * x); this.ux = 2 * (x * z + w * y); this.uy = 2 * (y * z - w * x); this.uz = 1 - 2 * (x * x + y * y);
		this.ox = this.px - this.fx * this.comX - this.ux * this.comZ; this.oy = this.py - this.fy * this.comX - this.uy * this.comZ; this.oz = this.pz - this.fz * this.comX - this.uz * this.comZ;
	}

	// ---------------------------------------------------------------- the ground under a wheel
	// Moves a ball down the strut until it meets the ground: Newton on the plane under the ball, two or three rounds
	private sweep(ground: Ground, ax: f64, ay: f64, az: f64, dx: f64, dy: f64, dz: f64, r: f64): void {
		let t: f64 = 0, deep: f64 = 0, nx: f64 = 0, ny: f64 = 0, nz: f64 = 1, px = ax, py = ay;
		for (let i = 1; i <= 4; i++) {
			ground.probe(py, -px); const h = ground.height; nx = -ground.nz; ny = ground.nx; nz = ground.ny; const gap = (ax - px) * nx + (ay - py) * ny + (az - h) * nz - r, rate = -(dx * nx + dy * ny + dz * nz), now = rate > 0.05 ? max(gap, 0.0) / rate : Infinity; deep = min(gap, 0.0);
			const done = abs(now - t) < 1e-5 && i > 1; t = now; if (done || now == Infinity) break; px = ax + dx * now - nx * (r + deep); py = ay + dy * now - ny * (r + deep);
		}
		swT = t; swX = nx; swY = ny; swZ = nz; swMu = ground.grip; swDeep = deep;
	}
	private touch(w: CarWheel, ground: Ground): void {
		const c = w.c, lean = abs(w.legZ), bx = w.ballX + w.offX, by = w.ballY + w.offY, bz = w.topZ + w.offZ - lean * c.minStrut;
		let ax = this.fx * bx + this.rx * by + this.ux * bz + this.ox, ay = this.fy * bx + this.ry * by + this.uy * bz + this.oy, az = this.fz * bx + this.rz * by + this.uz * bz + this.oz;
		const dx = -this.ux, dy = -this.uy, dz = -this.uz, reach = lean * c.stroke; let r = c.radius, half = c.width * 0.5; w.reach = reach;
		if (c.ray) {
			const sx = this.fx * w.axleX + this.rx * w.axleY + this.ux * w.axleZ, sy = this.fy * w.axleX + this.ry * w.axleY + this.uy * w.axleZ, sz = this.fz * w.axleX + this.rz * w.axleY + this.uz * w.axleZ; half *= w.side; ax += sx * half; ay += sy * half; az += sz * half;
			this.sweep(ground, ax, ay, az, dx, dy, dz, 0); swT -= r; ax += dx * r; ay += dy * r; az += dz * r; r = 0;
		} else {
			this.sweep(ground, ax, ay, az, dx, dy, dz, r);
			// A ball is wider than a wheel: when it touches beyond the tread, a ball as wide as the tyre looks again from the same lowest point
			const s = Math.sin(w.steer), q = Math.cos(w.steer), aside = swX * (this.rx * q - this.fx * s) + swY * (this.ry * q - this.fy * s) + swZ * (this.rz * q - this.fz * s);
			if (swT <= reach && (r + swDeep) * abs(aside) > half) { ax += dx * (r - half); ay += dy * (r - half); az += dz * (r - half); r = half; this.sweep(ground, ax, ay, az, dx, dy, dz, r); }
		}
		const t = swT, nx = swX, ny = swY, nz = swZ; w.hit = t <= reach;
		if (w.hit) {
			w.distance = max(t, 0.0) + c.radius; w.nx = nx; w.ny = ny; w.nz = nz; w.mu = swMu; r += swDeep; w.px = ax + dx * t - nx * r; w.py = ay + dy * t - ny * r; w.pz = az + dz * t - nz * r;
			const lx = w.px - this.px, ly = w.py - this.py, lz = w.pz - this.pz; w.ux = this.vx + (this.wy * lz - this.wz * ly); w.uy = this.vy + (this.wz * lx - this.wx * lz); w.uz = this.vz + (this.wx * ly - this.wy * lx);
			const l = ground.loose; w.loose = l; w.drag = ground.drag; w.water = max(0.0, ground.water); w.surface = ground.kind; w.spanX = 1 / (1 + 1.3 * l); w.spanY = 1 / (1 + 0.9 * l); w.bulk = 0.45 * l;
		} else { w.distance = reach + c.radius; w.nx = 0; w.ny = 0; w.nz = 0; w.mu = 1; w.px = 0; w.py = 0; w.pz = 0; w.ux = 0; w.uy = 0; w.uz = 0; w.loose = 0; w.drag = 0; w.water = 0; w.spanX = 1; w.spanY = 1; w.bulk = 0; }
	}

	// ---------------------------------------------------------------- struts
	private prepare(w: CarWheel, dt: f64): void {
		const c = w.c; w.from = w.length; w.fromHub = w.hubZ; w.lean = abs(w.legZ); w.wasLimit = w.limit; w.limit = carClamp(max(0.0, w.distance - c.radius) / w.reach, 0, 1) * c.stroke; w.rate = (w.limit - w.wasLimit) / dt;
		const m = 2 * c.inertia / (c.radius * c.radius) + c.unsprung; w.unsprung = m; const critical = 2 * sqrt(c.spring * w.mass); w.outDamp = c.rebound * critical; w.inDamp = c.bump * critical;
		const sx = this.fx * w.legX + this.rx * w.legY + this.ux * w.legZ, sy = this.fy * w.legX + this.ry * w.legY + this.uy * w.legZ, sz = this.fz * w.legX + this.rz * w.legY + this.uz * w.legZ; w.sx = sx; w.sy = sy; w.sz = sz;
		// The mount's own acceleration leaves the wheel behind or pushes it
		const mx = this.fx * w.topX + this.rx * w.topY + this.ux * w.topZ + (this.ox - this.px), my = this.fy * w.topX + this.ry * w.topY + this.uy * w.topZ + (this.oy - this.py), mz = this.fz * w.topX + this.rz * w.topY + this.uz * w.topZ + (this.oz - this.pz);
		const tx = this.awy * mz - this.awz * my, ty = this.awz * mx - this.awx * mz, tz = this.awx * my - this.awy * mx, ix = this.wy * mz - this.wz * my, iy = this.wz * mx - this.wx * mz, iz = this.wx * my - this.wy * mx, jx = this.wy * iz - this.wz * iy, jy = this.wz * ix - this.wx * iz, jz = this.wx * iy - this.wy * ix;
		const a = (this.ax + tx + jx) * sx + (this.ay + ty + jy) * sy + (this.az + tz + jz) * sz; w.steady = m * this.g * sz + c.preload + m * a; w.touched = false;
	}
	// Both wheels of an axle at 1/480 s with the anti-roll bar between them. Each strut is free, on its bump stop, or held up by the road
	private springs(l: CarWheel, r: CarWheel, bar: f64, dt: f64, droop: f64): void {
		const steps = max(1.0, Math.ceil(dt * 480 - 1e-6)), h = dt / steps, implicit = h * h * bar, pl = l.lean, pr = r.lean;
		for (let step: f64 = 1; step <= steps; step += 1.0) {
			const tilt = l.fromHub - (l.length - l.from) * pl - r.fromHub + (r.length - r.from) * pr, gl = max(0.0, l.wasLimit + l.rate * step * h), gr = max(0.0, r.wasLimit + r.rate * step * h), lowL = -l.length / h, lowR = -r.length / h, topL = (gl - l.length) / h, topR = (gr - r.length) / h;
			const fl = l.c.spring * (l.c.stroke - l.length) + l.steady + bar * tilt * pl, fr = r.c.spring * (r.c.stroke - r.length) + r.steady - bar * tilt * pr, dl = l.speed + h * fl / l.unsprung > 0 ? l.outDamp : l.inDamp, dr = r.speed + h * fr / r.unsprung > 0 ? r.outDamp : r.inDamp;
			const bl = l.unsprung + h * dl * droop + h * h * l.c.spring, br = r.unsprung + h * dr * droop + h * h * r.c.spring, al = bl + implicit * pl * pl, ar = br + implicit * pr * pr, ql = l.unsprung * l.speed + h * fl, qr = r.unsprung * r.speed + h * fr, shared = -implicit * pl * pr, det = bl * br + implicit * (bl * pr * pr + br * pl * pl);
			let vl: f64 = 0, vr: f64 = 0, onL = 0, onR = 0, k = 0;
			while (k < 9) {
				const sl = k < 3 ? 0 : k < 6 ? 1 : 2, sr = k - sl * 3; k++; vl = sl == 1 ? lowL : topL; vr = sr == 1 ? lowR : topR;
				if (sl == 0 && sr == 0) { vl = (ql * ar - shared * qr) / det; vr = (qr * al - shared * ql) / det; } else if (sl == 0) vl = (ql - shared * vr) / al; else if (sr == 0) vr = (qr - shared * vl) / ar;
				const el = al * vl + shared * vr - ql, er = ar * vr + shared * vl - qr, tl = 1e-8 * (1 + abs(ql)), tr = 1e-8 * (1 + abs(qr));
				if (vl >= lowL - 1e-9 && vl <= topL + 1e-9 && vr >= lowR - 1e-9 && vr <= topR + 1e-9 && (sl != 1 || el >= -tl) && (sr != 1 || er >= -tr) && (sl != 2 || el <= tl) && (sr != 2 || er <= tr)) { onL = sl; onR = sr; k = 9; }
			}
			l.length = carClamp(l.length + h * vl, 0, gl); r.length = carClamp(r.length + h * vr, 0, gr); l.speed = onL == 2 ? min(vl, l.rate) : onL == 1 ? 0.0 : vl; r.speed = onR == 2 ? min(vr, r.rate) : onR == 1 ? 0.0 : vr; if (onL == 2) l.touched = true; if (onR == 2) r.touched = true;
		}
		l.ground = l.hit && l.touched; r.ground = r.hit && r.touched;
	}
	private jacking(w: CarWheel): f64 {
		if (!w.hit) return 0; const lx = w.px - this.px, ly = w.py - this.py, lz = w.pz - this.pz, bx = lx * this.fx + ly * this.fy + lz * this.fz, by = lx * this.rx + ly * this.ry + lz * this.rz, bz = lx * this.ux + ly * this.uy + lz * this.uz, cx = bx + this.comX, cy = by, cz = bz + this.comZ;
		const ex = w.ballX - w.pivX, ey = w.ballY - w.pivY, ez = w.ballZ - w.pivZ, vx = w.armAY * ez - w.armAZ * ey, vy = w.armAZ * ex - w.armAX * ez, vz = w.armAX * ey - w.armAY * ex; let pitch: f64 = 0, roll: f64 = 0;
		if (w.c.wishbones) {
			const gx = w.upX - w.upPX, gy = w.upY - w.upPY, gz = w.upZ - w.upPZ, qx = w.upAY * gz - w.upAZ * gy, qy = w.upAZ * gx - w.upAX * gz, qz = w.upAX * gy - w.upAY * gx;
			pitch = carSwing(w.ballX, w.ballZ, w.ballX - vz, w.ballZ + vx, w.upX, w.upZ, w.upX - qz, w.upZ + qx, cx, cz); roll = carSwing(w.ballY, w.ballZ, w.ballY - vz, w.ballZ + vy, w.upY, w.upZ, w.upY - qz, w.upZ + qy, cy, cz);
		} else { pitch = carSwing(w.ballX, w.ballZ, w.ballX - vz, w.ballZ + vx, w.topX, w.topZ, w.topX - w.legZ, w.topZ + w.legX, cx, cz); roll = carSwing(w.ballY, w.ballZ, w.ballY - vz, w.ballZ + vy, w.topY, w.topZ, w.topY - w.legZ, w.topZ + w.legY, cy, cz); }
		const fx = w.tx * this.fx + w.ty * this.fy + w.tz * this.fz, fy = w.tx * this.rx + w.ty * this.ry + w.tz * this.rz, up = max(0.1, this.ux * w.nx + this.uy * w.ny + this.uz * w.nz); return (fx * pitch + fy * roll) * up;
	}
	// How heavy the body feels when it is pushed at a point along a direction
	heft(lx: f64, ly: f64, lz: f64, dx: f64, dy: f64, dz: f64): f64 {
		const cx = ly * dz - lz * dy, cy = lz * dx - lx * dz, cz = lx * dy - ly * dx, a = cx * this.fx + cy * this.fy + cz * this.fz, b = cx * this.rx + cy * this.ry + cz * this.rz, c = cx * this.ux + cy * this.uy + cz * this.uz; return 1 / (1 / this.mass + a * a / this.ix + b * b / this.iy + c * c / this.iz);
	}
	private strutForce(w: CarWheel, other: CarWheel, bar: f64, dt: f64): void {
		const c = w.c; w.axX = this.fx * w.axleX + this.rx * w.axleY + this.ux * w.axleZ; w.axY = this.fy * w.axleX + this.ry * w.axleY + this.uy * w.axleZ; w.axZ = this.fz * w.axleX + this.rz * w.axleY + this.uz * w.axleZ; let force = this.jacking(w);
		const sx = this.fx * w.legX + this.rx * w.legY + this.ux * w.legZ, sy = this.fy * w.legX + this.ry * w.legY + this.uy * w.legZ, sz = this.fz * w.legX + this.rz * w.legY + this.uz * w.legZ; w.sx = sx; w.sy = sy; w.sz = sz;
		if (!w.hit) { w.force = 0; w.massN = 0; w.massX = 0; w.massY = 0; return; }
		const nx = w.nx, ny = w.ny, nz = w.nz, lx = w.px - this.px, ly = w.py - this.py, lz = w.pz - this.pz;
		// Rolling and sideways directions on the ground
		let gx = w.axY * nz - w.axZ * ny, gy = w.axZ * nx - w.axX * nz, gz = w.axX * ny - w.axY * nx, n = gx * gx + gy * gy + gz * gz; if (n < CAR_SMALL) n = 0; else n = 1 / sqrt(n); gx *= n; gy *= n; gz *= n;
		const d = w.axX * nx + w.axY * ny + w.axZ * nz; let hx = w.axX - d * nx, hy = w.axY - d * ny, hz = w.axZ - d * nz; n = hx * hx + hy * hy + hz * hz; if (n < CAR_SMALL) n = 0; else n = 1 / sqrt(n); hx *= n; hy *= n; hz *= n;
		const mn = this.heft(lx, ly, lz, nx, ny, nz), mx = this.heft(lx, ly, lz, gx, gy, gz), my = this.heft(lx, ly, lz, hx, hy, hz); w.massN = mn; if (!w.ground) force = 0; const inv = 1 / dt, critical = 2 * sqrt(c.spring * w.mass);
		// The source compares these two limits with values per centimetre
		const k = min(400 * mn * inv * inv, c.spring), damp = min(100 * mn * inv, (w.speed > 0 ? c.rebound : c.bump) * critical), strut = k * (c.stroke - w.length) - damp * w.speed, sway = (w.hubZ - other.hubZ) * bar;
		force += strut * (sx * nx + sy * ny + sz * nz) + sway * (this.ux * nx + this.uy * ny + this.uz * nz); const squeeze = 1 - w.length / c.stroke, vn = w.ux * nx + w.uy * ny + w.uz * nz, stop = -vn * mn * inv, hold = (carOver(this.g * mn, nz) + stop * carClamp(squeeze / 0.1, 0, 1)) * 0.99;
		force += max(0.0, min(hold, c.preload * (sx * nx + sy * ny + sz * nz)));
		if (w.length < 1e-6) {
			// On the bump stop: carry the body with what is left of the tyre
			const wx = this.fx * w.hubX + this.rx * w.hubY + this.ux * w.hubZ + (this.ox - w.px), wy = this.fy * w.hubX + this.ry * w.hubY + this.uy * w.hubZ + (this.oy - w.py), wz = this.fz * w.hubX + this.rz * w.hubY + this.uz * w.hubZ + (this.oz - w.pz);
			force += max(0.0, stop) * 0.99 * c.bottom + (c.radius - (wx * nx + wy * ny + wz * nz)) * k - vn * damp * 0.01;
		}
		w.force = force; const share = max(force, 0.0) / this.g / this.mass; w.massX = mx * share; w.massY = my * share;
	}
	private prepareTyre(w: CarWheel): void {
		const c = w.c, nx = w.nx, ny = w.ny, nz = w.nz; let gx = w.axY * nz - w.axZ * ny, gy = w.axZ * nx - w.axX * nz, gz = w.axX * ny - w.axY * nx, scale = sqrt(gx * gx + gy * gy + gz * gz); if (scale > 1e-4) { gx /= scale; gy /= scale; gz /= scale; } else { gx = 0; gy = 0; gz = 0; } w.gx = gx; w.gy = gy; w.gz = gz; w.scaleX = scale;
		const d = w.axX * nx + w.axY * ny + w.axZ * nz; let hx = w.axX - d * nx, hy = w.axY - d * ny, hz = w.axZ - d * nz; scale = sqrt(hx * hx + hy * hy + hz * hz); if (scale > 1e-4) { hx /= scale; hy /= scale; hz /= scale; } else { hx = 0; hy = 0; hz = 0; } w.hx = hx; w.hy = hy; w.hz = hz; w.scaleY = scale;
		w.long = gx * w.ux + gy * w.uy + gz * w.uz; w.late = hx * w.ux + hy * w.uy + hz * w.uz; w.friction = 0.5 * (c.grip + w.mu); w.load = max(0.0, w.force); w.slopeX = 0; w.slopeY = 0;
		if (w.ground) { w.slopeY = hz * w.load; if (w.locked) { const most = w.braking / c.radius; w.slopeX = carClamp(gz * w.load, -most, most); } }
		const usual = w.mass * 9.81, x = carOver(w.load, usual), b = (1 - c.loadScale) / (2 + 2 * c.loadScale); w.grip = w.friction * x / (1 + b * x) * usual; let lean: f64 = 0; w.camber = 0;
		if (w.ground) { const sine = carClamp(d, -1, 1), deg = CAR_DEG * Math.asin(sine); w.camber = w.side > 0 ? -deg : deg; const drift = max(0.0, carLook(LUT_DRIFT, abs(deg) / 90)), most = abs(sine) / sqrt(max(CAR_SMALL, 1 - sine * sine)); lean = carClamp(deg > 0 ? -drift : drift, -most, most); }
		w.leanSlip = lean; w.sumX = 0; w.sumY = 0;
		// Spin momentum about the axle before this step
		const spin = c.inertia * w.omega; if (w.seeded) { w.spinX = w.lastX * spin; w.spinY = w.lastY * spin; w.spinZ = w.lastZ * spin; } else { w.spinX = w.axX * spin; w.spinY = w.axY * spin; w.spinZ = w.axZ * spin; }
	}

	// ---------------------------------------------------------------- engine, clutch and gears
	private engineStep(h: f64, throttle: f64): void {
		const s = this.setup, top = s.engine * this.power, start = s.startFriction + s.idle * s.friction, idle = carClamp(start / (start + top * this.torqueCurve[0]), 0, 1), over = this.rpm > s.redline, load = this.driven ? this.clutchTorque : 0.0; let fuel = throttle > CAR_SMALL, spark = true;
		if (this.engineOn) {
			this.limiterClock = min(over ? 0.0 : this.limiterClock + h, s.limiter * 10); spark = !this.cut && !over && this.limiterClock >= s.limiter - 1e-6;
			if (this.rpm < s.idle) {
				this.realThrottle = carEase(this.realThrottle, 1, h, s.idleRate);
				// Throttle which carries the load at this speed
				const rpm = abs(this.rpm), mech = s.startFriction + s.friction * rpm, p = s.pumping * rpm, most = top * carLook(this.torqueCurve, (rpm - s.idle) / (s.redline - s.idle)), b = mech + most + 2 * p, c = max(0.0, load) + mech + p; let need: f64 = 1;
				if (p > CAR_SMALL) { const disc = b * b - 4 * p * c; if (disc > 0) need = (b - sqrt(disc)) / (2 * p); } else need = c / (mech + most);
				this.realThrottle = max(carClamp(need, 0, 1), this.realThrottle); fuel = true; spark = true;
			} else this.realThrottle = carMix(idle - 1e-3, 1, throttle);
			if (this.rpm <= 0.7 * s.idle) { this.engineOn = false; fuel = false; spark = false; }
		} else { fuel = false; spark = false; if (this.rpm > 0.7 * s.idle) { this.engineOn = true; fuel = true; spark = true; } }
		const rpm = abs(this.rpm), rub = s.startFriction + s.friction * rpm + s.pumping * rpm * carClamp(1 - this.realThrottle, 0, 1), made = fuel && spark ? this.realThrottle * (rub + top * carLook(this.torqueCurve, (rpm - s.idle) / (s.redline - s.idle))) : 0.0;
		this.engineSpeed += h / s.flywheel * (made - load); const way = carSign(this.engineSpeed); this.engineSpeed -= h / s.flywheel * rub * way; if (carSign(this.engineSpeed) != way) this.engineSpeed = 0; this.rpm = CAR_RPM * this.engineSpeed; this.engineTorque = made - rub * way; this.fuel = fuel && spark;
	}
	private clutchStep(h: f64, pedal: f64, outSpeed: f64, outInertia: f64, outStiffness: f64): void {
		const s = this.setup, ratio = this.ratio, square = ratio != 0 ? 1 / (ratio * ratio) : 0.0, shaft = outSpeed * ratio, inertia = outInertia * square, stiff = outStiffness * square, lock = carClamp((ratio != 0 ? 1.0 : 0.0) - carClamp(pedal, 0, 1), 0, 1), slip = (this.engineSpeed - shaft) * lock;
		const reduced = carOver(inertia * s.flywheel, inertia + s.flywheel), series = carOver(stiff * s.clutchStiffness, stiff + s.clutchStiffness), damp = 2 * sqrt(series * reduced) * s.clutchDamping, gain = series * h + damp; let torque = (series * this.angle + gain * slip) / (1 + carOver(gain * h, reduced)); const most = s.engine * s.clutch * lock;
		if (abs(torque) > most) torque = carSign(torque) * most; else this.angle += slip * h; this.angle *= lock; this.clutchTorque = torque;
	}
	private shiftTo(gear: i32, instant: bool): bool {
		const s = this.setup; if (gear == this.gear || gear > s.gears || gear < -1 || !this.inGear) return false; if (s.sequential) gear = gear > this.gear + 1 ? this.gear + 1 : gear < this.gear - 1 ? this.gear - 1 : gear; const to = gear < 0 ? -gear : gear, now = this.gear < 0 ? -this.gear : this.gear;
		this.target = gear; this.ratio = 0; this.inGear = false; this.revMatch = to < now && gear != 0; this.cut = s.sequential && to > now && to != 1; this.shiftClock = instant ? 0.0 : s.shift; return true;
	}
	private advanceShift(h: f64): void {
		if (this.inGear) return; this.shiftClock = max(0.0, this.shiftClock - h); if (this.shiftClock > 1e-6) return; this.gear = this.target; this.inGear = true; this.revMatch = false; this.cut = false;
		this.ratio = this.gear > 0 ? this.ratios[this.gear - 1] : this.gear < 0 ? -this.ratios[-this.gear - 1] : 0.0;
	}
	// By hand. The automatic keeps out of it for the next five seconds
	setGear(gear: i32): bool { this.autoClock = -5; return this.shiftTo(gear, false); }
	private automatic(h: f64, input: CarInput): void {
		const s = this.setup; this.autoClock += h; if (this.autoClock <= 0) return; this.autoClock -= s.refresh; if (this.air || !this.inGear) return; const v = this.forward; let want = -9;
		if (this.gear == 0) { want = input.throttle > CAR_SMALL ? 1 : input.brake > CAR_SMALL ? -1 : -9; if (want == -9) return; } else if (abs(v) < 1 || v * <f64>this.gear < 0) want = input.throttle > CAR_SMALL ? 1 : input.brake > CAR_SMALL ? -1 : 0;
		// Every shift restarts the clock
		if (want != -9) { this.shiftTo(want, s.instant); this.autoClock = s.instant ? s.refresh : 0.0; return; }
		// Speed at the limiter in each gear
		let r: f64 = 0, n: f64 = 0; if (s.front.torque > CAR_SMALL) { r += s.front.tyre.radius / s.front.ratio; n += 1; } if (s.rear.torque > CAR_SMALL) { r += s.rear.tyre.radius / s.rear.ratio; n += 1; } r /= n;
		const top = s.redline / CAR_RPM * r / s.caseRatio; let up = s.up, down = s.down; if (!s.sport) { const press = carCurve(CURVE_SHIFT, max(this.throttle, this.brake)); up *= press; down *= press; } down = max(s.idle / s.redline, min(down, up)); up = max(up, down);
		const now = this.gear < 0 ? -this.gear : this.gear, first = now - s.downSteps > 1 ? now - s.downSteps : 1, last = now + s.upSteps < s.gears ? now + s.upSteps : s.gears; let goal = first, i = last; while (i > first) { if (abs(v) > (now > i ? down : up) * top / this.ratios[i - 2]) { goal = i; break; } i--; }
		const rising = now < goal; if (v < 0) goal = -goal; if (goal < -1) goal = -1; if (this.gear != goal && goal * this.gear > 0 && !(rising && this.brake > CAR_SMALL)) { this.shiftTo(goal, false); this.autoClock = -s.cooldown; }
	}

	// ---------------------------------------------------------------- pedals and wheel, eased like a hand on a keyboard
	@inline private axis(now: f64, goal: f64, h: f64, rate: f64): f64 { return carClamp(carToward(now, goal, h, rate), -1, 1); }
	private pedals(h: f64, input: CarInput): void {
		const s = this.setup, back = this.gear < 0, gas = this.held ? min(input.throttle, 0.55) : back ? input.brake : input.throttle, stop = this.held ? 1.0 : back ? input.throttle : input.brake;
		if (this.revMatch && gas < s.revMatch && abs(this.forward) > 0.5) this.throttle = min(this.throttle + h * 5 / s.shift, s.revMatch); else if (!this.inGear && !s.sequential) this.throttle = 0; else this.throttle = this.axis(this.throttle, gas, h, s.throttleRate);
		this.brake = this.axis(this.brake, stop, h, s.brakeRate); const loose = !(this.inGear || s.sequential); let goal = input.handbrake > 0.9 || loose || this.held ? 1.0 : 0.0; const bias = carRamp(s.clutchLow, s.clutchHigh, 1, 0, this.rpm); goal = carClamp(goal + bias, 0, 1);
		this.clutch = min(this.clutch + bias, goal); this.clutch = carClamp(carToward(this.clutch, goal, h, goal >= CAR_SMALL && loose ? 10 / s.shift : s.clutchRate), 0, 1);
		// With help the wheel comes back to the middle faster than it is turned in
		const a = this.assist, ease = a > 0 && (input.steer * this.steer < 0 || abs(input.steer) < abs(this.steer)) ? 1 + 0.9 * a : 1.0; this.steer = this.axis(this.steer, input.steer, h, s.steerRate * ease);
		// Fine near the centre, quick in the middle
		const turned = abs(this.steer); this.finalSteer = carSign(this.steer) * turned * turned * (3 - 2 * turned) * (s.speedSteer ? carCurve(CURVE_STEER, abs(this.forward)) : 1.0);
		let hold = input.handbrake; if (abs(this.forward) < 0.1 && gas < CAR_SMALL && !this.air || this.held) hold = 1; this.hand = this.axis(this.hand, hold, h, s.handRate);
	}
	private steering(a: CarAxle, dt: f64): void {
		const set = a.set, s = this.setup; if (set.steer <= 0) { a.left = 0; a.right = 0; return; }
		// Counter-steers into the slide by itself
		let want: f64 = 0, slip: f64 = 0; const flat = sqrt(a.forward * a.forward + a.lateral * a.lateral); if (flat > 1e-6) { slip = CAR_DEG * Math.asin(carClamp(a.lateral / flat, -1, 1)); if (a.forward > s.assistSpeed && abs(slip) > s.assistAngle) want = carClamp(slip * s.assist / set.steer, -1, 1); }
		a.assist = carClamp(carToward(a.assist, want, dt, s.assistRate), -1, 1); let value = carClamp(this.finalSteer + a.assist, -1, 1);
		const help = this.assist; if (help > 0 && a.forward > 3) {
			// The normal player's hands ask for a turn, not for an angle: the wheels stay within reach of the way the car is really going, so that
			// full lock is the most the tyres can use and letting go in a slide brings the car straight again
			const turned = abs(this.steer), stick = carSign(this.steer) * turned * turned * (3 - 2 * turned), loose = (a.wl.loose + a.wr.loose) * 0.5, most = min(set.steer, 7.5 * (1 + 0.8 * loose) + 180 / (4 + a.forward)), aim = carClamp((carClamp(slip, -set.steer, set.steer) * 0.92 + stick * most) / set.steer, -1, 1);
			value = carMix(value, aim, help * carClamp((a.forward - 3) * 0.25, 0, 1));
		}
		const angle = value * set.steer; if (abs(angle) < 1e-6) { a.left = 0; a.right = 0; return; } const inside = CAR_RAD * abs(angle), out = Math.atan(this.base / (this.base / Math.tan(inside) + set.track)), outside = carMix(inside, out, set.ackermann); if (value > 0) { a.left = outside; a.right = inside; } else { a.left = -inside; a.right = -outside; }
	}
	// Gentle hands on single brakes when the car turns much more, or much less, than the wheel asks for (assist only)
	private steady(): void {
		const w = this.wheel; for (let i = 0; i < 4; i++) w[i].extra = 0; const v = this.forward, help = this.assist; if (help <= 0 || v < 6 || this.hand > 0.3 || this.wheelsDown < 3) return;
		const yaw = this.wx * this.ux + this.wy * this.uy + this.wz * this.uz, turned = abs(this.steer), most = 9.2 / v, asked = carSign(this.steer) * turned * turned * (3 - 2 * turned) * min(most, v * 0.24), body = Math.atan2(this.lateral, v), over = abs(yaw) - max(abs(asked), 0.18) * 1.12 - 0.06, tail = abs(body) - 0.21;
		if (yaw * body < 0 && (over > 0 || tail > 0)) { const n = min(1.0, max(over * 2.2, tail * 3.0)) * 1300 * help; if (yaw > 0) w[0].extra = n; else w[1].extra = n; } // too much: hold the outer front wheel
		else if (abs(asked) - abs(yaw) > 0.22 && asked * yaw >= 0) { const n = min(1.0, (abs(asked) - abs(yaw) - 0.22) * 2) * 420 * help; if (asked > 0) w[3].extra = n; else w[2].extra = n; } // too little: hold the inner rear wheel
	}

	// ---------------------------------------------------------------- one axle: traction control, differential, both wheels
	private axleStep(a: CarAxle, h: f64, macro: f64, torque: f64, brake: f64, hand: f64): void {
		const set = a.set, l = a.wl, r = a.wr, lock = this.setup.abs, stop = set.brake * carClamp(brake, 0, 1), pull = set.handbrake * carClamp(hand, 0, 1); if (set.torque <= CAR_SMALL) { l.step(lock, h, macro, 0, stop, pull, 0); r.step(lock, h, macro, 0, stop, pull, 0); return; }
		const slip = (abs(l.predicted) + abs(r.predicted)) * 0.5, soft = this.assist * (hand > 0.3 ? 0.0 : 0.85); a.tcs = set.tcs && a.down > 0 && a.forward * torque > CAR_SMALL && abs(a.forward) > 1 && slip > 0.2; if (a.tcs) torque *= carClamp(1 - (slip - 0.2) * 5, 0, 1); else if (soft > 0 && slip > 0.22) torque *= 1 - soft * carClamp((slip - 0.22) * 2.5, 0, 1);
		a.drive = torque; const open = 0.5 * set.ratio * torque, tight = open * 0.5 * (l.omega + r.omega) >= 0 ? set.lockDrive : set.lockCoast, pass = carOver(l.inertia * r.inertia, l.inertia + r.inertia) * (l.omega - r.omega) / h * tight, reflected = 0.5 * set.shaft * set.ratio * set.ratio;
		l.step(lock, h, macro, open - pass, stop, pull, reflected); r.step(lock, h, macro, open + pass, stop, pull, reflected); a.speed = (l.omega + r.omega) * 0.5 * set.ratio; a.inertia = (l.c.inertia + r.c.inertia) / (set.ratio * set.ratio) + set.shaft;
	}
	private driveline(h: f64, macro: f64, torque: f64): void {
		const s = this.setup, f = this.front, r = this.rear, hasF = f.set.torque > CAR_SMALL, hasR = r.set.torque > CAR_SMALL; let weight: f64 = 0, inertia: f64 = 0, momentum: f64 = 0, driven: f64 = 0; if (hasF) { driven += 1; weight += abs(f.set.torque); inertia += f.inertia; momentum += f.inertia * f.speed; } if (hasR) { driven += 1; weight += abs(r.set.torque); inertia += r.inertia; momentum += r.inertia * r.speed; }
		this.driven = driven > 0; const shared = carOver(momentum, inertia), input = s.caseRatio * torque, lock = input * shared >= 0 ? s.caseDrive : s.caseCoast;
		// Both pedals down at rest: the axle with most of the torque lets go of its brakes and spins its wheels
		const burn = this.throttle > 0.9 && this.brake > 0.9 && this.forward < 1 && !this.held; let speed: f64 = 0, sum: f64 = 0, stiff: f64 = 0;
		this.axleStep(f, h, macro, hasF ? input * f.set.torque / weight + (shared - f.speed) * f.inertia * lock / h : 0.0, burn && hasF && f.set.torque > 0.5 * weight ? 0.0 : this.brake, this.hand); if (hasF) { speed += f.speed; sum += f.inertia; stiff += f.set.stiffness; }
		this.axleStep(r, h, macro, hasR ? input * r.set.torque / weight + (shared - r.speed) * r.inertia * lock / h : 0.0, burn && hasR && r.set.torque > 0.5 * weight ? 0.0 : this.brake, this.hand); if (hasR) { speed += r.speed; sum += r.inertia; stiff += r.set.stiffness; }
		const square = 1 / (s.caseRatio * s.caseRatio); this.clutchStep(h, this.clutch, carOver(speed * s.caseRatio, driven), sum * square, stiff * square);
	}

	// ---------------------------------------------------------------- the rigid body
	@inline push(lx: f64, ly: f64, lz: f64, ix: f64, iy: f64, iz: f64): void { const inv = 1 / this.mass; this.vx += ix * inv; this.vy += iy * inv; this.vz += iz * inv; this.tx += ly * iz - lz * iy; this.ty += lz * ix - lx * iz; this.tz += lx * iy - ly * ix; }
	spinUp(): void {
		const tx = this.tx, ty = this.ty, tz = this.tz, a = (tx * this.fx + ty * this.fy + tz * this.fz) / this.ix, b = (tx * this.rx + ty * this.ry + tz * this.rz) / this.iy, c = (tx * this.ux + ty * this.uy + tz * this.uz) / this.iz;
		this.wx += a * this.fx + b * this.rx + c * this.ux; this.wy += a * this.fy + b * this.ry + c * this.uy; this.wz += a * this.fz + b * this.rz + c * this.uz; this.tx = 0; this.ty = 0; this.tz = 0;
	}
	private hull(ground: Ground, h: f64): void {
		const s = this.setup; this.scrape = 0; if (!s.shell) return; const L = s.length * 0.5, W = s.width * 0.5, H = s.height * 0.82, C = hullC; let n = 0;
		for (let i = 0; i < HULL_N; i++) for (let side: f64 = -1; side < 2; side += 2.0) {
			const a = HULL[i * 4] * L - this.comX * 0.3 + s.middle, b = HULL[i * 4 + 1] * W * side, c = HULL[i * 4 + 2] * H, lx = this.fx * a + this.rx * b + this.ux * c, ly = this.fy * a + this.ry * b + this.uy * c, lz = this.fz * a + this.rz * b + this.uz * c, z = this.pz + lz;
			ground.probe(this.py + ly, -(this.px + lx)); const gap = (z - ground.height) * ground.ny;
			if (gap < 0) { const k = n * 9; hullPart[n] = i * 2 + (side > 0 ? 1 : 0); n++; C[k] = lx; C[k + 1] = ly; C[k + 2] = lz; C[k + 3] = -ground.nz; C[k + 4] = ground.nx; C[k + 5] = ground.ny; C[k + 6] = gap; C[k + 7] = 0; C[k + 8] = HULL[i * 4 + 3]; }
		}
		if (n == 0) return; let most: f64 = 0, worst = 0; const hard = sqrt(this.vx * this.vx + this.vy * this.vy + this.vz * this.vz);
		for (let round = 0; round < 6; round++) for (let i = 0; i < n; i++) {
			const k = i * 9, lx = C[k], ly = C[k + 1], lz = C[k + 2], nx = C[k + 3], ny = C[k + 4], nz = C[k + 5], vx = this.vx + (this.wy * lz - this.wz * ly), vy = this.vy + (this.wz * lx - this.wx * lz), vz = this.vz + (this.wx * ly - this.wy * lx), vn = vx * nx + vy * ny + vz * nz, goal = min(1.2, max(0.0, -C[k + 6] - 0.01) * 0.2 / h);
			const j = max(-C[k + 7], (goal - vn) * this.heft(lx, ly, lz, nx, ny, nz) * 0.8); C[k + 7] += j; if (j > most) { most = j; worst = i; } let tx = vx - vn * nx, ty = vy - vn * ny, tz = vz - vn * nz; const slide = sqrt(tx * tx + ty * ty + tz * tz); let rub: f64 = 0;
			if (slide > 1e-4 && j > 0) { tx /= slide; ty /= slide; tz /= slide; rub = -min(C[k + 8] * j, slide * this.heft(lx, ly, lz, tx, ty, tz)); } this.push(lx, ly, lz, j * nx + rub * tx, j * ny + rub * ty, j * nz + rub * tz); this.spinUp();
		}
		this.scrape = most / this.mass; if (most > this.mass * 0.7 && hard > 2) { const k = worst * 9, p = hullPart[worst], i = p >> 1, right = (p & 1) == 1; this.noteHit(this.px + C[k], this.py + C[k + 1], this.pz + C[k + 2], this.scrape, HIT_GROUND, 0, i < 2 ? (right ? PART_FRONT_RIGHT : PART_FRONT_LEFT) : i < 4 ? (right ? PART_REAR_RIGHT : PART_REAR_LEFT) : i < 8 ? (right ? PART_RIGHT : PART_LEFT) : PART_ROOF); }
	}
	// Air, soft ground and water hold the car back. All three are 0 in the original
	private drags(dt: f64): void {
		const s = this.setup, fast = sqrt(this.vx * this.vx + this.vy * this.vy + this.vz * this.vz); if (fast > 0.1 && s.drag > 0) { const k = 0.6125 * s.drag * fast * dt / this.mass; this.vx -= this.vx * k; this.vy -= this.vy * k; this.vz -= this.vz * k; if (s.lift > 0 && this.uz > 0.3) { const d = 0.6125 * s.lift * this.forward * this.forward * dt / this.mass; this.vx -= this.ux * d; this.vy -= this.uy * d; this.vz -= this.uz * d; } }
		for (let i = 0; i < 4; i++) {
			const w = this.wheel[i]; if (!w.hit || !w.ground || w.drag <= 0 && w.water <= 0) continue; const flat = sqrt(w.long * w.long + w.late * w.late); if (flat < 0.05) continue;
			// Sideways the tyre pushes the loose stones before it like a plough; in water it is the depth and the square of the speed
			let hold = w.load * (w.drag + w.loose * 0.22 * carClamp((w.slide - 1.5) / 9, 0, 1)) * min(1.0, flat * 0.7); if (w.water > 0.01) hold += min(w.water, 0.6) * 36 * flat * flat; hold = min(hold, flat * w.massX / dt * 0.5) / flat * dt;
			this.push(w.px - this.px, w.py - this.py, w.pz - this.pz, -w.ux * hold, -w.uy * hold, 0);
		}
	}
	private integrate(dt: f64): void {
		this.vz -= this.g * dt; this.px += this.vx * dt; this.py += this.vy * dt; this.pz += this.vz * dt; const wx = this.wx, wy = this.wy, wz = this.wz, n = sqrt(wx * wx + wy * wy + wz * wz);
		if (n > 1e-9) {
			// Keep the angular momentum while the axes turn
			let a = wx * this.fx + wy * this.fy + wz * this.fz, b = wx * this.rx + wy * this.ry + wz * this.rz, c = wx * this.ux + wy * this.uy + wz * this.uz;
			const A = a * this.ix, B = b * this.iy, C = c * this.iz, lx = A * this.fx + B * this.rx + C * this.ux, ly = A * this.fy + B * this.ry + C * this.uy, lz = A * this.fz + B * this.rz + C * this.uz, s = Math.sin(n * dt * 0.5) / n, ax = wx * s, ay = wy * s, az = wz * s, aw = Math.cos(n * dt * 0.5), bx = this.qx, by = this.qy, bz = this.qz, bw = this.qw;
			const qx = aw * bx + ax * bw + ay * bz - az * by, qy = aw * by - ax * bz + ay * bw + az * bx, qz = aw * bz + ax * by - ay * bx + az * bw, qw = aw * bw - ax * bx - ay * by - az * bz, m = 1 / sqrt(qx * qx + qy * qy + qz * qz + qw * qw); this.qx = qx * m; this.qy = qy * m; this.qz = qz * m; this.qw = qw * m; this.basis();
			a = (lx * this.fx + ly * this.fy + lz * this.fz) / this.ix; b = (lx * this.rx + ly * this.ry + lz * this.rz) / this.iy; c = (lx * this.ux + ly * this.uy + lz * this.uz) / this.iz; this.wx = a * this.fx + b * this.rx + c * this.ux; this.wy = a * this.fy + b * this.ry + c * this.uy; this.wz = a * this.fz + b * this.rz + c * this.uz;
		} else this.basis();
	}

	// ---------------------------------------------------------------- one step
	private corner(w: CarWheel, ground: Ground, dt: f64): void { w.mount(); w.aimLeg(); w.offX = w.hubX - w.ballX; w.offY = w.hubY - w.ballY; w.offZ = w.hubZ - w.ballZ; this.touch(w, ground); this.prepare(w, dt); }
	step(dt: f64, input: CarInput, ground: Ground): void {
		this.remember(); this.basis(); this.tx = 0; this.ty = 0; this.tz = 0; const inv = 1 / dt; this.ax = (this.vx - this.lvx) * inv; this.ay = (this.vy - this.lvy) * inv; this.az = (this.vz - this.lvz) * inv; this.awx = (this.wx - this.lwx) * inv; this.awy = (this.wy - this.lwy) * inv; this.awz = (this.wz - this.lwz) * inv;
		this.lvx = this.vx; this.lvy = this.vy; this.lvz = this.vz; this.lwx = this.wx; this.lwy = this.wy; this.lwz = this.wz; if (input.gear != -9) this.setGear(input.gear); else this.automatic(dt, input); this.advanceShift(dt);
		for (let k = 0; k < 2; k++) {
			const a = k == 0 ? this.front : this.rear, l = a.wl, r = a.wr, bar = a.set.bar; // Speeds over the road as the last tick left them
			a.forward = a.roadX; a.lateral = a.roadY; this.steering(a, dt); l.steer = a.left; r.steer = a.right; this.corner(l, ground, dt); this.corner(r, ground, dt);
			const x = (l.ux + r.ux) * 0.5, y = (l.uy + r.uy) * 0.5, z = (l.uz + r.uz) * 0.5; a.roadX = x * this.fx + y * this.fy + z * this.fz; a.roadY = x * this.rx + y * this.ry + z * this.rz; this.springs(l, r, bar, dt, this.setup.droop); l.geometry(l.length, l.steer); r.geometry(r.length, r.steer); this.strutForce(l, r, bar, dt); this.strutForce(r, l, bar, dt);
			a.down = (l.ground ? 1.0 : 0.0) + (r.ground ? 1.0 : 0.0); this.prepareTyre(l); this.prepareTyre(r);
		}
		this.steady(); this.drags(dt); const steps = max(1.0, Math.ceil(dt / CAR_SUB - 1e-6)), h = dt / steps;
		for (let i: f64 = 0; i < steps; i += 1.0) { this.pedals(h, input); this.engineStep(h, this.throttle); this.driveline(h, dt, (this.driven ? this.clutchTorque : 0.0) * this.ratio * this.setup.efficiency); }
		for (let i = 0; i < 4; i++) {
			const w = this.wheel[i]; w.fx = w.sumX * inv; w.fy = w.sumY * inv; w.tx = w.fx * w.gx + w.fy * w.hx; w.ty = w.fx * w.gy + w.fy * w.hy; w.tz = w.fx * w.gz + w.fy * w.hz;
			// What the wheel gains in spin the body loses, on the ground or not
			const spin = w.c.inertia * w.omega; this.tx += w.spinX - w.axX * spin; this.ty += w.spinY - w.axY * spin; this.tz += w.spinZ - w.axZ * spin; w.lastX = w.axX; w.lastY = w.axY; w.lastZ = w.axZ; w.seeded = true;
			if (w.hit) this.push(w.px - this.px, w.py - this.py, w.pz - this.pz, (w.tx + w.nx * w.force) * dt, (w.ty + w.ny * w.force) * dt, (w.tz + w.nz * w.force) * dt); w.spin += w.omega * dt; w.spin -= Math.floor(w.spin / CAR_TAU) * CAR_TAU;
		}
		const f = this.front, r = this.rear, down = f.down + r.down; this.spinUp(); this.hull(ground, dt); this.integrate(dt); this.wheelsDown = <i32>(down); this.forward = down > 0 ? (f.forward * f.down + r.forward * r.down) / down : 0.0; this.lateral = down > 0 ? (f.lateral * f.down + r.lateral * r.down) / down : 0.0; this.air = down == 0; this.airTime = down == 0 ? this.airTime + dt : 0.0; this.clock += dt;
		const blow = this.throttle * carClamp((this.rpm - 2200) / 2400, 0, 1); this.boost += (blow - this.boost) * min(1.0, dt * (blow > this.boost ? 2.6 : 7.0));
	}
	fast(): f64 { return sqrt(this.vx * this.vx + this.vy * this.vy + this.vz * this.vz); }

	// ---------------------------------------------------------------- what the picture and the sound get
	remember(): void { this.wasX = this.px; this.wasY = this.py; this.wasZ = this.pz; this.wasQx = this.qx; this.wasQy = this.qy; this.wasQz = this.qz; this.wasQw = this.qw; }
	noteHit(x: f64, y: f64, z: f64, force: f64, what: i32, which: i32, part: i32): void {
		if (part >= 0) this.damage[part] = min(1.0, this.damage[part] + max(0.0, force - 1.2) * 0.055); let k = this.hitCount;
		for (let i = 0; i < k; i++) if (this.hitWith[i] == what && this.hitWhich[i] == which) { if (force <= this.hitForce[i]) return; k = i; }
		if (k >= HITS) return; if (k == this.hitCount) this.hitCount++; this.hitX[k] = y; this.hitY[k] = z; this.hitZ[k] = -x; this.hitForce[k] = force; this.hitWith[k] = what; this.hitWhich[k] = which; this.hitPart[k] = part;
	}
	// `t`: how far between the last step and this one the picture is, 0..1
	show(t: f64): void {
		let qx = this.qx, qy = this.qy, qz = this.qz, qw = this.qw; const s = qx * this.wasQx + qy * this.wasQy + qz * this.wasQz + qw * this.wasQw < 0 ? -1.0 : 1.0, u = (1 - t) * s; qx = qx * t + this.wasQx * u; qy = qy * t + this.wasQy * u; qz = qz * t + this.wasQz * u; qw = qw * t + this.wasQw * u; const m = 1 / sqrt(qx * qx + qy * qy + qz * qz + qw * qw); qx *= m; qy *= m; qz *= m; qw *= m;
		const px = carMix(this.wasX, this.px, t), py = carMix(this.wasY, this.py, t), pz = carMix(this.wasZ, this.pz, t), fx = 1 - 2 * (qy * qy + qz * qz), fy = 2 * (qx * qy + qw * qz), fz = 2 * (qx * qz - qw * qy), ux = 2 * (qx * qz + qw * qy), uy = 2 * (qy * qz - qw * qx), uz = 1 - 2 * (qx * qx + qy * qy), dz = this.comZ - this.restZ;
		this.posX = py - fy * this.comX - uy * dz; this.posY = pz - fz * this.comX - uz * dz; this.posZ = -(px - fx * this.comX - ux * dz); this.rotX = -qy; this.rotY = -qz; this.rotZ = qx; this.rotW = qw; this.heading = -Math.atan2(fy, fx); this.velX = this.vy; this.velY = this.vz; this.velZ = -this.vx; this.speed = this.vx * this.fx + this.vy * this.fy + this.vz * this.fz;
		this.gasNow = this.throttle; this.brakeNow = this.brake; this.clutchNow = this.clutch; this.handNow = this.hand; this.steerNow = this.steer; this.limiter = this.limiterClock < this.setup.limiter; let slip: f64 = 0, roll: f64 = 0, wet: f64 = 0;
		for (let i = 0; i < 4; i++) {
			const w = this.wheel[i]; w.hubRight = w.hubY; w.hubUp = w.hubZ - this.restZ; w.hubBack = -w.hubX; w.quatX = -w.rotY; w.quatY = -w.rotZ; w.quatZ = w.rotX; w.quatW = w.rotW; w.spinAngle = -(w.spin - w.omega * CAR_TICK * (1 - t)); w.steerAngle = -w.steer; w.travel = w.c.stroke - w.length; w.onGround = w.ground; w.slipLong = w.slipRatio; w.slipSide = w.slipAngle * CAR_RAD; w.throwing = 0; w.throwX = 0; w.throwY = 0; w.throwZ = 0;
			if (!w.ground) { w.sink += (0 - w.sink) * 0.2; continue; }
			w.contactX = w.py; w.contactY = w.pz; w.contactZ = -w.px; const rub = w.omega * w.c.radius - w.long, flat = sqrt(w.long * w.long + w.late * w.late), stones = w.surface == SURF_GRAVEL ? 0.55 : w.surface == SURF_ROCK ? 0.1 : 0.35 + 0.65 * w.loose;
			w.throwing = min(1.0, carClamp((w.slide - 1.2) / 7, 0, 1) * stones + carClamp((flat - 9) / 60, 0, 0.35) * stones); w.sink += (0.05 * w.loose * carClamp(w.slide / 6, 0.25, 1) - w.sink) * 0.2;
			// Stones leave against the way the rubber moves over the ground, lifted by the turning tread
			const back = -rub * 0.55, up = 0.4 + 0.30 * abs(rub) + 0.06 * flat, a = w.gx * back + w.ux * 0.35, b = w.gy * back + w.uy * 0.35, c = w.gz * back + w.uz * 0.35; w.throwX = b + w.ny * up; w.throwY = c + w.nz * up; w.throwZ = -(a + w.nx * up);
			slip += w.slide * min(1.5, w.load / (w.mass * 9.81)); roll += flat; if (w.water > 0.01) wet += min(1.0, w.water * 4) * min(1.0, flat / 12);
		}
		this.slipSound = min(1.0, slip / 32); this.rollSound = min(1.0, roll / 160); this.splash = wet * 0.25;
	}
	// Mud and dust settle where the wheels throw them; water takes them off again
	soil(dt: f64): void {
		const d = this.dirt; let put: f64 = 0, wash: f64 = 0; for (let i = 0; i < 4; i++) { const w = this.wheel[i]; if (!w.ground) continue; const k = w.throwing * (w.surface == SURF_MUD ? 2.6 : w.surface == SURF_GRASS || w.surface == SURF_LEAVES ? 0.8 : 1.0); put += k; wash += w.water > 0.05 ? min(1.0, abs(w.long) / 10) : 0.0; const side = i & 1; d[2 + side] = min(1.0, d[2 + side] + k * dt * 0.020); d[4 + i] = min(1.0, d[4 + i] + k * dt * 0.024); }
		d[PART_REAR] = min(1.0, d[PART_REAR] + put * dt * 0.012); d[PART_FRONT] = min(1.0, d[PART_FRONT] + put * dt * 0.0045); d[PART_UNDER] = min(1.0, d[PART_UNDER] + put * dt * 0.02); d[PART_ROOF] = min(1.0, d[PART_ROOF] + put * dt * 0.0015);
		if (wash > 0) for (let i = 0; i < PARTS; i++) if (i != PART_ROOF) d[i] = max(d[i] * (1 - 0.12 * wash * dt), min(d[i], 0.15));
	}
	// The outline seen from above: a box in the direction of travel that holds the car however it lies
	outline(): void {
		const s = this.setup, L = s.length * 0.5, W = s.width * 0.5, H = s.height * 0.62; let n = sqrt(this.fx * this.fx + this.fy * this.fy); if (n < 0.05) { this.flatC = 1; this.flatS = 0; } else { this.flatC = this.fx / n; this.flatS = this.fy / n; }
		const c = this.flatC, q = this.flatS, rf = abs(this.rx * c + this.ry * q), uf = abs(this.ux * c + this.uy * q), rr = abs(this.ry * c - this.rx * q), ur = abs(this.uy * c - this.ux * q); this.halfL = min(L + 0.3, n * L + rf * W + uf * H * 0.4); this.halfW = min(W + 0.5, rr * W + ur * H * 0.6);
		const m = s.middle - this.comX * 0.3; this.midX = this.px + this.fx * m; this.midY = this.py + this.fy * m; const tall = abs(this.fz) * L * 0.8 + abs(this.rz) * W + abs(this.uz) * H; this.high = this.pz + tall; this.low = this.pz - tall + 0.12;
	}
}

// ---------------------------------------------------------------- what stands beside the road
export const BOX_LOGS = 0, BOX_BARRIER = 1, BOX_WALL = 2, BOX_SOFT = 3;
const OB_CELL: f64 = 8, THIN: f64 = 0.0451; // radius below which a stem breaks
export class Obstacles {
	// inside: u ahead (-z), v to the right (x). Trees and stones are upright cylinders, `low`..`high` is where they are in the height
	trees: i32 = 0; tu: StaticArray<f64>; tv: StaticArray<f64>; tr: StaticArray<f64>; tlow: StaticArray<f64>; thigh: StaticArray<f64>; stone: StaticArray<bool>; treeFall: StaticArray<f64>; treeFallX: StaticArray<f64>; treeFallZ: StaticArray<f64>; falling: i32 = 0;
	boxes: i32 = 0; bu: StaticArray<f64>; bv: StaticArray<f64>; blow: StaticArray<f64>; bhigh: StaticArray<f64>; bl: StaticArray<f64>; bw: StaticArray<f64>; bc: StaticArray<f64>; bs: StaticArray<f64>; bkind: StaticArray<i32>; boxFall: StaticArray<f64>;
	private cells: i32 = 0; private wideU: i32 = 0; private wideV: i32 = 0; private minU: f64 = 0; private minV: f64 = 0; private start: StaticArray<i32> = new StaticArray<i32>(1); private items: StaticArray<i32> = new StaticArray<i32>(0); near: StaticArray<i32> = new StaticArray<i32>(256);
	constructor(trees: i32, boxes: i32, stones: i32) {
		const n = trees + stones; this.tu = new StaticArray<f64>(n); this.tv = new StaticArray<f64>(n); this.tr = new StaticArray<f64>(n); this.tlow = new StaticArray<f64>(n); this.thigh = new StaticArray<f64>(n); this.stone = new StaticArray<bool>(n); this.treeFall = new StaticArray<f64>(n); this.treeFallX = new StaticArray<f64>(n); this.treeFallZ = new StaticArray<f64>(n);
		this.bu = new StaticArray<f64>(boxes); this.bv = new StaticArray<f64>(boxes); this.blow = new StaticArray<f64>(boxes); this.bhigh = new StaticArray<f64>(boxes); this.bl = new StaticArray<f64>(boxes); this.bw = new StaticArray<f64>(boxes); this.bc = new StaticArray<f64>(boxes); this.bs = new StaticArray<f64>(boxes); this.bkind = new StaticArray<i32>(boxes); this.boxFall = new StaticArray<f64>(boxes);
	}
	addTree(x: f64, z: f64, radius: f64, y: f64, height: f64): i32 { const i = this.trees; if (i >= this.tu.length) return -1; this.trees = i + 1; this.tu[i] = -z; this.tv[i] = x; this.tr[i] = radius; this.tlow[i] = y - 0.5; this.thigh[i] = y + height; this.stone[i] = false; return i; }
	addStone(x: f64, y: f64, z: f64, radius: f64): i32 { const i = this.addTree(x, z, radius, y - radius, radius * 2); if (i >= 0) this.stone[i] = true; return i; }
	addBox(x: f64, y: f64, z: f64, hx: f64, hy: f64, hz: f64, heading: f64, kind: i32): i32 {
		const i = this.boxes; if (i >= this.bu.length) return -1; this.boxes = i + 1; this.bu[i] = -z; this.bv[i] = x; this.blow[i] = y - hy; this.bhigh[i] = y + hy; this.bl[i] = hz; this.bw[i] = hx; this.bc[i] = Math.cos(-heading); this.bs[i] = Math.sin(-heading); this.bkind[i] = kind; return i;
	}
	/// everything stands again (a new race)
	mend(): void { for (let i = 0; i < this.trees; i++) this.treeFall[i] = 0; for (let i = 0; i < this.boxes; i++) this.boxFall[i] = 0; this.falling = 0; }
	seal(): void {
		let a: f64 = 1e9, b: f64 = -1e9, c: f64 = 1e9, d: f64 = -1e9; for (let i = 0; i < this.trees; i++) { a = min(a, this.tu[i]); b = max(b, this.tu[i]); c = min(c, this.tv[i]); d = max(d, this.tv[i]); } for (let i = 0; i < this.boxes; i++) { a = min(a, this.bu[i]); b = max(b, this.bu[i]); c = min(c, this.bv[i]); d = max(d, this.bv[i]); }
		if (a > b) { a = 0; b = 0; c = 0; d = 0; } this.minU = a - 12; this.minV = c - 12; this.wideU = <i32>((b - a + 24) / OB_CELL) + 1; this.wideV = <i32>((d - c + 24) / OB_CELL) + 1; const n = this.wideU * this.wideV; this.cells = n; const at = new StaticArray<i32>(n + 1); let total = 0;
		// twice over everything: count, then put in. A box goes into every cell its reach touches, a tree only into its own
		for (let round = 0; round < 2; round++) {
			for (let i = 0; i < this.trees; i++) { const k = this.cellOf(this.tu[i], this.tv[i]); if (round == 0) at[k + 1]++; else { this.items[at[k]] = i; at[k]++; } }
			for (let i = 0; i < this.boxes; i++) { const r = sqrt(this.bl[i] * this.bl[i] + this.bw[i] * this.bw[i]), i0 = this.lineOf(this.bu[i] - r - this.minU, this.wideU), i1 = this.lineOf(this.bu[i] + r - this.minU, this.wideU), j0 = this.lineOf(this.bv[i] - r - this.minV, this.wideV), j1 = this.lineOf(this.bv[i] + r - this.minV, this.wideV); for (let p = i0; p <= i1; p++) for (let q = j0; q <= j1; q++) { const k = p * this.wideV + q; if (round == 0) at[k + 1]++; else { this.items[at[k]] = -1 - i; at[k]++; } } }
			if (round == 0) { for (let k = 0; k < n; k++) at[k + 1] += at[k]; total = at[n]; this.items = new StaticArray<i32>(total); } else { for (let k = n; k > 0; k--) at[k] = at[k - 1]; at[0] = 0; }
		} this.start = at;
	}
	private lineOf(d: f64, n: i32): i32 { const i = <i32>(d / OB_CELL); return i < 0 ? 0 : i >= n ? n - 1 : i; }
	private cellOf(u: f64, v: f64): i32 { return this.lineOf(u - this.minU, this.wideU) * this.wideV + this.lineOf(v - this.minV, this.wideV); }
	/// fills `near` with what stands within r: a tree or stone i, or a box as -1 - i (a box may come twice)
	find(u: f64, v: f64, r: f64): i32 {
		if (this.cells == 0) return 0; const i0 = this.lineOf(u - r - this.minU, this.wideU), i1 = this.lineOf(u + r - this.minU, this.wideU), j0 = this.lineOf(v - r - this.minV, this.wideV), j1 = this.lineOf(v + r - this.minV, this.wideV); let n = 0;
		for (let p = i0; p <= i1; p++) for (let q = j0; q <= j1; q++) { const k = p * this.wideV + q, e = this.start[k + 1]; for (let m = this.start[k]; m < e; m++) { const i = this.items[m]; if (i >= 0) { if (this.treeFall[i] > 0) continue; const du = this.tu[i] - u, dv = this.tv[i] - v, w = r + this.tr[i]; if (du * du + dv * dv > w * w) continue; } else if (this.boxFall[-1 - i] > 0) continue; if (n < 256) this.near[n++] = i; } } return n;
	}
	/// trunks near a place in the game's axes; their numbers are in `near`
	treesNear(x: f64, z: f64, r: f64): i32 { const n = this.find(-z, x, r); let m = 0; for (let i = 0; i < n; i++) if (this.near[i] >= 0) this.near[m++] = this.near[i]; return m; }
	step(dt: f64): void { if (this.falling == 0) return; for (let i = 0; i < this.trees; i++) if (this.treeFall[i] > 0) this.treeFall[i] += dt; for (let i = 0; i < this.boxes; i++) if (this.boxFall[i] > 0) this.boxFall[i] += dt; }
}

// ---------------------------------------------------------------- the cars together, and everything they run into
const CK = 15, C_MOST = 40; // a contact: car, other car or -1, arm of the first (3), arm of the second (3), normal (2), pushed so far, rubbed so far, speed wanted, rubbing, depth
const PILE_: f64 = 0.38; // metres a wing or a bumper gives way before the frame stops the car
export class CarField {
	cars: StaticArray<CarBody>; hands: StaticArray<CarInput>; n: i32 = 0; ground: Ground; ob: Obstacles; ticks: i32 = 0; contacts: i32 = 0;
	private c: StaticArray<f64> = new StaticArray<f64>(CK * C_MOST); private what: StaticArray<i32> = new StaticArray<i32>(C_MOST); private which: StaticArray<i32> = new StaticArray<i32>(C_MOST); private k: i32 = 0;
	constructor(ground: Ground, ob: Obstacles, room: i32) { this.ground = ground; this.ob = ob; this.cars = new StaticArray<CarBody>(room); this.hands = new StaticArray<CarInput>(room); }
	add(s: CarSetup): i32 { const i = this.n++; const c = new CarBody(s); c.index = i; this.cars[i] = c; this.hands[i] = new CarInput(); return i; }
	clearHits(): void { for (let i = 0; i < this.n; i++) this.cars[i].hitCount = 0; }
	step(): void {
		const n = this.n, dt = CAR_TICK; this.ticks++; for (let i = 0; i < n; i++) { const c = this.cars[i]; c.step(dt, this.hands[i], this.ground); c.outline(); c.touching = 0; c.rub *= 0.94; if (c.ghost > 0) c.ghost = max(0.0, c.ghost - dt); c.soil(dt); }
		this.k = 0; for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) { const a = this.cars[i], b = this.cars[j]; if (a.ghost > 0 || b.ghost > 0) continue; const du = a.midX - b.midX, dv = a.midY - b.midY; if (du * du + dv * dv < 42) this.carCar(a, b, dt); }
		for (let i = 0; i < n; i++) this.beside(this.cars[i], dt); this.solve(); this.ob.step(dt);
	}
	/// for tests and simple uses: the time of a picture in whole steps, then the poses in between
	private rest: f64 = 0;
	update(dt: f64): void { this.clearHits(); this.rest = min(this.rest + dt, 0.1); while (this.rest >= CAR_TICK - 1e-9) { this.rest -= CAR_TICK; this.step(); } for (let i = 0; i < this.n; i++) this.cars[i].show(carClamp(this.rest / CAR_TICK, 0, 1)); }

	private note(a: CarBody, b: CarBody?, u: f64, v: f64, z: f64, nu: f64, nv: f64, depth: f64, mu: f64, give: f64, bounce: f64, what: i32, which: i32): void {
		if (this.k >= C_MOST) return; const i = this.k++, C = this.c, o = i * CK; const lx = u - a.px, ly = v - a.py, lz = z - a.pz; let vu = a.vx + (a.wy * lz - a.wz * ly), vv = a.vy + (a.wz * lx - a.wx * lz); C[o] = <f64>a.index; C[o + 1] = -1; C[o + 2] = lx; C[o + 3] = ly; C[o + 4] = lz; C[o + 5] = 0; C[o + 6] = 0; C[o + 7] = 0;
		if (b != null) { const mx = u - b.px, my = v - b.py, mz = z - b.pz; C[o + 1] = <f64>b.index; C[o + 5] = mx; C[o + 6] = my; C[o + 7] = mz; vu -= b.vx + (b.wy * mz - b.wz * my); vv -= b.vy + (b.wz * mx - b.wx * mz); }
		// Metal gives way over some centimetres: a hard hit is spread over several steps, a light one is over at once
		const vn = -(vu * nu + vv * nv), most = max(vn * vn / (2 * max(give - depth, 0.03)) * CAR_TICK, 2.2); C[o + 8] = nu; C[o + 9] = nv; C[o + 10] = 0; C[o + 11] = 0; C[o + 12] = vn > most ? -(vn - most) : vn > 1.5 ? bounce * vn : 0.0; C[o + 13] = mu; C[o + 14] = depth; this.what[i] = what; this.which[i] = which;
	}
	private solve(): void {
		const C = this.c, n = this.k; this.contacts = n; if (n == 0) return;
		for (let round = 0; round < 8; round++) for (let i = 0; i < n; i++) {
			const o = i * CK, a = this.cars[<i32>(C[o])], two = C[o + 1] >= 0, b = two ? this.cars[<i32>(C[o + 1])] : a, lx = C[o + 2], ly = C[o + 3], lz = C[o + 4], mx = C[o + 5], my = C[o + 6], mz = C[o + 7], nu = C[o + 8], nv = C[o + 9]; let vu = a.vx + (a.wy * lz - a.wz * ly), vv = a.vy + (a.wz * lx - a.wx * lz); if (two) { vu -= b.vx + (b.wy * mz - b.wz * my); vv -= b.vy + (b.wz * mx - b.wx * mz); }
			const vn = vu * nu + vv * nv, tu = -nv, tv = nu, vt = vu * tu + vv * tv; let hn = a.heft(lx, ly, lz, nu, nv, 0), ht = a.heft(lx, ly, lz, tu, tv, 0); if (two) { hn = 1 / (1 / hn + 1 / b.heft(mx, my, mz, nu, nv, 0)); ht = 1 / (1 / ht + 1 / b.heft(mx, my, mz, tu, tv, 0)); }
			const was = C[o + 10], j = max(was + (C[o + 12] - vn) * hn, 0.0), most = C[o + 13] * j, rubbed = C[o + 11], t = carClamp(rubbed - vt * ht, -most, most), dj = j - was, dr = t - rubbed, iu = nu * dj + tu * dr, iv = nv * dj + tv * dr; C[o + 10] = j; C[o + 11] = t; a.push(lx, ly, lz, iu, iv, 0); a.spinUp(); if (two) { b.push(mx, my, mz, -iu, -iv, 0); b.spinUp(); }
			if (round == 7) {
				const with_ = this.what[i]; a.touching++; a.rub = max(a.rub, j > 0 ? abs(vt) : 0.0); a.noteHit(a.px + lx, a.py + ly, a.pz + lz, j / a.mass, with_, this.which[i], this.partOf(a, lx, ly)); if (two) { b.touching++; b.rub = max(b.rub, j > 0 ? abs(vt) : 0.0); b.noteHit(b.px + mx, b.py + my, b.pz + mz, j / b.mass, with_, a.index, this.partOf(b, mx, my)); }
				// Out of each other, a little in each step and without giving speed
				if (C[o + 12] >= 0) { const d = min(max(C[o + 14] - 0.015, 0.0) * 0.22, 0.05); if (two) { const s = b.mass / (a.mass + b.mass); a.px += nu * d * s; a.py += nv * d * s; b.px -= nu * d * (1 - s); b.py -= nv * d * (1 - s); } else { a.px += nu * d; a.py += nv * d; } }
			}
		}
	}
	private partOf(c: CarBody, lx: f64, ly: f64): i32 { const x = (lx * c.flatC + ly * c.flatS) / c.halfL, y = (ly * c.flatC - lx * c.flatS) / c.halfW; if (c.uz < 0.2) return PART_ROOF; if (x > 0.62) return y < -0.55 ? PART_FRONT_LEFT : y > 0.55 ? PART_FRONT_RIGHT : PART_FRONT; if (x < -0.62) return y < -0.55 ? PART_REAR_LEFT : y > 0.55 ? PART_REAR_RIGHT : PART_REAR; return y < 0 ? PART_LEFT : PART_RIGHT; }

	// ----- two outlines with cut corners. The axis on which they met last is the one they push on
	private axN: f64 = 0; private axT: f64 = 0; private bestS: f64 = 0; private bestT: f64 = 0; private bestNu: f64 = 0; private bestNv: f64 = 0; private apart: bool = false;
	@inline private span(l: f64, w: f64, cl: f64, cw: f64, c: f64, s: f64, nu: f64, nv: f64): f64 { const x = abs(nu * c + nv * s), y = abs(nv * c - nu * s); return max(x * l + y * (w - cw), x * (l - cl) + y * w); }
	private axisTest(nu: f64, nv: f64, du: f64, dv: f64, ru: f64, rv: f64, reach: f64): void {
		if (this.apart) return; const d = du * nu + dv * nv, s = abs(d) - reach; if (s > 0) { this.apart = true; return; } const was = d - (ru * nu + rv * nv), s0 = abs(was) - reach; // where it was one step ago
		if (s0 > 0) { const t = s0 / (s0 - s) + 1; if (t > this.bestT) { this.bestT = t; this.bestS = s; const g = was < 0 ? -1.0 : 1.0; this.bestNu = nu * g; this.bestNv = nv * g; } } else if (this.bestT == 0 && s > this.bestS) { this.bestS = s; const g = d < 0 ? -1.0 : 1.0; this.bestNu = nu * g; this.bestNv = nv * g; }
	}
	private lo: f64 = 0; private hi: f64 = 0; private far: f64 = 0;
	// the side of an outline that looks along n: how far out it is and from where to where it goes along t
	private side(u: f64, v: f64, l: f64, w: f64, cl: f64, cw: f64, c: f64, s: f64, nu: f64, nv: f64): void {
		let far: f64 = -1e9; const n = cl > 0 ? 8 : 4; for (let round = 0; round < 2; round++) { if (round == 1) { this.lo = 1e9; this.hi = -1e9; } for (let i = 0; i < n; i++) { const q = i & 3, sx = q == 0 || q == 3 ? 1.0 : -1.0, sy = q < 2 ? 1.0 : -1.0, x = sx * (i < 4 ? l : l - cl), y = sy * (i < 4 ? w - cw : w), pu = u + x * c - y * s, pv = v + x * s + y * c, d = pu * nu + pv * nv; if (round == 0) far = max(far, d); else if (d > far - 0.05) { const t = pv * nu - pu * nv; this.lo = min(this.lo, t); this.hi = max(this.hi, t); } } } this.far = far;
	}
	private boxes(a: CarBody, u: f64, v: f64, l: f64, w: f64, cl: f64, cw: f64, c: f64, s: f64, ru: f64, rv: f64): bool {
		const du = a.midX - u, dv = a.midY - v, ac = a.flatC, as_ = a.flatS, al = a.halfL, aw = a.halfW, q: f64 = 0.7071067811865476; this.apart = false; this.bestT = 0; this.bestS = -1e9;
		for (let i = 0; i < 8; i++) {
			if (i > 5 && cl == 0) break; const own = i < 4, bc = own ? ac : c, bs = own ? as_ : s, k = i & 3; let nu = k == 0 ? bc : k == 1 ? -bs : k == 2 ? (bc - bs) * q : (bc + bs) * q, nv = k == 0 ? bs : k == 1 ? bc : k == 2 ? (bs + bc) * q : (bs - bc) * q;
			this.axisTest(nu, nv, du, dv, ru, rv, this.span(al, aw, CUT_L, CUT_W, ac, as_, nu, nv) + this.span(l, w, cl, cw, c, s, nu, nv)); if (this.apart) return false;
		} return true;
	}
	private places(a: CarBody, u: f64, v: f64, l: f64, w: f64, cl: f64, cw: f64, c: f64, s: f64): void { // -> lo, hi along t; far = where along n
		const nu = this.bestNu, nv = this.bestNv; this.side(u, v, l, w, cl, cw, c, s, nu, nv); const lo = this.lo, hi = this.hi, far = this.far; this.side(a.midX, a.midY, a.halfL, a.halfW, CUT_L, CUT_W, a.flatC, a.flatS, -nu, -nv); const lo2 = -this.hi, hi2 = -this.lo; let p = max(lo, lo2), r = min(hi, hi2); if (p > r) { const m = (p + r) * 0.5; p = m; r = m; } this.lo = p; this.hi = r; this.far = (far - this.far) * 0.5;
	}
	private carCar(a: CarBody, b: CarBody, dt: f64): void {
		const low = max(a.low, b.low), high = min(a.high, b.high); if (low >= high) return; if (!this.boxes(a, b.midX, b.midY, b.halfL, b.halfW, CUT_L, CUT_W, b.flatC, b.flatS, (a.vx - b.vx) * dt, (a.vy - b.vy) * dt)) return; const z = min((low + high) * 0.5, min(a.pz, b.pz) + 0.05), nu = this.bestNu, nv = this.bestNv, s = -this.bestS; this.places(a, b.midX, b.midY, b.halfL, b.halfW, CUT_L, CUT_W, b.flatC, b.flatS);
		const lo = this.lo, hi = this.hi, far = this.far; if (hi - lo > 0.25) { this.note(a, b, nu * far - nv * lo, nv * far + nu * lo, z, nu, nv, s, 0.14, 0.16, 0.08, HIT_CAR, b.index); this.note(a, b, nu * far - nv * hi, nv * far + nu * hi, z, nu, nv, s, 0.14, 0.16, 0.08, HIT_CAR, b.index); } else { const m = (lo + hi) * 0.5; this.note(a, b, nu * far - nv * m, nv * far + nu * m, z, nu, nv, s, 0.14, 0.16, 0.08, HIT_CAR, b.index); }
	}
	private beside(a: CarBody, dt: f64): void {
		const ob = this.ob, n = ob.find(a.midX, a.midY, sqrt(a.halfL * a.halfL + a.halfW * a.halfW)); let last = 0;
		for (let i = 0; i < n; i++) {
			const q = ob.near[i]; if (q >= 0) { this.stem(a, q, dt); continue; } const b = -1 - q; if (last == q) continue; last = q; if (a.low >= ob.bhigh[b] || a.high <= ob.blow[b]) continue; if (!this.boxes(a, ob.bu[b], ob.bv[b], ob.bl[b], ob.bw[b], 0, 0, ob.bc[b], ob.bs[b], a.vx * dt, a.vy * dt)) continue; const nu = this.bestNu, nv = this.bestNv, s = -this.bestS, kind = ob.bkind[b];
			if (kind == BOX_SOFT) { const vn = -(a.vx * nu + a.vy * nv); if (vn > 1.2) { const j = min(vn, 1.4) * a.mass; a.vx += nu * j / a.mass; a.vy += nv * j / a.mass; ob.boxFall[b] = dt; ob.falling++; a.noteHit(a.midX - nu * a.halfL, a.midY - nv * a.halfL, a.pz, min(vn, 1.4), HIT_BUSH, b, -1); continue; } }
			this.places(a, ob.bu[b], ob.bv[b], ob.bl[b], ob.bw[b], 0, 0, ob.bc[b], ob.bs[b]); const lo = this.lo, hi = this.hi, far = this.far, z = min(ob.bhigh[b], a.pz - 0.04), mu = kind == BOX_LOGS ? 0.35 : 0.22, give = kind == BOX_BARRIER ? 0.45 : 0.32; if (hi - lo > 0.25) { this.note(a, null, nu * far - nv * lo, nv * far + nu * lo, z, nu, nv, s, mu, give, 0.1, HIT_BOX, b); this.note(a, null, nu * far - nv * hi, nv * far + nu * hi, z, nu, nv, s, mu, give, 0.1, HIT_BOX, b); } else { const m = (lo + hi) * 0.5; this.note(a, null, nu * far - nv * m, nv * far + nu * m, z, nu, nv, s, mu, give, 0.1, HIT_BOX, b); }
		}
		for (let m = 0; m < 4; m++) if (a.memId[m] < 0) a.memId[m] = 0; else if (a.memId[m] > 0) a.memId[m] = -a.memId[m]; // a memory not used in the next step is forgotten
	}
	// ----- a round stem against the outline with round corners
	private gx: f64 = 0; private gy: f64 = 0;
	private away(a: CarBody, x: f64, y: f64): f64 { // distance from the outline, and the way out of it
		const l = a.halfL - ROUND, w = a.halfW - ROUND, qx = abs(x) - l, qy = abs(y) - w, sx = x < 0 ? -1.0 : 1.0, sy = y < 0 ? -1.0 : 1.0; if (qx > 0 && qy > 0) { const d = sqrt(qx * qx + qy * qy); this.gx = sx * qx / d; this.gy = sy * qy / d; return d - ROUND; } if (qx > qy) { this.gx = sx; this.gy = 0; return qx - ROUND; } this.gx = 0; this.gy = sy; return qy - ROUND;
	}
	private stem(a: CarBody, q: i32, dt: f64): void {
		const ob = this.ob, r = ob.tr[q], c = a.flatC, s = a.flatS, du = ob.tu[q] - a.midX, dv = ob.tv[q] - a.midY, x = du * c + dv * s, y = dv * c - du * s; if (ob.thigh[q] <= a.low + 0.05 || ob.tlow[q] >= a.high) return; const d = this.away(a, x, y) - r; if (d >= 0) return; let nx = this.gx, ny = this.gy, slot = -1; const id = q + 1;
		for (let m = 0; m < 4; m++) if (a.memId[m] == -id) slot = m;
		if (slot >= 0) { if (d < -0.12) { nx = a.memX[slot]; ny = a.memY[slot]; } } else if (d < -0.02) {
			// Deep in at once: go back the way of this step to the place where it went in
			const lu = ob.tu[q] - a.px, lv = ob.tv[q] - a.py, vu = a.vx - a.wz * lv, vv = a.vy + a.wz * lu, mx = (vu * c + vv * s) * dt, my = (vv * c - vu * s) * dt; if (this.away(a, x + mx, y + my) - r > 0) { let t0: f64 = 0, t1: f64 = 1; for (let k = 0; k < 10; k++) { const t = (t0 + t1) * 0.5; if (this.away(a, x + mx * t, y + my * t) - r > 0) t1 = t; else t0 = t; } this.away(a, x + mx * t1, y + my * t1); nx = this.gx; ny = this.gy; }
		}
		if (slot < 0) for (let m = 0; m < 4; m++) if (a.memId[m] == 0) { slot = m; break; } if (slot >= 0) { a.memId[slot] = id; a.memX[slot] = nx; a.memY[slot] = ny; }
		const depth = abs(nx) * (a.halfL - ROUND) + abs(ny) * (a.halfW - ROUND) + ROUND + r - (x * nx + y * ny), nu = -(nx * c - ny * s), nv = -(nx * s + ny * c), cu = ob.tu[q] + nu * r, cv = ob.tv[q] + nv * r, z = min(a.pz - 0.05, ob.thigh[q]);
		if (r < THIN && !ob.stone[q]) { // a young stem bends, breaks and takes some of the speed
			const lx = cu - a.px, ly = cv - a.py, lz = z - a.pz, vn = -((a.vx + (a.wy * lz - a.wz * ly)) * nu + (a.vy + (a.wz * lx - a.wx * lz)) * nv), h = a.heft(lx, ly, lz, nu, nv, 0), f = r / 0.045, need = 1150 * f * f * sqrt(f); if (vn <= 0) return;
			if (vn * h > need) { a.push(lx, ly, lz, nu * need, nv * need, 0); a.spinUp(); ob.treeFall[q] = dt; ob.falling++; const m = 1 / max(a.fast(), 0.1); ob.treeFallX[q] = a.vy * m; ob.treeFallZ[q] = -a.vx * m; a.noteHit(cu, cv, z, need / a.mass, HIT_BUSH, q, -1); return; }
		}
		this.note(a, null, cu, cv, z, nu, nv, depth, 0.3, PILE_, 0.1, ob.stone[q] ? HIT_STONE : HIT_TREE, q);
	}
}
const CUT_L: f64 = 0.42, CUT_W: f64 = 0.30, ROUND: f64 = 0.30;

// ---------------------------------------------------------------- the four cars of the race
export const CAR_COUPE = 0, CAR_CLASSIC = 1, CAR_SEDAN = 2, CAR_PICKUP = 3;
// What stands on the road must be what is drawn: wheelbase, track in front, track behind, radius and width of the tyres, length and width of the body,
// middle of the body ahead of the middle of the wheels.
const CAR_SIZE: StaticArray<f64> = [2.458, 1.724, 1.776, 0.34, 0.21, 4.60, 1.98, 0.0, 2.284, 1.536, 1.636, 0.335, 0.20, 4.34, 1.86, -0.09, 2.284, 1.536, 1.636, 0.335, 0.20, 4.34, 1.86, -0.09, 2.284, 1.536, 1.636, 0.335, 0.20, 4.34, 1.86, -0.09];
/// another model for a car of the race, before race.add: the numbers of its header
export function carSize(kind: i32, base: f64, trackFront: f64, trackRear: f64, radius: f64, tyre: f64, length: f64, width: f64, middle: f64): void { const k = kind * 8, z = CAR_SIZE; z[k] = base; z[k + 1] = trackFront; z[k + 2] = trackRear; z[k + 3] = radius; z[k + 4] = tyre; z[k + 5] = length; z[k + 6] = width; z[k + 7] = middle; }
// weight on the front wheels as a share, height of the middle of the mass, and gears: metres of road for one turn of the engine's drive are kept whatever the radius
function carShape(s: CarSetup, kind: i32, front: f64, comZ: f64, gearing: f64): void {
	const k = kind * 8, z = CAR_SIZE, f = s.front, r = s.rear, base = z[k]; f.x = base * 0.5; r.x = -base * 0.5; f.track = z[k + 1]; r.track = z[k + 2]; f.tyre.radius = z[k + 3]; r.tyre.radius = z[k + 3]; f.tyre.width = z[k + 4]; r.tyre.width = z[k + 4]; f.ratio = gearing * z[k + 3]; r.ratio = f.ratio; s.length = z[k + 5]; s.width = z[k + 6]; s.middle = z[k + 7]; s.comX = (front - 0.5) * base; s.comZ = comZ;
}
function carSprings(s: CarSetup, front: f64, rear: f64, barF: f64, barR: f64, brakeF: f64, brakeR: f64): void { const f = s.front, r = s.rear; f.tyre.spring = front; r.tyre.spring = rear; f.bar = barF; r.bar = barR; f.brake = brakeF; r.brake = brakeR; }
export function setupOf(kind: i32): CarSetup {
	const s = setupRally(), f = s.front, r = s.rear, a = f.tyre, b = r.tyre; s.drag = 0.72; s.lift = 0.12;
	if (kind == CAR_COUPE) { // engine behind the rear axle, four driven wheels
		s.name = "coupe"; s.mass = 1230; s.height = 1.15; carShape(s, kind, 0.445, 0.45, 12); carSprings(s, 25500, 29500, 11000, 6000, 1650, 1450); f.torque = 0.42; r.torque = 0.58; s.engine = 392; s.redline = 6900; r.handbrake = 2800;
	} else if (kind == CAR_CLASSIC) { // light, driven at the back
		s.name = "classic"; s.mass = 980; s.height = 1.2; carShape(s, kind, 0.505, 0.46, 13.2); carSprings(s, 21000, 21000, 9000, 3000, 1450, 1050); f.torque = 0; r.torque = 1; s.engine = 262; s.redline = 7000; s.drag = 0.78; r.handbrake = 2300; r.lockDrive = 0.55; r.lockCoast = 0.35; s.assist = 0.62; s.caseDrive = 0; s.caseCoast = 0; b.maxX = 1.3; // gravel tread at the driven wheels
	} else if (kind == CAR_SEDAN) { // engine in front, driven at the back
		s.name = "sedan"; s.mass = 1260; s.height = 1.15; carShape(s, kind, 0.50, 0.46, 12); carSprings(s, 26500, 26500, 12000, 4000, 1750, 1300); f.torque = 0; r.torque = 1; s.engine = 352; s.redline = 7200; r.handbrake = 2700; r.lockDrive = 0.55; r.lockCoast = 0.35; s.assist = 0.62; s.caseDrive = 0; s.caseCoast = 0; b.maxX = 1.3;
	} else { // heavy, four driven wheels, much torque
		s.name = "pickup"; s.mass = 1700; s.height = 1.4; carShape(s, kind, 0.52, 0.54, 11.2); carSprings(s, 39000, 35500, 24000, 11000, 2600, 2000); a.stroke = 0.27; b.stroke = 0.27; f.torque = 0.45; r.torque = 0.55; s.engine = 540; s.redline = 5600; s.drag = 0.95; r.handbrake = 3900; a.unsprung = 30; b.unsprung = 30; a.inertia = 1.7; b.inertia = 1.7;
	} return s;
}
