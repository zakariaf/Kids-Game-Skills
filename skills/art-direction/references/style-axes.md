# The five style axes

Two looks are only really different if a child would see them as different worlds. Hue alone does not do that; the five axes below do. Use them to pick candidates that are far apart, and to check a candidate against the styles-used registry.

## The axes

| # | Axis | The question | Example values (not a closed list) |
|---|---|---|---|
| 1 | **Medium / material** | What is the world made of, physically? | cut card, felt, clay, wet watercolour, ink wash, chalk on slate, linocut print, sticker vinyl, stained glass, light lines, pixels, low-poly facets, embroidery thread, marbled paper, shadow-puppet leather |
| 2 | **Light** | Where does light come from and how does it behave? | warm directional studio key; soft overcast global light with rim; golden-hour shafts; flat unlit (print-like, no shading); emissive (objects are the light); backlit silhouette; moonlight plus one warm source; baked ambient occlusion only |
| 3 | **Shape language** | What do edges and forms look like? | hand-cut faceted edges; soft rounded blobs; bleeding soft edges; hard geometric facets; carved gouges; thick even outlines; grid-snapped pixels; stitched dashed edges; lead-line cells |
| 4 | **Palette strategy** | How is colour organised, not which colours? | pale matte world + one saturated subject; full-saturation everywhere with white outlines; two or three flat inks + paper; dark ground + glowing accents; analogous dusk gradient; limited indexed palette with hue-shift ramps; monochrome + one spot colour |
| 5 | **Space / camera** | How is depth shown and where is the viewer? | layered planes with parallax (diorama); tilt-shift tabletop with depth of field; flat frontal page; isometric; side-on stage with silhouettes; top-down; deep perspective; mirrored (reflection below horizon) |

The axes are independent on purpose. "Cut paper" is a medium; it can be lit like a studio (one look) or backlit as silhouettes (another), and laid out as a diorama or as a flat collage.

## Distance between two looks

For each axis, mark **same** or **different**. Count the differents. That count is the distance (0 to 5).

- Two candidates for one game: distance at least **3**.
- A candidate vs a **shipped** (S) entry in `styles-used.md`: distance at least **3**, and none of the entry's signature elements reused unless the owner asks for one by name.
- A candidate vs an **explored** (E) entry or concept mockup: a distance below 3 is allowed only with a stated difference (why that entry lost, and what is different this time).
- "Different" means a child would notice at a glance, not a parameter change. Warm key vs slightly warmer key is **same**. Studio key vs emissive is **different**.
- When in doubt, mark **same**. The rule exists to force distance.

### Quick picture test (guidance)

After rendering, shrink the main shot of each look to about 128 px wide and to greyscale, and lay them side by side. If two thumbnails could be swapped without anyone noticing, the looks are too close in light, shape and space, whatever the grid says. Re-brief one of them.

## Grid template

Copy into the design notes and fill one row per candidate and per registry entry.

| Look | Medium | Light | Shape | Palette strategy | Space/camera | Distance to nearest other row |
|---|---|---|---|---|---|---|
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |
| Registry: ... | | | | | | n/a |

## Worked comparison (worked example: the Scribble Friends exploration)

The three finalists of that exploration, filled in after the fact from their briefs and frames:

| Look | Medium | Light | Shape | Palette strategy | Space/camera |
|---|---|---|---|---|---|
| Pop-up picture book (shipped) | cut card + gouache paint | warm directional studio key, soft widening shadows | hand-cut faceted edges | pale matte world, only the player's paint saturated and glossy | layered planes with parallax (diorama) |
| Clay and jelly (explored) | plasticine and jelly | soft global light with rim, path-traced | soft rounded blobs with fingerprints | soft pastels, glossy everywhere | tilt-shift tabletop, depth of field |
| Living watercolour (explored) | wet pigment on paper | golden-hour shafts, glow | bleeding soft edges, granulation | luminous glazes, warm analogous | painted backdrop with light shafts (space not recorded in detail) |

Every pair differs on at least four axes: a sound exploration. Note how the frames still decided things the grid could not: clay won on charm on paper and lost on "arbitrary scribbles" and "running cost" once rendered (see `look-scoring.md`).

### A near miss, to show the rule biting

Candidate: "felt diorama with warm studio light and a pale world where only the character is saturated." Against the registry's cut-paper entry: medium different (felt vs card), shape different (fuzzy stitched vs hand-cut), light **same**, palette strategy **same**, space **same**. Distance 2: rejected. (It is also close to the felt mockup E7, so a revised version must state its difference from that too.) Change two of light, palette strategy or space (for example flat frontal sewing-table view, overcast light, full-saturation felt with contrasting thread outlines) and it becomes a new look.
