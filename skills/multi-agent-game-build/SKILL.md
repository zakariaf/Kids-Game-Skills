---
name: multi-agent-game-build
description: "Orchestrates a game build with many agents: look explorers, director, critics, skeleton, owned streams, hero gate, integrator, judge loops. Use when running or scripting a build with several agents or workflow stages. Not for the plan itself (game-design-doc) or one review (render-judge-fix-loop)."
license: MIT
---

# Multi-agent game build

Many agents can build one game well only if they never need to talk to each other: one document they all obey, a tree that compiles before anyone fills it in, files that each have exactly one owner, and gates where something that can see pictures decides whether the work goes on. This skill is the playbook for that: phases, prompts, schemas, ownership and the machine and harness rules that cost the worked run hours when they were missing.

**Scope boundary.** This skill owns the orchestration: phases, the prompt kit, report schemas, file ownership, shared-machine rules, harness limits, model roles and script patterns. What goes into the design document belongs to `game-design-doc`; how to judge frames, verdict severities and rubrics to `render-judge-fix-loop`; the look method and the styles-used registry to `art-direction`; the concept and age-band rules to `child-game-concept`; module layering and tests to `game-engine-architecture`; the overall build order to `kids-game-start`. Business and infrastructure work (payments, subscriptions, ads, accounts and login, online play, saving and syncing data, analytics, legal texts, store release) is not covered here and not forbidden: where a stream would touch one, write "Out of scope here; use your own skill for it." and give it its own stream with your own skill. **Variety:** the process is fixed, the look is not. Every run explores three or more looks chosen fresh for its game; the worked example's looks and stream names show the method, they are not a template.

## Rules that must hold

1. **One design document is the single source of truth, and it is written before any build agent starts.** It holds the decision, the art bible, the constants, a file contract (tree, shared vocabulary, per-file signatures, who may call whom, stream table) and numbered acceptance checks (`game-design-doc`).
   Why: parallel agents cannot negotiate. In the worked example nine-plus streams built one app from a document without exchanging a message; every conflict that did occur was a place where the document was silent.
2. **Design is three steps in this order: explore in parallel, one director decides, read-only critics attack, one reviser applies.** Explore = at least three look agents (each a different style, chosen with `art-direction`) plus the core-verb engine prototype and a motion prototype, all rendering real frames.
   Why: the document caught most of its worst problems before code existed. Critics found an instant-birth flood under frantic tapping, a book that silently deleted creations, a hero frame made by a solver that would not ship, and a scenery budget three times over the real draw cost (see `references/worked-run-scribble-friends.md`).
3. **The creative director opens every image before deciding, scores on a product-derived rubric and writes a graft table.** Say "open and look at every image below" in the prompt; pass image paths, never descriptions.
   Why: a director given only text reports picks the best-written pitch. The rubric and graft table are owned by `art-direction`.
4. **Critics are read-only, each has one lens (child, art, engineer at least), each verifies a claim by reading or running a small probe, and each returns a ranked list of confirmed problems with the smallest fix.** The reviser may reject findings that are wrong or add scope, and must say why.
   Why: unverified criticism sends builders after ghosts; a reviser that accepts everything inflates the game. The engineer critic's probes (engine tests run, image decode timed) are what turned "the scenery may be slow" into a number.
5. **A skeleton comes first: the whole tree, every public signature from the contract, stub bodies, and it builds and tests green.** Its report lists every signature where it had to decide something, and that report is pasted into every stream prompt.
   Why: streams compile against the skeleton, not against each other. Without it the first hour of every stream is spent inventing types the next stream also invents.
6. **Every file has exactly one owner at a time.** A stream may touch only its own files or the named parts of a shared file; it re-reads a shared file right before editing, keeps the tree compiling after each save, and never edits another stream's file (wait and retry, or build only its own target; report it if it persists). Public signatures change only by adding a compatible overload. See `references/ownership-and-shared-trees.md`.
   Why: unsynchronised agents editing one tree is the main way a parallel build destroys itself. These four rules kept nine streams and six fix streams in one tree with one recorded slip.
7. **Gate the hardest visual unit before anyone else tunes looks.** Render it through the shipping pipeline, judge it beside the target still, loop judge -> fix with a cap (4 rounds), and let other streams write logic but not tune visuals until it passes.
   Why: the target stills of a design phase often come from code that will not ship. In the worked example the first shipping render scored 4.5/10 against its target; it took three rounds (4.5, 7.5, 8.5) to pass. Every other art stream would have tuned against the wrong thing.
8. **After the streams, one integrator owns the whole tree.** It builds with zero warnings, runs every test, renders every named shot and opens it, runs the app on a private simulator set in both orientations, and reports every acceptance check as passed, failed, or not checked and why.
   Why: the worst faults of the worked run (a renderer crash only while rotating with a menu open, an audio exception Swift cannot catch, a blank page after many rotations) appeared only in the integrated app; no unit test and no single stream could see them.
