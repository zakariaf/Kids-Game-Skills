# DESIGN.md anatomy

The order below is the order of the document. It puts the binding things first (status, decisions, rules) because agents read the top most carefully and long documents get truncated when passed between agents.

Section numbers are this skill's convention (A0-A7, B0-B5, Part C). A large game may split a section (the worked example ran A0-A14 because mixing, chooser, book and bedtime each got their own section); keep the parts and the order, and keep the heading words so `scripts/check_design_doc.mjs` finds them.

Content owners are named per section. This skill says what a section must contain and how it is written; the owner skill says how to decide what goes in it.

---

## Header

| Item | Must contain | Why |
|---|---|---|
| Title and one paragraph | Working title, platform and engine, age band, one sentence of what the child does | Every agent knows the target in ten seconds |
| Source-of-truth line | "This document is the single source of truth. Part A is the design, Part B the file contract, Part C the acceptance checks. Where a number appears here, the code uses that number." | Makes the binding nature explicit; builders quote it back |
| Honest status | What has run and where; which numbers are budgets, not measurements; which target pictures came from tools that do not ship; which moments have no reference picture yet; whether anything has been tried with a child | Tells every reader which claims to verify first |
| Owner decisions | Age band, platform, concept pick, look pick, engine, any third-party provider (and that its terms were surfaced to the owner), and the game's business choices stated as choices ("this game is free and offline: owner's choice") | Separates the owner's choices from design rules, so they are neither re-argued nor copied into the next game as rules |
| Games made | Copied from `child-game-concept`'s registry, with how this concept differs (verb, and goal or world) | Variety guard that travels with the doc |
| Styles avoided | Copied from `art-direction`'s styles-used registry, with how the chosen look differs on the style axes | Same |
| Prototype sources | Where reused prototype code now lives inside the repo | Scratch folders get cleared; step 0 of the build is copying |

Honest status example (generic):

> Honest status: nothing below has run on a device. Frame budgets in A7 are targets, not measurements; desktop timings from the prototypes bound the work from below only. The target stills in A3 came from an offline renderer that does not ship, so the shipping pipeline must earn the look at the hero gate (B5). There is no target picture yet of the opening, the ending scene or any transition. No child has played any prototype.

---

## Part A: design

### A0 Decision

Owner: `art-direction` (scores, graft table), `child-game-concept` (concept pick).

- One line naming the winner and its principle in a sentence.
- Score table: Look | six criteria scored 0-10 | Total /60, at least three looks rendered on the same scenes at device sizes. Criteria come from the product (first glance, charm for the age band, clarity of the learning goal, robustness to arbitrary player input, carries every place, running cost), not taste.
- "Why it wins, from the frames": bullets, each a visible observation ("at night the characters lose saturation", "every scribble rolls into the same fat knot"), not an adjective.
- Running cost decided by architecture where possible ("each scenery layer is its own sprite, so it can move; the other look's scenery was a frozen pre-rendered plate").
- Graft table: From | What | Why. Graft features, not styles.
- The honest status of the decision itself if it differs from the header.

### A1 First minutes

Owner: `child-game-concept` (`references/first-minutes-script.md` there).

Table: t | What the child sees | Sound, haptic. From launch to about two minutes, including: what hides the shader compile or the first decode, the hook beat, the single in-world hint, the idle demonstration (when it fires and how often), the first touch, the first lesson moment, the first scene change. Below the table: returning launches and "any touch skips the opening".

Write the clock's zero explicitly (for example "t counts from the moment the still first page has finished compiling shaders; check N measures that wait separately").

### A2 Child rules as constants

Owner: `child-game-concept` (`templates/child-rules-table.md` there).

Table: Rule | Value | Constant | Status (proven / guidance). One row per rule: input vocabulary, minimum hit area in physical units with the points it means on the tightest screen, finger count, palm and resting-finger rules, tap definition, response time, failure (none for ages 3-5), loudness ceiling, system gestures, orientation, session ending. Every value is a number the code reads by the constant name.

