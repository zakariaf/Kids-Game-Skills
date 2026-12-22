---
name: shaders-and-rendering
description: "Builds runtime shading for a 2D kids' game, SpriteKit first with engine-agnostic rules: baked vs live split, ramp shaders, per-sprite attributes, warm-up, shader probes, overdraw, texture memory. Use when writing a shader or fixing a render glitch or GPU cost. Not for baked art (code-made-art)."
license: MIT
---

# Shaders and rendering

Pretty and static is baked; only what reacts is shaded live, and every live shader is cheap, shared by a crowd, compiled before play and proven by a pixel test. A rendering bug in a children's game shows up as a frozen frame, a white blob or a crash on the busiest moment, so this skill treats each of those as something a test must catch first.

**Scope boundary.** This skill owns the runtime side: where the bake/live line sits, shader code and its gotchas, per-sprite attributes and uniforms, shader pools, warm-up, shader probe tests, overdraw, shader cost, texture memory and decoding. Drawing the baked art (seeds, style filters, material function, ramps authored, bake, soft twins) belongs to `code-made-art`; the look itself, the palette and light rig values to `art-direction`; the overall frame budget, quality tiers and cut order to `game-engine-architecture`; the offscreen review harness and judging rendered shots to `render-judge-fix-loop`; what drives a face or limb over time to `motion-and-character-life`. Nothing here depends on whether a game is sold, signed in or online; such topics are out of scope here; use your own skill for them. **Variety:** shaders express the look your game chose; they do not choose one. Scribble Friends' wet-gouache bodies and pleated paper limbs are a worked example (that look is in the styles-used registry); the examples here rotate clay, vinyl and felt presets to show that one method serves many looks.

## Rules that must hold

### Always

1. **Bake what does not react; shade live only what reacts to the player, to time or to a change of place.** Write the bake/live decision table for every visual element in the design doc before writing a shader (`references/bake-vs-live.md`).
   Why: static lighting, occlusion and surface texture are expensive and pretty, so compute them once; per-frame budget then goes to the few things a child sees change.
2. **Per-sprite differences live in attributes; uniforms only hold what every user of the shader shares.** One shader instance serves a whole crowd. Declare attributes as vec4 and pack four meaningful floats.
   Why: uniforms live on the shader object; per-sprite instances multiply compiles, pipelines and draw calls, and break the warm-up guarantee.
3. **Never create a shader instance during play.** Instances that need their own uniforms come from a fixed pool made at start, sized from the worst moment times two, lent by a weak-tracked loan, with an assertion when it runs dry; a borrower sets every uniform it reads (`examples/ShaderPool.swift`).
   Why: a new instance compiles mid-play (a hitch) and has no vertex room made for it (a crash).
4. **Warm up on a still first page.** Every shader instance draws once on a nearly invisible 2 x 2 sprite (alpha 0.01, not 0), and in the same frame one mesh with more vertex places than any later frame draws (SpriteKit: a 40 x 40 warp grid, room at least twice the fullest frame). Nothing moves until it is done (`references/warm-up-and-pools.md`).
   Why: a first-ever compile took 200-415 ms on a Mac in the worked example, and SpriteKit's attribute buffer can be overrun when it doubles while the GPU reads it, crashing on the busiest frame.
5. **Every shader is probed offscreen, with a negative control first.** A deliberately broken shader must be judged dead before any real shader is judged alive; dead means all white or identical to the shader-less render.
   Why: a SpriteKit shader that fails to compile draws white or nothing special, and no error reaches your code; without the control the probe can pass vacuously.
6. **Inside shaders, prefer analytic over texture.** Faces, limbs, noise, caustics and patterns are maths on a quad with `fwidth` anti-aliasing and zero texture reads (`references/analytic-shapes.md`).
   Why: expression becomes four floats in an attribute, edges stay sharp at every size, and SpriteKit textures clamp instead of repeating.
