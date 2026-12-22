# Bake vs live: where the line sits

The single most important rendering decision in a 2D kids' game is what is computed once, at build time, and what is computed every frame. Get it right and a mid-range tablet runs a lush scene at 60 fps; get it wrong and you either ship a flat look or a hot device.

## The rule

**Bake everything that does not react. Shade live only what reacts to the player, to time, or to a change of place.**

"Reacts" means: changes colour, shape or light during play because of something the player did, because time passes, or because the light of the place changes. Everything else is a picture, and a picture is cheapest as a texture.

## The decision table

Use this table for every visual element in the design doc. One row per element; the owner of the row is the skill named on the right.

| Element | Baked (code-made-art) | Live (this skill) | Note |
|---|---|---|---|
| Shadows between layers that never move against each other | yes | no | Bake them into the sheet. |
| Ambient occlusion, paper fibre, brush grain, cloth weave, any surface texture of scenery | yes | no | Expensive, pretty, static. |
| Glow of lamps that do not switch | yes | no | |
| Shadow a whole plane throws on the plane behind (when planes move for parallax) | separate soft sprite, baked | positioned live | A shadow baked into a moving sheet is left behind when the sheet moves. |
| Time of day (morning, dusk, night) on scenery | no | per-layer tint, colours chosen by eye | See below. |
| A moving light (window beam, lantern sweep), vignette, water caustics | no | yes, cheap: about 1 texture read and 25-30 operations per pixel | |
| Characters that change colour, shape or expression in play | no | yes, the expensive shaders: 100-150 operations are affordable because characters cover a minority of the screen | |
| Moving props (sun, sails, a balloon, fish, clouds) | baked art | own sprite with own pivot and own small shadow sprite | Never a region of a bigger sheet. |
| Depth of field, "hush" focus when an overlay opens | pre-blurred quarter-size twin, baked | cross-fade live | Never blur at run time. |

## Time of day: a per-layer tint chosen by eye

Do not multiply the whole frame by one night colour. One factor has to suit every material on a layer, so a global multiply turns night into mud: warm greens go olive, creams go grey, reds go brown.

Instead:

1. The art bible lists, per place and per time of day, a tint for each layer (far sky, hills, ground, near props). Each is chosen by looking at that layer at night, near the palette's own night values (art-direction owns the palette tables).
2. The sheet shader takes the tint as a per-sprite attribute: rgb multiplied onto the sheet, plus a fourth value for how much of its own saturation the sheet keeps (0 = grey, 1 = full colour). Pulling saturation down is what makes distance and night read; a darker multiply alone does not.
3. A light uniform (warm inside the beam, cool outside) and an optional glow colour do the rest.
4. A new time of day is a new composition, not a recolour. If night needs an off-centre moon and dark corners, that is new art and new tints, not a darker meadow. (Owned by art-direction; this skill only makes sure the shader can express it.)

The worked example's sheet shader, condensed (Scribble Friends, a worked example; numbers are that game's):

```glsl
vec2 s = a_rect.xy + v_tex_coord * a_rect.zw;      // where this cropped sprite sits in the stage, 0..1
vec2 d = s * u_stage + u_beamshift * a_z - u_beam.xy * u_stage;   // deeper layers catch the beam later: parallax of light
vec3 light = mix(u_cool, u_warm, clamp(beam * 0.75 + pool * 0.45, 0.0, 1.0));
c.rgb = mix(vec3(dot(c.rgb, vec3(0.30, 0.59, 0.11))), c.rgb, a_tint.a);   // how much colour the layer keeps
vec3 col = c.rgb * a_tint.rgb * light;
gl_FragColor = vec4(min(col, vec3(c.a)), c.a) * v_color_mix.a;           // stay premultiplied
```

Two details worth copying:

- **`a_rect`**: sheets are cropped to their ink box (to save overdraw), so `v_tex_coord` is local to the crop. Passing where the crop sits in the stage lets a beam or vignette line up across every sheet as if they were one picture.
- **`a_z`**: depth per layer, so a moving light reaches far layers a little later than near ones. Light gets parallax for free.

## Light is data, shared by bake and live

The baked scenery and the live characters must be lit by the same numbers or the characters look pasted on. Keep one light rig per place (direction towards the light, key colour times strength, sky fill, ground bounce, rim, gloss) as a plain struct. The bake tool reads it; the live shaders get it as uniforms. A transition between places interpolates the struct and sets the uniforms every frame; every character relights for free.

## Things that move are their own sprites

If anything in a sheet moves, it is not in the sheet. In the worked example's prototype, 17 full-stage sheets each carried their own baked shadows; when a sheet moved, its shadow stayed behind on the sheet below, and every sheet cost a whole screen of overdraw. The fix: merge static sheets per plane, cut moving props out as small sprites with a pivot in the bake manifest, and give each its own small shadow sprite.

## How to apply it to a new look

The line sits in the same place whatever the style. A felt-and-stitch game bakes the fuzz and stitches and shades only the creature's pile live; a neon light-line game bakes the dark layers and draws the glowing lines live with additive blending (bloom as a pre-blurred twin, not a run-time blur); a chalk-on-slate game bakes the slate and dust and shades the chalk strokes a child draws. Write the decision table for your game in the design doc before writing any shader.
