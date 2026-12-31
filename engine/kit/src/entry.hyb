// The doors: what the page or the app calls
let game: Game? = null, brush: Renderer? = null;
@entry("init") export function entryInit(): bool { useContext(new Context()); const g = new Game(); game = g; brush = new Renderer(); return g.init(); }
@entry("advance") export function entryAdvance(seconds: f64): bool { return game!.advance(seconds); }
@entry("draw") export function entryDraw(): void { game!.draw(brush!); }
@entry("resize") export function entryResize(width: f64, height: f64, scale: f64): void { game!.resize(width, height, scale); }
@entry("state") export function entryState(k: i32): f64 { return game!.state(k); }
@entry("key") export function entryKey(key: f64, phase: i32, marks: i32): bool { game!.key(<i32>key, phase); return true; }
@entry("pointer") export function entryPointer(kind: i32, id: f64, x: f64, y: f64): void { game!.pointer(kind, id, x, y); }
@entry("pad_axis") export function entryPadAxis(k: i32, v: f64): void { thePad.axes[k] = v; }
@entry("pad_button") export function entryPadButton(k: i32, v: f64, pressed: bool): void { thePad.buttons[k] = v; if (pressed) thePad.mask |= <u32>1 << <u32>k; else thePad.mask &= ~(<u32>1 << <u32>k); }
@entry("pad") export function entryPad(what: i32, id: f64, kind: i32, index: f64, value: f64): void {}

