# Character life

A character is alive when it is never completely still, reacts before it acts, and has weight when it lands. These are the parts, with the worked example's numbers as one tuning (Scribble Friends, for about age 3). Tune yours from strips.

## The idle never stops

| Part | How | Worked-example numbers |
|---|---|---|
| Breath | Height factor `1 + sin(phase) * amount`; phase advances by a rate | Awake: 2.1 rad/s (about 3 s a breath), amount 1.4 %; asleep: one breath in 4.2 s, amount 3.4 % |
| Blink | Lids follow `sin(pi * k)` over a short time | Every 3-6 s at random, 110 ms; 1 in 5 is a double blink 0.25 s later |
| Glances | Pick a new gaze target at random intervals; gaze follows on a near-critical spring | Every 0.9-3.2 s; 40 % of glances look straight ahead; gaze spring 2.2 Hz, damping 0.9 |
| Look-at | An `attention` direction (the child's finger) overrides glances while set | -1...1 per axis, clamped |
| Place motion | Each place has its own idle: a walker bobs, a swimmer ripples, a flyer floats | Swimmer bob sin(1.1 t) * 3 units; flyer drifts on two slow sines with a 4.2 s vertical period, glow pulses |
| Seeded randomness | Each body has its own seeded RNG and a random start time | Two bodies never breathe or blink in step |

Breath and blink keep running during every act (see `one-owner-per-body.md`). A body that stops breathing for an act reads as a puppet.

Tempo lock: when the sleep bed's pad swells every 4.2 s, the sleeping breath period is 4.2 s too. When a dance plays over music, the dance beat is the music's beat. See `beat-tables.md`.

## Principles, made concrete

### Anticipation

Before the big move, a small move the other way or a build-up:

- A birth gathers: squash down to 0.74 and a 15 Hz tremble growing over 260 ms "until it cannot hold any longer", then the pop.
- A camera journey starts with a small counter-move (4.5 % of a screen, 280 ms) before the long travel.
- A pressed object dips before it swells (`pick`: 1 to 0.90 in 90 ms, then up to 1.24 with `outBack(1.2)`).

### Follow-through and overlap

Parts that hang off the body lag behind it on their own loose springs:

- `lean` follows velocity (1.7 Hz, damping 0.35) and a push term from acceleration.
- `lag` (1.5 Hz, damping 0.22, very loose) drives arms (x0.35), antennae (x0.9), fins and dorsal fins, so they swing on after the body stops.
- Limbs that pop out are staggered: legs at 690 ms, arms at 790 ms, each on its own spring.

### Landing weight

- Arrive on `inQuad` (accelerating), then squash on contact and settle on an underdamped spring: worked example squash 0.85, settle (0.36, 0.40).
- On a walk, detect each touchdown (`lastHop > 0.25, hop < 0.12`) and kick the squash spring's velocity (`-0.9`) for a small thud.
- Give the ground or the shadow a response too (the ground dips 3 pt; the shadow detaches when the body leaves the page and returns as it lands).
- Never end a jump at full speed: the judge's "dead stop" was a leap ending at 8 pt per frame straight to 0. Carry the arrival speed into a squash and settle.

### Squash and stretch that keeps volume

Animate one height factor `sq`; set the width to `1 / sqrt(sq)`. Clamp `sq` to a range the style survives (worked example 0.72...1.32). Taller is thinner, so it never reads as inflating.

### Arcs and easing for bodies

A body's path between two points is an arc (a hop `4 k (1 - k)` on top of the travel) with eased speed, never a straight line at constant speed. The judge's finding: a flight out of a book at about 8.5 pt per frame for 50 frames "reads as a slide through the air more than a jump".

## The foot-slide fix: one shared pace

Feet slide when the gait runs on its own clock while the body travels at constant speed (worked example: a 1.7 Hz gait, about 14-16 pt of foot travel across the grass during each 4-frame touchdown).

Fix with two small owners and one published number:

1. The animator publishes `pace`: how fast the body should go now against its mean, slow while the feet are down, quick in the air: `pace = lerp(1, 0.35 + 1.02 * abs(sin(cycle)), moving)` (the mean of `|sin|` is 2/pi, so `0.35 + 1.02 * 2/pi` averages to about 1).
2. The roamer's time runs at that rate: `roamer.update(dt: dt * pace, ...)`.

Also scale walking speed with body size (a small body takes small steps), so small characters do not skate: worked example top speed `size * 0.42` per second on the ground, `* 0.5` swimming, `* 0.26` floating, "ambling, never hurrying".

## Faces from a pose struct

All expression comes from a handful of numbers in the pose; the drawing (texture, shader or vector) reads them:

| Field | Range | Meaning |
|---|---|---|
| `lids` (left, right) | 0 open ... 1 closed | Blink, sleep, wink, a peek with one eye |
| `pupil` | ~0.7...1.2 | Wonder (wide), focus (small) |
| `eyes` | 0...1 | Eye size; 0 before they pop open at birth |
| `look` | -1...1 x, y | Gaze direction |
| `joy` | 0...1 | Lower lids pushed up into a laugh |
| `mouth` | 0 closed ... 1 wide | Talking, giggling, yawning |
| `smile` | 0...1 | Corner curve |

Faces are a small vocabulary plus rare variation: a mouth set (smile, open with one tooth, tiny, wide, "ooh", sleeping line) and eye counts (two by default, sometimes one, 1 in 40 three) chosen from the body's seed. How a face is drawn is the look's business (`code-made-art`, `shaders-and-rendering`); the worked example's first faces were "too alike" until features were borrowed from another explored look.

Expressive beats from the worked example's birth, all face only: left eye peeks, droops, opens (1540-1930 ms); right follows; pupils widen during the first breath; a quick look aside and back; joy and an open mouth for the giggle (7 bounces a second fading over 420 ms).

## Acts: a small repertoire, each a short story

Worked example lengths: giggle 1.1 s, wave 1.6 s (2.6 Hz), yawn 1.8 s, sigh 2.4 s, stretch 1.6 s, crouch 0.5 s, peek 1.6 s, dance 3.4 s (six beats at 110 bpm, three styles per place picked by seed). Each one:

- starts moving visibly on the first beat (a hop that answers the tap at once), because the judge found a dance whose first big move came 0.65 s after the tap;
- ends by bowing out into the idle, not by stopping;
- has a calm form (face, light, a hint of the arms; see `calm-variants.md`).

## Style notes (variety)

The same pose fields drive very different looks. Decide per look, in the art bible, how motion is rendered:

- **Stepped styles** (pixel art, stop-motion, flip-book): sample the timeline at 8-12 frames a second and hold (`hold` ease or quantised `ms`); exempt those tracks from the step lint and judge the holds instead.
- **Soft materials** (clay, jelly, felt): more squash range, slower settle, overlap on everything.
- **Stiff materials** (card, wood, tin): little squash, motion through hinges, tilts and stands, sharper `outBack`.
- **Line styles** (ink, chalk, neon): life through line boil or width pulse (a shader, `shaders-and-rendering`) on top of the same body motion.

None of these is the default. The look chosen in `art-direction` decides.
