# HyBlood, the script language (.hyb)

Everything that happens in a world is written in HyBlood. HyperBlood translates it into [Blood](https://github.com/anomalyco/blood) at every build. Tell your editor to colour `.hyb` files as TypeScript: that fits best.

It looks like TypeScript and is not. Every script becomes part of one WebAssembly module. Types are fixed, and what is not in this list is refused with file and line.

| Works | Refused | Write instead |
|---|---|---|
| `for (let i = 0; i < n; i++)`, `while`, `switch`, `? :`, `??` | `for (const x of list)` | a counted loop |
| classes, `extends`, static methods, getters, default values, generics, functions in variables | interfaces, enums | a class; `const RED: i32 = 0;` |
| `Track?` for "maybe nothing", then `if (t != null)` or `t!` | `t?.x` | `t != null ? t.x : 0` |
| `StaticArray<f64>`, `Array<T>` with `push`, `[i]`, `length` | `map`, `sort`, `Map` | loops |
| `` `${n}` ``, `"a" + b`, `n.toString()`, `tonumber("2.5")` | destructuring, `{ a: 1 }` | a small class |
| `Math.sin cos atan2 sqrt floor min max abs exp pow PI` | `Math.hypot`, `Math.random`, `Date.now` | `Math.sqrt(x * x + y * y)`; `new Chance(7).next()`; the world's own time `this.t` |
| `throw new Error("...")` | `try` / `catch` | check before |

## Numbers

- `f64` for places, times and sizes, `i32` for counting. `let a = 1` is an `i32`, and `a = 2.5` then is a fault: write `let a: f64 = 1`.
- From one to the other by hand: `<f64>i`, `<i32>Math.floor(x)`. `7 / 2` with two `i32` is 3.
- `abs<f64>(x)`, `min<i32>(a, b)`, `max<i32>(a, b)`.

## Ready to use

`clamp01(x)`, `smooth01(a, b, x)` (0 at a, 1 at b, soft between), `mix(a, b, t)`, `noise2(x, y)` (-1 to 1), `fbm2(x, y, octaves)`, `rnd2(i, j)` (0 to 1, always the same for the same place), `new Chance(seed)` with `next()` and `range(a, b)`.

Use `rnd2` and `Chance` with a fixed seed: then a world looks the same every time, and pictures can be compared.

## Habits that keep it fast

- Make nothing new in every picture: no `new` in `advance` or `draw`, keep arrays as fields.
- Work in proportion to what is near, not to everything in the world.
- Send data to the graphics card only when it changed.

## Reading faults

`1  Game.look: main:36: ...` means the method `look` of `Game`, file `main`, line 36. Mend the first fault; the others often come from it.
