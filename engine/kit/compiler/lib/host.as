// The host of a Blood game: what a script may ask of the machine, with the names and defaults the scripts know.
// Underneath stand plain functions (`Host`, rt/host.blood) with numbers and addresses only. The website answers them with
// WebGPU, Canvas and WebAudio, the iPhone with Metal and Core Text, Android with Vulkan. Things on the other side have a number, 0 is nothing.
import { NIL, isNil, Tab } from "./core";
@external("host", "buffer_new") declare function h_buffer_new(usage: u32, size: u32, data: usize, bytes: u32): u32;
@external("host", "buffer_write") declare function h_buffer_write(h: u32, offset: u32, data: usize, bytes: u32): void;
@external("host", "texture_new") declare function h_texture_new(width: u32, height: u32, format: u32, kind: u32, target: u32, mips: u32, layers: u32, samples: u32): u32;
@external("host", "texture_upload") declare function h_texture_upload(h: u32, data: usize, bytes: u32, mip: u32, layer: u32, x: u32, y: u32, width: u32, height: u32): void;
@external("host", "texture_view") declare function h_texture_view(h: u32, dimension: u32, aspect: u32, mip: u32, mips: u32, layer: u32, layers: u32): u32;
@external("host", "texture_copy") declare function h_texture_copy(from: u32, to: u32, level: u32, layer: u32, sx: u32, sy: u32, dx: u32, dy: u32, width: u32, height: u32): void;
@external("host", "sampler_new") declare function h_sampler_new(min: u32, mag: u32, mip: u32, wrapU: u32, wrapV: u32, compare: u32, anisotropy: u32): u32;
@external("host", "layout_new") declare function h_layout_new(shader: u32, group: u32, slots: usize, n: u32, fragment: u32): u32;
@external("host", "bind_new") declare function h_bind_new(layout: u32, words: usize, n: u32): u32;
@external("host", "pipeline_new") declare function h_pipeline_new(words: usize, n: u32): u32;
@external("host", "pass_begin") declare function h_pass_begin(words: usize, n: u32): void;
@external("host", "pass_run") declare function h_pass_run(words: usize, n: u32): void;
@external("host", "shader") declare function h_shader(name: usize, letters: u32): u32;
@external("host", "blob") declare function h_blob(name: usize, letters: u32): u32;
@external("host", "blob_size") declare function h_blob_size(h: u32): f64;
@external("host", "blob_read") declare function h_blob_read(h: u32, at: u32, to: usize, bytes: u32): void;
@external("host", "image") declare function h_image(name: usize, letters: u32): u32;
@external("host", "image_width") declare function h_image_width(h: u32): f64;
@external("host", "image_height") declare function h_image_height(h: u32): f64;
@external("host", "image_view") declare function h_image_view(h: u32): u32;
@external("host", "image_pixels") declare function h_image_pixels(width: u32, height: u32, data: usize, bytes: u32): u32;
@external("host", "board_new") declare function h_board_new(width: u32, height: u32): u32;
@external("host", "board_resize") declare function h_board_resize(h: u32, width: u32, height: u32): void;
@external("host", "board_begin") declare function h_board_begin(h: u32, color: u32): void;
@external("host", "board_end") declare function h_board_end(h: u32): void;
@external("host", "image_load") declare function h_image_load(data: usize, bytes: u32, ticket: u32): void;
@external("host", "image_decode") declare function h_image_decode(data: usize, bytes: u32, ticket: u32): void;
@external("host", "canvas_new") declare function h_canvas_new(width: u32, height: u32): u32;
@external("host", "canvas_view") declare function h_canvas_view(h: u32): u32;
@external("host", "canvas_image") declare function h_canvas_image(h: u32): u32;
@external("host", "canvas_resize") declare function h_canvas_resize(h: u32, width: u32, height: u32): void;
@external("host", "feature") declare function h_feature(k: u32): f64;
@external("host", "draw_state") declare function h_draw_state(op: u32, a: f64, b: f64, c: f64, d: f64, e: f64, f: f64): void;
@external("host", "path_set") declare function h_path_set(h: u32, words: usize, n: u32): u32;
@external("host", "draw_path") declare function h_draw_path(path: u32, paint: usize): void;
@external("host", "clip_path") declare function h_clip_path(path: u32): void;
@external("host", "draw_image") declare function h_draw_image(image: u32, sampler: u32, blend: u32, opacity: f64): void;
@external("host", "font") declare function h_font(name: usize, letters: u32, weight: f64): u32;
@external("host", "font_metric") declare function h_font_metric(h: u32, k: u32): f64;
@external("host", "text_new") declare function h_text_new(): u32;
@external("host", "text_clear") declare function h_text_clear(h: u32): void;
@external("host", "text_append") declare function h_text_append(h: u32, letters: usize, n: u32, font: u32, size: f64, lineHeight: f64, spacing: f64, paint: usize): void;
@external("host", "text_shape") declare function h_text_shape(h: u32, maxWidth: f64, maxHeight: f64, sizing: u32, overflow: u32, align: u32, wrap: u32, origin: u32): void;
@external("host", "text_paint") declare function h_text_paint(h: u32, run: u32, paint: usize): void;
@external("host", "text_measure") declare function h_text_measure(h: u32, k: u32): f64;
@external("host", "text_draw") declare function h_text_draw(h: u32, paint: usize): void;
@external("host", "word") declare function h_word(name: usize, letters: u32): u32;
@external("host", "word_length") declare function h_word_length(h: u32): u32;
@external("host", "word_read") declare function h_word_read(h: u32, to: usize): void;
@external("host", "word_write") declare function h_word_write(h: u32, letters: usize, n: u32): void;
@external("host", "word_listen") declare function h_word_listen(h: u32, ticket: u32): void;
@external("host", "audio") declare function h_audio(name: usize, letters: u32): u32;
@external("host", "audio_length") declare function h_audio_length(h: u32): f64;
@external("host", "audio_clock") declare function h_audio_clock(k: u32): f64;
@external("host", "draw_mesh") declare function h_draw_mesh(image: u32, sampler: u32, blend: u32, opacity: f64, corners: usize, places: usize, n: u32, faces: usize, m: u32): void;
@external("host", "let_go") declare function h_let_go(kind: u32, h: u32): void;
@external("host", "event_hit") declare function h_event_hit(translucent: u32): void;

@inline function u(x: f64): u32 { return x >= 0 && x < 4294967296 ? <u32>x : wide(x); }
@noinline function wide(x: f64): u32 { return x > -9e18 && x < 9e18 ? <u32><i64>x : 0; }
@inline function uOr(x: f64, d: u32): u32 { return isNaN(x) ? d : u(x); }
@inline function i(x: f64): i32 { return <i32>u(x); }
@inline function at(s: string): usize { return changetype<usize>(s); }
function bad(kind: string, word: string): void { throw new Error("invalid " + kind + ": " + word); }

// A row of numbers for the other side
class Words {
	a: StaticArray<u32> = new StaticArray<u32>(256); n: i32 = 0;
	@inline reset(): void { this.n = 0; }
	add(x: u32): void { const n = this.n; if (n == this.a.length) this.grow(n + 1); this.a[n] = x; this.n = n + 1; }
	@noinline grow(n: i32): void { let m = this.a.length * 2; if (m < n) m = n; const b = new StaticArray<u32>(m); memory.copy(changetype<usize>(b), changetype<usize>(this.a), <usize>this.n * 4); this.a = b; }
	@inline part(x: f64): void { this.add(reinterpret<u32>(<f32>x)); }
	@inline ptr(): usize { return changetype<usize>(this.a); }
}
const row: Words = new Words();

