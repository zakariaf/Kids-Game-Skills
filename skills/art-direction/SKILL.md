---
name: art-direction
description: "Explores several distinct visual styles for a kids' game, scores them from rendered frames and writes the art bible (principle, ramps, palettes, light rig, planes, faces) with a registry of styles already used. Use when choosing or changing a game's look. Not for drawing code (code-made-art)."
license: MIT
---

# Art direction

A look is chosen by rendering several real, very different looks of the same scenes and judging the pictures, never by describing one look and building it. The chosen look is then written down as constraints and numbers (the art bible) so many agents can draw in it and a measurement can tell when they drift.

**Scope boundary.** This skill owns style exploration, the style axes, the look-scoring rubric, the graft table, the art bible and the styles-used registry. How the pixels are drawn (seeds, style filters, material function, bake) belongs to `code-made-art`; runtime shading and GPU cost to `shaders-and-rendering`; judging the finished game's frames to `render-judge-fix-loop`; running look agents in parallel to `multi-agent-game-build`; where the bible sits in the design document to `game-design-doc`; the learning goal, core verb and age band the look must serve to `child-game-concept`. Where a look touches a business or infrastructure screen (a purchase sheet, a sign-in page, store artwork): out of scope here; use your own skill for it. **Variety:** this skill teaches a method, not a look. The cut-paper pop-up book of Scribble Friends is a worked example and is now in the styles-used registry; a new game explores at least three other looks and ships one that was not shipped before.

## Rules that must hold

1. **Explore at least three looks before choosing, and render each one.** Three is the floor; four or five is better when time allows.
   Why: in the worked example the look that scored best on paper (clay and jelly scored 10/10 for charm) lost once frames showed it turned every scribble into the same fat knot. Only rendered frames show that.
2. **Every look differs from every other candidate on at least 3 of the 5 style axes** (medium/material, light, shape language, palette strategy, space/camera; see `references/style-axes.md`), **and from every shipped (S) entry in `references/styles-used.md` on at least 3 of 5**, without reusing that entry's signature elements (for the worked example: violet shadow ink, pleated paper limbs, cream card core) unless the owner asks for them by name. **Explored (E) entries and concept mockups are not banned:** a look closer than 3 to one must cite why that entry lost and state what is different this time.
   Why: three recolours of one idea are one exploration, not three; and without a registry every game drifts back to the last look that worked. Banning only what shipped keeps the style space open as the registry grows.
3. **Render the same scenes in every look, at real device pixel sizes.** Same shot list, same characters, same arbitrary player input, same hardest place (usually a dark or night scene), a close-up and the learning moment. At least one tablet landscape, one phone portrait and the tightest screen you support.
   Why: looks can only be compared on identical content; a look tuned on a showcase shot hides its failures on the shot it skipped.
4. **Each look agent criticises its own frames harshly for 3 to 4 rounds and fills a mandatory `weaknesses` field.** The bar is a frame someone would stop scrolling for, not "good for code-made art".
   Why: an agent left to itself stops after round one and describes its look as finished; a forced weaknesses field gives the director honest cons to weigh.
5. **Score on six axes derived from the product, 0 to 10 each, total /60, and justify every score with something visible in a named frame.** The six: first glance; charm for the age band; clarity of the learning goal; robustness to arbitrary player input; carries every place; running cost. Rename them to your product, do not swap them for taste words (`references/look-scoring.md`).
   Why: criteria from the product make the choice defensible and repeatable; "the watercolour granulation mottles the blue and green bodies" can be checked, "feels less magical" cannot.
6. **Decide running cost from the architecture each look needs, not from how it feels.**
   Why: in the worked example the clay scenery was a frozen path-traced plate per aspect ratio (about 16 bakes of 32 minutes), so nothing in it could move; the paper scenery was separate sprites that could parallax, sway and rise. That difference decided the cost axis.
7. **Pick one look, then graft features (not styles) from the losers in a graft table** (From | What | Why).
   Why: prototypes are mined, not discarded. Two half-styles mixed give mud; one look with a borrowed blink, a borrowed wet-front or a borrowed relighting trick gets better.
8. **The bible's principle paragraph is constraints, not adjectives.** It names the physical metaphor, what is matte and what is shiny or glowing, how the subject or the thing taught stands out (saturation, value, glow, outline, scale or motion), the colours the look forbids, and how shadows are drawn (a shadow ink, a hard offset, a glow, or none). Black is avoided by default and used only by choice (a lead line, a key block, a slate); the bible says which.
   Why: "warm and magical" cannot be checked; "shadow ink is X, only the player's creation is glossy" or "the subject is the only thick, full-value line" can be checked in every frame by any agent.
