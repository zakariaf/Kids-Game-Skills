# Characters and faces from parameters

Characters are not drawn one by one. A seed and a few parameters produce a body plan, a face from a small vocabulary with rare variation, and a pose struct that animation writes into. Many different creatures then come out of one function, all in the game's look, all legible.

Proven in the worked example, where creatures grew from a child's scribble: every body was different, and every face still read as a face. The same method fits designed characters, crowds, or creatures the player assembles.

## Body plan

```swift
struct Limb { enum Kind { case leg, arm, fin, tail, antenna }
    var kind: Kind; var root: SIMD2<Float>      // joint, always inside the body
    var angle: Float; var length: Float; var width: Float
    var side: Float                              // -1 left, +1 right, 0 middle
    var phase: Float }                           // walk or swim cycle offset 0...1
struct BodyPlan { var outline: CGPath; var limbs: [Limb]; var pivot: SIMD2<Float>; var heading: Float }
```

- The outline is a clean primitive (blob, egg, bean, a player's stroke) seeded by the character's name or id, then passed through the game's style filter and material like any prop.
- Limbs are chosen per place or context (legs on land, fins in water) from the same body, so one character works everywhere.
- Record the reach (everything the body covers with limbs at full swing) so layout and placement never clip it.

## Face vocabulary

A face is a few parts placed by rules, chosen from a short list with weighted rarity:

| Choice | Worked example distribution |
|---|---|
| Eye count | two (default, about 85 %); one large eye 12 %; three smaller eyes 2.5 % (about 1 in 40) |
| Eye size | base x random 0.94...1.06; at least as wide as the body's line; much bigger on a round body |
| Tooth | shown on 35 % of mouths |
| Eye spacing | try wide-set first (spreads 1.3, 1.2, 1.1 x), keep the widest that fits on the body |
| Mouth | close under the eyes; a small set of shapes (smile, open with one tooth, tiny, wide, "ooh", sleeping line) |

```swift
struct FaceWish {
    let kind: Float, size: Float, tooth: Bool
    init(_ rng: inout RNG) { kind = Float(rng.f()); size = Float(rng.f(0.94, 1.06)); tooth = rng.chance(0.35) }
    var eyeCount: Int { kind < 0.12 ? 1 : kind < 0.145 ? 3 : 2 }   // rare variation, seeded
}
```

Placement rules that kept faces legible in the worked example:

1. **Every eye and the mouth lie fully on the body.** Check coverage with the body's distance field or mask; if a feature does not fit, shrink it, do not let it hang off the edge.
2. **Eyes shrink together.** A character may be odd, never lopsided.
3. **Wide-set eyes read younger and sweeter**; prefer them when the body allows. Big eyes on small bodies.
4. **Thin bodies get just enough body behind the face** (a local bulge) to carry it, rather than a face too small to read.
5. **The face sits on the clearest, deepest part of the body**, not at the geometric centre.

Parts of an eye (worked example): eye white with a little shading, pupil, an iris ring in the body's shadow colour, two highlights, lids in the body's base colour, a 2 px socket shadow, cheeks blushed at 22 %. Translate each part into your look: a felt eye is a white felt disc with a stitched pupil; a pixel eye is a 3 x 3 block with one highlight cell; a linocut eye is carved paper with a printed pupil.

Lesson from the worked example: its first faces were too alike from creature to creature. The fix was to borrow face ideas from another explored look (the clay prototype) and widen the vocabulary. Review faces as a group, side by side, not one at a time.

## Pose struct

Animation never swaps sprites for expressions. It writes a handful of floats; drawing reads them.

```swift
struct Pose {
    var offset = SIMD2<Float>(0, 0), rotation: Float = 0
    var squash = SIMD2<Float>(1, 1)     // about the pivot, keeps volume
    var bend: Float = 0                 // sideways lean that grows with height
    var facing: Float = 1               // -1...1, passes through thin while turning
    var limbs: [(swing: Float, stretch: Float)] = []
    var look = SIMD2<Float>(0, 0)       // where the pupils point, -1...1
    var lids = SIMD2<Float>(0, 0)       // 0 open ... 1 closed, per eye
    var pupil: Float = 1, joy: Float = 0, eyes: Float = 1
    var mouth: Float = 0, smile: Float = 1
}
```

- Body deformation is a pure function of the pose (`deform(point)`), used both to warp the body and to move eyes and limbs, so the face stays glued on.
- Expression is lids, pupil size, joy (lower lids push up), mouth open and smile. Four to eight floats cover every emotion a young child needs to read.
- Who writes the pose, blink timing (the worked example: every 3 to 6 s, 110 ms), breathing, acts over idle: `motion-and-character-life`.

## Baked parts or live drawing

- **Baked parts** (designed characters, crowds): bake the body, eye white, pupil, lids and mouth shapes as separate small sprites through the normal pipeline, with pivots in the manifest. The pose moves and scales them.
- **Live analytic drawing** (bodies that change shape or colour in play, or come from player input): eyes, mouths and limbs as signed-distance maths in a fragment shader with a per-sprite attribute carrying the expression; zero texture reads. That is how the worked example drew faces and limbs; how to write it is in `shaders-and-rendering`.

Either way the vocabulary, placement rules and pose struct above are the same.

## Done when

- [ ] 30 or more seeded characters rendered on one contact sheet; every face reads at the smallest on-screen size.
- [ ] Rare variants appear at the intended rates over a few hundred seeds (count them).
- [ ] No feature hangs off a body; no lopsided eyes.
- [ ] The same character renders identically from the same seed.
- [ ] Faces judged as a group for sameness, not one by one.
