# Motion lints

Lints are tests that scan every timeline for the kinds of error eyes notice only as "something popped". They are cheap because directors are pure functions: no rendering, no simulator, milliseconds to run. Code in `examples/MotionLintTests.swift`.

## The track table

One table lists every track of every director, normal and calm, and every interesting input moment:

```swift
struct Track {
    var name: String, end: Double, from: Double, to: Double
    var limit: Double = 0.35          // largest part of its range it may cross in one 60 fps frame
    var f: (Double) -> Double
}
```

- Loop over `calm in [false, true]` so calm tracks are never forgotten.
- Loop over input moments a child can produce: `away in [20, 60, 150, 260, 6000]` (flick, tap, press, long press, hold), member `index in 0..<n`, every `(from, to)` pair of places.
- Tracks that return a struct get one row per field that moves.
- A new track without a row is a review finding. A director file whose tracks are not all in the table is not done.

## The lints

| Lint | What it checks | Limit used in the worked example |
|---|---|---|
| **Nothing jumps** | Sample at 1 ms; for every start `t`, `abs(f(t + 16.7) - f(t)) / range <= limit`. Also every sample is finite | 0.06 for camera, light, dusk, dissolve, fly-by, fade: anything that moves the whole screen or its light. 0.35 for everything else (the tuned press reached 33.6 %) |
| **Starts and ends on its value** | `f(0) == from` (to 1e-9) and `f(end) == to` (within 0.004) | Prevents a pop at the seam between two timelines or between an act and the idle |
| **Monotonic where it must be** | A camera never turns back during the long travel; passing scenery never reverses | Sampled each ms over the middle of the move |
| **Settled at a cut** | A spring cut off by a shortened timeline is within a tolerance of rest at the cut | less than 1.5 % off |
| **Cues in order and in range** | Every cue `0 <= ms <= total`, sorted; sound take index within the sound's takes; context rules ("no haptics at bedtime"; "water sounds only into the water place") | |
| **Lengths agree** | A world director's total equals the body act's length for the same event | to 0.01 ms |
| **Pinned tuned numbers** | Values judged good become exact tests: a cue list, a squash at a time, how long a prop stands | e.g. birth cue ms list; press squash 0.85 at 90 ms; a rosette fully open at 2839 ms and gone at 3240 |
| **Springs answer and settle** | A live spring stepped 180 x 1/60 s converges within 0.001; `step(3)` stays finite; every ease maps 0 to 0 and 1 to 1 | |
| **Calm stays put** | Sample the animator in calm through an act; the body's offset stays within a few units of the idle | Worked example measured on the rendered calm strip: centre moves less than 4 pt |

### Per-frame limits on bodies (from the motion judge)

For things measured in points rather than a 0...1 range, write the limit in points per frame at 60 fps and measure from the review tool or from the pose in a simulated-time test:

| What | Worked-example limit |
|---|---|
| Centre of a character during a journey | <= 3 pt per frame |
| Rotation of a character during a journey | <= 0.02 rad per frame |

Choose your own from what your judge accepts; write them in the design doc as numbered acceptance checks.

## Choosing a limit

- Start at 0.06 for whole-screen tracks and 0.35 for local ones.
- When a judged-good track fails a limit, look first: a real pop is common. Raise the limit for that one track only, with a comment saying who judged it and what the measured value is.
- Stepped styles (a `hold` ease for pixel-art frames) are exempt from the jump lint; add a lint that the steps fall on the intended frame grid instead.

## Pinning tuned numbers

Once a moment passes the motion judge, its numbers are spec:

```swift
@Test func thePressSquashesAsTuned() {
    let p = PressDirector.pose(90, away: .infinity)
    #expect(abs(p.sy - 0.85) < 1e-9 && abs(p.sx - 1.095) < 1e-9)
}
```

A later change that must alter a pinned number updates the test and the design doc table in the same commit, with the reason. Deleting a pinning test to make a change pass is not allowed.

## What lints cannot see

Lints prove continuity and agreement, not quality. They do not catch: a move that is smooth but too fast for a small child, a linear walk (it is continuous), sliding feet, a ghost of two copies of one body, a sound with no matching motion, two things fighting for attention. Those need frames: `motion-review-checklist.md` and `render-judge-fix-loop`.

## Running them

- The lint suite runs with the rest of the pure-module tests (`game-engine-architecture` owns the test layout). It needs no simulator and no GPU.
- Keep the 1 ms scan; it is fast for a few hundred tracks of a few seconds each. For a 14 s track, 14,000 samples is still trivial.
