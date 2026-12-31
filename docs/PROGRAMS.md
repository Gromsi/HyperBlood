# Drawing programs (WGSL)

`//#include common` alone on a line brings in the shared numbers `F`, noise, light, shadows, your world's `_land.wgsl` and the wind. `//#include water`, `marks` and `sky` bring in others. A file `_name.wgsl` in your `shaders` wins over the engine's.

| Name | Gives |
|---|---|
| `F.eye.xyz`, `F.eye.w` | the eye, seconds |
| `F.sun.xyz`, `F.sun.w`, `F.sunCol.rgb` | towards the sun, its strength and colour |
| `F.vp`, `F.vpNow`, `F.vpWas` | for the place, and for this and the last picture without the tremble |
| `groundAt(p)`, `cellHeight(p)` | height of the ground, with and without the fine shape. `p` is x and z |
| `roadAt(p)` | what `Land.about` said |
| `sunAt(p, n, turn)` | sun at a place, 0 to 1, with soft shadows. `turn = ign(v.pos.xy)` |
| `hemi(n, open)`, `envAt(r, rough)` | light of the sky, mirror of the sky |
| `noise2(x, y)`, `rnd2(i, j)`, `smooth01(a, b, x)` | the same as in the scripts |
| `windAt(p, h)`, `bendAt(p)`, `swayAt(p)` | the wind |

Anything that stands in the world gives back `Out`: colour and movement. `moved(v.now, v.was)` works the movement out. A thing that moves by itself has to take its own last place for `was`, or it leaves smears.

## Rules

- **Depth runs backwards**: 1 is near, 0 is far. Pipelines compare with `"greater"`.
- Colours in pictures are not linear: `pow(c.rgb, vec3f(2.2))` before you calculate with light.
- `textureSample` and `dpdx` are not allowed inside an `if` that differs from dot to dot. Use `textureSampleLevel` there.
- `select(a, b, c)` always works out both sides. An expensive side belongs into an `if`.
- Group 0 is shared by all programs. Your own things go into group 1.
- Inside a long line never use `//`: the rest of the line would be gone. Write `/* */`.

## A new program

1. `shaders/<name>.wgsl`, first line `//#include common`.
2. `<name>` into `PROGRAMS`.
3. In a script a pipeline: `new Pipe(program("<name>"), "vs", "fs").group(...)...make()`. `engine/kit/src/solid.hyb` is the shortest example that draws things into the world and into the shadows.
