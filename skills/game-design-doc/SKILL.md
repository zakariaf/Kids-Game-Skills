---
name: game-design-doc
description: "Writes the one design document many agents build from: first minutes, child rules as constants, art bible, outcome tables, file contract with streams and gates, numbered acceptance checks, honest status. Use when planning a build or before parallel work. Not for the look (art-direction)."
license: MIT
---

# Game design doc

One `DESIGN.md` lets many agents build one game without talking to each other. It works only if every rule is a number the code uses, every file has one owner and a written public surface, and every promise is a numbered check that a test, a measurement or a named picture can prove.

**Scope boundary.** This skill owns the anatomy of `DESIGN.md`: Part A (design), Part B (file contract), Part C (acceptance checks), honest status, open points and the out-of-scope seams. It does not decide the content of each section. The concept, child rules, outcome tables and first-minutes script come from `child-game-concept`; the decision table, graft table and art bible from `art-direction`; beat tables from `motion-and-character-life`; sound and voice tables from `sound-music-and-voice`; layering, budgets and tests from `game-engine-architecture`; the shots that prove checks from `render-judge-fix-loop`; running the critics, skeleton and streams from `multi-agent-game-build`. Business and infrastructure (payments, subscriptions, ads, accounts and login, online play, saving and syncing data, analytics, privacy and legal texts, store release) are not designed here: where one touches play, the doc marks the seam with "Out of scope here; use your own skill for it." and carries on. **Variety:** the anatomy is fixed; the game inside it is not. Scribble Friends' `DESIGN.md` is a worked example of the structure, never a template for its look, places or numbers.

## Rules that must hold

1. **One document, three parts, one source of truth.** Part A says what the game is, Part B how the files divide it, Part C how anyone can tell it is done. The first lines say: "Where a number appears here, the code uses that number."
   Why: parallel builders cannot ask each other. In the worked example nine streams built from one doc at once; every disagreement they had traced back to a sentence that was vague or wrong.
2. **Honest status sits at the top.** Say what has run, where, and what has not: device runs, measured vs budgeted numbers, which target stills came from tools that do not ship, which moments have no reference picture yet.
   Why: agents treat confident text as fact. The worked example's status ("nothing below has run on a real device; frame-rate numbers are budgets; the target stills came from an offline solver that does not ship") is what made the hero gate necessary and obvious.
3. **A0 records the decision with evidence.** A score table of at least three looks rendered on the same scenes, a reason per point taken from what the frames show, and a graft table (From | What | Why).
   Why: a decision without the frames' evidence is reopened by every later agent; a graft table keeps the best parts of losing prototypes instead of throwing them away.
4. **Every rule is a named number.** Child rules, thresholds, durations, caps and budgets are values with constant names, never "large", "quick" or "a few".
   Why: "hit area at least 131 pt" plus a layout test over 14 screen sizes is a guarantee; "big buttons" is a wish nobody can check.
5. **Every moment is a table.** First minutes (t | sees | sound, haptic), beats (ms | beat | motion | sound), touch outcomes in priority order, places with ambient periods, voice and sound lists. Prose explains a table; it does not replace one.
   Why: a table has gaps you can see. Rows with an empty sound column or no period are found by reading, not by a crash.
6. **Interfaces are written before parallel work.** Part B fixes the rules for everyone, the whole tree, a shared vocabulary defined once, and per file its responsibility, real public signatures and what it may call. See `references/file-contract.md`.
   Why: the skeleton agent turns Part B into a tree that compiles; streams then fill files without breaking each other. A signature that exists only in someone's head is a merge conflict later.
7. **Every file has exactly one owning stream.** The stream table lists files owned and what each stream needs from others; shared files have one owner and named parts.
   Why: two agents editing one file at the same moment lose work silently; "never edit another stream's file" is only enforceable when ownership is written.
8. **Gate the hardest look first and the unseen moments last.** A hero gate (the one visual unit the game lives on, from the shipping pipeline, beside its target still) passes before look tuning spreads; an unseen-moments gate checks every moment that has no reference picture against the stills.
   Why: in the worked example the hero went 4.5, 7.5, 8.5 over three judged rounds; tuning nine streams' visuals before that would have been tuned against a look the engine could not yet make.