// ---------- words to numbers, the lists stand in the same order in every host
const FORMATS: StaticArray<string> = ["rgba8unorm", "bgra8unorm", "depth32float", "depth16unorm", "rgba16float", "rgba32float", "r8unorm", "rg8unorm", "astc-4x4-unorm", "astc-6x6-unorm", "astc-8x8-unorm", "rgb10a2unorm", "rg11b10ufloat", "r16float", "rg16float", "r32float", "rg32float", "depth24plus-stencil8", "depth32float-stencil8", "bc1-rgba-unorm", "bc3-rgba-unorm", "bc7-rgba-unorm", "etc2-rgb8unorm", "etc2-rgba8unorm"];
const COMPARES: StaticArray<string> = ["never", "less", "equal", "less-equal", "greater", "not-equal", "greater-equal", "always"];
const VERTICES: StaticArray<string> = ["float32", "float32x2", "float32x3", "float32x4", "uint8x4", "sint8x4", "unorm8x4", "snorm8x4", "uint16x2", "sint16x2", "unorm16x2", "snorm16x2", "uint16x4", "sint16x4", "unorm16x4", "snorm16x4", "float16x2", "float16x4", "uint32", "uint32x2", "uint32x3", "uint32x4", "sint32", "sint32x2", "sint32x3", "sint32x4", "unorm10-10-10-2", "uint8x2", "unorm8x2", "snorm8x2", "sint8x2"];
const FACTORS: StaticArray<string> = ["zero", "one", "src", "one-minus-src", "src-alpha", "one-minus-src-alpha", "dst", "one-minus-dst", "dst-alpha", "one-minus-dst-alpha", "src-alpha-saturated", "constant", "one-minus-constant"];
const BLENDS: StaticArray<string> = ["add", "subtract", "reverse-subtract", "min", "max"];
const MIXES: StaticArray<string> = ["srcOver", "additive", "multiply", "screen", "overlay", "darken", "lighten", "colorDodge", "colorBurn", "hardLight", "softLight", "difference", "exclusion", "hue", "saturation", "color", "luminosity"];
function numberOf(l: StaticArray<string>, s: string?, d: u32, kind: string): u32 { if (s == null) return d; for (let k = 0; k < l.length; k++) if (l[k] == s) return <u32>k; bad(kind, s); return d; }
function dimensionOf(s: string?): u32 { return s == null || s == "2d" ? 0 : s == "cube" ? 1 : s == "3d" ? 2 : s == "2d-array" ? 3 : s == "cube-array" ? 4 : 0; }
@inline function filterOf(s: string?): u32 { return s != null && s == "linear" ? 1 : 0; }
@inline function wrapOf(s: string?): u32 { return s == null || s == "clamp-to-edge" ? 0 : s == "repeat" ? 1 : 2; }

export class Vector {
	x: f64; y: f64; z: f64;
	constructor(x: f64, y: f64, z: f64 = 0) { this.x = <f64><f32>x; this.y = <f64><f32>y; this.z = <f64><f32>z; }
	length(): f64 { return Vector_length(this); }
	lengthSquared(): f64 { return Vector_dot(this, this); }
	normalized(): Vector { return Vector_normalized(this); }
	distance(o: Vector): f64 { return Vector_distance(this, o); }
	dot(o: Vector): f64 { return Vector_dot(this, o); }
	lerp(o: Vector, t: f64): Vector { return Vector_lerp(this, o, t); }
}
export function Vector_xy(x: f64, y: f64): Vector { return new Vector(x, y); }
// All of it in 32 bits, as the machine under the scripts always did
export function Vector_xyz(x: f64, y: f64, z: f64): Vector { return new Vector(x, y, z); }
export function Vector_origin(): Vector { return new Vector(0, 0); }
export function Vector_dot(a: Vector, b: Vector): f64 { return <f64>(<f32>a.x * <f32>b.x + <f32>a.y * <f32>b.y + <f32>a.z * <f32>b.z); }
export function Vector_length(v: Vector): f64 { return <f64>sqrt<f32>(<f32>v.x * <f32>v.x + <f32>v.y * <f32>v.y + <f32>v.z * <f32>v.z); }
export function Vector_distance(a: Vector, b: Vector): f64 { const x = <f32>a.x - <f32>b.x, y = <f32>a.y - <f32>b.y, z = <f32>a.z - <f32>b.z; return <f64>sqrt<f32>(x * x + y * y + z * z); }
export function Vector_normalized(v: Vector): Vector { const l = <f32>Vector_length(v); if (l == 0) return v; const k: f32 = <f32>1 / l; return new Vector(<f64>(<f32>v.x * k), <f64>(<f32>v.y * k), <f64>(<f32>v.z * k)); }
export function Vector_lerp(a: Vector, b: Vector, t: f64): Vector { const k = <f32>t; return new Vector(<f64>(<f32>a.x + (<f32>b.x - <f32>a.x) * k), <f64>(<f32>a.y + (<f32>b.y - <f32>a.y) * k), <f64>(<f32>a.z + (<f32>b.z - <f32>a.z) * k)); }
export function Vector_add(a: Vector, b: Vector): Vector { return new Vector(a.x + b.x, a.y + b.y, a.z + b.z); }
export function Vector_sub(a: Vector, b: Vector): Vector { return new Vector(a.x - b.x, a.y - b.y, a.z - b.z); }
export function Vector_mul(a: Vector, k: f64): Vector { const q = <f32>k; return new Vector(<f64>(<f32>a.x * q), <f64>(<f32>a.y * q), <f64>(<f32>a.z * q)); }
export function Vector_div(a: Vector, k: f64): Vector { const q = <f32>k; return new Vector(<f64>(<f32>a.x / q), <f64>(<f32>a.y / q), <f64>(<f32>a.z / q)); }
export function Vector_neg(a: Vector): Vector { return new Vector(-a.x, -a.y, -a.z); }
export function Vector_eq(a: Vector?, b: Vector?): bool { return a == null || b == null ? a === b : a.x == b.x && a.y == b.y && a.z == b.z; }
@inline function byteOf(x: f64): u32 { return u(x) & 255; }
export function Color_rgba(r: f64, g: f64, b: f64, a: f64): f64 { return <f64>(byteOf(a) << 24 | byteOf(r) << 16 | byteOf(g) << 8 | byteOf(b)); }
export function Color_rgb(r: f64, g: f64, b: f64): f64 { return Color_rgba(r, g, b, 255); }
export class Mat2D {
	xx: f64 = 1; xy: f64 = 0; yx: f64 = 0; yy: f64 = 1; tx: f64 = 0; ty: f64 = 0;
}
function matOf(xx: f64, xy: f64, yx: f64, yy: f64, tx: f64, ty: f64): Mat2D { const m = new Mat2D(); m.xx = <f64><f32>xx; m.xy = <f64><f32>xy; m.yx = <f64><f32>yx; m.yy = <f64><f32>yy; m.tx = <f64><f32>tx; m.ty = <f64><f32>ty; return m; }
export function Mat2D_withTranslation(x: f64, y: f64): Mat2D { return matOf(1, 0, 0, 1, x, y); }
export function Mat2D_withRotation(r: f64): Mat2D { const s = Math.sin(r), c = Math.cos(r); return matOf(c, s, -s, c, 0, 0); }
export function Mat2D_withScale(x: f64, y: f64 = NIL): Mat2D { return matOf(x, 0, 0, isNil(y) ? x : y, 0, 0); }
export function Mat2D_withScaleAndTranslation(xs: f64, ys: f64, x: f64, y: f64): Mat2D { return matOf(xs, 0, 0, ys, x, y); }
export function Mat2D_mul(a: Mat2D, b: Mat2D): Mat2D { return matOf(a.xx * b.xx + a.yx * b.xy, a.xy * b.xx + a.yy * b.xy, a.xx * b.yx + a.yx * b.yy, a.xy * b.yx + a.yy * b.yy, a.xx * b.tx + a.yx * b.ty + a.tx, a.xy * b.tx + a.yy * b.ty + a.ty); }

