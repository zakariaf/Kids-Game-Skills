# Worked example: the Scribble Friends run

This is one real run, written down so you can calibrate time, cost and expectations. It is a worked example, not a template: its looks, stream names and numbers belong to that game. Your game explores its own looks (the cut-paper pop-up look it chose is now in the styles-used registry of `art-direction`) and gets its own stream table.

The game: a native iPhone and iPad drawing toy for ages 3-5 (tuned for about age 3) (SpriteKit, Swift 6). A child scribbles with paint; the scribble comes alive as a creature; painting over it in another colour mixes colours and a voice names the result. Three places (meadow, lagoon, night sky), a place chooser, a book of saved creations, bedtime. That game's own choices included being free, offline and without accounts; those were its choices, not rules of this process. Its store and release stages were run separately and are out of scope here.

## Timeline

| # | Run | What happened | Wall clock |
|---|---|---|---|
| 0 | Idea (chat) | A first concept (a one-thumb "hold to rise" lantern game) got a short design workflow: three art directions, a feel prototype with bots, a platform-facts agent. It was **stopped** when a better fit for the audience was proposed; the owner chose the scribble game. | under an hour |
| 1 | Design v1 | Three milder looks + engine, director, two critics. Superseded before results: the owner raised the bar ("something beautiful, not something simple"). | - |
| 2 | Design (showpiece) | 5 explorers -> director -> 3 critics -> reviser. Output: DESIGN.md (868 lines: Part A design, Part B file contract, Part C 56 acceptance checks). | 2 h 15 min, 10 agents |
| 3 | Build | skeleton -> 9 streams + voice (hero track, art track) -> hero gate x3 -> integrator -> 3 reviewers | 7 h 05 min, 23 agents |
| 4 | Polish | 6 fix streams -> join -> 3 rounds of 4 judges with 2 repairs | 10 h 27 min, 21 agents |
| 5 | Final pass | repair -> 3 judges -> repair -> 3 judges | about 3 h 40 min, 8 agents |

Total from the showpiece design to the end of the final pass: about 23.5 hours of wall clock, mostly unattended overnight, on one shared and at times heavily loaded Mac. About 62 agents. Token cost was not measured; plan for long-context, high-effort sessions (the largest single agent transcripts ran to tens of megabytes).

## Design phase in detail

| Agent | Minutes | Notes |
|---|---|---|
| look: paper pop-up book (worked example; won) | 40 | |
| look: living watercolour | 47 | |
| look: clay and jelly diorama | 105 | slowest; held back the director |
| engine prototype | 42 | shipped later as the core package almost unchanged; 312 generated scribbles, 26 kinds of imitated finger input |
| UI and motion prototype | 56 | timelines in ms, strips, calm variants |
| creative director | 10 | after all explorers |
| critics x3 | 3 to 11 | |
| reviser | 9 | |

Director's scores (/60): paper 53, clay 45, watercolour 41. Why the winner won is generalisable: it made the learning goal (colour) pop by keeping the world matte and pale; it kept the child's line recognisable; one limb idea served all places; its layers were separate sprites that could move (the clay scenery was a frozen plate per aspect ratio). Grafted from the losers: eyelids and blink, a sleeping moon, the watercolour's wet-front mixing and per-place relighting.

