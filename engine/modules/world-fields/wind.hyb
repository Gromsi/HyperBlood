// The wind of a world, on the card: gusts over half a kilometre, and near the player real air that cars and riders push aside, with whirls and dust in it.
// Grass leans in it on springs, trees sway, leaves and flakes fly in it. A game makes one Wind, tells it who moves, and lets it work once a picture.
export class Wind {
	n: i32; cell: f64; layer: f64; reach: f64 = 512; speed: f64 = 5; dirX: f64 = 1; dirZ: f64 = 0; gusty: f64 = 0.8; wake: f64 = 2.4; dusty: f64 = 7; rounds: i32 = 4; // rounds: how carefully the air is kept from piling up, an even number, set before programs(). Each round has a strength of its own (Chebyshev), so 4 do what 8 equal ones did
	ubo: GPUBuffer; private early: GPUBuffer; row: Row = new Row(464); t: f64 = 0; wayX: f64 = 0; wayZ: f64 = 0; midX: f64 = 0; midZ: f64 = 0; first: bool = true; movers: i32 = 0; private list: StaticArray<f64> = new StaticArray<f64>(96); private turn: i32 = 0;
	private air: Array<GPUTexture> = new Array<GPUTexture>(0); private press: Array<GPUTexture> = new Array<GPUTexture>(0); private out: GPUTexture; private spin: GPUTexture; curls: f64 = 3.2; push: f64 = 2.4; private gust: GPUTexture; private bend: Array<GPUTexture> = new Array<GPUTexture>(0); private sway: Array<GPUTexture> = new Array<GPUTexture>(0);
	private pGust!: GPUPipeline; private pFlow!: GPUPipeline; private pOut!: GPUPipeline; private pPress!: GPUPipeline; private pPush!: GPUPipeline; private pBend!: GPUPipeline; private pSway!: GPUPipeline; private pShow!: GPUPipeline; private half: Array<GPUBuffer> = new Array<GPUBuffer>(0);
	private gFlow: Array<GPUBindGroup> = new Array<GPUBindGroup>(0); private gOut!: GPUBindGroup; private gPress: Array<GPUBindGroup> = new Array<GPUBindGroup>(0); private gPush: Array<GPUBindGroup> = new Array<GPUBindGroup>(0); private gBend: Array<GPUBindGroup> = new Array<GPUBindGroup>(0); private gSway: Array<GPUBindGroup> = new Array<GPUBindGroup>(0); private gFar!: GPUBindGroup; private empty: GPUTexture; private emptyRow: GPUTexture; private own: Array<GPUBindGroup> = new Array<GPUBindGroup>(0);
	/// cells: a side of the near air (96 on small devices, 160 on fast ones), cell: metres of one, layer: metres of a height, there are eight
	constructor(cells: i32 = 160, cell: f64 = 0.4, layer: f64 = 0.45) {
		this.n = cells; this.cell = cell; this.layer = layer; this.ubo = uniformBuffer(464); this.early = uniformBuffer(464); const H = "rgba16float", b = cells > 128 ? 256 : 192;
		for (let i = 0; i < 3; i++) this.air.push(textureNew(cells, cells, H, true, 8)); for (let i = 0; i < 2; i++) { this.press.push(textureNew(cells, cells, H, true, 2)); this.bend.push(textureNew(b, b, H)); this.sway.push(textureNew(128, 128, H)); } this.out = textureNew(cells, cells, H, true, 2); this.spin = textureNew(cells, cells, H, true, 2); this.gust = textureNew(128, 128, H); this.empty = textureNew(1, 1, H); this.emptyRow = textureNew(1, 1, H, true, 8);
		for (let i = 0; i < 2; i++) { const u = uniformBuffer(16), r = new Row(16); r.v4(<f64>(i * 4), this.curls, 128, this.push); u.write(r.b); this.half.push(u); }
	}
	/// adds bindings 9 to 13 to the game's shared group. The game makes two such groups, k = 0 and 1, and takes the one that `now()` says
	join(b: Bind, k: i32): Bind { return b.ubo(9, this.ubo).tex(10, viewArray(this.air[k])).tex(11, this.gust.view()).tex(12, this.bend[k].view()).tex(13, this.sway[k].view()); }
	/// the same places filled with nothing (what 0), with the gusts only (1), with gusts and the air k (2, 3): while the wind itself is being worked out no picture may be read and written at once. 4 to 7 are the same for the first half of a long step
	part(b: Bind, which: i32): Bind { const e = this.empty.view(), what = which & 3; return b.ubo(9, which > 3 ? this.early : this.ubo).tex(10, viewArray(what < 2 ? this.emptyRow : this.air[what - 2])).tex(11, what < 1 ? e : this.gust.view()).tex(12, e).tex(13, e); }
	now(): i32 { return this.turn; }
	blow(speed: f64, dirX: f64, dirZ: f64, gusty: f64): void { const l = 1 / Math.sqrt(dirX * dirX + dirZ * dirZ + 1e-12); this.speed = speed; this.dirX = dirX * l; this.dirZ = dirZ * l; this.gusty = gusty; }
	clear(): void { this.movers = 0; }
	/// somebody who pushes the air: middle, way it points (ahead xz), half length, height and width, height of the middle over the ground, speed, dust a second
	mover(x: f64, y: f64, z: f64, aheadX: f64, aheadZ: f64, long: f64, high: f64, wide: f64, over: f64, vx: f64, vy: f64, vz: f64, dust: f64, spin: f64 = 0.6): void {
		if (this.movers >= 6) return; const l = this.list, o = this.movers++ * 16; l[o] = x; l[o + 1] = y; l[o + 2] = z; l[o + 3] = 1; l[o + 4] = aheadX; l[o + 5] = aheadZ; l[o + 6] = dust; l[o + 7] = spin; l[o + 8] = long; l[o + 9] = high; l[o + 10] = wide; l[o + 11] = over; l[o + 12] = vx; l[o + 13] = vy; l[o + 14] = vz; l[o + 15] = 0;
	}
	/// own: shared groups made with part(b, 0) to part(b, 3), better to part(b, 7): then a long step is taken as two and mist looks the same on a slow device
	programs(shared: GPUBindGroupLayout, own: Array<GPUBindGroup>): void {
		this.own = own;
		const s = program("wind"), l = layoutOf(s, 1), H = "rgba16float"; const one = (f: string): GPUPipeline => new Pipe(s, "vs", f).group(shared).group(l).target(H).make();
		this.pGust = one("fsGust"); this.pBend = one("fsBend"); this.pShow = new Pipe(s, "vsShow", "fsShow").group(shared).group(l).target("rgba8unorm").make(); this.pSway = one("fsSway"); this.pFlow = new Pipe(s, "vs", "fsFlow").group(shared).group(l).target(H).target(H).target(H).target(H).make(); this.pPush = new Pipe(s, "vs", "fsPush").group(shared).group(l).target(H).target(H).target(H).target(H).make(); this.pOut = new Pipe(s, "vs", "fsOut").group(shared).group(l).target(H).target(H).target(H).target(H).make(); this.pPress = new Pipe(s, "vs", "fsPress").group(shared).group(l).target(H).target(H).make();
		const g = (a: GPUTexture, b: GPUTexture, c: GPUTexture, h: i32, d: GPUTexture): GPUBindGroup => new Bind(l).tex(0, viewArray(a)).tex(1, viewArray(b)).tex(2, c.view()).ubo(3, this.half[h]).tex(4, viewArray(d)).make();
		// the air stands in 0 or 1; the third picture holds the step in between
		for (let k = 0; k < 2; k++) for (let h = 0; h < 2; h++) this.gFlow.push(g(this.air[k], this.press[0], this.empty, h, this.spin)); this.gFar = g(this.air[0], this.press[0], this.empty, 0, this.emptyRow); this.gOut = g(this.air[2], this.press[0], this.empty, 0, this.emptyRow); for (let k = 0; k < 2; k++) { this.gBend.push(g(this.air[2], this.press[0], this.bend[k], 0, this.emptyRow)); this.gSway.push(g(this.air[2], this.press[0], this.sway[k], 0, this.emptyRow)); } const N = this.rounds = <i32>Math.max(2, <f64>(this.rounds & ~1)); for (let i = 0; i < N; i++) { const j = i % 2 == 0 ? i / 2 : N - 1 - i / 2, u = uniformBuffer(16), q = new Row(16); q.v4(1 / (1.125 + 0.875 * Math.cos((<f64>j + 0.5) * Math.PI / <f64>N)), 0, 0, 0); u.write(q.b); this.half.push(u); this.gPress.push(g(this.out, this.press[i & 1], this.empty, 2 + i, this.emptyRow)); } for (let h = 0; h < 2; h++) this.gPush.push(g(this.air[2], this.press[0], this.empty, h, this.emptyRow));
	}
	/// for tests: the near air from above, over a whole picture of format rgba8unorm. shared: the game's group of this picture
	show(c: GPUCanvas, to: GPUTextureView, shared: GPUBindGroup): void { const r = c.beginRenderPass(new PassTo().color(to, "clear").d); r.setPipeline(this.pShow); r.setBindGroup(0, shared); r.setBindGroup(1, this.gFar); r.draw(3); r.finish(); }
	private pass(c: GPUCanvas, to: PassTo, p: GPUPipeline, shared: GPUBindGroup, g: GPUBindGroup): void { const r = c.beginRenderPass(to.d); r.setPipeline(p); r.setBindGroup(0, shared); r.setBindGroup(1, g); r.draw(3); r.finish(); }
	/// once a picture, before anything reads the wind. x, z: where the near air should be
	step(c: GPUCanvas, dt: f64, x: f64, z: f64): void {
		if (dt > 0.021 && !this.first && this.own.length > 7) { const d = Math.min(dt, 0.05) * 0.5; this.one(c, d, x, z, 4, d); this.one(c, d, x, z, 0, 0); } else this.one(c, dt > 0.034 ? 0.034 : dt, x, z, 0, 0);
	}
	/// one step. e: 4 for the first half of a long one, which has numbers of its own, since everything written for a picture is there before its first pass. ago: so long ago is where the movers stand
	private one(c: GPUCanvas, d: f64, x: f64, z: f64, e: i32, ago: f64): void {
		const o = this.own, none = o[e], snap = this.cell * 4, wasX = this.first ? x : this.midX, wasZ = this.first ? z : this.midZ, r = this.row, k = this.turn, to = k ^ 1; this.t += d; this.wayX += this.dirX * this.speed * 1.3 * d; this.wayZ += this.dirZ * this.speed * 1.3 * d; this.midX = Math.floor(x / snap) * snap; this.midZ = Math.floor(z / snap) * snap;
		r.reset(); r.v4(this.dirX * this.speed, this.dirZ * this.speed, this.speed, this.gusty); r.v4(this.midX, this.midZ, this.first ? this.midX : wasX, this.first ? this.midZ : wasZ); r.v4(<f64>this.n, this.cell, this.layer, this.reach); r.v4(this.wayX, this.wayZ, d, this.t); r.v4(this.first ? 1 : 0, this.wake, this.dusty, <f64>this.movers); for (let i = 0; i < 96; i++) { const k = i & 15; r.f(i < this.movers * 16 ? this.list[i] - (k < 3 ? this.list[i + 12] * ago : 0) : 0); } (e > 0 ? this.early : this.ubo).write(r.b);
		this.pass(c, new PassTo().color(this.gust.view(), "dont-care"), this.pGust, none, this.gFar);
		for (let h = 0; h < 2; h++) { const p = new PassTo(); for (let i = 0; i < 4; i++) p.color(viewLayer(this.air[2], h * 4 + i), "dont-care"); this.pass(c, p, this.pFlow, o[e + 1], this.gFlow[k * 2 + h]); }
		this.pass(c, new PassTo().color(viewLayer(this.out, 0), "dont-care").color(viewLayer(this.out, 1), "dont-care").color(viewLayer(this.spin, 0), "dont-care").color(viewLayer(this.spin, 1), "dont-care"), this.pOut, none, this.gOut); const rounds = this.rounds & ~1; for (let i = 0; i < rounds; i++) this.pass(c, new PassTo().color(viewLayer(this.press[(i + 1) & 1], 0), "dont-care").color(viewLayer(this.press[(i + 1) & 1], 1), "dont-care"), this.pPress, none, this.gPress[i]);
		for (let h = 0; h < 2; h++) { const p = new PassTo(); for (let i = 0; i < 4; i++) p.color(viewLayer(this.air[to], h * 4 + i), "dont-care"); this.pass(c, p, this.pPush, none, this.gPush[h]); }
		this.pass(c, new PassTo().color(this.bend[to].view(), "dont-care"), this.pBend, o[e + 2 + to], this.gBend[k]); this.pass(c, new PassTo().color(this.sway[to].view(), "dont-care"), this.pSway, o[e + 1], this.gSway[k]); this.turn = to; this.first = false;
	}
	// ---------- the same gusts for the physics and for the sound
	x: f64 = 0; z: f64 = 0; front: f64 = 0;
	/// the wind h metres above the ground, without what cars do to it: afterwards x and z hold it in metres a second
	at(px: f64, pz: f64, h: f64): void {
		const s = this.speed, ax = this.dirX, az = this.dirZ, qx = px - this.wayX, qz = pz - this.wayZ, u = qx * ax + qz * az, v = -qx * az + qz * ax, bow = noise2(v * 0.031 + 3, u * 0.007) * 9, big = noise2((u + bow) * 0.030, v * 0.0125 + 11), mid = noise2((u + bow * 0.6) * 0.083 + 40, v * 0.037), small = noise2(u * 0.21 + 9, v * 0.13 + 70);
		const fr = smooth01(-0.12, 0.42, big + 0.42 * mid), k = this.gusty, f = Math.max(0.06, 1 + k * (fr * 1.25 - 0.72 + 0.34 * mid + 0.17 * small)), turn = k * (0.42 * noise2(u * 0.019 + 90, v * 0.021) + 0.28 * small), c = Math.cos(turn), n = Math.sin(turn), rise = Math.max(0, Math.min(1.25, Math.log(Math.max(h, 0.06) / 0.03) * 0.17213)); this.x = (ax * c - az * n) * s * f * rise; this.z = (ax * n + az * c) * s * f * rise; this.front = fr;
	}
}
