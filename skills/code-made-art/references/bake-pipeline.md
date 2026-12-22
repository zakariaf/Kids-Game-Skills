# Bake pipeline

How to build the tool that turns art code into pictures. Pattern proven by the worked example (Scribble Friends); numbers marked as that game's are its values, not targets.

## Shape of the tool

```
 build time (a command-line tool, separate from the game)          run time (the game)
 ---------------------------------------------------------         -------------------------------------
 for each place x stage shape:                                      read manifest.json
   draw each layer with CoreGraphics (serial, seeded by name)        load sharp images (+ .soft, .shadow)
   light the stack once (pure maths: CPU in parallel, or GPU)        place each sprite by anchor + offset
   group into planes, crop to ink box on an 8 px grid                cheap per-frame shading only
   write sharp image, soft twin, plane shadow, manifest.json         (owned by shaders-and-rendering)
 `look`: composite the baked files as the game would, print overdraw
```

Keep the tool in its own target (for Swift, its own package or executable target under a `Tools/` folder; the layout itself is owned by `game-engine-architecture`). It must not import the scene or render modules; pure core types (seeded randomness, shapes, the cast's data) are fine, as in `game-engine-architecture/templates/ToolsPackage.swift`. The manifest struct is still written twice on purpose, and a test in the game decodes a real baked manifest to prove they agree.

## Subcommands

```
ArtTool bake <place|props|all> <resources-dir> [wide|tall|pad]
ArtTool look <place> <stage> <W>x<H> <resources-dir> <out.png> [morning|dusk|night|soft]
```

- `bake` is incremental: one place, optionally one stage shape. A full bake of everything should never be the only option; on a busy machine one place at a time keeps the loop short. Print elapsed seconds per target.
- `bake` empties the target folder's images first so a renamed layer cannot leave a stale file behind.
- `look` re-reads the manifest and images, scales the stage the way the game does, sorts by depth, puts each plane's shadow just below the plane's lowest depth, applies the time-of-day tint for the chosen look, writes a PNG and prints `place stage WxH: N.NN screens of quads`. This is the cheapest way for an agent to see art without building the app. Run it at every real target screen size, not one.
- Wrap each stage's work in `autoreleasepool { }`: big bitmaps and GPU textures otherwise pile up and the process grows fast.
- Exit non-zero with a message on any missing input, unknown place or failed write.

## Determinism

1. **Seeds from names.** `RNG(fnv1a(layer.name))`. FNV-1a over UTF-8 bytes is stable on every machine and run; Swift's `hashValue` is salted per process and must never be used. A sub-part takes a child generator (`rng.child("leaf/3")`) so changing one leaf leaves its siblings alone. See `examples/Seeded.swift`.
2. **No clocks, no system randomness, no dictionary iteration order** in anything that affects pixels. Sort keys before iterating.
3. **Serial drawing, parallel maths.** CoreGraphics bitmap drawing runs one layer after another. Noise tiles, masks, blurs and per-pixel lighting are pure functions of their inputs and run with `DispatchQueue.concurrentPerform` by rows. In the worked example, parallel CoreGraphics drawing occasionally produced a wrong colour or a missing strip of soft shadow.
4. **Compare with tolerance.** Even serial, the widest canvases differed by 1 to 3 levels in a few dozen bytes between bakes. A regression check allows a few levels in a tiny fraction of pixels (`sameWithin` in `examples/Seeded.swift`).
5. **Byte-stable outputs.** JSON with sorted keys and entries sorted by name; file names from layer names.

## Canvas and coordinates

- One bitmap factory for every canvas: 8-bit BGRA, premultiplied, sRGB, y up, 1 unit = 1 pixel (`bitmap(w,h)` in `examples/Material.swift`). Mixed formats cause off-by-one colours and flipped crops.
- The canvas is larger than the stage: wide enough for the widest screen that uses this stage shape and tall enough for any parallax overscan (the worked example kept 10 pt of tilt overscan and rounded margins up to a multiple of 8).
- **Stage shape is an input.** The worked example baked three: `wide` 2732 x 2048 (u 1.158, canvas 4544 px across for screens up to about 2.17:1), `tall` 1320 x 2868 (u 1.094, phone portrait to about 1:1.7), `pad` 2064 x 2752 (u 1.258, tablet portrait). Choose yours from the largest real screen of each shape you support.
- **`u` = pixels per design unit.** Every length in art code is `n * u`: wobble, stroke widths, shadow offsets, lifts. Art functions also read `stage.tall` and `stage.pad` to recompose (move the sun, shorten a hill) rather than scale.

## Inputs a place provides

```swift
struct PlaceArt { var stage: Stage; var light: StageLight; var sprites: [SpriteOut] }
struct SpriteOut {
    var name: String; var plane: Int; var depth: Double
    var anchor: Anchor            // which screen point it keeps its distance from
    var frame: CGRect?            // nil: a still layer lit with its plane; set: a moving prop baked alone
    var clip: CGRect?             // drop what nearer layers always hide
    var pivot: CGPoint?           // for things that turn
    var halfRes = false, opaque = false
    var drop: Drop?               // its own shadow sprite (plane or moving prop)
    var dusk, night: SIMD3<Float> // per-layer time-of-day tints, chosen by eye
    var layers: [LayerSpec]       // drawn and lit as a stack
}
```

## Output formats

| Output | Worked example | Notes |
|---|---|---|
| Sharp image | HEIC with alpha, quality 0.92 | Small, hardware-decoded on Apple devices. Use PNG or WebP/KTX2 for other engines. |
| Soft twin | `<name>.soft.heic`, quarter size, quality 0.85 | See `planes-and-soft-twins.md`. |
| Shadow | `<name>.shadow.heic`, quarter size, 0.85 | Plane shadows and moving props only. |
| Far, soft layers | half resolution (`halfRes`) | Blur and haze hide it. |
| Opaque layers (sky) | no alpha channel | Less memory, cheaper blending. |
| `manifest.json` | one per place and stage folder | Fields in `planes-and-soft-twins.md`. |

The worked example's whole art set (three places x three stage shapes plus props) was about 70 MB. Decode cost and memory on device belong to `shaders-and-rendering`.

## Speed

The worked example lit each place on the Mac GPU in seconds. The CPU path in `examples/LayerBake.swift` is slower but simpler and fine for small games or for prototyping. If the bake becomes the slowest step, move the per-pixel lighting to Metal compute kernels (`layerKernelsSource`), compiled at bake time with `device.makeLibrary(source:)` so no shader file has to ship in the game.

## Anti-patterns

- The game drawing scenery at launch "because it is only a few shapes": launch time grows with every prop.
- One giant `bake all` with no way to bake a single place.
- Writing files with unsorted JSON or with names from array indices.
- A `look` that does not match how the game places sprites: you judge a picture the player never sees.
