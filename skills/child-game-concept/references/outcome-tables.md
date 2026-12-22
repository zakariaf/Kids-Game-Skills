# Outcome tables

Every touch result is decided by a table, read top to bottom, first match wins, with numeric conditions. The table is written in the design document and implemented as one pure function (in the worked example, `outcome(of:among:props:pointsPerCm:)`) that tests can call with generated input.

## 1. Shape

| Case | Condition (numbers, in physical units) | Result |
|---|---|---|
| highest priority | ... | ... |
| ... | ... | ... |
| catch-all | anything else | something kind, never nothing |

Rules:
- **Priority order is stated**, and the order is a design decision with a reason (a tap on a character is a dance before it is a dot of paint).
- **Conditions use the rules table's constants** (tap slop, hit-area padding, tool radius) in centimetres converted per device, never raw points.
- **Hit areas are generous**: outline plus padding, with a floor (worked example: outline + 0.5 cm, never under 2 x 2 cm).
- **"Each" not "the"**: if a mark can affect several things, the table says what happens to each one.
- **A "nothing lost" row**: when a mark would only have a small effect but is clearly a real creation, both happen. Worked example: "the friend is tickled and the drawing is born as well, so no drawing is ever lost".
- **A catch-all that answers**: a tap on bare background gets a sound or a dot; a dot becomes something (worked example: a dot becomes a ball creature).

## 2. Worked example: what a finished mark means

Scribble Friends. Labelled as one worked example, not a template.

| Case | Condition | Result |
|---|---|---|
| Dance | Path under 0.8 cm and on a creature's hit area (outline + 0.5 cm, never under 2 x 2 cm) | That creature dances; if already dancing, one extra hop |
| Poke | Path under 0.8 cm, starts on a prop with its own sprite, not on wet paint | The prop makes one small move of its own, with a soft tick, at most one per second |
| Paint over | For each creature: at least 40 % of the mark lies on it, or the mark crosses at least 80 % of its size | Each such creature mixes or is tickled |
| New creature | No creature painted over, or more than half the mark lies off all creatures; includes a tap on empty paper | The whole mark becomes a new creature |
| Both | The mark would only tickle (same colour) but is a real drawing: its line is at least twice the creature's length, or its bounds at least 1.5 times larger | Tickled AND born: no drawing is ever lost |

Two supporting rules made the table work with real toddler input:
- A creature under wet paint stops walking and watches the finger until the paint is judged, so "scribble over the red one" always hits the red one.
- A mark over a creature still being born is judged when that creature is ready; another coat of the same colour during a mix is absorbed.

## 3. The grouping window

When the verb makes marks or spawns things, small hands produce them as dabs, dots and second tries (worked example: toddler scribbling). Decide how they group:
- A finished mark stays open for a short window (worked example: 0.9 s). Any mark of the same kind that touches it or comes within one tool radius (worked example: brush radius) joins it and restarts the window when its finger lifts. Near misses are bridged.
- Results start at least a minimum gap apart (0.4 s) and at most a small number run at once (2); others wait their turn visibly.
- Effects shared by several results are one shared level, not re-triggered (worked example: the world's "hush" during a birth).

Why: without it, every lift became a 3.9 s birth with sound and flashing, and frantic tapping flooded the game. A critic found this in the design document before any code existed.

## 4. Busy states and transitions

For every mode (an animation running, a transition, an overlay opening, an ending waiting), write what each touch does:
- Nothing blocks touch: new marks are accepted during births, mixes and travel.
- Controls answer during transitions (worked example: pots squash during a journey, a bare page ticks, a second creature waves while one dances).
- If something cannot start now, it queues or answers with a small substitute, never with nothing.

## 5. Overflow goes somewhere kind

When there is no room (too many creatures, a full shelf, a full collection):
- Everything shrinks together in steps first (worked example: 100, 92, 84, 76, 68, 60 % of living size), and grows back when there is room.
- Then one leaves visibly to a place the child can see and bring it back from (worked example: it waves, walks to the book and hops in; it can be tapped back out).
- If a hard cap exists, retire the least-loved first (single dots never touched or mixed), never what the child cared about, and never silently.
- Each thing has a seat chosen by a small solver (personal space, nobody behind controls, nobody standing on another's head while there is room beside).

How kept creations are stored between sessions is out of scope here; use your own skill for it. The outcome table only promises that, within play, nothing is lost.

## 6. Tests that guard the table

- Generated adversarial input (hundreds of marks: dots, zigzags, loops, long scribbles, off-screen strokes, five fingers) through the pure function, asserting the invariants: every mark has a result, no mark vanishes, counts stay within caps.
- One test per row with a minimal mark on each side of every threshold.
- A crowd render of many generated results checked by eye for clipping and overlap.
