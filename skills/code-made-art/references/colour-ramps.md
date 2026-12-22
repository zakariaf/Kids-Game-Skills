# Colour ramps

Each pigment is three hand-picked stops, shadow, base and light. Lighting decides a position `s` in 0...1; the ramp returns the colour. Code: `examples/Ramps.swift`. The ramp table itself lives in the art bible (`art-direction`); this file is how to author, use and check it.

## The ramp

```swift
func at(_ s: CGFloat) -> RGB {            // 0 deepest shade, 0.5 facing the viewer, 1 fully lit
    if s < 0.5 { let t = s * 2; return shadow.mix(base, t * t * (3 - 2 * t)) }   // shade rolls in softly
    return base.mix(light, (s - 0.5) * 2)
}
```

The same shape runs in a fragment shader for live characters (`ramp3(deep, base, lite, s)` in the worked example), so baked scenery and live characters share colours. How the shader computes `s` (wrap lighting normalised so a front-facing pixel shows exactly `base`) belongs to `shaders-and-rendering`.

## Why not multiply

`colour x light` darkens every channel by the same factor. Red goes brown, yellow goes mustard, greens go grey, and every scene drifts toward mud. In the worked example's words, the ramp is "never a multiply of one colour, so red stays red in shade and yellow never goes mustard."

## Authoring a ramp

1. **Start from the base** the bible gives for the surface facing the viewer.
2. **Shadow stop: shift hue and keep saturation up.** Warm colours shift toward red or orange (the worked example's yellow `#FFC60A` has the shadow `#EE9200`, an orange, not a dark yellow; its red `#E2141F` has `#8E0718`). Cool colours often shift toward blue or violet. Darken less than you think; let the hue do the work.
3. **Light stop: shift the other way and lift value**, lowering saturation a little (red `#FF4B3E`, yellow `#FFE74F`).
4. **Draft, then judge.** `draftRamp(base:)` in the example gives a starting point (shadow hue +0.03 turns, saturation x1.15, value x0.58; light hue -0.02, saturation x0.85, value x1.18). It is never the final answer: render a swatch, look at it, adjust each stop by eye.
5. **Check neighbours.** Put every ramp of a place side by side (the swatch script draws all stops in its top-right corner). Two shadow stops that land on the same muddy hue mean two pigments will merge in shade.

Pixel art has used this for decades under the name hue shifting; the pixel recipe in the swatch script draws only the three stops, no blends.

## Mixing two ramps without mud

When two pigments meet (wet paint, a rainbow band, a gradient between places), blend the whole ramps, then brighten at the join:

```swift
let meet = 4 * t * (1 - t)                       // 0 at either end, 1 in the middle
m.shadow = m.shadow.mix(m.base, 0.45 * meet)     // deep stop moves toward base
m.base   = m.base.mix(m.light, 0.60 * meet)      // base moves toward light
```

Why: averaging two saturated hues lowers saturation and value; green and blue meet as a grey teal. Lifting the stops at the meeting point keeps the band bright. Numbers are the worked example's; tune on a swatch.

## sRGB and linear

- **Ramps are authored and indexed in sRGB display values.** Designers pick them by eye, and the shaders in the worked example index display values.
- **Light maths that adds or multiplies light runs in linear** (the layer-stack bake converts albedo to linear, lights it, converts back; see `layer-stack-lighting.md`). Adding light in sRGB makes overlaps too bright and shadows too dark.
- Time-of-day tints stored as linear factors are applied to encoded values with `factor^(1/2.2)` when compositing a preview.
- **Write the space next to every colour constant and every function.** Mixing the two silently is the most common colour bug.

## Shadow ink is not a ramp stop

The ramp shades a surface that turns away from the light. A shadow thrown by one thing onto another is a separate ink chosen per receiving surface (grass, sky, water), never black or grey: `Surface.shadowInk` in the material and `LayerSpec.shade` in the bake. The worked example used one ink on grass (`#1F6048`), a blue-leaning one on sky (`#2F5596`) so shadows on its cream sky did not turn brown, and a pale blue (`#9CC7DE`) as the colour its sky takes in shade.

## Checking colour by measurement

A test renders a piece, takes the mean colour of fully covered pixels (alpha 255) and compares it with the table's base within a few levels (`meanCoveredColour`, `colourOff` in the example).

**Type the expected numbers again in the test.** A check that reads the same table it checks proves nothing; the worked example did this on purpose.

Also measure what the bible promises: its focus-hierarchy measure (in the worked example a saturation gap: the star of the scene is the most saturated thing on screen), and contrast in the hardest place. Measurement helpers live with the review tools in `render-judge-fix-loop`.

## Anti-patterns

- A shadow stop that is the base at 50 % brightness.
- One shared "shadow colour" for every pigment.
- Generating ramps entirely by formula and never looking at them.
- Blending ramps in linear in one place and sRGB in another.
- A colour test that imports the palette it tests.
