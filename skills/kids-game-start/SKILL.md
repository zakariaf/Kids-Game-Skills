---
name: kids-game-start
description: "Routes a children's game project from idea to finished build: house rules, build order and which skill owns each step, for ages 3-5 and 6-9. Use when starting a kids' game, often in an empty folder, or unsure which game skill applies. Not for one craft step (its own skill)."
license: MIT
---

# Kids game: start here

A beautiful children's game is not one clever idea; it is a chain of small artefacts, each checked by looking at it before the next one starts. This skill is the front door: it sets the house rules, lays out the build order, says who decides what, and hands each step to the skill that owns it.

**Scope boundary.** This skill routes; it does not teach a craft. The concept and age-band rules live in `child-game-concept`, the look in `art-direction`, drawing in code in `code-made-art`, runtime shading in `shaders-and-rendering`, animation in `motion-and-character-life`, audio in `sound-music-and-voice`, code structure and tests in `game-engine-architecture`, the plan in `game-design-doc`, review in `render-judge-fix-loop`, and orchestration in `multi-agent-game-build`. These skills cover making the game itself: concept, child design, art, rendering, motion, sound, engine, performance and the build process. Business and infrastructure (payments, subscriptions, ads, accounts and login, online play, saving and syncing data, analytics, privacy and legal texts, store release) are not covered and not forbidden: where one touches play, write "Out of scope here; use your own skill for it." and carry on (see `references/scope-boundary.md`). Variety: these skills teach method, never a fixed look. Scribble Friends, the game they were distilled from, is a worked example, not a template.

## Rules that must hold

1. **Child first.** Every choice is judged by what a child of the target band sees, hears and can do in the first minute, the tenth and tomorrow. The age band (3-5 or 6-9) is fixed before the concept is pitched, and its rules come from `child-game-concept` as named constants the code and tests share.
   Why: in the worked example, the problems that mattered most (a resting palm blocking play, frantic tapping flooding the screen, a touch that did nothing) were child problems that no unit test asked about.

2. **Variety pledge.** Before the look is chosen, render at least three looks that differ on at least three of the five style axes (medium or material, light, shape language, palette strategy, space or camera), and reject any look already shipped (an S entry in the styles-used registry owned by `art-direction`); a look close to an explored entry or concept mockup needs a stated difference. A worked example is never a default.
   Why: a skill library that shows one finished game pulls every new game towards that game. The registry and the three-look rule are the counterweight.

3. **Honesty.** Every report and the design doc say what ran, what was seen, what was not checked and what still falls short. Proven and guidance are labelled apart: the 3-5 rules were proven by one built iPad and iPhone game; most 6-9 rules are guidance; frame times measured on a Mac are a lower bound, never device performance; sound judged by measurement and an AI listener is not a person listening.
   Why: the worked example's "honest status" line (the hero character in the winning stills came from an offline solver that would not ship) is what created the hero gate that caught the biggest look failure.

4. **Scope boundary, stated neutrally.** Business and infrastructure topics are the owner's, built with their own skills. Mark the seam in the design doc with "Out of scope here; use your own skill for it." Never write wording that mandates or forbids a business choice. Scribble Friends was free and offline: that was that game's choice, not a rule here.
   Why: someone else will build a game with purchases, accounts or saved progress; these skills must help them make it beautiful, not block them.

5. **The owner makes three decisions; agents make the rest.** The owner picks the concept, picks the look, and accepts or rejects the terms of any third-party asset or voice provider for their audience. Everything else: choose sensibly, write the choice down, report it. Put owner decisions in a binding block at the top of every agent prompt.
   Why: agents that ask stall an overnight run; agents that silently decide a taste question build the wrong game.

6. **Nothing is done until it has been rendered and looked at.** Every visual, motion and sound step ends in an artefact someone opens: a PNG at a real device size, a strip of frames, a film with an event log, a measured audio file. "It compiles" and "tests pass" are necessary, never sufficient.
   Why: in the worked example every one of the hero-gate failures, the floating shadows, the rotation blank page and the one-frame snaps was green in unit tests.

7. **One plan, one source of truth.** Build from one `DESIGN.md` (anatomy in `game-design-doc`). When a task and the doc disagree, the task wins and the doc sentence is corrected the same day, so doc and game agree.
   Why: many agents work without talking; the doc is the only thing they share.

8. **Gate the hard thing before fanning out.** Before parallel streams tune visuals, the shipping pipeline must reproduce the hero moment (usually the main character up close) as well as the target still. Streams may write logic meanwhile, not tune looks.
   Why: the worked example's hero gate scored 4.5, then 7.5, then 8.5 (pass) over three rounds; without it nine streams would have tuned against a look the pipeline could not make.

9. **A rule lives in one skill.** Each rule is stated once, in its owner skill (table in `references/routing.md`); other skills and the design doc point to it.
   Why: two copies of a number drift, and then two agents build to different numbers.

