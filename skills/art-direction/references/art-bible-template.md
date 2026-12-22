# Art bible template

Copy this into the design document's art section (see `game-design-doc`) and fill every table. Every value is a number or a hex; every rule can be checked in a frame. Values in angle brackets are placeholders. Example rows use a neutral felt-and-stitch garden so they are not read as a default; replace them.

Rule for the whole bible: where a number appears here, the code uses that number. When a task and the bible disagree, fix the bible sentence so they agree (the rule for the whole design document lives in `game-design-doc`).

---

## B1. Principle

One paragraph of constraints. It must name all five:

1. **Metaphor**: what physical thing the world is (a felt picture on a sewing table; a print hung on a wall; a stage behind a lit screen).
2. **Matte vs shiny**: what is matte, what is shiny.
3. **The one thing that shines**: the single class of thing allowed to be most saturated, glossy or bright. Usually the thing the player makes or the thing being taught.
4. **Forbidden colours**: often pure black; sometimes pure white or neon.
5. **Shadow ink**: the colour shadows are drawn in, per place if needed, never black.

Example (neutral, felt garden): "A felt picture sewn onto linen on a sewing table. Everything is matte pile; the only shine is morning dew on the seeds the child plants and the drops from the watering can. No black: shadow ink is deep moss `#1E3B2E`; outlines are running stitches in a lighter thread, never a dark line."

Check: every look judge reads this paragraph first and reports any frame that breaks it.

## B2. Pigment ramps (3 stops each)

| Pigment | Base | Shadow | Light | Note |
|---|---|---|---|---|
| <name> | `#......` | `#......` | `#......` | <hue shift of shadow; where used> |

- Every colour used for a subject or the teaching colours has a row. Scenery colours live in B3.
- Shadow stops shift hue (toward warmer or more saturated for warm hues; toward a deeper, slightly shifted hue for cool ones), light stops toward brighter and slightly cooler or warmer by choice. Never a multiply of base.
- Lighting chooses the position on the ramp; a surface facing the viewer shows exactly `base` (see `code-made-art` and `shaders-and-rendering` for the maths).
- Mixed colours (if the game mixes) have their own rows; blends between ramps brighten at the join so neighbours do not turn to mud.
- Secondary materials on the subject (limbs, clothes, accessories) are defined as a rule on the ramp ("light stop mixed 35 % toward the ground colour, shadow stop in the folds").

## B3. Palette per place x time

| Place, time | Far | Mid | Near | Accents | Light colour | Shadow ink (opacity) |
|---|---|---|---|---|---|---|
| <place>, <time> | `#......` | `#......` | `#......` | `#......` | `#......` | `#......` at <n> % |

- One row per place and per time of day, plus menus, choosers and any grown-up screen styled in the game's look.
- Depth haze as a rule: planes 0 to 2 mixed <a>/<b>/<c> % toward <colour>.
- Shadow ink and opacity per surface where it differs (sky vs ground vs water).

### Composition per time of day

A new time of day is a new composition, not a recolour. For each extra time write:

| Time | Light source position (% of width, % of height) | Focal point | What changes besides colour | What the subject does to the scene |
|---|---|---|---|---|
| <night> | <e.g. 64 %, 70 %> | <moon, lamp> | <dark corners, shapes open toward the light, new props> | <casts its own coloured light, glows, reflects> |

## B4. Light rig (data shared by baked and live art)

One key light per place, the same numbers used by the bake and by the runtime shaders. Directions point toward the light: x right, y up, z toward the viewer.

| Place | Key direction (x, y, z) | Key colour x intensity | Fill colour x intensity | Bounce colour x intensity | Gloss | Rim | Extras |
|---|---|---|---|---|---|---|---|
| <place> | (<x>, <y>, <z>) | `#......` x <n> | `#......` x <n> | `#......` x <n> | <0-1> | <0-1, colour> | <moving beam, caustics, self glow> |

- Transitions interpolate the rig (`blend(a, b, t)`), driven by the transition's timeline.
- What every character always gets: <wrap diffuse, one highlight shape, thin-edge tint, bounce from the ground colour, contact shadow, cast shadow or a halo where floating>.

## B5. Planes and z

| z range | Layer | Content | Cap |
|---|---|---|---|
| <0-90> | Scenery | <n sprites in m planes> | <max sprites per place> |
| ... | ... | ... | ... |

| Plane | Content per place | Camera parallax | Device-tilt shift (if any) |
|---|---|---|---|
| 0 | <far> | <0 %> | <n pt> |
| ... | | | |

- Name the plane where the player acts; it never moves, so nothing slides away from a finger.
- Which shadows are baked inside a plane, which are separate sprites (plane-to-plane shadows, moving props).
- Soft-focus rule if used (pre-blurred copies, order and timing): owned by `code-made-art` and `shaders-and-rendering`; record only the look decision here.

## B6. Materials: what to reuse, what to fix

Exploration code is mined, not thrown away. Copy what is reused into the repository first; scratch folders are not durable.

| Material | Reuse (prototype file, repo-relative) | Goes to | Fix |
|---|---|---|---|
| <material function> | <prototypes/look-a/Material.swift> | <tools/bake/> | <what must change> |
| Not reused | <files> | | reference only |

Add a closed, numbered list of engine changes the look needs, each with a budget (for example "+4 ms at most on the reference machine"), and a "considered and dropped" line.

## B7. Faces

| Part | Rule |
|---|---|
| Eyes | <count by default, rare variants and odds (e.g. 1 in 40), white shade, pupil colour, iris ring colour from the character's ramp, highlights> |
| Lids | <colour from the character's base> |
| Mouths | <set of shapes: smile, open, tiny, wide, ooh, sleeping> |
| Cheeks | <colour, opacity> |
| Seating | <how the eye sits in the material: socket shadow, stitch, bevel> |
| Driven by | <a pose struct: lids, pupil, joy, mouth, look> |
| Blink | <every n-m s, duration ms> |

Faces must read at the smallest on-screen size the game uses; check it in the phone shots.

## B8. Measurable look rules

Each becomes a numbered acceptance check in the design document and is measured on a named shot by `render-judge-fix-loop`.

| Rule | Measure | Threshold | Shot |
|---|---|---|---|
| Saturation hierarchy | mean HSV saturation of the shining class (mask pass) minus mean of the rest | >= <0.25> | <main_tablet> |
| Contrast in the hardest place | WCAG contrast ratio of subject (or its rim) vs each background behind it | >= <2.0> | <night_phone> |
| Colour fidelity | mean colour of fully covered subject pixels vs the B2 base | within <6 %> | <learning moment> |
| Subject not tinted by time of day | mean colour of the shining class at night vs day | within <8 %> | <night vs day> |
| Same input, same shape | the same generated input is recognisably the same shape in every place | by eye, frames attached | <each place> |

The checker must not read the numbers it checks: re-type the expected values in the test.

## B9. Fixes log

Every look finding from a review is written here as a numbered fix, with the shot it came from. Agents read this before changing anything in the look.

| Fix | From (review, shot) | Change |
|---|---|---|
| 1 | <art review round 1, night_phone> | <night darker at the corners so the moon glows> |
