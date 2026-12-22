# The review harness

A small command-line tool that renders the real game offscreen, on its own clock, at the sizes of real devices, and writes named PNGs, contact-sheet strips, MP4 films, an event log per film and two text files of numbers. It is the thing judges look at. This page is the architecture; `shots-and-strips.md` is what to render with it.

The examples are SpriteKit on macOS because that is what the worked example used. The rules at the end of this page say what carries to other engines.

## 1. Where it lives

- A separate package next to the app (for example `Tools/`), with three executables in the worked example: an art bake tool, a sound bake tool and the review tool. None is shipped.
- It depends on the game's own modules (core, motion, world or scene, imitated input), so a shot is the real scene, the real art, the real shaders. Nothing in the tool re-implements a scene.
- It runs on the development Mac without a window and without a simulator. On macOS, SpriteKit and SwiftUI want an application object; create it and keep it out of sight:

```swift
NSApplication.shared.setActivationPolicy(.prohibited)   // never comes to the front
```

- A make target runs it with a default shot list, for example `make frames SHOTS="close opening_1500 meadow night" OUT=<folder>`.

## 2. Command line

```
tool [options] <name ...> <out folder>
names:    shots by name, checks by number, sequence:<film>, groups: all, checks
options:  --size <size name>     only this size; may be repeated
          --art <folder>         another art folder (compare two bakes)
          --fps 60|30|20|15      films only (must divide 60), default 30
```

- Unknown names fail before anything renders, with the usage text listing every shot, check and film. Lists are generated from the enums, so the usage cannot go stale.
- Failures are collected, printed at the end under `Failed:`, and the process exits with a non-zero code (2 in the worked example; 1 for bad usage). A workflow must be able to tell a failed review from a passed one without reading text.
- `--art` exists so a judge can render the same shot with two bakes and compare them; the default is the app's own art folder, never a copy.

## 3. The renderer (`examples/Studio.swift`)

- Wrap `SKRenderer(device:)` with a shared Metal device and command queue, and a `.bgra8Unorm` texture with usage `[.renderTarget, .shaderRead]` and `.shared` storage as the target.
- Match the app's renderer settings exactly. `ignoresSiblingOrder = true` in the app means `true` here; otherwise z-order differs and the judge reviews a different picture.
- `SKRenderer` leaves the scene's own background colour out. Use it, premultiplied, as the pass's clear colour.
- `update(t)` calls `renderer.update(atTime: t)`. Nothing else advances time.
- `shoot()` draws, commits, waits, reads back with `getBytes` (BGRA, premultiplied, top row first) and records GPU ms from `gpuEndTime - gpuStartTime`. Print `c.error` if the command buffer failed.
- `time()` draws once to upload everything, then returns the fastest of eight draws of the same frame. One draw includes uploads and is noise.
- `shoot(only:)` hides every node that is neither kept nor an ancestor of a kept node, clears the background to transparent, draws, and restores everything. The result is an isolated layer for measurement (see `Measure.swift`).
- Render a few warm frames (`for i in 0..<3 { update(t + i/60); shoot() }`) before a picture that a judge will see, so shaders and uploads have settled.

## 4. The session (`examples/Session.swift`)

A session is one run of the real game on the tool's clock.

