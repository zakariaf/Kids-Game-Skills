# Phases: design, build, polish

Three phases, each a separate run (a separate workflow script, or a separate block of a session). Between phases the owner can look, decide and change the next prompt; inside a phase nobody can (see `harness-limits.md`). Numbers in brackets are from the worked example (`worked-run-scribble-friends.md`) and are a rough guide only.

```
DESIGN   explore (parallel) -> director -> critics (parallel, read-only) -> reviser       [~2.3 h, 10 agents]
BUILD    skeleton -> streams (parallel) + hero gate loop -> integrator -> review gate     [~7 h, 23 agents]
POLISH   fix streams (parallel) -> join -> [judges (parallel) -> repair] x <= 3           [~10.5 h, 21 agents]
FINAL    repair -> [judges -> repair] x <= 2   (only if visible faults remain)            [~3.7 h, 8 agents]
```

---

## Part 1. Design phase

Output: one design document (DESIGN.md) that has survived criticism. Code written here is prototype code; what is worth keeping is listed in the document's reuse table and copied into the repo at the start of the build.

### 1.1 Explore (all in parallel)

| Agent | Count | Brief | Returns |
|---|---|---|---|
| Look agent | 3 to 5, one per look | `prompts/look-agent.md` | name, pitch, images, palette, techniques, files, weaknesses |
| Engine prototype | 1 | core verb as a pure tested package + offscreen demo (`prompts/look-agent.md`, engine section) | algorithm, constants, public API, test results, timings, weak cases, contact sheet |
| Motion prototype | 1 | UI and motion as timelines in ms, rendered as frame strips, calm variants (`prompts/look-agent.md`, motion section) | timelines, layout rules, strips |
| Feel prototype | 0 or 1 | challenge games only: grey-box rules + headless bots at three skill levels | constants, bot results, generator rules |
| Platform facts | 0 or 1 | a new engine or platform: what it really does, each fact marked TESTED or UNTESTED | fact list |

Rules:
- The look directions are chosen with `art-direction` (at least three, each differing on at least three of five style axes, none already shipped, explored ones only with a stated difference; see the styles-used registry). The workflow script receives them as data; it never hard-codes a house style.
- Every look agent renders the same shot list at real device pixel sizes and critiques its own frames for 3 to 4 rounds. Same scenes, same generated player input, so the director compares like with like.
- The engine prototype is a deliverable in its own right: in the worked example it became the shipping core package almost unchanged. Brief it with adversarial input classes and property assertions (`game-engine-architecture`).
- The slowest explorer holds back the director. In the worked example most explorers finished in 40 to 60 minutes and one look took 1 h 45 min. Give look agents a round count, not "until perfect".

### 1.2 Direct (one agent)

`prompts/creative-director.md`. Opens every image, the engine contact sheet and the motion strips; scores each look on the six product-derived axes (`art-direction`); picks one; fills a graft table (features, not styles); writes DESIGN.md with Part A (design), Part B (file contract) and Part C (acceptance checks) as `game-design-doc` describes, including an honest-status paragraph. If the owner can be asked, the pick is theirs: run the director in two steps (score and recommend; then, after the owner picks, write the document).

### 1.3 Critique (parallel, read-only)

`prompts/critic.md`. At least three lenses: child (as the child and as a tired parent), art (would it still look like programmer art; would places feel like recolours), engineer (contradictions, missing contract pieces, things the engine cannot do, unmeasurable checks, cost). Each verifies by reading or a small probe and returns a ranked list of confirmed problems with the smallest fix. Add a sound lens or a motion lens if the game leans on them.

### 1.4 Revise (one agent)

`prompts/reviser.md`. Applies the right fixes, rejects wrong or scope-adding ones with a reason, keeps the file contract consistent (every renamed type renamed everywhere), edits only DESIGN.md. Returns what changed, what was rejected and why, remaining risks.

Gate to leave the phase: the document passes the `game-design-doc` checker (if you use it), and every critic finding is either applied or rejected with a reason.

---

## Part 2. Build phase

Output: one game that builds, runs and has every acceptance check marked passed, failed or not checked.