9. **Each acceptance check is a number, a test or a named shot with its visible contents listed.** Numbered once, grouped, with the measurement stated. Device-only checks say so; desktop timings are a lower bound only. See `references/acceptance-checks.md`.
   Why: "looks good" and "feels responsive" pass every review and prove nothing; "mean saturation of character pixels at least 0.25 above scenery, measured with a mask pass" fails when it should.
10. **Checks grow from reviews.** Every confirmed critic or judge finding becomes a new numbered check, grouped under "added after the X review", never by renumbering old ones.
    Why: the worked example went from a first draft to 56 checks; the "small hands" and "look and shaders" groups came from child, art and engineering reviews and caught real defects that unit tests had passed.
11. **Doc and game agree.** When a task and the doc disagree, fix the doc sentence so they agree, the same day; a builder who cannot follow the doc does the closest thing that works and reports the deviation.
    Why: a doc that drifts from the code stops being the source of truth, and the next agent builds the wrong thing from it with full confidence.
12. **Critique the document before any code.** Child, art and engineer critics read it read-only, verify each claim, and return ranked problems with the smallest fix; a reviser applies the right ones and may reject findings that add scope.
    Why: in the worked example the critics found, in a document, the flood of births from frantic tapping, a resting palm counted as a painting finger, scenery overdraw far past budget, and a hero look that came from a tool that would not ship. Each cost one paragraph to fix then and days later.
13. **Choices are written as choices; seams are marked neutrally.** Owner decisions (platform, audience, free or paid, online or offline) go in an "Owner decisions" block as that game's choices. Wherever play touches business or infrastructure, an "Out-of-scope seams" table says what this design provides (a gate scene, a hook, a pure encoder) and "Out of scope here; use your own skill for it."
    Why: the doc must not smuggle a business rule into the next game, and builders must know exactly where to stop.
14. **The doc carries the variety guard.** It copies the games-made and styles-used registries into "Games made" and "Styles avoided" sections and states how the chosen look differs.
    Why: the registries live in other skills; a builder working only from `DESIGN.md` must still see what not to repeat.

## Workflow

1. **Collect the inputs.** Concept, child rules table, outcome tables and first-minutes script (`child-game-concept`); score table, graft table and art bible (`art-direction`); engine and motion prototypes if any. Copy reused prototype code into the repository first: scratch folders get cleared.
2. **Start from `templates/DESIGN.md`.** Fill the header: honest status, owner decisions, games made, styles avoided. Keep the section numbering; the checker looks for the headings.
3. **Write Part A** section by section with `references/anatomy.md`: A0 decision, A1 first minutes, A2 child rules, A3 art bible, A4 interaction outcome tables and beat tables, A5 places and scenes (with `references/places-spec.md`), A6 sound and voice, A7 performance budget. Every value a number; every number with a constant name.
4. **Mark the seams.** For each place where play touches business or infrastructure, add a row to "Out-of-scope seams" with the neutral line.
5. **Write Part B** with `references/file-contract.md`: B0 rules for everyone (layering, forbidden imports, one owner per platform API, units), B1 tree with one line per file, B2 shared vocabulary, B3 per-module tables (File | Responsibility | Public surface | May call), B4 tools with their output contracts, B5 streams and gates from `templates/stream-table.md`.
6. **Write Part C** with `references/acceptance-checks.md`: group the checks, number them, give each its proof. Every shot a check names must be listed in the B4 review-tool row.
7. **Write open points**: owner questions that do not block the build.
8. **Run the checker.** `node ${CLAUDE_SKILL_DIR}/scripts/check_design_doc.mjs DESIGN.md --draft` while writing; without `--draft` before the critics. Fix every FAIL.
9. **Critique and revise.** Hand the doc to the three critics (`multi-agent-game-build` has the prompts). Apply verified findings; turn each into a check (rule 10); record rejected ones with the reason.
10. **Keep it true during the build.** When a builder reports a deviation, or a judge finding is confirmed, edit the doc sentence and add or update the check. At integration, give every check a status: passed, failed, or not checked and why.

## Definition of done

