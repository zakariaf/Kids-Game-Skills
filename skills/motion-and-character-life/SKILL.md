---
name: motion-and-character-life
description: "Animates characters and scenes as pure timelines: beat tables, springs, one owner per body, acts over a breathing idle, faces from a pose, calm Reduce Motion variants, motion lints. Use when adding or fixing an animation, a reaction, a pop or a jump. Not for shader effects (shaders-and-rendering)."
license: MIT
---

# Motion and character life

A child believes a character is alive long before it believes anything else about the game, and the belief breaks on one bad frame. Write every move as a pure function of time or a spring with one owner, give it a calm twin, and let lints and a motion judge catch what eyes only notice as "something popped".

**Scope boundary.** This skill owns how things move: easing and spring vocabulary, directors (one timeline per scene event), cues as data, the single owner of each animated body, idle life (breath, blink, gaze), acts layered over the idle, faces driven by a pose struct, calm (Reduce Motion) variants, tempo locks, motion lints and the motion review checklist. The policy that every big moment has a calm variant, and the age-band timing constants (answer within 50 ms, target sizes), belong to `child-game-concept`. Pixel effects that move (ripples, glow, noise) are shaders: `shaders-and-rendering`. The module layering, the effects sink and simulated-time tests are `game-engine-architecture`. Rendering strips and films and the motion judge's rubric live in `render-judge-fix-loop`. Sound files and the bed tempo are `sound-music-and-voice`; this skill only emits cues and locks tempos to them. Screens outside play (a purchase flow, a sign-in, a save slot) are out of scope here; use your own skill for it. Variety: the vocabulary here is style-neutral. Stepped pixel-art frames, rubbery clay squash, stiff paper hinges or floaty ink strokes are all built from the same timelines; the look decides the curve, never this skill. Numbers quoted from Scribble Friends are a worked example, not defaults to copy.

## Rules that must hold

1. **Two kinds of motion, never mixed up.** Scripted moves are closed-form functions `f(ms)` (keyframe `track`, `ramp`, `springFrom`). Anything a finger can push or interrupt is a live spring stepped with `dt` on a fixed sub-step (4 ms, or an accumulator at 1/120 s).
   Why: a closed form can be sampled at any millisecond, so tests scan it and the review tool renders it as a strip without playing the game; a live spring answers a finger at any moment and cannot explode when a frame takes 100 ms.

2. **Speak in (response, damping) pairs and named eases.** A spring is `(response s, damping fraction)` with SwiftUI meaning; an ease is one of a small named set (`linear`, `hold`, `inQuad`, `outQuad`, `inOut`, `smooth`, `outCubic`, `inCubic`, `outExpo`, `outBack(s)`, `spring(r, d)`). Each key's ease describes the move that arrives at that key.
   Why: a design doc, a judge and a coder can all say "legs (0.34, 0.52)" and mean the same curve; free-form maths in render code cannot be reviewed or pinned.

3. **A director is a pure enum per scene event.** It exposes `total`, `cues`, one function per track (`f(ms) -> 0...1` or a small pose struct), and a calm variant with its own `calmTotal` and `calmCues`. It never reads a clock, never blocks touch, and can be dropped or restarted at any frame.
   Why: the scene only advances `ms`; tests and strips sample the same functions the game plays, so what was judged is what ships.

4. **Input moments are parameters.** When the finger lifted, when a string snapped, when a load finished: pass the moment in (`pose(ms, away:)`), never read it from a clock inside the curve. The press always finishes, however quickly the finger leaves.
   Why: the curve stays pure and testable for every timing a child can produce (lists of `away` values in the lint table), and a 20 ms tap still gets the whole squash.

5. **Cues are data, emitted once as time passes.** A timeline's sounds, haptics and voice lines are a sorted list of `TimedCue(ms, ...)`; a `CueTrack` hands out every cue whose time has passed since the last frame, in order, exactly once.
   Why: a 100 ms hitch still fires every cue in between, in order; nothing is skipped or doubled, and the cue list is testable without audio.

6. **One owner per animated body.** Exactly one function computes a body's pose each frame, and one funnel applies it to the node. Directors, the world and touch handlers only express wishes (play an act, go to a seat, look at the finger) or read the result.
   Why: two writers to one transform is the root of drift, double-moves and one-frame pops; in the worked example the prototype's scattered pose writes were consolidated into one animator before the build.

7. **Acts layer over the idle; they never replace it.** An act (birth, dance, giggle, wave, yawn) adds to the idle pose so breath and blink continue. An act that cuts another short blends out of the last pose over about 0.18-0.43 s. The same act asked again extends rather than restarts (one more hop), except acts that must begin anew.
   Why: replacing the idle makes the character a puppet between acts; restarting on every tap makes a tapping child see the same first frame forever.

