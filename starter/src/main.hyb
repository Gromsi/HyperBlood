// Your first world: a walk along a track, meadow on one side, wood on the other, and the wind goes through both.
// Arrow keys or WASD, a finger, or a controller. After four seconds without a hand on it, it walks by itself.
export class Game {
	t: f64 = 0; w: f64 = 1; h: f64 = 1; scale: f64 = 1; phase: i32 = 0; share: f64 = 0; test: string = "";
	land: Land; wood: Wood; stage: Stage; eye: View = new View(); smp: ImageSampler = ImageSampler_of("clamp", "clamp", "linear"); keys: StaticArray<bool> = new StaticArray<bool>(512);
	// where you stand, where you look (0 is north, to the right is more), how fast you go
	x: f64 = 0; z: f64 = 12; turn: f64 = 0; up: f64 = -0.02; pace: f64 = 0; swing: f64 = 0; idle: f64 = 9;
	private finger: f64 = -1; private fx: f64 = 0; private fy: f64 = 0; private dragX: f64 = 0; private dragY: f64 = 0;
	constructor() {
		this.land = new Land(); this.wood = new Wood(); this.stage = new Stage(this.land, this.wood); this.x = trackX(this.z);
		// Light first. sun(height above the ground, degrees from north to east), then how bright and how strong the picture is
		const s = this.stage; s.sun(15, 62); s.key = 0.30; s.contrast = 1.42; s.colour = 1.25;
	}
	init(): bool { const w = CTX!.viewModel()!.getString("test"); if (w != null) this.test = w.value; const s = this.stage; s.key = this.told("key", s.key); s.contrast = this.told("contrast", s.contrast); s.colour = this.told("colour", s.colour); this.z = this.told("z", this.z); this.x = trackX(this.z) + this.told("aside", 0); this.turn = this.told("turn", 0) * 0.0174533; return true; }
	/// words behind ?test= in the address, for example ?test=wind=14;key=0.4
	told(key: string, none: f64): f64 { const l = string_split(this.test, ";"); for (let i = 0; i < l.n; i++) { const s = l.at(i)!, k = s.indexOf("="); if (k > 0 && s.substring(0, k) == key) return tonumber(s.substring(k + 1)); } return none; }
	advance(dt: f64): bool {
		// the world is worked out while the page shows the bar: land, trees, then the pictures and programs
		if (this.phase == 0) { if (this.land.work()) this.phase = 1; this.share = <f64>this.land.line / <f64>SIDE * 0.25; return true; }
		if (this.phase == 1) { plantWood(this.wood, this.land); this.phase = 2; return true; }
		if (this.phase == 2) { this.stage.size(<i32>(this.w * this.scale), <i32>(this.h * this.scale)); if (this.stage.prepare()) this.phase = 3; this.share = 0.25 + 0.7 * this.stage.share; return true; }
		if (this.phase == 3) { if (picturesLeft() > 0 || pipesLeft() > 0) return true; this.stage.wind.blow(this.told("wind", 7), -0.86, 0.5, 0.85); this.eye.cut = true; this.phase = 4; return true; }
		if (dt <= 0) return true; this.t += dt; const s = this.stage; s.t = this.t; s.dt = dt; s.frames.hear(this.test, playerWord("frames")); s.frames.pace(dt); this.walk(dt); return true;
	}
	private walk(dt: f64): void {
		const k = this.keys, a = thePad.axes; let go = (k[265] || k[87] ? 1.0 : 0.0) - (k[264] || k[83] ? 1.0 : 0.0), side = (k[262] || k[68] ? 1.0 : 0.0) - (k[263] || k[65] ? 1.0 : 0.0), tilt: f64 = 0;
		if (abs<f64>(a[1]) > 0.12) go = -a[1]; if (abs<f64>(a[0]) > 0.12) side = a[0]; if (abs<f64>(a[2]) > 0.12) side = a[2]; if (abs<f64>(a[3]) > 0.12) tilt = -a[3];
		if (this.finger >= 0) { go = 1; this.turn += this.dragX * 0.0045; this.up = Math.max(-0.5, Math.min(0.5, this.up - this.dragY * 0.003)); this.dragX = 0; this.dragY = 0; }
		this.idle = go != 0 || side != 0 || tilt != 0 ? 0 : this.idle + dt; this.turn += side * 1.3 * dt; this.up = Math.max(-0.5, Math.min(0.5, this.up + tilt * 0.9 * dt));
		if (this.idle > 4 && this.told("still", 0) == 0) { go = 0.8; const ahead = trackX(this.z - 9) - this.x; let e = Math.atan2(ahead, 9) - this.turn; while (e > 3.14159) e -= 6.28318; while (e < -3.14159) e += 6.28318; this.turn += e * Math.min(1, dt * 0.8); }
		const fast = k[340] || thePad.buttons[7] > 0.3 ? 5.5 : 1.9; this.pace += (go * fast - this.pace) * Math.min(1, dt * 5); this.x += Math.sin(this.turn) * this.pace * dt; this.z -= Math.cos(this.turn) * this.pace * dt; this.swing += this.pace * dt;
		const far = Math.sqrt(this.x * this.x + this.z * this.z); if (far > 420) { this.x *= 420 / far; this.z *= 420 / far; } // the land ends at 500 metres
	}
	private look(): void {
		const e = this.eye, l = this.land, step = Math.min(1, abs<f64>(this.pace) / 2); e.x = this.x; e.z = this.z; const y = l.groundAt(this.x, this.z) + 1.62 + 0.028 * step * Math.sin(this.swing * 7.4); e.y = e.cut ? y : e.y + (y - e.y) * 0.35;
		e.fx = Math.sin(this.turn); e.fz = -Math.cos(this.turn); e.fy = this.up + 0.006 * noise2(this.t * 0.5, 3); e.roll = 0.004 * noise2(this.t * 0.6, 9) + 0.003 * step * Math.sin(this.swing * 3.7); e.angle = 52; this.stage.focus = 12;
	}
	draw(r: Renderer): void {
		if (this.phase < 4) return; const s = this.stage; s.size(<i32>(this.w * this.scale), <i32>(this.h * this.scale)); this.look(); s.aim(this.eye);
		if (s.frames.next(s.dt, this.eye.cut || s.hurried(), s.history)) s.between(); else { s.dt = s.frames.dt; s.draw(this.eye); this.eye.cut = false; }
		r.save(); r.scale(this.w / s.canvas.width, this.h / s.canvas.height); r.drawImage(s.canvas.image, this.smp, "srcOver", 1); r.restore();
	}
	pointer(kind: i32, id: f64, x: f64, y: f64): void { if (kind == 0 && this.finger < 0) { this.finger = id; this.fx = x; this.fy = y; } else if (kind == 1 && id == this.finger) { this.dragX += x - this.fx; this.dragY += y - this.fy; this.fx = x; this.fy = y; } else if (kind >= 2 && id == this.finger) this.finger = -1; }
	key(k: i32, phase: i32): void { if (k >= 0 && k < 512) this.keys[k] = phase != 2; }
	resize(w: f64, h: f64, scale: f64): void { this.w = w; this.h = h; this.scale = scale; }
	/// 0: ready, 1: how much is done, 5 and 11: where you stand. The page and the tests ask this
	state(k: i32): f64 { if (k == 0) return this.phase == 4 ? 1 : 0; if (k == 1) return this.share; if (k == 5) return this.z; if (k == 11) return this.x; if (k == 4) return this.pace; return 0; }
}
