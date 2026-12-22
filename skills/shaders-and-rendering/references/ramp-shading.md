# Ramp shading for live characters

How to light a live character so its colour stays its colour. The colour ramps themselves (three hand-picked stops per pigment) are authored with code-made-art and listed in the art bible (art-direction); this file is about using them at run time.

## Why ramps and not a multiply

The obvious way to shade is `base * lightIntensity`. A child then sees red go brown in shadow and yellow go mustard. For a game where colour is something the child chose, made or is learning, the colour must read as the same colour everywhere on the body.

A ramp has three stops: **deep** (shadow), **base**, **lite** (light). Each is hand-picked: the deep stop of a yellow is an orange, not a dark yellow; the lite stop shifts cooler and brighter. Lighting no longer changes the colour; it only chooses a place `s` in 0...1 on the ramp.

```glsl
vec3 ramp3(vec3 deep, vec3 base, vec3 lite, float s) {
    return s < 0.5 ? mix(deep, base, smoothstep(0.0, 1.0, s * 2.0)) : mix(base, lite, (s - 0.5) * 2.0);
}
```

The smoothstep on the lower half gives a little more time near base before falling to deep, which keeps bodies from looking dirty.

## Front-facing normalisation: the facing pixel is exactly base

With plain wrap lighting, the colour in the middle of a body depends on where the sun is. Move the sun and the whole character changes tone; at night it goes muddy. The fix: divide by the value a camera-facing pixel would get, so that pixel always lands on `s = 0.5`, which is base.

```glsl
float rampPlace(vec3 n, vec3 L, float w) {          // w: how far the light wraps round (0.25 glossy ... 0.8 soft)
    float wrap = clamp((dot(n, L) + w) / (1.0 + w), 0.0, 1.0);
    float face = max((L.z + w) / (1.0 + w), 0.05);   // what wrap would be for n = (0, 0, 1)
    return 0.5 * wrap * wrap / (face * face);
}
```

For `n = (0, 0, 1)`, `wrap == face`, so the result is exactly 0.5. Parts turned towards the light climb towards lite, parts turned away fall towards deep. Verified with an offscreen probe while this skill was written: a flat normal map rendered the base colour to the byte under two very different light directions. The worked example used `0.52` instead of `0.5`, a hair towards lite on purpose.

After the ramp, light may tint, gently:

```glsl
float k = max(key.r, max(key.g, key.b));
col *= mix(vec3(1.0), key / k, 0.25);          // the light's hue, not its strength
col += bounce * max(-n.y, 0.0) * (1.0 - n.z) * 0.5;   // ground colour on parts that turn down
```

## Where the normal comes from

- **Analytic** (zero reads): a dome over a round body (`n.xy = q / r`), a tube across a limb (`n.xy = d / r` from a segment distance). See `examples/RampShader.swift` (`blob`) and `examples/FaceShader.swift` (`limb`).
- **Baked normal map** (one read): rg = normal xy, a = coverage, made at build time from the body's shape (a blurred distance field gives a soft dome). Divide rg by alpha if the texture is premultiplied, decode with the right zero (`spritekit-gotchas.md` items 11 and 12).
- **Both turn with the sprite** (`spritekit-gotchas.md` item 14).

## Highlights that do not sparkle

A highlight narrower than a pixel flickers as the character moves. Widen and dim it where the normal changes faster than the pixels:

```glsl
float fw = min(fwidth(n.x) + fwidth(n.y), 1.0);
float spec = pow(max(dot(n, h), 0.0), mix(48.0, 10.0, fw)) / (1.0 + 12.0 * fw);
```

The worked example's tiny-glint term was `pow(nh, 160.0) * glint / (1.0 + 12.0 * fw)`, and its main highlight was the reflection of a soft box lamp rather than a point, which reads as paint rather than plastic. Choose the highlight shape from the art bible's material: none for felt or chalk, a broad soft box for paint or clay, a small sharp one for vinyl or enamel, a rim only for velvet.

## Detail faded by on-screen size

Any detail finer than about one screen pixel only flickers. Pass the sprite's width in screen pixels as an attribute (it changes when the sprite scales; update it then) and fade each octave in by size:

```glsl
float g = (vnoise(p * 6.0) - 0.5) * smoothstep(12.0, 40.0, px);
g += (vnoise(p * 14.0 + 7.1) - 0.5) * 0.5 * smoothstep(40.0, 110.0, px);
g += (vnoise(p * 31.0 + 3.7) - 0.5) * 0.25 * smoothstep(110.0, 260.0, px);
```

The worked example faded three octaves of brush marks the same way (`smoothstep(6, 22, px)`, `smoothstep(18, 60, px)`, `smoothstep(60, 120, px)`), and also lowered gloss on small characters. A character far away or small on a phone shows a clean body; up close the texture appears.

## Mixing two pigments without mud

When two colours blend on a body (a child mixes paint, a rainbow creature), blend the whole ramps stop by stop, not the final colours. Where two neighbours meet, push the stops up the ramp so the join is brighter rather than darker:

```glsl
float meet = 4.0 * fract(t) * (1.0 - fract(t));   // 1 at the join between two bands
deep = mix(deep, base, 0.45 * meet);
base = mix(base, lite, 0.60 * meet);
```

Without this, green next to blue meets in a dark, dirty band. Pin the result with a measured test: render a covered patch, compare its mean colour with the table's base colour, and type the expected numbers again in the test so the check does not read the numbers it checks.

## Colour spaces

Pick one space per stage and write it in a comment at the top of every shader. The worked example authored ramps in linear values, converted them to display (sRGB) values once on the CPU, and let the shaders index display values; the bake's lighting maths ran in linear light. Mixing the two silently shifts every colour.

## Style presets, not a fixed look

The same ramp material serves very different looks through a handful of uniforms: wrap, gloss, grain, rim (see `RampStyle` in `examples/RampShader.swift`). Matte clay: wide wrap, faint gloss, a little grain. Vinyl toy: narrow wrap, strong small highlight, no grain. Felt: very wide wrap, no gloss, strong fuzz grain and a bright rim. The worked example used a wet-gouache variant with bristle grooves and a soft-box reflection; that look is in the styles-used registry, so do not default to it.

## Cost

Ramp material with an analytic dome: zero texture reads, roughly 60-100 operations depending on grain octaves. With a normal map and brush detail the worked example's body ran 2 reads and 100-150 operations, affordable because characters cover a minority of the screen. A full-screen layer must stay near the sheet shader's budget (1 read, about 25-30 operations).
