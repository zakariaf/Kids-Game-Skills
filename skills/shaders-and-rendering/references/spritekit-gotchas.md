# SpriteKit shader gotchas

Each item: what happens, why it matters, what to do. Items marked **verified** were re-checked with a small offscreen probe while this skill was written (macOS, SKRenderer); the rest come from the worked example's code and design doc. Other engines: see `engine-mapping.md`.

SpriteKit's `SKShader` takes a fragment shader written in a GLSL ES subset and translates it to Metal. Built-ins you get: `u_texture`, `v_tex_coord`, `v_color_mix`, `u_sprite_size`, `u_time`, `u_path_length`. There is no vertex stage you can write.

## 1. `fwidth` works, `dFdx` does not (verified)

`dFdx(x)` fails to compile: the translator passes the name through and Metal knows it only as `dfdx`. `fwidth(x)` is translated and works. Use `fwidth` for every anti-aliasing width and for "how fast does this value change per pixel". `dFdy` was not tested; assume it fails the same way and probe it if you need it.

```glsl
float fw = max(fwidth(d), 0.0005);
float cov = 1.0 - smoothstep(1.0 - fw, 1.0 + fw, d);   // a 1-pixel soft edge at any size
```

## 2. A failed shader draws white, and nothing reaches your code (verified)

When a shader fails to compile, SpriteKit draws the sprite plain white, or as if it had no shader. There is no thrown error and no return value to check. A recent macOS prints `SKShader failed to compile:` with the Metal error to the console; a test run or a device in a child's hands will not show you that line. The only reliable guard is a probe test that looks at pixels (see `warm-up-and-pools.md` and `examples/ShaderProbeTests.swift`).

## 3. `u_time` is reserved

SpriteKit owns `u_time` and sets it itself; it cannot be set from outside. Declare your own clock (`u_clock`) and set it every frame from the game's clock. Bonus: review renders on a made-up clock become deterministic, so two renders of the same moment are comparable pixel for pixel.

## 4. Textures do not repeat

Sampling past 0...1 clamps to the edge. A noise tile, a cloth weave or a caustics texture will not tile inside a sprite. Options, best first:

1. Compute the pattern analytically in the shader (hash noise, sums of sines, SDFs). Zero texture reads, infinite resolution, no repeat problem. See `analytic-shapes.md`.
2. Bake the pattern into the sprite's own texture at build time (code-made-art).
3. Wrap by hand with `fract(uv)` on a texture that is its own sprite (not in an atlas); expect a seam at mip boundaries.

## 5. There is no per-sprite texture: pack data planes side by side

An attribute can be a float or a vector, never a texture, and a sprite has exactly one texture. When a sprite needs two data planes (for example coverage and normals on one side, a flow direction on the other), pack them side by side in one texture, show only the left half with `SKTexture(rect:in:)`, and read the second plane at an offset:

```glsl
vec4 body = texture2D(u_texture, v_tex_coord);
vec4 flow = texture2D(u_texture, v_tex_coord + vec2(0.5, 0.0));   // v_tex_coord is in the full texture's space
```

`v_tex_coord` is in the space of the whole texture (atlas space), not of the sub-rectangle. Anything that expected 0...1 across the sprite has to rescale x by 2. Packing top and bottom works the same way with a y offset.

## 6. `.multiply` blend draws the transparent corners black

A shadow sprite with `blendMode = .multiply` darkens its whole quad, empty corners included: you get black rectangles. Draw shadows as shadow-ink colour with normal alpha blending. (Separate point, same word: colour ramps are not a multiply either; see `ramp-shading.md`.)

## 7. The whole quad is shaded

Every pixel of the sprite's rectangle runs the fragment shader, transparent ones included. A ring-shaped sheet with an empty middle costs its whole rectangle. Crop sheets to their ink box, cut rings into edge strips, and count overdraw as quad area (see `gpu-budget.md`). Inside the shader, return early on empty pixels so they cost a texture read and a branch, not the full material:

```glsl
vec4 c = texture2D(u_texture, v_tex_coord);
if (c.a < 0.004) { gl_FragColor = vec4(0.0); } else { /* material */ }
```

## 8. Uniforms live on the shader object

