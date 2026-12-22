---
name: code-made-art
description: "Draws game art in code at build time: seeded shapes, style filters, one material function, three-stop colour ramps, layered coloured shadows, planes, soft-focus twins, a manifest. Use when generating scenery, props, characters or textures. Not for runtime shaders (shaders-and-rendering)."
license: MIT
---

# Code-made art

Game art can be drawn entirely by code and still look hand-made, if the code is built like a craft: clean shapes, a style filter that decides the edge, one material function that decides the surface, hand-picked colour ramps, and light baked across an ordered stack of layers. A deterministic bake tool does this once, at build time, and the game only loads pictures and a manifest.

**Scope boundary.** This skill owns the bake tool, seeds, style filters, the material function, colour ramps, the layer-stack lighting bake, stage shapes, cropping, soft twins, the manifest and characters built from parameters. Choosing the look, the art bible and the styles-used registry belong to `art-direction`; runtime shaders, the baked-versus-live line, texture memory and decode belong to `shaders-and-rendering`; judging rendered frames belongs to `render-judge-fix-loop`; where the bake tool sits in the repository and its build target belong to `game-engine-architecture`; blinking, breathing and acting faces belong to `motion-and-character-life`. Store artwork and screenshots for a release are out of scope here; use your own skill for them. **Variety:** this skill teaches a method, never a look. Scribble Friends' cut paper is the worked example in these files and is already in the styles-used registry; the examples and the swatch script deliberately show felt, linocut, crayon, pixel, stencil and neon recipes through the same pipeline, and a new game draws in a look its art bible chose, not in any of these by default.

## Rules that must hold

### Always

1. **Art is made by a separate, deterministic command-line bake tool, not by the game.** It has a `bake` subcommand (incremental: one place, one stage shape at a time) and a `look` subcommand that composites baked files as the game would and prints overdraw. The game reads images plus a manifest and never draws scenery with CoreGraphics at run time.
   Why: launch stays fast and the art can be judged without building the app. In the worked example a stage bakes in seconds and `look` gave a picture of any place at any screen size in one command. (Baking at load time is fine for another engine; keep the same determinism.)
2. **Every random number comes from a generator seeded by a name**: `RNG(fnv1a("hills/far"))` with SplitMix64, one generator per layer or prop, child generators for sub-parts. Never `SystemRandomNumberGenerator`, `Date()`, `String.hashValue` or one generator shared across layers.
   Why: re-baking must not change pictures already approved, and adding a layer must not reshuffle every other layer. Name seeds make both true.
3. **CoreGraphics drawing runs serially; pure maths (noise tiles, blurs, masks, lighting) runs in parallel. Compare bakes with a tolerance, never bit for bit.**
   Why: drawn in parallel, CoreGraphics in the worked example now and then took a wrong colour or dropped a strip of a soft shadow. Even serial, a few dozen bytes on the widest canvases differed by 1 to 3 levels between bakes. A test that demands identical bytes fails for nothing.
4. **Every shape goes clean path -> style filter -> material function.** Props are compositions of clean primitives; the filter (hand-cut, ink wobble, crayon break, stencil, pixel snap, felt fuzz, stitch dashes) owns the edge; one material function owns the surface. Props never set a fill colour themselves.
   Why: the look then lives in two small functions. Changing it, or trying a second look, is an afternoon, not a rewrite of 40 prop functions.
5. **Every size is in design units times `u` (pixels per unit), and the stage shape is an input.** Bake one art set per stage shape (wide, tall, pad), not one picture stretched; art functions read `stage.tall`, `stage.pad` to recompose (a sun moves to clear a control on a tall phone).
   Why: a wobble of 2.2 px looks right on one size and like noise or nothing on another. Stretching one composition to 2.17:1 and 1:1.7 never works.
