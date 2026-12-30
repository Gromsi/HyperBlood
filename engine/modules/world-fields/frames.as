// How much of a picture is drawn, and which pictures are only worked out from the last one. One object for the whole game: the settings menu writes it, and what is left to the engine it chooses by itself.
//   dots     which share of the shown dots a side is drawn. The rest comes from the pictures before (film.wgsl, fsCalm), so the screen keeps all its dots
//   between  every second picture is not drawn at all: the last one is moved on by half a step along the way each dot is moving (between.as). Costs about half a millisecond instead of a whole picture
// Words, from a menu or a test: "dots=0.67;between=1". dots=0: the engine chooses. between: 0 never, 1 always, 2 when fewer dots are not enough
export class Frames {
	want: f64 = 1; mode: i32 = 0; auto: bool = true; dots: f64 = 1; between: bool = false; dt: f64 = 1 / 60; drawn: i32 = 0; worked: i32 = 0; level: i32 = 0;
	private gone: f64 = 0; private prior: f64 = 0; private was: bool = false; private heard: string = ""; private begun: bool = false; private time: f64 = 0; private n: i32 = 0; private slow: i32 = 0; private warm: i32 = 0; private good: i32 = 0; private ease: i32 = 8; private rose: i32 = 99;
	/// asked once for every shown picture. true: it is worked out from the last one, false: draw it, `dt` says how long ago the last drawn one was. ready: there is a picture to start from
	next(dt: f64, cut: bool, ready: bool): bool { this.gone += dt; if (this.between && ready && !cut && !this.was) { this.was = true; this.worked++; return true; } this.was = false; this.dt = this.gone > 0 ? this.gone : dt; this.gone = 0; this.drawn++; return false; }
	/// call it with every step: `test` are the words of a test run or empty, `word` is what the page or the app has set (the player's choice, it may change at any time)
	hear(test: string, word: string): void { if (!this.begun) { this.begun = true; if (test.length > 0) { this.auto = false; this.read(test); } } if (word.length == 0 || word == this.heard) return; this.heard = word; this.auto = true; this.read(word); }
	private read(s: string): void { const l = string_split(s, ";"); for (let i = 0; i < l.n; i++) { const t = l.at(i)!, k = t.indexOf("="); if (k < 1) continue; const name = t.substring(0, k), v = tonumber(t.substring(k + 1)); if (name == "dots") this.want = v <= 0 ? 0 : Math.max(0.5, Math.min(1, v)); else if (name == "between") this.mode = <i32>v; else if (name == "auto") this.auto = v > 0; } this.level = 0; this.good = 0; this.ease = 8; this.between = this.mode == 1; this.set(); }
	/// the window has another size: everything the engine has learned about speed is out of date
	again(): void { this.level = 0; this.good = 0; this.ease = 8; this.rose = 99; this.warm = 60; this.time = 0; this.n = 0; this.slow = 0; this.set(); }
	private set(): void { const S: StaticArray<f64> = [1, 0.85, 0.75, 0.67, 0.60]; this.dots = this.want > 0 ? this.want : S[min<i32>(4, this.level)]; if (this.mode != 1) this.between = this.mode == 2 && this.level > (this.want > 0 ? 0 : 4); }
	/// gives way after half a second of slow pictures, comes back after four good seconds; if that was too early it waits three times longer before the next try
	pace(step: f64): void {
		const dt = this.between && this.prior > 0 && step > 0 ? (step + this.prior) * 0.5 : step; this.prior = step; /* a cheap picture and a dear one in turn: only both together say how fast the card is */
		if (!this.auto || dt <= 0 || (this.want > 0 && this.mode != 2)) return; if (this.warm < 90) { this.warm++; return; } this.time += Math.min(dt, 0.1); this.n++; if (dt > 0.0196) this.slow++; if (this.n < 30) return; const mean = this.time / 30, bad = this.slow > 9, last = (this.want > 0 ? 0 : 4) + (this.mode == 2 ? 1 : 0); this.time = 0; this.n = 0; this.slow = 0; if (this.rose < 99) this.rose++;
		if (bad) { this.good = 0; if (this.rose < 8) this.ease = min<i32>(240, this.ease * 3); this.rose = 99; if (this.level < last) { this.level = min<i32>(last, this.level + (mean > 0.026 ? 2 : 1)); this.set(); } return; }
		if (this.level > 0 && ++this.good >= this.ease) { this.good = 0; this.rose = 0; this.level--; this.set(); } }
}