export class BlobAsset {
	constructor(public h: u32, public name: string = "") {}
	get byteLength(): i32 { return <i32>h_blob_size(this.h); }
	toArrayBuffer(): ArrayBuffer { const n = this.byteLength, b = new ArrayBuffer(n); h_blob_read(this.h, 0, changetype<usize>(b), <u32>n); return b; }
	readInto<T>(from: u32, into: ArrayBuffer, at: i32, n: i32): void { h_blob_read(this.h, from, changetype<usize>(into) + <usize>at, <u32>n); }
}
export class Blob {
	asset: BlobAsset?; own: ArrayBuffer? = null;
	constructor(asset: BlobAsset?, own: ArrayBuffer? = null) { this.asset = asset; this.own = own; }
	get size(): f64 { const a = this.asset, o = this.own; return a != null ? <f64>a.byteLength : o != null ? <f64>o.byteLength : 0; }
	get data(): ArrayBuffer { const o = this.own; if (o != null) return o; const b = this.asset!.toArrayBuffer(); this.own = b; return b; }
}
export class HostPromise<T> {
	state: i32 = 0; value: T? = null; error: string = ""; good: Array<(v: T) => void> = new Array<(v: T) => void>(); wrong: Array<((e: string) => void)?> = new Array<((e: string) => void)?>();
	constructor() {}
	andThen(onFulfilled: (v: T) => void, onRejected: ((e: string) => void)? = null): void { if (this.state == 1) onFulfilled(this.value!); else if (this.state == 2) { if (onRejected != null) onRejected(this.error); } else { this.good.push(onFulfilled); this.wrong.push(onRejected); } }
	resolve(v: T): void { if (this.state != 0) return; this.state = 1; this.value = v; const g = this.good; for (let k = 0; k < g.length; k++) { const f = g[k]; f(v); } g.length = 0; }
	reject(e: string): void { if (this.state != 0) return; this.state = 2; this.error = e; const w = this.wrong; for (let k = 0; k < w.length; k++) { const f = w[k]; if (f != null) f(e); } w.length = 0; }
}
export class DecodedImage { width: f64; height: f64; data: ArrayBuffer; constructor(width: f64, height: f64, data: ArrayBuffer) { this.width = width; this.height = height; this.data = data; } }
export class Image {
	constructor(public h: u32) {}
	get width(): f64 { return h_image_width(this.h); }
	get height(): f64 { return h_image_height(this.h); }
	view(): GPUTextureView { return new GPUTextureView(h_image_view(this.h)); }
	viewOrNull(): GPUTextureView? { return new GPUTextureView(h_image_view(this.h)); }
}
export function Image_fromPixels(width: f64, height: f64, data: ArrayBuffer): Image? { const h = h_image_pixels(u(width), u(height), changetype<usize>(data), <u32>data.byteLength); return h != 0 ? new Image(h) : null; }
export class ImageSampler { constructor(public k: u32) {} }
const samplers: StaticArray<ImageSampler?> = new StaticArray<ImageSampler?>(18);
function imageWrapOf(s: string): i32 { return s == "repeat" ? 1 : s == "mirror" ? 2 : 0; }
export function ImageSampler_of(wrapX: string, wrapY: string, filter: string): ImageSampler { const k = imageWrapOf(wrapX) + imageWrapOf(wrapY) * 3 + (filter == "nearest" ? 9 : 0); let s = samplers[k]; if (s == null) { s = new ImageSampler(<u32>k); samplers[k] = s; } return s; }

// What nobody needs any more goes back to the card at once instead of waiting for the collector
export function letGo(kind: u32, h: u32): void { if (h != 0) h_let_go(kind, h); }
export class SizeDesc { width: f64 = NIL; height: f64 = NIL; }
export class FrameDesc { clearColor: f64 = NIL; }
export class GPUBufferDesc { size: f64 = NIL; usage: string = ""; data: ArrayBuffer? = null; immutable: bool = false; label: string? = null; }
export class GPUTextureDesc { width: f64 = NIL; height: f64 = NIL; format: string? = null; type: string? = null; renderTarget: bool = false; mipmaps: f64 = NIL; layers: f64 = NIL; sampleCount: f64 = NIL; label: string? = null; }
export class ViewDesc { dimension: string? = null; aspect: string? = null; baseMipLevel: f64 = NIL; mipCount: f64 = NIL; baseLayer: f64 = NIL; layerCount: f64 = NIL; }
export class UploadDesc { data: ArrayBuffer? = null; mipLevel: f64 = NIL; layer: f64 = NIL; x: f64 = NIL; y: f64 = NIL; width: f64 = NIL; height: f64 = NIL; }
export class GPUSamplerDesc { min: string? = null; mag: string? = null; mipmap: string? = null; wrapU: string? = null; wrapV: string? = null; compare: string? = null; maxAnisotropy: f64 = NIL; }
export class BindGroupLayoutDesc { shader: Shader? = null; fragment: Shader? = null; groupIndex: f64 = 0; dynamicUBOs: Tab<f64>? = null; label: string? = null; }
export class UBOEntry { slot: f64 = 0; buffer: GPUBuffer? = null; offset: f64 = NIL; size: f64 = NIL; }
export class TextureEntry { slot: f64 = 0; view: GPUTextureView? = null; }
export class SamplerEntry { slot: f64 = 0; sampler: GPUSampler? = null; }
export class BindGroupDesc { layout: GPUBindGroupLayout? = null; ubos: Tab<UBOEntry?>? = null; textures: Tab<TextureEntry?>? = null; samplers: Tab<SamplerEntry?>? = null; }
export class PipelineStage { module: Shader? = null; entryPoint: string? = null; }
export class VertexAttribute { format: string = ""; slot: f64 = 0; offset: f64 = NIL; }
export class VertexBufferLayout { stride: f64 = 0; stepMode: string? = null; attributes: Tab<VertexAttribute?>? = null; }
export class BlendState { srcColor: string? = null; dstColor: string? = null; colorOp: string? = null; srcAlpha: string? = null; dstAlpha: string? = null; alphaOp: string? = null; }
export class ColorTarget { format: string? = null; blend: BlendState? = null; writeMask: string? = null; }
export class DepthStencilState { format: string? = null; compare: string? = null; write: bool = false; depthBias: f64 = NIL; depthBiasSlopeScale: f64 = NIL; depthBiasClamp: f64 = NIL; }
export class StencilFaceState { compare: string? = null; failOp: string? = null; depthFailOp: string? = null; passOp: string? = null; }
export class PipelineDesc {
	vertex: PipelineStage? = null; fragment: PipelineStage? = null; vertexLayout: Tab<VertexBufferLayout?>? = null; bindGroupLayouts: Tab<GPUBindGroupLayout?>? = null; colorTargets: Tab<ColorTarget?>? = null;
	depthStencil: DepthStencilState? = null; stencilFront: StencilFaceState? = null; stencilBack: StencilFaceState? = null; stencilReadMask: f64 = NIL; stencilWriteMask: f64 = NIL;
	cullMode: string? = null; winding: string? = null; topology: string? = null; sampleCount: f64 = NIL;
}
export class ColorAttachment { view: GPUTextureView? = null; resolveTarget: GPUTextureView? = null; loadOp: string? = null; storeOp: string? = null; clearColor: Tab<f64>? = null; depthSlice: f64 = NIL; }
export class DepthStencilAttachment { view: GPUTextureView? = null; depthLoadOp: string? = null; depthStoreOp: string? = null; depthClearValue: f64 = NIL; }
export class RenderPassDesc { color: Tab<ColorAttachment?>? = null; depthStencil: DepthStencilAttachment? = null; label: string? = null; }

