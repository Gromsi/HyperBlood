// A simple player: the machine's own, one voice for each call
@external("host", "audio_length") declare function h_audio_length(h: u32): f64;
@external("host", "audio_play") declare function h_audio_play(h: u32, when: f64): u32;
@external("host", "audio_volume") declare function h_audio_volume(voice: u32, volume: f64): void;
@external("host", "audio_stop") declare function h_audio_stop(voice: u32, fade: f64): void;
@external("host", "audio_done") declare function h_audio_done(voice: u32): u32;
@external("host", "audio_clock") declare function h_audio_clock(k: u32): f64;
export class AudioSource { known: f64 = -1; constructor(public h: u32) {} get duration(): f64 { return this.length(); } length(): f64 { if (this.known < 0) this.known = h_audio_length(this.h); return this.known; } }
export class AudioSound {
	gone: bool = false; loud: f64 = 1;
	constructor(public h: u32) {}
	get volume(): f64 { return this.loud; }
	set volume(v: f64) { if (this.gone) return; this.loud = v; h_audio_volume(this.h, v); }
	stop(fadeFrames: f64 = 0): void { if (this.gone) return; this.gone = true; h_audio_stop(this.h, fadeFrames); }
	completed(): bool { return h_audio_done(this.h) != 0; }
	play(): void {}
	pause(): void {}
	resume(): void {}
	seek(seconds: f64): bool { return true; }
	seekFrame(frame: f64): bool { return true; }
	time(): f64 { return 0; }
	timeFrame(): f64 { return 0; }
}
export function Audio_play(s: AudioSource): AudioSound? { const v = h_audio_play(s.h, -1); return v != 0 ? new AudioSound(v) : null; }
export function Audio_playAtTime(s: AudioSource, seconds: f64): AudioSound? { const v = h_audio_play(s.h, seconds); return v != 0 ? new AudioSound(v) : null; }
export function Audio_time(): f64 { return h_audio_clock(0); }
export function Audio_sampleRate(): f64 { return h_audio_clock(1); }
export function audioOf(h: u32, name: string): AudioSource? { return h != 0 ? new AudioSource(h) : null; }
export function Audio_playInTime(s: AudioSource, seconds: f64): AudioSound? { return Audio_playAtTime(s, Audio_time() + seconds); }
export function Audio_playAtFrame(s: AudioSource, frame: f64): AudioSound? { return Audio_playAtTime(s, frame / Audio_sampleRate()); }
export function Audio_playInFrame(s: AudioSource, frame: f64): AudioSound? { return Audio_playAtTime(s, Audio_time() + frame / Audio_sampleRate()); }
export function Audio_timeFrame(): f64 { return Audio_time() * Audio_sampleRate(); }
