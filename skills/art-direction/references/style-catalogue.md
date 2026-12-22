# Style catalogue

Seventeen style families that a code-made 2D game can reach. Each entry lists what a look agent needs to build it with the method in `code-made-art` (shape filter, one material function, 3-stop ramps, shadow rule, edge, seeded texture, detail rule) and what to watch for with young players. This is a starting list, not a menu to stop at: combine a medium from one entry with the light and camera of another, or invent a family.

Status: **used** = in the registry as shipped, do not reuse as a whole look; **explored** = rendered for a game or as a concept mockup and not shipped, allowed only with a stated difference (read the registry entry for why it lost or what its mockup showed); **open** = not yet tried here. Entries marked guidance are recipes, not looks proven by a built game. The registry also holds a lacquered wood toy board (E6, a concept mockup) that has no family of its own here.

Every family has its own axis values; still run the distance check in `style-axes.md` before committing, because light, palette strategy and camera are choices you make on top of the medium.

---

### 1. Cut-paper pop-up book (status: used, Scribble Friends)
Recorded in `styles-used.md` and shown as a worked example in `worked-example-scribble-friends.md`. Do not pick it for a new game unless the owner asks by name.

### 2. Clay and jelly (status: explored)
- Shape filter: SDF blobs smoothed together (smooth-min), no sharp corners.
- Material: thumbprint noise in the normal, soft subsurface ramp toward a lighter, warmer stop, glossy jelly variant with a broad highlight.
- Ramp idea: shadow stop more saturated and warmer than base (subsurface), light stop near white.
- Shadow: soft contact shadow, tight under each object.
- Edge: none; silhouette from shading only. Texture: fingerprints, tiny dents (seeded).
- Detail rule: fingerprints fade out below about 40 px on screen.
- Risks: free-form player input gets rounded into similar knots; path-traced scenery cannot move (see the registry entry). If you pick it, make scenery from separate shaded sprites, not one baked plate.

### 3. Living watercolour (status: explored; also a watercolour-and-ink mockup, registry E2 and E9)
- Shape filter: soft edges with a darker pigment rim where wet paint dried (edge darkening).
- Material: granulation noise, blooms, glazes that layer transparently.
- Ramp idea: glazes; shadow is a second glaze in a cooler hue, not a darker base.
- Shadow: transparent cool glaze. Edge: drying rim. Texture: paper tooth, granulation (seeded).
- Risks: granulation mottles flat colour, so the colour a child must learn gets noisy; at night saturation drops. If colour is the lesson, keep granulation off the subject.

### 4. Felt and stitch (status: explored (mockup), registry E7)
- Shape filter: slightly irregular soft outline with fuzz noise on the edge.
- Material: short pile, light normal-lit fuzz, no gloss at all.
- Ramp idea: thread-colour ramps; shadow stop a deeper dyed version of the hue.
- Shadow: soft, short, coloured. Edge: a running stitch dash in a contrasting thread along the path.
- Texture: fibre pile tile (seeded), occasional loose thread. Detail rule: stitches become a solid line under about 2 px per dash.
- Good for: calm, tactile worlds; very readable shapes. Risk: everything matte, so decide what shines (sequins, buttons, wet dew).

### 5. Linocut print (open)
- Shape filter: carved gouges; contours follow the cutting tool (slight wedge at ends).
- Material: two or three flat inks, paper white shows through cut areas, ink sits slightly uneven.
- Ramp idea: no smooth ramps; shading by carved hatching from seeded strokes whose density follows light.
- Shadow: a hatching density or a darker ink plate. Edge: crisp with small gouge nicks.
- Texture: ink speckle, registration offset between colour plates (1 to 3 px).
- Good for: bold readability, sorting games, strong silhouettes. Risk: flat light makes depth weak; use overlap and scale for depth.

### 6. Woodblock print (open)
- Shape filter: keyline (outline block) plus colour blocks; slight wood-grain in flat areas.
- Material: water-based ink, graded sky (gradation pressed into the block).
- Ramp idea: two-stop flat colours plus one graded gradient per scene.
- Shadow: rarely cast; depth by layering and atmospheric fading. Edge: keyline in a dark coloured ink, not black.
- Texture: wood grain tile, paper fibre. Detail rule: keyline width fixed in screen units.
- Good for: calm landscapes, weather and seasons. Distinct from linocut by keyline, gradients and grain.

### 7. Neon light-lines at night (open)
- Shape filter: one continuous line per object, rounded caps.
- Material: emissive line with additive blend and a bloom made from the soft twin (pre-blurred copy).
- Ramp idea: core near-white, inner glow the hue, outer glow a darker version.
- Shadow: none; light is the object. Ground: dark flat layers.
- Risk: bright on dark is tiring for long sessions and can feel cold; keep glow intensity low and give a warm accent. Overdraw from additive layers must be counted (see `shaders-and-rendering`).

