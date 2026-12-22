# Build order: idea to finished build

Each step has inputs, one artefact, one gate and one owning skill. A step is finished when its gate passes, not when its work stops. Times are from the worked example (Scribble Friends, one run on a shared, heavily loaded Mac) and are only a rough guide.

## The pipeline at a glance

```
idea
 -> 1 concept (owner picks)
 -> 2 three or more rendered looks          } in parallel with: engine prototype,
 -> 3 look pick (owner) + art bible         }   motion prototype, feel prototype
 -> 4 DESIGN.md -> critics -> reviser
 -> 5 skeleton (everything compiles)
 -> 6 hero gate (loop, cap 4 rounds)
 -> 7 parallel streams (owned files)
 -> 8 integration (one owner of the whole tree)
 -> 9 judge loops (cap 3 rounds, then 2 for a finish pass)
 -> 10 done: registries updated, honest status
```

Steps 2 and 3 are one design phase; steps 5 to 8 are the build phase; step 9 is polish. Steps 1-4 produce documents and pictures only: changing your mind there costs minutes, after step 5 it costs hours.

## Step by step

### 1. Concept
- Inputs: the owner's request, the age band, the games-made registry.
- Work: learning goal first, then one core verb a child understands in about 10 seconds with no words, then a world. Pitch at least six as a matrix of goals x verbs x worlds.
- Artefact: the picked concept: learning goal, core verb, world, first-minutes script as a timed table (with sound and haptic columns), age-band constants table.
- Gate: the owner picks; the concept differs from every Built entry of the merged games-made registry in core verb and in learning goal or world; a mockup or abandoned entry is reused only by name or with a stated difference.
- Owner: `child-game-concept`.
- For challenge games (anything with timing or danger), add a feel prototype: pure deterministic simulation and headless bots at three skill levels, so difficulty is measured, not guessed.
- Common failure: a concept that is a toy for adults or needs reading. Cheap fix: abandon it. In the worked example a first concept was explored with a short workflow and dropped for a better audience fit; a few prototypes cost far less than building the wrong game.
- Worked example time: part of an hour of chat plus one stopped exploration.

### 2. Looks (three or more)
- Inputs: the concept, the first-minutes script, the styles-used registry, the five style axes.
- Work: one look agent per style, each rendering the SAME named scenes (for example the main place on a large tablet in landscape, a second place, a night or alternate state on a phone in portrait, a close-up of the main character, the learning moment, the main menu or chooser) at real device pixel sizes, criticising each image harshly and improving over at least three rounds (four in the worked example). In parallel: an engine prototype (pure, tested logic for the core verb, fed generated adversarial input) and a motion prototype (timelines in ms, rendered as frame strips).
- Artefact: per look: name, pitch, images, palette, techniques, reusable source files, and a forced weaknesses field.
- Gate: at least three looks; each pair differs on at least three of the five axes; none was shipped before; any close to an explored entry states its difference.
- Owner: `art-direction` (method), `code-made-art` (drawing), `motion-and-character-life` and `game-engine-architecture` (the parallel prototypes), `multi-agent-game-build` (running them).
- Common failure: three looks that are one look in three palettes; stopping at "good for code-made art".
- Worked example: five explore agents in parallel (three looks, engine, motion); about 1-2 hours for the whole design phase.

### 3. Look pick and art bible
- Inputs: all look outputs, opened as images.
- Work: a creative director opens every image, scores each look on six product-derived criteria out of 10 (first glance, charm for the age band, clarity of the learning goal, robustness to arbitrary player input, how it carries every place, running cost), justifies each score with what is visible in a frame, and writes a graft table (features from losing looks worth keeping: graft features, not styles).
- Artefact: score table, graft table, art bible (principle paragraph, ramps, palettes per place and time, light rig, planes, materials, faces).
- Gate: the owner picks the look. Show the same scenes side by side.
- Owner: `art-direction`.
- Worked example: 53, 45 and 41 of 60. The winner won because it made the learning goal (colour) stand out: the world stayed matte and pale and only the child's paint was saturated.

### 4. Design doc, critics, reviser
- Inputs: picked concept and look, engine and motion prototypes, graft table.
- Work: write one `DESIGN.md`. Then three read-only critics in parallel (child, art, engineer), each returning ranked, verified problems with the smallest fix. Then one reviser applies right fixes and may reject findings that add scope.
- Artefact: `DESIGN.md` with Part A (design, exact numbers), Part B (file contract: tree, shared vocabulary, per-file surface and may-call, streams and gates), Part C (numbered acceptance checks, each a number, a test or a named shot), honest status, open points, out-of-scope seams.
- Gate: no confirmed blocker left from the critics.
- Owner: `game-design-doc`.
- Worked example: critics caught, before any code, that frantic tapping would flood the screen with births, that a resting palm counted as a painting finger, that the planned scenery would overdraw far past budget, and that the hero character in the stills came from a solver that would not ship.

