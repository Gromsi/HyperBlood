# Install HyperBlood

It takes about ten minutes, most of it Xcode if you do not have it.

## 1. What has to be there first

1. **A Mac with Apple silicon.** Linux, Windows and Intel Macs were not tried.
2. **Node 22 or newer.** `node --version` tells which one you have. From https://nodejs.org or `brew install node`.
3. **Xcode**, from the App Store. Open it once, so that it finishes its own installation. The small "Command Line Tools" alone are not enough: HyperBlood looks for the compiler inside `/Applications/Xcode.app`.
4. **A linker for WebAssembly.** `brew install lld`. If you have Rust, its linker is found by itself.

## 2. HyperBlood itself

```bash
git clone https://github.com/Gromsi/HyperBlood.git
```
```bash
cd HyperBlood && ./hyperblood setup
```

`setup` loads [Blood](https://github.com/anomalyco/blood), the language HyperBlood is built on, from its makers' release and puts it into `~/.blood`. HyperBlood always uses the version named in `engine/toolchain/VERSION`. If you already have Blood, your own default stays as it is.

At the end you should see this, with `ok` in every line:

```
ok      Mac           Apple silicon
ok      Node          26.8.1
ok      Xcode         its clang can build for the web
ok      wasm-ld       LLD 22.1.8
ok      Blood 0.0.28  blood 0.0.28
ok      Chrome        found
```

Chrome is only needed for pictures, keys and measurements without a window (`look`, `press`, `cost` and [AI agents](AI.md)).

## 3. Try it

```bash
./hyperblood new ../my-world
```
```bash
./hyperblood play ../my-world
```

Open the address it names, usually http://127.0.0.1:18970/ (another number when that one is taken). `Ctrl+C` ends it.

## When something goes wrong

| You see | Do |
|---|---|
| `MISSING Xcode` though it is installed | open Xcode once and let it finish. It has to be called `Xcode.app` and lie in Applications |
| `MISSING wasm-ld` | `brew install lld`, then `./hyperblood doctor` |
| `HYPERBLOOD_WASM_LD` | set it to the full path of a `wasm-ld` of your own when none is found |
| `REFUSED` and names of functions | a script has a fault. The number behind the file name is the line |
| the page says it could not open | the browser has no WebGPU. Use a current Chrome or Safari |
| `Port ... is taken by another program` | leave `port=` out, then a free one is found |
| the picture is slow | make the window smaller or add `?dpr=1` to the address. Close other heavy programs |

## Taking it away again

Delete the folder `HyperBlood`, `~/Library/Caches/hyperblood` (finished parts of builds) and, if nothing else uses it, `~/.blood`.