export class Shader { constructor(public h: u32) {} }
export class GPUBuffer {
	h: u32; size: f64;
	constructor(h: u32, size: f64) { this.h = h; this.size = size; }
	write(data: ArrayBuffer, offset: f64 = 0, srcOffset: f64 = 0, byteLength: f64 = NIL): void {
		if (byteLength == 0) return; const from = u(srcOffset), n = isNil(byteLength) ? <u32>data.byteLength - from : u(byteLength);
		if (from + n > <u32>data.byteLength) throw new Error("GPUBuffer:write: more than there is"); h_buffer_write(this.h, u(offset), changetype<usize>(data) + <usize>from, n);
	}
}
export function GPUBuffer_new(d: GPUBufferDesc): GPUBuffer {
	const w = d.usage, usage: u32 = w == "vertex" ? 0 : w == "index" ? 1 : w == "uniform" ? 2 : 3; if (usage == 3) bad("BufferUsage", w); const b = d.data;
	return new GPUBuffer(h_buffer_new(usage, u(d.size), b != null ? changetype<usize>(b) : 0, b != null ? <u32>b.byteLength : 0), d.size);
}
export class GPUTexture {
	width: f64; height: f64; format: string; h: u32;
	constructor(h: u32, width: f64, height: f64, format: string) { this.h = h; this.width = width; this.height = height; this.format = format; }
	view(d: ViewDesc? = null): GPUTextureView {
		if (d == null) return new GPUTextureView(h_texture_view(this.h, 99, 0, 0, 0, 0, 0));
		const dim = d.dimension, a = d.aspect; return new GPUTextureView(h_texture_view(this.h, dim != null ? dimensionOf(dim) : 99, a == null ? 0 : a == "depth-only" ? 1 : a == "stencil-only" ? 2 : 0, u(d.baseMipLevel), u(d.mipCount), u(d.baseLayer), u(d.layerCount)));
	}
	// Only the first layer of a "3d" texture is loaded: worlds that were made with it look the way they do because of that
	upload(d: UploadDesc): void { const b = d.data!; h_texture_upload(this.h, changetype<usize>(b), <u32>b.byteLength, u(d.mipLevel), u(d.layer), u(d.x), u(d.y), u(d.width), u(d.height)); }
	copySquare(to: GPUTexture, level: f64, layer: f64, fromX: f64, fromY: f64, toX: f64, toY: f64, width: f64, height: f64): void { h_texture_copy(this.h, to.h, u(level), u(layer), u(fromX), u(fromY), u(toX), u(toY), u(width), u(height)); }
}
export function textureCopy(): bool { return h_feature(20) != 0; }
export function GPUTexture_new(d: GPUTextureDesc): GPUTexture {
	const f = d.format; return new GPUTexture(h_texture_new(u(d.width), u(d.height), numberOf(FORMATS, f, 0, "TextureFormat"), dimensionOf(d.type), d.renderTarget ? 1 : 0, uOr(d.mipmaps, 1), uOr(d.layers, 1), uOr(d.sampleCount, 1)), d.width, d.height, f != null ? f : "rgba8unorm");
}
export class GPUTextureView { constructor(public h: u32) {} }
export class GPUSampler { constructor(public h: u32) {} }
export function GPUSampler_new(d: GPUSamplerDesc? = null): GPUSampler { const q = d != null ? d : new GPUSamplerDesc(); return new GPUSampler(h_sampler_new(filterOf(q.min), filterOf(q.mag), filterOf(q.mipmap), wrapOf(q.wrapU), wrapOf(q.wrapV), numberOf(COMPARES, q.compare, 99, "CompareFunction"), uOr(q.maxAnisotropy, 1))); }
export class GPUBindGroupLayout { constructor(public h: u32) {} }
export function GPUBindGroupLayout_new(d: BindGroupLayoutDesc): GPUBindGroupLayout {
	const t = d.dynamicUBOs, f = d.fragment; row.reset(); if (t != null) for (let k = 0; k < t.n; k++) row.add(u(t.at(k)));
	return new GPUBindGroupLayout(h_layout_new(d.shader!.h, u(d.groupIndex), row.ptr(), <u32>row.n, f != null ? f.h : 0));
}
export class GPUBindGroup { h: u32; constructor(h: u32, public keep: BindGroupDesc) { this.h = h; } }
export function GPUBindGroup_new(d: BindGroupDesc): GPUBindGroup {
	const x = d.ubos, y = d.textures, z = d.samplers; row.reset();
	if (x != null) for (let k = 0; k < x.n; k++) { const e = x.at(k)!; row.add(0); row.add(u(e.slot)); row.add(e.buffer!.h); row.add(u(e.offset)); row.add(u(e.size)); }
	if (y != null) for (let k = 0; k < y.n; k++) { const e = y.at(k)!; row.add(1); row.add(u(e.slot)); row.add(e.view!.h); row.add(0); row.add(0); }
	if (z != null) for (let k = 0; k < z.n; k++) { const e = z.at(k)!; row.add(2); row.add(u(e.slot)); row.add(e.sampler!.h); row.add(0); row.add(0); }
	return new GPUBindGroup(h_bind_new(d.layout!.h, row.ptr(), <u32>row.n), d);
}
@external("host", "pipeline_layout") declare function h_pipeline_layout(h: u32, group: u32): u32;
export class GPUPipeline { h: u32; pair: ShapePair? = null; constructor(h: u32) { this.h = h; } getBindGroupLayout(groupIndex: f64): GPUBindGroupLayout { return new GPUBindGroupLayout(h_pipeline_layout(this.h, u(groupIndex))); } }
function wordsOf(s: string?): void { if (s == null) { row.add(0); return; } row.add(<u32>s.length); for (let k = 0; k < s.length; k++) row.add(<u32>s.charCodeAt(k)); }
// "all", "none", or letters of r g b a
function maskOf(s: string?): u32 { if (s == null || s == "all") return 15; if (s == "none") return 0; let m: u32 = 0; for (let k = 0; k < s.length; k++) { const c = s.charCodeAt(k); if (c == 114) m |= 1; else if (c == 103) m |= 2; else if (c == 98) m |= 4; else if (c == 97) m |= 8; else bad("ColorWriteMask", s); } return m; }
export function GPUPipeline_new(d: PipelineDesc): GPUPipeline {
	const v = d.vertex!, f = d.fragment; row.reset(); row.add(v.module!.h); wordsOf(v.entryPoint); row.add(f != null ? f.module!.h : 0); wordsOf(f != null ? f.entryPoint : null);
	const l = d.vertexLayout; row.add(l != null ? <u32>l.n : 0);
	if (l != null) for (let k = 0; k < l.n; k++) { const s = l.at(k)!, a = s.attributes, m = s.stepMode; row.add(u(s.stride)); row.add(m != null && m == "instance" ? 1 : 0); row.add(a != null ? <u32>a.n : 0); if (a != null) for (let j = 0; j < a.n; j++) { const e = a.at(j)!; row.add(numberOf(VERTICES, e.format, 0, "VertexFormat")); row.add(u(e.slot)); row.add(u(e.offset)); } }
	const q = d.bindGroupLayouts; row.add(q != null ? <u32>q.n + 1 : 0); if (q != null) for (let k = 0; k < q.n; k++) { const e = q.at(k); row.add(e != null ? e.h : 0); }
	const t = d.colorTargets; row.add(t != null ? <u32>t.n : 0);
	if (t != null) for (let k = 0; k < t.n; k++) { const e = t.at(k)!, b = e.blend, m = e.writeMask; row.add(numberOf(FORMATS, e.format, 0, "TextureFormat")); row.add(maskOf(m)); row.add(b != null ? 1 : 0); if (b != null) { row.add(numberOf(FACTORS, b.srcColor, 1, "BlendFactor")); row.add(numberOf(FACTORS, b.dstColor, 0, "BlendFactor")); row.add(numberOf(BLENDS, b.colorOp, 0, "BlendOp")); row.add(numberOf(FACTORS, b.srcAlpha, 1, "BlendFactor")); row.add(numberOf(FACTORS, b.dstAlpha, 0, "BlendFactor")); row.add(numberOf(BLENDS, b.alphaOp, 0, "BlendOp")); } }
	const z = d.depthStencil; row.add(z != null ? 1 : 0); if (z != null) { row.add(numberOf(FORMATS, z.format, 2, "TextureFormat")); row.add(numberOf(COMPARES, z.compare, 7, "CompareFunction")); row.add(z.write ? 1 : 0); row.add(u(z.depthBias)); row.part(isNil(z.depthBiasSlopeScale) ? 0 : z.depthBiasSlopeScale); row.part(isNil(z.depthBiasClamp) ? 0 : z.depthBiasClamp); }
	const cull = d.cullMode, wind = d.winding, top = d.topology; row.add(cull == null || cull == "none" ? 0 : cull == "front" ? 1 : 2); row.add(wind != null && wind == "cw" ? 1 : 0);
	row.add(top == null || top == "triangle-list" ? 0 : top == "triangle-strip" ? 1 : top == "line-list" ? 2 : top == "line-strip" ? 3 : 4); row.add(uOr(d.sampleCount, 1));
	return new GPUPipeline(h_pipeline_new(row.ptr(), <u32>row.n));
}
// Drawing: thousands of calls a picture. They are written down here and go over in one piece when the pass ends.
//   1 pipeline   2 group: number, group, n, offsets   3 vertices: slot, buffer   4 indices: buffer, 32 bits   5 viewport: 4 parts   6 scissor: 4
//   7 draw: corners, copies, first corner, first copy   8 draw by index: n, copies, first, base, first copy   9 blend colour: 4 parts   10 stencil reference
const pass: Words = new Words();
export class GPURenderPass {
	open: bool;
	constructor(real: bool = false) { this.open = real; if (real) pass.reset(); }
	@inline setPipeline(p: GPUPipeline): void { pass.add(1); pass.add(p.h); }
	setBindGroup(groupIndex: f64, group: GPUBindGroup, dynamicOffsets: Tab<f64>? = null): void { pass.add(2); pass.add(<u32>groupIndex); pass.add(group.h); if (dynamicOffsets == null) { pass.add(0); return; } const n = dynamicOffsets.n; pass.add(<u32>n); for (let k = 0; k < n; k++) pass.add(<u32>dynamicOffsets.at(k)); }
	setVertexBuffer(slot: f64, buffer: GPUBuffer): void { pass.add(3); pass.add(<u32>slot); pass.add(buffer.h); }
	setIndexBuffer(buffer: GPUBuffer, format: string? = null): void { pass.add(4); pass.add(buffer.h); pass.add(format != null && format.length == 6 && format.charCodeAt(4) == 51 ? 1 : 0); }
	setViewport(x: f64, y: f64, w: f64, h: f64): void { pass.add(5); pass.part(x); pass.part(y); pass.part(w); pass.part(h); }
	setBlendColor(r: f64, g: f64, b: f64, a: f64): void { pass.add(9); pass.part(r); pass.part(g); pass.part(b); pass.part(a); }
	setStencilReference(ref: f64): void { pass.add(10); pass.add(u(ref)); }
	setScissorRect(x: f64, y: f64, w: f64, h: f64): void { pass.add(6); pass.add(u(x)); pass.add(u(y)); pass.add(u(w)); pass.add(u(h)); }
	draw(vertexCount: f64, instanceCount: f64 = 1, firstVertex: f64 = 0, firstInstance: f64 = 0): void { pass.add(7); pass.add(u(vertexCount)); pass.add(uOr(instanceCount, 1)); pass.add(u(firstVertex)); pass.add(u(firstInstance)); }
	drawIndexed(indexCount: f64, instanceCount: f64 = 1, firstIndex: f64 = 0, baseVertex: f64 = 0, firstInstance: f64 = 0): void { pass.add(8); pass.add(u(indexCount)); pass.add(uOr(instanceCount, 1)); pass.add(u(firstIndex)); pass.add(u(baseVertex)); pass.add(u(firstInstance)); }
	finish(): void { if (!this.open) return; this.open = false; h_pass_run(pass.ptr(), <u32>pass.n); pass.reset(); }
}
// Shapes (written by hand): a stand-in for a pass. Things with holes, such as leaves and railings, are only cut in depth while the solid city is drawn; finish() then paints each spot that can be seen once.
class ShapePair { constructor(public shape: GPUPipeline?, public paint: GPUPipeline) {} }
class ShapeRow {
	pair: ShapePair? = null; indexed: bool = false; n: f64 = 0; copies: f64 = 1; first: f64 = 0; base: f64 = 0; start: f64 = 0;
	g0: GPUBindGroup? = null; g1: GPUBindGroup? = null; g2: GPUBindGroup? = null; g3: GPUBindGroup? = null; b0: GPUBuffer? = null; b1: GPUBuffer? = null; index: GPUBuffer? = null; format: string? = null;
}
export class Shapes extends GPURenderPass {
	private pass: GPURenderPass? = null; private pair: ShapePair? = null; private kept: Array<ShapeRow> = new Array<ShapeRow>(); private count: i32 = 0;
	private g0: GPUBindGroup? = null; private g1: GPUBindGroup? = null; private g2: GPUBindGroup? = null; private g3: GPUBindGroup? = null; private b0: GPUBuffer? = null; private b1: GPUBuffer? = null; private index: GPUBuffer? = null; private format: string? = null;
	constructor() { super(); }
	/// `cut` leaves out pixels itself. `shape` only leaves its depth, `paint` only its colour where that depth is still in front.
	add(cut: GPUPipeline, shape: GPUPipeline, paint: GPUPipeline): void { cut.pair = new ShapePair(shape, paint); }
	/// One sample a dot (citymem/patch-once.mjs): nothing is drawn between the solid things, finish() paints it once with its holes and its depth.
	single(cut: GPUPipeline, whole: GPUPipeline): void { cut.pair = new ShapePair(null, whole); }
	begin(pass: GPURenderPass): GPURenderPass {
		this.pass = pass; this.pair = null; this.count = 0; this.g0 = null; this.g1 = null; this.g2 = null; this.g3 = null; this.b0 = null; this.b1 = null;
		return this;
	}
	setPipeline(pipeline: GPUPipeline): void { const p = pipeline.pair; this.pair = p; const q: GPUPipeline? = p != null ? p.shape : pipeline; if (q != null) this.pass!.setPipeline(q); }
	setBindGroup(groupIndex: f64, group: GPUBindGroup, dynamicOffsets: Tab<f64>? = null): void {
		if (groupIndex == 0) this.g0 = group; else if (groupIndex == 1) this.g1 = group; else if (groupIndex == 2) this.g2 = group; else if (groupIndex == 3) this.g3 = group;
		this.pass!.setBindGroup(groupIndex, group);
	}
	setVertexBuffer(slot: f64, buffer: GPUBuffer): void { if (slot == 0) this.b0 = buffer; else if (slot == 1) this.b1 = buffer; this.pass!.setVertexBuffer(slot, buffer); }
	setIndexBuffer(buffer: GPUBuffer, format: string? = null): void { this.index = buffer; this.format = format; this.pass!.setIndexBuffer(buffer, format); }
	setBlendColor(r: f64, g: f64, b: f64, a: f64): void { this.pass!.setBlendColor(r, g, b, a); }
	setViewport(x: f64, y: f64, w: f64, h: f64): void { throw new Error("Shapes: setViewport"); } // the script has none either
	setScissorRect(x: f64, y: f64, w: f64, h: f64): void { throw new Error("Shapes: setScissorRect"); }
	setStencilReference(ref: f64): void { throw new Error("Shapes: setStencilReference"); }
	private keep(indexed: bool, n: f64, copies: f64, first: f64, base: f64, start: f64): void {
		const k = this.count++; if (k == this.kept.length) this.kept.push(new ShapeRow()); const q = this.kept[k];
		q.pair = this.pair; q.indexed = indexed; q.n = n; q.copies = copies; q.first = first; q.base = base; q.start = start;
		q.g0 = this.g0; q.g1 = this.g1; q.g2 = this.g2; q.g3 = this.g3; q.b0 = this.b0; q.b1 = this.b1; q.index = this.index; q.format = this.format;
	}
	draw(vertexCount: f64, instanceCount: f64 = 1, firstVertex: f64 = 0, firstInstance: f64 = 0): void {
		const c: f64 = isNil(instanceCount) ? 1 : instanceCount, f: f64 = isNil(firstVertex) ? 0 : firstVertex, s: f64 = isNil(firstInstance) ? 0 : firstInstance;
		const p = this.pair; if (p == null || p.shape != null) this.pass!.draw(vertexCount, c, f, s); if (p != null) this.keep(false, vertexCount, c, f, 0, s);
	}
	drawIndexed(indexCount: f64, instanceCount: f64 = 1, firstIndex: f64 = 0, baseVertex: f64 = 0, firstInstance: f64 = 0): void {
		const c: f64 = isNil(instanceCount) ? 1 : instanceCount, f: f64 = isNil(firstIndex) ? 0 : firstIndex, b: f64 = isNil(baseVertex) ? 0 : baseVertex, s: f64 = isNil(firstInstance) ? 0 : firstInstance;
		const p = this.pair; if (p == null || p.shape != null) this.pass!.drawIndexed(indexCount, c, f, b, s); if (p != null) this.keep(true, indexCount, c, f, b, s);
	}
	/// Paints everything that was kept. Only what changed is set again. The pass itself goes on.
	finish(): void {
		const pass = this.pass!; let pipe: GPUPipeline? = null, g0: GPUBindGroup? = null, g1: GPUBindGroup? = null, g2: GPUBindGroup? = null, g3: GPUBindGroup? = null, b0: GPUBuffer? = null, b1: GPUBuffer? = null, index: GPUBuffer? = null;
		for (let k = 0; k < this.count; k++) {
			const q = this.kept[k], paint = q.pair!.paint; if (paint != pipe) { pipe = paint; pass.setPipeline(paint); }
			const h0 = q.g0, h1 = q.g1, h2 = q.g2, h3 = q.g3, c0 = q.b0, c1 = q.b1;
			if (h0 != null && h0 != g0) { g0 = h0; pass.setBindGroup(0, h0); } if (h1 != null && h1 != g1) { g1 = h1; pass.setBindGroup(1, h1); }
			if (h2 != null && h2 != g2) { g2 = h2; pass.setBindGroup(2, h2); } if (h3 != null && h3 != g3) { g3 = h3; pass.setBindGroup(3, h3); }
			if (c0 != null && c0 != b0) { b0 = c0; pass.setVertexBuffer(0, c0); } if (c1 != null && c1 != b1) { b1 = c1; pass.setVertexBuffer(1, c1); }
			if (q.indexed) { const i = q.index!; if (i != index) { index = i; pass.setIndexBuffer(i, q.format); } pass.drawIndexed(q.n, q.copies, q.first, q.base, q.start); }
			else pass.draw(q.n, q.copies, q.first, q.start);
		}
		this.count = 0;
	}
}
export function Shapes_new(): Shapes { return new Shapes(); }
@inline function part(q: Tab<f64>, k: i32): f64 { return k < q.n ? q.at(k) : 0; }
function beginPass(d: RenderPassDesc, own: u32): GPURenderPass { // own: a picture that names no target goes to the canvas itself
	const c = d.color, z = d.depthStencil, n = c != null ? c.n : 0; row.reset(); row.add(<u32>n);
	for (let k = 0; k < n; k++) {
		const e = c!.at(k)!, v = e.view, w = e.resolveTarget, q = e.clearColor, l = e.loadOp, s = e.storeOp; row.add(v != null ? v.h : own); row.add(w != null ? w.h : 0); row.add(l != null && l == "load" ? 1 : l != null && l == "dont-care" ? 2 : 0); row.add(s != null && s == "discard" ? 1 : 0);
		if (q != null) { row.part(part(q, 0)); row.part(part(q, 1)); row.part(part(q, 2)); row.part(part(q, 3)); } else { row.part(0); row.part(0); row.part(0); row.part(1); }
	}
	row.add(z != null ? 1 : 0); if (z != null) { const l = z.depthLoadOp, s = z.depthStoreOp; row.add(z.view!.h); row.add(l != null && l == "load" ? 1 : l != null && l == "dont-care" ? 2 : 0); row.add(s != null && s == "store" ? 0 : 1); row.part(isNil(z.depthClearValue) ? 1 : z.depthClearValue); }
	h_pass_begin(row.ptr(), <u32>row.n); return new GPURenderPass(true);
}
export class GPUCanvas {
	width: f64; height: f64; img: Image; h: u32;
	constructor(width: f64, height: f64) { this.width = width; this.height = height; this.h = h_canvas_new(u(width), u(height)); this.img = new Image(h_canvas_image(this.h)); }
	get format(): string { return "rgba8unorm"; }
	get sampleCount(): f64 { return 1; }
	get image(): Image { return this.img; }
	colorView(): GPUTextureView { return new GPUTextureView(h_canvas_view(this.h)); }
	resize(width: f64, height: f64): void { this.width = width; this.height = height; h_canvas_resize(this.h, u(width), u(height)); }
	beginRenderPass(d: RenderPassDesc): GPURenderPass { return beginPass(d, h_canvas_view(this.h)); }
}
// A small sheet of its own for paths, text and pictures; what was painted is a picture, also for drawing programs
export class Canvas {
	h: u32; img: Image;
	constructor(width: f64, height: f64) { this.h = h_board_new(u(width), u(height)); this.img = new Image(this.h); }
	get image(): Image { return this.img; }
	get width(): f64 { return this.img.width; }
	get height(): f64 { return this.img.height; }
	resize(width: f64, height: f64): void { h_board_resize(this.h, u(width), u(height)); }
	beginFrame(d: FrameDesc? = null): Renderer { h_board_begin(this.h, d != null ? u(d.clearColor) : 0); return new Renderer(); }
	endFrame(): void { h_board_end(this.h); }
}
export class GPUFeatures {
	known: bool = true; bc: bool; etc2: bool; astc: bool; anisotropicFiltering: bool; texture3D: bool; depthSlice: bool; textureArrays: bool; colorBufferFloat: bool; colorBufferHalfFloat: bool; perTargetBlend: bool; perTargetWriteMask: bool; drawBaseInstance: bool; depthBiasClamp: bool; multisampledTextureRead: bool;
	maxTextureSize2D: f64; maxTextureSizeCube: f64; maxTextureSize3D: f64; maxColorAttachments: f64; maxUniformBufferSize: f64; maxSamplers: f64; maxSamples: f64; minUniformBufferOffsetAlignment: f64;
	constructor() {
		this.bc = h_feature(1) != 0; this.etc2 = h_feature(2) != 0; this.astc = h_feature(3) != 0; this.anisotropicFiltering = h_feature(4) != 0; this.texture3D = true; this.depthSlice = false; this.textureArrays = true; this.colorBufferFloat = h_feature(5) != 0; this.colorBufferHalfFloat = true; this.perTargetBlend = true; this.perTargetWriteMask = true; this.drawBaseInstance = true; this.depthBiasClamp = true; this.multisampledTextureRead = true;
		this.maxTextureSize2D = h_feature(10); this.maxTextureSizeCube = h_feature(10); this.maxTextureSize3D = h_feature(11); this.maxColorAttachments = h_feature(12); this.maxUniformBufferSize = h_feature(13); this.maxSamplers = h_feature(14); this.maxSamples = 4; this.minUniformBufferOffsetAlignment = h_feature(15);
	}
}