8. **Wishes are queued, not dropped.** A request that arrives while a body is busy (mid-birth, mid-lesson) waits in a small per-body queue and is granted when the body is free. Repeated identical idle wishes may be capped (a few extra dance taps), state-changing wishes never.
   Why: every touch gets an answer (owned by `child-game-concept`); a dropped wish reads as "it ignored me".

9. **Clamp outputs in one place and harden inputs.** The animator clamps `dt` to 0...0.1 s and checks it is finite, clamps velocity, and clamps every pose output (squash, rotation, offset box, 0...1 face values) at the end of `update`, with named exceptions (a dance that loops all the way round).
   Why: one bad frame time or a NaN from upstream otherwise becomes a character turned inside out on screen; one clamp site is easy to audit.

10. **Every big moment has a calm twin.** Reduce Motion is a second timeline that tells the same story with light, colour and the face, with positions held still and its own (usually shorter) total and cues.
    Why: muting motion by scaling it to zero leaves dead holes and broken cue timing; a designed calm version is still a moment. Check: the body's centre moves less than a few points during the calm version.

11. **Lints guard continuity; tests pin tuned numbers.** Every track of every director, in normal and calm form, is in one lint table: no 60 fps frame crosses more than its limit of the track's range, every track starts and ends on its stated value, cues are ordered and inside their timeline, lengths shared by two systems agree. Numbers judged good become tests.
    Why: the lints catch pops that eyes only feel; pinned numbers stop the next "small fix" from quietly undoing a judged beat.

12. **Motion is judged from frames, not from code.** Every new or changed move is rendered as a dense strip or film and checked against `references/motion-review-checklist.md` before it is called done.
    Why: in the worked example the motion judge was the strictest judge; it never passed (7, 8, 7, then 8.4 in the finish pass); the loop ended at the round cap and its remaining visible problems were returned, and each repair introduced a regression only frame-by-frame review found.

## Workflow

1. **Write the beat table first** (`references/beat-tables.md`): ms | beat | motion | sound, haptic, for the normal and the calm version, in the design doc. Name each beat (anticipation, pop, settle, stillness, look, breath...). Lock tempos: dances to the music bpm, sleep breathing to the bed (`sound-music-and-voice`).
2. **Pick the motion kind per element** (`references/timelines-and-springs.md`): scripted closed form or live spring. Choose eases and (response, damping) pairs by the table there; start from `examples/Motion.swift`.
3. **Write the director** (`references/directors-and-cues.md`, `examples/Director.swift`): an enum with `total`, `cues`, tracks, calm variant; input moments as parameters.
4. **Wire cues** with `examples/CueTrack.swift` into the scene's effects sink (one delegate, owned by `game-engine-architecture`).
5. **Give each body one owner** (`references/one-owner-per-body.md`, `examples/Animator.swift`): an animator that computes the pose from idle plus act, a single `show` funnel per frame, a wish queue, clamps.
6. **Add life** (`references/character-life.md`): breath, blink, glances and look-at, anticipation, follow-through, landing weight, foot-slide fix via a shared pace, face from the pose struct, rare variation.
7. **Design the calm twin** (`references/calm-variants.md`) with its own total and cues; never derive it by scaling.
8. **Add every track to the lint table** (`references/motion-lints.md`, `examples/MotionLintTests.swift`); pin tuned numbers and shared lengths.
9. **Render and review** with the review tool (`render-judge-fix-loop`): dense strips at 30 fps or more, films with an event log; go through `references/motion-review-checklist.md` and measure per-frame motion. Record each finding as a numbered check.

## Definition of done

- [ ] The moment has a beat table (normal and calm) in the design doc, with springs as (response, damping) and tempos tied to the music where it dances or breathes with it.
- [ ] Its director is pure: no clock reads, input moments are parameters, any frame can drop or restart it.
- [ ] Cues are a sorted data list emitted by a `CueTrack`; none fire from render code.
- [ ] The body has one pose owner and one funnel that writes its node; directors pass inputs, not transforms.
- [ ] Acts layer over a breathing, blinking idle; interrupting acts blend from the last pose; busy bodies queue wishes.
- [ ] `dt`, velocity and every pose output are clamped in one place; a 3 s `dt` leaves everything finite.
- [ ] The calm variant exists with its own total and cues, and keeps the body's centre still (within a few points).
- [ ] Every track, normal and calm, is in the lint table and passes: per-frame step limit, start and end values, cues in order and range.
- [ ] Lengths shared by two systems (world timeline and body act) are asserted equal; tuned numbers are pinned by tests.
- [ ] A dense strip or film of the moment was opened and checked against the motion review checklist; findings fixed or listed with severity.

## Anti-patterns

