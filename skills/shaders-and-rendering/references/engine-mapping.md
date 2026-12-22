# Engine mapping: the same rules in Metal, Godot, Unity and WebGL

The rules of this skill are engine-agnostic; the SpriteKit details are not. Use this table to carry each idea across. Entries for other engines are starting points from their documentation, not tested in a built game here: probe each one in your engine before relying on it (the probe pattern itself carries everywhere). Check the version you use; APIs move.

## Concept map

| Idea | SpriteKit (worked example) | Metal (own renderer) | Godot 4 | Unity | WebGL |
|---|---|---|---|---|---|
| Shader language | GLSL ES subset in `SKShader(source:)`, translated to Metal | Metal Shading Language | Godot shading language, `shader_type canvas_item;` | HLSL in ShaderLab or Shader Graph | GLSL ES 1.00 (WebGL1) or 3.00 (WebGL2) |
| Per-sprite data, one shader for a crowd | `SKAttribute` + `setValue(_:forAttribute:)` | per-instance buffer indexed by `instance_id`, or extra vertex attributes | `instance uniform` + `set_instance_shader_parameter` (current docs list canvas_item support; older 4.x releases did not have it, so check yours); or vertex `COLOR`/`modulate`; `INSTANCE_CUSTOM` with MultiMesh | `MaterialPropertyBlock`, or data in vertex colour and extra UV channels; check that batching survives in your render pipeline | instanced attributes (`vertexAttribDivisor`, WebGL2 or `ANGLE_instanced_arrays`) |
| Shared uniforms | `SKUniform` on the shader object | constant buffer / `setFragmentBytes` | `uniform` on the ShaderMaterial (shared by every user of that material resource) | material properties, or global shader properties | `uniform` per program |
| Own clock | `u_clock` (`u_time` reserved) | yours anyway | built-in `TIME` exists; use your own uniform for deterministic review renders | `_Time` exists; same advice | yours anyway |
| Derivatives for anti-aliasing | `fwidth` only (`dFdx` fails) | `dfdx`, `dfdy`, `fwidth` | `dFdx`, `dFdy`, `fwidth` | `ddx`, `ddy`, `fwidth` | WebGL2 built in; WebGL1 needs `OES_standard_derivatives` |
| Failed shader | draws white or as if no shader; nothing reaches your code | `makeLibrary` / pipeline creation throws: handle it | error in the editor and log; find out what the sprite draws at run time by probing a broken shader | magenta error shader | `getShaderParameter(COMPILE_STATUS)` false, `getShaderInfoLog`; nothing draws |
| Texture repeat | clamps; compute patterns analytically | sampler `address::repeat` | `repeat_enable` hint on a sampler uniform, or the node's texture repeat setting | texture wrap mode Repeat; a sprite packed in an atlas cannot repeat | WebGL1 repeats only power-of-two sizes; WebGL2 any size |
| Second data plane per sprite | pack side by side in one texture | bind a second texture | second `sampler2D` uniform, or pack | second texture property, or pack | second texture unit, or pack |
| Premultiplied output | expected; multiply by `v_color_mix.a` | set blend to `one, oneMinusSourceAlpha` | `render_mode blend_premul_alpha;` | `Blend One OneMinusSrcAlpha` | context `premultipliedAlpha`, `blendFunc(ONE, ONE_MINUS_SRC_ALPHA)` |
| Multiply-blend shadows | transparent corners go black: use alpha-blended shadow ink | depends on your blend state; transparent pixels must output white for multiply | `blend_mul` has the same trap unless empty pixels output white | same trap with `Blend DstColor Zero` | same trap |
| Warm-up | still first page: one probe sprite per instance + vertex-room mesh | build every pipeline state at load; consider a binary archive | pipeline/shader caches; newer releases compile ahead with ubershaders; still show each material once on a loading screen | `ShaderVariantCollection.WarmUp`; newer versions add pipeline-state warm-up | compile and link every program at load; `KHR_parallel_shader_compile` where available |
| Vertex-buffer growth crash | real in SpriteKit; pre-size with a 40 x 40 warp mesh | you size your own buffers: allocate for the worst frame and triple-buffer | not known; cap your worst frame anyway | not known; cap your worst frame anyway | you size your own buffers |
| Whole quad shaded | yes | yes for a quad; use tighter meshes if you own geometry | yes for Sprite2D; a Polygon2D or mesh can hug the shape | yes for a rectangle sprite; "Tight" sprite mesh type hugs the shape | yes for a quad |
| Overdraw view | compute quad area in screens yourself | GPU frame capture; compute yourself | compute yourself | Scene view Overdraw draw mode; compute yourself for tests | compute yourself |
| Offscreen render for probes and review | `SKRenderer` into an `MTLTexture` | render into a texture, read back | `SubViewport` + `get_texture().get_image()` | `RenderTexture` + `ReadPixels` | framebuffer + `readPixels` |
| Decode off the main thread | own `OperationQueue`, 3 at a time (shared pool hung) | same | `ResourceLoader.load_threaded_request` | async loading (Addressables or `Resources.LoadAsync`) | `createImageBitmap` in a worker |

## What carries unchanged

- Bake what does not react; shade live only what reacts (`bake-vs-live.md`).
- Time of day as a per-layer tint chosen by eye; light as shared data.
- Three-stop ramps with front-facing normalisation (`ramp-shading.md`); the GLSL ports to HLSL and MSL by renaming `vec3` to `float3`, `mix` to `lerp` (HLSL) and `fract` to `frac` (HLSL).
- Analytic faces, limbs and patterns with derivative-based anti-aliasing (`analytic-shapes.md`).
- Detail faded by on-screen size; highlights widened where normals change faster than pixels.
- Per-instance data instead of per-instance materials, so one shader serves a crowd.
- Every shader and pipeline built and drawn once before play; a bounded pool for instances that need their own uniforms; a test that nothing cold appears in play.
- A probe test with a negative control: render offscreen with each shader, compare with "no shader" and with "deliberately broken"; fail when they match. In Unity, "broken" is magenta, so compare against that render rather than against white.
- Overdraw as quad area over screen area, computed by the scene, tested every frame through the busiest moments.
- Texture memory from decode size; decode at the drawn size; explicit lifetimes; a dedicated, limited decode queue.

## Porting checklist

1. List every shader and what is per-instance vs shared; map to the per-instance mechanism above.
2. Port the probe test first; make the negative control pass.
3. Port the shared GLSL text (ramp, noise) once; include it in every shader that needs it.
4. Find out the engine's premultiplied-alpha and blend conventions with a half-transparent probe pixel.
5. Build the warm-up for the engine (load-time pipeline creation, variant collections, a loading page).
6. Port the overdraw property and its every-frame test.
7. Re-measure on the target device; Mac or desktop numbers are a lower bound.
