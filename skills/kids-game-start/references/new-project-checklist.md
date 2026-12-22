# New project checklist: empty folder to first commit

Follow in order. Each step ends in something you can check. This sets up the folder; the game is designed in the steps of `build-order.md`.

## 1. State assumptions (one message, then proceed)

Write to the owner, briefly:

```text
Starting a kids' game. Unless you tell me otherwise I will assume:
- Age band: <3-5 | 6-9>   (3-5 rules are proven by a built game; 6-9 rules are guidance)
- Platform: iPadOS and iOS, iPad first, both orientations
- Engine: SpriteKit with Swift packages; art and sound made in code at build time
  (say now if you want Godot, Unity, the web or another engine)
- Business and infrastructure (payments, accounts, ads, online, saving/sync,
  analytics, legal, store release): out of scope here; use your own skill for it.
I will ask you for three things only: the concept (from 6+ pitches), the look
(from 3+ rendered looks), and any third-party asset or voice provider's terms.
```

Only wait for an answer if the age band is unknown and cannot be inferred. Otherwise continue and report.

## 2. Check tools

| Tool | Check | Needed for | If missing |
|---|---|---|---|
| Xcode with a Swift 6 toolchain | `xcodebuild -version`, `swift --version` | Building, tests, the offscreen review renderer | Blocks everything on the default stack; ask the owner to install it |
| ffmpeg | `ffmpeg -version` | Films for motion review, frame extraction, audio decoding and spectrograms | Stills still work; motion and sound review are much weaker. Report it |
| XcodeGen (optional) | `xcodegen --version` | Generating the Xcode project from a `project.yml` instead of hand-editing it | Hand-maintain the project, or use a Swift package app target |
| Audio-capable model (optional) | Whatever your agent setup offers | The blind-listener protocol in `sound-music-and-voice` | Sound is judged by measurement only; say so in honest status |
| Voice provider (optional) | Owner's account, key only in an environment variable | Spoken lines | Ship without voice or with placeholders; its terms are an owner decision |

Never print or commit a key. Read it from the environment at run time.

For another engine, replace the first rows with that engine's editor and command-line build, and confirm it can render a frame to a PNG without a window (some cannot render headless; a windowed capture works).

## 3. Create the tree

A layout that worked (neutral names; adapt to the engine):

```text
<game>/
  DESIGN.md                 the one plan (stub below)
  PROGRESS.md               only when working without a workflow tool
  Makefile                  gen, assets, test, frames
  project.yml               if using XcodeGen
  App/                      thin app shell: views, platform APIs, audio engine
  Packages/<Game>/
    Sources/Core/           pure logic, no UI or audio frameworks
    Sources/Motion/         timelines, layout, rules as constants
    Sources/World/          scenes and render layer
    Tests/...
  Tools/                    build-time only, never shipped
    Sources/ArtBake/        art drawn in code
    Sources/SoundBake/      sound made in code
    Sources/Review/         offscreen shots, strips, films
    Reference/              target stills and copied prototype sources
```

Check: lower layers import no UI or audio frameworks, so the tools and tests run them on a Mac without a simulator (`game-engine-architecture` has the layering check).

Copy any prototype code you plan to reuse into `Tools/Reference/` before building on it. Scratch folders get cleared.

## 4. Write the `DESIGN.md` stub

Create the headings now so every later step has a place to write. Full anatomy and template: `game-design-doc`.

```markdown
# <Game name> design

Honest status: nothing has been built yet. Nothing has run on a device or with a child.

## Owner decisions (binding)
- Age band: ...
- Concept: (pending, step 1)
- Look: (pending, step 3)
- Third-party providers and their terms: (none yet)

## Games made (copied from child-game-concept's registry)
## Styles avoided (copied from art-direction's styles-used registry)

## Part A: design
### A0 Decision, scores, graft table
### A1 First minutes (timed table)
### A2 Child rules as constants
### A3 Art bible
### A4 Interaction outcome tables
### A5 Places and scenes
### A6 Sound and voice
### A7 Performance budget
### Out-of-scope seams
### Open points

## Part B: file contract
## Part C: acceptance checks
```

## 5. Copy the registries

Copy the current lists from the two registries, not from memory: games made from `child-game-concept` (`references/games-made.md`) and styles used from `art-direction` (`references/styles-used.md`). Each registry has two layers: the seed shipped in the skill, and the owner's own registry outside the skill (`~/.kids-game-skills/games-made.md` and `~/.kids-game-skills/styles-used.md` by default, or a path the owner named once). Read both and merge them; create the owner's files on first use.

If earlier game folders exist beside this one, also read the "Games made", "Styles avoided" and A0 sections of their `DESIGN.md` and add anything missing.

The rule for looks is owned by `art-direction`: shipped looks are off the table; explored looks and concept mockups are allowed only with a stated difference.

## 6. Ignore files and make the first commit

`.gitignore` at least: build products and scratch folders, generated project files if you generate them, `.DS_Store`, editor folders, logs, any `*.env` file. Decide whether baked art and sound are committed or regenerated by the build, and write the choice into `DESIGN.md` Part B.

Commit with a short message such as `chore: empty game skeleton and design stub`. Check that nothing secret or personal is in it.

## Done when

- [ ] Assumptions sent to the owner.
- [ ] Tool check table filled with what is present and what is missing.
- [ ] Tree created; prototype code copied in, not referenced from scratch.
- [ ] `DESIGN.md` stub with honest status, owner decisions, both registry sections, Parts A, B, C.
- [ ] First commit made, with no key or personal data.
- [ ] Next step named: concept pitches with `child-game-concept`.
