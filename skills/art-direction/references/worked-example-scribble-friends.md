# Worked example: the Scribble Friends art bible

**This is one worked example, not a template.** It shows how a filled-in bible reads. The look it describes, a cut-paper pop-up book, is now in the styles-used registry (`styles-used.md`, entry S1): a new game must not use it, nor its signature elements (violet shadow ink, cream card core edge, pleated limbs, tunnel-book chooser), unless the owner asks by name. Copy the structure and the level of precision, never the values.

Context: a drawing game for children of about 3 on iPad and iPhone. A child scribbles with a colour and the scribble comes alive as a creature; colours mix when painted over each other. Three places: a meadow, an underwater lagoon, a night sky. Learning goal: colour names and mixing. (The game was also free and offline; that was this game's own choice and has nothing to do with its look.)

Condensed from the game's design document, section A3. Hex values and numbers are the real ones.

---

## Decision (A0, condensed)

Three looks were rendered on the same seven shots (meadow tablet landscape with five characters from toddler-like scribbles, lagoon tablet landscape, night phone portrait, meadow phone portrait, character close-up, red + yellow mix, place chooser) and scored: pop-up picture book 53, clay and jelly 45, living watercolour 41. Scores and reasons: `look-scoring.md`. Graft table there too.

## Principle (A3.1)

> A real pop-up book on a table. Everything that is not paint is matte card: hand-cut edges with scissor wobble, a pale card core visible as thickness, brush-streaked gouache surface, fibre relief, soft shadows that widen with distance. Black is never used: shadow ink is violet `#2A2350`. The only gloss on screen is paint: friends, the paint in the tubs, wet strokes, droplets, eyes.

All five parts are there: metaphor (pop-up book on a table), matte (card) vs shiny (paint), the one thing that shines (the child's paint), forbidden colour (black), shadow ink (violet). The principle follows from the learning goal: colour is the lesson, so only the colours being learned are saturated.

## Paint ramps (A3.2)

| Pigment | Base | Shadow | Light |
|---|---|---|---|
| Red | `#E2141F` | `#8E0718` | `#FF4B3E` |
| Yellow | `#FFC60A` | `#EE9200` | `#FFE74F` |
| Blue | `#1C62E6` | `#122C93` | `#55A6FF` |
| Orange | `#FF7A0A` | `#B84300` | `#FFA94A` |
| Green | `#27AE4B` | `#0F6B38` | `#6BDC72` |
| Purple | `#8B3FD4` | `#4E1C8E` | `#B98AF2` |

"Each pigment is a three-stop ramp (shadow, base, light) indexed by lighting, never a multiply of one colour, so red stays red in shade and yellow never goes mustard." Note yellow's shadow is an orange, not a dark yellow. Limbs use `light` mixed 35 % toward the cream card `#FFF8EA`, with `shadow` in the fold valleys. A rainbow is a hue ramp along the body's long axis using the rows above.

## Palette per place and time (A3.3, excerpt)

| Place, time | Far | Mid | Near | Light colour | Shadow ink |
|---|---|---|---|---|---|
| Meadow, morning | sky `#58B0E0`, inner sky `#BFE3EE` | hills `#B7D98A`, `#D3E293` | grass `#7DC46A`, front `#4FA85C` | warm `#FFF3D6` | `#1F6048` at 55 % on grass, `#2A2350` at 35 % on sky |
| Meadow, dusk | `#F6B98A` to `#E88FA0` | hills `#C9B97A`, `#B79A86` | grass `#7FA060` | gold `#FFC98A` then rose `#F2A0A8` | `#3A2A55` at 50 % |
| Meadow, night | `#23215C`, corners `#15133E` | hills `#2E4A5E`, `#35506A` | grass `#2F5A52` | moon `#C9D4FF` at 0.55 | `#0E0C2E` at 60 % |
| Lagoon | surface light `#DDF7F0`, deep `#1F8FB3` | water `#3DBBD3`, `#58C9D6` | sand `#FFE6C6`, kelp `#2E9C83` | aqua `#D8FFF4` | `#0F4A66` at 40 %, further and blurrier than on land |
| Night sky | `#1B1B4B`, corners `#12113A` | rings `#2B2A72`, `#3F3A99`, `#5C55BE` | clouds `#8E7FD6`, `#B9A6EE`, `#D9CBF7` | moon `#FFF6DA` | `#0E0C2E` at 55 % |

The full table also had rows for dawn, the place chooser, the saved-creatures book and the grown-ups screen. Lagoon depth haze: planes 0, 1, 2 mixed 40, 32 and 25 % toward the water colour `#3DBBD3` in the bake.

**Night is its own picture, not a blue meadow.** The moon sits off-centre (64 % of the width; 70 % of the height on the wide stage, 74 % on the tall ones) and the rings open around it toward one corner instead of circling the middle. Every character lays a soft pool of its own colour on the cloud bank below it, so the clouds are lit by the child's creatures.

## Light rig (A3.4, excerpt)

| Place | Key direction | Key | Sky fill | Bounce | Gloss | Rim | Extras |
|---|---|---|---|---|---|---|---|
| Meadow | (-0.42, 0.70, 0.55) | `#FFF3D6` x 1.00 | `#BFE3EE` x 0.35 | grass `#9BD07A` x 0.30 | 0.85 | 0.25 warm | warm window beam drifting 2 % of width over 40 s |
| Lagoon | (0.0, 0.85, 0.50) | `#D8FFF4` x 0.90 | `#58C9D6` x 0.45 | sand `#FFE6C6` x 0.35 | 0.70 | 0.35 aqua | caustics 0.35; three soft shafts baked into back sheets |
| Night | (0.35, 0.75, 0.55), toward the moon | `#FFF6DA` x 0.70 | `#3F3A99` x 0.40 | cloud `#B9A6EE` x 0.30 | 0.60 | 0.55 cream, brighter toward the moon | self glow 0.23, additive halo 18 %, colour pool on clouds 22 % |

The same numbers fed the scenery bake and the runtime character shader; place changes blended the rigs over the journey's light track. Characters always got wrap diffuse, one softbox highlight broken by the brush grooves, a thin-edge tint, bounce from the ground colour, a contact shadow and a cast shadow (none at night: a halo instead).

## Planes (A3.5, excerpt)

| Plane | Meadow / lagoon / night | Camera parallax | Tilt shift |
|---|---|---|---|
| 0 | outer sky / deep water / corner sky | 0 % | 8 pt |
| 1 | inner rings, sun / light, whale / rings, moon | 2 % | 5 pt |
| 2 | hills, windmill / mid water / planets | 4 % | 2.5 pt |
| 3 | ground where characters stand / sand / cloud bank | 6 % | 0 pt (never moves) |
| 4 | near flowers / kelp / front clouds | 9 % | 6 pt, the other way |

At most 9 scenery sprites per place in 5 planes; sheets in one plane never move against each other, so their mutual shadows are baked; only plane-to-plane shadows (at most 4 per place) and moving props' shadows are separate sprites. The paint in the tubs is never tinted by time of day; their card is tinted 30 % toward the place's ambient colour.

## Materials reuse/fix (A3.6, shape only)

A table of rows "material | prototype file | where it goes in the repo | fix", for example: the cut-paper material function and wobble (reused as is); the sheet lighting bake (fix: merge static sheets to at most 9 per place, cut rings into strips because the renderer shades the whole quad, write plane shadows and soft copies separately, write a manifest); the character material (replaced the engine's smooth "vinyl" shader). Then a closed list of 8 numbered engine changes, each with a budget, and one "considered and dropped" line.

## Faces (A3.7)

Two eyes by default (always for the first creature), one now and then, three as a rare surprise (about 1 in 40). Eye white `#FFFFFF` shaded to `#E9E4F2`, pupil `#241A3A`, iris ring in the creature's shadow colour, two highlights, lids in its base colour, a 2 px socket shadow, cheeks `#FF7A8A` at 22 %. Mouths: smile, open with one tooth, tiny, wide, "ooh", sleeping line. Expression from a pose struct (lids, pupil, joy, mouth, smile, look). Blink every 3 to 6 s, 110 ms. The lids, tooth and bigger highlight were grafted from the clay look because "paper faces were too alike".

## Fixes recorded back into the bible

From reviewing the target stills, written into the palette section:
1. Night darker at the corners so the moon glows (it was evenly violet).
2. Night purples pulled toward indigo, and every creature gets a thin feathered cream rim (bright toward the moon, never an even outline) plus a halo, so purple creatures separate from a purple sky.
3. Meadow sky in shadow shaded toward `#9CC7DE`, not beige.
4. Front grass strip gets clover and tufts.
5. The cream inner sky gets a lit ring edge so it stops reading as a blob.
6. The page fold line stops at the ground and never runs behind the characters.

And into the planes section: the prototype baked every shadow into 17 full-stage sheets, so a moving sheet left its shadow behind and every sheet cost a full screen of overdraw; fixed by merging and cutting into strips.

## Measurable look rules (from its acceptance checks)

| Check | Rule |
|---|---|
| Saturation hierarchy | In the meadow shot at 2360 x 1640, mean HSV saturation of character pixels (mask pass) is at least 0.25 higher than of scenery pixels |
| Night contrast | A purple character over each of three night backgrounds (`#5C55BE`, `#8E7FD6`, `#D9CBF7`): the better of body and rim has contrast ratio >= 2.0 |
| Colour fidelity | Mix strip frame 5: result colour within 6 % of its ramp base at the body mean |
| Paint not tinted | Yellow tub paint at night within 8 % of its meadow value |
| Same shape everywhere | The same input is recognisably the same drawn shape in meadow, lagoon and night |
| Hardest visual unit gated | Hero gate signed off by eye with frames attached (real pipeline scored 4.5, 7.5, 8.5 out of 10 over three rounds) |

## What to take from this example

- The principle is five constraints, and every later table follows from it.
- Every hex is written down; nothing is "a warm green".
- Night was recomposed, with its own light position and the subject lighting the scene.
- The light rig is one table read by both the bake and the shaders.
- Review findings became numbered fixes and numbered checks.

What not to take: the paper, the violet ink, the cream card, the pleats, the palette, the three places.