Keep business items out of this table. If the game's owner chose "no network" or "no purchases", that goes in Owner decisions, and a grep check in Part C can enforce it as the project's own constraint.

### A3 Art bible

Owner: `art-direction` (`references/art-bible-template.md` there). Paste the bible here; do not summarise it. Sub-sections: principle paragraph, ramps per pigment, palette per place and time with every hex, light rig as data shared by baked and live art, planes and z table, materials reuse/fix table, faces. Include the numbered "fixes to the prototype" list: review findings recorded back into the bible.

### A4 Interaction: outcome tables and beats

Owners: `child-game-concept` (outcomes), `motion-and-character-life` (beat tables).

- For each touch target: an outcome table in priority order with numeric conditions, ending with the line that guarantees nothing the child made is lost.
- Grouping windows, caps on concurrent events, what happens while something else is running (nothing blocks touch).
- Every big moment as a beat table: ms | beat | motion (springs as response, damping) | sound, haptic, with a total and "never blocks touch" where true. The calm (Reduce Motion) variant for each.
- Sizes and counts: character size range, how many on stage, the placement rule, where overflow goes (somewhere kind).
- Lesson moments: what is shown, when the voice names it, one lesson at a time.

### A5 Places and scenes

Owner: this skill's `references/places-spec.md` for the form; `art-direction` for the look of each place. One column per place, rows for scenery, how the character adapts, ground, light, alive without touch (with periods), reacts, sound bed, idle or dance. Then each transition as a beat table, and what is loaded when.

### A6 Sound and voice

Owner: `sound-music-and-voice`.

- Voice table: Clip file | Line (per language) | When. Below it the voice rules: one voice, what it never says, loudness target, how often a line may repeat, never overlapping.
- Sound table: File | Recipe (how it is made, in a sentence a builder can implement) | When.
- Bed table: Bed | Length | Tempo | Instruments | Seam rule.
- Haptics vocabulary (usually three) with intensities in the beat tables.
- Mixing numbers: ducking in dB, fades in ms, the loudness ceiling from A2.

### A7 Performance budget

Owner: `game-engine-architecture` (method), `shaders-and-rendering` (GPU parts).

Target device and floor; frame budget split CPU and GPU with named parts and slack; overdraw cap in screens (quad area over screen area at rest and at the worst moment); draw calls, nodes, particles; shader op counts; texture memory per place and peak; loading strategy and target times; launch (shader warm-up on a still frame); quality tiers chosen once at launch; the cut order if the target is missed; what must be verified early on a device because the design leans on it. Label every figure as budget or measured, and where it was measured.

### Out-of-scope seams

Table: Seam | Where it touches play | What this design provides | Status. Status is always the neutral line. Examples of the middle column: a gate scene and an `onGatePassed` hook; a grown-ups' card with an empty slot; a pure `encode()`/`decode(_:)` on the creations list, tested against damaged data. If there are no seams, write "None" so a reader knows it was considered.

```markdown
| Seam | Where it touches play | What this design provides | Status |
|---|---|---|---|
| Sign-in before sharing a picture | Grown-ups' area | A card with an empty slot and `onShareRequested(id)` | Out of scope here; use your own skill for it. |
```

### Open points

Owner questions that do not block the build: final name, who makes voice files, a default the owner wants to confirm. Anything that blocks the build is not an open point; resolve it before streams start.

---

## Part B: file contract

See `file-contract.md`.

## Part C: acceptance checks

See `acceptance-checks.md`.

---

## Writing style for the whole document

- Present tense, declarative: "The camera does not move until the destination is decoded."
- Every number has a unit (ms, s, pt, cm, %, dB, LUFS, MB, screens).
- Names in backticks exactly as the code will spell them.
- One rule in one place; other sections refer to it by section number ("as in A2").
- Explain a surprising number in the same row ("3 s, because small hands press and hold").
- No adjectives that a test cannot check, unless the sentence also names the shot a person judges by eye.
- When a review changes a number, change it here and add the check; do not leave the old value in another section.
