# Imitated input: a corpus of plausible, nasty players

Build an adversarial but plausible player early, give it fixed seeds, and it becomes a regression corpus that every engine test, every review shot and every soak run can use. Example: `examples/Samples.swift`.

## Why

A small child does not play the way a developer taps. They press with three fingers and a palm, drag across the buttons, hold still for seconds, start off the screen, scribble for half a minute, and get interrupted by the system. Unit tests written by hand cover what the author imagined; a corpus covers what children do.

## Shape

A module (`GameSamples`) that depends only on the core and is linked by tests and the review tool, never by the app.

```swift
public enum Sample: String, CaseIterable, Sendable {
    case dot, tap, wiggle, line, slash, circle, spiral, zigzag, loops, star   // ordinary marks
    case twoFingers, threeDots, fiveFingers                                  // several fingers
    case fullScreen, offScreen, underUI, still, palm, cancelled, mash        // the nasty ones
    public func tracks(_ rng: inout SeededRandom, screen: Box) -> [[TouchSample]]
}
```

- `tracks` returns one array per finger: positions in points (y up), a time per sample, and a contact radius.
- **Human noise is part of every track:** per-sample tremble (about 0.2% of the short side), slow drift sinusoids, random centre, scale (12-30% of the short side) and tilt, uneven speed. Each seed is a different child.
- **Sizes come from the screen,** so the same sample works on a phone and a tablet.
- **Cases are named by what they are,** so a failure says "spiral seed 7 on phone wide".

Adapt the ordinary cases to your core verb: drawing games need strokes; a stacking game needs drags and drops with overshoot; a music game needs taps in and out of rhythm and chords; a sorting game needs drags to the wrong bin and drops between bins. Keep the nasty cases in every game.

## The nasty cases and what they found

| Case | What it is | What it catches |
|---|---|---|
| `fullScreen` | One finger wandering over the whole screen for 25 s (1500 samples) | Unbounded growth: stroke caps (the worked example capped a stroke at 1600 dabs and a body at 700 points), memory, slow frames |
| `offScreen` | Starts and ends outside the screen | Clamping, characters born half off screen |
| `underUI` | Drawn across the tool row | Touch routing order, things born under buttons |
| `still` | Down and not moving for 1.5 s | Resting-hand and long-press rules |
| `palm` | Contact radius 60 pt | Palm rejection (the worked example: a contact over 48 pt waits until it travels two brush radii) |
| `cancelled` | The system takes the touch mid-stroke | Cancel must end exactly like a lift; nothing half-made is left |
| `fiveFingers`, `threeDots` | Many fingers at once | Finger limits (the worked example: 5 painting, the 6th ignored), interleaving |
| `mash` | Twenty taps in two seconds in one spot | Rate limits (at most 2 births at once), sound spam, queue overflow |

Add a case every time a review, a crash or a child finds a new kind of input. Never remove one.

## Using the corpus

- **Engine robustness:** every sample x three seeds x two sizes plays through the harness, settles, and emits only known sounds (`examples/Player.swift`, `everySampleSettles`).
- **Generated content checks:** the worked example grew 96 characters from generated scribbles for a `crowd` review shot (every one had eyes, a mouth and at least two limbs, none cut by an edge or a tool) and 312 for a performance test of the body generator.
- **Filling state for other tests:** a book of 36 distinct characters for the placement and rotation tests came from samples with fixed seeds.
- **Soak:** random samples in a loop for simulated minutes (`soak-and-lifetimes.md`).
- **Review films:** scripted play for motion review uses the same gestures, with a visible ring drawn at each finger so the judge sees what the "child" did (`render-judge-fix-loop`).

## Fixed seeds, fixed results

A review shot uses one fixed seed per drawing regardless of screen size, so shots compare across sizes and runs. A failing seed becomes a named regression test (`@Test func spiralSeed7NoLongerCutsTheEdge`). See `determinism-and-hardening.md`.

## Anti-patterns

- Perfect circles and straight lines as test input: they hide every edge case.
- `Int.random` in the sample generator: a failure cannot be reproduced.
- Imitated input that calls internal methods instead of the public touch API.
- Linking the samples module into the app "for a demo mode".
