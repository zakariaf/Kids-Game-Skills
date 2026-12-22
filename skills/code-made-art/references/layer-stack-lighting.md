# Layer-stack lighting

An ordered stack of flat layers, each with a height `z`, is lit once at build time so that every layer throws a soft, coloured shadow on the layers behind it. This is what makes a 2D scene read as deep, in any style: paper, felt, flat vector, linocut, even neon (where the "shadow" is a dark halo). Code: `examples/LayerBake.swift` (CPU, readable) and `layerKernelsSource` in the same file (Metal, for speed).

## Inputs

```swift
struct LayerSpec {
    var name: String            // also the seed
    var z: CGFloat              // height above the backdrop, design units
    var haze: CGFloat = 0       // 0...1 toward the haze colour; far layers more
    var grain: CGFloat = 1      // relief from a tiling noise
    var castsShadow = true      // backdrops and skies usually false
    var shade: RGB? = nil       // the colour this surface takes in shadow
    var shadeAmount: CGFloat = 0.8
    var draw: (Canvas) -> Void  // calls material(...) only
}
struct StageLight {
    var key, ambient, haze: RGB; var keyPower, ambientPower: Float
    var dir = CGPoint(x: 0.50, y: -0.72)   // shadow shift per unit of height (light from upper left)
    var softness: CGFloat = 0.34           // crisp blur growth per px of gap
    var keyShadow: Float = 0.62, aoShadow: Float = 0.42
}
```

The light rig is data from the art bible. Use the same direction and colours for the bake and for live characters (`shaders-and-rendering`), or baked scenery and live characters will not belong together.

## The algorithm

1. **Draw every layer, one after the other** (CoreGraphics is not used in parallel), each on its own canvas seeded by its name.
2. **Make half-resolution coverage masks** from alpha. Shadows are soft, so half resolution is enough and four times cheaper.
3. **For each layer i, accumulate the light left after every caster j in front** (`z_j > z_i`):
   - `dz = (z_j - z_i) x u / 2` (half-resolution pixels)
   - `near = exp(-dz / (160 u))`: far casters fade, because the light is a big soft source
   - crisp mask = blur(mask_j, `0.8 + dz x softness`); soft mask = blur(mask_j, `3 + dz x 0.75`)
   - key light left `*= 1 - keyShadow x (0.22 + 0.78 near) x crisp(p - dir x dz)`
   - ambient left `*= 1 - aoShadow x (0.15 + 0.85 near) x soft(p - dir x dz / 4)`
   So a nearby caster throws a sharp, short, dark shadow; a distant one a long, wide, pale one, and the ambient term adds a soft occlusion close to the caster.
4. **Light the layer in linear light**: albedo (un-premultiplied, to linear) x (key x keyLeft x relief + ambient x ambientLeft). `relief` is a small grain term from a tiling noise (plus, for paper, fibre slope along the light direction and a low-frequency "buckle" so no sheet is perfectly flat).
5. **Shadow with its own colour.** Where the layer has a `shade` colour, mix toward `shade` by how much light was lost: `lost = 1 - keyLeft x (0.45 + 0.55 x ambientLeft)`, scaled by 1.25 and clamped, then by `shadeAmount`. This replaces "a dirty, darker version of the surface" with a chosen colour (the worked example's sky took a pale blue in shade, never beige).
6. **Haze**: mix toward the haze colour by the layer's `haze`. Far planes more (the worked example's water place mixed its three far planes 40 / 32 / 25 % toward the water colour).
7. **Back to sRGB, tone map, dither, premultiply.**
   - Tone map that keeps hue: divide all three channels by the largest when it exceeds 1, so a lamp over-exposes toward a brighter version of the colour, not toward white.
   - Dither: add `(hash(x, y) - 0.5) x 1.6 / 255` before quantising. Without it, soft skies band visibly in 8 bits.

## Lamps inside the set (optional)

The worked example supported up to four point lamps per stage: they light layers behind them from the front, shine through layers in front by a per-layer `translucency`, and add a rim on edges facing the lamp (edge direction from the gradient of a blurred mask). Use for a moon, a lantern, a glowing creature. Keep lamps few; each is a term per pixel per layer.

## Depth of field in the bake

A per-layer blur (far planes softer) can be baked in. Prefer the soft twin (`planes-and-soft-twins.md`) for anything that changes focus at run time.

## GPU port notes (from the worked example)

- Kernels compiled at bake time with `device.makeLibrary(source:)`: no shader file ships in the game.
- Three kernels: `maskDown` (alpha to half-res mask), `shadowMul` (one dispatch per caster, ping-pong RG16Float textures: R = key left, G = ambient left, start cleared to 1), `lightSheet` (the per-pixel lighting above).
- Blurs with `MPSImageGaussianBlur`; set `edgeMode = .clamp` or borders darken.
- Intermediate textures `.private`; the final image `.shared` so it can be read back.
- `dispatchThreads` with 16 x 16 threadgroups.
- Small parameter structs via `setBytes`; the Swift struct must match the Metal struct byte for byte (watch SIMD4 alignment and field order).
- Encode every layer into one command buffer, commit once, wait, read `gpuEndTime - gpuStartTime` for the log.

## What stays baked and what does not

Baked: shadows between layers that never move against each other, ambient occlusion, grain, haze, lamp glow on static layers. Not baked: anything that moves (it gets its own sprite and its own small shadow), anything that reacts to the player, and time-of-day changes (a per-layer tint at run time). Where exactly the line sits is owned by `shaders-and-rendering`.

## Anti-patterns

- Lighting in sRGB: overlapping light too bright, shadows too heavy.
- One shadow strength for every gap: the scene looks like stickers on glass.
- Black shadow colour; grey haze on a coloured world.
- No dither on large soft gradients.
- Baking the shadow of a layer that will later slide or turn.
