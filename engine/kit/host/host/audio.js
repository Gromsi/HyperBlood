// The engine's own copy of stage/audio.js, with a place for a sound thread (voice.js).
// MP3 layer III uses a two-bit sampling frequency index. Retaining the
// source rate keeps 24 kHz assets half the size on a 48 kHz output device.
// The browser still decodes, mixes and resamples every sound.
function mp3Rate(bytes){
  const b=new Uint8Array(bytes)
  let i=0
  if(b[0]===73&&b[1]===68&&b[2]===51){
    i=10+((b[6]<<21)|(b[7]<<14)|(b[8]<<7)|b[9])
    if(b[5]&16)i+=10
  }
  if(b[i]!==255||(b[i+1]&0xe6)!==0xe2)return
  const version=(b[i+1]>>3)&3,index=(b[i+2]>>2)&3
  if(version===1||index===3||i+3>=b.length)return
  return [44100,48000,32000][index]/(version===3?1:version===2?2:4)
}

// The imported mixer chooses the take, pitch, volume and time. A layer can
// join a running crossfade partway in. A short impact must keep its attack.
export function stageSound(files,read,onError=console.warn,{cacheBytes=128*1024*1024,clock=()=>performance.now()/1000,virtualOnly=false,patience=0}={}){
  // patience: a sound asked for so many seconds ago is still played, from its beginning. The first touch opens the output and fetches the file, its own sound would be lost otherwise
  const decoders=new Map(),cache=new Map(),missing=new Set(),layers=new Set()
  const waiting=new Set(),origin=clock()
  let ctx,master,resuming,warm=[],warming=false
  let duration={},unlocked=false,offset=0,virtual=0,joined=0
  let bytes=0,requested=0,decoded=0,hits=0,evicted=0,pending=0,started=0,active=0
  let failed=0,expired=0,cancelled=0,lastError
  function report(e){
    failed++
    lastError=e?.message??String(e)
    onError(e)
  }
  function audio(_,name){
    if(Object.hasOwn(files,name)&&files[name])return name
    if(!missing.has(name)){
      missing.add(name)
      report(Error('Missing audio asset: '+name))
    }
  }
  function trim(){
    // Never re-decode a buffer still playing. Inactive entries are oldest first.
    if(bytes>cacheBytes)for(const [url,e] of cache){
      if(e.users||!e.buffer)continue
      bytes-=e.size
      cache.delete(url)
      evicted++
      if(bytes<=cacheBytes)break
    }
  }
  function acquire(name){
    const url=files[name]
    const old=cache.get(url)
    if(old){
      hits++
      cache.delete(url)
      cache.set(url,old)
      return old
    }
    const e={users:0}
    cache.set(url,e)
    requested++;pending++
    e.loading=(async()=>{
      try{
        const data=await read(url)
        const rate=globalThis.OfflineAudioContext&&mp3Rate(data)
        let decoder=ctx
        if(rate&&(!ctx||rate!==ctx.sampleRate)){
          if(!decoders.has(rate)){
            try{decoders.set(rate,new OfflineAudioContext(2,1,rate))}
            catch{decoders.set(rate,null)} // device only supports its hardware rate
          }
          decoder=decoders.get(rate)??ctx
        }
        if(!decoder){cache.delete(url);return}
        const buffer=await decoder.decodeAudioData(data)
        decoded++
        e.size=buffer.length*buffer.numberOfChannels*4
        bytes+=e.size
        e.buffer=buffer
        trim()
        return buffer
      }catch(err){
        // Allow a later attempt after a transient fetch or codec failure.
        cache.delete(url)
        report(Error('Could not load audio '+name+' ('+url+'): '+(err?.message??err)))
      }finally{pending--}
    })()
    return e
  }
  function warmUp(){
    if(warming||!warm.length)return
    warming=true
    const next=async()=>{
      while(warm.length){
        const name=warm.shift()
        if(!cache.has(files[name]))await acquire(name).loading
      }
    }
    // Only after the mixer issues its first audible play. Keep bandwidth
    // available for the layers currently needed and the scene's own assets.
    const begin=()=>Promise.all([next(),next()]).finally(()=>{warming=false})
    if(globalThis.requestIdleCallback)requestIdleCallback(begin,{timeout:250})
    else setTimeout(begin,32)
  }
  function audible(name,when,level=0){
    const e=acquire(name)
    let src,gain,stopped=false,first=true,at
    active++;e.users++
    function release(){
      if(!stopped)active--
      stopped=true
      if(src){src.onended=null;src.disconnect();gain.disconnect();src=gain=undefined}
      e.users--
      trim()
    }
    function attach(buffer){
      if(stopped)return
      if(!buffer){release();return}
      const now=ctx.currentTime,late=Math.max(0,now-when)
      if(late>=buffer.duration+patience){expired++;release();return}
      at=Math.max(when,now)
      gain=ctx.createGain()
      gain.gain.value=level
      src=ctx.createBufferSource()
      src.buffer=buffer
      src.connect(gain)
      gain.connect(master)
      src.onended=release
      src.start(at,layers.has(name)?late:0)
      started++
    }
    function start(buffer){
      try{attach(buffer)}
      catch(error){release();report(error)}
    }
    if(e.buffer)start(e.buffer)
    else e.loading.then(start)
    warmUp()
    return {
      get volume(){return level},
      set volume(v){
        if(stopped)return
        level=Math.max(0,v)
        if(src){
          // First and pre-scheduled values have no previous level to smooth.
          if(first||at>ctx.currentTime)gain.gain.value=level
          else gain.gain.setTargetAtTime(level,ctx.currentTime,0.004)
        }
        first=false
      },
      stop(_,fade=0){
        if(stopped)return
        if(!src){cancelled++;release();return}
        stopped=true
        active--
        const now=ctx.currentTime
        if(at>now||fade<=0){src.stop(now);return}
        const end=now+fade/ctx.sampleRate
        const a=gain.gain
        if(a.cancelAndHoldAtTime)a.cancelAndHoldAtTime(now)
        else{const value=a.value;a.cancelScheduledValues(now);a.setValueAtTime(value,now)}
        a.linearRampToValueAtTime(0,end)
        src.stop(end)
      }
    }
  }
  // A direct link can start the game before the first user gesture. Keep
  // take selection, fades and scheduled crossfades running on a silent clock.
  // No AudioContext, network request or decode is needed to create a voice.
  function time(){
    if(!unlocked)return 1+clock()-origin
    return ctx.state==='running'?ctx.currentTime+offset:0
  }
  function prune(now){
    for(const item of waiting)if(item.end<=now-patience){
      waiting.delete(item)
      expired++
    }
  }
  function play(name,when){
    if(!audio(null,name))return
    const now=unlocked?ctx.currentTime+offset:time()
    if(when===undefined)when=now
    if(!Number.isFinite(when)){report(Error('Invalid sound time for '+name));return}
    if(unlocked)return audible(name,when-offset)
    prune(now)
    const seconds=duration[name]
    // If a caller has no length metadata, keep only its latest looping
    // take. The decoded clip will supply its actual end on activation.
    if(!seconds&&layers.has(name))for(const prior of waiting){
      if(prior.name===name&&prior.when<=now)waiting.delete(prior)
    }
    let voice,level=0
    const item={name,when,end:when+(seconds||(layers.has(name)?Infinity:0)),
      join(){voice=audible(name,when-offset,level)}}
    waiting.add(item)
    virtual++
    return {
      get volume(){return voice?.volume??level},
      set volume(v){
        if(voice)voice.volume=v
        else level=Math.max(0,v)
      },
      stop(_,fade=0){
        if(voice)voice.stop(voice,fade)
        else if(waiting.delete(item))cancelled++
      }
    }
  }
  function unlock(){
    if(unlocked||ctx.state!=='running')return
    const now=time()
    offset=now-ctx.currentTime
    unlocked=true
    ctx.removeEventListener('statechange',unlock)
    prune(now)
    for(const item of waiting){
      // Join a live layer at the correct sample. A past impact must never
      // sound again when the player finally touches the screen.
      if(!layers.has(item.name)&&item.when<=now-patience){expired++;continue}
      item.join()
      joined++
    }
    waiting.clear()
  }
  return {
    audio,
    Audio:{play,playAtTime:play,sampleRate:()=>ctx?.sampleRate??48000,time},
    // Classify from the source mixer's own metadata. No asset is fetched here.
    prepare({loop=[],preload=[],duration:seconds={}}){
      duration=seconds
      layers.clear()
      warm=preload.filter(name=>audio(null,name))
      for(const name of loop)layers.add(name)
    },
    start(){
      // A silent replay still needs clip durations, handles and its clock.
      // Never open an output device, even after user input or refocusing.
      if(virtualOnly)return
      try{
        if(!ctx){
          ctx=new AudioContext({latencyHint:'interactive'})
          master=ctx.createGain()
          master.connect(ctx.destination)
          ctx.addEventListener('statechange',unlock)
        }
        unlock()
        if((ctx.state==='suspended'||ctx.state==='interrupted')&&!resuming){
          resuming=ctx.resume().then(unlock).catch(report).finally(()=>{resuming=undefined})
        }
      }catch(e){report(e)}
    },
    // Sound that is worked out live, on a thread of its own. It waits until the player's first touch opens the output.
    // Gives back { send(row), end() }; row is copied, so the caller may use it again.
    thread(code,name,seed){
      let node,last,over=false
      const open=async()=>{
        if(virtualOnly||over)return
        while(!ctx){await new Promise(ok=>setTimeout(ok,120));if(over)return}
        await ctx.audioWorklet.addModule(new URL('./voice.js',import.meta.url))
        if(over)return
        node=new AudioWorkletNode(ctx,'blood-voice',{numberOfInputs:0,numberOfOutputs:1,outputChannelCount:[2],processorOptions:{code:await code,name,seed}})
        node.port.onmessage=e=>report(Error(e.data))
        node.onprocessorerror=()=>report(Error('The sound thread stopped'))
        node.connect(master)
        if(last)node.port.postMessage(last)
      }
      open().catch(report)
      return {
        send(row){last=row.slice();node?.port.postMessage(last)},
        end(){over=true;node?.port.postMessage('end');node?.disconnect();node=undefined},
        get last(){return last}
      }
    },
    suspend(){
      if(ctx?.state==='running')return ctx.suspend().catch(report)
      if(ctx?.state==='interrupted')return Promise.resolve()
    },
    status(){
      if(waiting.size)prune(time())
      return {requested,decoded,hits,evicted,bytes,pending,started,active,expired,cancelled,failed,
        virtual,joined,waiting:waiting.size,missing:missing.size,lastError,state:ctx?.state??'idle'}
    }
  }
}