### 2.0 Copy out of scratch
First action of the skeleton agent: copy reusable prototype sources and the target stills into the repo (paths come from the document's reuse table). Scratch folders in temp locations can be cleared by a reboot; after this step the build depends on nothing outside the repo.

### 2.1 Skeleton (one agent, strong builder, high effort)
`prompts/skeleton.md`. Every folder and file of the contract exists; every public and internal signature is written exactly with a minimal stub body (empty behaviour, never a crash on a launch path); `TODO(<stream>)` markers; package build, tests, any generator and a generic simulator build run green. Its report lists every signature where it had to decide something. The script stops if the skeleton fails (`if (!skeleton) throw`). [18 min]

### 2.2 Streams (parallel)
`prompts/stream.md`. One stream per row of the document's stream table. Each prompt gets: COMMON preamble, stream name, owned files, what it needs from others, which acceptance checks it owns, and the skeleton report (truncated, about 9000 characters).

Two kinds of ordering help:
- **Ready markers.** When stream B needs one early result of stream A (in the worked example, the look stream needed the engine's flow data), A does that change first and writes a marker file (`<scratch>/<A>/READY_<thing>`); B starts with work that does not need it and waits for the marker.
- **Tracks.** Group dependent streams into an async track and run tracks in parallel: a hero track (core engine + hero look, then the hero gate loop), an art track (core bake first, then two or more bakes in parallel on top of it), and all independent streams (motion, sound, voice, scenes, app shell, review tool).

Typical stream list (rename to your game; the worked example had nine plus voice): core engine; hero look (character shading); motion; art bake core; art bakes per place or per toy set; sound bake; voice; scenery and stage; play logic (touch, rules, scene); menus and toys; app shell (audio engine, haptics, settings, platform glue, UI tests); review tool (offscreen named shots, films, measurements; `render-judge-fix-loop`). Streams took 10 to 75 minutes each in the worked example.

### 2.3 Hero gate (loop, cap 4)
The hardest visual unit (usually the main character close-up) rendered through the shipping pipeline, judged beside the target still at full size and at crops. Loop: judge (verdict schema) -> pass? stop : one fix builder with the ranked problems and the list of what is good ("keep what is good") -> judge again. Judges receive all earlier verdicts. Other streams may write logic but do not tune looks until it passes. Budget three rounds: each fix introduces a new class of artefact. [4.5 -> 7.5 -> 8.5 pass; judges 4 to 6 min, fixes 65 to 75 min each]

### 2.4 Integrator (one agent owns the whole tree)
`prompts/integrator.md`. Generate assets, build with zero warnings, run all tests, render every named shot and open each, run on a private simulator set (one phone and one tablet, both orientations), play through UI-test coordinates, look for console errors, shader failures, crashes and memory growth, delete the set, report every acceptance check. [2 h 30 min]

### 2.5 Review gate (parallel judges)
Art, child and engineer judges (`prompts/judge.md`), read-only, each with its own scratch folder. Their findings become the polish phase's fix streams. [art 8 fail, child 8 pass, engineer 7 fail; 5 to 27 min]

---

## Part 3. Polish phase

### 3.1 Fix streams (parallel)
Group the review findings by the files they touch, so each group becomes a stream with separate ownership (in the worked example: play, stage, book-and-mix, character, audio, sound listening). A shared file is split into named parts ("GameScene.swift except warm-up and size-change handling, which belong to stream stage"). Order dependencies inside a stream: "FIRST, quickly, because another stream waits: add `var castsShadow: Bool`". [25 min to 2 h 30 min; the slowest held the join back]

Rule for every fix stream: where the task asks for something different from the design document, the task wins; then correct the sentence in the document so document and game agree.

### 3.2 Join (one integrator)
Same as 2.4, plus whatever the fixes need proven: repeated rotation loops with menus open, a resource trace with the worst case loaded, a soak (memory flat over several minutes). Cap repetitions and give flaky checks a retry budget; on an overloaded machine a join that "repeats each test many times" can take hours. [3 h 26 min]

### 3.3 Judge rounds (cap 3)
Four judges in parallel: art, child, motion, engineer (add sound if the game leans on it and nobody has judged it). Severity per problem: blocker, visible, polish (`render-judge-fix-loop`). Script logic:

```
for round in 1..3:
  verdicts = judges(round, newest state)
  open = all problems; must = open where severity != polish
  log scores and pass flags
  if every judge returned and must is empty: stop
  if round == 3: log "remaining problems are returned, not hidden"; stop
  state = repair(round, open)
```

The repair builder gets every open problem from every judge in one prompt (`prompts/repair.md`). It fixes blockers and visible problems at the root, polish when cheap and safe, and answers wrong findings with evidence instead of code. [judges 5 min to 1 h; repairs 65 to 70 min]

Expect: scores stall around 8 to 9; the strictest judge may never pass (motion, in the worked example, scored 7, 8, 7, then 8.4 in the finish pass, and the loop ended at the round cap with its remaining visible problems returned); each repair creates a regression the next round finds. That is why the cap exists.

### 3.4 Final pass (optional, cap 2)
When a short list of visible faults remains after the cap, write them out by hand (from the last verdicts), give them to one repair builder, then judge with the lenses that still failed, up to 2 rounds.

---

## Out-of-scope stages

Store screenshots, store texts, web pages, signing and upload, purchase flows, sign-in, online services: not part of this process. Give each its own stage driven by your own skill; keep the craft streams free of them so a late business decision does not invalidate a running craft stage.