// ---------- 2D
export class Renderer {
	save(): void { h_draw_state(0, 0, 0, 0, 0, 0, 0); }
	restore(): void { h_draw_state(1, 0, 0, 0, 0, 0, 0); }
	transform(m: Mat2D): void { h_draw_state(2, m.xx, m.xy, m.yx, m.yy, m.tx, m.ty); }
	translate(x: f64, y: f64): void { h_draw_state(2, 1, 0, 0, 1, x, y); }
	scale(x: f64, y: f64 = NIL): void { h_draw_state(2, x, 0, 0, isNil(y) ? x : y, 0, 0); }
	rotate(radians: f64): void { this.transform(Mat2D_withRotation(radians)); }
	scaleTranslate(xs: f64, ys: f64, x: f64, y: f64): void { h_draw_state(2, xs, 0, 0, ys, x, y); }
	transformValues(xx: f64, xy: f64, yx: f64, yy: f64, tx: f64, ty: f64): void { h_draw_state(2, xx, xy, yx, yy, tx, ty); }
	modulateOpacity(opacity: f64): void { h_draw_state(3, opacity, 0, 0, 0, 0, 0); }
	drawPath(path: Path, paint: Paint): void { h_draw_path(path.ready(), paint.ready()); }
	clipPath(path: Path): void { h_clip_path(path.ready()); }
	drawImageMesh(image: Image, sampler: ImageSampler, vertices: VertexBuffer, uvs: VertexBuffer, triangles: TriangleBuffer, blend: string, opacity: f64): void { h_draw_mesh(image.h, sampler.k, numberOf(MIXES, blend, 0, "BlendMode"), opacity, vertices.w.ptr(), uvs.w.ptr(), <u32>vertices.w.n, triangles.w.ptr(), <u32>triangles.w.n); }
	drawImage(image: Image, sampler: ImageSampler, blend: string, opacity: f64): void { h_draw_image(image.h, sampler.k, numberOf(MIXES, blend, 0, "BlendMode"), opacity); }
}
export class VertexBuffer {
	w: Words = new Words();
	constructor() {}
	private one(p: Vector): void { this.w.part(p.x); this.w.part(p.y); }
	add(p: Vector, q: Vector? = null, r: Vector? = null): void { this.one(p); if (q != null) this.one(q); if (r != null) this.one(r); }
	reset(): void { this.w.reset(); }
}
export function VertexBuffer_new(): VertexBuffer { return new VertexBuffer(); }
export class TriangleBuffer {
	w: Words = new Words();
	constructor() {}
	add(p: f64, q: f64, r: f64): void { const w = this.w; w.add(u(p)); w.add(u(q)); w.add(u(r)); }
	reset(): void { this.w.reset(); }
}
export function TriangleBuffer_new(): TriangleBuffer { return new TriangleBuffer(); }
// 1 move   2 line   3 quad   4 cubic   5 close
export class Path {
	w: Words = new Words(); fresh: bool = false; h: u32 = 0;
	constructor() {}
	moveTo(to: Vector): void { this.moveToXY(to.x, to.y); }
	lineTo(to: Vector): void { this.lineToXY(to.x, to.y); }
	quadTo(c: Vector, to: Vector): void { this.quadToXY(c.x, c.y, to.x, to.y); }
	cubicTo(a: Vector, b: Vector, to: Vector): void { this.cubicToXY(a.x, a.y, b.x, b.y, to.x, to.y); }
	moveToXY(x: f64, y: f64): void { const w = this.w; w.add(1); w.part(x); w.part(y); this.fresh = false; }
	lineToXY(x: f64, y: f64): void { const w = this.w; w.add(2); w.part(x); w.part(y); this.fresh = false; }
	quadToXY(a: f64, b: f64, x: f64, y: f64): void { const w = this.w; w.add(3); w.part(a); w.part(b); w.part(x); w.part(y); this.fresh = false; }
	cubicToXY(a: f64, b: f64, c: f64, d: f64, x: f64, y: f64): void { const w = this.w; w.add(4); w.part(a); w.part(b); w.part(c); w.part(d); w.part(x); w.part(y); this.fresh = false; }
	close(): void { this.w.add(5); this.fresh = false; }
	reset(): void { this.w.reset(); this.fresh = false; }
	ready(): u32 { if (!this.fresh) { this.h = h_path_set(this.h, this.w.ptr(), <u32>this.w.n); this.fresh = true; } return this.h; }
}
export function Path_new(): Path { return new Path(); }
export class GradientStop { position: f64 = 0; color: f64 = 0; }
export class Gradient { constructor(public x0: f64, public y0: f64, public x1: f64, public y1: f64, public stops: Tab<GradientStop?>) {} }
export function Gradient_linear(from: Vector, to: Vector, stops: Tab<GradientStop?>): Gradient { return new Gradient(from.x, from.y, to.x, to.y, stops); }
export class PaintDefinition { style: string? = null; join: string? = null; cap: string? = null; thickness: f64 = NIL; blendMode: string? = null; feather: f64 = NIL; gradient: Gradient? = null; color: f64 = NIL; }
// A round gradient: middle, radius, and no number in the last place
export function Gradient_radial(center: Vector, radius: f64, stops: Tab<GradientStop?>): Gradient { return new Gradient(center.x, center.y, radius, NaN, stops); }
// Row of a paint: style, join, cap, blend, colour, thickness, feather, stops; with stops x0 y0 x1 y1, then place and colour of each
export class Paint {
	style: string = "fill"; join: string = "miter"; cap: string = "butt"; blendMode: string = "srcOver"; thickness: f64 = 1; feather: f64 = 0; color: f64 = 4278190080; gradient: Gradient? = null; w: Words = new Words();
	constructor() {}
	copy(d: PaintDefinition? = null): Paint { const q = new Paint(); q.style = this.style; q.join = this.join; q.cap = this.cap; q.blendMode = this.blendMode; q.thickness = this.thickness; q.feather = this.feather; q.color = this.color; q.gradient = this.gradient; if (d != null) q.fill(d); return q; }
	fill(d: PaintDefinition): void {
		const s = d.style, j = d.join, c = d.cap, b = d.blendMode, g = d.gradient; if (s != null) this.style = s; if (j != null) this.join = j; if (c != null) this.cap = c; if (b != null) this.blendMode = b; if (g != null) this.gradient = g;
		if (!isNil(d.thickness)) this.thickness = d.thickness; if (!isNil(d.feather)) this.feather = d.feather; if (!isNil(d.color)) this.color = d.color;
	}
	ready(): usize {
		const w = this.w, j = this.join, c = this.cap, g = this.gradient; w.reset(); w.add(this.style == "stroke" ? 1 : 0); w.add(j == "round" ? 1 : j == "bevel" ? 2 : 0); w.add(c == "round" ? 1 : c == "square" ? 2 : 0); w.add(numberOf(MIXES, this.blendMode, 0, "BlendMode")); w.add(u(this.color)); w.part(this.thickness); w.part(this.feather);
		w.add(g != null ? <u32>g.stops.n : 0); if (g != null) { w.part(g.x0); w.part(g.y0); w.part(g.x1); w.part(g.y1); for (let k = 0; k < g.stops.n; k++) { const s = g.stops.at(k)!; w.part(s.position); w.add(u(s.color)); } } return w.ptr();
	}
}
export function Paint_with(d: PaintDefinition): Paint { const p = new Paint(); p.fill(d); return p; }

