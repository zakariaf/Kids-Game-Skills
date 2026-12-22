# Timelines and springs

Every move in the game is one of two kinds. Decide which before writing a line of code.

| | Scripted timeline | Live spring |
|---|---|---|
| What it is | A closed-form function of milliseconds: `track`, `ramp`, `springFrom`, `springKick` | State (`value`, `velocity`, `target`) stepped with `dt` |
| Use for | Scene events with a known shape: a birth, a camera journey, a page turn, a menu opening, an idle bob | Anything a finger pushes, drags or can interrupt: a squashed toy, a dragged character, gaze following a finger, a lean that follows velocity |
| Sampled at any ms | Yes: tests scan it, strips render it without playing | No: must be stepped from the start |
| Interruptible | By restarting it with a new start time or by blending (see `one-owner-per-body.md`) | Yes, change `target` any frame |
| Testing | Lint table (`motion-lints.md`) | Converges; survives a huge `dt`; finite |

Rule of thumb: if you can write the move as a table of beats, it is scripted. If its target can change because of the child, it is live.

## The ease set

Keep one small named set. Each key's ease describes the move that **arrives** at that key, so `Key(560, 0.74, .linear)` means "the segment ending at 560 ms is linear".

| Ease | Shape | Peak speed vs mean | Use for |
|---|---|---|---|
| `linear` | constant speed | 1x | Fades, colour blends, holds between springs. Never for a body's position. |
| `hold` | 0 until the end, then 1 | step | Stepped styles (pixel art, stop-motion feel) where a step is the look; exempt from the step lint |
| `inQuad` | slow start | 2x at end | A fall under gravity, the last part of a drop |
| `outQuad` | quick start | 2x at start | An answer that must start at once (a press going down) |
| `inOut` (cubic) | slow, fast, slow | **3x** at middle | Short body moves inside a beat. Not for camera or light: scenery whips across in a few frames |
| `smooth` (smoothstep) | slow, fast, slow | 1.5x | Light, camera, dusk, focus and any move that changes the whole screen, especially under 0.8 s |
| `outCubic` | quick start, long settle | 3x at start | Glances, a wall sliding up |
| `inCubic` | slow start, hard end | 3x at end | Rarely; a deliberate thump |
| `outExpo` | very quick start | high | Flashes, sparks |
| `outBack(s)` | overshoot then settle | | Pops and stand-ups; `s` 1.2-1.7 (1.7 is the classic amount) |
| `spring(r, d)` | step response of a damped spring | | Anything that should land with weight and ring a little |

Peak-speed numbers are maths, not taste: the derivative of the cubic in-out at its middle is 3, of smoothstep 1.5. In the worked example a cubic in-out camera made cloud banks cross the screen in about 0.12 s at the peak; the judge flagged it, and the review rule became "whole-screen tracks may cross at most 6 % of their range per 60 fps frame" (`motion-lints.md`).

## Springs as (response, damping)

A spring is named by two numbers with SwiftUI meaning:

- **response** (seconds): the period of the undamped oscillation. Smaller is snappier. `w = 2 pi / response`.
- **damping** (fraction): 1 is critically damped (no overshoot), 0.5 overshoots clearly and rings once or twice, below 0.3 wobbles.

Closed-form step response from 0 to 1 (underdamped):

```swift
let w = 2 * .pi / r, wd = w * sqrt(1 - z * z)
value = 1 - exp(-z * w * t) * (cos(wd * t) + z * w / wd * sin(wd * t))
```

Critically damped (`z >= 1`): `1 - exp(-w t) (1 + w t)`.

`springFrom(ms, at:, response:, damping:)` starts a spring at a moment and settles forever, so it needs no end time. `springKick(ms, response:, damping:)` is the ring-down after a knock: 0, a peak, back to 0 (`exp(-z w t) sin(wd t)`), for slosh, jiggle and wobble.

### Choosing a pair

| Feel | Response | Damping | Worked-example use (one game's tuning, not defaults) |
|---|---|---|---|
| Snappy limb pop | 0.34-0.36 | 0.45-0.52 | legs (0.34, 0.52), arms (0.36, 0.45) growing out at birth |
| Body landing settle | 0.36 | 0.40 | squash settling after a landing |
| Soft swell | 0.42-0.46 | 0.52 | body puffing up (0.46, 0.52), a rosette opening (0.42, 0.52), a figure rising on its stand |
| Release of a press | 0.40 | 0.36 | a pressed button or prop springing back, bouncy on purpose |
| Something standing up | 0.50-0.62 | 0.58-0.62 | sheets of scenery (0.50, 0.62), arches (0.62, 0.62) |
| A flight to the centre | 0.55 | 0.74 | the book flying from its toy, little overshoot |
| Slosh after a knock | 0.62 | 0.13 | `springKick`, many visible swings |
| Interactive default | 0.38 | 0.5 | `LiveSpring` |

Stagger groups of springs by a fixed offset (60, 90, 110 or 120 ms between members) instead of starting them together: the eye reads a wave, not a block.

### Ringing springs must be cut cleanly

An underdamped spring never quite reaches 1. When a timeline hands over to another one (an act ends, a short opening is cut at 0.9 s):

- fade the spring's contribution to its rest value over the last few hundred ms (`done = 1 - smooth(3500, 3900, ms)`), or
- assert in a test that what is left at the cut is below what anyone can see. The worked example's rule: less than 1.5 % off at the cut.

A spring inside `track` as the ease of a key keeps ringing until the next key starts, so motion never stops dead; it is cut by the next key, which is why the next key's value must be where the spring is about to settle.

## Live springs: step on a fixed sub-step

Integrate a live spring with semi-implicit Euler on a small fixed step, never once per frame with the raw frame time:

- `LiveSpring.step(dt)`: clamp `dt` to 0.05 s, split it into steps of at most 4 ms.
- An animator with many springs: keep a `leftover` accumulator and step every spring at exactly 1/120 s while `leftover >= h`. Frame rate changes (60, 120, a 100 ms hitch) then do not change the feel.
- Clamp `dt` to 0...0.1 s and check `isFinite` before anything else.

Tests (in `motion-lints.md`): a spring stepped 180 times at 1/60 s converges within 0.001; one `step(3)` (a 3 s frame) stays finite.

## Smoothing that is not a spring

For a body walking to a point, a first-order follow is enough and never overshoots:

```swift
velocity += (wish - velocity) * min(1, dt * 3.5)   // reaches the wished speed in roughly 0.3 s
```

and let the wish itself fall off near the goal (`wish *= smooth(0, size * 0.35, distanceLeft)`), so the body eases in instead of stopping dead.

## Units and clocks

- Pure timelines take milliseconds as `Double`. Animators take `dt` in seconds as `Float`. Convert at one boundary.
- Nothing in a timeline module reads a clock. The scene adds `dt` to each running event's own `ms` counter.
- When a timeline must share code with a lower module that cannot import it, duplicate the tiny `track` maths and test both against the same samples; do not add an upward dependency.
