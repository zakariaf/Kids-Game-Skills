# Glossary

Words the game skills share. Each entry names the skill that owns the idea.

| Term | Meaning | Owner |
|---|---|---|
| Acceptance check | A numbered line in `DESIGN.md` Part C that is proven by a number, a test, or a named shot with its visible contents listed. Judge findings become new checks. | `game-design-doc` |
| Age band | The target age range (3-5 or 6-9) whose rules are written as named constants shared by code and tests. 3-5 is proven by a built game; 6-9 is guidance. | `child-game-concept` |
| Art bible | The look written down: a principle paragraph of constraints (including the one thing allowed to shine), colour ramps, palettes per place and time with every hex, the light rig, planes, materials, faces. | `art-direction` |
| Bake | Making art or sound at build time with a tool that is never shipped, deterministic from seeds. | `code-made-art`, `sound-music-and-voice` |
| Calm variant | The Reduce Motion version of a timeline: same story, small movement. Every big moment has one. | `motion-and-character-life` |
| Creative director | The agent that opens every look image, scores the looks, writes the graft table and the design doc. | `multi-agent-game-build` |
| Critic | A read-only agent with one lens (child, art, engineer) that returns verified problems with the smallest fix. | `multi-agent-game-build` |
| Cue | A named event on a timeline (a sound, a haptic, a voice line) emitted once when time passes it, so a frame hitch never drops or doubles it. | `motion-and-character-life` |
| Director | A choreography written as a pure function of time: total length, tracks, cues, calm variant. Rendering asks it "where is everything at t ms". | `motion-and-character-life` |
| Effects sink | One delegate through which the pure core sends everything outward (sound, haptics, voice, events), so tests and tools can record it. | `game-engine-architecture` |
| File contract | `DESIGN.md` Part B: the tree, shared vocabulary, each file's responsibility, public surface and what it may call, and which stream owns it. | `game-design-doc` |
| Film | An MP4 of scripted play rendered offscreen with drawn fingers and an `events.txt` log of sounds, voice and haptics, so motion and timing can be judged. | `render-judge-fix-loop` |
| Games-made registry | List of games already built or explored with their core verb, learning goal and world. A new concept must differ. | `child-game-concept` |
| Graft table | Features taken from losing looks into the winner (an eyelid blink, a relighting idea). Graft features, not styles. | `art-direction` |
| Hero gate | Before streams tune visuals, the shipping pipeline must make the hero moment as well as the target still, judged side by side at full size and at crops. | `render-judge-fix-loop` |
| Honest status | A line at the top of `DESIGN.md` and in every report saying what has and has not been run, seen, measured or tried on a device or with a child. | `game-design-doc` |
| Integrator | The one agent that owns the whole tree after the streams: builds, tests, renders every shot, runs device, rotation and soak loops. | `multi-agent-game-build` |
| Judge | A read-only reviewer (art, child, motion, engineer, sound, hero gate) that returns a verdict. | `render-judge-fix-loop` |
| Look | One visual style rendered as the standard set of scenes. At least three per game. | `art-direction` |
| Overdraw (in screens) | Sum of the on-screen area of every drawn quad divided by the screen area. A renderer that shades the whole quad pays for its empty parts too. | `shaders-and-rendering` |
| Owner | The person the game is for and who makes the three owner decisions: concept, look, third-party provider terms. | `kids-game-start` |
| Owner decisions block | Binding owner choices pasted at the top of every agent prompt so agents stop re-asking. | `multi-agent-game-build` |
| Plane | One depth layer of a scene (far, mid, near, ...) with its own parallax, shadow and blur values. A small number of planes gives depth. | `code-made-art` |
| Ramp | A colour as three stops (shadow, base, light) chosen by hand, used instead of multiplying by grey. | `code-made-art` |
| Repair builder | The single agent between judge rounds that fixes all blockers and visible problems at the root, or explains with evidence why a finding is wrong. | `render-judge-fix-loop` |
| Severity | blocker (crash, stuck child, broken picture at a named moment), visible (a parent or designer would notice), polish (only an expert would). A round passes with no blocker and no visible. | `render-judge-fix-loop` |
| Shot | A named, repeatable offscreen render of the real scene at a canonical device size (for example `close`, `night`, `chooser`). | `render-judge-fix-loop` |
| Skeleton | The whole tree with every signature and stub bodies, compiling before any stream starts. The file contract made real. | `multi-agent-game-build` |
| Soak | Minutes of simulated play with churn, run headless, checking that memory and counts stay flat. | `game-engine-architecture` |
| Soft twin | A quarter-resolution, pre-blurred copy of a layer, cross-faded in for depth of field or a hush, instead of blurring live. | `code-made-art` |
| Stream | One builder's owned slice of the work (files or named parts of a shared file) during the parallel build. | `multi-agent-game-build` |
| Strip | A contact sheet of N frames at named times (anchored on recorded events) used to judge a moment's motion and timing at a glance. | `render-judge-fix-loop` |
| Style axes | Five ways two looks can differ: medium or material, light, shape language, palette strategy, space or camera. New looks differ on at least three. | `art-direction` |
| Styles-used registry | Looks already shipped or explored. A new look avoids them. | `art-direction` |
| Verdict | A judge's structured result: pass, score 0-10, problems (severity, what, evidence, fix, file), what is good, what was not checked. | `render-judge-fix-loop` |
| Worked example | A real case shown to explain a method (here mostly Scribble Friends). Never a template or a default. | all |
