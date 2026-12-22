---
name: game-engine-architecture
description: "Structures a kids' game engine for testing: pure core, thin render layer, effects as data, layout from physical size, simulated-time play tests, imitated input, rotation, performance budgets, soak. Use when setting up, restructuring or testing game code. Not for shaders (shaders-and-rendering)."
license: MIT
---

# Game engine architecture

A children's game is played by someone who presses with a palm, scribbles for a minute, rotates the tablet mid-animation and never reads an error. The engine survives that only if every rule runs headless on a made-up clock, every outward effect is a recorded value, and every screen shape is proved by a test. Structure first; then the craft streams build on it in parallel without stepping on each other.

**Scope boundary.** This skill owns how the code is organised and proved: module layering and its grep check, the single effects sink, one owner per platform API, layout from physical size, the placement solver, the simulated-time harness, the imitated-input corpus, determinism and hardening, rotation, the mode machine, resource lifetimes, the frame budget and quality tiers, the soak, the crash classes and the empty-folder project template. How things move is `motion-and-character-life`; shader code, warm-up details, overdraw and texture memory measurement are `shaders-and-rendering`; the audio engine itself is `sound-music-and-voice`; offscreen review shots, strips and films are `render-judge-fix-loop`; the file contract that hands modules to parallel builders is `game-design-doc`; the touch-size and age-band numbers are `child-game-concept`. Business and infrastructure layers (payments, subscriptions, ads, accounts and login, online play, saving and syncing to disk or cloud, analytics, store release) are out of scope here; use your own skill for them. This skill only keeps the seams clean: a pure core that any save layer can plug into, a sink any telemetry layer can implement, a layout frame for any grown-ups' screen. Variety: architecture is look-neutral. The same layering carries cut paper, felt, pixel art, neon or clay; nothing here chooses a style, and Scribble Friends appears only as a worked example.

## Rules that must hold

1. **Layers point down only, and a grep proves it.** Pure core -> pure motion and layout -> render layer -> world scene -> app shell. Nothing below the app imports UI, audio, haptics or sensor frameworks; `scripts/check_layers.sh` runs before every test run.
   Why: tests and the review tool then run on a Mac with no simulator, in seconds, while other agents use the simulator.

2. **Rules that need a test live in a package, never in the app target.** The app target is wiring: view, real audio, haptics, sensors, files, lifecycle.
   Why: logic in the app target can only be tested through a simulator, so it is not tested.

3. **One owner per platform API.** Exactly one file converts raw touches, one owns motion sensors, one the audio engine, one haptics, one the file system. Everyone else receives plain values.
   Why: when a platform call fails or changes, there is one file to fix and one test to write; the checker's `@once` rule finds a second owner.

4. **The world talks outward only through one delegate, in values.** Sound cues, beds, voice lines, haptics, events and state snapshots are enums and structs sent through `WorldDelegate`. Tests and tools implement it by recording with timestamps.
   Why: the recording is the test oracle and the review film's `events.txt`; swapping the sink ports or mutes the game.

5. **Pure modules never read a clock or unseeded randomness.** Time is a parameter (`dt`, `ms`, `now`); a wall clock is an injected closure; randomness is a `SeededRandom` passed `inout`, one stream per subsystem.
   Why: simulated-time tests, reproducible failures, comparable review shots and creations that regrow identically from a seed all depend on it.

6. **Layout is a pure function of (size, safe area, points per cm).** Child targets have a physical floor (cm from `child-game-concept`, turned into one point value); size classes come from size only; touch frames and drawn frames are separate. A device matrix test (named screens x both orientations, plus every tablet window size) proves floor, safe area and no overlap.
   Why: a finger is the same size on every glass; device-name branches miss the next device and every resizable window.

7. **Crowds are placed by a pure solver with a cost function and shrink steps,** never by physics or overlap. Run it at births, departures, arrivals and turns; test it on a matrix of screen shapes.
   Why: a child must always see every face they made, on a phone on its side as on a big tablet.

8. **Play tests drive only the public input API on a simulated clock, serially.** The harness advances 1/60 s per frame, yields a little real time for background work, uses real-time ceilings where loading is involved, and runs in release with `--no-parallel`.
   Why: minutes of play run in seconds; parallel sim-time tests starve each other's background work and flake.

9. **An imitated-input corpus with fixed seeds** (ordinary marks plus nasty cases: off screen, under UI, still, palm, cancelled, five fingers, mashing, full-screen scribbling) feeds tests, review shots and the soak. Cases are added, never removed.
   Why: children do what the author did not imagine; a seeded corpus turns each discovery into a permanent regression.

10. **Harden every input once, where it enters.** Scene `dt = min(gap, 1/15)`; animator `dt` clamped and checked finite; non-finite touches ignored; caps on fingers, concurrent spawns, stroke length, crowd size; a missing resource is silence or a clear pixel; damaged saved bytes decode to nil or a safe value, proved by a byte-flip fuzz.
    Why: a hitch, a NaN, a cancelled touch or a half-written file must never reach a child as a crash or a jump.