9. **Polish runs as judge rounds with a cap: judges in parallel, then one repair builder that gets every open problem, then judges again.** Only blocker and visible problems must be fixed; polish is fixed when cheap and safe; the loop stops when no judge reports a blocker or visible problem, or at the cap (3 rounds; 2 for a final pass). Remaining problems are returned, not hidden. Severities and rubrics: `render-judge-fix-loop`.
   Why: every repair in the worked run introduced at least one new regression a later judge found, and scores stalled around 8 to 9; without severities and a cap the loop never ends.
10. **Every agent gets the same COMMON preamble, and every result has a schema.** The preamble carries the product, the owner's binding decisions, "never ask; choose sensibly and report your choice", the ownership rules, the shared-machine rules and the honesty rule. Every report lists the checks actually run, deviations, what is unfinished and what was not checked. See `prompts/common-preamble.md` and `templates/report.schema.json`.
    Why: agents in a workflow cannot ask anyone. A constraint that is not in the prompt does not exist for them; an unstructured report cannot be passed to the next stage.
11. **Put every constraint into the prompt up front and keep each stage short.** Agents cannot be messaged mid-run; a decision made after a stage starts applies only to the next stage. See `references/harness-limits.md`.
    Why: in the worked run the owner limited testing to the newest OS while the integrator was already running; the choice was to throw away three hours or let it finish the old plan.
12. **On a shared machine, only one agent at a time runs heavy simulator work, in a private device set it creates and deletes; nobody boots a second simulator while tests run.** See `references/shared-machine-rules.md`.
    Why: a "crash" at night in the worked run was the simulator's audio timing out while a second simulator booted. It cost a debugging round.
