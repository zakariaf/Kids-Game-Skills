# Style filters

A style filter takes clean geometry and returns the edge of a look. It is the only place that decides what an edge is like; the material function decides the surface. Code: `examples/StyleFilters.swift`; every filter is also wired into `scripts/style_swatch.swift` so it can be seen in seconds.

Honesty note: `handCut` is proven by a shipped game (the worked example). The other filters are working code checked on swatches, offered as starting points; tune them on your own art before trusting the numbers.

## Rules

1. **Build props from clean primitives, then filter.** Circle, ellipse, blob (a ring of points with radius jitter through a Catmull-Rom spline), leaf (two cubic curves), cloud (union of circles on a rounded base), land (area under a height function), stars, petals. A prop function composes primitives and calls `material(...)` for each piece.
2. **Parameters are in design units times `u`.** Nothing in a filter is in pixels.
3. **Filters take the piece's seeded generator.** Same name, same wobble, every bake.
4. **Cap the step by the piece's size.** A step tuned on hills (46 units) turns an eye into a lopsided pentagon. Keep at least about 14 facets per ring (`step = min(step, perimeter / 14)`) and a gentler amplitude on small rings (`amp = min(amp, perimeter / 60)`). This was found by looking at a swatch, not by any test.
5. **Pick one filter per look** (or one per material class, e.g. fabric vs thread). Mixing filters inside one look reads as two looks.

## The filters

| Filter | What it does | Parameters (units) | Pairs with |
|---|---|---|---|
| `handCut(step, amp)` | Flattens to points every ~4 px, keeps a point every `step x rand(0.6...1.4)` of arc length, jitters it by `amp`, rebuilds a smooth closed spline with tension 0.62: short, slightly flat facets like scissor cuts | worked example: step 46, amp 2.2 | layered card or paper materials |
| `inkWobble(wavelength, amp)` | Moves each edge point along its normal by low-frequency noise of arc length: a slow, confident brush-pen drift, not jitter | 60 / 1.6 for a print; 120 / 0.6 for light lines | linocut, woodblock, ink and wash, neon |
| `crayonBreak(amp)` | High-frequency roughness at a small step (5 units); the broken, waxy coverage near the edge comes from the material (gaps in the hatching, a broken outline) | 1.4 | crayon, chalk, pastel |
| `stencil(bridges, width)` | Subtracts thin bars across the shape, as a cut card stencil needs to hold together; skip on very large grounds | 2 bridges, width 6 | spray paint, screen print |
| `pixelSnap(cell)` | The shape becomes the union of grid cells whose centres it covers; draw with antialiasing off | cell 8 to 12 px at the target screen | pixel art with hue-shifted ramps |
| `feltFuzz(step, amp)` | Many tiny bumps (small step, small amplitude, full tension); the material adds hairs crossing the edge | 3.2 / 0.9 | felt, wool, flock |
| `stitches(inset, dash, gap)` | Not an outline change: a dashed path running `inset` inside the edge, stroked in a thread colour | 5 / 4 / 3 | felt, quilted fabric, embroidery, leather |

## Writing a new filter

A filter is `(CGPath, inout RNG, u) -> CGPath`. Useful building blocks in the example file:

- `densePoints(path, spacing:)` flattens lines and curves into closed rings of evenly spaced points.
- `smoothPath(points, closed:, tension:)` is a Catmull-Rom spline; lower tension gives flatter facets.
- Normal at a point: `(next - prev).unit.perp`; the sign of `signedArea(ring)` tells which side is inside.
- CoreGraphics boolean operations (`union`, `subtracting`, macOS 13 and later) for stencil bridges, merged pixel cells and cloud puffs.

Ideas that fit the same signature: torn paper (one-sided jagged edge plus a pale fibrous rim in the material), chalk (very fine, sparse breaks), clay (low-frequency swell with thumbprint dents), stained glass (polygonal simplification plus a lead line material), woodcut (wobble plus V-shaped notches).

## Land as a height function

Ground and hills are the area under `y = f(x)`, a few sines at different frequencies:

```swift
// worked example, one ground line: 47 % of the height, a slow swell and a small ripple
{ x in let t = x / stage.W; return stage.H * (0.470 + 0.020 * sin(t * 4.2 + 0.7) + 0.007 * sin(t * 9 + 2)) }
```

Why: cheap, organic, resolution independent, and every place gets its own skyline by changing constants. Characters can also be placed by evaluating the same function, so they stand on the line. Sample every ~30 px and run a smooth spline through the samples; extend 40 to 80 px past both canvas edges so no edge shows under parallax.

## Seamless tiles

Brush marks, fibre, grain and noise are drawn once into a tile (1024 px in the worked example) and repeated. Two rules keep the seam invisible:

1. **Noise must wrap.** Value noise takes a `period`; every octave's lattice period must divide the tile (`tilingFBM` in `examples/Seeded.swift` doubles the cell count per octave).
2. **Strokes near the edge are drawn again on the other side.** Draw every stroke at offsets `-n, 0, +n` in x and y and skip copies that cannot touch the tile.

Tint a grey tile once per colour and cache the tinted image, keyed by tile and colour. In the worked example, clipping to a mask that missed the path lost the clip, so the tint went through a cached, pre-tinted image instead.

## Anti-patterns

- Jitter applied to the final pixels (noise on alpha) instead of the geometry: edges shimmer when scaled and soft twins blur it away.
- A wobble amplitude in pixels: right on one screen, invisible or ugly on another.
- Applying a hill-sized filter to faces and small parts.
- A non-periodic noise tile: a visible grid at every tile boundary.
