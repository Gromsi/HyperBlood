# Worlds

A world is a folder of your own. `./hyperblood new my-world` makes one that you can walk through; everything in it is yours to change.

| File | What it is |
|---|---|
| `src/main.hyb` | the class `Game`: light, what happens, where the eye is, keys. **Begin here** |
| `src/world.hyb` | the land: heights, where the track runs, where grass and wood stand |
| `src/trees.hyb` | where trees stand |
| `src/rig.hyb` | an empty place for a thing of your own: a car, an animal, a house |
| `shaders/ground.wgsl`, `shaders/_land.wgsl` | how the ground looks, and its fine shape |
| `MODULES` | the scripts, in the order they are read. A script may only use what stands before it |
| `PROGRAMS` | the drawing programs, without `.wgsl` |
| `FILES` | the pictures it takes along, names without ending |
| `.build/` | what was built. Can be deleted at any time |

What a world does not have itself comes from the engine. **A file of the same name in your `src` or `shaders` wins**: that is the way to do something differently without changing the engine.

## Light

In the constructor of `Game`:

```ts
const s = this.stage; s.sun(15, 62); s.key = 0.30; s.contrast = 1.42;
```

| Field | Does | Good range |
|---|---|---|
| `s.sun(high, side)` | degrees above the ground, degrees from north to east. A sun ahead of you gives bright rims and long shadows | high 6 to 25 |
| `s.key` | how bright the middle of the picture is wanted | 0.17 dark, 0.30 day, 0.5 snow |
| `s.contrast`, `s.colour` | how strong the picture is | 1.3 to 1.65, 0.9 to 1.5 |
| `s.density` | mist | 0.0003 clear, 0.0016 hazy, 0.004 fog |
| `s.warmth`, `s.cool` | warm lights, cool shade | 0 to 0.05, 0.04 to 0.12 |
| `s.lens`, `s.focus` | blur of the lens, metres that are sharp | 0 to 0.03 |
| `s.shutter` | blur of movement | 0.15 to 0.5 |

Try values without a build where the script asks for them with `told`: `./hyperblood look my-world test="key=0.45;wind=14"`, or `?test=wind=14` at the end of the address while you play.

## The eye

`this.eye`: place `x, y, z`, direction `fx, fy, fz`, `angle` of view in degrees, `roll`. x runs east, y up, z south, so north is **-z**. Metres. Set `this.eye.cut = true` in the picture where the eye jumps, or the last picture smears into the new one.

## The land

It is 1024 x 1024 metres around 0,0. The stage asks `Land` in `world.hyb`, so keep every method:

| Method | Answer |
|---|---|
| `work()` | fills the heights row by row while the page shows the bar |
| `heightAt(x, z)` | height, from a net of 1 metre |
| `groundAt(x, z)` | that plus the fine shape. **The same formula stands in `shaders/_land.wgsl`**: change both, or things float |
| `about(x, z, to)` | metres from the track, height of the grass, open sky from 0 to 1, how dry the grass is |
| `openAt(x, z)` | open sky, 0 deep in the wood |

Heights: `rowOf`. The track: `trackX`, `trackTurn` (its slope; keep the two together), `trackY`. Trees: `wood.add(land, x, z, size, turn, tint, kind)` in `trees.hyb`.

## The order of a picture

`advance(dt)` moves the world: phases 0 to 3 load, phase 4 runs. `draw` sets the eye, then draws. `state(k)` gives numbers to the page and to tests: 0 has to be 1 when the world is ready, 1 is how much is done.

## Weaker devices

`?test=dots=0.67;between=1` at the end of the address draws fewer dots and calculates every second picture. Look at fine edges and flying drops before you decide for it.
