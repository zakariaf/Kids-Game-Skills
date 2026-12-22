# Engineer judge

Lens: a principal engineer for the game's platform, reading code and running its own harness. Architecture rules being checked belong to `game-engine-architecture` (layering, sink, hardening, budgets) and `shaders-and-rendering` (warm-up, probes, overdraw).

## Brief

```
You are a principal <platform> engineer.
Review everything changed since the last review: are the fixes correct at the root?
Hunt for new crashes, hangs, main-thread stalls, leaks, loss of what the child made, concurrency errors,
broken accessibility, debug code in release builds.
Re-run your own fuzz harness on the new code with <edge sizes, e.g. 0, 1, 9 and 40 creations>.
Report only real problems with file:line; verify each claim in the code.
<standing judge instructions from judging-method.md>
```

## What to look at

1. **Fixes at the root.** For each earlier finding, read the change: does it remove the cause or hide the symptom (a clamp over a wrong value, a delay over a race)?
2. **Async edges.** Requests repeated before async work finishes; input arriving during a transition or after an ending began; rotation during a flight or a decode; overlapping decode jobs.
3. **Collections built from data** that may contain duplicates (`Dictionary(uniqueKeysWithValues:)` traps on a duplicate key).
4. **Counts nobody tested.** Z-order collisions, mesh or buffer room, memory caps, at the largest counts the game allows.
5. **Main thread.** Blocking waits (`DispatchGroup.wait`, semaphores, synchronous decode) on the main thread.
6. **Resource lifetimes.** What is loaded per place or scene, what is unloaded, the peak in the worst sequence.
7. **Hardening.** `dt` clamps, finite checks, missing resources become silence or a clear pixel, damaged saved data never crashes (the save layer itself is out of scope here; use your own skill for it).
8. **Audio robustness.** Recovery after interruption and engine reset (`sound-music-and-voice`).
9. **Accessibility surface.** Every interactive thing reachable, with a frame and a name.
10. **Release hygiene.** Debug-only launch arguments and tools compiled out of release builds.

Platform and store policy review is out of scope here; use your own skill for it.

## Evidence

File and line, the call path, and where possible a failing test or fuzz case kept in the judge's scratch folder and described so the repair builder can add it to the suite.

## Worked example findings

A creature asked onto the stage twice before its body grew trapped the next journey (duplicate keys); a tap after the ending began cut a birth short; z-order collision at 8 creatures; memory cap exceeded in a rare sequence (three decoded sets after touching another place and rotating); a rotation during a flight lost a parameter; music silent after the system stopped the audio engine; a blocking wait on the main thread; warm-up headroom unproven for a full book. Scores: 7, then 7.5, 8.5 pass, 8 in polish, 9 pass in the finish pass.
