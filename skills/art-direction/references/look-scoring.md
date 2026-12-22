# Scoring looks

The director (or you, after stepping away from the frames) opens every image the look agents returned, at full size and at crops, and scores each look on six axes. Scores come from the product, verdicts come from the frames.

## The six axes (0 to 10 each, total /60)

Keep the six slots; rename each to your product.

| # | Axis | What it asks | Renamed in the worked example | Renamed for, e.g., a counting game with stars |
|---|---|---|---|---|
| 1 | First glance | Would someone stop scrolling for the main shot? Depth, light logic, focal point, no programmer-art feel | First glance | First glance |
| 2 | Charm for the age band | Would a child of this age want to touch it? Faces, softness, toy-likeness, humour | Charm for a 3-year-old | Charm for 5-7-year-olds |
| 3 | Clarity of the learning goal | Does the look make the thing being taught the easiest thing to see? | Colour clarity | Can a child count the stars at a glance |
| 4 | Robustness to arbitrary input | Does it still look good with the worst real input (wild scribbles, 30 objects, fast taps)? | Arbitrary scribbles | 40 stars, overlapping |
| 5 | Carries every place | Does it hold up in the hardest place and time (night, underwater, menus)? | Carries 3 places | Carries day sky, night sky, the chooser |
| 6 | Running cost | What does the architecture this look needs cost on the target device? Can its scenery move? | Running cost | Running cost |

Axes 3 and 4 are the ones taste-led choices forget. Axis 6 is decided by architecture: one texture read per sprite vs full-screen effects; separate sprites that can move vs a frozen plate; layers of additive glow and their overdraw. Ask `shaders-and-rendering` for the cost model when unsure.

## Score anchors

| Score | Meaning |
|---|---|
| 9-10 | Best frame of its kind you can picture for this axis; no visible fault at full size or at crops |
| 7-8 | Clearly good; one or two faults visible at crops, none at a glance |
| 5-6 | Works; a fault a parent would notice at a glance in at least one shot |
| 3-4 | A fault that undermines the axis in several shots |
| 0-2 | Fails the axis |

A score without an observation is not a score. Each cell gets one line naming the shot and what is visible.

## Verdict format

```markdown
### <Look name>: <total>/60
- First glance (8): `main_tablet` - three depth planes read at once, warm key from upper left, focal point on the characters; sky banding visible at a crop of the top third.
- Learning goal (6): `night_phone` - the blue and green characters are mottled by granulation and lose saturation against the dark sky.
- Arbitrary input (6): `main_tablet` - every scribble becomes a similar fat knot; the zigzag is no longer recognisable.
- ...
Weaknesses reported by the look agent: <copy, then say which you confirmed in the frames>
```

Verify the agent's own weaknesses in the frames; agents both over- and under-report.

## Picking (guidance)

These tie-break rules are guidance distilled from one exploration, not a proven formula.

- Highest total wins unless the learning-goal axis of the winner is below 7; then the look that teaches better wins and the reason is written down. A pretty look that hides the lesson is the wrong look for a kids' game.
- On a tie within 2 points, pick the one with the higher robustness and cost scores: those are the hardest to fix later; charm can be grafted.
- When the owner is available, the pick is theirs: show the main shot of each look side by side, the table and the recommendation.

## Worked score table (worked example: Scribble Friends)

| Look | First glance | Charm for a 3-year-old | Colour clarity | Arbitrary scribbles | Carries 3 places | Running cost | Total /60 |
|---|---|---|---|---|---|---|---|
| Pop-up picture book | 9 | 8 | 10 | 9 | 9 | 8 | **53** |
| Clay and jelly | 8 | 10 | 8 | 6 | 7 | 6 | 45 |
| Living watercolour | 8 | 7 | 6 | 7 | 7 | 6 | 41 |

Reasons written by the director, from the frames (shortened):
- The lesson was colour, and the paper look made the world pale and matte so the characters and the paint tubs were the only saturated objects; red read as red in all three places, including night. Watercolour granulation mottled the blue and green bodies and lost saturation at night; clay's mixing frame went marbled and muddy.
- Paper kept the child's line: brush grooves followed the finger and a later stroke lay over an earlier one. Clay rolled every scribble into a similar knot.
- One limb idea (a pleat) served all three places and was cheap to animate.
- Paper scenery was separate sprites that could move; clay scenery was a frozen path-traced plate per aspect ratio.
- Cost: one texture read per scenery sheet, two per character, no full-screen runtime effects.

Notice that clay had the highest charm score and still lost by 8 points: axes 3, 4 and 6 decided it.

## Graft table

Graft features, not styles. One row per feature; each must make the winner better at a named axis.

| From | What | Why (which axis, which shot) |
|---|---|---|
| | | |

Worked example rows (worked example: Scribble Friends):

| From | What | Why |
|---|---|---|
| Clay | Eyelids, blink, a single tooth, sleeping moon face, bigger eye highlight | Charm: the paper faces were too alike |
| Watercolour | Wet front for mixing (new colour bleeds from the touch point); characters relit per place (caustics, lantern glow) | Learning goal and carries places |
| Engine prototype | The whole input-to-character pipeline | Robustness: tested on 312 generated scribbles |
| Motion prototype | Every timeline | Already tuned over several rounds |

Engine and motion prototypes are not looks but are mined the same way; see `multi-agent-game-build`.

## Honest status paragraph

End the decision with what is not proven. Template:

> Honest status: <what has not run on a real device>. <Which numbers are budgets, not measurements>. <Which target frames came from code that will not ship, e.g. an offline solver or a path tracer>. The shipped pipeline must earn this look at <gate name>. There is no frame yet of <moments not rendered>.

In the worked example this paragraph named that the hero characters in the target stills came from an offline solver that would not ship; the hero gate that followed scored the real pipeline 4.5, then 7.5, then 8.5 out of 10 (pass) over three rounds. Without the paragraph nobody would have looked.
