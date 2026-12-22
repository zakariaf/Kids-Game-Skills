# Repair builder brief

One agent between judge rounds, strong builder at high effort. Gets every open problem from every judge in one prompt. Owns the whole tree for its round. Also used as the hero-fix builder inside the hero gate loop (then it owns only the hero's files).

```text
<COMMON preamble>

YOUR STREAM: repair-<n>
You own the whole tree <except out-of-scope folders>. The judges found (each with from, severity, what, evidence, fix,
file): <all open problems, truncated to ~40000 characters>
Fix every blocker and visible problem at the root, then the polish items that are cheap and safe.
If a finding is wrong, say why with evidence instead of changing code.
Keep what is good: <the judges' 'good' lists, so fixes do not undo them>.
Then: run all tests; build (and a release build) with zero warnings; re-render every affected shot and film at all
canonical sizes into <scratch>/repair-<n>/frames and films and open them; run unit and UI tests in a private simulator
set on one phone and one tablet <runtime per owner decisions>, screenshots into <scratch>/repair-<n>/sim; delete the set.
In 'images' list where the newest picture of every named moment is.
Report per finding: fixed (what changed, evidence), not fixed (why), or rejected (evidence).
```

## Hero-fix variant

```text
YOUR STREAM: hero-fix-<n>
Fix the art director's findings for <hero unit>. You now own <hero files>. Renderer: <scratch>/<look stream>.
Findings, ranked: <verdict.problems>. Keep what is good: <verdict.good>.
Render again and compare with <target still> with your own eyes, several iterations. Keep <the engine tests> passing.
```

## Why one repair builder, not many

Judge findings in later rounds are scattered across the tree and often interact (a visual fix that breaks an overdraw limit; a seating change that breaks a test). One owner sees them together and avoids two fixes fighting. Parallel fix streams are for the first polish pass, when the findings are many and separable.

## What to expect

Every repair in the worked example fixed most of its list and introduced at least one new regression the next round found (a landing animation added in one repair made every creature jump in a journey). That is normal; the round cap and severities are what end the loop. A finding that keeps returning across rounds usually has a structural cause that conflicts with the visual fix (in the worked example, two full stages could not both be drawn within the overdraw limit); solve the structure, not the symptom.