## Workflow

1. **Read the request and state assumptions.** In one short message, say what you will assume unless told otherwise, then proceed (do not wait for an answer unless one of the three owner decisions is needed). Default assumptions:
   - Platform: iPadOS and iOS, iPad first, both orientations.
   - Engine: SpriteKit with Swift packages (Swift 6 language mode for the game, a separate Mac-only tools package for build-time bakes and the review renderer, built in Swift 5 mode because the bakes share buffers between threads by hand; `game-engine-architecture/templates/ToolsPackage.swift`). If another engine is wanted (Godot, Unity, web), say so now: the method holds, the code examples are SpriteKit-first and `shaders-and-rendering` has an engine mapping.
   - Age band: ask if not given; 3-5 is the proven band, 6-9 is guidance.
   - Business and infrastructure: out of scope here; the owner's own skills handle them.
2. **Check tools** (`references/new-project-checklist.md` step 2): Xcode with a Swift 6 toolchain; `ffmpeg` (films for motion review, audio decoding); optional XcodeGen (generate the project instead of hand-editing it); optional audio-capable model for the blind-listener protocol; optional voice provider (its terms are an owner decision). Report anything missing and what it blocks.
3. **Set up the empty folder** with `references/new-project-checklist.md`: tree, `DESIGN.md` stub, styles-avoided and games-made sections copied from the registries (the seed in the skill plus the owner's own registry), `.gitignore`, first commit.
4. **Run the pipeline** in `references/build-order.md`, handing each step to its owning skill. Summary:

| # | Step | Artefact | Gate to pass | Owning skill |
|---|---|---|---|---|
| 1 | Concept | >= 6 pitches, then one picked concept with learning goal, core verb, first-minutes script, age-band constants | Owner picks; novelty check against games made | `child-game-concept` |
| 2 | Looks | >= 3 looks rendered as the same scenes at real device sizes, each with a weaknesses field | Differ on >= 3 of 5 axes; none shipped before; explored ones only with a stated difference | `art-direction`, `code-made-art` |
| 3 | Look pick and art bible | Scores /60 with frame observations, graft table, art bible | Owner picks the look | `art-direction` |
| 4 | Design doc | `DESIGN.md` parts A (design), B (file contract), C (numbered acceptance checks), honest status | Critics (child, art, engineer) find no confirmed blocker; reviser applied fixes | `game-design-doc` |
| 5 | Skeleton | Whole tree, every signature, stub bodies | Builds and tests run green | `game-engine-architecture`, `multi-agent-game-build` |
| 6 | Hero gate | Hero moment from the shipping pipeline beside the target still | Judge: as good as or better than the target, at full size and at crops | `render-judge-fix-loop` |
| 7 | Parallel streams | Owned files per stream (engine, look, motion, art bake, sound, voice, scenes, app shell, review tool) | Each stream's own checks run; tree compiles after each save | craft skills, `multi-agent-game-build` |
| 8 | Integration | One agent owns the whole tree; every acceptance check marked passed, failed or not checked | Zero warnings; all shots rendered and opened; rotation and soak loops survive | `multi-agent-game-build`, `game-engine-architecture` |
| 9 | Judge loops | Verdicts from art, child, motion, engineer (and sound) judges; repair between rounds | No blocker and no visible problem, or round cap reached with remaining problems listed | `render-judge-fix-loop` |
| 10 | Done | Honest status updated; new look added to the owner's styles-used registry, new game to their games-made registry | Definition of done below | this skill |

5. **Route side questions** with the table in `references/routing.md`. If a request is a single craft step (a shader, a sound, one animation), go straight to that skill.
6. **When a step fails its gate,** go back one step, not to the start: a failed hero gate is fixed in the look and engine streams, not by repicking the concept. Two failed rounds at the same gate mean a structural cause; look for it before a third round.
7. **Without a workflow tool,** run the same steps in one session phase by phase, with a `PROGRESS.md` holding the step, its artefact paths and its gate result (`multi-agent-game-build`, without-workflows reference).

## Decisions only the owner makes

| Decision | When | What to show the owner |
|---|---|---|
| Concept | End of step 1 | 6+ pitches as a table: learning goal, core verb, world, first 10 seconds, novelty note, risk |
| Look | End of step 3 | The same scenes in every look side by side, the score table, each look's weaknesses, the graft table |
| Third-party asset or voice provider terms | Before any bulk generation | The provider, what it will make, the terms clause that matters for the audience and use; keep assets swappable by file name |

Everything else is decided by agents and reported. A business choice (price, purchases, accounts, saves, release) is the owner's too, made outside these skills.

## What these skills leave to you

Out of scope here; use your own skill for it:
- payments, in-app purchases and subscriptions
- ads
- accounts, login and sign-in screens
- online and multiplayer play over a network
- saving and syncing data, local or cloud (the engine skill keeps a clean seam where a save layer plugs in)
- analytics and telemetry
- privacy, legal and compliance texts, including platform kids'-category requirements
- App Store or Play release, store pages and screenshots

Where one of these touches play (a parental gate before a purchase, a sign-in screen, a save slot), the design doc marks the seam with that line and the child-facing design around it stays in scope. See `references/scope-boundary.md`.

## Definition of done

- [ ] Assumptions stated at the start, including stack and age band; owner asked only for the three owner decisions.
- [ ] Concept picked by the owner from >= 6 pitches; novelty check against the games-made registry passed.
- [ ] >= 3 looks rendered as the same scenes; they differ on >= 3 of 5 axes; none was shipped before, and any close to an explored look states its difference; owner picked one.
- [ ] `DESIGN.md` has parts A, B, C, an honest status line, open points, and every out-of-scope seam marked with the neutral line.
- [ ] Skeleton compiled before any stream started; hero gate passed before streams tuned looks.
- [ ] Integration report lists every acceptance check as passed, failed or not checked (with why).
- [ ] Judge loops ended with no blocker or visible problem, or at the round cap with the remaining problems written down, not hidden.
- [ ] Every claim about device performance, real-child play or human listening is either measured on that target or labelled as not yet checked.
- [ ] The shipped look is added to the owner's styles-used registry and the game to their games-made registry (outside the skill folder), so the next game differs.

## Anti-patterns

- Starting to code the game before a look has been rendered and picked. Code then fixes the look by accident.
- Exploring "three looks" that are one look in three palettes. Count the axes.
- Copying the worked example's look, palette, places or numbers into a new game. Take the method, leave the tuning.
- Asking the owner about everything, or about nothing. Three decisions are theirs; the rest are yours to make and report.
- Writing a rule into the design doc or a skill that forbids or mandates a business choice. Mark the seam neutrally instead.
- Fanning out to parallel streams before the skeleton compiles and before the hero gate passes.
- Judging a moment from code or from a test result instead of from a rendered frame or film.
- Looping judge rounds without a cap, or fixing polish items while blockers remain.
- Quoting Mac frame times as device speed, or an AI listener's score as "sounds good to a child".
- Long single agents (hours) that cannot be corrected mid-run; keep stages short so a late decision costs little.

## Worked example: Scribble Friends (one example, not a template)

A painting toy for about age 3 (scribble a mark, it comes alive; colour mixing is the lesson), iPad and iPhone, SpriteKit, all art and sound made in code, voices from a TTS service. The run, in order: a first concept (a one-thumb "hold to rise" game) was explored cheaply and abandoned for a better audience fit; three looks were rendered (cut-paper pop-up book, clay and jelly, living watercolour) and scored 53, 45 and 41 of 60; a creative director wrote one `DESIGN.md` (56 acceptance checks) that three critics attacked before any code; a skeleton compiled; the hero gate passed on round three; nine-plus streams built in parallel; one integrator found crash classes no unit test had; four judges ran up to three polish rounds. Design took about 1-2 hours, the build several hours, polish more than 8 hours on a shared, loaded Mac. Its cut-paper look is now in the styles-used registry, so your game will look different. It happened to be free and offline; that was its owner's choice.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | House rules, pipeline summary, owner decisions, scope list, done | Always first |
| `references/build-order.md` | Every step: inputs, artefact, gate, owning skill, typical time, common failure, what runs in parallel | Planning the build or deciding what comes next |
| `references/routing.md` | Intent to skill table, rule-ownership table, tie-breaks | Unsure which skill applies |
| `references/scope-boundary.md` | The out-of-scope list, the exact neutral line, how to mark seams in a design doc | A business or infrastructure topic comes up |
| `references/new-project-checklist.md` | Empty folder to first commit: assumptions, tools, tree, `DESIGN.md` stub, registries | Starting in an empty folder |
| `references/glossary.md` | Shared words: director, cue, shot, strip, soft twin, plane, hero gate, stream, verdict and more | A term in another skill is unclear |

## Related skills

- `child-game-concept`: step 1, concept, age-band constants, games-made registry.
- `art-direction`: steps 2-3, look exploration, scoring, art bible, styles-used registry.
- `code-made-art`: drawing art in code for the looks and the final bake.
- `shaders-and-rendering`: runtime shading, GPU cost, engine mapping.
- `motion-and-character-life`: timelines, springs, character life, calm variants.
- `sound-music-and-voice`: sound palette, synthesis, loudness, listener protocol, voice.
- `game-engine-architecture`: skeleton, layering, layout, simulated-time tests, performance.
- `game-design-doc`: step 4, `DESIGN.md` anatomy, file contract, acceptance checks.
- `render-judge-fix-loop`: hero gate and judge loops, shots, strips, films, verdicts.
- `multi-agent-game-build`: running steps 2-9 with many agents, prompts and schemas.
