# Resource lifetimes and the headless soak

A kids' game is left running: handed over in a waiting room, played for forty minutes, rotated a hundred times, put to sleep and woken. Leaks and slow growth only show then. Give every loaded thing an explicit lifetime, count live things after churn, and run a soak.

## Explicit lifetimes

Write a table in the design doc. Worked example:

| Resource | Loaded when | Released when | Cap |
|---|---|---|---|
| Full-resolution scenery for a scene and shape | Scene chosen; `preload` returns when ready, `isReady` gates the camera | Another scene chosen (at most two scenes in full, only during a transition) | 110 MB per scene, 220 MB in transition |
| The other shape's scenery ("spare") | Scene complete and still for 1.5 s, if both shapes fit the cap | Scene changes | Within the same cap |
| Soft copies (quarter-resolution, pre-blurred) of every scene | Launch | Never | 15 MB total |
| Shader instances | Created once at launch, lent from a fixed pool | Never | Pool size fixed (6 + 2 in the worked example) |
| Character bodies | Generated off main on demand | Character leaves the screen | Crowd limit |

Rules:

- **One owner per resource kind** (an art store, a shader pool, the cast). It is the only code that loads or releases that kind.
- **Concurrent requests share one task:** the store keeps `loading: [Key: Task]`, so a second request for the same scene awaits the first instead of decoding twice.
- **Decoding has its own bounded queue** (three at a time in the worked example), never the language's shared thread pool (`crash-classes.md`).
- **Memory is computed before it is spent:** `bytes(scene, shape)` from the manifest, so a test and the spare logic can check the cap without decoding.
- **A shared object is lent, not copied, and its uniforms are reset by each borrower:** a lent shader keeps whatever uniforms the last borrower left.

## Counting live things

Expose a few counts from the scene (`liveCounts`: nodes, stages, characters, texture bytes, running tasks, pool loans). Tests assert them after churn:

- after 60 random turns: one stage, one shape's art in memory;
- after three transitions: at most two scenes in full at any time;
- after a crowd fills and empties: nodes back to the starting count;
- a 36-character book paged through, opened over a transition and a turn: overdraw never above the cap, sampled every frame.

The worked example had no dedicated long soak; these stress-by-sequence tests stood in for it, plus the integration loops on a simulator. A headless soak is the cheap next step, because the harness, the corpus and seeded randomness already exist.

## The headless soak loop

```swift
@MainActor @Suite(.serialized) struct Soak {
    @Test func tenMinutesOfPlayStayFlat() async {
        let minutes = Double(ProcessInfo.processInfo.environment["SOAK_MINUTES"] ?? "") ?? 2
        let p = Player(PlayExamples.scene())
        var rng = SeededRandom(2024)
        await p.settle()
        let start = p.scene.liveCounts
        var peak = start, step = 0
        while p.t - 100 < minutes * 60 {
            step += 1
            switch rng.next() % 10 {
            case 0: p.scene.resize(to: Bool.random(using: &rng) ? CGSize(width: 1180, height: 820) : CGSize(width: 820, height: 1180), safe: Insets(top: 24, bottom: 20))
            case 1: /* open and close an overlay, or travel to another scene, through the public API */ break
            default: await p.play(Sample.allCases[Int(rng.next() % UInt64(Sample.allCases.count))], seed: rng.next())
            }
            await p.run(Double(rng.next() % 120) / 60)
            for (k, v) in p.scene.liveCounts { peak[k] = max(peak[k] ?? 0, v) }
            if step % 50 == 0 { print("soak step \(step) t=\(Int(p.t - 100)) s counts \(p.scene.liveCounts.sorted { $0.key < $1.key })") }
        }
        await p.settle()
        let end = p.scene.liveCounts
        for (k, v) in start { #expect((end[k] ?? 0) <= v + (k == "characters" ? 8 : 0), "\(k): \(v) at start, \(end[k] ?? 0) at end, peak \(peak[k] ?? 0)") }
    }
}
```

- Seeded, so a failure replays exactly; print the seed and step on failure.
- Mixes the corpus, rotations and transitions: the churn that found real bugs.
- Asserts counts return to their starting level after settling (allowing what the game legitimately keeps, like characters within the crowd limit).
- Run it on demand (`make soak SOAK_MINUTES=30`), not in every test run; it is serial and slow by design.
- Pair it with a process-level check where possible (resident memory before and after via `task_info` on macOS), stated as a Mac lower bound.

## Device soak (manual gate)

Some leaks exist only on hardware (driver buffers, decoder caches). Before release candidates, run the game on the target device for 30-60 minutes of scripted or real play with Instruments (Allocations with generations marked after each transition, Leaks, the memory graph) and record the result in the design doc's status line. Say plainly that it is manual and when it was last done.

## Anti-patterns

- Caches without an owner or a cap ("keep it in case").
- Releasing art in `deinit` of a node and hoping the node goes away.
- A soak with real time and real randomness: a failure after 40 minutes that cannot be replayed.
- Measuring memory only at the end: record the peak and where it happened.
