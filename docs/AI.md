# Working with an AI

HyperBlood was made to be used by AI agents: worlds are short text files, and an agent can build them, look at them and play them without a window. There are two ways in, and both do the same.

| | For |
|---|---|
| **MCP server**: `hyperblood mcp` | Claude, Codex, Cursor and every other program that speaks the Model Context Protocol. The agent sees the pictures at once |
| **Command line**: `./hyperblood help` | agents with a shell, scripts, and you |

## Connect it (for you)

First follow [INSTALL.md](INSTALL.md) until `./hyperblood doctor` says that everything is there. Google Chrome has to be installed: the agent's pictures come from it. Then, with the full path to your copy:

**Claude Code**

```bash
claude mcp add hyperblood -- /full/path/to/HyperBlood/hyperblood mcp
```

**Codex**

```bash
codex mcp add hyperblood -- /full/path/to/HyperBlood/hyperblood mcp
```

**Others** take a block like this in their settings:

```json
{ "mcpServers": { "hyperblood": { "command": "/full/path/to/HyperBlood/hyperblood", "args": ["mcp"] } } }
```

If you open the HyperBlood folder itself in Claude Code, it finds the server by itself (`.mcp.json`) and asks whether it may use it.

Then ask for something: *"Make a new world with HyperBlood in ~/worlds/evening and make it evening."* The agent needs its own way to change files; the server only makes, builds, shows and measures.

If the program says that the server does not start: it probably does not find Node. Give the full path to it: command `/opt/homebrew/bin/node` (what `which node` says), arguments `/full/path/to/HyperBlood/engine/agent/mcp.mjs`.

## The tools

| Tool | Does | On the command line |
|---|---|---|
| `scene_info` | is everything installed; what is in a world | `doctor` |
| `scene_new` | a new world | `new` |
| `scene_build` | builds, tells faults with file and line | `build` |
| `scene_look` | a picture at a second of the world's time | `look` |
| `scene_play` | presses keys: a picture and the numbers after every step | `press` |
| `scene_cost` | how long one picture takes on this computer | `cost` |
| `scene_open` | an address where a person can play | `play` |
| `guide_read` | these guides | `docs/` |

A world is given as a folder, best with its full path. No tool deletes anything, and a new world is only made where nothing is. Everything stays on your computer: the server opens no door to the internet, and its pages answer only on 127.0.0.1.

An answer comes after 45 seconds at the latest. If the work is not done by then, the tool says so; asked again with the same words, it waits for the same work.

## How to work (for the agent)

1. **Look first.** `scene_info` with the folder: files, words to try, numbers.
2. **Take the picture before.** One second, for example `at=3`, with `test="still=1"` in the starting world so that nobody walks. Every later picture is taken the same way. The same second shows the same picture again (to the eye, not to the last bit), so what you see differ is your change.
3. **Change one thing**, with your own file tools. Read `scripts` before you write more than a line of `.hyb`: it looks like TypeScript and is not.
4. **Build, look, judge like a stranger.** Name the one ugliest thing in the picture. If your change cannot be seen at the size of a phone, take it back.
5. **Prove it.** `scene_play`: do the numbers change when a key is pressed? `scene_cost`: did a picture get much dearer?
6. **Give the person the address** from `scene_open`, and say what is not good yet.

Quick wins, in this order:

- **Light first.** `s.sun(high, side)` in `src/main.hyb`: a low sun from the side or from ahead makes long shadows and bright rims. `s.sun(6, 40)` is an evening.
- **Try values without a build** where a script asks for them: `test="key=0.45;wind=14"`. When one is right, write it into the script. A word nobody asks for changes nothing; the tools tell you.
- **Depth.** Something near and dark, the main thing in the middle, haze behind.
- **One ground, two files.** The height of the ground stands in `src/world.hyb` (what feet feel) and in `shaders/_land.wgsl` (what one sees). Change both, or things float.
- **Do not change `engine/`.** A file of the same name in your world's `src` or `shaders` wins over the engine's.
