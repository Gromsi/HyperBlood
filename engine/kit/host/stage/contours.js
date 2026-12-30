// Optional outline rendering for desktop HUD text. The browser loads and
// validates the original font first. Only simple TrueType glyphs in plain
// Latin runs are handled here. Shaping, fallback fonts, marks, composites,
// CFF and unsupported variations keep the browser's normal text renderer.
export function fontContours(bytes){
  try{
    if(typeof DOMMatrix!=='function'||typeof Path2D!=='function'||!Path2D.prototype.addPath)return
    const d=new DataView(bytes)
    if(d.getUint32(0)!==0x10000)return
    const tables={}
    for(let i=0;i<d.getUint16(4);i++){
      const k=12+i*16
      const name=String.fromCharCode(...new Uint8Array(bytes,k,4))
      tables[name]=new DataView(bytes,d.getUint32(k+8),d.getUint32(k+12))
    }
    const {head,loca,cmap,glyf,maxp,fvar,avar,gvar}=tables
    if(!head||!loca||!cmap||!glyf||!maxp||!!fvar!==!!gvar)return
    const units=head.getUint16(18),count=maxp.getUint16(4),long=head.getInt16(50)
    if(units<16||units>16384)return
    let fmt
    for(let i=0;i<cmap.getUint16(2);i++){
      const k=4+i*8,platform=cmap.getUint16(k),encoding=cmap.getUint16(k+2),at=cmap.getUint32(k+4)
      if((platform===0||platform===3&&encoding===1)&&cmap.getUint16(at)===4){fmt=at;break}
    }
    if(!fmt)return
    const end=fmt+14,span=cmap.getUint16(fmt+6),start=end+span+2
    function id(c){
      for(let j=0;j<span;j+=2){
        if(c>cmap.getUint16(end+j))continue
        const lo=cmap.getUint16(start+j)
        if(c<lo)return 0
        const p=start+j+span*2,offset=cmap.getUint16(p)
        const base=offset?cmap.getUint16(p+offset+(c-lo)*2):c
        return base?(base+cmap.getInt16(start+j+span))&65535:0
      }
      return 0
    }
    const glyphs=new Map()
    function glyph(c,weight){
      const key=weight*128+c
      if(glyphs.has(key))return glyphs.get(key)
      const index=id(c)
      if(!index||index>=count)return
      const at=i=>long?loca.getUint32(4*i):loca.getUint16(2*i)*2
      let p=at(index)
      const limit=at(index+1)
      if(p===limit)return c===32?new Path2D():null
      const n=glyf.getInt16(p)
      if(n<=0||n>128)return
      p+=10
      const ends=[]
      for(let i=0;i<n;i++,p+=2)ends.push(glyf.getUint16(p))
      const len=ends[n-1]+1
      if(len>4096)return
      p+=2+glyf.getUint16(p)
      const flags=[]
      while(flags.length<len){
        const flag=glyf.getUint8(p++)
        let reps=flag&8?glyf.getUint8(p++):0
        do flags.push(flag);while(reps-->0)
      }
      function coordinates(short,same){
        let value=0
        return flags.map(f=>{
          if(f&short)value+=glyf.getUint8(p++)*(f&same?1:-1)
          else if(!(f&same)){value+=glyf.getInt16(p);p+=2}
          return value
        })
      }
      const x=coordinates(2,16),y=coordinates(4,32)
      if(flags.length!==len||p>limit||gvar&&!vary(index,weight,x,y))return
      const path=new Path2D()
      let a=0
      for(const b of ends){
        if(b<a||b>=len)return
        const on=i=>flags[i]&1
        const first=on(a)?a:on(b)?b:-1
        const sx=first<0?(x[a]+x[b])/2:x[first],sy=first<0?(y[a]+y[b])/2:y[first]
        path.moveTo(sx,sy)
        let last=-1
        for(let i=a+Number(first===a);i<=b-Number(first===b);i++){
          if(on(i)){
            if(last<0)path.lineTo(x[i],y[i])
            else path.quadraticCurveTo(x[last],y[last],x[i],y[i])
            last=-1
          }else{
            if(last>=0)path.quadraticCurveTo(x[last],y[last],(x[last]+x[i])/2,(y[last]+y[i])/2)
            last=i
          }
        }
        if(last>=0)path.quadraticCurveTo(x[last],y[last],sx,sy)
        path.closePath()
        a=b+1
      }
      if(glyphs.size<512)glyphs.set(key,path)
      return path
    }
    // Resolve a single weight axis and its optional non-linear mapping.
    function axis(w){
      const p=fvar.getUint16(4)
      if(fvar.getUint16(8)!==1||fvar.getUint32(p)!==0x77676874||gvar.getUint16(4)!==1)return
      const low=fvar.getInt32(p+4)/65536,def=fvar.getInt32(p+8)/65536,high=fvar.getInt32(p+12)/65536
      const v=w===def?0:Math.max(-1,Math.min(1,(w-def)/(w<def?def-low:high-def)))
      if(!avar)return v
      if(avar.getUint32(0)!==0x10000||avar.getUint16(6)!==1)return
      let prev=-1,mapped=-1
      for(let i=0;i<avar.getUint16(8);i++){
        const u=avar.getInt16(10+4*i)/16384,r=avar.getInt16(12+4*i)/16384
        if(u===v)return r
        if(u>v)return mapped+(r-mapped)*(v-prev)/(u-prev)
        prev=u;mapped=r
      }
    }
    // Dense gvar deltas. Sparse interpolation and composite glyphs defer
    // to the browser. Four phantom points follow the contour points.
    function vary(index,weight,x,y){
      const v=axis(weight)
      if(!Number.isFinite(v)||index>=gvar.getUint16(12))return false
      if(v===0)return true
      const loc=i=>gvar.getUint32(16)+(gvar.getUint16(14)&1?gvar.getUint32(20+i*4):gvar.getUint16(20+i*2)*2)
      let k=loc(index),end=loc(index+1)
      if(k===end)return true
      const n=gvar.getUint16(k)
      let p=k+gvar.getUint16(k+2)
      if(n&0x8000&&gvar.getUint8(p++)!==0)return false
      k+=4
      for(let i=0;i<(n&4095);i++){
        const limit=p+gvar.getUint16(k),tag=gvar.getUint16(k+2)
        if(limit>end||tag&0x2000)return false
        k+=4
        const peak=gvar.getInt16(tag&0x8000?k:gvar.getUint32(8)+2*(tag&4095))/16384
        if(tag&0x8000)k+=2
        let gain=peak===0?1:Math.min(1,v/peak)
        if(tag&0x4000){
          const start=gvar.getInt16(k)/16384,stop=gvar.getInt16(k+2)/16384
          k+=4
          gain=peak===v?1:v<=start||v>=stop?0:v<peak?(v-start)/(peak-start):(stop-v)/(stop-peak)
        }
        if(gain>0)for(const points of [x,y]){
          let j=0
          while(j<points.length+4){
            const f=gvar.getUint8(p++),n=(f&63)+1
            if(f&128)j+=n
            else for(let u=0;u<n;u++,j++){
              const delta=f&64?gvar.getInt16(p):gvar.getInt8(p)
              p+=f&64?2:1
              if(j<points.length)points[j]+=gain*delta
            }
          }
          if(j!==points.length+4||p>limit)return false
        }
        p=limit
      }
      return true
    }
    return (ctx,text,{font,size},x,y)=>{
      if(!text||text.length>96||/[^ -~]|ff|fi|fl/.test(text))return
      const path=new Path2D(),scale=size/units
      // Preserve the browser's kerning without rounding glyph baselines.
      try{
        for(let i=0;i<text.length;i++){
          if(text[i]===' ')continue
          const part=glyph(text.charCodeAt(i),font.weight)
          if(!part)return
          const at=i?ctx.measureText(text.slice(0,i+1)).width-ctx.measureText(text[i]).width:0
          path.addPath(part,new DOMMatrix([scale,0,0,-scale,x+at,y]))
        }
        return path
      }catch{return}
    }
  }catch{return}
}