- Animating with the engine's action system or a one-off tween in render code, so nothing can be sampled, tested or rendered as a strip.
- Reading `CACurrentMediaTime()` or `Date()` inside a curve; passing "now" into a pure function from more than one place.
- Firing a sound when the frame "hits" a time (`if ms == 560`): it is skipped by any hitch. Emit cues as time passes.
- Two systems writing the same node's position or scale (a journey moves the friend, the animator also bobs it, the touch handler also nudges it).
- An act that replaces the idle pose, so the character stops breathing whenever it does something.
- Restarting an act on each tap, or dropping a request because the body was busy.
- Reduce Motion implemented as `duration *= 0` or "skip the animation"; cues then fire on top of each other or not at all.
- A cubic `inOut` for a camera or light move: its peak speed is 3x the mean, so scenery whips across in a few frames. Use `smooth` (1.5x) or a spring.
- Linear position moves for walking or flying characters: 0 to full speed in one frame and a dead stop at the end.
- A gait on its own fixed clock while the body moves at constant speed: the feet slide.
- Swapping a rig (legs to fins, a snapshot to the live body) in a single frame, or cross-fading two copies of the same character at different sizes.
- Springs that ring forever left uncut when the timeline ends, so the next timeline starts with a pop.
- Retuning a judged beat without updating the test that pins it, or deleting the test.
- Copying the worked example's numbers (3.9 s birth, 110 bpm dances) into a different game instead of tuning your own from strips.

## Worked example: Scribble Friends (one example, not a template)

A painting toy for about age 3 where a scribble comes alive. Eight directors (opening, pot press, birth, mix, journey, chooser, book, bedtime) in one pure module; one `CreatureAnimator` per friend owns its pose; acts (born, dance, giggle, recolor, wave, yawn, sigh, stretch, crouch, peek) are layered over an idle that breathes, blinks and glances. The birth is a 3.9 s beat table (2.6 s calm): hush, gather, pop, limbs, landing, a deliberate stillness, eyes, first breath, giggle, wave. Dances are 3.4 s, six beats of 110 bpm. A lint test scans more than 100 tracks at 1 ms resolution. The motion judge scored 7, 8, 7 and then 8.4 over its rounds and found single-frame snaps at a limb change, a dead-start page turn, linear walks, sliding feet, a ghost frame and dead stops, all now in the checklist. Its look and its numbers belong to that game; tune yours from your own strips.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done, anti-patterns | Always first |
| `references/timelines-and-springs.md` | Scripted vs live motion, ease set and when to use each, (response, damping) table, ringing springs, fixed sub-step | Choosing how something moves |
| `references/directors-and-cues.md` | Director shape, input moments, tracks, cue lists, `CueTrack`, restart and drop rules | Writing or changing a scene event |
| `references/one-owner-per-body.md` | Animator, single funnel, wishes, act layering, take-over blend, clamps, frame order, z-order | A body moves from more than one place, or acts fight |
| `references/character-life.md` | Idle breath, blink, gaze, look-at, anticipation, follow-through, landing weight, foot slide, faces from a pose, rare variation, style notes | Making a character feel alive |
| `references/beat-tables.md` | How to write a beat table, tempo locks, worked example tables (labelled) | Planning a moment in the design doc |
| `references/calm-variants.md` | Designing Reduce Motion twins, what may still change, calm cues, checks | Any big moment |
| `references/motion-lints.md` | The lint set, limits, how to build the track table, pinning tests | Adding or tuning any track |
| `references/motion-review-checklist.md` | Real judge findings with numbers, how to measure, fixes | Reviewing motion from strips or films |
| `examples/Motion.swift` | Ease, springStep, springKick, track, ramp, springFrom, LiveSpring | Starting the motion module |
| `examples/Director.swift` | A neutral arrival director with input moment, tracks, cues and calm variant | Writing a director |
| `examples/CueTrack.swift` | Cue types, `CueTrack`, a recording sink | Wiring cues to sound and haptics |
| `examples/Animator.swift` | Pose owner with idle, acts, take-over blend, clamps, pace; a body with one funnel and a wish queue | Building a character |
| `examples/MotionLintTests.swift` | Swift Testing lint table: step limit, seams, cues, lengths, pinned numbers, calm stillness, springs | Setting up motion tests |

## Related skills

- `game-engine-architecture`: pure modules, the effects sink cues go to, simulated-time play tests, dt hardening across the engine.
- `render-judge-fix-loop`: strips, films with event logs, the motion judge rubric, verdicts and round caps.
- `child-game-concept`: the calm-variant policy, response-time and touch constants, "every touch gets an answer".
- `sound-music-and-voice`: the sounds cues name, bed tempos that dances and breathing lock to.
- `shaders-and-rendering`: motion done per pixel (ripples, glow pulses, wet paint), warm-up so the first animated frame does not hitch.
- `game-design-doc`: where beat tables and tuned numbers are written down as acceptance checks.