13. **Builders are told to look at their own pictures and prove every fix with a test or a picture; judges verify every claim before reporting it.**
    Why: the judges that compared frames caught what tests could not (a hero that no longer matched the child's drawing, a shadow over the colour lesson, one-frame snaps); a builder that never opened its renders called broken frames finished.
14. **Honesty is part of every schema.** Reports say what ran, what was seen, what was not checked; the design document carries an honest-status paragraph (what has not run on a device, which targets came from code that will not ship). Mac-measured timings are a lower bound, never quoted as device performance.
    Why: honest "not checked" lines are where the next gate was aimed. The hero gate exists because the director wrote that the hero stills came from a non-shipping solver.

## Workflow

1. **Prepare inputs.** The concept from `child-game-concept`, the styles-used registry and 3 to 5 look directions from `art-direction`, the owner's decisions so far. Write the owner-decisions block (`prompts/common-preamble.md`). Decide: workflow scripts, sub-agents, or one session (`references/without-workflows.md`).
2. **Design phase** (`references/phases.md` part 1, `examples/workflow-design.js`). In parallel: one look agent per direction (`prompts/look-agent.md`), the engine prototype and the motion prototype (both briefs in `prompts/look-agent.md`, last section). Then the director (`prompts/creative-director.md`) writes DESIGN.md. Then critics in parallel (`prompts/critic.md`), then the reviser (`prompts/reviser.md`). If the owner is reachable, show them the frames and score table before the director's pick is final.
3. **Copy everything worth keeping out of scratch into the repo** (prototype sources, target stills) as step 0 of the build. Scratch folders under temp locations can be cleared by a reboot.
4. **Build phase** (`references/phases.md` part 2, `examples/workflow-build.js`). Skeleton (`prompts/skeleton.md`) -> stop if it fails -> streams in parallel (`prompts/stream.md`) with the hero track (engine + hero look, then the hero gate loop) beside the other streams -> integrator (`prompts/integrator.md`) -> review gate: art, child, engineer judges in parallel (`prompts/judge.md`).
5. **Polish phase** (`references/phases.md` part 3, `examples/workflow-polish.js`). Turn the review findings into fix streams with separate ownership -> one join agent (an integrator) -> judges (art, child, motion, engineer; add sound if nobody has judged it) x up to 3 rounds with one repair builder between (`prompts/repair.md`). Log every round's scores.
6. **Final pass if needed.** A short list of remaining visible faults, one repair builder, judges x 2 rounds.
7. **Close.** Record the score trajectories and the remaining problems in DESIGN.md's honest status; turn every judge finding into a numbered acceptance check (`game-design-doc`); add the shipped look and the explored looks to the styles-used registry (`art-direction`).

Pick models by role, not by name (`references/models-and-effort.md`): a strong builder at high effort for builds and repairs; a judging model at medium effort for the director, critics and judges; a cheap model for summaries and mechanical reading. Escalate on failure: effort first, then model.

## Definition of done

- [ ] DESIGN.md exists with a file contract (tree, shared vocabulary, signatures, stream table with owned files and needs, gates) and numbered acceptance checks, and it passed critics and a reviser before the build began.
- [ ] At least three looks were rendered and the director's verdict cites frames it opened; the losers' best features are in a graft table.
- [ ] Every agent prompt contained the COMMON preamble with the owner-decisions block and "never ask; choose sensibly and report".
- [ ] Every agent returned a schema result with checks actually run, deviations, unfinished and not-checked items.
- [ ] The skeleton built and tested green before any stream started; its decided signatures went to every stream.
- [ ] Every file in the tree had one owner per stage; shared files were split into named parts.
- [ ] The hero gate passed (or hit its cap and the gap is written down) before look-tuning streams finished.
- [ ] One integrator reported every acceptance check as passed, failed, or not checked with a reason.
- [ ] Judge rounds ran with a cap; each round's scores and pass flags were logged; remaining problems are listed, not hidden.
- [ ] No two agents ran heavy simulator work at once; every private device set was deleted.
- [ ] Prototypes and target stills live in the repo, not only in scratch.
- [ ] Honest status updated: what has not run on a real device or been seen or heard by a person.

## Anti-patterns

- Starting builders from a chat summary instead of a written, critiqued design document.
- One look explored, or three looks that differ only in palette; a director who reads look reports but never opens the PNGs.
- Critics with write access, or critics whose findings are applied without a reviser who can say no.
- Streams that start before a compiling skeleton exists, then invent the same types twice.
- Two agents owning one file "carefully"; a stream fixing another stream's compile error in place.
- Tuning the look of many parts before the hardest visual unit has passed its gate.
- Several integrators; or no integrator, with each stream "integrating" its own part.
- An unbounded judge loop; a judge round where the repair builder silently drops findings it disagrees with instead of answering them with evidence.
- A three-hour agent at the end of a chain, so a late owner decision can only be applied by throwing it away.
- Two agents booting simulators at once, or using the owner's existing simulators; `shutdown all`, `erase all` or killing the simulator app.
- Judging only from the offscreen renderer when the real app draws a screen differently (the worked run's renderer drew a parents' card with the wrong rim); judges also look at real-app screenshots.
- Asking the owner questions from inside an overnight run; or, the reverse, making an owner-level choice (concept, look, third-party asset terms) silently without reporting it.
- Letting payments, accounts, online features or store release creep into a craft stream instead of naming them out of scope and giving them their own stream with your own skill.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done list | Always first |
| `references/phases.md` | Design, build and polish phases step by step: inputs, agents, outputs, gates, caps | Planning a run (steps 2, 4, 5) |
| `references/ownership-and-shared-trees.md` | One owner per file, named parts, re-read before edit, compile after save, ready markers, task-wins rule | Writing the stream table and stream prompts |
| `references/shared-machine-rules.md` | Private simulator sets, one heavy simulator user, no second boot during tests, scratch paths, nice, copy out of scratch | Before any agent builds or runs a simulator |
| `references/harness-limits.md` | What workflow agents cannot do (no mid-run messages), stage length, truncation, slowest-stream waits, failed agents | Designing stage boundaries |
| `references/models-and-effort.md` | Model and effort by role, escalation, the worked run's mapping as an example | Assigning models |
| `references/without-workflows.md` | The same process with sub-agents, or alone in one session with PROGRESS.md and the same gates | No workflow tool available, or a small game |
| `references/worked-run-scribble-friends.md` | Worked example: timeline, agents, wall-clock times, score trajectories, what each phase caught | Calibrating time and expectations; not a template |
| `prompts/common-preamble.md` | The COMMON preamble with owner-decisions block, rules and honesty | Every agent prompt |
| `prompts/look-agent.md` | Look agent brief, plus engine, motion and feel prototype briefs | Design phase, explore |
| `prompts/creative-director.md` | Director brief: open every image, score, graft, write DESIGN.md | Design phase, judge |
| `prompts/critic.md` | Critic brief with child, art and engineer lenses | Design phase, critique |
| `prompts/reviser.md` | Reviser brief: apply, reject with reasons, keep the contract consistent | Design phase, after critics |
| `prompts/skeleton.md` | Skeleton brief: whole tree, every signature, stubs, green build | Build phase, first agent |
| `prompts/stream.md` | Stream brief: owned files, needs, own checks, ready markers | Build and polish fix streams |
| `prompts/integrator.md` | Integrator and join brief: whole tree, shots, device set, loops, honest check table | After streams |
| `prompts/judge.md` | Judge wrapper: read-only, own scratch, severities, verify; per-lens lines | Hero gate, review gate, polish rounds |
| `prompts/repair.md` | Repair builder brief: every open problem, answer wrong findings with evidence | Between judge rounds |
| `templates/report.schema.json` | JSON schemas: builder report, fix report, look result, verdict | Every `agent()` call |
| `examples/workflow-design.js` | Claude Code workflow script: explore -> director -> critics -> reviser | Running the design phase |
| `examples/workflow-build.js` | Workflow script: skeleton -> streams with hero track -> integrate -> review gate | Running the build phase |
| `examples/workflow-polish.js` | Workflow script: fix streams -> join -> capped judge and repair rounds | Running the polish phase |

## Related skills

- `kids-game-start`: the overall build order this skill runs; start there in an empty folder.
- `game-design-doc`: the document every agent obeys, its file contract, stream table and acceptance checks.
- `render-judge-fix-loop`: the review harness, rubrics, verdict severities and round caps the judges use.
- `art-direction`: choosing the look directions the look agents explore, the scoring rubric and the styles-used registry.
- `child-game-concept`: the concept, age-band constants and child rules that go into every preamble.
- `game-engine-architecture`: the module layering that makes a compiling skeleton and parallel streams possible.