7. **Fade every detail finer than about a pixel by on-screen size; widen and dim highlights where the normal turns faster than the pixels.**
   Why: sub-pixel detail only flickers, and a child's eye reads flicker as something wrong.
8. **Output premultiplied colour that honours the sprite's alpha.** End with `vec4(rgb, 1.0) * coverage * v_color_mix.a`, or clamp rgb to alpha when coverage comes from the texture.
   Why: forgetting `v_color_mix.a` breaks every fade; unclamped rgb makes edges glow.
9. **Drive time with your own clock uniform** (`u_clock`; `u_time` is reserved in SpriteKit and cannot be set).
   Why: the game controls time, and review renders on a made-up clock become deterministic and comparable.
10. **Overdraw is quad area over screen area, computed by the scene and tested every frame through the busiest moments.** Crop sheets to their ink box, cut rings into strips (`references/gpu-budget.md`).
    Why: the whole quad is shaded, transparent pixels included; the spike is in transitions, not at rest.
11. **Texture memory is decode size; decode at the drawn size, on a dedicated queue with a small concurrency limit, never on the shared task pool.**
    Why: a small file can be tens of megabytes decoded, and overlapping HEIC decodes on Swift's shared pool hung the worked example for good.
12. **Mac numbers are a lower bound.** Label them so in every timing file and in the design doc; device-only checks are listed as such.
    Why: a desktop GPU hides a tablet's limits; claiming otherwise ships a hot, stuttering game.

### When the art bible asks for it

These serve lit looks with several times of day, such as the worked example. Each names the alternative for flat-print, emissive and indexed looks; when the bible does not use one, the design doc says `Not used in this look: <reason from the bible>`.

13. **When the game has more than one time of day, it is a per-layer tint chosen by eye, not one global multiply.** Each layer gets an rgb tint and a keep-own-colour amount from the art bible; a light uniform and glow do the rest.
    Why: one factor cannot suit every material on a layer; a global multiply turns night into mud.
    Not used: a game with one time of day writes `Not used in this look` and skips the tint uniforms.
14. **When the look is lit, light is data shared by bake and live.** One light rig struct per place feeds the bake tool and the live uniforms; transitions interpolate the struct.
    Why: characters lit by different numbers than the scenery look pasted on.
    Flat-print looks: no light rig and no light uniforms. Emissive looks: the glow sources are the data, shared the same way.