9. **Every pigment has its stops written by hand, never one colour multiplied darker:** three (shadow, base, light) for shaded looks; the look's own ink set for flat-print or indexed looks. Where a look shades, shadow stops shift hue (a yellow's shadow is an orange, not a dark yellow).
   Why: multiply turns red brown and yellow mustard in shade; a child must see the same red in sun and in shade.
10. **Write a palette table for every place (scene or level) and time of day the game has, with every hex, and treat a new time of day as a new composition, not a recolour.** A one-scene game has one row.
    Why: a recoloured day reads as "the same place with the lights off". In the worked example night got its own off-centre moon, dark corners and light pools cast by the characters; that is what made it a picture.
11. **When the look is lit, light is data: one key-light rig per place (direction, colour, intensity, fill, bounce, rim, gloss) used by baked and live art alike.** Transitions interpolate the data. Emissive looks list their glow sources instead; flat-print looks write "Not used in this look" with the reason.
    Why: when baked scenery and live characters are lit by different guesses, characters look pasted on.
12. **Look rules are measurable and become numbered acceptance checks.** At least: a focus-hierarchy measure chosen for this look (a saturation gap between the subject and the rest, value contrast, outline contrast or glow coverage), a contrast floor for the hardest place, and a colour-fidelity tolerance for any colour that must stay true (the teaching colours).
    Why: style drifts quietly across many agents and rounds; a number catches it the day it happens.
