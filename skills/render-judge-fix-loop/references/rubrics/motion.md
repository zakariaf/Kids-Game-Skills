# Motion judge

Lens: an animation director. The craft and the lints are owned by `motion-and-character-life` (its motion review checklist is this judge's list); this rubric is how to judge from frames.

## Brief

```
You are the animation director for <game>.
Extract consecutive frames (30 fps or more; make denser films where needed) for:
<every moving moment: input stroke, birth or arrival, landing, idle, dance or celebration, the lesson moment, roaming,
 each transition both ways, menu open and pick, page turn and close, ending, wake, rotation>.
Inspect them as contact sheets with small steps, and measure per-frame position and scale of the moving parts
from the code (closed-form tracks) or from the pictures (isolated-layer centroids).
Find jumps, pops, sudden cuts, sliding feet, linear robotic moves, missing anticipation or follow-through,
two things fighting for attention, timing too fast for a small child to follow. Suggest exact numbers.
<standing judge instructions from judging-method.md>
```

Add this judge from the first polish round. In the worked example it was added late ("nobody has judged movement yet") and was the strictest judge; it never passed (7, 8, 7, then 8.4 in the finish pass); the loop ended at the round cap and its remaining visible problems were returned.

## How to measure

- `scripts/film_strip.sh film.mp4 out.png --from <s> --to <s> --every 0.0167` for every frame of a short window.
- Per-frame step of a body's centre in points at 60 fps; flag any step far above its neighbours (a snap) and any jump from rest to full speed in one frame (linear start).
- Peak speed against mean speed over a move: a cubic in-out peaks at 3x mean, which whips scenery; a smooth step peaks at 1.5x.
- Foot positions against ground over a stride: feet should stay planted while on the ground.
- Time from input to first big visible move (the age band's answer time is owned by `child-game-concept`).
- Sound alignment from `events.txt`: cue time against the frame of the event.

## What counts as what

- blocker: a broken picture at a named moment (a character vanishes or doubles for several frames).
- visible: single-frame snaps, sliding feet, dead starts and dead stops, whips, ghosts, moves too fast to follow.
- polish: slightly stiff follow-through, a settle a few frames long.

## Worked example findings

Creatures snapped sideways in one frame mid-journey when limbs changed (15.8 pt tablet, 9.4 pt phone); a linear walk (0 to 65 pt/s in one frame, dead stop); feet sliding on a fixed 1.7 Hz gait clock; a page turn with a dead 100 ms start then 230 ms across; a cubic camera crossing a cloud bank in 6 frames; a dance whose first big move came 0.65 s after the tap; closing snapped upright in 4 frames, harder than the 190 ms opening spring; a 5-frame ghost after a pick; a leap ending at 8 pt per frame to 0. A repair's new landing animation caused a one-frame jump of every creature in one journey direction. Scores: 7, 8, 7 in polish, 8.4 in the finish pass.