11. **Rotation has a written spec and a random-turn test.** A turn lifts every finger, goes through the one `resize` path, rebuilds overlays at rest, never shows art made for the other shape, never shows a bare screen, and completes transitions exactly once. Sixty seeded turns at random sizes with invariants after every frame guard it.
    Why: in the worked example rotation was where most bugs lived, including a crash and a hang.

12. **Modes change through one `enter` function; the frame has one written update order.**
    Why: two overlays half-open, or a transition reset by a menu, are impossible when nothing else assigns the mode.

13. **Every loaded resource has an owner, a lifetime and a cap,** computed before it is spent, with live counts tests can assert after churn; blocking work (image decode) runs on its own bounded queue, never the shared pool.
    Why: kids' games are left running for an hour and rotated a hundred times; leaks and pool starvation appear only then.

14. **The performance budget is a written split table with slack,** caps in computable units (overdraw in screens, draw calls, nodes, texture MB), quality tiers chosen once at launch, a cut order agreed early, and device-only checks marked as such. Mac numbers are a lower bound, never quoted as device performance.
    Why: each stream owns a row; nobody spends the slack; nobody ships a number that was never measured.

## Workflow

1. **Scaffold from the empty folder** with `templates/Package.swift` (the game, Swift 6), `templates/ToolsPackage.swift` (copy to `Tools/Package.swift`: the Mac-only bake and review tools, Swift 5 mode for hand-shared buffers, reason in the file), `templates/project.yml` (XcodeGen; the project file is generated) and `templates/Makefile` (`gen`, `assets`, `check`, serial release `test`, `soak`, `frames`). Copy `scripts/check_layers.sh` into the project's `scripts/` and adjust its rules to your module names. Read `references/layering.md`.
2. **Define the shared vocabulary and the sink** from `templates/WorldDelegate.swift` before any parallel work: sound, bed, voice, haptic, event enums; the recording sink. See `references/effects-as-data.md`.
3. **Write layout and its matrix test first** (`examples/Layout.swift`, `examples/LayoutTests.swift`, `references/layout-from-physical-size.md`), with the target floor from the concept's rules table.
4. **Add the placement solver** if players put many things into one space (`examples/Seating.swift`, `references/placement-solver.md`).
5. **Build the harness and the corpus** (`examples/Player.swift`, `examples/Samples.swift`, `references/simulated-time-testing.md`, `references/imitated-input.md`). Every behaviour in the design doc's acceptance list gets a sentence-named test carrying its check number.
6. **Harden and make deterministic** (`references/determinism-and-hardening.md`): seeded streams, clamps, caps, missing-resource policy, codec fuzz.
7. **Write the rotation spec and its tests** (`references/rotation.md`).
8. **Write the budget table and the tiers** (`references/performance-budget.md`) before measuring; wire overdraw and counts into the scene so tests and the review tool read the same numbers (measurement method: `shaders-and-rendering`).
9. **Give resources lifetimes and add the soak** (`references/soak-and-lifetimes.md`); run `make soak` before each review round.
10. **Integrate on a simulator with loops** and go through `references/crash-classes.md`; record every new class there and as an acceptance check.

## Definition of done

- [ ] `make check` prints `RESULT: PASS`: no forbidden imports, pure modules read no clock or unseeded randomness, each platform API has one owner.
- [ ] No rule that needs a test lives in the app target.
- [ ] Every outward effect goes through `WorldDelegate`; a test asserts every sound file in the vocabulary exists.
- [ ] Layout is pure; the matrix test passes on all named screens in both orientations, with and without a top inset, and on every tablet window size.
- [ ] The placement solver (if any) passes its screen-shape matrix after spawning, scene changes and rotation.
- [ ] Play tests drive only the public input API on simulated time, run serially in release, and each names its acceptance check.
- [ ] Every corpus sample, several seeds, at two sizes, plays through and settles.
- [ ] Animators survive `dt = 3`; non-finite input is ignored; caps exist for every unbounded input; the codec fuzz passes.
- [ ] The rotation spec is written; the 60-random-turn test and the arrive-once test pass.
- [ ] Modes change only through `enter`; the update order is written above `update`.
- [ ] Every resource kind has an owner, a lifetime and a cap; live counts return to baseline after churn; a soak run is recorded.
- [ ] The budget table, tiers and cut order are in the design doc; device-only checks and Mac-only numbers are labelled honestly.
- [ ] Integration loops ran (rotations with overlays open, repeated launches, newest OS) and each acceptance check is reported as passed, failed, or not checked and why.

## Anti-patterns

- A scene that imports UIKit or AVFoundation "just for one call".
- Logic in view controllers or SwiftUI views because "it is only UI".
- Sounds played from node code (`run(.playSoundFileNamed(...))`) instead of through the sink.
- `Date()`, `CACurrentMediaTime()` or `Int.random` in a rule; a global random generator.
- `if idiom == .pad` in layout; targets sized as a fraction of the screen with no physical floor.
- Overlapping characters "fixed" with z-order; physics pushing them apart every frame.
- Waiting on animations with real sleeps; play tests in parallel; retrying flakes instead of fixing the cause.
- Hand-crafted test input only; seeds that change every run.
- Rotation tested once, at one size, with nothing in flight.
- Resources cached without an owner or a cap; decoding on the shared thread pool.
- Mac frame times quoted as device performance; tiers keyed on device model names; quality switched mid-play.
- Copying the worked example's module names, caps and thresholds into a different game instead of writing your own tables.
- Adding a business or infrastructure layer (purchases, accounts, cloud saves, analytics) inside the pure core or the scene; it belongs behind the seams, built with its own skill.

