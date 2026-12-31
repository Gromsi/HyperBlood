// A thin layer over the host's drawing functions: short ways to make buffers, pictures, groups and programs
import { NIL, Tab } from "./core";
@external("host", "picture_to") declare function h_picture_to(h: u32, name: usize, letters: u32, layer: u32): void;
@external("host", "pictures_left") declare function h_pictures_left(): u32;
@external("host", "pipes_left") declare function h_pipes_left(): u32;
export let CTX: Context? = null;
export function useContext(c: Context): void { CTX = c; }
/// Asks for a picture file; it lands in the given layer (largest size only) some time later
export function pictureTo(t: GPUTexture, name: string, layer: i32): void { h_picture_to(t.h, changetype<usize>(name), <u32>name.length, <u32>layer); }
export function picturesLeft(): i32 { return <i32>h_pictures_left(); }
export function pipesLeft(): i32 { return <i32>h_pipes_left(); }
/// a word the page or the app has set, for example the player's choice of "frames"; empty when there is none
export function playerWord(name: string): string { const v = CTX!.viewModel(); if (v == null) return ""; const w = v.getString(name); return w == null ? "" : w.value; }
export function program(name: string): Shader { const s = CTX!.shader(name); if (s == null) throw new Error("no program " + name); return s; }
export function uniformBuffer(bytes: i32): GPUBuffer { const d = new GPUBufferDesc(); d.size = <f64>bytes; d.usage = "uniform"; return GPUBuffer_new(d); }
export function vertexBuffer(bytes: i32, data: ArrayBuffer? = null): GPUBuffer { const d = new GPUBufferDesc(); d.size = <f64>bytes; d.usage = "vertex"; d.data = data; return GPUBuffer_new(d); }
export function indexBuffer(bytes: i32, data: ArrayBuffer? = null): GPUBuffer { const d = new GPUBufferDesc(); d.size = <f64>bytes; d.usage = "index"; d.data = data; return GPUBuffer_new(d); }
export function textureNew(w: i32, h: i32, format: string, target: bool = true, layers: i32 = 1, mips: i32 = 1): GPUTexture {
	const d = new GPUTextureDesc(); d.width = <f64>w; d.height = <f64>h; d.format = format; d.renderTarget = target; d.layers = <f64>layers; d.mipmaps = <f64>mips; return GPUTexture_new(d);
}
export function viewLayer(t: GPUTexture, layer: i32, mip: i32 = 0): GPUTextureView { const d = new ViewDesc(); d.dimension = "2d"; d.baseLayer = <f64>layer; d.layerCount = 1; d.baseMipLevel = <f64>mip; d.mipCount = 1; return t.view(d); }
export function viewMip(t: GPUTexture, mip: i32): GPUTextureView { return viewLayer(t, 0, mip); }
export function viewArray(t: GPUTexture): GPUTextureView { const d = new ViewDesc(); d.dimension = "2d-array"; return t.view(d); }
export function viewCube(t: GPUTexture): GPUTextureView { const d = new ViewDesc(); d.dimension = "cube"; return t.view(d); }
export function samplerNew(filter: string, wrap: string, mip: string = "linear", aniso: i32 = 1, compare: string? = null): GPUSampler {
	const d = new GPUSamplerDesc(); d.min = filter; d.mag = filter; d.mipmap = mip; d.wrapU = wrap; d.wrapV = wrap; d.maxAnisotropy = <f64>aniso; d.compare = compare; return GPUSampler_new(d);
}
export function layoutOf(s: Shader, group: i32, dyn: i32 = -1): GPUBindGroupLayout {
	const d = new BindGroupLayoutDesc(); d.shader = s; d.groupIndex = <f64>group; if (dyn >= 0) { const t = new Tab<f64>(0); t.push(<f64>dyn); d.dynamicUBOs = t; } return GPUBindGroupLayout_new(d);
}
export class Bind {
	d: BindGroupDesc = new BindGroupDesc();
	constructor(l: GPUBindGroupLayout) { this.d.layout = l; this.d.ubos = new Tab<UBOEntry?>(0); this.d.textures = new Tab<TextureEntry?>(0); this.d.samplers = new Tab<SamplerEntry?>(0); }
	ubo(slot: i32, b: GPUBuffer, size: i32 = 0): Bind { const e = new UBOEntry(); e.slot = <f64>slot; e.buffer = b; e.offset = 0; if (size > 0) e.size = <f64>size; else e.size = 0; this.d.ubos!.push(e); return this; }
	tex(slot: i32, v: GPUTextureView): Bind { const e = new TextureEntry(); e.slot = <f64>slot; e.view = v; this.d.textures!.push(e); return this; }
	smp(slot: i32, s: GPUSampler): Bind { const e = new SamplerEntry(); e.slot = <f64>slot; e.sampler = s; this.d.samplers!.push(e); return this; }
	make(): GPUBindGroup { return GPUBindGroup_new(this.d); }
}
/// A program for the card, put together step by step
export class Pipe {
	d: PipelineDesc = new PipelineDesc(); s: Shader; layouts: Tab<GPUBindGroupLayout?> = new Tab<GPUBindGroupLayout?>(0);
	constructor(s: Shader, vs: string, fs: string?) {
		this.s = s; const v = new PipelineStage(); v.module = s; v.entryPoint = vs; this.d.vertex = v; if (fs != null) { const f = new PipelineStage(); f.module = s; f.entryPoint = fs; this.d.fragment = f; }
		this.d.vertexLayout = new Tab<VertexBufferLayout?>(0); this.d.colorTargets = new Tab<ColorTarget?>(0); this.d.bindGroupLayouts = this.layouts;
	}
	group(l: GPUBindGroupLayout): Pipe { this.layouts.push(l); return this; }
	/// formats in order of their place, from location `first` on, packed one after the other
	buffer(stride: i32, instance: bool, first: i32, formats: StaticArray<string>, offsets: StaticArray<i32>): Pipe {
		const b = new VertexBufferLayout(); b.stride = <f64>stride; if (instance) b.stepMode = "instance"; const l = new Tab<VertexAttribute?>(0);
		for (let i = 0; i < formats.length; i++) { const a = new VertexAttribute(); a.format = formats[i]; a.slot = <f64>(first + i); a.offset = <f64>offsets[i]; l.push(a); }
		b.attributes = l; this.d.vertexLayout!.push(b); return this;
	}
	target(format: string, src: string? = null, dst: string? = null, mask: string? = null): Pipe {
		const t = new ColorTarget(); t.format = format; t.writeMask = mask; if (src != null) { const b = new BlendState(); b.srcColor = src; b.dstColor = dst; b.colorOp = "add"; b.srcAlpha = src; b.dstAlpha = dst; b.alphaOp = "add"; t.blend = b; } this.d.colorTargets!.push(t); return this;
	}
	depth(format: string, compare: string, write: bool, bias: f64 = 0, slope: f64 = 0): Pipe { const z = new DepthStencilState(); z.format = format; z.compare = compare; z.write = write; z.depthBias = bias; z.depthBiasSlopeScale = slope; this.d.depthStencil = z; return this; }
	cull(mode: string): Pipe { this.d.cullMode = mode; return this; }
	make(): GPUPipeline { return GPUPipeline_new(this.d); }
}
/// The passes: one to four colour targets and a depth
export class PassTo {
	d: RenderPassDesc = new RenderPassDesc(); private last: ColorAttachment? = null;
	constructor() { this.d.color = new Tab<ColorAttachment?>(0); }
	color(v: GPUTextureView, load: string, r: f64 = 0, g: f64 = 0, b: f64 = 0, a: f64 = 0): PassTo { const c = new ColorAttachment(); c.view = v; c.loadOp = load; c.storeOp = "store"; this.last = c; const q = new Tab<f64>(0); q.push(r); q.push(g); q.push(b); q.push(a); c.clearColor = q; this.d.color!.push(c); return this; }
	/// the last colour picture is needed only inside this step: nothing of it is written down
	drop(): PassTo { this.last!.storeOp = "discard"; return this; }
	depth(v: GPUTextureView, load: string, clear: f64, keep: bool = true): PassTo { const z = new DepthStencilAttachment(); z.view = v; z.depthLoadOp = load; z.depthStoreOp = keep ? "store" : "discard"; z.depthClearValue = clear; this.d.depthStencil = z; return this; }
}
/// A piece of memory that is written with numbers and goes to the card as it is
export class Row {
	b: ArrayBuffer; n: i32 = 0; at: usize; size: i32;
	constructor(bytes: i32) { this.b = new ArrayBuffer(bytes); this.at = 0; this.size = bytes; }
	@inline reset(): void { this.n = 0; }
	@inline f(x: f64): void { store<f32>(changetype<usize>(this.b) + <usize>this.n, <f32>x); this.n += 4; }
	@inline u(x: u32): void { store<u32>(changetype<usize>(this.b) + <usize>this.n, x); this.n += 4; }
	@inline h(x: i32): void { store<u16>(changetype<usize>(this.b) + <usize>this.n, <u16>x); this.n += 2; }
	@inline c(x: f64): void { const v = x < 0 ? 0 : x > 1 ? 1 : x; store<u8>(changetype<usize>(this.b) + <usize>this.n, <u8>(v * 255 + 0.5)); this.n += 1; }
	@inline s(x: f64): void { const v = x < -1 ? -1 : x > 1 ? 1 : x; store<u8>(changetype<usize>(this.b) + <usize>this.n, <u8>(<i32>Math.floor(v * 127 + 0.5) & 255)); this.n += 1; }
	@inline v4(x: f64, y: f64, z: f64, w: f64): void { this.f(x); this.f(y); this.f(z); this.f(w); }
	mat(m: StaticArray<f64>): void { for (let i = 0; i < 16; i++) this.f(m[i]); }
	grow(need: i32): void { if (this.n + need <= this.size) return; let s = this.size * 2; while (s < this.n + need) s *= 2; const b = new ArrayBuffer(s); memory.copy(changetype<usize>(b), changetype<usize>(this.b), <usize>this.n); this.b = b; this.size = s; }
}
// ---------- matrices, by columns, in 64 bits
export function matNew(): StaticArray<f64> { const m = new StaticArray<f64>(16); m[0] = 1; m[5] = 1; m[10] = 1; m[15] = 1; return m; }
export function matMul(o: StaticArray<f64>, a: StaticArray<f64>, b: StaticArray<f64>): void { // o = a * b, o must be another one
	for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3];
}
export function matCopy(o: StaticArray<f64>, a: StaticArray<f64>): void { for (let i = 0; i < 16; i++) o[i] = a[i]; }
export function matInvert(o: StaticArray<f64>, m: StaticArray<f64>): void {
	const a = m[0], b = m[1], c = m[2], d = m[3], e = m[4], f = m[5], g = m[6], h = m[7], i = m[8], j = m[9], k = m[10], l = m[11], n = m[12], p = m[13], q = m[14], r = m[15];
	const A = a * f - b * e, B = a * g - c * e, C = a * h - d * e, D = b * g - c * f, E = b * h - d * f, F = c * h - d * g, G = i * p - j * n, H = i * q - k * n, I = i * r - l * n, J = j * q - k * p, K = j * r - l * p, L = k * r - l * q;
	const t = 1 / (A * L - B * K + C * J + D * I - E * H + F * G);
	o[0] = (f * L - g * K + h * J) * t; o[1] = (c * K - b * L - d * J) * t; o[2] = (p * F - q * E + r * D) * t; o[3] = (k * E - j * F - l * D) * t;
	o[4] = (g * I - e * L - h * H) * t; o[5] = (a * L - c * I + d * H) * t; o[6] = (q * C - n * F - r * B) * t; o[7] = (i * F - k * C + l * B) * t;
	o[8] = (e * K - f * I + h * G) * t; o[9] = (b * I - a * K - d * G) * t; o[10] = (n * E - p * C + r * A) * t; o[11] = (j * C - i * E - l * A) * t;
	o[12] = (f * H - e * J - g * G) * t; o[13] = (a * J - b * H + c * G) * t; o[14] = (p * B - n * D - q * A) * t; o[15] = (i * D - j * B + k * A) * t;
}
export function matLook(o: StaticArray<f64>, ex: f64, ey: f64, ez: f64, fx: f64, fy: f64, fz: f64, roll: f64): void { // looks along f
	let l = 1 / Math.sqrt(fx * fx + fy * fy + fz * fz); fx *= l; fy *= l; fz *= l; let rx = -fz, rz = fx; l = 1 / Math.sqrt(rx * rx + rz * rz); rx *= l; rz *= l; let ux = -rz * fy, uy = rz * fx - rx * fz, uz = rx * fy; let ry: f64 = 0;
	if (roll != 0) { const c = Math.cos(roll), s = Math.sin(roll), ax = rx * c + ux * s, ay = ry * c + uy * s, az = rz * c + uz * s; ux = ux * c - rx * s; uy = uy * c - ry * s; uz = uz * c - rz * s; rx = ax; ry = ay; rz = az; }
	o[0] = rx; o[1] = ux; o[2] = -fx; o[3] = 0; o[4] = ry; o[5] = uy; o[6] = -fy; o[7] = 0; o[8] = rz; o[9] = uz; o[10] = -fz; o[11] = 0;
	o[12] = -(rx * ex + ry * ey + rz * ez); o[13] = -(ux * ex + uy * ey + uz * ez); o[14] = fx * ex + fy * ey + fz * ez; o[15] = 1;
}
// ---------- chance and noise that are the same on every machine
@inline export function hash2(x: i32, y: i32): u32 { let h = <u32>x * 374761393 + <u32>y * 668265263; h = (h ^ (h >> 13)) * 1274126177; return h ^ (h >> 16); }
@inline export function rnd2(x: i32, y: i32): f64 { return <f64>hash2(x, y) / 4294967296; }
export class Chance { s: u32; constructor(seed: u32) { this.s = seed * 2654435769 + 1; } @inline next(): f64 { let x = this.s; x ^= x << 13; x ^= x >> 17; x ^= x << 5; this.s = x; return <f64>x / 4294967296; } @inline range(a: f64, b: f64): f64 { return a + (b - a) * this.next(); } }
@inline function gradAt(ix: i32, iy: i32, x: f64, y: f64): f64 { const h = hash2(ix, iy) >> 5 & 7; const u = h < 4 ? x : y, v = h < 4 ? y : x; return ((h & 1) != 0 ? -u : u) + ((h & 2) != 0 ? -2.0 * v : 2.0 * v); }
export function noise2(x: f64, y: f64): f64 { // -1 to 1
	const fx = Math.floor(x), fy = Math.floor(y), ix = <i32>fx, iy = <i32>fy, dx = x - fx, dy = y - fy, u = dx * dx * dx * (dx * (dx * 6 - 15) + 10), v = dy * dy * dy * (dy * (dy * 6 - 15) + 10);
	const a = gradAt(ix, iy, dx, dy), b = gradAt(ix + 1, iy, dx - 1, dy), c = gradAt(ix, iy + 1, dx, dy - 1), d = gradAt(ix + 1, iy + 1, dx - 1, dy - 1), p = a + (b - a) * u; return (p + (c + (d - c) * u - p) * v) * 0.507;
}
export function fbm2(x: f64, y: f64, octaves: i32): f64 { let s: f64 = 0, a: f64 = 0.5; for (let i = 0; i < octaves; i++) { s += noise2(x, y) * a; const q = x * 1.6 + y * 1.2; y = y * 1.6 - x * 1.2; x = q; a *= 0.5; } return s; }
@inline export function clamp01(x: f64): f64 { return x < 0 ? 0 : x > 1 ? 1 : x; }
@inline export function smooth01(a: f64, b: f64, x: f64): f64 { const t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t); }
@inline export function mix(a: f64, b: f64, t: f64): f64 { return a + (b - a) * t; }
