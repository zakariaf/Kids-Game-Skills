# Layering: pure core, thin render layer, one way out

The engine is split so that every rule a test needs runs without a screen, a simulator, a sound card or a clock. That is what lets agents build in parallel, lets a review tool render the real game offscreen, and lets a 60-turn rotation test run in seconds.

## The layers (template names; rename to your game)

| Module | Holds | May import | Never imports |
|---|---|---|---|
| `GameCore` | The model: rules, geometry (`Vec2`, `Box`, `PlayArea`), touch classification, the placement solver's maths, spawn limits, session clock logic, the save codec, `SeededRandom` | Swift, simd, CoreGraphics value types | Any UI, render, audio, haptics or sensor framework; any other game module |
| `GameMotion` | Timelines (directors), easing and springs, cues as data, layout, small pure rules (voice gate, voice queue) | `GameCore` | Same as above, plus render and world modules |
| `GameRender` | Nodes and shaders that SHOW what the core computes | `GameCore`, the render framework (SpriteKit) | UIKit/SwiftUI, audio, haptics, sensors, `GameWorld` |
| `GameWorld` | The scene: owns nodes, steps the model, applies computed poses, routes touches, holds the mode machine | `GameCore`, `GameMotion`, `GameRender`, the render framework | UIKit/SwiftUI, audio, haptics, sensors |
| `GameSamples` | Imitated input for tests and tools | `GameCore` | Render, world; never linked by the app |
| `Overlays` | SwiftUI screens outside play | `GameMotion`, `GameCore` | `GameWorld` |
| `App` | The shell: view, real audio, haptics, sensors, file system, lifecycle; implements `WorldDelegate` | everything | (nothing below imports it) |

Arrows point down only: `App -> GameWorld -> GameRender / GameMotion -> GameCore`. A cycle or an upward import is a build error in SwiftPM; a forbidden *framework* import is not, so a grep enforces it (`scripts/check_layers.sh`, run by `make check` before every test run). In the worked example the design doc made this an acceptance item: "World, ToyMotion, ScribbleKit, ScribbleCore import none of UIKit, SwiftUI, AVFoundation, CoreHaptics, CoreMotion". The checker passes on that game's real sources.

Why the world module may not import UIKit: the review tool and `swift test` run on macOS. If the scene needs UIKit, the tests need a simulator, run ten times slower and cannot run while another agent is using the simulator.

## Rules for everyone (put these in the design doc's file contract)

1. **Rules that need a test live in a package, never in the app target.** The app target is wiring only.
2. **One owner per platform API.** Exactly one file touches each of: raw touches (the view that converts `UITouch` into `touchBegan(id:at:radius:time:)`), motion sensors, the audio engine, haptics, the file system. Everybody else receives plain values. `check_layers.sh` has an `@once` rule for this (tests are exempt; they may poke the owner to test it).
   Why: when the audio engine throws, or a sensor needs permission, or the file layout changes, there is one file to fix and one test to write.
3. **Units are fixed at one boundary.** Inside the world: points, origin bottom-left, y up. The view converts once. The core uses `SIMD2<Float>`; CGPoint conversion happens in the world layer only.
4. **The world talks outward only through `WorldDelegate`.** See `effects-as-data.md`.
5. **Shared vocabulary is defined once** (sound names, voice lines, haptics, scene names, languages) in one file every stream imports. It is the interface between parallel builders.
6. **Pure modules never read a clock or unseeded randomness.** Time comes in as a parameter (`update(dt:)`, `pose(ms:away:)`, `shouldWake(asleepSince:now:)`); a wall clock, if needed, is an injected closure (`wall: () -> Date`) set by the app and replaced by tests. `check_layers.sh` has a `@pure` rule that greps for `Date()`, `Date.now`, `CACurrentMediaTime`, `ContinuousClock.now`, `.random(` without `using:` and similar.
7. **The render layer makes no decisions.** It owns nodes, applies a computed pose, forwards time. If a node property is set from two places, one of them is a bug (see `motion-and-character-life` for one owner per body).

## A "may call" table turns architecture into something checkable

For each file in the design doc's file contract: `File | Responsibility | Public surface (real signatures) | May call | Called by`. Builders working in parallel read it instead of each other's code; a reviewer checks imports and calls against it. Format and examples: `game-design-doc`.

## The scene: one mode machine, one update order

- **Modes change through one function.** `enter(_ mode)` returns if already there, lifts fingers when an overlay takes the screen, tears down every other mode's nodes, resets per-mode timers. No other code assigns `mode`. Why: two overlays half-open at once, or a journey that never ends because an overlay reset its state, were the class of bug this prevents.
- **One explicit order per frame,** written as a comment above `update`: input tick (resting fingers, long presses) -> cue tracks -> clocks -> opening and ending sequences -> world (scenery, travel) -> cast (bodies) -> layout-dependent props. Order inside one frame is part of the contract; tests depend on it.
- **The caller passes time.** `update(currentTime)` computes `dt = min(gap, 1/15)` so a hitch slows the world instead of making it jump, and a test can drive exactly 60 frames per simulated second.
- **Lifecycle hooks are explicit:** `enterBackground()` lifts every finger; `resize(to:safe:)` is the only layout entry point (see `rotation.md`).

## Persistence seam

A pure core makes saving easy for whoever builds it: the core exposes a value (`snapshot`) and a codec (`encode() -> [UInt8]`, `decode(_:) -> Model?`) with a version tag and a check byte, and the world reports changes through `WorldDelegate.stateChanged`. Store the recipe (seed, parameters), not pixels: in the worked example a saved character was a few bytes of "DNA" regrown identically on load, which a round-trip test proves byte for byte. Hardening of the decoder (fuzzing with damaged bytes) is in `determinism-and-hardening.md`.

Where the bytes go (a file, a database, iCloud, a server, sync between devices, accounts) is the save layer. It is out of scope here; use your own skill for it. This skill only guarantees the seam: the core can produce and accept the bytes, and never crashes on bad ones.

## Other engines

The split is not SpriteKit specific:

| Engine | Pure core | Render/world | Enforcement |
|---|---|---|---|
| SpriteKit / SceneKit / Metal | SwiftPM targets without SpriteKit | `SKScene` subclass in its own target | `check_layers.sh` |
| Godot | Plain C# class library or GDScript classes that extend `RefCounted`, not `Node` | Scenes and nodes | A grep that pure folders never reference `Node`, `Input`, `Time` |
| Unity | Assembly definition with "No Engine References" | MonoBehaviours in another asmdef | The asmdef setting itself |
| Web (canvas/WebGL) | A package with no DOM or `window` access, tested in Node | Render package | An ESLint `no-restricted-globals` / import rule |

## Anti-patterns

- A "utilities" module imported by everything that quietly imports UIKit.
- `#if canImport(UIKit)` inside the core to sneak a platform call in.
- Touch handling spread across the view, the scene and individual nodes (`isUserInteractionEnabled` on sprites). Route every touch through one ordered list in the scene (overlay first, then palm rules, then characters, then tools, then the canvas).
- Passing the scene or a node into the core "just to read its size". Pass the size.
- Reading `Date()` inside a rule because "it is only for the session timer". Inject it.
