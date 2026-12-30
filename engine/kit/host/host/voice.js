// The sound thread: a small Blood module of its own works out every sample. What the game wants to hear comes over as rows of numbers,
// the newest row counts. Nothing is allocated while it plays.
class BloodVoice extends AudioWorkletProcessor {
  constructor({ processorOptions: o }) {
    super(); this.name = o.name; let memory; this.live = true
    try {
      const env = { ubh_fault: (kind, a, b) => { throw Error(`Blood sound: ${kind} ${a} ${b}`) } }, code = new WebAssembly.Module(o.code); for (const i of WebAssembly.Module.imports(code)) env[i.name] ??= () => 0
      this.w = new WebAssembly.Instance(code, { env }).exports; this.w.__wasm_call_ctors?.(); this.g = this.w[o.name + '_new'](); this.w[o.name + '_sound_begin'](this.g, sampleRate, o.seed >>> 0); this.room = Number(this.w[o.name + '_sound_room'](this.g)); this.make = this.w[o.name + '_sound_make']; this.heard = this.w[o.name + '_sound_heard']
    } catch (e) { this.stop(e) }
    this.port.onmessage = ({ data }) => { if (data === 'end') this.live = false; else if (this.live) { new Float32Array(this.w.memory.buffer, this.room, data.length).set(data); this.heard(this.g) } }
  }
  stop(e) { this.live = false; this.port.postMessage(String(e?.message ?? e)) }
  process(_, [out]) {
    if (!this.live) return false
    try {
      const n = out[0].length, at = Number(this.make(this.g, n)) / 4; if (this.view?.buffer !== this.w.memory.buffer) this.view = new Float32Array(this.w.memory.buffer)
      const v = this.view, l = out[0], r = out[1] ?? out[0]; for (let i = 0, p = at; i < n; i++, p += 2) { l[i] = v[p]; r[i] = v[p + 1] }
    } catch (e) { this.stop(e); return false } return true
  }
}
registerProcessor('blood-voice', BloodVoice)
