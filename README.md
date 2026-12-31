# HyperBlood

**Worlds that look like a film and answer when you touch them, in the browser.** Grass bends where something drives through it, mud keeps the ruts, wheels throw what lies under them, and the sun comes through the trees in beams.

<a href="media/snow.mp4"><img src="media/snow.webp" width="49%" alt="A rally car in deep snow on a winter morning, a long plume of powder behind it"></a> <a href="media/mud.mp4"><img src="media/mud.webp" width="49%" alt="The car on a muddy forest road, water splashing out of the ruts"></a>
<a href="media/lake.mp4"><img src="media/lake.webp" width="49%" alt="A wet road along a lake in the evening rain, the car goes into the water"></a> <a href="media/meadow.mp4"><img src="media/meadow.webp" width="49%" alt="Dust and high grass on a track between a meadow and a wood"></a>

*Made with HyperBlood. Click a picture for the film. These demos are not part of the repository; a starting world of your own is.*

> **Status: 0.1, private, not published.** The [licence](LICENSE.md) is a draft and not in force yet.

## Where the Blood is

**You write HyBlood, HyperBlood turns it into Blood, and Blood turns that into the program the browser runs.**

| | | |
|---|---|---|
| 1 | Your world | short scripts in [HyBlood](docs/SCRIPTS.md), the script language of HyperBlood (`.hyb`), and drawing programs ([WGSL](https://www.w3.org/TR/WGSL/)) |
| 2 | HyperBlood's compiler | reads the scripts and writes a [Blood](https://github.com/anomalyco/blood) package, about 15,000 lines for the starting world |
| 3 | Blood | compiles it into one small WebAssembly module, 0.4 MB |

The floor underneath (memory, numbers, lists, text) is written in Blood by hand: [engine/kit/compiler/blood](engine/kit/compiler/blood). The rest is made anew at every build, so it is not stored here. GitHub does not know Blood yet, so its language bar leaves it out. HyBlood is new to it too and counts as TypeScript, the closest language it knows.

## What you need

| | |
|---|---|
| A Mac with Apple silicon | the only computer it was tried on so far |
| [Node](https://nodejs.org) 22 or newer | |
| Xcode from the App Store | opened once. Its compiler builds the web module |
| A linker for the web | `brew install lld` |
| About 250 MB | for [Blood](https://github.com/anomalyco/blood), the language underneath. The setup installs it into `~/.blood` |
| A browser with WebGPU | a current Chrome or Safari |

## Install

```bash
git clone https://github.com/Gromsi/HyperBlood.git
```
```bash
cd HyperBlood && ./hyperblood setup
```

`setup` installs the right version of Blood beside others you may have and ends with a list of what is there and what is missing. `./hyperblood doctor` shows that list again at any time. Step by step, with help for common trouble: [docs/INSTALL.md](docs/INSTALL.md).

## Your first world

```bash
./hyperblood new ../my-world
```
```bash
./hyperblood play ../my-world
```

Open the address it names. You stand on a track between a meadow and a wood: walk with the arrow keys, a finger or a controller. The first build takes under a minute.

<img src="media/first-world.jpg" alt="The starting world: a track, golden grass, an autumn wood">

Everything in `my-world` is yours to change. A good first try: in `src/main.hyb`, turn `s.sun(15, 62)` into `s.sun(6, 40)` and save. `play` builds it again; reload the page, and the sun stands low over the hills. [docs/WORLDS.md](docs/WORLDS.md) goes on from there.

## What is in it

| | |
|---|---|
| **Wind** | one field of air for everything: grass, leaves, dust and trees bend with the same gust |
| **Ground that remembers** | wheels and feet press soft ground, and what they press stays |
| **Water** | runs, makes waves, carries foam |
| **Flying pieces** | thousands of stones, crumbs of earth, snow, drops and dust, each with its own size, weight and way |
| **Trees and grass** | grown by rules, from single leaves near you to whole woods far away |
| **Light and film** | low sun, soft shadows, beams, a lens, movement blur, colour |
| **Calculated frames** | draws every second picture and works out the one between, for weaker devices. A setting, off by default |
| **AI first** | an MCP server and a command line: an agent makes a world, builds it, looks at it, plays it and measures it, all without a window. [How](docs/AI.md) |
| **A car** | the physics: springs, tyres, engine, gears. Bring your own model |

## Commands

```
./hyperblood doctor           is everything there?
./hyperblood setup            installs Blood
./hyperblood new <folder>     a new world
./hyperblood play <folder>    builds it, serves it, and builds again whenever you save
./hyperblood build <folder>   only builds
./hyperblood look <folder>    takes a picture without opening a window
./hyperblood press <folder>   presses keys and shows what happens: keys="W 2s, W+A 1s"
./hyperblood cost <folder>    how long one picture takes on this computer
./hyperblood mcp              the server for AI agents
```

## With an AI

```bash
claude mcp add hyperblood -- "$PWD/hyperblood" mcp
```

Then ask for a world. Codex, Cursor and others work the same way: [docs/AI.md](docs/AI.md).

## What it cannot do yet

- Building works on Macs only. What you build is a web page and should open on other computers with WebGPU too; that was not tested yet
- No measured numbers for phones and tablets
- No night, no editor, no sound pieces, no ready models of cars or people
- Still to come from our own workshop: moving buttons and characters from one file, a tool that lays roads, mud and snow from a list, a profiler

## Guides

[Install](docs/INSTALL.md) · [With an AI](docs/AI.md) · [Worlds](docs/WORLDS.md) · [Scripts](docs/SCRIPTS.md) · [Drawing programs](docs/PROGRAMS.md) · [Changes](CHANGELOG.md)

## Licence

HyperBlood is not open source. In short, and only in the [draft](LICENSE.md) so far: **free to use, also to earn money, until you have earned a certain amount with it; the engine itself may not be changed or passed on; what you make is yours.** Parts made by others stay under their own licences, see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
