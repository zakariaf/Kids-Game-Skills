# What judges caught that tests did not

Every item below was green in unit tests when a judge found it, in the worked example (Scribble Friends). Each is a class of problem to look for in any game, whatever its look. Read this before every round; tick each class as looked at or not applicable.

## Look (art judge, hero gate)

- [ ] **The hero is not what the player made.** The shipping pipeline turned three open loops into a filled cloud (line about 1.3x too thick). Compare with the target at crops; ask "would the child recognise their own input?"
- [ ] **Material reads wrong.** "Vinyl, not gouache": scattered white dashes instead of one soft reflection per lobe. Name the material the art bible asks for and check it at 1:1.
- [ ] **Texture too coarse for the close-up.** Each texel magnified about 10x gave fuzzy silhouettes and stair-stepped highlights. Check texel density against the largest on-screen size.
- [ ] **Crossings and overlaps.** Where one stroke lies on another: wanted a crisp raised lip and a thin contact line; got a 30-40 px blurry dark band.
- [ ] **Faces smaller and plainer in play than in stills** (eyes about 12 % of body height against 22 %).
- [ ] **Shadows in the wrong place**: far from the feet so characters float; a ground shadow drawn over the thing the lesson is about.
- [ ] **Contrast of a result on itself**: an orange character on an orange disc, arms vanish. Check every colour the player can produce on every background it can land on.
- [ ] **Two results overlapping** each other or the tools.
- [ ] **Clipping rectangles**: decorations cut by a straight line; a grown-ups' entry half hidden behind a card corner on one size.
- [ ] **Blur mismatch**: background blurred for a menu while characters beside it stay sharp and are sliced by the menu's edge.
- [ ] **Hard rims** ("sticker" edges) where the bible asks for soft ones.
- [ ] **Bands and stripes** in gradients ("like a flag"), muddy mixes where two hues meet.

## Rotation and sizes

- [ ] **Blank or wrong picture after a turn**: an empty page, a band of the wrong layer, a ghost double image for over a second; a doubled moon during the cross-fade. Render the rotation strip cold and warm.
- [ ] **Short-screen layout**: half-empty menus on phone landscape; creatures crowded behind the tools while the stage is empty.
- [ ] **The tool differs from the app** (a card drawn with a different rim). Compare with real-app screenshots.

## Motion (motion judge)

- [ ] **Single-frame snaps** when a rig changes (sideways 15.8 pt in one frame on tablet, 9.4 on phone).
- [ ] **Linear moves**: 0 to 65 pt/s in one frame, then a dead stop.
- [ ] **Sliding feet**: a gait on a fixed clock while the body moves at constant speed.
- [ ] **Dead starts**: a page turn that waits 100 ms and then crosses in 230 ms; a dance whose first big move comes 0.65 s after the tap.
- [ ] **Camera whips**: a cubic in-out peaking at 3x mean speed, scenery crosses in 6 frames.
- [ ] **Asymmetric springs**: closing snaps upright in 4 frames, harder than opening.
- [ ] **Ghost frames**: a 5-frame copy left over the real character after a pick.
- [ ] **Dead stops** at the end of a leap (8 pt per frame to 0).
- [ ] **Too fast for the age band** even when smooth.

## Sound (from the event log and rendered mixes)

- [ ] **Wrong sound for the context**: splash, thud and bubbles when travelling to a dry place.
- [ ] **Silent change**: a book that closes without a sound.
- [ ] **Silent forever after an interruption** (system stopped the audio engine).
- [ ] **Clicks and clipping found only in real mixes**: a click at the first cross-fade, clipping when many sounds meet, a click when travelling during a fade. Render real mixes offline and measure.

## Play (child judge)

- [ ] **A touch that does nothing**: taps on toys in the first second after arrival; a large same-colour scribble over a character vanished with only a giggle. Every touch gets an answer (`child-game-concept`).
- [ ] **Slow presses ignored**: a press threshold tuned for adults (1.5 s raised to 3 s).
- [ ] **The lesson shown only as a result**: the colour mix showed the outcome, not the cause; fixed by two small dots in the ingredient colours sliding together.
- [ ] **Mute without explanation** when the device's silent switch is on (a design choice to flag, not a bug).

## Engineering (engineer judge reading code and fuzzing)

- [ ] **Double requests before async work finishes** (asked onto the stage twice before the body grew, then a dictionary built from duplicate keys trapped).
- [ ] **Late input cutting a moment short** (a tap after the ending began).
- [ ] **Z-order collisions** at a count nobody tested (8 creatures).
- [ ] **Memory cap exceeded in a rare sequence** (three decoded sets after touching another place and rotating).
- [ ] **A parameter lost across an interruption** (rotation during a flight drops its outfit).
- [ ] **Blocking waits on the main thread.**
- [ ] **Unproven headroom** (warm-up room never measured with a full book).

## Measured, not seen

- [ ] **Overdraw spikes** in films (6.34 screens against a limit of 6 just after a menu opened).
- [ ] **Renderer crashes only under rotation with a menu open**, decode hangs after many rotations: found by integration loops, not judges or unit tests (`game-engine-architecture`, `shaders-and-rendering`).
