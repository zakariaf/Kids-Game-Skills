# Art bible template

Copy this into the design document's art section (see `game-design-doc`) and fill every table. Sections marked *optional by look* (time-of-day compositions in B3, B4, the plane table in B5, B7) are filled when the look uses them; otherwise write `Not used in this look: <reason from the principle>`. Every value is a number or a hex; every rule can be checked in a frame. Values in angle brackets are placeholders. The example is a chalk-on-slate look, a medium not shown in the gallery or the registry, so it is not read as a default; replace it.

The template fixes the method, not the answers: how the subject stands out, whether shadows exist, whether black is used and how many stops a pigment has are choices of the look.

Rule for the whole bible: where a number appears here, the code uses that number. When a task and the bible disagree, fix the bible sentence so they agree (the rule for the whole design document lives in `game-design-doc`).

---

## B1. Principle

One paragraph of constraints. It must name all five:

1. **Metaphor**: what physical thing the world is (chalk on a slate; a print hung on a wall; a stage behind a lit screen).
2. **Matte vs shiny**: what is matte, what is shiny or glowing (it may be "nothing shines").
3. **How the subject stands out**: how the thing the player makes, or the thing being taught, is marked out from the rest: saturation, value, glow, outline, scale or motion. Name the means and what the rest of the picture gives up for it.
4. **Forbidden colours**: what this look never uses. Black is not forbidden by rule: it is avoided by default (it flattens shading and reads as a hole) and used only by choice, when the look is built on it (a lead line, a key block, a slate, a silhouette).
5. **How shadows are drawn**: a shadow ink colour per surface, a hard offset copy, a glow, overlap only, or none.

Example (neutral, chalk on slate): "Chalk drawings on a near-black green school slate `#1F2A26`, seen flat on; the dark ground is chosen, not a shadow. Everything is dry matte chalk; nothing is glossy. The subject stands out by value and line weight: the child's drawings are thick, fully pressed strokes in the three bright sticks, the scenery is thin, half-wiped chalk at about 40 % opacity. Forbidden: solid white fills larger than a fingertip (they glare) and any colour outside the twelve-stick box. Shadows: none cast; depth by overlap and smudge."

Check: every look judge reads this paragraph first and reports any frame that breaks it.

## B2. Pigment stops (written by hand)

| Pigment | Base | Shadow | Light | Note |
|---|---|---|---|---|
| <name> | `#......` | `#......` | `#......` | <hue shift of shadow; where used> |

- Shaded looks use three stops (shadow, base, light). Flat-print or indexed looks write their own ink set instead (for example two flat inks plus paper, or an indexed palette with its steps); replace the columns to match. Either way the stops are chosen by hand, never one colour multiplied darker.
- Every colour used for a subject or the teaching colours has a row. Scenery colours live in B3.
- Where the look shades, shadow stops shift hue (toward warmer or more saturated for warm hues; toward a deeper, slightly shifted hue for cool ones), light stops toward brighter and slightly cooler or warmer by choice. Never a multiply of base.
- Lighting chooses the position on the ramp; a surface facing the viewer shows exactly `base` (see `code-made-art` and `shaders-and-rendering` for the maths).
- Mixed colours (if the game mixes) have their own rows; blends between ramps brighten at the join so neighbours do not turn to mud.
- Secondary materials on the subject (limbs, clothes, accessories) are defined as a rule on the ramp ("light stop mixed 35 % toward the ground colour, shadow stop in the folds").

## B3. Palette per place x time

| Place, time | Far | Mid | Near | Accents | Light colour | Shadow ink (opacity), or none |
|---|---|---|---|---|---|---|
| <place>, <time> | `#......` | `#......` | `#......` | `#......` | `#......` | `#......` at <n> % |

- One row per place, scene or level and per time of day the game has (a one-scene game with one time of day has one row), plus menus, choosers and any grown-up screen styled in the game's look. Rename the columns to the look's own layers if it has no far/mid/near.
- If the look uses depth haze: planes 0 to 2 mixed <a>/<b>/<c> % toward <colour>.
- If the look casts shadows: shadow ink and opacity per surface where it differs (sky vs ground vs water).

### Composition per time of day (optional by look)

A new time of day is a new composition, not a recolour. For each extra time write the table below, or `Not used in this look: <reason>` (for example: one time of day only):

| Time | Light source position (% of width, % of height) | Focal point | What changes besides colour | What the subject does to the scene |
|---|---|---|---|---|
| <night> | <e.g. 64 %, 70 %> | <moon, lamp> | <dark corners, shapes open toward the light, new props> | <casts its own coloured light, glows, reflects> |

## B4. Light rig (data shared by baked and live art; optional by look)

Fill when the look is lit; otherwise write `Not used in this look: <reason>` (for example: flat print, no shading). Emissive looks list their glow sources (position, colour, radius, what they light) instead of a key light.

One key light per place, the same numbers used by the bake and by the runtime shaders. Directions point toward the light: x right, y up, z toward the viewer.

| Place | Key direction (x, y, z) | Key colour x intensity | Fill colour x intensity | Bounce colour x intensity | Gloss | Rim | Extras |
|---|---|---|---|---|---|---|---|
| <place> | (<x>, <y>, <z>) | `#......` x <n> | `#......` x <n> | `#......` x <n> | <0-1> | <0-1, colour> | <moving beam, caustics, self glow> |

- Transitions interpolate the rig (`blend(a, b, t)`), driven by the transition's timeline.
- If lit, what every character always gets: <wrap diffuse, one highlight shape, thin-edge tint, bounce from the ground colour, contact shadow, cast shadow or a halo where floating>.

## B5. Planes and z

| z range | Layer | Content | Cap |
|---|---|---|---|
| <0-90> | Scenery | <n sprites in m planes> | <max sprites per place> |
| ... | ... | ... | ... |

Plane table (optional by look): fill when the look has depth planes, otherwise write `Not used in this look: <reason>` (for example: one flat page).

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

## B7. Faces (optional by look)

Fill when the game has faces; otherwise write `Not used in this look: <reason>` (for example: no characters, only machines).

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
| Focus hierarchy (one measure chosen for this look) | for example: mean HSV saturation of the subject class (mask pass) minus the rest (>= 0.25); or WCAG value contrast of subject vs surround; or outline contrast; or glow coverage | <threshold> | <main_tablet> |
| Contrast in the hardest place | WCAG contrast ratio of subject (or its rim) vs each background behind it | >= <2.0> | <night_phone> |
| Colour fidelity (when a colour must stay true) | mean colour of fully covered subject pixels vs the B2 base | within <6 %> | <learning moment> |
| Subject not tinted by time of day (when there is more than one) | mean colour of the subject class at night vs day | within <8 %> | <night vs day> |
| Same input, same shape | the same generated input is recognisably the same shape in every place | by eye, frames attached | <each place> |

The checker must not read the numbers it checks: re-type the expected values in the test.

## B9. Fixes log

Every look finding from a review is written here as a numbered fix, with the shot it came from. Agents read this before changing anything in the look.

| Fix | From (review, shot) | Change |
|---|---|---|
| 1 | <art review round 1, night_phone> | <night darker at the corners so the moon glows> |
