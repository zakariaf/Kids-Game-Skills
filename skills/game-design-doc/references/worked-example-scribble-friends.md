# Worked example: the Scribble Friends DESIGN.md

This is one worked example of the anatomy, from a game that was built with it: a native iPhone and iPad game for preschoolers (ages 3-5) in Swift and SpriteKit, where a child's scribble comes alive as a creature and mixing paint teaches colours. Read it to see the level of detail that let nine parallel streams build from one document. Do not copy its look (cut-paper pop-up book, now in the styles-used registry of `art-direction`), its places, its limbs, its palette or its timings. Excerpts are short and lightly generalised.

## Shape of the document

About 870 lines, about 126 KB. Header, then:

| Part | Sections | Notes |
|---|---|---|
| A (design) | A0 decision; A1 first two minutes; A2 child rules as constants; A3 art bible (A3.1 principle, A3.2 paint ramps, A3.3 palette per place and time, A3.4 light rig, A3.5 layers, planes and depth, A3.6 materials: what to reuse, what to fix, A3.7 faces); A4 interaction rules (paint sources, what a finished mark means, birth beat table, sizes and counts); A5 mixing table (all 21 cells); A6 the three places and the journey between them; A7 place chooser; A8 the creatures' book; A9 bedtime and waking; A10 grown-ups' corner, gate, language, accessibility; A11 voice lines; A12 sounds and music with a synthesis recipe per sound; A13 app icon; A14 performance budget | The game split this skill's A4-A6 into more sections because each moment was large. Same order, same parts |
| B (file contract) | B0 rules for everyone; B1 tree; B2 shared vocabulary; B3 package tables per target; B4 app target; B5 tools; B6 who builds what, with gates G1 and G2 | B3 and B4 hold real Swift signatures in a File, Responsibility, Public surface, Calls table |
| C (acceptance) | 56 numbered checks in 10 groups, then open points for the owner | The last two groups were added by reviews |

The header said: working title, platform and engine, "This document is the single source of truth. Part A is the design. Part B is the file contract. Part C is the acceptance checks. Where a number appears here, the code uses that number.", and a note that the prototype folder was scratch space, "so step 0 of the build is to copy what is reused into this repository."

## A0: decision, with evidence

> **Winner: Pop-up Picture Book.** Matte cut-paper dioramas with the child's scribbles as the only wet, glossy, saturated things on screen.

| Look | First glance | Charm for the age band | Colour clarity | Arbitrary scribbles | Carries 3 places | Running cost | Total /60 |
|---|---|---|---|---|---|---|---|
| Pop-up Picture Book | 9 | 8 | 10 | 9 | 9 | 8 | **53** |
| Clay and jelly | 8 | 10 | 8 | 6 | 7 | 6 | 45 |
| Living Watercolour | 8 | 7 | 6 | 7 | 7 | 6 | 41 |

Reasons were frame observations, for example: "In the watercolour frames the granulation mottles the blue and green bodies, and at night the friends lose saturation. In clay ... the mixing frame goes marbled-muddy." "Clay rolls every scribble into a similar fat knot." Cost was argued from architecture: the clay scenery was "a frozen 32-minute path-traced plate per aspect ratio (about 16 bakes); nothing in it can move", while paper sheets are separate sprites that can parallax and sway.

Graft table, excerpt:

| From | What | Why |
|---|---|---|
| Engine prototype | The whole scribble pipeline (body, face and limb planning, animator, hit testing) | 25 tests, 312 generated scribbles, runs on the device |
| UI prototype | Every timeline, layout rules | Already tuned over several rounds |
| Clay | Eyelids, blink, a single tooth, the bigger eye highlight | Paper faces were too alike |
| Watercolour | The wet front for mixing; characters re-lit by the place | Feel and light |

Honest status, as written then (paths removed):

> Nothing below has run on a real iPad. Frame-rate numbers are budgets, not measurements, until checks 42 to 45 are done on a device. The seven paper stills are the target look, but the friends in them came from an offline solver that does not ship. The shipped pipeline must earn that look at gate G1. There is no paper-look frame yet of birth, journey, opening, book, bedtime, gate or corner.

That last sentence is what the unseen-moments gate (G2) was built to answer.

## A1 and A2: tables of numbers

First minutes, two rows of about twenty-five:

| t | What the child sees | Sound, haptic |
|---|---|---|
| 4.8 | The first friend looks down at the paint tubs. The red tub is lifted 8 pt and wobbles once; this is the only hint. No hand, no arrow, no text | none |
| 4.8-12 | Nothing is asked. ... If nothing is touched for 8 s the friend walks to the tubs and peeks into the red one (repeats at most every 20 s, always silent) | none |

Child rules, two rows:

| Rule | Value |
|---|---|
| Target size | Every child control has a hit area of at least 131 pt, which is 20.1 mm on the tightest screen. Drawn size may be smaller; hit area never is |
| Tap | Path under 0.8 cm. On the top toys and in overlays: starts and ends inside the same hit area within 3 s (small hands press and hold) |

