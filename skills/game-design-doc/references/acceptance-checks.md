# Part C: acceptance checks

Every check is one of three things: **a number** (with how it is measured), **a test** (named), or **a named shot** (with the visible contents listed). If it is none of these, it is not a check yet.

Checks are numbered once (1, 2, 3, ...) across the whole part, grouped under bold group names, and never renumbered. A report, a judge verdict or a stream prompt can then say "check 23 fails" and mean one thing for the life of the project.

---

## Kinds of check

| Kind | Form | Example (generic) |
|---|---|---|
| Measured number | Quantity, threshold, how and where it is measured | "In the `harbour` shot at 2360 x 1640, the mean value (lightness) contrast between each boat's outline and the water around it is at least 3:1, measured with a mask pass." |
| Contrast or colour fidelity | Ratio or percentage against named colours | "In the `night` shot, the better of body and rim of a purple character has a contrast ratio of at least 2.0 against each of the three background colours `#..`, `#..`, `#..`." / "Frame 5 of `mix_strip` shows the result colour within 6 % of the bible's ramp at the body mean." |
| Named test | Test file or case and what it asserts | "`LayoutTests`: for 14 screen sizes in both orientations every child hit area is at least `ChildRules.minTarget` in both directions, none overlap, all inside the safe area." |
| Named shot | Shot name, size, and the list of what must be visible | "`chooser` shot at all four sizes: three arches in world order, a character inside each, no text." |
| Strip | Shot name, frame count, times, visible order of events | "`arrival_strip` (12 frames at the times in A4): flat shape, squash, lift with detached shadow, legs, landing squash, eyes closed, one eye, both eyes, breath, wave." |
| Motion continuity | Scan step, frame rate, threshold per track kind | "A 1 ms scan finds no step larger than 6 % of range in one 60 fps frame on camera and light tracks, and none larger than 35 % on any other track. Every track starts and ends on its stated value." |
| Robustness corpus | Generated input count and the property that must hold for all | "`crowd` shot: 96 generated inputs; every result has its face fully on the body and at least two limbs; none is cut by the screen edge." |
| Determinism | Reproduction rule | "Every image under the art folder is reproduced byte-for-byte by `make assets` on the same machine." |
| Probe | What is rendered and the failure sign | "`ShaderProbeTests` renders every shader offscreen and fails if any comes out plain white." |
| Architecture grep | Pattern and folders | "The pure modules import none of the UI, audio, haptics or motion-sensor frameworks (grep)." |
| Calm variant | Same moment under Reduce Motion, with a bound | "`rm_arrival_strip`: the character's centre moves less than 4 pt across the strip." |
| Device-only | Labelled, with the instrument | "On the target device (not provable on the desktop): 5 characters awake for 60 s with continuous five-finger input, at least 58 fps average, no hitch over 33 ms after the opening." |
| By-eye gate | Gate name, frames attached, who signs | "Hero and unseen-moments gates (B5) are signed off by eye with the frames attached." |

A grep check enforces an architectural constraint the project chose. If an owner decided, for example, that this game has no network code, a grep for networking APIs is a fine check of that choice; it is the project's own constraint, written in Owner decisions, not a rule these skills impose. Out-of-scope mechanisms themselves get no checks here.

---

## Wording rules

1. **Name the instrument.** Test name, shot name, measurement pass, tool. "Is smooth" has no instrument.
2. **State the threshold and the unit.** "Under 50 ms", "at most 3 pt per frame", "at least 0.25 higher".
3. **List what the picture must show, in order for a strip.** A judge then checks a list, not a feeling.
4. **Give the screen size or sizes.** Looks and layouts break at one size and not another; the worked example's crowding bug appeared only on a phone held sideways.
5. **One claim per check where possible**; a group of closely tied assertions in one test may share a number.
6. **Say where it can be proven.** "On the device", "on the desktop (lower bound only)", "by eye with frames attached".
7. **Tie it to the rule it proves**: "(A2)", "(A4 grouping window)". A check without a rule is either a missing rule or an unneeded check.

## Weak vs strong

| Weak | Strong |
|---|---|
| The birth animation looks good | `birth_strip` (12 frames at the times in A4) shows, in order: ...; test: animator length of birth equals `BirthDirector.total` |
| Characters stand out from the background | The focus measure the art bible chose, measured with a mask pass in every place shot: for example outline contrast of subject against its surround at least 3:1, or mean saturation of subject pixels at least 0.25 above scenery |
| The game is responsive | Finger lift to first visible answer under 50 ms on the device; desktop timing recorded as a lower bound |
| No crashes on rotation | A loop of 30 rounds of 6 rotations with the chooser open passes without a crash; vertex room warm-up holds at least twice the fullest frame (test) |
| Sound is not too loud | Every effect under -6 dBFS peak; every bed passes the seam test; nothing louder than the bed plus 10 dB (A2) |
| Works for small hands | Forty taps in 10 s on empty canvas: at most two births run at once (test); a still finger at the edge becomes a rest after 1.5 s (test) |

## Groups

Typical groups, in this order: Build and rules; Layout and touch; The core verb (what the child makes or does); The lesson; Motion; Places and scenes; Grown-ups, language, accessibility; Performance (device); then the groups added by reviews, each titled with its source, for example **Small hands (added after the child review)** and **Look and shaders (added after the art and engineering reviews)**.

## Growing checks from findings

Every confirmed finding from a critic or a judge becomes a check before it is fixed, so the fix is proven and cannot quietly regress.

| Finding (as reported) | Check added |
|---|---|
| "Frantic tapping makes a birth per lift; the screen floods with noise" | Test: forty taps in 10 s give at most two concurrent births, and the shared hush starts only from zero |
| "A ground shadow is drawn over the lesson rosette" | Shot `mix_strip`: frames 5-7 show the rosette with nothing drawn over it; test: no character's body box lies inside an open rosette |
| "Dead touches for a moment after arriving in a place" | Test: during and right after a transition, a touched prop answers with its sound, a bare page ticks |
| "Slow presses on a top toy are ignored" | Rule value changed in A2 (1.5 s to 3 s) and test: a press of 2.5 s still opens it |
| "A shader silently compiles to white" | Probe test over every shader in the app |

Rules: append to the end, in a group named for the review; change the doc's rule in Part A if the finding changes a number; keep findings that were rejected in a short note with the reason, so the next round does not raise them again.

## Status at integration

The integrator reports every check with one of: **passed** (what was run, the result), **failed** (what was seen), **not checked** (and why: needs a device, needs a person, tool missing). No check is silently skipped. Device-only checks stay "not checked" until a device run, and the honest status at the top says so.

## How many

The worked example ended with 56 checks for a game with three places and one core verb. A smaller game may need 25. Fewer than about 15 usually means moments, sizes or the calm variants are unchecked; more than about 80 usually means checks are restating tests one by one rather than naming the test.