An `SKUniform` belongs to the `SKShader`, so every sprite using that shader sees the same value. Per-sprite differences go in attributes (`SKAttribute` declared on the shader, `sprite.setValue(SKAttributeValue(vectorFloat4:), forAttribute:)` per sprite). Two groups that need different uniform values need two shader instances, taken from a pool made at start (`warm-up-and-pools.md`). A borrowed instance still holds the last borrower's uniforms: set every uniform you read.

## 9. Helper functions cannot see uniforms or attributes

Shared GLSL text (a ramp function, a noise function) interpolated into several sources works, but a helper defined outside `main` cannot read `u_*` or `a_*` names. Pass them in as arguments, or paste the snippet inside `main` as text (the worked example's limb shaders interpolate a block of statements that reads `a_lite`, `a_rot` and `u_sun` directly inside `main`).

## 10. Premultiplied output, and `v_color_mix.a`

SpriteKit blends premultiplied colour. Finish every shader with one of:

```glsl
gl_FragColor = vec4(rgb, 1.0) * coverage * v_color_mix.a;      // shader computes its own coverage
gl_FragColor = vec4(min(rgb, vec3(c.a)), c.a) * v_color_mix.a;  // coverage from the texture: clamp rgb to alpha
```

Forget `v_color_mix.a` and `sprite.alpha` fades stop working (the sprite pops instead of fading). Forget to clamp rgb to alpha and edges glow brighter than the colour inside.

## 11. 8-bit signed data needs the right zero

A texture that stores a signed value (a normal, a direction) as `byte / 255 * 2 - 1` has no byte that decodes to exactly zero: 127 gives -0.004, 128 gives +0.004. The worked example decodes with `x * 2.0 - 1.004`, which puts byte 128 at almost exactly zero. Pick one convention for encoder and decoder, write it next to both, and test "a flat normal map shows the base colour" (the probe in `examples/ShaderProbeTests.swift` does this; it passed exactly with this decode).

Related: an edge-distance channel can store its finest steps near the edge with a non-linear code (the worked example uses `y / (1.5 - abs(y))` on decode), so 8 bits are spent where anti-aliasing needs them.

## 12. Image-backed textures arrive premultiplied, raw-data textures do not (verified)

Probed while writing this skill, a texel of (200, 100, 0) at alpha 128:

| Made with | Shader reads rgb as |
|---|---|
| `SKTexture(cgImage:)` (a baked PNG or HEIC, a CoreGraphics context) | (100, 50, 0): premultiplied |
| `SKTexture(data:size:)` from your own bytes | (200, 100, 0): exactly the bytes you wrote |

So a normal map shipped as an image must have its rg divided by alpha before decoding, or edges tilt the normal; a data texture built from bytes at run time can keep data in rgb and something else entirely (an edge distance, a mask) in alpha, which is what the worked example's character bodies do. Write which kind each data texture is next to the shader that reads it.

## 13. Warm up, or crash later

Two separate problems with one fix on the first frame: first-use compile hitches (200-415 ms for a first-ever compile on a Mac in the worked example), and a vertex-buffer growth crash on the busiest frame. Never create a shader instance during play. Details: `warm-up-and-pools.md`.

## 14. The normal must turn with the sprite

A normal read from a texture or computed in sprite space points the wrong way once the sprite rotates or mirrors, and the light appears to move with the sprite. Pass cos, sin and a mirror sign as an attribute and turn the normal's xy before lighting:

```glsl
nxy.x *= a_rot.z;   // mirror
nxy = vec2(nxy.x * a_rot.x - nxy.y * a_rot.y, nxy.x * a_rot.y + nxy.y * a_rot.x);
```

## 15. Offscreen renders leave out the scene's background

`SKRenderer` does not draw the scene's `backgroundColor`. An offscreen review tool or test must clear the render pass to the (premultiplied) background itself. Also set the renderer's `ignoresSiblingOrder` exactly as the app's view does, or draw order differs between the review render and the app.

## 16. Loops and dependent reads

Avoid loops and texture reads whose coordinates depend on another read in fragment code for full-screen layers. The worked example's budget: sheet shader 1 read and about 25-30 operations (it covers the screen several times over); character body 2 reads and 100-150 operations (characters cover a minority of the screen); face and limb shaders 0-1 reads.

## 17. Image decoding can hang on shared threads

ImageIO's HEIC decoder blocks its thread and waits for threads of its own. Decoding several sheets at once on Swift's shared concurrency pool hung for good in the worked example (a few quick device turns took every thread). Decode on your own queue with a small concurrency limit. Details and code: `gpu-budget.md`.
