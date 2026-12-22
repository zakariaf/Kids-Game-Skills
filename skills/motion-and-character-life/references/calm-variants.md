# Calm variants (Reduce Motion)

The policy that every big moment has a calm version is owned by `child-game-concept` (accessibility). This file is how to make one well.

## What a calm variant is

A second, designed timeline for the same moment:

- **Same story, different carriers.** Light, colour, focus, the face and sound tell it. Positions, scale jumps, spins, shakes and camera travel do not.
- **Its own length and cues.** `calmTotal` is usually shorter (worked example: birth 3.9 s to 2.6 s, mix 3.0 s to 0.9 s, journey 2.6 s to a 1.0 s dissolve, opening 4.8 s to a 0.7 s fade). `calmCues` follow what is now shown: no landing thud where nothing lands.
- **Passed as a parameter.** `calm: Bool` on every director track and on the animator. Read the system setting once in the app shell and pass it down; never read it inside a pure function.

## What may still change in calm

| Allowed | Held still |
|---|---|
| Opacity, colour, light blend, glow | Position of bodies and camera |
| Focus (soft twins), dim | Rotation, spin, loops |
| Face: lids, pupils, mouth, joy, smile | Hops, bobs, trembles |
| A hint of the arms (worked example: limbs swing 30 % of the normal act) | Large squash (worked example: 15 % of the act's squash; a birth keeps its gentle puff) |
| Slow scale of a prop that does not travel (a disc that opens in place) | Scenery flying past |
| Cross-dissolve between places through one still tone | Parallax travel |

## How to build it

1. Start from the normal beat table. For each beat, ask: what does the child need to understand here, and which allowed carrier shows it?
2. Write the calm table with its own times. Keep the beats in the same order; merge or drop beats that existed only for motion (the pop, the landing).
3. Write `calmCues` from the calm table, not by filtering the normal list.
4. In the animator, after the act has been applied, restore the idle's position-bearing fields when `calm` is set:

   ```swift
   if calm {
       p.offset = still.offset; p.rotation = still.rotation; p.facing = still.facing
       sq = stillSq + (sq - stillSq) * (act == .arrive ? 1 : 0.15)
       for i in p.limbs.indices { p.limbs[i].swing = lerp(still.limbs[i].swing, p.limbs[i].swing, 0.3) }
   }
   ```

   The idle itself is quieter too (sway x0.4, half the walk hop) but it still breathes and blinks.
5. `answer()` in calm is the blink only.
6. Acts whose meaning is motion (a dance) get a calm form that keeps the joy: face, glow pulsing on the beat, a little arm motion.

## Checks

- Every calm track is in the lint table (`motion-lints.md`) with the same step limits as normal tracks; whole-screen tracks (dissolve, light, fade) use the 6 % limit.
- Calm cue lists are in order and inside `calmTotal`.
- A shot or strip of the calm moment exists, and a measurement says the body's centre moves less than a few points through it (worked example check: less than 4 pt over the calm birth strip).
- The body act's calm length equals the director's calm total, or the difference is deliberate and written down (in the worked example the calm colour change takes 0.9 s while the body's calm act runs 1.6 s).
- Calm is reviewed by the motion judge too; it is not "the boring version". A calm moment that reads as nothing happening is a finding.

## Anti-patterns

- `duration = 0` or skipping the moment: cues then stack on one frame, the lesson is lost and state that the animation set (a colour, a seat) may never be set.
- Scaling all motion by a factor: still motion, only smaller, and often more irritating.
- Calm tracks that are untested because "nothing moves".
- A calm variant that is longer than the normal one; calm should never make a child wait more.
