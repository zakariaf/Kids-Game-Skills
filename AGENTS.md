# AGENTS.md

Guidance for **any AI coding agent** (Claude Code, Codex, Cursor, Copilot, Gemini CLI, Windsurf,
Cline, OpenCode, ...) making a children's game in a project that has these skills installed.

These skills follow the [Agent Skills](https://agentskills.io) open standard, so they work with any
agent that can read Markdown instructions, not only Claude Code.

## What these skills are

Each skill is a playbook at `skills/<name>/SKILL.md` (or `.claude/skills/<name>/SKILL.md` once
installed into a project) for one part of making a kids' game: the concept and age-band rules, the
look, drawing in code, runtime shading, motion, sound and voice, the engine, the design doc, review
by rendering, and running the build with many agents.

The **`description`** in each skill's frontmatter says *when* it applies. Most skills bundle
`references/` (deep dives), `examples/` (code samples), `templates/` (files to copy) and `scripts/`
(runnable checks).

## Platform

The skills were built and proven on **iOS and iPadOS with Swift and SpriteKit**. The concept, look,
design-doc and build-process skills are platform-neutral. The craft and engine skills keep their
rules on any stack, but their examples, templates and scripts are Swift: when the project uses
another engine or language (Godot, Unity, web, Flutter, Android), translate them to that stack and
never add Swift or Xcode to it. `kids-game-start` defaults to an iOS SpriteKit game only when no
platform is named; ask first if the project does not make it clear.

## How to use them

1. **Start at `kids-game-start`** when making a new game or when unsure which skill applies. It
   holds the house rules, the build order and the task-to-skill routing table.
2. **Match the task to a skill `description`.** If one matches, read that `SKILL.md` (and any
   reference it points to) and follow it, including its rules, anti-patterns and definition of done.
   Run the scripts it names.
3. **Nothing is done until it has been rendered and looked at.** Open the PNG, the strip, the film
   or the measured audio file before reporting a step as done.
4. **Method, not a look.** Render at least three distinct looks for a new game; never repeat a shipped style
   in the styles-used registry (`art-direction`), and state the difference from any explored one. Scribble Friends is a worked example, never a default.
5. **Stay in scope.** Business and infrastructure (payments, subscriptions, ads, accounts and login,
   online play, saving and syncing data, analytics, store release) are outside these skills. Where
   one touches play, write "Out of scope here; use your own skill for it." and use the project's
   own skill for that part. Do not add or remove such features on these skills' account.

## Intent → skill map

| When you are... | Consult |
|---|---|
| Starting a kids' game, often in an empty folder | `kids-game-start` |
| Pitching or tuning a game idea, age-band rules, touch sizes, no-fail play, accessibility | `child-game-concept` |
| Choosing or changing the look, writing the art bible | `art-direction` |
| Generating scenery, props, characters or textures in code | `code-made-art` |
| Writing a shader, fixing a render glitch or GPU cost | `shaders-and-rendering` |
| Adding or fixing an animation, a reaction, a pop or a jump | `motion-and-character-life` |
| Adding or fixing sound, music, voice or haptics | `sound-music-and-voice` |
| Setting up, restructuring or testing game code; performance; rotation | `game-engine-architecture` |
| Planning a build or writing the design doc | `game-design-doc` |
| Reviewing looks, motion or feel by rendering | `render-judge-fix-loop` |
| Running a build with many agents | `multi-agent-game-build` |

## Editing this repository

If you are changing the skills themselves, read [CONTRIBUTING.md](CONTRIBUTING.md) and run
`scripts/validate.sh` before committing.
