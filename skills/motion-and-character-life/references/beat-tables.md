# Beat tables

A beat table is a moment written as named beats on a millisecond clock, with motion and sound side by side. It goes in the design doc (`game-design-doc`) before any code, the director implements it line by line, and its numbers become pinned tests.

## Template

```markdown
### <Moment> (<total> s, calm <calmTotal> s, never blocks touch)

Time 0 is <the input moment that starts it>. <Shared state rules, e.g. "the dim is one shared level">.

| ms | Beat | Motion | Sound, haptic |
|---|---|---|---|
| 0-... | <anticipation> | ... | `cue_name`, haptic kind and strength |
| ... | <the big move> | spring (response, damping); peak values | ... |
| ... | <landing / settle> | squash, settle spring | ... |
| to ... | Stillness | Nothing | silence |
| ... | <the character notices> | face only | ... |
| ... | <bow out into idle> | | |

Calm: <one paragraph or a second table: what tells the story, total, cues>.
```

### Rules for writing one

- **Name every beat.** Names are what judges and coders talk about ("the pop is too fast", "the stillness is too short").
- **Write springs as (response, damping)** and eases by name; never "bouncy".
- **Put the sound in the same row as the motion it belongs to.** Cue ms in the director must match the table; a test pins the list.
- **Plan a silence on purpose.** A beat of stillness before the eyes open makes the eyes the event.
- **Say what happens to touch.** "Never blocks touch" is the default; any exception is written and justified.
- **Say what holds if something is slow.** For example: "the body is built off the main thread during the gather; if it needs longer, the gather holds and the pop comes later". The table stays true and the timing is an input moment.
- **Write the calm version in the same section**, not elsewhere.
- **State the child's view in one line**: what a child should notice first, second and third.

## Tempo locks

Motion that happens over music must share its clock:

| Lock | How | Test |
|---|---|---|
| Dance to music bpm | `beat = 60 / bpm` seconds; every dance curve is a function of `t / beat`; acts last a whole number of beats | `danceLength == beats * 60 / bpm` |
| Sleep breath to the bed | Sleeping breath period = the bed's pad swell period | Same constant referenced by both, or a test comparing them |
| Ambient loops to the bed | Bobs, sways and lights cycle in periods that divide the loop, or are deliberately unrelated (prime-ish) so they never visibly sync | Pinned periods |
| Staggers to the beat | Group entrances step in fractions of a beat (60, 90, 110, 120 ms worked well for small groups) | Pinned delay list |

The sound side of a tempo (bed bpm, loop length) is owned by `sound-music-and-voice`; this skill reads the constant, it never redefines it.

## Worked example: Scribble Friends birth (one game's table, not a template)

A wet scribble becomes a living friend. 3.9 s, never blocks touch. Time 0 is the end of the wet window. The hush is one shared level: up while any birth runs, never re-triggered; its sound plays only when it rises from zero.

| ms | Beat | Motion | Sound, haptic |
|---|---|---|---|
| 0-160 | Hush | World dims 20 %; scenery planes 0-2 go soft by 420, 60 ms apart from the back; light gathers on the scribble | `hush_in` |
| 160-560 | Gather | Squash to 0.74; strands melt; 15 Hz tremble growing; a large scribble shrinks to living size on a smooth ease, done by the pop | `gather`, swell 0.05 to 0.5 |
| 560-690 | Pop | Flat paint swells to full height, its shadow lets go of the page; stretch to 1.20; puff spring (0.46, 0.52); hop 30 % of its own length | `pop_soft`, thud 0.8 |
| 690 / 790 | Limbs | Legs spring (0.34, 0.52), arms (0.36, 0.45) | `pleat_out` x2 |
| 985-1065 | Landing | Squash 0.85, settle (0.36, 0.40), eyes still closed; the ground dips 3 pt | `land`, tick 0.35 |
| to 1540 | Stillness | Nothing | silence |
| 1540-1960 | Eyes | Left peeks, droops, opens; right follows | `eye_blink`, tick 0.2 |
| 1880-2730 | First breath | Chest +6 %, pupils widen, blink | `breath_in` 1900, `breath_out` 2360 |
| 2760+ | Giggle | 7 Hz bounces fading over 420 ms | `giggle`, ticks |
| 3080+ | Wave | One arm waves at 2.6 Hz | none |

Calm (2.6 s): body puffs up in place over 900 ms, limbs grow from 500, face from 900, eyes open from 1300, one breath from 1500, laugh from 2000. No pop, no hop, no landing; cues follow the calm face.

Pinned in tests: the cue times `[0, 160, 560, 690, 790, 985, 1540, 1900, 2360, 2760]`; the hush and the first three planes are fully in by 420 ms; the body's act length equals the director's total.

### Other worked-example moments, in brief

- **Journey between places, 2.6 s (3.4 s for the long one):** camera counter-move 280 ms, one long travel, a soft settle past the mark in the last 700 ms; light rigs blend 760-1300 on `smooth`; old limbs fold into new ones 900-1500; characters leap with 0, 110, 230 ms staggers; touches still paint during travel. Calm: a 1 s dissolve through one still tone.
- **Dance, 3.4 s:** six beats of 110 bpm; a hop on beat 1 answers the tap at once; turns fill beats 1-5; a smaller hop on beat 6 bows out. Three styles per place, chosen by the character's seed.
- **Bedtime, 14 s:** dusk 0-5200, night 3600-10500, yawns staggered 0 / 500 / 900 ms from 1800, sit then sleep 4200-7400, goodnight voice at 12000, no haptics at bedtime (a test). Wake: 3 s with the dawn tone held halfway.

Your game's moments will have other beats, other lengths and other sounds. Keep the table form; write your own content.