## Worked example: Scribble Friends (one example, not a template)

A SpriteKit painting toy for about age 3 on iPad and iPhone, Swift 6 with complete concurrency checking. Six package targets: a pure core (paint, bodies, the codec, `SeededRandom`), pure timelines and layout, a SpriteKit render layer, the world as one `SKScene`, imitated toddler input, and SwiftUI overlays; the app shell owned touches, audio, haptics and files. The world reached out only through a `WorldDelegate` that tests and the review tool recorded. Layout was proved on 28 screens plus every tablet window size with a 131 pt (2 cm) floor; a seating solver kept every face visible for up to six friends on five screen shapes. The `Player` harness ran the real scene at 60 simulated fps; the serial release test run took about 4.6 minutes. Integration on a simulator found a SpriteKit vertex-buffer crash during rotation with an overlay open, an uncatchable audio exception and an image-decode hang on the shared pool; each got a guard and a loop. It was free and offline: that was that game's choice, not a rule here. Its numbers are its tuning; write your own.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done, anti-patterns | Always first |
| `references/layering.md` | Module table, forbidden imports, rules for everyone, one owner per API, mode machine and update order, persistence seam, other engines | Setting up or restructuring modules |
| `references/effects-as-data.md` | The sink, vocabulary enums, pure gates, recording sink, missing files | Adding any sound, voice, haptic or event |
| `references/layout-from-physical-size.md` | Pure layout, pt per cm, physical floor, device matrix and window sweep, canonical review sizes | Any layout or touch-target work |
| `references/placement-solver.md` | Candidate spots, cost, best response, shrink steps, fallback, stroll, matrix test | Players add many things to one space |
| `references/simulated-time-testing.md` | Harness API, real background work under a fake clock, serial release runs, what to test, naming | Writing play tests |
| `references/imitated-input.md` | Corpus shape, human noise, nasty cases and what they caught, uses | Building or extending test input |
| `references/determinism-and-hardening.md` | Seeded streams, recipes not pixels, hidden nondeterminism, the hardening table, fuzzing | Randomness, saved data, robustness |
| `references/rotation.md` | Rotation spec questions, random-turn and arrive-once tests, integration loops | Supporting more than one orientation or resizable windows |
| `references/performance-budget.md` | Split CPU/GPU table, computable caps, tiers, cut order, device-only checks, honesty about Mac numbers | Planning or checking performance |
| `references/soak-and-lifetimes.md` | Lifetime table, live counts, headless soak loop, device soak gate | Loading resources; before review rounds |
| `references/crash-classes.md` | Crash and hang classes found, guards, proofs, integration checklist | Integration; after any crash |
| `templates/Package.swift` | Layered SwiftPM package (Swift 6) | Scaffolding |
| `templates/ToolsPackage.swift` | Mac-only `Tools/` package: ArtBake, SoundBake, Frames on the game package; language-mode choice explained | Scaffolding |
| `templates/project.yml` | XcodeGen spec for the app, unit and UI tests | Scaffolding |
| `templates/Makefile` | gen, assets, check, serial release test, soak, frames | Scaffolding |
| `templates/WorldDelegate.swift` | Vocabulary enums, the sink protocol, a recording sink with `events.txt` output | Before parallel work starts |
| `examples/Layout.swift` | `Box`, `PlayArea`, `DeviceScale`, a neutral pure layout | Writing layout |
| `examples/LayoutTests.swift` | Swift Testing device matrix and window sweep | Testing layout |
| `examples/Seating.swift` | Neutral placement solver | Placing crowds |
| `examples/Player.swift` | `PlayableScene` protocol, sim-time harness, sample playback, example tests | Writing play tests |
| `examples/Samples.swift` | `SeededRandom` with subsystem streams, `TouchSample`, the imitated-input corpus | Test input, determinism |
| `scripts/check_layers.sh` | Grep checker: forbidden imports per module, pure modules, single owners; `RESULT` line | Every `make test`; after adding a module or import |

## Related skills

- `motion-and-character-life`: timelines, cues as data, one owner per animated body; their `dt` hardening and lints follow the rules here.
- `shaders-and-rendering`: warm-up of shaders and buffer room, shader pools, overdraw and texture memory measurement inside this budget.
- `render-judge-fix-loop`: the offscreen review tool that renders the real scene at the canonical sizes, using the recording sink and the corpus.
- `game-design-doc`: the file contract, may-call table and numbered acceptance checks this architecture is built against.
- `sound-music-and-voice`: the app-side implementation of the sink for audio and haptics, and its robustness tests.
- `child-game-concept`: the physical target floor, finger limits and calm-variant policy that the layout and tests enforce.
- `multi-agent-game-build`: who builds which module in parallel, and shared-machine rules for simulators.
