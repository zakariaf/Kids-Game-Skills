# Analytic shapes: faces, limbs and patterns with zero texture reads

Draw small, expressive, animated parts as maths on a quad instead of textures. A face that changes expression, a limb that bends, a fin that fans out, a ripple that moves: each is a few signed distances and a coverage function, driven by four floats in an attribute.

## Why analytic

- **Expression is data.** An eye with `look x, look y, lid, pupil` animates by writing four numbers each frame. No sprite swaps, no texture per expression, no atlas of mouth shapes.
- **One shader for a crowd.** Every critter's face uses the same shader; only attributes differ. Draw calls and pipeline states stay low.
- **Sharp at any size.** Edges are anti-aliased from `fwidth`, so a face is crisp on a phone and on the biggest tablet, and in a close-up shot.
- **No repeat problem.** SpriteKit textures clamp instead of repeating (`spritekit-gotchas.md` item 4); hash noise and sums of sines do not care.
- **No memory.** Zero texture reads, zero bytes.

Costs: arithmetic per pixel, and the whole quad is shaded, so keep quads tight around the shape (a face part's quad a little larger than its shape, a limb's quad as narrow as its swing allows).

## The pattern

```glsl
void main() {
    vec2 q = v_tex_coord * 2.0 - 1.0;              // quad space, -1..1
    float d = /* signed distance to the shape, negative inside */;
    float fw = max(fwidth(d), 0.0005);             // one pixel, in the same units as d
    float cov = 1.0 - smoothstep(-fw, fw, d);
    if (cov < 0.004) { gl_FragColor = vec4(0.0); }   // empty corners stop here
    else {
        vec3 col = /* colour, from attributes and maybe the shared ramp material */;
        gl_FragColor = vec4(col, 1.0) * cov * v_color_mix.a;   // premultiplied, honours sprite.alpha
    }
}
```

The anti-aliasing width can also come in as an attribute (one pixel in quad units, computed on the CPU from the sprite's on-screen size), which the worked example did for its eyes and mouths. `fwidth` is simpler and costs little; use the attribute when a value is not continuous enough for derivatives.

## Building blocks

| Shape | Distance | Used for |
|---|---|---|
| Circle | `length(q - c) - r` | eyeballs, pupils, glints, cheeks, buttons, bubbles |
| Ellipse (cheap) | `length((q - c) / r) - 1.0` (scale `fw` too) | squashed eyes, mouth "ooh" |
| Segment / capsule | `length(pa - ba * h) - mix(r0, r1, h)` with `h = clamp(dot(pa, ba) / dot(ba, ba), 0, 1)` | limbs, antennae, stalks, tails |
| Half-plane | `dot(q, n) - k` | lids, cut edges, horizon lines |
| Curve as height | `y - f(x)` (then divide by `sqrt(1 + f'(x)^2)` for a true distance) | lips, smiles, wave tops |
| Polar | `atan(q.x, q.y)` and `length(q)` | fans, petals, fins, star points |
| Union / intersection | `min(a, b)` / `max(a, b)` | combine parts |
| Wobble | add `amp * sin(angle * k + phase)` to a radius | a hand-made outline instead of a perfect circle |

## Eyes

Plain version in `examples/FaceShader.swift`: white ball with a little shade towards its lower edge, pupil moved by `look`, one glint that moves less than the pupil (so it reads as a reflection), a lid that comes down in the skin colour, and a thin lid line once the lid moves. Everything is one attribute `a_eye = (look x, look y, lid, pupil)` plus colours.

The worked example's eye added: iris ring in the character's own shadow colour, light pooling in the lower iris warm from the body colour, two highlights, a socket shade round the eye, and a lower lid for a "joy" squint. Its face vocabulary (two eyes usually, one sometimes, three rarely) lives in the art bible; the shader only draws one eye at a time.

Blink: the motion layer runs `lid` 0 -> 1 -> 0 in about a tenth of a second every few seconds (motion-and-character-life owns the timing). The shader needs nothing else.

## Mouths

A smile is a curve; an open mouth is the space between a lip curve and a jaw curve. In `examples/FaceShader.swift`: `lip = smile * 0.45 * (x^2 - 1) + 0.2`, `jaw = lip - open * 0.9 * sqrt(1 - x^2)`, a line of constant half-width along the lip, an inner colour between lip and jaw. Measuring the line vertically is good enough for gentle curves; for a big smile divide by the slope (as the worked example did) so the line keeps its width at the corners.

A small set of mouths from three numbers (open, smile, tooth) covers smile, grin, small "o", wide laugh and a sleeping line.

## Limbs

A capsule from a root near the top of the quad to a foot that swings sideways with a `bend` value, tapering from root radius to tip radius. The normal across the tube (`d / r`) feeds the shared ramp material, so a limb is lit by the same light, ramps and style as the body. Animate `bend` and the quad's rotation; follow-through comes from the motion layer updating `bend` a little after the body moves (the worked example let its limbs follow the body 80 ms late).

## Pleats and fans (one example, from the worked example)

The worked example's limbs were folded paper: a concertina strip whose fold lines lean left and right in turn, and a pleated fan for fins and tails. Both are analytic: the fold index is `floor(t * folds)`, the side (lit or dark) is `mod(index, 2)`, coverage comes from the distance to the slanted edge, and a pale card core is drawn along every cut edge and ridge. That look belongs to Scribble Friends and is in the styles-used registry: take the method (fold index, alternating sides, edge distance, ridge line), not the paper.

Other styles reach for the same tools differently:

- Felt: a capsule with fuzz (`vnoise` added to the distance near the edge, faded by size) and a dashed stitch line inset from the edge (`step(0.5, fract(along * k))` masked to a thin band).
- Clay: a capsule with a slightly flattened normal and soft thumbprint dents (low-frequency noise on the normal).
- Neon line: a capsule drawn as a glow, `exp(-d * d * k)` added on top with additive blend, no fill.
- Stained glass: polar or Voronoi-like cells with a dark lead line where two cells meet.

## Analytic patterns

Patterns that would otherwise be repeating textures:

- **Hash noise** (value noise from `fract(sin)`-free hashes, see `ShaderLib.ramp` in `examples/RampShader.swift`), faded by on-screen size.
- **Caustics** from nested sines; the worked example's sheet shader:
  `k += 0.7 * vec2(sin(k.y * 1.3 + t), cos(k.x * 1.1 - t * 0.8)); net = 1.0 - abs(sin(k.x + 0.6 * sin(k.y * 0.9 - t)) * sin(k.y * 1.15 + 0.6 * sin(k.x * 0.8 + t * 0.9)));` then `net * net * net`.
- **Stripes, checks, halftone dots**: `fract`, `step` and `length(fract(p) - 0.5)` with `fwidth` anti-aliasing.
- **Wet fronts and dissolves**: a distance from a point compared with a moving threshold, wobbled by sines.

Drive every moving pattern with your own clock uniform (`u_clock`), never `u_time` (reserved in SpriteKit).

## Verify

Every analytic shader goes through the probe test (it must not draw white or match the bare sprite) and appears in at least one review shot at the smallest and the largest on-screen size it will have, so the anti-aliasing and the detail fade are judged by eye (render-judge-fix-loop).
