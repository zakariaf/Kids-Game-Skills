# The material function

One function turns a (filtered) path plus a surface description into finished paint. Every prop calls it; nothing else puts colour down. Code: `examples/Material.swift` (felt and linocut recipes through one call site) and `scripts/style_swatch.swift` (seven recipes).

## Why one function

- The look lives in one place. Trying a second look for the style exploration (`art-direction`) means writing a second recipe, not touching 40 props.
- Every piece gets the same light direction, the same shadow logic and the same edge treatment, so the scene holds together.
- Review fixes land once. "Shadows on the sky are brown" is one line in one function.

## Signature

```swift
struct Surface {                 // what the piece is, independent of the look
    var ramp: Ramp3              // shadow, base, light stops from the art bible
    var lift: CGFloat            // how far it floats above what is behind, design units
    var shadowInk: RGB           // ink of the shadow it throws, chosen per surface it falls ON
}
func material(_ clean: CGPath, _ s: Surface)   // filter, then paint; the only drawing call props make
```

Add fields only when a real piece needs them (a fold line, a curl direction, a translucency). Keep the recipe (the look) in a `LookRecipe` value read from the art bible: filter, ground colour, light direction, texture tiles.

## The layers inside a material, in order

Most physical looks are some subset of these five, in this order. Decide each one for your look and write it down in the bible.

1. **Contact shadow.** Drawn first, under the piece, in the surface's shadow ink, offset away from the light, softer the higher the piece floats (offset and blur scale with `lift x u`). Flat looks (pixel, linocut) use a hard offset copy instead of a blur, or none.
2. **Body or thickness.** Anything that shows the material has depth: a pale core under the face, a misregistered key block, a felt backing. Usually a second fill of the same path, slightly offset.
3. **Face.** Colour from the ramp, positioned by light: a gradient from `ramp.at(0.62)` toward the light to `ramp.at(0.36)` away from it, or flat `ramp.base` for print looks. Never `base * light`.
4. **Surface texture.** Seeded and density-normalised by area (count = area / constant), so a big piece and a small piece look like the same stuff: brush streaks, felt pile, speckles where ink did not take, crayon hatching, spray dots.
5. **Edge treatment.** What happens at the boundary: lit bevel and dark turned-away edge (card), hairs crossing the edge and a running stitch (felt), a broken waxy outline (crayon), outline cells in the shadow ink (pixel), a glow (neon light lines).

## Two recipes, side by side

| Step | Felt and stitch | Three-ink linocut |
|---|---|---|
| Filter | `feltFuzz(3.2, 0.9)` | `inkWobble(60, 1.6)` |
| Contact shadow | soft, ink at 0.38 alpha, offset 0.9 x lift away from light, blur 1.6 x lift | none; key block in the ramp's shadow stop printed 1.5 to 3 units out of register |
| Body | (felt is its own body) | the misregistered key block |
| Face | ramp gradient 0.36 to 0.62 across the light direction | flat `ramp.base` |
| Texture | short fibres in the light and shadow stops, alpha 0.10 to 0.28, one per 26 square units | paper-coloured specks where ink did not take, one per 900 square units |
| Edge | hairs crossing the edge on ~55 % of edge points; running stitch 5 units inside, thread = light stop mixed 40 % to the ground | carved lines in paper colour on the lit side, thickening toward the light |

The two produce unrelated pictures from identical props and an identical call site. That is the test of a good material function.

## Worked example: cut paper (Scribble Friends, now in the styles-used registry)

Its single call `cut(path, paper, lift:, thick:, shade:)` did, in order:

1. Contact shadow while filling the card core: offset `(0.62 L, -0.85 L)`, blur `1.7 L`, shadow ink at 0.42, where `L = lift x u`.
2. Card core: the base colour mixed 80 % toward a pale card colour, shifted by the thickness; then a second, slightly darker pass (35 % toward the card colour) just under the face, which reads as a laminated edge.
3. Face: clip, fill base, brush streaks from a cached tinted tile in the second pigment, then a shade: `curl` (light at one point, shadow at another), `fold` (a hard crease, one side darker), or a gradient tint.
4. Edge: a lit bevel stroke offset up-left in the card colour at 0.55 alpha and a turned-away stroke offset down-right in the shadow ink at 0.20 alpha, width `2.4 u`.

Colour helper from the same code, worth reusing in spirit: "darker" drifts toward a cool, saturated version of the colour (`r x 0.28, g x 0.26, b x 0.42`), never toward black. The specific card colour, violet ink and scissor facets belong to that game.

## Writing the material for a new look

1. Write the bible's principle paragraph down as five lines: shadow, body, face, texture, edge.
2. Implement them in one function, each step 3 to 10 lines. Use the ramp for every colour, including texture marks and thread.
3. Add the recipe to `scripts/style_swatch.swift`, render, open, compare with the bible. Iterate until a stranger would name the material.
4. Only then port it into the bake tool and draw real props.

## Anti-patterns

- A second, "special" material for one prop. If a prop needs something new, add a field to `Surface`.
- Texture density in absolute counts: big pieces look smooth, small ones noisy.
- Shadow colour as a property of the piece instead of the surface it falls on.
- Gloss everywhere, in a look whose bible marks the subject out by gloss: the material keeps everything else matte.
