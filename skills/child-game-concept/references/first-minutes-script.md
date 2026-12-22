# First-minutes script and ending scenes

Write the opening of the game, second by second, before anything is built. Then write the ending the same way. Both become filmed strips that judges check (see `render-judge-fix-loop`).

## 1. The table

| t (s) | What the child sees | Sound, haptic |
|---|---|---|
| ... | one row per beat; exact times; springs and durations where they matter | sound names from the sound list; haptic kind and strength; or `none` / `silence` |

Rules for filling it:
- **t = 0 is when the first still frame is ready**, after any warm-up. The launch screen and the first frame are the same picture, so there is no cut. Expensive set-up (shader compilation, decoding) happens on that still frame before anything moves; something hanging, breathing or wobbling covers any wait.
- **A hook in the first second.** Something falls, opens, wakes or arrives. The world assembles in front of the child.
- **The first creation or reaction happens without a touch**, to show what the verb makes (worked example: the drop that opened the game became the first creature).
- **One hint, in the world, physical.** A control lifts a little and wobbles once; a character looks at it. No hand, no arrow, no text.
- **Then nothing is asked.** Ambient life only.
- **Idle demonstration** after a set time without touch (ages 3-5 default 8 s), repeating at most every 20 s, always silent: a character does the verb itself in the world.
- **Silence on purpose** is written as a row ("stillness, eyes closed: on purpose").
- **The first touch gets the richest answer of the game**: squash, sound, voice naming it, haptic.
- **Times for the first lesson and the first new place**, so the pacing is planned (worked example: first mix around 45 s, first place change around 75 s).
- **Returning launches** get a shorter opening that restores where the child was. **Any touch during the opening skips to ready.**
- Every row has a sound and haptic cell, even if it is `none`. Every row is a candidate for a calm variant (see `accessibility.md`).

## 2. Worked example (condensed)

Scribble Friends, ages about 3. Labelled as one worked example, not a template: its beats, its paper look and its sounds belong to that game.

| t (s) | What the child sees | Sound, haptic |
|---|---|---|
| 0.0 | Still page, same colour as the launch screen; all shaders compile here | none |
| 0.0-0.9 | A fat red drop hangs, necks and falls; it keeps hanging until the first place is decoded | drop, light thud |
| 0.9-2.3 | The place stands up layer by layer, 60 ms apart, back to front | rising notes; music bed fades in over 2 s |
| 1.65-1.89 | Three paint pots spring up | three notes |
| 0.9-4.8 | The landed drop becomes the first creature (gathers, pops, lands, still, eyes, breath, giggle) | birth sounds |
| 4.8 | The creature looks at the pots; the red pot lifts 8 pt and wobbles once. The only hint | none |
| 4.8-12 | Nothing is asked. After 8 s untouched, the creature walks to the pots and gets a red nose (silent, at most every 20 s) | none |
| ~12 | First touch on the red pot: squash, ripple, paint climbs the fingertip | squish, thud, voice "Red!" |
| 12-15 | Drag: wet paint follows the finger, a string snaps from the pot | pull, snap, tick, brush loop |
| 15.0 | Lift: a gleam runs along the line within 50 ms; paint stays wet 0.9 s | none |
| 15.9-17.0 | The world hushes, the scribble gathers, peels off the page, grows limbs, lands | hush, pop, thud |
| 17.0-17.4 | Stillness, eyes closed. On purpose | silence |
| 17.4-19.8 | Eyes open one by one, first breath, giggle, wave | small sounds, giggle |
| ~45 | First mix: yellow over red; two dots of the old and new colour slide together; the creature turns orange | swirl, bloom, voice "Orange!" |
| ~75 | First trip to another place | travel sounds |

## 3. Ending scenes

If the game has a session limit or a natural end of day, it is a scene, not a stop.

- **A ritual the child watches, in this game's world**: something in the world settles down by itself over 10-20 s and the child watches rather than acts; a voice marks it once. Examples: the marbles roll home one by one into their tray and the lid closes; the garden closes its petals as the light goes; the pond freezes over and the fish settle under the ice. Every face or creation the child made stays visible while it happens.
- **Finish what is running first**: wait for the child's fingers to lift and for any creation to finish; fold open overlays; complete any running move or journey.
- **Every tap still gets one small answer while it waits and after it settles**: a control squashes, the nearest thing stirs, at most one answer every few seconds (`endingAnswerEvery`); nothing new starts. A quiet voice line at most once.
- **No haptics, nothing new made, calm sound.**
- **The way back is for grown-ups**: an entrance clear to a parent and dull to a child; or the world returning by itself after a long pause.
- **The return from an ending is a scene too**: the world comes back the way it went (the tray opens, the petals open, the ice melts), and the controls come back last.
- *Worked example (Scribble Friends, one game's choice, not a template):* a 14 s bedtime, gold to rose to night; characters yawn one after another, lean together so every face shows and fall asleep, breathing every 4.2 s; a voice says good night once; a tap makes the nearest character sigh, at most every 4 s, with one whispered "Shh. They're sleeping."; a "wake up" key in the grown-ups' area or waking by itself after 30 minutes; waking is dawn, stretch, blink, controls rise.
- Count only active play (a touch in the last 30 s; resting fingers do not count) and reset the count after a long break, so the ending does not start just because the device was left on the table.

Other endings follow the same shape: the end of a level (ages 6-9) is a short celebration with the creation shown, then a natural pause point, never a score screen with a fail state.