// ---------- text
export class FontAxes { wght: f64 = NIL; wdth: f64 = NIL; opsz: f64 = NIL; slnt: f64 = NIL; ital: f64 = NIL; }
export class Font {
	constructor(public h: u32, public name: string) {}
	get ascent(): f64 { return h_font_metric(this.h, 0); }
	get descent(): f64 { return h_font_metric(this.h, 1); }
	get capHeight(): f64 { return h_font_metric(this.h, 2); }
	get xHeight(): f64 { return h_font_metric(this.h, 3); }
	lineHeight(size: f64): f64 { return h_font_metric(this.h, 4) * size; }
	withOptions(a: FontAxes? = null): Font { const w = a != null ? a.wght : NIL; return new Font(h_font(at(this.name), <u32>this.name.length, isNil(w) ? 0 : w), this.name); }
}
export class TextRunStyle { font: Font? = null; size: f64 = NIL; lineHeight: f64 = NIL; letterSpacing: f64 = NIL; paint: Paint? = null; }
export class VectorPair { v0: Vector; v1: Vector; constructor(a: Vector, b: Vector) { this.v0 = a; this.v1 = b; } }
export class Text {
	h: u32; maxWidth: f64 = 0; maxHeight: f64 = 0; sizing: string = "autoWidth"; overflow: string = "visible"; align: string = "left"; wrap: string = "wrap"; origin: string = "top";
	paints: Array<Paint?> = new Array<Paint?>();
	constructor() { this.h = h_text_new(); }
	append(text: string, s: TextRunStyle): void { const p = s.paint; this.paints.push(p); h_text_append(this.h, at(text), <u32>text.length, s.font!.h, isNil(s.size) ? 12 : s.size, isNil(s.lineHeight) ? -1 : s.lineHeight, isNil(s.letterSpacing) ? 0 : s.letterSpacing, p != null ? p.ready() : 0); }
	clear(): void { this.paints.length = 0; h_text_clear(this.h); }
	private shape(): void { const a = this.align, o = this.overflow, s = this.sizing; h_text_shape(this.h, this.maxWidth, this.maxHeight, s == "fixed" ? 2 : s == "autoHeight" ? 1 : 0, o == "hidden" ? 1 : o == "clipped" ? 2 : o == "ellipsis" ? 3 : 0, a == "right" ? 1 : a == "center" ? 2 : a == "start" ? 3 : a == "end" ? 4 : a == "justify" ? 5 : 0, this.wrap == "noWrap" ? 1 : 0, this.origin == "baseline" ? 1 : 0); }
	draw(r: Renderer, paint: Paint? = null): void { this.shape(); if (paint == null) for (let k = 0; k < this.paints.length; k++) { const p = this.paints[k]; if (p != null) h_text_paint(this.h, <u32>k, p.ready()); } h_text_draw(this.h, paint != null ? paint.ready() : 0); }
	bounds(): VectorPair { this.shape(); return new VectorPair(new Vector(h_text_measure(this.h, 0), h_text_measure(this.h, 1)), new Vector(h_text_measure(this.h, 2), h_text_measure(this.h, 3))); }
	get lineCount(): f64 { this.shape(); return h_text_measure(this.h, 4); }
}
export function Text_new(): Text { return new Text(); }