13. **Review findings about the look go back into the bible as numbered fixes**, and the hero frame of the shipping pipeline must earn the target still at a gate before other art streams tune looks.
    Why: the target stills of an exploration are often made by code that will not ship (the worked example's were); the bible has to say so honestly and the gate has to prove the real pipeline can match them.
14. **When a look ships, add it to the registry; add the explored-but-not-shipped looks too.**
    Why: the registry is what keeps the next game from looking like this one.

## Workflow

1. **Gather inputs.** From `child-game-concept`: age band, learning goal, core verb, the places and times of day, the hardest kind of player input (scribbles, fast taps, many fingers). From this skill: `references/styles-used.md` (the seed) merged with the owner's own registry outside the skill (`~/.kids-game-skills/styles-used.md` by default, or the path the owner named; create it if missing), plus the "Styles avoided" and A0 sections of any earlier game's `DESIGN.md` beside this folder. Write the merged avoid list at the top of a `LOOKS.md` scratch note.
2. **Choose candidates.** Pick 3 to 5 directions from `references/style-catalogue.md` or invent new ones. Fill the axis grid in `references/style-axes.md` for every candidate and every registry entry; drop or change any candidate closer than 3 to another candidate or to a shipped entry; for an explored entry closer than 3, write the stated difference. Write each direction as a two-sentence brief that names its medium, light, shape language, palette strategy and camera.
3. **Fix the shot list** once for all looks (see `templates/look-agent-brief.md`): the main place on a tablet in landscape, a second place, the hardest place on a phone in portrait, the main place on a phone in portrait, a close-up of one character (face, limbs, material), the learning moment, and one menu or chooser screen. Use the same generated player input in every look (for a drawing game: a loop, a zigzag, a wobbly circle, a single line, a dot).
4. **Brief one look agent per direction** with `templates/look-agent-brief.md`. Each renders offscreen at real device sizes, opens every PNG, critiques and improves for 3 rounds (4 for a showpiece), and returns `name, pitch, images, palette, techniques, files, weaknesses`. With several agents running at once, see `multi-agent-game-build`; alone, do the looks one after another with the same brief.
5. **Direct.** A director (a separate agent, or you after a break from the frames) opens every image at full size and at crops, scores each look with `references/look-scoring.md`, writes one verdict line per axis that cites a frame, picks the winner, fills the graft table and writes an honest-status paragraph (what is proven, what came from code that will not ship). If the owner is available, the look is their decision: show the frames and the table and let them pick; if not, choose and report the choice and the runner-up.
6. **Write the art bible** from `references/art-bible-template.md`: principle, pigment stops, palette per place x time, light rig, planes and z, materials reuse/fix, faces, measurable look rules, numbered fixes. Sections the look does not use say `Not used in this look: <reason>`. `references/worked-example-scribble-friends.md` shows one filled-in bible; copy the structure, not the values.
7. **Turn the look rules into numbered acceptance checks** (focus hierarchy, contrast floor, colour fidelity, "the same input reads as the same shape in every place") and hand them to `game-design-doc`; the shots that measure them belong to `render-judge-fix-loop`.
8. **Gate the hero.** The first thing built in the shipping pipeline is the hardest visual unit (usually the main character close-up). Judge it side by side with the target still; when it fails, change resolution or method, not the look. Only after it passes do the other art streams tune looks.
9. **Feed back.** Each look finding from a judge or critic becomes a numbered fix in the bible (Fix 1, Fix 2...) and, where it can be measured, a new acceptance check.
10. **Update the owner's registry** (the file outside the skill named in step 1) when the game ships (or the look is frozen): the shipped look with its axis values and signature elements, and every explored look with its score and why it lost, in the format of `references/styles-used.md`. Copy the merged avoid list into the new game's design document. Optionally propose the entries to the public skills repository so other people's games avoid them too.

## Definition of done

- [ ] At least three looks were rendered; each pair differs on at least 3 of the 5 axes; each differs from every shipped registry entry on at least 3 of 5, and any closer than 3 to an explored entry states its difference (axis grid filled in, kept in the design notes).
- [ ] Every look was rendered on the same shot list at real device pixel sizes, including a phone portrait, the hardest place, a close-up and the learning moment.
- [ ] Every look has 3 or more critique rounds recorded and a non-empty weaknesses field.
- [ ] The scoring table has six product-derived axes, totals /60, and each score cites a named frame.
- [ ] A graft table lists features (not styles) taken from the losing looks, each with a why.
- [ ] The art bible has: principle paragraph (metaphor, matte vs shiny, how the subject stands out, forbidden colours, how shadows are drawn), hand-written stops for every pigment (three for shaded looks, the look's ink set otherwise), a palette row for every place x time with every hex, a z table and a materials reuse/fix table; and a light rig table used by both baked and live art, a planes table and a face vocabulary, each filled or marked `Not used in this look: <reason>`.
- [ ] Every extra time of day, if the game has one, has its own composition notes (light position, focal point, what changes besides colour).
- [ ] At least three look rules are written as numbers (a focus-hierarchy measure, contrast ratio, colour tolerance) and numbered as acceptance checks.
- [ ] An honest-status paragraph says which target frames came from code that will not ship and names the gate that must prove the real pipeline.
- [ ] The owner's styles-used registry (outside the skill) has entries for the chosen look and every explored look, or a dated note saying they will be added at ship.

## Anti-patterns

- Choosing a look from a written pitch or a mood list without rendering it.
- "Three looks" that are one look in three palettes (same medium, same light, same camera).
- Starting from the previous game's look "because it worked", or from the worked example's paper.
- Judging looks on different scenes, or on a showcase shot only, or only at tablet size.
- Scores with no frame observation ("7, feels softer").
- A cost axis scored by feel; a look whose scenery cannot move scored as cheap.
- Merging two losing styles into the winner instead of grafting single features.
- A principle paragraph of adjectives ("cosy, magical, vibrant").
- Shadows made by multiplying the base colour, or pure black shadow and outlines by default.
- Night as the day scene with a blue tint; dusk as a colour filter.
- Separate guesses at lighting for scenery and for characters.
- Nothing marks the subject (especially the thing being taught) out from the rest of the picture.
- Treating exploration stills made by an offline solver as proof the shipped pipeline can do it.
- Review fixes made in code but never written back to the bible, so the next agent undoes them.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done list | Always first |
| `references/style-axes.md` | The five axes, their values, how to measure distance between two looks, a worked comparison | Choosing candidates (step 2); checking a look against the registry |
| `references/style-catalogue.md` | 17 style families with shape filter, material, ramp idea, shadow rule, edge, texture, detail rule and risks for children | Looking for candidate directions (step 2) |
| `references/styles-used.md` | The one registry rule; seed registry of shipped, explored and mockup looks with axis values and signature elements; the owner's own registry outside the skill; how to add an entry | Step 1 (read), step 2 (avoid) and step 10 (record) |
| `references/look-scoring.md` | The six-axis rubric, score anchors, verdict format, worked score table, graft table form, honest status | Directing (step 5) |
| `references/art-bible-template.md` | Fill-in skeleton of the art bible with measurable look rules and the fixes log | Writing the bible (step 6) |
| `references/worked-example-scribble-friends.md` | One real bible, condensed and labelled as a worked example of a look that is now used | Seeing how a filled-in bible reads; not to copy |
| `templates/look-agent-brief.md` | Brief for one look agent: shot list, device sizes, rounds, critique list, output schema | Briefing look agents (step 4) |

## Related skills

- `child-game-concept`: the learning goal, age band and places the look must serve; read it before step 1.
- `code-made-art`: turns the bible into drawing code (style filter, material function, ramps, bake).
- `shaders-and-rendering`: what the look costs at runtime; where baked ends and live begins.
- `render-judge-fix-loop`: the offscreen shots, measurement helpers and art rubric that check the look in the built game.
- `multi-agent-game-build`: running several look agents and a director in parallel.
- `game-design-doc`: where the decision, scores, graft table and bible live in DESIGN.md.
