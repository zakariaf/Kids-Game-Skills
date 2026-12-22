# Routing: which skill for which task

Match the task to one row and open that skill. If two rows match, the tie-breaks at the bottom decide. This table mirrors the repository's AGENTS.md.

## Intent to skill

| When you are... | Consult |
|---|---|
| Starting a kids' game, in an empty folder, or unsure where to begin | `kids-game-start` |
| Pitching, choosing or comparing game ideas | `child-game-concept` |
| Setting touch target sizes, finger counts, response times, no-fail rules for an age band | `child-game-concept` |
| Writing the first minutes, hints without words, a gentle ending | `child-game-concept` |
| Deciding how a concept is taught by cause and effect | `child-game-concept` |
| Accessibility policy (Reduce Motion, colour never the only signal, VoiceOver surface) | `child-game-concept` |
| Designing a grown-ups' area so it is clear to a parent and dull to a child | `child-game-concept` (what it guards is out of scope) |
| Checking a new idea against games already made | `child-game-concept` |
| Exploring visual styles, scoring looks, choosing a look | `art-direction` |
| Writing or changing the art bible (palette, ramps, light rig, planes, faces) | `art-direction` |
| Checking a look against styles already used | `art-direction` |
| Drawing scenery, props, characters or textures in code at build time | `code-made-art` |
| Seeds, style filters, a material function, colour ramps, layered shadows, soft-focus copies | `code-made-art` |
| Writing a runtime shader, fixing a white sprite or a render glitch | `shaders-and-rendering` |
| GPU cost, overdraw, texture memory, shader warm-up | `shaders-and-rendering` |
| Porting the rendering method to another engine | `shaders-and-rendering` (engine mapping) |
| Adding or fixing an animation, a reaction, a pop, a jump, a camera move | `motion-and-character-life` |
| Idle life, blinking, breathing, faces from a pose, calm variants | `motion-and-character-life` |
| Motion lints (no single-frame snaps, tracks start and end on value) | `motion-and-character-life` |
| Making sound effects or music in code, loops, loudness | `sound-music-and-voice` |
| Checking sound without ears (measurement, AI listener) | `sound-music-and-voice` |
| Voice lines, haptics, mixing, a robust audio engine | `sound-music-and-voice` |
| Setting up the code structure, module layering, effects as data | `game-engine-architecture` |
| Layout across phones and tablets, rotation, safe areas | `game-engine-architecture` |
| Simulated-time play tests, imitated input, determinism | `game-engine-architecture` |
| Frame budget, performance tiers, soak tests, crash classes | `game-engine-architecture` |
| Writing or fixing `DESIGN.md`, the file contract, acceptance checks | `game-design-doc` |
| Reviewing looks, motion, feel or sound by rendering shots, strips and films | `render-judge-fix-loop` |
| Running a hero gate or a judge round, writing verdicts and severities | `render-judge-fix-loop` |
| Planning or running a build with many agents, prompts, schemas, ownership | `multi-agent-game-build` |
| Working alone without a workflow tool, phase by phase | `multi-agent-game-build` |
| Payments, subscriptions, ads, accounts, online play, saving or syncing data, analytics, legal texts, store release | Out of scope here; use your own skill for it. |

## Rule ownership

A rule is stated once, in its owner skill. Others point to it.

| Rule or topic | Owner |
|---|---|
| Age-band constants, touch rules, no-fail, voice policy, accessibility policy, grown-ups' area pattern | `child-game-concept` |
| Games-made registry, novelty rule | `child-game-concept` |
| Styles-used registry, style axes, look scoring rubric, art bible | `art-direction` |
| Seeds, style filters, material function, ramps, bake, soft twins | `code-made-art` |
| Bake vs live line, shader gotchas, warm-up, probe, overdraw, texture memory | `shaders-and-rendering` |
| Directors, springs, cues, one owner per body, calm variants, motion lints | `motion-and-character-life` |
| Sound palette, synthesis, loops, loudness, listener protocol, voice pipeline, haptics, audio engine | `sound-music-and-voice` |
| Layering, effects sink, layout, simulated-time tests, determinism, rotation, frame budget, tiers, soak | `game-engine-architecture` |
| `DESIGN.md` anatomy, file contract, acceptance-check style | `game-design-doc` |
| Review harness, judge rubrics, verdicts, severities, round caps | `render-judge-fix-loop` |
| Phases, prompts, schemas, ownership, shared-machine rules, harness limits, model roles | `multi-agent-game-build` |
| Scope-boundary wording, build order, routing | `kids-game-start` |

## Tie-breaks

| Two skills seem to match | Choose |
|---|---|
| "Make the art" | Choosing or changing the look: `art-direction`. Producing pixels for an agreed look: `code-made-art`. |
| Baked art vs runtime effect | Static and lit once: `code-made-art`. Reacts to touch or time at runtime: `shaders-and-rendering`. |
| Animation vs shader effect | Position, scale, rotation, timing: `motion-and-character-life`. Per-pixel change: `shaders-and-rendering`. |
| Review vs build | Looking at output and writing verdicts: `render-judge-fix-loop`. Producing or coordinating output: `multi-agent-game-build`. |
| Plan vs concept | What the game is and how a child plays it: `child-game-concept`. Writing it down so many agents can build it: `game-design-doc`. |
| Touch sizes in the layout code | The numbers: `child-game-concept`. Computing layout from physical size: `game-engine-architecture`. |
| Voice lines | What a voice says and when (never nags): `child-game-concept`. Making and checking the audio: `sound-music-and-voice`. |

## Typical hand-off order for a new game

`kids-game-start` -> `child-game-concept` -> `art-direction` (with `code-made-art`) -> `game-design-doc` -> `multi-agent-game-build` (skeleton, streams, integration, using `game-engine-architecture`, `shaders-and-rendering`, `motion-and-character-life`, `sound-music-and-voice`) -> `render-judge-fix-loop` (hero gate, judge loops) -> back to `kids-game-start` step 10.
