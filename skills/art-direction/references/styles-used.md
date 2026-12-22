# Styles-used registry

The looks already shipped, explored or shown as concept mockups by games made with these skills.

## The rule (one rule, used everywhere)

- **Shipped (S) entries are off the table as a whole look.** A candidate must differ from every S entry on at least 3 of the 5 axes in `style-axes.md` (distance >= 3) and must not reuse that entry's signature elements, unless the owner asks for one by name.
- **Explored (E) entries, including concept mockups, are not banned.** A candidate close to one (distance < 3) is allowed only with a stated difference: cite why that entry lost (or what its mockup's judge noted) and say in the brief what is different this time. Never reuse a mockup's renderer as the look.
- Candidates for one game still differ from each other on at least 3 of 5 axes.

Because explored entries are not banned, the registry can grow by several entries per game without using up the style space.

## Two layers: the seed and your own registry

1. **The seed** is this file. It ships with the skill and holds the looks made by the people who wrote these skills. An installed copy can be overwritten on update, and each project may get its own copy, so do not record your own games only here.
2. **Your own registry** is a file outside the skill: `~/.kids-game-skills/styles-used.md` by default, or a path the owner names once (write the path into the design document). Create it on first use with the same headings as this file.

Read both at the start (art-direction step 1) and merge them into one avoid list. Record new entries in your own registry (step 10). If earlier game folders sit beside the new one, also read the "Styles avoided" and A0 sections of their `DESIGN.md`. To share a look with everyone, propose it to the public repository as a pull request against this file.

Copy the merged "Avoid list" into the new game's design document (the `Styles avoided` section) at the start of every project.

---

## Shipped

### S1. Cut-paper pop-up book (worked example)
- Game: Scribble Friends (ages about 3; core verb: scribble and it comes alive; learning goal: colour mixing). Look chosen in a three-way exploration, score 53/60.
- Axes: medium = matte cut card with gouache paint; light = warm directional studio key, soft shadows widening with distance; shape = hand-cut edges with scissor wobble, visible card thickness; palette strategy = pale desaturated matte world, only the player's paint saturated and glossy; space = layered planes with parallax, tilt-driven diorama.
- Signature elements (do not reuse unless asked): violet shadow ink instead of black; cream card core showing as an edge; pleated concertina limbs, fan fins and fan wings; tunnel-book place chooser; bristle-groove gouache characters; moonlit cream rim at night.
- Full bible: `worked-example-scribble-friends.md`.

## Explored, not shipped

### E1. Clay and jelly (Scribble Friends exploration)
- Axes: medium = plasticine and jelly; light = soft global light with rim, path-traced; shape = rounded blobs with fingerprints; palette strategy = soft pastels, glossy everywhere; space = tilt-shift tabletop with depth of field.
- Score 45/60 (charm 10, arbitrary scribbles 6, carries places 7, cost 6).
- Why it lost, from the frames: every scribble became a similar fat knot (the drawn shape was no longer readable); the colour-mix frame went marbled and muddy; scenery was a frozen path-traced plate per aspect ratio (about 16 bakes of 32 minutes), so nothing in it could move.
- What was grafted from it: eyelids, blink, a single tooth, a sleeping moon face, a bigger eye highlight.

### E2. Living watercolour (Scribble Friends exploration)
- Axes: medium = wet pigment on paper; light = golden-hour light shafts and glow; shape = bleeding soft edges with granulation; palette strategy = luminous warm analogous glazes; space = painted backdrop.
- Score 41/60 (colour clarity 6, cost 6).
- Why it lost, from the frames: granulation mottled the blue and green bodies; at night the characters lost saturation, which hurt a game whose lesson is colour.
- What was grafted from it: the wet front for mixing (new colour bleeds in from the touch point); characters relit by each place (caustics underwater, lantern glow at night).

### E3. Ink-wash paper-cut dusk (lantern concept, abandoned)
- Concept: one-thumb "hold to rise" lantern game, portrait phone; dropped for a better fit to the audience before a winner was picked.
- Brief: stacked silhouettes of hills and trees fading into warm mist, big low moon, visible paper grain, the lantern as the one warm light.
- Axes: medium = ink wash with paper-cut silhouettes; light = backlit dusk with one warm source; shape = silhouette layers; palette strategy = near-monochrome mist plus one warm accent; space = side-scrolling layered planes.
- Note: shares "layered paper" with S1; a new candidate in this direction must move away from S1 on light, palette strategy and camera, which this one already does.

### E4. Night-water mirror lagoon (lantern concept, abandoned)
- Brief: luminous indigo sky with stars and soft aurora, reeds and willow branches, everything mirrored in still water below, lantern light and fireflies reflected with gentle ripples.
- Axes: medium = painted night scene; light = emissive points over dark; shape = soft organic shapes; palette strategy = dark ground with glowing accents; space = mirrored composition around a horizon.

### E5. Ember storybook sunset (lantern concept, abandoned)
- Brief: saturated coral-to-violet gradients, light shafts, floating islands of foliage, thick atmosphere, a palette that shifts through dusk, night and dawn as you travel.
- Axes: medium = painterly storybook; light = volumetric-looking shafts; shape = rounded floating islands; palette strategy = saturated analogous gradient; space = deep layered sky.

The lantern exploration was stopped before its director scored these looks; they are recorded so the same briefs are not reissued unchanged.

## Shown as concept mockups (not built)

Four looks rendered as single stills, each by one Swift file in `gallery/concepts/<name>/render.swift` of the skills repository, and shown in its README. They are explored entries: allowed with a stated difference, and the mockup renderer is never reused as the look. Their concepts are in `games-made.md` of `child-game-concept`.

### E6. Lacquered wood toy board (Marble Machines mockup)
- Concept: place ramps, a seesaw, a spring and a fan so a marble reaches the bucket; ages 6-9.
- Axes: medium = lacquered wood, turned beech and a glass marble on a pegboard; light = warm top-left key with soft drop shadows and glossy lacquer highlights; shape = turned and routed rounded toy parts held by pegs and screws; palette strategy = natural wood ground with primary-coloured lacquered toys; space = flat frontal board on a plank table.
- Signature elements: pegboard with drilled holes; turned beech peg figures; brass screw heads; wooden tray inventory with count badges; dotted path trail.

### E7. Felt and blanket stitch (Bridge of Numbers mockup)
- Concept: drag number planks into a gap until they add up to the target, then test the bridge; ages 6-9.
- Axes: medium = felt and wool with stitching and yarn; light = soft top-left key with soft fabric shadows; shape = bevelled felt cut-outs with fuzzy edges and dashed stitch outlines; palette strategy = muted sunny felt colours everywhere with contrasting thread; space = flat frontal side-on landscape in stacked bands.
- Signature elements: blanket-stitch outlines; running stitch on every edge; a felt sign hanging on yarn; button counters; curly-wool sheep.

### E8. Back-lit stained glass (Little Pond mockup)
- Concept: add plants, snails, fish and frogs and watch the water clear; ages 6-9.
- Axes: medium = streaky, hammered and seedy glass in lead; light = transmitted light from behind with bloom and rays; shape = cells bounded by dark lead lines; palette strategy = saturated jewel tones everywhere, separated by dark lead; space = flat frontal window, cross-section above and below the water.
- Signature elements: leaded cames with a lit bevel; a sun rosette with radiating panes and bloom; round medallion inventory in lead frames.

### E9. Watercolour and ink page (Singing Garden mockup)
- Concept: plant flowers on the sky's staff lines and a bee sings them as a tune; ages 3-5.
- Axes: medium = transparent watercolour glazes and a sepia/indigo pen line on cold-press paper; light = clear daylight from the upper left, the sun's halo lifted out of the wet sky; shape = wobbly wet edges with dried rims under a loose, swelling pen line; palette strategy = transparent glazes on white paper, granulation only in the blues and violets; space = flat frontal page with a deckled, unpainted border.
- Signature elements: deckled unpainted paper border; staff lines across the sky; pen line sitting off the colour; flowers as notes.
- Difference from E2 (living watercolour): E2 lost because granulation mottled the subjects and night drained their colour. E9 keeps a pen contour around every subject so its shape and colour read whatever the wash does, keeps granulation off the subjects, uses clear daylight instead of golden-hour shafts, and frames the scene as a bordered page. Distance to E2 is still below 3 (medium and shape are close), so this is a stated difference, not a new direction.

---

## Avoid list (copy into each new design document)

| Entry | Status | Do not reuse as a whole look | Signature elements to avoid |
|---|---|---|---|
| S1 Cut-paper pop-up book | shipped | yes | violet shadow ink, cream card core edge, pleated limbs/fins/wings, tunnel-book chooser, bristle gouache characters |
| E1 Clay and jelly | explored | allowed with a stated difference | frozen path-traced scenery |
| E2 Living watercolour | explored | allowed with a stated difference | granulation on the subject |
| E3 Ink-wash paper-cut dusk | explored | allowed with a stated difference | none |
| E4 Night-water mirror lagoon | explored | allowed with a stated difference | none |
| E5 Ember storybook sunset | explored | allowed with a stated difference | none |
| E6 Lacquered wood toy board | concept mockup | allowed with a stated difference; do not reuse the mockup renderer as the look | pegboard holes, turned beech peg figures, brass screws |
| E7 Felt and blanket stitch | concept mockup | allowed with a stated difference; do not reuse the mockup renderer as the look | blanket-stitch outlines, hanging felt sign on yarn, button counters |
| E8 Back-lit stained glass | concept mockup | allowed with a stated difference; do not reuse the mockup renderer as the look | leaded cames with lit bevel, sun rosette |
| E9 Watercolour and ink page | concept mockup | allowed with a stated difference; do not reuse the mockup renderer as the look | deckled paper border, staff lines in the sky |

---

## How to add an entry

Add entries to your own registry (see "Two layers" above) when a look is frozen or the game ships, and add every explored look of that game at the same time. Number your own entries on from the seed (S2, E10, ...) or prefix them with your game's name so they do not clash after an update.

```markdown
### S<n> / E<n>. <Look name>
- Game: <name> (age band; core verb; learning goal). <How it was chosen, score /60>.
- Axes: medium = ...; light = ...; shape = ...; palette strategy = ...; space = ...
- Signature elements (do not reuse unless asked): <3-6 concrete, recognisable features>
- Why it lost / what was grafted (explored entries): <frame observations, not opinions>
```

Then add a row to the avoid list. Signature elements are the things a player would recognise across games (a shadow colour, a limb idea, a chooser object), not general properties such as "warm light".
