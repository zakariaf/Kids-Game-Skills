# Shots, strips, films and ledgers

What to render, how to name it, and the two text files that carry numbers. Every shot named here should also appear in the design doc's acceptance checks (`game-design-doc`), so a judge can ask "does it show what check C-n lists?".

## 1. Kinds of shot

Pick from these kinds for your game; the names in brackets are from the worked example.

| Kind | What it shows | Worked example |
|---|---|---|
| Hero close-up | The one thing the game must make beautifully, filling the frame, beside its target still and at 1:1 crops | `close`, `close_beside`, `close_detail` |
| Opening at named ms | The first seconds a child sees, at the design doc's beat times; one shot with art not preloaded | `opening_0`, `opening_1500` |
| Each place or scene at rest | Composition, palette, depth, with a seeded set of creations present | `meadow`, `lagoon`, `night` |
| Moment strip | A big moment as N frames at the design doc's beat times after its event | `birth_strip` (12 frames), `mix_strip` (8) |
| Calm strip | The same moment with Reduce Motion on, with a stillness check | `rm_birth_strip` |
| Transition strips | Going between places or modes, both directions | `journey_down_strip`, `journey_up_strip` |
| Overlays and menus | Every screen a child or a grown-up can open, in every language | `chooser`, `book`, `gate_en/_de`, `corner_en/_de`, `corner_xxl` (largest text size) |
| Ending | The designed ending as a strip, and its resting state | `bedtime_strip` (7 frames over 14 s), `sleep` |
| Device motion | Tilt or other sensor input at a few positions | `tilt_strip` (left, level, right) |
| Rotation | Frames after turning the device, with art cold (not decoded) and warm | `turn_strip_<place>_cold`, `turn_strip_<place>` (16 to 2600 ms after the turn) |
| Layout overlay | Every hit area and the safe area drawn over the shot, labelled with size, failures in red | `layout_overlay`, `layout_overlay_chooser` |
| Crowd | Many generated inputs at once, to see none is clipped or unreadable | `crowd` (96 imitated inputs) |
| Icon | The app icon at its real sizes | `icon` |

Rules for the list:
- Every scene shot runs at every canonical size (`review-harness.md` §6). Shots that are not about a screen (icon, a single character on a plain card for colour checks) may run once.
- Seed the content. The same five starting creations, from the same input samples with fixed seeds, in every shot, so a change in a picture is a change in the game.
- Include the worst case on purpose: the shortest screen, the most creations, the largest text size, the coldest cache.

## 2. Strips

A strip is a contact sheet: one image, N frames in reading order, a label bar over each frame. A judge reads one picture instead of thirty, and the times are printed on it.

How to take one:

```swift
s.draw([s.way(.loops, at: c)], every: 2)                  // the input
let lift = s.now
s.run(0.5, pace: 0.016)
var frames = [(s.studio.shoot().image, "flat and wet, 0.5 s after the lift")]
let t0 = s.wait("the birth (hush_in)", 3) { s.log.time(of: .hushIn, since: lift) } ?? lift + 0.9
for (ms, beat) in beatTimes {                              // from the design doc's beat table
    s.run(until: t0 + ms / 1000, pace: 0.016)
    frames.append((s.studio.shoot().image, "\(Int(ms)) ms  \(beat)"))
}
strip(frames.map { (crop($0.0, around: subject), $0.1) }, "birth_strip", size, columns: 4)
strip(frames, "birth_strip_whole", size, columns: size.isTall ? 6 : 4)
```

- **Anchor on an event.** `t0` is when the moment's own cue was logged, not "0.9 s after the finger lifted". The fallback after `??` keeps the strip coming but the wait has already printed that the event did not come.
- **Label with time and beat** ("740 ms legs"). The judge then checks a beat table, not a feeling.
- **Two strips**: cropped around the subject (detail) and whole (context: what else moved, what the camera did).
- **Tiles** about 900 px wide for landscape, 560 for portrait, 10 px gaps, a 34 px label bar, a dark neutral background so no frame's colours are judged against white.
- **Dense strips for motion**: every frame (60 fps) or every second frame over the 300-600 ms where something snaps. Sparse strips (one frame per beat) are for "is the right thing on screen".
- In a calm strip, measure the centroid of the isolated body per frame and check it moves less than the design's limit (4 pt in the worked example).