// ---------- sound: a simple player; a game with its own sound engine brings its own names (Sound.as)
export function Audio_length(name: string): f64 { return h_audio_length(h_audio(at(name), <u32>name.length)); }
export function Audio_rate(): f64 { return h_audio_clock(1); }
// ---------- words shared with the page
const listeners: Array<() => void> = new Array<() => void>();
export function wordChanged(ticket: u32): void { listeners[<i32>ticket](); }
export class PropertyString {
	constructor(public h: u32) {}
	get value(): string { const n = h_word_length(this.h); if (n == 0) return ""; const b = new StaticArray<u16>(<i32>n); h_word_read(this.h, changetype<usize>(b)); return String.UTF16.decodeUnsafe(changetype<usize>(b), <usize>n * 2); }
	set value(v: string) { h_word_write(this.h, at(v), <u32>v.length); }
	addListener(f: () => void): void { listeners.push(f); h_word_listen(this.h, <u32>(listeners.length - 1)); }
}
export class ViewModel { constructor() {} getString(name: string): PropertyString? { const h = h_word(at(name), <u32>name.length); return h != 0 ? new PropertyString(h) : null; } }

// ---------- what the machine gives
const decoding: Array<HostPromise<DecodedImage>?> = new Array<HostPromise<DecodedImage>?>(), loading: Array<HostPromise<Image>?> = new Array<HostPromise<Image>?>();
export function decodedRoom(width: f64, height: f64): ArrayBuffer { const b = new ArrayBuffer(<i32>(width * height * 4)); return b; }
export function decodedDone(ticket: u32, width: f64, height: f64, b: ArrayBuffer): void { const p = decoding[<i32>ticket]!; decoding[<i32>ticket] = null; p.resolve(new DecodedImage(width, height, b)); }
export function decodedFailed(ticket: u32): void { const p = decoding[<i32>ticket]!; decoding[<i32>ticket] = null; p.reject("the picture could not be read"); }
export function loadedDone(ticket: u32, h: u32): void { const p = loading[<i32>ticket]!; loading[<i32>ticket] = null; if (h != 0) p.resolve(new Image(h)); else p.reject("the picture could not be read"); }
export class Context {
	constructor() {}
	shader(name: string): Shader? { const h = h_shader(at(name), <u32>name.length); return h != 0 ? new Shader(h) : null; }
	blob(name: string): Blob? { const h = h_blob(at(name), <u32>name.length); return h != 0 ? new Blob(new BlobAsset(h, name)) : null; }
	image(name: string): Image? { const h = h_image(at(name), <u32>name.length); return h != 0 ? new Image(h) : null; }
	font(name: string): Font? { const h = h_font(at(name), <u32>name.length, 0); return h != 0 ? new Font(h, name) : null; }
	audio(name: string): AudioSource? { return audioOf(h_audio(at(name), <u32>name.length), name); }
	canvas(d: SizeDesc? = null): Canvas { return new Canvas(d != null ? d.width : 1, d != null ? d.height : 1); }
	gpuCanvas(d: SizeDesc? = null): GPUCanvas { return new GPUCanvas(d != null ? d.width : 1, d != null ? d.height : 1); }
	features(): GPUFeatures? { return new GPUFeatures(); }
	featuresOrNull(): GPUFeatures? { return new GPUFeatures(); }
	viewModel(): ViewModel? { return new ViewModel(); }
	rootViewModel(): ViewModel? { return new ViewModel(); }
	markNeedsUpdate(): void {}
	loadImage(data: ArrayBuffer): HostPromise<Image> { const p = new HostPromise<Image>(); loading.push(p); h_image_load(changetype<usize>(data), <u32>data.byteLength, <u32>(loading.length - 1)); return p; }
	decodeImage(data: ArrayBuffer): HostPromise<DecodedImage> { const p = new HostPromise<DecodedImage>(); decoding.push(p); h_image_decode(changetype<usize>(data), <u32>data.byteLength, <u32>(decoding.length - 1)); return p; }
}

