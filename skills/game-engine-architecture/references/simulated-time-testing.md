# Simulated-time play tests

The central harness: a `Player` that drives the real scene through its public input API on a made-up clock, and records everything the scene sends outward. Tests read like a child playing ("forty taps stay calm", "a friend asked for twice comes once") and run minutes of play in seconds. Example: `examples/Player.swift`.

## What makes it possible

| Requirement | How |
|---|---|
| The scene takes time from its caller | `update(currentTime)`; inside, `dt = min(gap, 1/15)`. The harness calls it with `t += 1/60`. |
| Input carries its own time | `touchBegan(id:at:radius:time:)`, `touchMoved(id:to:time:)`; rest and long-press rules use that time, not a clock. |
| Pure modules take time as a parameter | `layering.md`, rule 6. |
| Wall-clock rules are injected | A session timer reads `wall()`, a closure the app sets to `Date.init` and the test sets to whatever it likes. |
| Outward effects are recorded | The harness is (or holds) the `WorldDelegate`; see `effects-as-data.md`. |

## The harness API

```swift
await p.run(2.5)                       // 150 frames of simulated time
await p.until(20) { !scene.isBusy }    // simulated seconds limit: for things the game decides
await p.wait("art to load") { ready }  // REAL-time ceiling (90 s): for things that load
await p.settle()                       // run a moment, then until nothing is busy (40 s limit)
let id = p.down(pt); await p.run(0.3); p.up(id)
await p.tap(pt); await p.stroke(points, over: 0.5)
await p.play(.zigzag, seed: 7)         // an imitated-input sample, all fingers interleaved
```

Find targets through the layout (`scene.layout.toolHits[1].center`) or accessibility frames, never hard-coded coordinates, so the same test runs at every screen size.

## Real background work under a fake clock

Some work takes real time while the clock is simulated: decoding art, growing a character's body off the main thread. Two rules from the worked example:

1. **Yield.** `run` gives away 1 ms of real time every 6 simulated frames (`Task.sleep(for: .milliseconds(1))`) so background results can land. Pass `yields: false` when a test must prove that nothing finishes loading (for example, "a turn with no real time passing shows the page and nothing else").
2. **Use real-time ceilings where loading is involved.** "Sheets load in real time, which the clock of a scene runs far ahead of on a busy Mac; so the limit is real time too." A `wait` polls `run(0.1)` until done or 90 real seconds, then prints "waited 90 s for X, it did not come" and returns false. A missing event becomes a visible failure, never a hang.

## Run them serially, in release

```make
test:
	cd Packages/Game && swift test -c release -Xswiftc -enable-testing --no-parallel
```

- **Release**, because a debug build is too slow to simulate a busy scene at 60 fps.
- **`-enable-testing`**, so `@testable import GameWorld` works in release.
- **`--no-parallel`** (and `.serialized` suites): world tests all run on the main actor in simulated time while art and bodies arrive in real time; side by side they starve each other's background work and fail at random. In the worked example the full serial run took about 4.6 minutes; the parallel run was unreliable.

## What to test this way

Behaviour that involves the scene, many frames and the recorded log. From the worked example:

- Five simultaneous fingers paint; a sixth does not, even on another tool.
- Cancelling or rotating mid-stroke gives the same result as lifting.
- A new touch during any animation (birth, mix, journey) is accepted: nothing blocks touch.
- Forty taps in ten seconds on empty paper: at most two births at once (max across frames), the "hush" sound plays only when hush rises from zero.
- A thing asked for twice comes once; a pick is not repeated after a turn; arriving fires the arrival event exactly once.
- After a turn, everybody's middle is on the new screen.

Keep pure rules out of the scene tests: finger classification, the session clock, voice gate and queue, the save codec, the placement maths each have plain unit tests with no scene.

## Naming and traceability

- Test names are sentences: `fortyTapsStayCalm`, `aTurnOnTheWayStillArrivesOnce`, `nobodyStandsInARosette`.
- Each test's doc comment carries the design doc's acceptance-check number (`/// C-12.`), and every acceptance check names its test, a number, or a review shot (`game-design-doc`).
- Parameterise over calm (Reduce Motion) and normal: `@Test(arguments: [false, true])`. Calm is a whole second behaviour set and needs its own runs.
- Failure messages carry the state: mode, scene, sizes, what is loaded. "3 turns: journey in meadow, page 1, sheets of the lagoon [], size 820x1180" is debuggable from a log.

## Device-level UI tests are a separate, smaller layer

UI tests on a simulator or device (launch, every scene in both orientations, screenshots) catch what the harness cannot: the real view, real rotation, real decode. Keep them few and give them debug-only launch arguments (skip the opening, choose a scene, seed demo content) that use a separate defaults suite so tests never touch real data. Integration on a simulator found crash classes no unit test found (`crash-classes.md`).

## Anti-patterns

- `Thread.sleep` or `XCTestExpectation` with wall-clock timeouts to wait for an animation.
- Tests that call private scene methods to "skip ahead" instead of driving input and time.
- Running sim-time tests in parallel on a loaded machine, then retrying flakes.
- One giant test that plays everything: when it fails, nobody knows what broke. One behaviour per test, sharing the harness.
- Asserting on node positions where a recorded event or a model value says the same thing more robustly.
