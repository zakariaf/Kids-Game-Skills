# Planes, soft twins and the manifest

How a lit stack becomes the few sprites a game actually draws. Code: `examples/SoftTwin.swift`, `examples/Manifest.swift`.

## Planes

Group layers into a handful of **planes** (the worked example used 5 per place, at most 9 scenery sprites in total). Layers in one plane never move against each other, so their mutual shadows are baked into the pixels. Planes move against each other (parallax, camera moves), so:

- **The shadow a plane throws on the plane behind is its own sprite**: a blurred silhouette of the plane in the shadow ink, quarter resolution, cut down to the strip round the edge where it can be seen (the worked example kept at most 4 per place). It sits just below the lowest depth of its own plane.
- **Anything that moves on its own (a turning sail, a sun, a drifting cloud) is baked alone** on its own frame, with its own small shadow sprite and a pivot in the manifest, and never shades anything in the bake.
- A small prop that only slides or nods can carry its shadow painted into its own image ("glued"), which costs no extra sprite.

Why: in the worked example's prototype, 17 full-stage sheets each carried baked shadows. A moving sheet left its shadow behind, and each sheet cost a whole screen of fill.

### Worked example plane table (Scribble Friends; numbers are that game's)

| Plane | Content | Camera parallax | Tilt shift |
|---|---|---|---|
| 0 | sky backdrop (opaque, half resolution) | 0 % | 8 pt |
| 1 | far sky ring | 2 % | 5 pt |
| 2 | hills | 4 % | 2.5 pt |
| 3 | ground where characters stand | 6 % | 0 (never moves under a finger) |
| 4 | near bank, branches | 9 % | 6 pt the other way |

Depth bands: scenery 0 to 90; ground shadows 100; characters 110 to 190 sorted by ground y; near plane 210; overlays 400; particles 500. Plane shadows move a third as much as their plane, the opposite way. The plane where the player acts never shifts with tilt, so nothing slides away from a finger. How parallax is driven and turned off under Reduce Motion belongs to `motion-and-character-life` and `game-engine-architecture`.

## Cropping

- Find the **ink box**: pixels with alpha above 5. Grow it by **20 px** so the soft twin's blur is not cut. Snap to an **8 px grid** so half and quarter copies have whole, even sizes.
- A still layer may also be clipped to what nearer layers do not always hide (`clip`): never draw pixels nobody can see.
- Ring-shaped layers (a frame of sky around a hole) are cut into edge strips: engines shade the whole quad, the empty middle included.
- An empty layer becomes a tiny clear sprite, never a crash.

## Soft twins

For every sprite the bake also writes `<name>.soft.<ext>`: a quarter-resolution, pre-blurred copy.

```swift
let w = img.width / 4, h = img.height / 4      // downsample first: the blur becomes cheap
// blur each of the four premultiplied channels with three box passes (radius 3), edges clamped
```

- Blur all four channels of the **premultiplied** image together. That is mathematically the right blur for premultiplied colour; un-premultiplying first gives dark or bright fringes.
- Clamp at the edges so borders do not darken.
- Opaque layers stay opaque.
- Cost: 1/16 of the sharp layer's pixels (the worked example's soft twins for every place were about 15 MB).

**Use:** focus as a state. To push the scene back behind an overlay or to hush it during a key moment, fade each soft twin in over its sharp layer, **plane by plane from the back**, then hide the sharp one. Worked example timing: 300 ms per fade, 60 ms stagger, so only one or two planes are ever drawn twice (`softAlpha` and `sharpVisible` in the example). For a camera "flying through" a near plane, scale and move the near plane's soft copy instead of its sharp one.

Never blur at run time for this. The twin is free at run time and the same on every device.

## Manifest fields

| Field | Meaning |
|---|---|
| `name`, `file`, `softFile`, `shadowFile?` | file stem and companions |
| `size` | stage pixels after cropping (the image may be half of this when `halfRes`) |
| `anchor` | the screen point the sprite keeps its distance from (fill, centre, edges, corners) |
| `offset` | sprite centre minus anchor point, stage pixels |
| `depth`, `plane` | z band and parallax plane |
| `role` | still, or the kind of moving prop the game animates (sun, sail, cloud, ...) |
| `pivot` | 0...1 of the cropped sprite, for things that turn |
| `shadowOffset`, `shadowScale` | where the shadow sprite sits relative to the sprite; its resolution (0.25) |
| `halfRes`, `opaque` | resolution and alpha choices, so the game sizes and blends correctly |
| `tintDusk`, `tintNight` | per-layer time-of-day factors, linear |

Write with sorted keys and entries sorted by name. Layout rule the game and `look` share (worked example): one scale for the whole stage, the larger of `screen height / stage height` and `screen width / sky width without its margins`; every sprite keeps its offset from its anchor at that scale.

## Time of day

A per-layer tint factor, bounded (the worked example clamped each channel of the ratio to 0.01...1.5 so one odd channel cannot blow a layer out), **chosen by eye** near the palette's colours rather than computed exactly, because one factor has to suit every colour on a layer. A global multiply makes night muddy. Shadow sprites need their own night tint too (the worked example darkened them to about `(0.1, 0.1, 0.2)`), or shadows glow at night. A new time of day that matters is a new composition, not a recolour (`art-direction`).

## Overdraw

Sum of visible quad areas divided by the screen area, at rest and during the busiest transition. `look` prints it per place and screen size (`overdraw` in `examples/Manifest.swift`). The worked example's budget was about 3.5 screens at rest and 6 in a transition, written as estimates until measured on device; the budget itself is owned by `shaders-and-rendering`.

## Anti-patterns

- Shadows of moving things baked into what they move over.
- One sprite per drawn layer with no plane grouping: dozens of full-screen quads.
- Odd-sized crops: half and quarter copies drift by a pixel against the sharp sprite.
- Soft twins blurred after un-premultiplying, or blurred at run time.
- Positions hard-coded in the game instead of read from the manifest.