### 5. Skeleton
- Inputs: Part B of the doc, reusable prototype sources (copied into the repo first: scratch folders get cleared).
- Work: one agent creates the whole tree, writes every public signature with a minimal stub body (nothing that traps on a launch path), marks each with the owning stream.
- Artefact: a tree that builds and runs its (mostly empty) tests; a report listing every signature where it had to decide something.
- Gate: build and test commands succeed.
- Owner: `game-engine-architecture` (structure), `multi-agent-game-build` (prompt).

### 6. Hero gate
- Inputs: skeleton, target still of the hero moment.
- Work: the engine and look streams go first and make the hero moment from the shipping pipeline; the review tool renders it at the target's size; a judge compares side by side at full size and at crops of the hard parts (edges, crossings, face, limbs, material).
- Artefact: verdict per round (pass, score, ranked problems with file and fix).
- Gate: "a stranger would say the new one is as good as or better than the target". Cap at four rounds. Other streams may write logic but not tune looks until it passes.
- Owner: `render-judge-fix-loop`.
- Worked example: 4.5, 7.5, 8.5 (pass). Each fix created a new class of artefact; budget three rounds.

### 7. Parallel streams
- Inputs: skeleton report, `DESIGN.md`, hero gate result.
- Work: one stream per owned area. Typical set: core engine, character look, motion, art bake (a core pass first, then places in parallel), sound bake, voice, scenery, play and toys, app shell, review tool (shots, strips, films). Each stream owns named files or named parts of a shared file, re-reads before editing, keeps the tree compiling after each save, never edits another's file.
- Artefact: per stream a report: what ran with real results, deviations, unfinished items, images.
- Gate: each stream's own checks run and pass, or the failures are reported.
- Owners: the craft skills for content; `multi-agent-game-build` for ownership rules.
- Dependency trick: a stream that others wait on does the shared piece first and writes a marker file; the waiting stream starts on independent work.

### 8. Integration
- Inputs: all stream reports.
- Work: one agent owns the whole tree: regenerate assets, build with zero warnings, run all tests, render every named shot and film and open each, run on one phone and one tablet in both orientations, rotation loops, a soak (minutes of simulated play with memory flat).
- Artefact: every acceptance check marked passed, failed or not checked (with why).
- Gate: zero warnings; no crash in rotation and soak loops; every shot opened.
- Owners: `multi-agent-game-build`, `game-engine-architecture`.
- Worked example: integration found a renderer crash only seen while rotating with a menu open, an audio exception the language could not catch, and a decode hang after many rotations. No unit test had caught any of them.

### 9. Judge loops
- Inputs: newest frames, films with event logs, real-app screenshots, the code.
- Work: judges in parallel (art, child, motion, engineer; sound when audio changed), read-only, each verifying claims before reporting; between rounds one repair builder gets all open problems and fixes blockers and visible problems at the root.
- Artefact: verdicts with severities (blocker, visible, polish) and a logged score trajectory.
- Gate: no blocker and no visible problem, or the round cap is reached and the remaining problems are returned, not hidden. Cap: 3 rounds for polish, 2 for a finish pass.
- Owner: `render-judge-fix-loop`.
- Worked example: scores stalled around 8-9 for art and 7-8.4 for motion; the motion judge was the strictest judge; it never passed (7, 8, 7, then 8.4 in the finish pass); the loop ended at the round cap and its remaining visible problems were returned; every repair introduced a regression a later judge found. Polish took more than 8 hours.

### 10. Done
- Update the honest status in `DESIGN.md`.
- Add the shipped look to the owner's styles-used registry (`art-direction`) and the game to their games-made registry (`child-game-concept`), both kept outside the skill folder, so the next game starts elsewhere.
- Turn each judge finding into a numbered acceptance check so it cannot come back.

## What can run in parallel, what cannot

| Parallel | Serial (in this order) |
|---|---|
| Look agents, engine prototype, motion prototype, feel prototype | Concept before looks |
| Three critics | Critics before reviser |
| Streams after the skeleton | Skeleton before streams |
| Logic work in all streams during the hero gate | Hero gate before visual tuning |
| Judges within a round | Repair between rounds; integration before judges |

Keep heavy device-simulator work in one agent at a time on a shared machine (`multi-agent-game-build`, shared-machine rules).

## Going back

| Symptom | Go back to |
|---|---|
| Hero gate fails twice for the same reason | The look stream's pipeline (resolution, the flow of the main shape), not the concept |
| A judge finding keeps returning across rounds | Its structural cause (often a budget rule fighting a visual fix); change the structure |
| A task contradicts `DESIGN.md` | Do the task; correct the doc sentence the same day |
| The concept no longer excites anyone at step 3 | Step 1; it is still cheap |