- **Build the scene as the app does**: real art store at the decode scale for that screen, real quality tier (choose one fixed tier for the tool, stated in the report), real language, Reduce Motion on or off, a seeded starting state (for example a book of five creations made from the same input samples every time).
- **Preload or not, on purpose.** Most shots preload art so they show the settled moment. A "first launch" shot does not, so it shows what a child sees while art decodes.
- **Record effects through the game's sink.** The scene's delegate (sound, voice, haptic, music bed, place change, scene events) is replaced by a `Log` that stores each effect with the tool's time. Strips anchor on it; films write it out.
- **Time.** `step(pace:)` adds exactly 1/60 s, updates the renderer, records peak overdraw, then pumps the main run loop for `pace` real seconds so background work can finish: decoding, growing a character's body, anything the game hands to a queue. In the worked example's words, "growing a body takes real time while the clock here is made up". Default pace 0.003 s; around heavy moments 0.008-0.016 s; for a rotation strip about real time (1/60 s) so decoding takes as long as it would.
- **Waiting.** `wait("what", seconds) { log.time(of: cue, since: t) }` steps until the closure returns a time, or prints `waited N s for X, it did not come` and returns nil. Never loop on a condition without a limit.
- **Input** goes only through the public input API the app uses (`touchBegan(id:at:radius:time:)`, `touchMoved`, `touchEnded`), with the tool's time. Helpers: `tap`, `draw(ways:every:lift:)` for several fingers at once, gesture programs built from these.
- **Find targets through accessibility frames**, not coordinates: `scene.accessibilityItems()` returns each interactive thing with its frame. Scripts then work at every size, and the accessibility surface gets exercised for free.
- **Turn the device**: resize the scene to the other orientation, recompute layout, make a new `Studio` at the new pixel size.
- **No view, no snapshot.** If the game takes a snapshot of a node (for example to hold a picture during rotation), inject a closure that uses `studio.shoot(only: [node])` so the tool does what the view would.
- If the async work you wait for is `async`, a `finish { await ... }` helper that pumps the run loop until done lets the tool stay straight-line code; record its wall-clock ms as decode time.

## 5. Writing files

- PNGs are encoded on a background queue with a semaphore of about six slots (`Pictures.write`), and the tool calls `Pictures.wait()` before exit. Encoding is slower than rendering.
- Wrap each shot at each size in `autoreleasepool`: many full-size offscreen textures and images otherwise grow memory fast.
- File names: `<shot>_<size>.png`, strips `<shot>_<size>.png` and `<shot>_whole_<size>.png`, films `sequence_<name>_<size>.mp4` with frames in `sequence_<name>_<size>/frame_0000.png` (delete stale frames from earlier runs first).
- `checks.txt` and `timing.txt` are ledgers: each run replaces its own lines and keeps the others, sorted, so a partial run updates only what it touched. Formats are in `shots-and-strips.md`.

## 6. Devices

A device size is a record: name, pixel size, points-to-pixel scale, safe-area insets, and points per centimetre (for physical touch targets). The worked example used four:

| Name | Pixels | Scale | Safe area (pt) |
|---|---|---|---|
| tablet landscape | 2360 x 1640 | 2 | top 24, bottom 20 |
| tablet portrait | 1640 x 2360 | 2 | top 24, bottom 20 |
| phone portrait | 1206 x 2622 | 3 | top 62, bottom 34 |
| phone landscape | 2622 x 1206 | 3 | left 62, right 62, bottom 20 |

Take your own from the devices you support. Add the smallest supported phone if the layout is tight. Each size knows its `turned` twin for rotation strips.

## 7. Honest limits to write in the tool's banner and in reports

- GPU and decode times on a desktop are a lower bound only; never quote them as device performance.
- The tool can differ from the app (a view-level effect, a system overlay, a SwiftUI layer drawn by the app but not by the tool). Compare with real-app screenshots at every gate.
- Films need `ffmpeg` installed; the tool fails loudly if it is missing.
- On a heavily loaded machine the pump starves; raise `pace` or the tool shows work as unfinished that would be finished on a device.

## 8. Other engines

The pattern carries; the calls change. Guidance, not proven by a built game here:

| Need | SpriteKit (worked example) | Elsewhere |
|---|---|---|
| Offscreen render at exact time | `SKRenderer.update(atTime:)` + `render(withViewport:...)` into an `MTLTexture` | Godot 4: Movie Maker mode (`--write-movie` with `--fixed-fps`) or viewport texture capture from a scripted scene; Unity: a camera into a `RenderTexture` with `Time.captureDeltaTime`; web: a canvas driven by your own `now`, read with `toBlob` under a headless browser |
| Own the clock | the tool passes `t` | never read engine wall time inside game code; pass `dt` or `t` in |
| Isolated layer | hide all but kept nodes, transparent clear | render layer masks or a second camera with a culling mask |
| Event log | the game's effects delegate replaced by a recorder | the same: one sink for outward effects (owned by `game-engine-architecture`) |
| Film | raw BGRA frames piped to `ffmpeg` | identical |

If the engine cannot render offscreen at all, the fallback is a debug build that accepts a fixed-step clock and a scripted input file and writes frames; keep names, sizes, strips and ledgers the same.
