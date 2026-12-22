# Stream brief (build streams and polish fix streams)

One agent per stream, strong builder (high effort; medium for narrow, well-specified streams). Every stream prompt = COMMON preamble + this block + the skeleton report (build) or the review findings it owns (polish).

## Build stream

```text
<COMMON preamble>

YOUR STREAM: <name> (stream <n> of the stream table in DESIGN.md)
OWNED FILES: <exact list, or named parts of shared files: "GameScene.swift except warmUp() and size-change handling">
NEEDS FROM OTHERS: <what arrives while you work and the stand-in to use until then, e.g. "art sheets fill
<repo>/Resources/Art during your work; use ArtStore.blank() until they appear">
ORDER: <optional. "Do change X FIRST and quickly, because stream Y waits for it; then write the file
<scratch>/<name>/READY_X." or "Start with A and B; <scratch>/<other>/READY_X appears when its data is real.">
TASK: <what to build, by section of DESIGN.md>
OWN CHECKS: <acceptance check numbers this stream must make pass>
LOOK: <for visual streams> Write your own small offscreen renderer in <scratch>/<name>/ to iterate. Render <named
shots at named sizes>, open every one, and iterate at least <n> times until <the pass condition in words>.
Save finals in <scratch>/<name>/out/.
<Known pitfalls of the engine that apply, e.g. "a shader that fails to compile silently draws plain white">

The skeleton is in place. Its author reported:
<skeleton report, truncated to ~9000 characters>
```

## Polish fix stream

```text
<COMMON preamble, with the "task wins, then correct DESIGN.md" sentence>

YOUR STREAM: <name>
FILES: <exact list and named parts>. <Other streams own: ...>
The full review reports are in <path> (JSON); read the entries that concern you; extract them with jq or a small
script, the file is large.
1. <MOST IMPORTANT finding in capitals>: <what is wrong, where it shows (picture path), the result you want, and the
   test or picture that proves it>.
2. ...
Prove every fix with a test or a picture and list the evidence per finding.
```
Schema: the fix report in `templates/report.schema.json` (`summary, fixed, not_fixed, checks, images`).

## Writing good stream tasks

- **Name the result, not the code.** "Friends never overlap by more than a sliver when room exists; add a test that seats 1 to 6 friends at all four sizes after birth, journey and rotation" beats "improve the seating algorithm".
- **Give the proof.** Each item says which test or which picture shows it is fixed.
- **Rank.** Put the most important item first and say so; an agent that runs out of time drops the tail.
- **Cap the work.** A stream should fit about an hour. Split a hard root-cause problem (in the worked example: a blank page after rotation, which took 2.5 hours) into its own stream so it does not hold back easy items.
- **Give numbers where the judge gave numbers** ("lock the dance to the music: 110 bpm = 1.8333 Hz").
- **Name the regression risk.** "Keep the measured colour checks passing", "keep the engine tests passing", "stop if it does not clearly get better: compare before and after side by side at the same scale".
- **Leave seams, not features, for out-of-scope work.** If a screen will later host a purchase or a sign-in, the stream builds the seam DESIGN.md names; the feature itself is out of scope here and goes to its own stage with your own skill.
