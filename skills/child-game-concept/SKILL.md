---
name: child-game-concept
description: "Shapes a kids' game concept and its age-band rules: learning goal, core verb, first-minutes script, touch constants, play without failure, novelty check against games already made. Use when pitching, choosing or tuning a game idea for ages 3-5 or 6-9. Not for the look (art-direction)."
license: MIT
---

# Child game concept

A children's game is decided before it is drawn: what the child learns, the one thing their hands do, and what happens for every touch, written as numbers the code and tests share. Get these right and a beautiful look has something to serve; get them wrong and no art saves it.

**Scope boundary.** This skill owns the concept (learning goal, core verb, world), the novelty check against games already made, the age-band rules as named constants, the first-minutes script, outcome tables, teaching without words, gentle endings, the accessibility policy and the grown-ups' area pattern. The look is `art-direction`; turning all of this into one build document is `game-design-doc`; beat-level animation and calm variants are `motion-and-character-life`; voice production is `sound-music-and-voice`; layout from physical size is `game-engine-architecture`. Business and infrastructure (payments, subscriptions, ads, accounts and login, online play, saving and syncing data, analytics, privacy and legal texts, store release) are out of scope here; use your own skill for them. Where one touches play, for example a parental gate in front of a purchase, mark the seam in the design and hand it over. Variety: every concept here is method, not a template. Scribble Friends appears as a worked example only; a new game must differ from it and from every Built entry in the merged games-made registry (`references/games-made.md` plus the owner's own).

## Rules that must hold