`scripts/contact_sheet.swift` makes a strip from any PNGs; `scripts/film_strip.sh` makes one from a film at given times.

## 3. Isolated layers

`shoot(only: [nodes])` renders just those nodes on transparent. Use it to:
- take the mean colour of a body (fully covered pixels only, alpha above 0.99) and compare with the palette;
- compare mean saturation of characters against scenery (two isolated shots);
- find a centroid per frame for stillness and per-frame movement checks;
- build a mask, then an edge-distance map, to sample colour just inside a rim, the rim itself and just outside, for contrast at an outline.

For a colour check of something hard to reach in a full scene, build a minimal scene (one character on a plain card of a measured background colour) from the real node types. That is still the real code drawing.

## 4. Layout overlay

Draw on top of the shot at device pixels:
- the safe area as a dashed rectangle;
- every hit area filled at 12 % and stroked, labelled `name WxH`;
- in red, with a word, any hit area that `TOUCHES` another, is `SMALL` (under the physical minimum from `child-game-concept`, converted with points per cm) or is `UNSAFE` (outside the safe area, with deliberate named exceptions);
- each red one also fails a numbered check, so the exit code reflects it.

Render it with menus closed and open.

## 5. Films

- Script = a gesture program over the public input API: a pull from a tool to the page, painting over a character, tapping the newest one, going to another place. Find targets through accessibility frames so the same script works at every size.
- Render at 60 simulated fps, keep every `60 / fps`-th frame (default 30 fps), pipe raw BGRA to `ffmpeg` (libx264, crf 17, even dimensions by padding, `+faststart`), and write a downscaled PNG per kept frame.
- Draw every active finger as a translucent ring (40 pt, white fill at 35 %, dark outline) above everything, so the judge sees what the "child" did.
- Write `events.txt` beside the film (format from the worked example; times illustrative):

```
   0.00  place meadow
   2.43  sound pop_soft gain 1.0
   2.43  haptic soft
   2.61  voice red
   4.10  event friendBorn(3)
```

- Print peak overdraw per film into `timing.txt`; films are where spikes show (the worked example's 6.34-screen spike was found in a film just after a menu opened).

Worked example scripts: `first` (first launch through first creation, a mix and a dance), `places` (paint over, dance, travel down, create there, travel up), `book`, `bedtime`, `calm` (the first script with Reduce Motion).

## 6. `checks.txt`

One line per numbered check and size, replaced on each run (line format from the worked example; values illustrative):

```
pass  C-14  mean saturation: characters 0.71 (18 % of the screen), scenery 0.32, difference 0.39 (at least 0.25)
FAIL  C-16 front clouds  sheet #D9CBF7: body #8B3FD4 1.84, rim #F4EEFF 1.21, better one at least 2.0
pass  C-20 red+yellow  orange body #F7780E, 3.1 % off #FF7A0A (limit 6 %)
pass  C-25 phone_tall  middle of the calm newborn's body moves 1.6 pt over 11 frames (limit 4)
```

- Always the measured value, the limit and what was measured. "pass" alone cannot be argued with or trusted.
- A check that cannot measure (nothing found, no art) is a `FAIL` with the reason, never a skip.
- Constants under test are typed again in the tool ("the check must not read the numbers it checks").
- Save the picture each check measured (`check14_friends.png`, a strip of the three night backgrounds) so a judge can see what was measured.

## 7. `timing.txt`

Format from the worked example; values illustrative except the 6.34 spike.

```
# Rendered on a Mac. A lower bound only; never quote these as device performance.
close                 tablet_wide  GPU  12.30 ms
meadow                phone_wide   GPU   9.80 ms  overdraw 2.80 now, 3.10 peak  place decode   410 ms
journey_down_strip    tablet_wide  GPU  14.10 ms  overdraw 3.20 now, 6.34 peak  OVER 6
opening_1500          phone_tall   GPU   3.10 ms  overdraw 0.00 now, 0.00 peak  NO PLACE ART, numbers mean nothing
```

- Banner first, every time the file is written.
- Loud tags where a number is meaningless (no art loaded) or over a budget (the resting and peak overdraw limits from the frame budget owned by `game-engine-architecture`).
- Overdraw in screens = sum of on-screen quad areas over screen area (method in `shaders-and-rendering`).
