# Creative director brief

One agent, judging model at medium effort, after all explorers. May write exactly one file: DESIGN.md. The scoring rubric and graft table are owned by `art-direction`; the document's anatomy by `game-design-doc`.

```text
<COMMON preamble>

You are the creative director. OPEN AND LOOK AT every image below, the engine's contact sheet and the motion strips,
at full size and at crops, before deciding. Do not decide from the pitches.
Score each look 0-10 on: first-glance beauty; charm for <age band>; clarity of <learning goal>; how well it treats
arbitrary player input; how well it carries every place; running cost. Justify every score with something visible in
a named frame. Pick one winner. Graft features (not styles) from the others only where they make it better, in a graft
table (From | What | Why). Write an honest-status paragraph: what has not run on a device, which target frames came from
code that will not ship, which numbers are budgets rather than measurements.

LOOKS: <JSON of look results, filtered for nulls>
ENGINE REPORT: <engine result>
MOTION REPORT: <motion result>
<FEEL REPORT / PLATFORM FACTS if any>

Then write <repo>/DESIGN.md (the only file you may write), following the anatomy of a design document:
Part A design: decision, scores, graft table, honest status; the first minutes second by second; the age-band rules
as named constants; the art bible (principle, ramps, palette per place and time with hex, light rig, planes, materials
with what to reuse from which prototype file and what to fix, faces); interaction outcome tables with exact constants;
each place; menus; endings; grown-ups' area; voice lines with file names; sound list with a recipe per sound;
performance budget. Mark any business or infrastructure seam with "Out of scope here; use your own skill for it."
Part B file contract: rules for everyone; the tree; shared vocabulary defined once; for each file its responsibility,
public types and signatures, and who may call whom, precise enough that several people can build different files at
once without talking; the stream table (stream, owned files, needs, owned checks) and the gates (hero gate first).
Part C: numbered acceptance checks, each a number, a test, or something visible in a named shot.
Spend the ambition on beauty and feel, not on extra menus.

Return: the winner and why, the score table, the graft table, and a summary of the file contract and stream table.
```

## If the owner can choose

Split it: step 1 scores and recommends (no DESIGN.md); show the owner the frames and the table; step 2 writes the document for the owner's pick. The look is the owner's decision when they are reachable.

## What to check in the result

- Every look has a score per axis with a frame cited.
- The stream table names an owner for every file in the tree.
- The hero gate names the shot, the target still and the pass condition.
- The reuse table gives source paths that the build will copy into the repo.