### 8. Chalk on slate (open)
- Shape filter: broken strokes, uneven pressure along the path.
- Material: chalk grain with gaps where the board shows; dust smudge near strokes.
- Ramp idea: pastel chalks on a dark matte board; shading by stroke density.
- Shadow: none or a faint smudge. Edge: dry, grainy. Texture: slate tile with old erased ghosts (seeded).
- Good for: counting, drawing and connecting games. Risk: low contrast if chalks get too pale; measure contrast.

### 9. Torn-paper collage with halftone (open)
- Shape filter: torn edges with a white fibrous rim on one side.
- Material: printed papers (magazine halftone dots, stripes, kraft).
- Ramp idea: halftone dot size carries the shading.
- Shadow: tiny offset drop shadow, coloured. Edge: torn white fibres.
- Texture: halftone, print misregistration. Distinct from cut paper by torn edges, printed patterns and a flat frontal camera.

### 10. Sticker sheet (open)
- Shape filter: smooth simplified shapes.
- Material: glossy vinyl with a thick white die-cut border around each object.
- Ramp idea: saturated flat colours, one soft highlight band.
- Shadow: small drop shadow under the sticker's white edge; a peeling corner for a toy-like moment.
- Good for: collecting and dressing-up games, high charm for small children. Risk: everything glossy, so pick one thing that is not.

### 11. Paper marbling (open)
- Shape filter: soft, flowing; objects as cut-outs from marbled sheets.
- Material: marbled patterns generated by advected noise (sin-sum or curl noise).
- Ramp idea: two or three inks swirled; shading by tone of the dominant ink.
- Good for: water, weather and mixing themes. Risk: busy patterns fight with characters; keep marbling to the world or to the subject, not both.

### 12. Pixel art with hue-shift ramps (open)
- Shape filter: snap to a pixel grid at a chosen virtual resolution; clean single-pixel outlines.
- Material: indexed palette; ramps shift hue toward warm in light and cool in shade (the pixel-art version of the 3-stop ramp).
- Shadow: one ramp step down, never black. Edge: selective outline (coloured, darker than the fill).
- Detail rule: virtual resolution fixed per device class so a pixel is always an integer number of screen pixels.
- Risk: small sprites are hard targets for small fingers; hit areas must be larger than the drawing.

### 13. Isometric low-poly with baked ambient occlusion (open)
- Shape filter: hard facets, few polygons, slight random facet tilt (seeded).
- Material: flat-shaded facets, baked ambient occlusion in creases.
- Ramp idea: one ramp per material indexed by facet normal.
- Space: isometric camera, no perspective. Good for building and placing games.
- Risk: precise placement on a grid can frustrate small children; make snapping generous.

### 14. Ink and wash (open; an ink-wash dusk was explored for another concept, see registry)
- Shape filter: brush stroke with pressure (thick to thin), dry-brush breaks.
- Material: ink wash in diluted layers; paper shows through.
- Ramp idea: ink at three dilutions plus one spot colour.
- Shadow: wash, not cast shadows. Space: mist layers fade into paper.
- Risk: monochrome can feel sombre for young children; give the spot colour to the subject.

### 15. Stained glass (status: explored (mockup), registry E8)
- Shape filter: shapes divided into cells by thick dark lead lines.
- Material: translucent coloured glass, lit from behind; light varies across each cell.
- Ramp idea: per cell a transmitted-light ramp from rim to centre.
- Light: backlit, sun moves behind the window, coloured light pools on the floor.
- Good for: colour and pattern games. Risk: lead lines must not be pure black; use a deep coloured lead.

### 16. Embroidery and cross-stitch (open)
- Shape filter: fill with stitch directions (satin stitch) or a cross-stitch grid.
- Material: thread sheen that follows stitch direction (anisotropic highlight).
- Ramp idea: thread colours in skein-like steps.
- Distinct from felt by sheen, directional texture and a fabric hoop or canvas ground.

### 17. Shadow puppet theatre (open)
- Shape filter: crisp silhouettes with cut-out holes for detail, visible joints (split pins).
- Material: dark card or coloured translucent leather in front of a lit screen.
- Light: one warm backlight; the screen glows, figures are dark or translucent colour.
- Space: side-on stage, figures can approach the lamp (grow and blur).
- Good for: storytelling, rhythm. Risk: silhouettes hide faces; keep eyes as cut-out holes with a coloured gel.

---

## What every family needs before agents build it

From `code-made-art`, each look needs these, written down per family:

| Item | Question to answer |
|---|---|
| Shape filter | How does a clean path become this medium's edge? |
| Material function | One function that turns a path plus a material into pixels; all props call only it |
| 3-stop ramps | Shadow, base, light per pigment, hand-picked |
| Shadow rule | Colour, softness, offset with depth, or "no cast shadows" |
| Edge treatment | Outline, rim, torn, carved, none |
| Seeded texture tiles | What grain, and seeded from names so it is reproducible |
| Detail rule | Which detail fades out below which on-screen size |
| How the subject stands out | Saturation, value, glow, outline, scale or motion, and what the rest gives up |