// ---------- events
export class PointerEvent {
	id: f64; position: Vector; previousPosition: Vector; type: string = ""; timeStamp: f64 = 0;
	constructor(id: f64, x: f64, y: f64) { this.id = id; this.position = new Vector(x, y); this.previousPosition = this.position; }
	hit(isTranslucent: bool = false): void { h_event_hit(isTranslucent ? 1 : 0); }
}
export class ScrollEvent {
	id: f64; position: Vector; delta: Vector; phase: string = "update"; precise: bool = false; timeStamp: f64 = 0;
	constructor(id: f64, x: f64, y: f64, dx: f64, dy: f64) { this.id = id; this.position = new Vector(x, y); this.delta = new Vector(dx, dy); }
	hit(): void { h_event_hit(0); }
}
export class KeyboardEvent {
	key: f64; phase: string; shift: bool; control: bool; alt: bool; meta: bool;
	constructor(key: f64, phase: i32, marks: i32) { this.key = key; this.phase = phase == 0 ? "down" : phase == 1 ? "repeat" : "up"; this.shift = (marks & 1) != 0; this.control = (marks & 2) != 0; this.alt = (marks & 4) != 0; this.meta = (marks & 8) != 0; }
	hit(isTranslucent: bool = false): void { h_event_hit(isTranslucent ? 1 : 0); }
}
// The buttons and axes of a gamepad in the standard order, written by the host before each event
export class Pad { axes: StaticArray<f64> = new StaticArray<f64>(8); buttons: StaticArray<f64> = new StaticArray<f64>(24); mask: u32 = 0; }
export const thePad: Pad = new Pad();
export class GamepadEvent {
	deviceId: f64; changeKind: string; changeIndex: f64; changeValue: f64;
	constructor(id: f64, kind: i32, index: f64, value: f64) { this.deviceId = id; this.changeKind = kind == 0 ? "button" : kind == 1 ? "axis" : "none"; this.changeIndex = index; this.changeValue = value; }
	get gamepadMapping(): f64 { return 1; }
	get mapping(): string { return "standard"; }
	get isStandardMapping(): bool { return true; }
	get hasStandardButtonIntent(): bool { return true; }
	get hasStandardAxisIntent(): bool { return true; }
	get buttonMask(): f64 { return <f64>thePad.mask; }
	get buttons(): Tab<f64> { const t = new Tab<f64>(); for (let k = 0; k < 17; k++) t.push(thePad.buttons[k]); return t; }
	get axes(): Tab<f64> { const t = new Tab<f64>(); for (let k = 0; k < 6; k++) t.push(thePad.axes[k]); return t; }
	buttonPressed(index: f64): bool { return index >= 1 && index <= 24 && this.on(<i32>index - 1); }
	buttonValue(index: f64): f64 { return index >= 1 && index <= 24 ? thePad.buttons[<i32>index - 1] : 0; }
	axis(index: f64): f64 { return index >= 1 && index <= 8 ? thePad.axes[<i32>index - 1] : 0; }
	@inline private on(k: i32): bool { return (thePad.mask >> <u32>k & 1) != 0; } // pressed is what the pad says, a trigger can be pressed at a small value
	get south(): bool { return this.on(0); }
	get east(): bool { return this.on(1); }
	get west(): bool { return this.on(2); }
	get north(): bool { return this.on(3); }
	get leftShoulder(): bool { return this.on(4); }
	get rightShoulder(): bool { return this.on(5); }
	get leftTriggerPressed(): bool { return this.on(6); }
	get rightTriggerPressed(): bool { return this.on(7); }
	get back(): bool { return this.on(8); }
	get forward(): bool { return this.on(9); }
	get start(): bool { return this.on(9); }
	get leftStickButton(): bool { return this.on(10); }
	get rightStickButton(): bool { return this.on(11); }
	get dpadUp(): bool { return this.on(12); }
	get dpadDown(): bool { return this.on(13); }
	get dpadLeft(): bool { return this.on(14); }
	get dpadRight(): bool { return this.on(15); }
	get leftStick(): Vector { return new Vector(thePad.axes[0], thePad.axes[1]); }
	get rightStick(): Vector { return new Vector(thePad.axes[2], thePad.axes[3]); }
	get leftTrigger(): f64 { return thePad.axes[4]; } // axes 5 and 6, the reader mirrors the buttons there
	get rightTrigger(): f64 { return thePad.axes[5]; }
}