What the three critics caught in the document, before any code:
- Child: every finger lift made an instant birth, so frantic tapping would flood the screen -> a short wet window joins strokes, births at least 0.4 s apart, at most two at once. The book silently deleted creations against its own promise -> a cap with kind retirement of the least-loved first. A resting palm counted as a painting finger -> a "rest" rule.
- Art: the hero creature in the winning stills came from an offline solver that would not ship -> the hero gate. Birth had lost its transformation -> wet paint lies flat and then peels off the page.
- Engineer (ran the engine's tests, timed image decode at 196 ms per full-size sheet): the scenery plan was about 34 blended full-screen layers per place -> at most 9 sheets in 5 planes, and overdraw redefined as total quad area over screen area so it could be measured on the Mac.

## Build phase in detail

| Stage | Minutes | Result |
|---|---|---|
| skeleton | 18 | tree, every signature, stubs, green build |
| streams (motion, voice, sound, art core, app shell, engine, menus and book, review tool, play, scenery, art toys, hero look, art places) | 10 to 75 | parallel; art places and toys started after the art core |
| hero judge 1 | 6 | **4.5 fail**: the creature was a filled cloud instead of the child's three loops (line 1.3x too thick), body texture 10x magnified, crossings like a bruise, gloss read as vinyl, faces smaller than in the stills |
| hero fix 1 | 65 | |
| hero judge 2 | 4 | **7.5 fail**: new stair-steps from the fix, dots still like billiard balls, hard rainbow stripes |
| hero fix 2 | 75 | |
| hero judge 3 | 4 | **8.5 pass** (remaining items polish only) |
| integrator | 147 | found a renderer crash only while rotating with the chooser open (buffers growing while the GPU read them; 109 growths traced in the first seconds) -> warm up all buffer room on the first frame; an audio exception Swift cannot catch |
| review: child / art / engineer | 5 / 7 / 27 | 8 pass / 8 fail / 7 fail |

## Polish phase in detail

| Stage | Minutes | Notes |
|---|---|---|
| fix streams: audio, ears (sound listening), character, book and mix, play, stage | 24 / 38 / 65 / 67 / 71 / 150 | the rotation fix (stage) was slowest; everyone waited |
| join | 206 | overloaded machine; repeated loops, traces and a soak |
| judge round 1 (art, child, motion, engineer) | 7 to 61 | |
| repair 1 | 65 | |
| judge round 2 | 5 to 45 | |
| repair 2 | 70 | |
| judge round 3 | 7 to 29 | |

## Score trajectories (/10, pass flag)

| Gate | art | child | motion | engineer |
|---|---|---|---|---|
| Hero gate (art only) | 4.5 -> 7.5 -> 8.5 pass | | | |
| Review after integration | 8 fail | 8 pass | (not judged) | 7 fail |
| Polish round 1 | 8.8 fail | 8.5 fail | 7 fail | 7.5 fail |
| Polish round 2 | 8.5 fail | 9 pass | 8 fail | 8.5 pass |
| Polish round 3 | 8.4 fail | 8.5 pass | 7 fail | 8 fail |
| Final round 1 | 8 fail | (not run) | 8.4 fail | 9 pass |

Read it this way: scores stall around 8 to 9; motion, judged for the first time in polish, was the strictest; each repair created a new regression (a landing animation added in one repair made every creature jump one frame in a journey, found by the next motion judge). After round 3 the remaining problems were returned in the result and fed into the final pass. Most open problems in later rounds were `visible` (1 to 4 per judge) and `polish` (3 to 9 per judge); there were no blockers after the review gate.

## What judges caught that tests did not

All of these were green in unit tests at the time:
- The hero no longer matched the child's drawing (visible only beside the target still at crops).
- A creature's ground shadow smeared over the colour-mix result, hiding the lesson.
- After rotation: a blank page, a band of the wrong layer and a ghost double image for about 1.4 s. Several rounds of fixes failed because two full stages could not both be drawn within the overdraw limit; the final fix snapshotted the old stage into one texture and cross-faded.
- One-frame sideways snaps of 9 to 16 pt mid-journey; a walk that went from 0 to 65 pt/s in one frame and stopped dead; feet sliding because the gait ran on a fixed clock while the body moved at constant speed.
- Wrong sound events (a splash when travelling to a dry place), read from the review tool's event log.
- A crash path found by an engineer judge's own fuzz harness (a creature asked onto the stage twice before its body grew).
- Overdraw at 6.34 screens against a limit of 6, found by the measurement tool right after a menu opened.

## Process mistakes worth not repeating

- A late owner decision could not reach a running integrator (`harness-limits.md`).
- A second simulator booted during tests aborted the app's audio and looked like a game crash (`shared-machine-rules.md`).
- The join was told to repeat loops many times on an overloaded machine and took 3.5 hours.
- Judging only from the offscreen review tool missed a screen the real app drew differently.
- Reusable prototype files lived only in a temporary scratch folder until the build copied them in.

## Numbers at the end

56 acceptance checks; about 190 package tests (core, motion and scene) plus app unit and UI tests; 54 sounds (50 effects, 4 beds), 25 of them reworked after a blind AI listener and measurement; 44 voice files plus 6 giggles; three places x three screen shapes of baked art, at most 9 sheets per place. The design document and the reports said plainly what had not happened: nothing had run on a real device, no child had played it and no person had listened to the sounds.
