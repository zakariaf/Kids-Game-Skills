# Places and scenes spec (A5)

A place is where play happens: a scene, a level, a room, a screen of the world. Each one is a composition with its own life, not a recolour of another. This file gives the form for writing them down; `art-direction` decides how each looks.

## The table

One column per place, these rows. Every row is filled for every place; an empty cell is a design gap.

| Row | What to write | Why it is a row |
|---|---|---|
| Scenery | The layers back to front, named as the bake and the manifest will name them | The art stream bakes exactly this list |
| Characters | How the same character adapts here (legs, fins, wings; boots, floats; a different gait) | One character that changes with the place is the cheapest way to make places feel different and keeps the child's creation recognisable |
| Ground | Where characters stand or float, and what their shadow does (cast, far and soft, a halo) | Placement and shadows break first when this is vague |
| Light | Key direction and colour, fill, bounce, extras; the same numbers the baked art used | Live characters must belong to baked scenery |
| Alive without touch | Every ambient motion with its period or speed: "turns once per 120 s", "drifts 6 pt/s", "sways plus or minus 2 degrees", "breathes plus or minus 4 % over 6 s" | A place with no motion reads as a still picture; periods let a judge verify it in a film and keep it calm |
| Reacts | What in the scenery answers play (nods near a dance, scatters and regroups, swings when bumped) | Play that changes the world feels like play in a world |
| Sound bed | The bed name from A6, plus any filter (for example a low-pass on effects under water) | Each place has its own sound |
| Idle or dance | Place-specific acts | Same reason as Characters |
| Times of day | Which exist here and that each is its own composition (A3 palette row per time) | "Night is its own picture, not a blue day" |

## Rules

1. **Every place has ambient motion with numbers.** Periods, speeds and amplitudes, not "gently sways". Keep amplitudes small and periods long for ages 3-5: the world breathes; the child's actions are the fast things.
2. **Periods do not line up.** Pick periods that are not simple multiples of each other (14 s, 90 s, 120 s rather than 10, 20, 40), so the scene never visibly loops in step. Guidance; the worked example's periods happened to follow it.
3. **One plane does not move.** The plane where characters stand stays fixed under parallax and tilt, so nothing slides away from a finger.
4. **Each place adapts the character, not replaces it.** The same input or creation must be recognisably itself in every place (make this a shot check: same seed in every place shot).
5. **A new place or time is a new composition.** Light source position, what glows, where the eye goes. Recolouring an existing place is the cheapest path and the one judges catch first.
6. **Something is alive while loading.** Transitions wait for decoded art; the thing the child picked keeps breathing until the camera can move. Write the wait into the transition's beat table.
7. **Touch keeps working during transitions.** State what each touch target does during a transition (paints, squashes with its sound, stays inert for a stated time but still swings).
8. **Write what is loaded when.** For example: "only two places are ever loaded in full; low-resolution soft copies of all places stay in memory." This ties A5 to the memory budget in A7.

## Transitions

Each transition is a beat table (ms | beat | camera | characters | light | sound, haptic) with a total. Include: anticipation (a lift or crouch before travel), the travel curve, when light blends from one rig to the other, staggered character offsets (who goes first so nobody overlaps), the arrival (overshoot and settle), and the calm variant (a dissolve of about 1 s, for example). If a transition is a camera move rather than a scroll, say what makes it one (near layers pass faster and grow).

## Neutral example (not a template)

A three-ink linocut harbour game, ages 3-5, where the child loads shapes onto boats. Values are illustrative.

| | Quay | Open sea | Lighthouse night |
|---|---|---|---|
| Scenery | Paper sky, far hills, warehouses, cranes, quay edge, near rope coil | Sky band, two swell bands, far island, near spray | Dark sky band, lighthouse, rocks, two swell bands |
| Characters | Boats sit at moorings, bob 3 pt over 4.2 s | Boats ride the swell, pitch plus or minus 4 degrees | Boats carry a lamp; hull lit from the beam |
| Ground | Water line; soft reflection, no cast shadow | Water line; spray on landing | Water line; lamp pool on the water |
| Light | Low sun from the left, cream key, cool fill | High sun, white key, sea bounce | Beam sweep every 11 s, cool moon fill |
| Alive without touch | Crane swings once per 47 s; gulls cross every 23 s; flags flutter 1.3 s cycle | Swell bands slide 4 pt/s and 7 pt/s; far island never moves | Beam turns once per 11 s; stars twinkle at random, at most 3 at once |
| Reacts | Gulls lift when a boat sails | Spray when a full boat lands | Beam pauses on a boat that is tapped |
| Sound bed | `bed_quay` | `bed_sea`, effects lightly low-passed | `bed_night` |
| Idle | Rope creak sway | Bow dip | Lamp flicker |

## Worked example excerpt (Scribble Friends: a worked example, one example only)

Its places table had the same rows. One cell, to show the level of detail: "Alive without touch (meadow): sun turns once per 120 s; sails once per 14 s; balloon drifts 6 pt/s; clouds 3 pt/s; two butterflies, behind the characters and gone at night." Its transition between places was a 2.6 s camera move with characters leaping at 0, 110 and 230 ms offsets and the light blending between 760 and 1300 ms; the destination was decoded off the main thread from the moment the finger landed, and the picked arch kept breathing until it was ready. Its look (cut paper) and its places (meadow, lagoon, night sky) are that game's; a new game picks its own.
