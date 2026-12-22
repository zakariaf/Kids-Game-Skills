# Crash and hang classes found, and their guards

None of the classes below was caught by unit tests in the worked example. They were found by integration on a simulator (one agent owning the whole tree, playing through both orientations on a phone and a tablet, watching console errors, shader failures, crashes and memory growth) and fixed with a guard plus a test or a scripted loop. Run that integration step for every game, and add to this list when you find a new class.

| Class | Symptom | Cause | Guard | Proof |
|---|---|---|---|---|
| **Render buffers growing mid-play** [SpriteKit] | Crash, twice, on the tablet simulator, only with an overlay open while rotating | SpriteKit keeps shader attributes in a buffer with a place per vertex of the frame and doubles it when a frame has more; if the GPU is still reading it, SpriteKit writes past its end. A debugger trace showed 109 buffer growths, all in the first seconds | On the first frame (nothing is being read) draw a hidden mesh with more vertices than any later frame, with every shader the game uses; create all shaders once and lend them from a fixed pool | A test plays the fullest frames (full book, everyone dancing, page turns, a rotation mid-turn) and asserts the warm mesh has at least twice the fullest frame's vertex places; another asserts every shader seen in play was warmed. A loop that crashed within 12 rotations then survived 30 rounds / 180 rotations. Details: `shaders-and-rendering` |
| **An exception the language cannot catch** [audio] | Crash, once | `AVAudioPlayerNode.play()` raises an Objective-C exception when the engine is not running (a call took the hardware, headphones pulled); Swift cannot catch it | A six-line Objective-C shim (`@try [player play] @catch return NO`) and a single owner of the audio engine; engine start retried once on configuration change | Tests: a player with no engine returns false instead of crashing; an engine subclass that refuses `start()` N times. Details: `sound-music-and-voice` |
| **Decode hang on the shared pool** [ImageIO, Swift concurrency] | After many tablet rotations the scenery sometimes never loaded; the empty page stayed forever | Overlapping image decodes took every thread of Swift's shared cooperative pool, which the HEVC decoder itself needed | Decode on the art store's own queue, three at a time; one task per key shared by every requester | A loop of 60 launches with 360 rotations, then 20 / 120 |
| **Rotation state bugs** | Bare page during decode, wrong-shape art, two stages visible, arrival twice, pick replayed, chosen scene unloaded | Many owners of layout state; transitions not designed for interruption | The rotation spec and one `resize` path | The 60-random-turn test and its siblings (`rotation.md`) |
| **Flaky tests from parallel runs** | `make test` failed at random | Simulated-time world tests run on the main actor while art loads in real time; in parallel they starve each other's background work | Serial runs (`--no-parallel`), release build, real-time ceilings on loading waits | A clean serial run, about 4.6 minutes in the worked example |
| **A bug only on the newest OS** | One screen showed empty pictures on the newer OS version only | Platform behaviour change | Test on the newest OS release, the version store reviewers use | A side-by-side run on two OS versions found it |
| **Silent shader failure** [SpriteKit] | A sprite drawn plain white or unshaded; no log | Compile errors in shader source are not reported | A probe test that renders every shader offscreen and compares against a deliberately broken one | `shaders-and-rendering` |
| **Damaged or odd saved data** | Potential crash on launch | Interrupted writes, old versions, duplicate ids | Versioned, checked, per-record codec; duplicates healed | Byte-flip fuzz (`determinism-and-hardening.md`) |
| **Runaway input** | Slow frames, memory growth | A child scribbling for minutes, mashing, five fingers | Caps in pure rules | Imitated input corpus (`imitated-input.md`) |

## Generalised lessons

1. **Pre-warm and bound worst-case GPU resources** in a still first frame; never create pipelines, shaders or buffers during play; assert counts in a test.
2. **Every platform call that can throw something your language cannot catch needs a shim and a test that provokes it.**
3. **Never run blocking platform work on the language's shared pool.** Give decoders and other blocking APIs their own bounded queue.
4. **Interruptions are normal:** rotation, backgrounding, audio route changes and system gestures arrive at any moment, including mid-transition. Design for them in the spec, then loop them.
5. **Integration is a separate gate with its own loops:** scripted N-launch, N-rotation loops on a simulator, then on a device. Keep the loop scripts; rerun them after any change to loading, rendering or audio.
6. **Test on the newest OS** as well as the one you develop on.

## Integration checklist (run before calling a build done)

- [ ] Assets regenerated, all tests pass serially, build has zero warnings.
- [ ] Every review shot rendered and opened (`render-judge-fix-loop`).
- [ ] Simulator: one phone and one tablet, both orientations; unit and UI tests; screenshots; console scanned for errors, shader failures and crashes; memory watched across scene changes.
- [ ] Scripted rotation loop (at least 30 rounds) with overlays open and during transitions.
- [ ] Scripted launch loop (at least 20 launches).
- [ ] Newest OS checked.
- [ ] Each acceptance check reported with true status: passed, failed, or not checked and why.
- [ ] Simulators and device sets created for the run are deleted afterwards (shared machines: `multi-agent-game-build`).
