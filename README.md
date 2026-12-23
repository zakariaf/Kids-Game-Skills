<div align="center">

# Kids Game Skills

**Agent skills for making beautiful, original children's games, from an empty folder to a finished build.**

Concept · age-band design · art direction · code-made art · shaders · motion · sound and voice · engine · multi-agent build

[Agent Skills standard](https://agentskills.io) · [Contributing](CONTRIBUTING.md) · [AGENTS.md](AGENTS.md)

`11 skills` · `ages 3-5 and 6-9` · `built on iOS with Swift + SpriteKit` · `method for any engine` · `works with any Agent Skills agent` · `MIT`

</div>

---

Each skill is a short playbook that an AI coding agent loads **only when your task matches it**,
then follows: the rules, the workflow, the anti-patterns and a definition of done. Together they
take a kids' game from a one-line request ("a colour game for four-year-olds") to a built, reviewed game.

They teach **method and craft, never one look.** Every new game renders at least three distinct
visual styles before one is picked; a style already shipped is off the table, and one already
explored is allowed only with a stated difference. The game these
skills were distilled from is shown below as a worked example, not as a template.

Built on the [**Agent Skills**](https://agentskills.io) open standard, so the same files work in
**Claude Code, Cursor, Codex, Copilot, Gemini CLI, Windsurf, Cline, OpenCode** and more. The
multi-agent build is easiest with Claude Code workflows, and every step also runs in a single
session without them.

## Platform: built on iOS, Swift and SpriteKit

These skills come from **one native iPhone and iPad game written in Swift with SpriteKit**, and
that is the only stack they have been proven on. What that means for you:

| Part | Skills | Tied to Swift and iOS? |
|---|---|---|
| Concept, look, plan, build process | `child-game-concept`, `art-direction`, `game-design-doc`, `multi-agent-game-build` | **No.** The method does not depend on a language, engine or platform. A few small samples are still Swift (the child-rules table, build commands, the private-simulator rules for parallel agents); translate them like the rest. |
| Craft and engine | `code-made-art`, `shaders-and-rendering`, `motion-and-character-life`, `sound-music-and-voice`, `game-engine-architecture`, `render-judge-fix-loop` | **The rules are not; the code is.** Examples, templates and scripts are Swift (SpriteKit, `SKShader`, Metal, `AVAudioEngine`, Xcode, the iOS Simulator). On another stack your agent translates them. `shaders-and-rendering` has a [mapping to Metal, Godot, Unity and WebGL](skills/shaders-and-rendering/references/engine-mapping.md). |
| Start and routing | `kids-game-start` | **Defaults to iOS.** With no platform named, it plans an iPad-first iPhone and iPad game in SpriteKit. Name your engine in your first request to change that. |

**Not tried yet:** Godot, Unity, web (Phaser, PixiJS), Flutter and Flame, Android. Expect to port
the code samples and the render-and-review tool. If you build a game on another stack with these
skills, an issue or pull request with what you had to change is very welcome.

## Quick start

```bash
# Any agent (the open skills CLI places them where your agent expects them)
npx skills add zakariaf/Kids-Game-Skills            # all skills
npx skills add zakariaf/Kids-Game-Skills --list     # browse first
npx skills add zakariaf/Kids-Game-Skills --skill art-direction
```

```
# Claude Code plugin
/plugin marketplace add zakariaf/Kids-Game-Skills
/plugin install kids-game@kids-game-skills
```

Then open a fresh session in an empty folder and ask for a game, for example:

- *"Make an iPad game for a 4-year-old that teaches colour mixing."*
- *"Make a game for 7-year-olds about adding numbers, with something to build."*

`kids-game-start` takes it from there: it states its assumptions, checks your tools, and walks the
build order below, handing each step to the skill that owns it.

## Gallery

### Scribble Friends: the worked example

Scribble Friends is a drawing-and-colour game for ages 3-5 on iPad and iPhone. It was made with
these methods by Claude Code: the concept, the art (all drawn in code), the shaders, the motion,
the music and sound (all synthesised in code; voices by text-to-speech), the engine and the review
loops, by many agents working from one design doc. The images are frames rendered from the game;
one is a four-frame sequence and one is cropped.

Its cut-paper pop-up-book look is now in the styles-used registry, so your game will look
different. That is the point.

| | |
|---|---|
| ![The paper meadow with five painted friends above the paint pots](gallery/scribble-friends/01-meadow-friends-ipad.jpg) | ![Three wet scribbles just pulled out of the paint pots](gallery/scribble-friends/02-wet-scribbles-ipad.jpg) |
| The meadow: friends the child drew wave above the red, yellow and blue paint pots. | Three wet, glossy scribbles, a moment before each comes alive. |
| ![A red friend mixed with yellow becomes an orange friend](gallery/scribble-friends/03-colour-mix-red-yellow-orange-ipad.jpg) | ![The lagoon with friends that have grown fins](gallery/scribble-friends/04-lagoon-ipad.jpg) |
| Colour mixing in four frames: red and yellow swirl together into a new orange friend. | The lagoon: the same friends grow fins and swim past a paper whale. |
| ![The friends book with every friend on a pop-up card](gallery/scribble-friends/06-friends-book-ipad.jpg) | ![The place chooser with three doors](gallery/scribble-friends/07-place-chooser-ipad.jpg) |
| The friends book: every friend the child made, on its own pop-up card. | The place chooser: a door into the meadow, the lagoon or the night sky. |
| ![The night sky on iPhone with glowing friends](gallery/scribble-friends/05-night-sky-iphone.jpg) | ![The whole family of friends across the meadow on a phone held sideways](gallery/scribble-friends/08-meadow-panorama-iphone.jpg) |
| The night sky on iPhone: glowing antennae, a paper moon, hanging stars. | The whole family across the wide meadow on a phone held sideways. |

More detail in [gallery/scribble-friends/captions.md](gallery/scribble-friends/captions.md).

### Concept mockups: four more directions

> **Concept mockups drawn by code — not built games.** Each image is one still, rendered by a
> single Swift file with CoreGraphics and no image assets, to show how far apart games made with
> these skills can look. Each was put through the same art judge as a real build; the judge's open
> notes are part of the loop, and none of these is finished.

| | |
|---|---|
| ![Marble Machines concept mockup, iPad](gallery/concepts/marble-machines/ipad.jpg) | ![Bridge of Numbers concept mockup, iPad](gallery/concepts/bridge-of-numbers/ipad.jpg) |
| **Marble Machines** (concept mockup, not a built game). Lacquered wood and turned beech. Place ramps, a seesaw, a spring and a fan so the marble reaches the bucket. Cause and effect, simple machines. Ages 6-9. [Renderer](gallery/concepts/marble-machines/render.swift) · [iPhone](gallery/concepts/marble-machines/iphone.jpg) | **Bridge of Numbers** (concept mockup, not a built game). Felt and wool with blanket stitch. Drag number planks into the gap until they add up to the target, then test whether the bridge holds. Addition and number bonds. Ages 6-9. [Renderer](gallery/concepts/bridge-of-numbers/render.swift) · [iPhone](gallery/concepts/bridge-of-numbers/iphone.jpg) |
| ![Little Pond concept mockup, iPad](gallery/concepts/little-pond/ipad.jpg) | ![Singing Garden concept mockup, iPad](gallery/concepts/singing-garden/ipad.jpg) |
| **Little Pond** (concept mockup, not a built game). Back-lit stained glass with leaded cames. Add plants, snails, fish and frogs and watch the water clear. A living pond in balance. Ages 6-9. [Renderer](gallery/concepts/little-pond/render.swift) · [iPhone](gallery/concepts/little-pond/iphone.jpg) | **Singing Garden** (concept mockup, not a built game). Watercolour and ink on cold-press paper. Plant flowers on the sky's staff lines and a bee sings them as a tune. Pitch and melody. Ages 3-5. [Renderer](gallery/concepts/singing-garden/render.swift) · [iPhone](gallery/concepts/singing-garden/iphone.jpg) |

## How a game gets made

One chain of small artefacts, each one rendered and looked at before the next step starts.

| # | Step | Artefact | Gate | Skill |
|---|---|---|---|---|
| 1 | Concept | 6+ pitches, then one concept with a learning goal, a core verb and a first-minutes script | You pick; novelty check against games already made | `child-game-concept` |
| 2 | Looks | 3+ looks rendered as the same scenes at real device sizes | Differ on 3 of 5 style axes; none shipped before; explored ones only with a stated difference | `art-direction`, `code-made-art` |
| 3 | Art bible | Scores from rendered frames, a graft table, the art bible | You pick the look | `art-direction` |
| 4 | Design doc | `DESIGN.md`: design, file contract, numbered acceptance checks, honest status | Child, art and engineering critics find no blocker | `game-design-doc` |
| 5 | Skeleton | Whole tree, every signature, stub bodies | Builds and tests run | `game-engine-architecture` |
| 6 | Hero gate | The hero moment from the real pipeline beside the target still | As good as the target, at full size and in crops | `render-judge-fix-loop` |
| 7 | Streams | Owned files per stream: engine, look, motion, art, sound, voice, scenes | Each stream's own checks | craft skills, `multi-agent-game-build` |
| 8 | Integration | One agent owns the whole tree; every acceptance check marked | Zero warnings; every shot rendered and opened | `multi-agent-game-build` |
| 9 | Judge loops | Verdicts from art, child, motion, engineering and sound judges | No blocker left, or the round cap with what remains listed | `render-judge-fix-loop` |

Three choices stay with you: the concept, the look, and whether to accept the terms of any
third-party asset or voice provider for your audience. Agents decide the rest and report it.

## The skills

### Start here
| Skill | What it governs |
|---|---|
| `kids-game-start` | The front door: house rules, the build order, who decides what, and which skill owns each step. |

### Concept and design
| Skill | What it governs |
|---|---|
| `child-game-concept` | Learning goal, one core verb, the first-minutes script, age-band rules as named constants (3-5 proven, 6-9 guidance), play without failure, accessibility, the games-made registry. |
| `art-direction` | Exploring several distinct styles on five axes, scoring them from rendered frames, the art bible, and the styles-used registry. |
| `game-design-doc` | The one `DESIGN.md` many agents build from: first minutes, child rules, outcome tables, file contract, acceptance checks, honest status. |

### Art, motion and sound
| Skill | What it governs |
|---|---|
| `code-made-art` | Drawing scenery, props, characters and textures in code at build time: seeded shapes, one material function, colour ramps, coloured shadows, planes. |
| `shaders-and-rendering` | Runtime shading for 2D, SpriteKit first (with an engine mapping): what to bake and what to shade live, ramp shaders, warm-up, shader probes, overdraw, texture memory. |
| `motion-and-character-life` | Animation as pure timelines: beat tables, springs, a breathing idle, faces, Reduce Motion variants, motion lints. |
| `sound-music-and-voice` | Sound made in code and checked without ears: a sound palette, synth recipes, seamless loops, loudness gates, a blind AI listener, voice lines, haptics, mixing. |

### Engine and performance
| Skill | What it governs |
|---|---|
| `game-engine-architecture` | A pure core and a thin render layer, effects as data, layout from physical size, simulated-time play tests, imitated child input, rotation, frame budgets, soak. |

### Process and review
| Skill | What it governs |
|---|---|
| `render-judge-fix-loop` | Reviewing by rendering: named offscreen shots at device sizes, contact sheets, films with event logs, judge rubrics, severities, round caps. |
| `multi-agent-game-build` | Running the build with many agents: look explorers, a creative director, critics, skeleton first, owned streams, the hero gate, an integrator, judge loops. |

## Why every game comes out different

- **Two registries.** `child-game-concept` keeps the games already made; `art-direction` keeps the
  styles already shipped or explored. A new concept must differ from every built game in its core verb, and in its goal or world; a new look may not
  repeat a shipped one and must state its difference from an explored one. Each registry ships as a
  seed in the skill and is extended in your own copy outside it (`~/.kids-game-skills/`), so your
  second game sees your first.
- **Five style axes.** Medium or material, light, shape language, palette strategy, space or camera.
  Every game renders at least three looks that differ on at least three of them.
- **Worked examples are labelled.** Scribble Friends' numbers and code appear as one worked example;
  example code uses neutral names and rotates across styles.

## Left to you

These skills cover making the game itself. They do not cover these, and they do not forbid them:

- payments, in-app purchases and subscriptions
- ads
- accounts and login
- online and multiplayer play
- saving and syncing data, locally or in the cloud
- analytics
- privacy, legal and compliance texts
- App Store or Play release and store pages

Build them with your own skills; they combine cleanly. Where one touches play, for example a
parental gate in front of a purchase or a sign-in screen, the skills mark the spot with "Out of
scope here; use your own skill for it" and step aside. The engine skill keeps the seams clean: a
pure game core any save layer can plug into, and one effects sink any telemetry layer can implement.
Scribble Friends happened to be free and offline. That was its choice, not a rule here.

## Honest status

- The 3-5 age-band rules were proven by one built iPad and iPhone game. Most 6-9 rules are guidance
  not yet proven by a built game, and are marked so.
- Frame times measured on a Mac are a lower bound, not device performance.
- Sound is judged by measurement and an AI listener. A person listening is still recommended.
- Proven on one stack only: iOS and iPadOS, Swift, SpriteKit. The code examples are Swift; the
  method is meant to carry to other engines but has not been tried there yet (see [Platform](#platform-built-on-ios-swift-and-spritekit)).

## Repository layout

```
.
├── .claude-plugin/          # Claude Code plugin + marketplace manifests
├── .codex-plugin/           # Codex plugin manifest
├── AGENTS.md                # cross-agent entry file (intent → skill map)
├── skills/
│   └── <skill-name>/
│       ├── SKILL.md         # frontmatter (name, description, license) + the playbook
│       ├── references/      # on-demand deep dives
│       ├── examples/        # complete code samples
│       ├── templates/       # files to copy into a new game
│       ├── prompts/         # agent prompt kit (multi-agent-game-build)
│       └── scripts/         # runnable checks and tools
├── gallery/                 # the worked example and the concept mockups
├── scripts/validate.sh      # repository checks
├── skills.json              # machine-readable catalogue
└── README.md · CONTRIBUTING.md · LICENSE
```

## Validating

```bash
scripts/validate.sh                        # frontmatter, links, catalogue, sizes, privacy, skill shape
claude plugin validate . --strict          # plugin + marketplace manifests
```

## Contributing

Made a game with these skills? Your own registries (outside the skill folder) already keep it for
your next game. To share it, propose its concept for the games-made registry and its look for the
styles-used registry, so everyone's next game steers clear of both. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