1. **Learning goal first, then the core verb, then the world.** Write the goal as something a child can show, not a topic ("can make orange from red and yellow", not "colours").
   Why: in the worked example the goal (colour) decided the look (only the child's paint is saturated) and the outcome tables (every mix is spoken and shown). A world chosen first tends to become decoration with a quiz attached.
2. **One core verb a child understands in 10 seconds with no words.** Tap and drag for ages 3-5. If you need a sentence to explain it, it is not the verb.
   Why: a preschool child cannot read instructions and will not wait for them; the first ten seconds decide whether they play.
3. **At least six pitches, then the owner picks.** Build a pitch matrix (learning goals x core verbs x worlds), write six or more pitches from it with the template, and present them. The owner chooses; the agent recommends.
   Why: the first idea is rarely the best one for the audience. In the worked run the first idea (a one-thumb "hold to rise" game) was dropped after a cheap exploration for one that fit the 3-5 band far better.
4. **Abandon cheaply.** Explore a concept with throwaway prototypes before committing; stopping after an exploration is a success, not a waste.
   Why: a few hours of prototypes cost far less than building the wrong game for weeks.
5. **Pass the novelty rule.** A new concept differs from every Built entry in the merged games-made registry (`references/games-made.md`, the seed, plus the owner's own registry outside the skill) in its core verb AND in either its learning goal or its world; a concept mockup or abandoned entry may be reused only when the owner asks for it by name or with a stated difference (`references/games-made.md`). Record the check in the pitch.
   Why: these skills exist to make many different games; a registry with a hard rule is the only thing that stops the second game being the first one recoloured.
6. **Age-band rules live in ONE table of named constants**, and the code and tests read those names. No number in a rule exists only in prose.
   Why: "hit area at least 131 pt" in a document is a wish; `ChildRules.minTarget` used by layout and asserted over 14 screen sizes in both orientations is a guarantee. Use `templates/child-rules-table.md`.
7. **No failure for ages 3-5.** No fail state, score, timer, lives, lock or anything to read. For ages 6-9 light goals are allowed, with soft, instant retry and nothing the child made ever lost (guidance, see rule 13).
   Why: a small child who fails, or cannot read the screen, leaves; an older child wants something to aim at but never to lose their work.
8. **Every touch gets an answer, and the lift answers within 50 ms.** No dead touch anywhere, in any mode: during transitions, while a character or prop is busy, during an ending scene.
   Why: a touch that does nothing reads as "broken" to a child. Judges in the worked example found taps that did nothing in the first second after arriving in a place, though every unit test was green.
9. **Decide every touch result with an outcome table in priority order**, with numeric thresholds, and a line that guarantees nothing the child made is lost ("no drawing is ever lost"). See `references/outcome-tables.md`.
   Why: arbitrary toddler input hits every edge case on day one; an ordered table is the only way the agents building it agree.
10. **Teach by cause and effect, shown at the moment it is named, one lesson at a time.** The voice names; it never instructs, praises, asks or nags. See `references/teaching-without-words.md`.
    Why: a child learns "red and yellow make orange" from seeing the two colours become one while hearing "Orange!", not from being told. A nagging voice teaches the child to tune it out.
11. **Write the first minutes as a timed table** with what the child sees and sound and haptic columns, silence on purpose, one in-world hint, and a silent idle demonstration. See `references/first-minutes-script.md`.
    Why: pacing, silence and the first touch are where a concept succeeds or fails, and a table makes them buildable and checkable as a filmed strip.
12. **Endings are designed scenes, not stops.** A session limit, if the game has one, is a ritual inside the world, with every tap still answered, and the way out is clear to a parent and dull to a child.
    Why: a hard cut makes a child cry; a scene they watch, in the game's own world (worked example: everyone yawns and falls asleep), ends play kindly.
13. **Say what is proven.** Ages 3-5 rules here were built and judged in one shipped game; ages 6-9 rules are guidance not yet proven by a built game here. Carry that label into the design doc.
    Why: agents treat confident text as fact; honest status tells the next game which numbers to verify first.
14. **Accessibility is a policy written at concept time:** a calm Reduce Motion variant for every big moment, colour never the only signal, a screen-reader surface for every child target. See `references/accessibility.md`.
    Why: retrofitting a calm variant onto a finished timeline is a rewrite; planning it is one extra column.

## Workflow

1. **Read the registry.** Read `references/games-made.md` (the seed) merged with the owner's own registry outside the skill (`~/.kids-game-skills/games-made.md` by default, or the path the owner named; create it if missing). List the verbs, goals, worlds and sound palettes already used; those of Built entries are off the table as a combination.
2. **Fix the age band and the device.** Pick 3-5 or 6-9 and the smallest screen you support. Open the matching reference: `references/ages-3-5.md` (proven) or `references/ages-6-9.md` (guidance).
3. **Build the pitch matrix and write six or more pitches** with `templates/concept-pitch.md`, following `references/concept-method.md`. Each pitch carries its learning goal as a showable outcome, its core verb and the 10 s test, its world, why it suits the age band, its novelty check and its biggest risk. Vary the verbs across pitches; do not write six versions of one idea.
4. **Self-critique as a child critic.** For each pitch ask what confuses, frustrates, bores, frightens or gets a small child stuck, and what happens to frantic tapping, a resting palm and two children at once. Drop or fix pitches that fail.
5. **Present to the owner.** Show the pitches side by side with a recommendation and its reason. The owner picks. If no one can be asked, pick the recommendation and say so in the honest status.
6. **Explore cheaply if the verb is unproven.** For skill or challenge games build a feel prototype: deterministic simulation, fixed seed, headless bots at several skill levels (see `references/concept-method.md`). For creative toys, prototype the core verb with generated adversarial input (dots, zigzags, very long scribbles, five fingers) and look at a contact sheet of results. Abandon if it does not hold.
7. **Fill the child rules table** from `templates/child-rules-table.md` with the age band's constants; adapt numbers only with a reason written beside them. Name each constant as the code will.
8. **Write the outcome tables** for the core verb and every other touch target (`references/outcome-tables.md`), including what happens while something else is running, overflow, and the "nothing lost" line.
9. **Write the first-minutes script and the ending scene** (`references/first-minutes-script.md`), and the lesson moments (`references/teaching-without-words.md`).
10. **Write the accessibility policy** (`references/accessibility.md`): calm variant per big moment, non-colour signals, screen-reader labels and announcements.
11. **Mark the seams.** Wherever play touches something out of scope (a purchase behind a parental gate, a sign-in, a save slot), write one neutral line: "Out of scope here; use your own skill for it."
12. **Hand off.** Pass the chosen concept, rules table, outcome tables, scripts and policy to `art-direction` (the look serves the learning goal) and `game-design-doc` (Part A). When the game ships, add it to the owner's registry outside the skill (the seed in the skill can be overwritten by an update).

## Definition of done

- [ ] Merged registry (seed plus the owner's own) read; the chosen concept's novelty check is written and passes (verb differs from every Built entry AND goal or world differs; mockup or abandoned entries only by name or with a stated difference).
- [ ] When the game ships, it is added to the owner's registry outside the skill.
- [ ] At least six pitches written from a pitch matrix, with more than one core verb among them; the owner's pick (or the recommendation used in their absence) is recorded with its reason.
- [ ] The learning goal is a showable outcome; the core verb passes the 10 s, no-words test.
- [ ] Unproven verbs were prototyped (feel prototype with bots, or adversarial input and a contact sheet) and the result is recorded.
- [ ] One child rules table of named constants exists, labelled proven or guidance per row, and each constant has the name the code will use.
- [ ] Outcome tables cover every touch target in priority order, including busy and transition states, with a "nothing the child made is lost" line.
- [ ] First-minutes script is a timed table with sound and haptic columns, one in-world hint and a silent idle demonstration; the ending is a designed scene.
- [ ] Every lesson moment shows cause and effect while the voice names it, one at a time; no voice line instructs, praises, asks or nags.
- [ ] Accessibility policy lists a calm variant for every big moment, a non-colour signal for every colour, and screen-reader labels.
- [ ] Out-of-scope seams carry the neutral line; nothing forbids or requires a business feature.

## Anti-patterns

- Choosing the world or the look first and bolting a lesson on afterwards.
- Six pitches that are one idea in six costumes (same verb, new animals).
- Re-using a Built entry's verb with a new world ("draw something and it comes alive, but in space").
- Rules in prose only: "targets should be big", "respond quickly".
- Hit areas sized in points without a physical minimum, checked on one device only.
- A fail state, countdown, score or text prompt for ages 3-5; a lost creation for any age.
- Hints made of arrows, pointing hands or text; a voice that says "Try again!", "Great job!" or "Tap the red one".
- A lift that starts a long animation and blocks the next touch; frantic tapping that floods the screen with births and noise.
- A resting palm or thumb treated as a painting finger, blocking everything else.
- A double tap that opens an overlay and closes it, or falls through to what is behind it.
- Two lessons at once, or a lesson whose result is covered by a shadow, a hand or another effect.
- A hard stop at the end of a session; a grown-ups' exit that a child finds and plays with.
- Writing business or infrastructure choices (offline-only play, purchase bans, account rules) into the concept as design rules; those are each project's own choices and out of scope here.
- Treating the worked example's numbers for ages 3-5 as proven for ages 6-9.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `references/concept-method.md` | Goal, verb, world; pitch matrix; six pitches; child critic; cheap exploration, feel prototypes with bots; abandoning | Steps 3-6 |
| `references/ages-3-5.md` | Proven constants for ages 3-5 with the why and the tests that guard them; touch edge classes; grown-ups' area pattern | Step 2 and 7 for ages 3-5 |
| `references/ages-6-9.md` | Guidance for ages 6-9, marked not yet proven by a built game | Step 2 and 7 for ages 6-9 |
| `references/first-minutes-script.md` | Timed-table method, worked example, idle demonstration, returning launches, ending scenes | Step 9 |
| `references/outcome-tables.md` | Priority-ordered outcomes, grouping window, busy states, overflow that goes somewhere kind | Step 8 |
| `references/teaching-without-words.md` | Cause and effect at the moment it is named, one lesson at a time, voice rules | Step 9 |
| `references/accessibility.md` | Calm variants, non-colour signals, screen reader, text size for grown-up screens | Step 10 |
| `references/games-made.md` | Seed registry of games built or explored, the owner's own registry beside it, two-tier novelty rule, how to add an entry | Step 1, step 12 |
| `templates/concept-pitch.md` | One pitch, with the 10 s test and the novelty check | Step 3 |
| `templates/child-rules-table.md` | The constants table, with default values per band and a code sketch | Step 7 |

## Related skills

- `kids-game-start`: the front door; build order and routing.
- `art-direction`: explores several looks once the concept is chosen; the look must serve the learning goal.
- `game-design-doc`: puts the rules table, outcome tables and scripts into Part A of the design document.
- `motion-and-character-life`: beat tables and the calm Reduce Motion variants this policy asks for.
- `sound-music-and-voice`: produces the voice lines and sounds whose rules are set here.
- `game-engine-architecture`: layout from physical size and the tests that prove the touch constants.