15. **Lit looks: colour by three-stop ramps with front-facing normalisation, never a multiply of one colour.** Lighting chooses a place on the pigment's own ramp; a pixel facing the camera shows exactly base whatever the light (`references/ramp-shading.md`).
    Why: a child must see the same red in sun and in shade; a multiply turns red brown and yellow mustard, and without normalisation moving the sun retones the whole body.
    Flat-print looks: sample `ramp.base` (or the bible's flat inks) only. Pixel looks: quantise to the ramp's steps, no blends, nearest filtering.

## Workflow

1. **Decide the line.** For each visual element, fill the bake/live table in the design doc (`references/bake-vs-live.md`). Hand the baked rows to `code-made-art`.
2. **Read the gotchas** for your engine before writing code: `references/spritekit-gotchas.md` for SpriteKit, `references/engine-mapping.md` for Metal, Godot, Unity or WebGL.
3. **Write the probe test first** (`examples/ShaderProbeTests.swift`): offscreen renderer, bare render, broken-shader control. Make the control pass before any shader exists.
4. **Write the shared shader text once** (ramp, ramp place, noise, grain: `ShaderLib` in `examples/RampShader.swift`). Helpers take arguments; they cannot see uniforms or attributes.
5. **Write the scenery sheet shader**: one read, about 25-30 operations, per-layer tint, crop rectangle and depth attributes, early return on empty pixels (`references/bake-vs-live.md`).
6. **Write the character material** from the ramp (`references/ramp-shading.md`, `examples/RampShader.swift`): normal from an analytic dome or a baked normal map, turned with the sprite; style preset from the art bible; detail faded by size.
7. **Write faces and limbs analytically** (`references/analytic-shapes.md`, `examples/FaceShader.swift`), each driven by one vec4 the motion layer writes.
8. **Collect every instance in one list** (`allShaders`): character shaders, pools, one-off effects. Make pools for anything that needs its own uniforms (`examples/ShaderPool.swift`).
9. **Warm up** on a still first page with the probes and the vertex-room mesh (`examples/WarmUp.swift`); the opening waits for it.
10. **Add the tests**: every shader compiles; a facing pixel shows base; room for the fullest frame; nothing cold in play (`examples/ShaderProbeTests.swift`, `references/warm-up-and-pools.md`).
11. **Measure the budget**: overdraw property and its every-frame test (`examples/OverdrawMeter.swift`), shader cost per kind, texture bytes from the manifest, decode queue (`references/gpu-budget.md`). Hand the numbers to `game-engine-architecture` for the frame budget table.
12. **Look at it.** Every shader appears in review shots at its smallest and largest on-screen size, in every place and time of day (`render-judge-fix-loop`). Fix, re-render, repeat; record each finding as a numbered check.

## Definition of done

- [ ] The design doc has a bake/live table covering every visual element; time of day is per-layer tints from the art bible, or `Not used in this look: <reason>`.
- [ ] One light rig struct per place feeds both the bake and the live uniforms, or the bible's alternative (glow sources, or none for flat looks) is recorded as `Not used in this look: <reason>`.
- [ ] Every colour the player sees on a live body comes from the bible's stops (a three-stop ramp for lit looks; a test shows a facing pixel equals base within about 3 % under two light directions), or flat inks/indexed steps for other looks, measured against the table.
- [ ] Per-sprite data is in attributes; no shader instance is created after the first frame (pool assertion never fires in tests).
- [ ] `allShaders` lists every instance; the warm-up draws each on a still page with a vertex-room mesh; the opening waits for it.
- [ ] Probe test passes, with the broken-shader negative control asserted first and real attribute values on every probe sprite.
- [ ] Fullest-frame test passes on every screen shape with room at least twice the peak; nothing-cold test passes through opening, transitions with a device turn, and overlays.
- [ ] No `dFdx`, no `u_time`, no texture expected to repeat, no `.multiply` shadow sprites (SpriteKit); every shader ends premultiplied with `v_color_mix.a`.
- [ ] Overdraw is a scene property; its every-frame test passes the caps at rest and in transitions; sheets are cropped to their ink box.
- [ ] Texture bytes are computed from the manifest before decoding; decodes run at drawn size on a dedicated, limited queue.
- [ ] Shader cost per kind is written down; Mac timings are labelled as a lower bound; device-only checks are listed in the design doc.
- [ ] Every shader was seen in review shots at its smallest and largest size, in every place and time of day the game has.

## Anti-patterns

- Multiplying a whole night scene by one dark blue.
- Shading a colour as `base * light` ("red goes brown in the shade").
- A new `SKShader` per character, per colour or per stage, or any `SKShader(source:)` call after the first frame.
- Setting per-character colours as uniforms on a shared shader (every character turns the last one's colour).
- Trusting that a shader works because the code compiled; Swift does not compile GLSL strings.
- A probe test without a negative control, or with unset attributes that make every render black.
- `dFdx` in SpriteKit; `u_time` as your clock; a noise texture expected to tile.
- Shadow sprites with `.multiply` blend (black corners); shadows baked into a sheet that moves.
- A full-stage sheet with a small drawing in one corner; a ring sheet left whole.
- Run-time blur for focus or depth of field instead of a pre-blurred twin.
- Decoding art on the shared task pool, at source resolution, all at once.
- Quoting Mac GPU milliseconds as tablet performance.
- Copying the worked example's gouache and pleated paper look as a default.

## Worked example: Scribble Friends (one example, not a template)

An iPad and iPhone drawing game for small children, SpriteKit, everything drawn in code. Its runtime side, condensed:

- Scenery: baked, lit sheets in 5 planes (at most 9 sheet sprites per place); one sheet shader (1 read, about 30 operations) with per-layer tint, a moving window beam with parallax of light by depth, a moon glow, vignette and optional caustics; a pool of 6 stage and 2 seam instances.
- Characters: a wet-gouache ramp material (2 reads, 100-150 operations) with bristle grooves faded by size, a soft-box highlight, mixing between pigments that brightens at the joins; analytic eyes, mouths, pleated limbs and fans (0 reads).
- Warm-up: one 2 x 2 probe per shader at alpha 0.01, a 40 x 40 warp mesh (1,600 places against a fullest frame of about 770), 3 still frames; tests for compile, fullest frame and nothing cold.
- Budgets (guidance, from a Mac lower bound): overdraw at most 3.5 screens at rest and 6 in transitions; about 110 MB of textures per place on the biggest tablet; decodes 3 at a time on its own queue.

Its look (cut paper, violet shadow ink, pleated limbs) is in the styles-used registry. Reuse the method; choose another look with `art-direction`.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `references/bake-vs-live.md` | The bake/live decision table, per-layer time-of-day tints, light as data, moving props as sprites | Before writing any shader; when a scene is slow or flat |
| `references/spritekit-gotchas.md` | 17 SpriteKit shader traps with fixes, several re-verified by probe | Before writing SpriteKit shader code; when a sprite turns white, black-cornered or crashes |
| `references/ramp-shading.md` | Ramp material, front-facing normalisation, highlights, detail fade, mixing, colour spaces, style presets | Writing or fixing a character material |
| `references/analytic-shapes.md` | SDF building blocks, eyes, mouths, limbs, pleats/fans as one example, analytic patterns | Writing faces, limbs or patterns without textures |
| `references/warm-up-and-pools.md` | Compile hitches, the vertex-buffer crash, pools, the still page, the tests | Setting up a scene's shaders; after any hitch or crash on a busy frame |
| `references/gpu-budget.md` | Overdraw in screens, shader cost, texture memory, decoding without hangs | Budgeting or fixing GPU cost, memory or load hangs |
| `references/engine-mapping.md` | Concept map to Metal, Godot, Unity and WebGL; porting checklist | Using another engine, or porting |
| `examples/RampShader.swift` | Shared shader text, ramp material (analytic and normal-mapped), style presets, attribute setter | Writing a live material |
| `examples/FaceShader.swift` | Analytic eye, mouth and limb shaders and their attribute setters | Writing faces and limbs |
| `examples/ShaderPool.swift` | Fixed pool of shader instances with weak-tracked loans | A shader needs per-group uniforms |
| `examples/WarmUp.swift` | Still-page warm-up with probes and the vertex-room mesh; place counter | Scene setup |
| `examples/ShaderProbeTests.swift` | Offscreen renderer, probe with negative control, base-colour test, fullest-frame and nothing-cold checks | Writing the rendering tests |
| `examples/OverdrawMeter.swift` | Overdraw in screens, texture bytes, planned bytes from a manifest | Budget tests and debug overlays |

The examples compile together as one module (checked with `swiftc -typecheck` in Swift 6 mode); their shaders were run through the probe offscreen on macOS while this skill was written.

## Related skills

- `code-made-art`: bakes the sheets, normal maps, soft twins and manifest these shaders read.
- `art-direction`: the look, ramps, palettes, per-layer tints and light rig values.
- `game-engine-architecture`: the overall frame budget, quality tiers, cut order and the simulated-time harness the play tests use.
- `render-judge-fix-loop`: offscreen review shots, films and judges that look at what these shaders draw.
- `motion-and-character-life`: the poses and timelines that write the face and limb attributes.
