# Styles-used registry

The looks already shipped or explored by games made with these skills. A new game's candidate looks must each differ from every entry here on at least 3 of the 5 axes in `style-axes.md`, and must not reuse an entry's signature elements unless the owner asks for one by name.

**Shipped** entries are off limits as a whole look. **Explored** entries were rendered and lost (or the game was dropped); they may be explored again, but read why they lost first and say in the brief what is different this time.

Copy the "Avoid list" at the bottom into the new game's design document (the `STYLES-AVOIDED` section) at the start of every project.

---

## Shipped

### S1. Cut-paper pop-up book (worked example)
- Game: Scribble Friends (ages about 3; core verb: scribble and it comes alive; learning goal: colour mixing). Look chosen in a three-way exploration, score 53/60.
- Axes: medium = matte cut card with gouache paint; light = warm directional studio key, soft shadows widening with distance; shape = hand-cut edges with scissor wobble, visible card thickness; palette strategy = pale desaturated matte world, only the player's paint saturated and glossy; space = layered planes with parallax, tilt-driven diorama.
- Signature elements (do not reuse unless asked): violet shadow ink instead of black; cream card core showing as an edge; pleated concertina limbs, fan fins and fan wings; tunnel-book place chooser; bristle-groove gouache characters; moonlit cream rim at night.
- Full bible: `worked-example-scribble-friends.md`.

## Explored, not shipped

### E1. Clay and jelly (Scribble Friends exploration)
- Axes: plasticine and jelly; soft global light with rim, path-traced; rounded blobs with fingerprints; soft pastels, glossy; tilt-shift tabletop with depth of field.
- Score 45/60 (charm 10, arbitrary scribbles 6, carries places 7, cost 6).
- Why it lost, from the frames: every scribble became a similar fat knot (the drawn shape was no longer readable); the colour-mix frame went marbled and muddy; scenery was a frozen path-traced plate per aspect ratio (about 16 bakes of 32 minutes), so nothing in it could move.
- What was grafted from it: eyelids, blink, a single tooth, a sleeping moon face, a bigger eye highlight.

### E2. Living watercolour (Scribble Friends exploration)
- Axes: wet pigment on paper; golden-hour light shafts and glow; bleeding soft edges with granulation; luminous warm glazes; painted backdrop.
- Score 41/60 (colour clarity 6, cost 6).
- Why it lost, from the frames: granulation mottled the blue and green bodies; at night the characters lost saturation, which hurt a game whose lesson is colour.
- What was grafted from it: the wet front for mixing (new colour bleeds in from the touch point); characters relit by each place (caustics underwater, lantern glow at night).

### E3. Ink-wash paper-cut dusk (lantern concept, abandoned)
- Concept: one-thumb "hold to rise" lantern game, portrait phone; dropped for a better fit to the audience before a winner was picked.
- Brief: stacked silhouettes of hills and trees fading into warm mist, big low moon, visible paper grain, the lantern as the one warm light.
- Axes: ink wash with paper-cut silhouettes; backlit dusk with one warm source; silhouette layers; near-monochrome mist plus one warm accent; side-scrolling layered planes.
- Note: shares "layered paper" with S1; a new candidate in this direction must move away from S1 on light, palette strategy and camera, which this one already does.

### E4. Night-water mirror lagoon (lantern concept, abandoned)
- Brief: luminous indigo sky with stars and soft aurora, reeds and willow branches, everything mirrored in still water below, lantern light and fireflies reflected with gentle ripples.
- Axes: painted night scene; emissive points over dark; soft organic shapes; dark ground with glowing accents; mirrored composition around a horizon.

### E5. Ember storybook sunset (lantern concept, abandoned)
- Brief: saturated coral-to-violet gradients, light shafts, floating islands of foliage, thick atmosphere, a palette that shifts through dusk, night and dawn as you travel.
- Axes: painterly storybook; volumetric-looking shafts; rounded floating islands; saturated analogous gradient; deep layered sky.

The lantern exploration was stopped before its director scored these looks; they are recorded so the same briefs are not reissued unchanged.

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

---

## How to add an entry

Add entries when a look is frozen or the game ships, and add every explored look of that game at the same time.

```markdown
### S<n> / E<n>. <Look name>
- Game: <name> (age band; core verb; learning goal). <How it was chosen, score /60>.
- Axes: medium = ...; light = ...; shape = ...; palette strategy = ...; space = ...
- Signature elements (do not reuse unless asked): <3-6 concrete, recognisable features>
- Why it lost / what was grafted (explored entries): <frame observations, not opinions>
```

Then add a row to the avoid list. Signature elements are the things a player would recognise across games (a shadow colour, a limb idea, a chooser object), not general properties such as "warm light".