Its rules table also listed things the game chose not to have (purchases, accounts, network, tracking). Those were that game's choices: its owner wanted it free and offline. In a new doc they go in Owner decisions, not in the child rules.

## B0 and B6: the contract

B0, layering bullet (module names as in the game):

> Layering, strictly downward: `App -> World -> ScribbleKit -> ScribbleCore`; `World -> ToyMotion`. `World` and below import no UIKit, SwiftUI, AVFoundation, CoreHaptics or CoreMotion, so the macOS review tool and `make test` can run all of them. Rules that need a test live in a package, never in `App`. Only one file touches `UITouch`. Only one touches CoreMotion. Only one folder touches audio. Only one folder touches the file system.

B6 streams:

| Stream | Files | Needs from others |
|---|---|---|
| 1 Engine | pure core, its changes, tests | nothing |
| 2 Friend look | shader kit for the hero creature | the flow-data layout from stream 1 |
| 3 Motion | timelines, layout, rules and their tests | shared vocabulary (B2) |
| 4 Art | the bake tool | manifest fields (B5), palette (A3.3) |
| 5 Sound | the sound bake tool | sound and bed case names |
| 6 World scenery | art store, quality tiers, sheet shader, place stage, world node, opening, bedtime | manifest, motion signatures |
| 7 World play | paint tubs, toys, cast, mixing effect, chooser, book, game scene | signatures in B3 |
| 8 App shell | the app target, grown-ups' screens, project file | scene and delegate signatures |
| 9 Proof | the review tool, acceptance run | scene public API |

Gate G1, the hero friend, in the doc's words: streams 1, 2 and the close-up shot go first; the close-up from the shipping pipeline is laid beside the target still; "grooves must follow the finger, a later stroke must visibly lie over an earlier one with no seam along the crossing, and the paint must read as wet gouache, not vinyl." Stream 7 "may write logic but does not tune looks until G1 passes. If it fails twice, the fix is more texture resolution or a better flow plane, not a different look."

What happened: the judge scored round 1 at 4.5 (line 1.3 times too thick so loops closed into a lump, texture ten times magnified, crossings like a bruise, gloss like vinyl), round 2 at 7.5 (the fixes made new artefacts: stair-steps, hard stripes), round 3 at 8.5, pass. Budget three rounds; each fix creates a new class of artefact.

Ordering trick: stream 1 made the one change stream 2 needed first and wrote a marker file; stream 2 started with limbs and face and waited for it.

## Part C: how checks read

- Numeric look rule: "friends are the most saturated things on screen. Measured with a friend mask pass: mean HSV saturation of friend pixels is at least 0.25 higher than of scenery pixels."
- Strip: "`birth_strip` (12 frames at the times in A4.3) shows, in order: flat wet scribble, squash, peel and stretch with droplets and a detached shadow, legs, arms, landing squash, eyes closed, one eye, both eyes, breath, giggle, wave."
- Motion: "a 1 ms scan finds no step larger than 6 % of range in one 60 fps frame on every camera, light and dusk track, and none larger than 35 % on any other track."
- Probe: "renders every shader in the app to an offscreen sprite and fails if any comes out plain white (SpriteKit's silent sign of a compile error)."
- Honest performance: "The times are a lower bound only and are never quoted as iPad performance."

Groups: Build and rules; Layout and touch; Scribbles and friends; Colour; Motion; Places, chooser, book, bedtime; Grown-ups, language, accessibility; Performance (on the device; not provable from the Mac); **Small hands (added after the child review)**, checks 47-52; **Look and shaders (added after the art and engineering reviews)**, checks 53-56.

Open points listed the final name, who makes the voice files in two languages, the default session length, and one release item (out of scope here; use your own skill for it).

## What the critics changed before any code

Three read-only critics (child, art, engineer) returned ranked problems with evidence and the smallest fix:

- Child: every lift made an instant 3.9 s birth, so frantic tapping flooded the screen. Fix: a 0.9 s wet window that joins marks into one creature, births at least 0.4 s apart, at most two at once. A resting palm counted as a painting finger. Fix: the "rest" rule in A2.
- Art: the hero creature in the stills came from a solver that would not ship. Fix: gate G1 before visual streams tune. Depth of field existed only in an offline bake. Fix: a pre-blurred quarter-resolution copy per sheet.
- Engineer (ran probes): the prototype scenery was 17 full-screen sheets, about 34 blended layers with shadows, and the renderer shades whole quads. Fix: at most 9 sheets in 5 planes and an overdraw cap measured as quad area over screen area.

After the build, judges found more (a shadow drawn over the colour lesson, crowding on a phone held sideways, dead touches just after a journey, slow presses ignored). Each became a numbered check and, where it changed a number, an edit to Part A.

## What not to copy

The paper look, the violet shadow ink, the pleated limbs, the three places, the creature counts, the 3.9 s birth, the tempos and keys, the gate digits, the languages, and the game's business choices. Copy the anatomy, the habit of numbers with names, the gates, and the way checks grow.
