# Determinism and hardening

Same inputs, same frames: that is what makes a failing test reproducible, a review shot comparable across rounds, and a saved creation regrow identically. Hardening is the other half: whatever arrives (a 3 s frame, a NaN, a damaged save, a missing file), the game shows something sensible and keeps running.

## Determinism

1. **One PRNG, yours.** `SeededRandom` (SplitMix64, in `examples/Samples.swift`): a few lines, identical on every platform and OS version. Never `SystemRandomNumberGenerator`, `Int.random(in:)` without `using:`, `shuffled()` or `randomElement()` in the model. `check_layers.sh` flags them in pure modules.
2. **Passed `inout`, never global.** Whoever needs randomness receives the generator. A global generator makes the result depend on call order across unrelated systems.
3. **Seeds come from identity.** Each entity has a seed (its "DNA"); each subsystem derives its own stream from it: `SeededRandom.stream(seed, .animator)`, `.stream(seed, .walker)`. The worked example used different multipliers per subsystem (`seed*77+5` for the animator, `seed*31+9` for the walker); hashing a subsystem tag in is the same idea, sturdier. Decorrelated streams stop a character's blinks from marching in step with its turns, and adding a new consumer does not shift the others.
4. **Deterministic retries.** When generated content can come out unusable (the worked example needed every character to have two eyes), retry by bumping the seed in a fixed sequence, not by drawing a fresh random seed.
5. **Store the recipe, not the result.** A saved character is its seed and parameters; it regrows on load. Test: encode, decode, regrow, and compare body bytes for equality. The same test pins generator changes: if it fails, old saves would change.
6. **Watch hidden nondeterminism:** Swift `Dictionary` and `Set` iteration order changes per process (hash seeding); sort before iterating anything that affects output. Parallel loops whose results are summed in completion order. Floating-point results that differ between debug and release (`-Ofast`-style flags): keep comparisons with a tolerance.
7. **Fixed seeds for review.** One seed per drawing in review shots regardless of size; tests that use imitated input name their seeds.
8. **Assets are reproducible.** `make assets` regenerates every image and sound from code; an acceptance check states that the output is byte for byte the same on the same machine (`code-made-art`).

## Hardening

Each guard below is one line where it lives and one test that provokes it.

| Threat | Guard | Where | Test |
|---|---|---|---|
| A long frame (debugger, decode, background) | Scene: `dt = min(gap, 1/15)`, a hitch slows the world. Animators: `dt` clamped to 0...0.1 and `isFinite` checked. Stiff springs stepped on a fixed sub-step (1/120 s) | Scene `update`, each animator | Step every animator with `dt = 3`; everything stays finite and settles |
| NaN or infinite positions | Touch points with non-finite coordinates are ignored at the door; `PlayArea.home` falls back to the safe-area centre for a non-finite position | Touch routing, `home(near:)` | Feed `.nan` and `.infinity` through the touch API |
| Runaway input | Caps: fingers (5), concurrent births (2), stroke length (1600 dabs), generated geometry (700 points), crowd size by area (4-8) | Pure rules | Imitated `fullScreen`, `mash`, `fiveFingers` |
| Runaway velocity | Clamp (the worked example clamped body velocity to +-400 pt/s) and clamp every pose output once at the end of `update` | Animator | `motion-and-character-life` lints |
| Missing resource | A missing image is a clear pixel; a missing sound or voice file is silence. Never a crash, never an alert to a child | Art store, audio owner | Delete a file in a test bundle; play on |
| Damaged saved data | Version tag, one check byte, per-record decode that skips a damaged record, duplicate ids healed | Core codec | Fuzz: 4000 iterations flipping 1-4 random bytes and truncating 30% of the time. Decode returns nil or a value that is then actually used (grown, shown) without crashing; the check byte rejects the vast majority (assert accepted < 200 of 4000). A store with one bad record keeps the others |
| A shader pool or buffer running dry | Fixed pools sized with slack, `assertionFailure` in debug if exhausted | Render layer | `shaders-and-rendering` |
| Platform calls that throw what the language cannot catch | A small shim in the throwing language plus a test that provokes it | The API's single owner | `crash-classes.md` |

## The worked example's numbers are tuning

The caps, the 1/15 s and 0.1 s clamps, the 48 pt palm radius and the 4000-iteration fuzz are what one game for about age 3 used. Keep the guards; choose your numbers and write them in the design doc's rules table.

## Anti-patterns

- `fatalError` or force-unwrap on anything loaded from disk.
- Clamping `dt` in one animator but not another; clamp once per consumer, test each.
- Replacing a NaN with zero: a character at the origin is a worse bug than one in the middle.
- Fuzzing only "valid but odd" data; flip real bytes and truncate.
- A random seed per test run "to find more bugs": use a fixed corpus, and a separate soak with logged seeds if you want exploration.