- [ ] Honest status at the top names what has not run (device, child, real measurements) and which target pictures came from tools that do not ship.
- [ ] Owner decisions, Games made and Styles avoided sections are filled; the chosen look is not a shipped entry in Styles avoided, and any explored entry it comes close to has a stated difference.
- [ ] A0 has a score table of at least three looks, reasons drawn from frames, and a graft table.
- [ ] Part A sections A1-A7 exist; every rule is a value with a constant name; every moment is a table; every place has ambient motion with periods.
- [ ] Out-of-scope seams carry the neutral line; no sentence requires or forbids a business model.
- [ ] Part B has rules for everyone, the tree, the shared vocabulary, per-file responsibility, public surface and may-call, and a stream table in which every file in the tree has exactly one owner.
- [ ] A hero gate and an unseen-moments gate are written with pass criteria in words and the fallback if the hero fails twice.
- [ ] Part C checks are numbered without gaps; each names a number, a test or a shot with its visible contents; device-only checks are labelled.
- [ ] Open points list what the owner still has to decide.
- [ ] `node ${CLAUDE_SKILL_DIR}/scripts/check_design_doc.mjs DESIGN.md` prints `RESULT: PASS`.

## Anti-patterns

- A design doc as an essay: adjectives, no tables, no numbers, no names the code will use.
- "Make it feel responsive", "big friendly buttons", "a calm palette" as rules.
- A file tree with no owners, or two streams that both "touch" a scene file.
- Public surfaces written as prose ("the store loads art") instead of real signatures.
- Shared enums (sound names, events, places) defined in two streams' files, so they drift.
- Starting every stream at once with no hero gate, then tuning nine visual streams against a look nobody has proven.
- Checks like "the birth looks good" with no shot name and no list of what the frames must show.
- Quoting desktop GPU times as device performance; budgets written as if measured.
- Renumbering checks after a review so old reports point at the wrong lines.
- Code changed to fit reality while the doc still says the old number.
- Copying the worked example's places, palette, character limbs or timings into a new game's doc.
- A business choice (staying offline, having no purchases, or the opposite) written as a design rule in Part A. Those are owner decisions, recorded as such in the header.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `references/anatomy.md` | Every section of DESIGN.md: header, Part A A0-A7, seams, open points; what each must contain and where its content comes from | Workflow steps 2-4, 7 |
| `references/file-contract.md` | Part B in depth: rules for everyone, tree, vocabulary, per-file tables, tools contracts, streams, ordering tricks, gates | Workflow step 5 |
| `references/acceptance-checks.md` | Kinds of check, wording rules, groups, device vs desktop, growing checks from findings, status at integration | Workflow steps 6, 9, 10 |
| `references/places-spec.md` | Template and rules for places and scenes: composition, adaptation, ambient periods, reactions, beds, transitions, loading | Workflow step 3 (A5) |
| `references/worked-example-scribble-friends.md` | Structure and labelled excerpts of one real DESIGN.md, what the critics and judges changed, what not to copy | Before writing your first doc |
| `templates/DESIGN.md` | Skeleton with every section and placeholder tables | Workflow step 2 |
| `templates/stream-table.md` | Stream table, ordering, hero gate and unseen-moments gate blocks | Workflow step 5 |
| `scripts/check_design_doc.mjs` | Checks sections, honest status, A0 tables, numbered checks with proof, stream ownership of every tree file, seam wording, placeholders | Workflow step 8 and after every revision |

## Related skills

- `child-game-concept`: the concept, child rules table, outcome tables and first-minutes script that fill A1, A2 and A4.
- `art-direction`: the score table, graft table and art bible that fill A0 and A3.
- `multi-agent-game-build`: runs the critics, the skeleton built from Part B, the streams and the gates.
- `render-judge-fix-loop`: the review tool whose named shots and strips prove Part C, and the judges whose findings become new checks.
- `game-engine-architecture`: layering, forbidden imports, effects sink, layout and performance budget written into B0 and A7.
- `motion-and-character-life`, `sound-music-and-voice`: beat tables, sound and voice tables in A4 and A6.
- `kids-game-start`: where this step sits in the build order.
