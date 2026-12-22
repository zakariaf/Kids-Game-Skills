# Games made (registry)

Every game built or seriously explored with these skills, so the next one is new. Read it before pitching; add to it when a game ships or a concept is abandoned.

## Two layers: the seed and your own registry

1. **The seed** is this file. It ships with the skill and can be overwritten when the skill is updated; each project may get its own copy.
2. **Your own registry** is a file outside the skill: `~/.kids-game-skills/games-made.md` by default, or a path the owner names once (write the path into the design document). Create it on first use with the table below.

Before pitching, read both and treat them as one list. If earlier game folders sit beside the new one, also read the "Games made" section of their `DESIGN.md`. Record new rows in your own registry; to share one with everyone, propose it to the public repository as a pull request against this file.

## Novelty rule

- **Built entries are off the table.** A new concept must differ from every Built entry (seed and owner's registry merged):
  - in its **core verb**, AND
  - in its **learning goal** OR its **world**,

  unless the owner asks for that game again by name (a sequel or a remake).
- **Concept mockups and explored-then-abandoned entries are not banned.** A concept close to one may be built when the owner asks for it by name, or with a stated difference: cite what the entry was and why it stopped, and say what is different this time. Its look must still pass the styles-used check in `art-direction`, and the mockup's renderer is never reused as the look.
- **The sound palette** of a new game differs from every Built entry's in pitch set or instrument family (`sound-music-and-voice/references/sound-palettes.md`).

Write the check into the pitch, entry by entry. "Draw something and it comes alive, but in space" fails (same verb). "Scribble in a new world to learn shapes" fails (same verb). "Plant and water seeds to learn growth" passes.

The look is checked separately against the styles-used registry in `art-direction`. A concept that passes here still needs looks that are new there.

## Entries

| Game | Status | Age band | Core verb | Learning goal | World | Look (see `art-direction`) | Sound palette | Notes |
|---|---|---|---|---|---|---|---|---|
| Scribble Friends | Built (iPad and iPhone, SpriteKit) | 3-5 (about 3) | Drag to scribble; on lift the scribble comes alive as a creature; paint over to mix | Colour names; red, yellow and blue mix into orange, green and purple | Three places: meadow, lagoon, night sky; creatures grow legs, fins or wings | Cut-paper pop-up book (worked example; now in styles used) | C major pentatonic; felt piano and music box (already used) | Worked example throughout these skills. Free and offline were that game's own choices |
| Marble Machines | Concept mockup only, not built | 6-9 | Place ramps, a seesaw, a spring and a fan, then run the marble | Cause and effect; simple machines | A wooden pegboard on a table | Lacquered wood toy board (E6) | not chosen | One still from one renderer in the skills repository's gallery |
| Bridge of Numbers | Concept mockup only, not built | 6-9 | Drag number planks into a gap, then test the bridge | Addition and number bonds to a target | A river crossing in a felt landscape | Felt and blanket stitch (E7) | not chosen | One still from one renderer in the gallery |
| Little Pond | Concept mockup only, not built | 6-9 | Add plants and animals to a pond and watch it change | A living pond in balance (what clears the water) | A pond seen in cross-section | Back-lit stained glass (E8) | not chosen | One still from one renderer in the gallery |
| Singing Garden | Concept mockup only, not built | 3-5 | Plant flowers on staff lines; a bee sings them | Pitch and melody (higher on the staff sounds higher) | A garden hill under a sky of staff lines | Watercolour and ink page (E9) | not chosen | One still from one renderer in the gallery |
| Lantern | Explored, abandoned (proposed for a Godot phone game) | not set (general audience) | Hold to rise (one thumb) | none | A floating lantern; world not settled | Ink-wash paper-cut dusk, night-water mirror lagoon, storybook sunset ember (explored only) | not chosen | Stopped part-way through a cheap exploration (three art directions, a feel prototype with bots) when a better fit for a young child came up |

## Adding an entry

Add one row to your own registry (outside the skill) when a game ships or a concept is abandoned after real exploration:
- **Game**: working or store name.
- **Status**: built, explored and abandoned, concept mockup only, or in progress.
- **Age band**: 3-5, 6-9, or other.
- **Core verb**: what the hands do most, in a few words.
- **Learning goal**: as a showable outcome.
- **World**: places and metaphor.
- **Look**: one line, and add it to the styles-used registry in `art-direction`.
- **Sound palette**: pitch set and instrument family (`sound-music-and-voice`), or "not chosen".
- **Notes**: what was learned; anything a future concept should avoid or reuse as method.

Do not remove entries. A game that is changed later gets a note, not a new row.
