# One owner per animated body

> Each moving thing has exactly one function that produces its transform each frame. Everything else expresses wishes (play an act, go to a seat, leave) or reads the result.

## The parts

| Part | Owns | Knows nothing about |
|---|---|---|
| **Animator** (pure struct, one per body) | The whole pose: offset, rotation, squash, bend, limbs, gaze, lids, mouth, joy, glow... Idle life, acts, springs, clamps | Seats, other bodies, nodes, the engine |
| **Roamer** (pure struct, one per body) | Position and velocity on the way to a goal; rest timer; leaving | Where seats are, poses |
| **Placement solver** (one for everybody) | Who sits where; owned by `game-engine-architecture` | Poses, timing |
| **Body** (scene-side class, one per body) | The node, the animator, the roamer, the last pose, optional event states (`birth`, `mix`, `flight`...), each with its own `ms` and `CueTrack`, and the wish queue | Other bodies |
| **Funnel** (`show(body, dt)`) | The only code that writes the node's transform, alpha and shadow | Decisions |

The animator never knows about seats; the roamer never knows about poses; the solver knows everybody. They cooperate through small published values (velocity in, `pace` out).

## The funnel

One function per frame per body, in this order:

1. Compute the velocity the animator should see (zero while the body is held still by an event).
2. `var p = body.anim.update(dt:velocity:...)`.
3. One named post-modification, if an event needs it (a ride offset during a journey, limbs folded while a flight swaps rigs).
4. `body.pose = p`, then set position, scale, alpha, shadow, and `node.apply(p)`.

Nothing else sets those node properties. A grep for writes to the node's `position` outside the funnel is a cheap review check.

## Frame order is part of the contract

Inside the scene's `update`, step each body in a fixed order, for example:

```
for each body: stepBirth, stepMix, stepGoodbye, stepFlight, stepPeek   (event states, cues)
               grant one queued wish if the body is free
for each body: walk (roamer), look (attention), show (funnel)
compute z-order for everybody
```

Write the order down in the design doc. When two streams of work touch the same frame, the order is what keeps them from undoing each other.

## Acts layered over the idle

The animator computes the idle pose first (breath, blink, gait, place-specific motion), then lets the current act add to it through a small frame struct:

```swift
var f = ActFrame(p: idlePose, sq: idleSquash, bend: lean, lids: blinkLids, plan: plan)
switch act { case .arrive: f.arrive(ms, calm: calm); case .dance: f.dance(t, style: s); ... }
```

- An act that carries the whole body (a birth, a dance) turns the idle's ambling and bobbing down with an `idle` factor (0 during the act, eased back at its end), but breath and blink stay.
- An act reports its own length: `static func length(of act: Act, calm: Bool) -> Float`.
- When the act's time passes its length, `act = .none` and the idle simply carries on: no "return to idle" animation is needed because the idle never stopped.

## Interrupting: take over from the last pose

When an act starts while another is still showing:

```swift
from = (act == .none || newAct == .arrive) ? nil : last   // `last` is the pose returned last frame
act = newAct; actTime = 0
```

then at the end of `update`:

```swift
if let from {
    let k = smooth(0, 0.18, actTime)                        // blend out over 0.18 s
    if k < 1 { p.takeOver(from: from, k) }                  // lerp every pose field from `from`
    let tipped = remainder(from.rotation, 2 * .pi)          // caught upside down in a loop?
    let upright = smooth(0, 0.18 + 0.25 * abs(tipped), actTime)
    p.rotation = lerp(tipped, p.rotation, upright)          // takes longer to come round
    if upright >= 1 { self.from = nil }
}
```

The blend takes 0.18 s for an ordinary hand-over and up to about 0.43 s when the body was turned right over. No pose field ever jumps.

## The same act again

Decide per act what a repeat request means, and write it down:

| Repeat of | Behaviour (worked example) |
|---|---|
| dance | Adds one hop to the running dance (`extraHop`, 0.42 s), same music |
| giggle | Kicks the squash spring's velocity (`+1.6`) |
| birth, recolour | Always begin anew (they carry state that must restart) |
| anything else | Ignored while running; the idle answer (below) still plays |

Restarting on every tap is the anti-pattern: a child tapping fast sees the first frame of the act forever.

## The smallest answer

Give the animator an `answer()` that cuts nothing short: a blink now and a small bob (calm: the blink only). The scene calls it for any touch that has no bigger meaning, so every touch is answered (`child-game-concept` owns that rule).

## Wishes: queued, not dropped

```swift
enum Wish { case dance, paint(Colour, at: Point) }
var wishes: [Wish] = []         // what the child asked for while it could not answer yet
var isFree: Bool { (birth?.ms ?? .infinity) >= 2000 && (mix?.ms ?? .infinity) >= 1900 && flight == nil }
```

- When a request arrives and the body is not free, append it. Cap repeats of idle wishes (the worked example kept at most 3 queued dances); never drop a wish that changes state (a new colour).
- Each frame, after the event states step, grant one wish if the body is free.
- Define `isFree` by what the child must see first (eyes open, last colour settled), not by "no event at all"; a body that is busy too long feels unresponsive.
- A wish can also be re-ordered on purpose: in the worked example a friend whose lesson would not be seen whole first hops to a better place, then the lesson wish is granted.

## Clamps and hardening, in one place

At the top of `update`:

```swift
let dt = dt.isFinite ? min(max(dt, 0), 0.1) : 0
let vel = velocity.isFinite ? clamp(velocity, -400, 400) : .zero
```

At the end of `update`, before the pose is returned, clamp every output (worked example ranges, in that game's units):

| Field | Clamp | Exception |
|---|---|---|
| squash (height factor) | 0.72...1.32, width = 1 / sqrt(height) so volume stays | none |
| rotation | +-0.6 rad | a named dance that loops all the way round |
| offset | a box around the rest point (-11.5...11.5, -15.5...35.5 units) | none |
| lids, mouth, joy, glow | 0...1 | none |
| look | -1...1 per axis | none |

The same input hardening goes on the roamer. A test steps the animator with `dt = 3`, `dt = .nan` and a velocity of `1e9` and expects finite, clamped output.

## z-order from one place

Compute every body's z each frame centrally (from y, nearer is lower on screen), spaced so a body's own layers (for example 3 below to 3 above its base) never interleave with a neighbour's: the worked example spaced bodies 9 apart. A body that must be in front for a moment (showing a lesson) is lifted by the same function, never by its own code.

## Symptoms that a body has two owners

- It drifts a few points per minute.
- It jumps for one frame when an event starts or ends.
- A fix to one event's motion breaks another event's.
- Its shadow and its body disagree about where it is.

Fix by moving the write into the funnel and turning the other writer into an input to the animator or a named post-modification.