6. **Crop every sprite to its ink box (alpha above 5) plus a 20 px margin, snapped to an 8 px grid; far, soft layers may ship at half resolution, opaque ones without alpha.**
   Why: engines shade the whole quad, empty pixels included, so uncropped sheets burn fill rate. The 8 px grid makes half and quarter copies whole, even sizes.
7. **The manifest is the contract: sizes, anchor, offset, depth, plane, pivot, companion files and, when the look uses them, time-of-day tints, written with sorted keys so the same input gives the same bytes.** The game decodes its own copy of the struct and a test compares the two through real files.
   Why: the game never guesses a position, and the bake tool never depends on game code.
8. **Open the picture after every bake.** Use `look` (or the swatch script) and look at the result at full size before calling a piece done.
   Why: most art bugs in the worked example (lopsided small pieces, brown shadows, banding, a shadow left behind) were visible in one image and invisible to every test.

### When the art bible asks for it

These serve lit, layered looks such as the worked example. Each names the alternative for flat-print, emissive and indexed looks. When the bible does not use one, the done list accepts `Not used in this look: <reason from the bible>`.

9. **Lit looks: colour is a three-stop ramp per pigment (shadow, base, light), hand-picked, indexed by lighting; never one colour multiplied by light.** Shadow stops shift hue (a yellow's shadow is an orange); the surface facing the viewer shows exactly the base. Flat-print looks: use the bible's flat inks (`ramp.base` only, or two inks plus paper). Pixel looks: one hand-picked ramp step per light band, no blends.
   Why: multiply makes red go brown and yellow go mustard, and every scene turns muddy. A ramp keeps colour clean and lets a test check that rendered paint matches the table.
10. **When the look casts shadows, a shadow is a coloured ink chosen per surface it falls on, never black or grey at some alpha by default.** Flat-print looks: a hard offset copy in a chosen ink, or no shadow. Neon and other emissive looks: a glow twin instead of a shadow. Black only where the bible chose it.
    Why: in the worked example a single shadow colour turned brown on the cream sky; the fix was a separate ink per surface (one for grass, a blue-leaning one for sky). Black shadows read as dirt.
11. **Layered, lit looks: light the stack in linear light: each layer in front throws a shadow whose offset and softness grow with the z gap; far casters fade; then haze by distance, grain, a hue-keeping tone map and dither.** Flat-print looks: no cast shadows or haze; depth by overlap and scale. Pixel looks: one hard cell of shadow, no blur, no haze.
    Why: this, not the drawing, is what makes flat layers read as a deep scene. Dither stops soft skies banding in 8 bits; the tone map keeps a lamp from washing a colour to white.
12. **Where shadows are baked, bake them only between layers that never move against each other.** Layers that move together form a plane; the shadow a plane throws on the plane behind is its own sprite; anything that moves (sun, sails, a prop) is its own sprite with its own small shadow.
    Why: the worked example's prototype baked every shadow into 17 full-stage sheets; a moving sheet left its shadow behind and every sheet cost a full screen of fill.
13. **When the bible asks for focus changes, every layer gets a soft twin: a quarter-resolution, pre-blurred copy, blurred in premultiplied form.** Focus changes are a cross-fade, never a run-time blur. Pixel and flat-print looks usually have no focus change: no twins. Neon: the twin is the glow.
    Why: a 1/16-pixel texture costs little memory and no GPU time to blur; un-premultiplying before the blur makes dark or bright fringes.

## Workflow

1. **Read the art bible** from `art-direction`: principle, pigment stops, shadow rule, light rig, planes, faces, and which of them the look does not use. If there is none, stop and get one; do not invent a look here.
2. **Prototype the look on a swatch.** Add the bible's recipe to `scripts/style_swatch.swift` and run `swiftc -O ${CLAUDE_SKILL_DIR}/scripts/style_swatch.swift -o style_swatch && ./style_swatch <style> swatch.png`. Open the PNG. Iterate filter and material until the swatch matches the bible. The bundled recipes (felt, linocut, crayon, pixel, stencil, neon) demonstrate the method and are not candidate looks by default; candidates come from `art-direction`'s axis grid. Use `./style_swatch all <folder>` to see the same content in every recipe side by side.
3. **Set up the bake tool** as its own command-line target with `bake` and `look` subcommands: `references/bake-pipeline.md`. Start from `examples/Seeded.swift` and `examples/Manifest.swift`.
4. **Write the style filter and the ONE material function** for the chosen look: `references/style-filters.md`, `references/material-function.md`, `examples/StyleFilters.swift`, `examples/Material.swift`.
5. **Author the ramps** from the bible's table and check each on a swatch: `references/colour-ramps.md`, `examples/Ramps.swift`.
6. **Build places as layer stacks** with z, and haze, shade colour and a light where the bible uses them: `references/layer-stack-lighting.md`, `examples/LayerBake.swift`. Land is a height function; textures tile.
7. **Group layers into planes and crop; write soft twins and plane shadows where the bible uses them**: `references/planes-and-soft-twins.md`, `examples/SoftTwin.swift`, `examples/Manifest.swift`.
8. **Build characters from parameters** (body plan, face vocabulary with rare variation, pose struct): `references/characters-from-parameters.md`.
9. **Bake every place for every stage shape, run `look` at every target screen size, open each picture**, and record overdraw. Then hand frames to `render-judge-fix-loop`.

## Definition of done

- [ ] The bake tool builds and runs on its own; `bake <place> [stage]` and `look <place> <stage> WxH out.png` both work.
- [ ] Two bakes in a row produce pictures equal within tolerance (at most 3 levels, a tiny fraction of pixels); adding a new layer leaves every other layer's pixels unchanged within that tolerance.
- [ ] No call to system randomness, `Date()` or `hashValue` anywhere in the art code (grep for them).
- [ ] Every prop draws only through the material function; grep finds no fill colours set in prop code.
- [ ] Every pigment in use has the stops the bible gives it (three-stop ramp for lit looks, flat inks or an indexed step otherwise); a measurement of rendered base areas matches the table within a few levels, with the expected values typed again in the test.
- [ ] Shadows follow the bible: each surface has its named shadow ink, or the bible's alternative (hard offset, glow twin, none), with no black or grey shadow the bible did not choose.
- [ ] Every stage shape (wide, tall, pad) is baked and looked at; nothing important is cut off or crowded on the tallest and the widest screen.
- [ ] Every sprite is cropped on the 8 px grid; soft twins, plane shadows and separate moving-prop shadows exist where the bible uses them, or the design doc says `Not used in this look: <reason>`.
- [ ] `look` prints overdraw for each place and screen and it is within the budget agreed with `shaders-and-rendering` (the worked example used about 3.5 screens at rest, 6 in a transition, as estimates).
- [ ] Manifest is written with sorted keys and decodes in the game; the cross-check test passes.
- [ ] Every baked picture has been opened and looked at full size; small pieces (eyes, buttons) still read as intended after the style filter.
- [ ] `style_swatch` for the game's recipe prints `RESULT: PASS (0 problems)`.

## Anti-patterns

- One shared random generator, or a seed from a layer's index: adding a cloud repaints the whole hill.
- Drawing layers on several threads with CoreGraphics to save time; asserting bit-exact output in tests.
- Prop functions that set their own colours, gradients and shadows: the look is smeared across the codebase.
- `colour * light` or a multiply-blend shadow: muddy reds, mustard yellows, and in some engines black corners on transparent sprites.
- One global night tint for every layer: muddy night. A new time of day is a per-layer tint chosen by eye, ideally a new composition (`art-direction`).
- Shadows baked into a layer that later moves; one full-screen sheet per small prop.
- A filter tuned on hills applied unchanged to eyes and buttons; the worked example's swatch showed eyes turned into lopsided polygons until the step was capped by perimeter.
- Blurring at run time for depth of field instead of shipping a soft twin.
- Hard-coded pixel sizes; one composition stretched across screen shapes.
- Tile textures that do not wrap (noise without a period, strokes not repeated across the tile edge): a visible seam every tile.
- Copying the worked example's cut paper, violet ink or card core because the code is right there. Method, not look.

## Worked example: Scribble Friends (cut paper, now used)

One example, not a template. Its bake tool drew each layer with CoreGraphics, then Metal compute kernels lit the stack once: shadows between layers, fibre relief, buckle, lamps, haze, dither. Its material function `cut` made a paper piece in one call: contact shadow in the surface's ink, a pale card core offset to read as thickness, brush streaks, a fold or curl shade and a lit bevel. Its filter was a scissor facet (step 46, amplitude 2.2 units). It shipped HEIC sheets with soft twins and plane shadows, a manifest per place and stage, about 70 MB of art in total. Numbers from it are quoted in the references as that game's values. A new game uses the same method with its own filter, material, ramps and inks.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done list | Always first |
| `references/bake-pipeline.md` | Bake tool layout, subcommands, determinism, stage shapes, incremental bakes, output formats | Setting up or changing the bake tool |
| `references/style-filters.md` | The seven edge filters with parameters, plus seamless tiles and land as a height function | Writing or tuning the edge of a look |
| `references/material-function.md` | Anatomy of the one material function; how to write one for a new look | Writing the surface of a look |
| `references/colour-ramps.md` | Authoring three-stop ramps, hue-shifted shadows, mixing without mud, sRGB vs linear, checking colour | Adding or fixing a colour |
| `references/layer-stack-lighting.md` | Layer specs, z-dependent shadows, shade colour, haze, grain, tone map, dither, GPU port notes | Lighting a place |
| `references/planes-and-soft-twins.md` | Planes, plane shadows, moving props, cropping, soft twins, manifest fields, overdraw | Cutting a place into sprites |
| `references/characters-from-parameters.md` | Body plans, face vocabulary with rare variation, pose struct, keeping faces legible | Making creatures or faces |
| `examples/Seeded.swift` | SplitMix64 + FNV-1a seeds, tiling value noise, parallel box blur, tolerance compare | Starting the bake tool |
| `examples/StyleFilters.swift` | Filter enum (hand-cut, ink wobble, crayon, stencil, pixel snap, felt fuzz), stitches, land, blob | Writing a filter |
| `examples/Material.swift` | One material function with two unrelated recipes (felt, linocut) and the shared bitmap factory; the recipes demonstrate the method, they are not candidate looks (candidates come from `art-direction`'s axis grid) | Writing a material |
| `examples/Ramps.swift` | `Ramp3`, ramp blending, a draft-ramp helper, colour check against a retyped table | Authoring and testing ramps |
| `examples/LayerBake.swift` | CPU layer-stack bake in linear light, plus the Metal kernel source for a GPU port | Lighting a stack |
| `examples/SoftTwin.swift` | Soft twin, plane shadow, focus cross-fade timing | Planes and focus |
| `examples/Manifest.swift` | Stage shapes, manifest struct, 8 px grid, ink box, HEIC/PNG output, overdraw | Writing outputs |
| `scripts/style_swatch.swift` | Renders a labelled swatch for a named recipe (7 included); `RESULT: PASS/FAIL` | Comparing looks, tuning a recipe |

## Related skills

- `art-direction`: chooses the look and writes the art bible this skill draws from; owns the styles-used registry.
- `shaders-and-rendering`: everything that runs per frame; the baked-versus-live line, decode, texture memory, overdraw budget.
- `render-judge-fix-loop`: renders the real game and judges the frames this art ends up in.
- `game-engine-architecture`: where the bake tool lives in the repo, its build target and the asset step of the build.
- `motion-and-character-life`: animates the faces and bodies built from parameters here.
