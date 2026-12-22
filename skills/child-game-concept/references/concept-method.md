# Concept method

How to go from "make a kids' game" to one chosen concept that is new, fits the age band and can be built. The order matters: learning goal, then core verb, then world. The look comes later, in `art-direction`, and must serve the goal.

## 1. The three parts of a concept

### Learning goal
Write it as something the child can show after playing, in their own hands, without words.

| Weak (a topic) | Strong (a showable outcome) |
|---|---|
| colours | makes orange, green and purple from red, yellow and blue, on purpose |
| numbers | puts exactly as many fish in each boat as there are seats |
| music | keeps a steady beat with a group, speeds up and slows down with it |
| nature | knows a seed needs water and light, and waits for it to grow |
| shapes | sorts a pile of things by shape and fixes a mistake by moving one |

A good goal for ages 3-5 is one concept with visible cause and effect (mix, sort, count to five, grow, match a sound to an animal). Ages 6-9 can carry a short chain (plan, try, adjust) and early reading or number work, with voice support (see `ages-6-9.md`).

### Core verb
The one thing the hands do most of the time. Test: show a child the first screen with the sound off and no words. Within 10 seconds they should have done it once on their own.

Ages 3-5: build the verb from tap and drag only (drag to paint, drag to carry, tap to wake, drag to pour). Ages 6-9 may add a few gestures (see `ages-6-9.md`), still with one verb in the lead.

Check each verb against hard input: a dot, a zigzag, a 10-second scribble, five fingers at once, a resting palm, two children on one screen. A verb that only works with neat input is wrong for this audience.

### World
The place and its metaphor: who lives there, what reacts, what changes over time. The world carries the goal (a kitchen for measuring, a harbour for sorting, a pond at night for rhythm) and gives the verb a reason. Plan two or three places early if the game will have them, and say how the same character adapts to each (in the worked example the same creature grows legs, fins or wings).

## 2. The pitch matrix

Lay goals, verbs and worlds out as three lists of five to eight each, cross out anything that collides with `games-made.md`, then pick combinations where the verb IS the lesson (mixing paint teaches colour; dragging fish into seats teaches counting) rather than a verb with a quiz beside it.

Example matrix (illustrative, not a recommendation):

| Learning goals | Core verbs | Worlds |
|---|---|---|
| growth needs water and light | drag to plant, drag to pour | a garden through the seasons |
| sorting by shape | drag to load | a harbour with boats |
| steady beat | tap to wake, drag to lead | a pond at night |
| counting to ten | drag to connect | a sky of stars |
| which animal makes which sound | drag to dress or feed | a savannah |
| measuring and proportion (6-9) | drag to pour, tap to bake | a kitchen |

Six pitches from it, each a different verb: plant and water a garden that grows; load boats by shape and send them sailing; wake fireflies in rhythm and lead them; connect stars into animals and count their legs; feed animals and hear them answer; measure and bake with a recipe told by voice (6-9).

## 3. Writing six or more pitches

Use `templates/concept-pitch.md`. Rules:
- At least six, and at least four different core verbs among them.
- Every pitch passes the novelty rule in `games-made.md`, written out.
- Every pitch names its biggest risk honestly ("the beat lesson may be too abstract for three", "sorting has a right answer, so it needs a kind wrong outcome").
- Present them side by side with one recommendation and the reason. The owner picks. If the owner cannot be asked (an overnight run), use the recommendation and record "chosen by the agent in the owner's absence" in the honest status.

## 4. Child critic on paper

Before any code, critique each surviving pitch as an expert in play for the age band, and as the child: what confuses, frustrates, bores, frightens or gets a child stuck; what is missing for delight and creativity; is the lesson clear? Then run the hard cases:

- Frantic tapping: does each tap start something long and noisy? (Worked example: every lift started a 3.9 s birth until a critic caught it on paper; the fix was a 0.9 s grouping window, births at least 0.4 s apart and at most two at once.)
- A resting hand: does a still palm or thumb block everything? (Worked example: it did, in the document; the fix was the resting-finger rule in `ages-3-5.md`.)
- A promise the design breaks quietly: "every creation is kept" next to a cap that deletes. (Worked example: the book cap silently deleted friends; the fix was a large cap that retires unloved single dots first, never a creation the child cared about.)

Critics return ranked problems with evidence and the smallest fix; the reviser may reject fixes that add scope.

## 5. Explore cheaply, then commit or abandon

A concept is a bet. Make the bet cheap:

- **Creative toys** (paint, build, dress, compose): prototype the core verb as pure, tested logic and feed it generated adversarial input (dots, tiny taps, very long scribbles, self-crossing lines, strokes off the screen, several fingers, cancelled touches). The worked example used over 300 generated scribbles and 26 kinds of imitated finger input, asserted properties (the face lands on paint, no NaN, it fits every screen) and rendered a contact sheet of random results that someone opened and judged by eye.
- **Skill or challenge games** (mostly ages 6-9): build a feel prototype. Simulation as pure deterministic functions on a fixed time step and seed; headless bots at three skill levels with delayed and noisy reactions; run many seeds; measure run length, unfair losses (no reachable path) and the difficulty curve; prove every generated level passable; tune until the novice bot gets meaningfully far and the expert does not play forever.
- **Look**: do not settle the look here. Several distinct looks are explored in `art-direction` once the concept is chosen.

Abandoning is a valid result. In the worked run, the first concept (a one-thumb "hold to rise" lantern game, with three art directions and a feel prototype under way) was stopped when a concept that fit the 3-5 band far better came up. Nothing was lost but a few hours; building the wrong game would have cost weeks. Record an abandoned concept in the owner's games-made registry (outside the skill; see `games-made.md`) so its verb stays visible.

## 6. Worked example: how Scribble Friends' concept was formed

Labelled as one worked example, not a template.

- Audience: about three years old, on iPad and iPhone.
- Learning goal: colour names, and that red, yellow and blue mix into orange, green and purple (and all three into a rainbow state, so no mix ever makes mud).
- Core verb: drag to scribble; on lift the scribble comes alive as a creature. A dot becomes a ball creature, so even a tap makes something.
- World: three places (meadow, lagoon, night sky); the same creature grows legs, fins or wings per place.
- Why the verb is the lesson: painting over a creature with another colour mixes it, and the result is shown and spoken.
- What the concept decided later: the look made only the child's paint saturated so the colour lesson pops; the outcome table guarantees no drawing is lost; the voice names colours and nothing else.
- Its choices that are not rules here: it was free and offline. Those were that game's decisions; business and infrastructure topics are out of scope for these skills.

Its verb, goal and worlds are now in `games-made.md`: the next game must use a different core verb and a different goal or world.
