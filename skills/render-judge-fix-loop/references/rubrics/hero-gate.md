# Hero gate

A look gate before parallel streams start tuning visuals. The engine and look streams make the game's hero moment (the thing a child will look at most closely) through the shipping pipeline; the review tool renders it at the target still's size and framing; a judge compares. Other streams may write logic but must not tune looks until the gate passes.

Why: the design phase's target still came from a prototype or an offline renderer. If the shipping pipeline cannot reach it, every later art decision is built on sand. Finding out after six streams have tuned their screens costs a rebuild.

## What the tool renders

- `close`: the hero filling the frame, posed as in the target, background as in the target (for example soft-focus scenery).
- `close_beside`: target still and shipping render side by side, same size.
- `close_detail`: the same 1:1 crop of each, around the hardest area (a crossing, a face, an edge).
- More crops if the judge asks: limbs, hands, rims, highlights.

## Brief

```
You are judging the hero gate for <game>. Target still: <file>. Art bible: <path>.
Compare the shipping render with the target side by side at full size and at 1:1 crops of: <hard parts>.
Pass only if a stranger would say the new one is as good as or better than the target, and:
<the bible's must-haves for the hero, e.g. "the input still reads as the child's own drawing", "the material reads as <material>", "clean edges", "no seam where parts meet">.
Rank problems; give for each the file and the fix. Say what is good and must be kept.
<standing judge instructions from judging-method.md>
```

## Loop

```
for round in 1...4:
    verdict = judge(hero-gate, history)
    if verdict.pass: break
    hero-fix-<round>: fix the ranked problems, keeping what is good; re-render close, close_beside, close_detail
```

Cap at four rounds; budget three. Write down in the design doc what the fix is if it fails twice (in the worked example: "more texture resolution or a better flow plane"), so round three is not a guess.

## Worked example (one game)

The hero was a child's scribble come alive. Round 1 (4.5): the creature was no longer the child's drawing (line about 1.3-1.4x too thick, loops closed into a lump); body texture too coarse for a close-up (about 10x magnification, fix: cell size halved); crossings a blurry dark band instead of a raised lip; too few, too soft grooves (target 9-12 fine ridges, shipping 4-6); gloss read as vinyl; round dots like billiard balls; faces too small; limbs stair-stepped; a muddy rainbow. Round 2 (7.5): new artefacts caused by the fixes (stair-steps in a curl, a rainbow with hard stripes, a hand like a pin, a mouth with square corners). Round 3 (8.5, pass): hairline cracks and slightly less sheen, polish only. The lesson that carries: each fix creates a new class of artefact; compare at full size and at crops every round.
