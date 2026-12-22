# Verdicts, severities and rounds

## 1. The verdict

Every judge returns one object (schema: `templates/verdict.schema.json`):

| Field | Meaning |
|---|---|
| `judge` | Lens: `art`, `child`, `motion`, `engineer`, `hero-gate`, `sound` |
| `round` | Round number, 1-based |
| `pass` | `true` only if no problem has severity `blocker` or `visible` |
| `score` | 0-10, read against the anchor table below; for the trajectory, not the gate |
| `problems[]` | `severity`, `what`, `evidence`, `fix`, `file` (and optional `moment`, `size`, `earlier` = the quoted `what` text of the earlier problem it repeats or reopens; problems carry no id, the `what` text is the key) |
| `fixed_since_last[]` | Earlier problems confirmed fixed, with evidence |
| `good[]` | What works and must be kept |
| `not_checked[]` | What was not looked at, and why |
| `new_checks[]` | Proposed numbered acceptance checks (section 5) |

The schema in `templates/verdict.schema.json` is the only owner of these fields. Workflow scripts and other skills copy it field for field and name this file; change it here first.

**Score anchors.** Give the score from the severities you found, so that two judges and two rounds can be compared:

| Score | Meaning |
|---|---|
| 9-10 | No blocker and no visible problem; polish only |
| 8-8.9 | One or two visible problems, no blocker |
| 6-7.9 | Several visible problems, or one that touches the core moment |
| 4-5.9 | A blocker, or the core moment does not read |
| below 4 | Broken: crashes, blank or missing pictures, nothing to judge |

For the hero gate the same anchors apply: a pass (a stranger rates it level with or better than the target, no visible problem) scores 9 or more; 8-8.9 means nearly level, with one or two visible differences left. The worked example's scores in section 4 were given before these anchors existed; read them as a shape, not as calibrated numbers.

The pass rule is in the data, not the judge's mood: a workflow computes `pass` again from the severities and ignores a `true` with a visible problem in it.

## 2. Severities

| Severity | Definition | Examples (worked example) | Must be fixed this round |
|---|---|---|---|
| `blocker` | Crash, hang, a stuck child, a child's creation lost, a broken picture at a named moment | a trap when a creature is asked onto the stage twice before its body has grown; music silent for good after the system stopped the audio engine; blank page for 1.4 s after rotation | Yes |
| `visible` | A parent or a designer would notice | a ground shadow smeared over the colour lesson; creatures piled behind the tools on the short screen while the stage is empty; a touch that does nothing right after a journey; feet sliding | Yes |
| `polish` | Only an expert would notice | hairline cracks at notches; hands a little lumpy; slightly less sheen than the target | Only if cheap and safe |

Store or platform-policy rejection risk is out of scope here; use your own skill for it.

## 3. The round loop

```js
let history = []
for (let round = 1; round <= CAP; round++) {
  const verdicts = await parallel(lenses.map(l => () => judge(l, round, history)))   // read-only judges
  history.push(verdicts)
  log(`round ${round}: ` + verdicts.map(v => `${v.judge} ${v.score} ${v.pass ? 'pass' : 'fail'}`).join(', '))
  const must = verdicts.flatMap(v => v.problems.filter(p => p.severity !== 'polish'))
  if (verdicts.length === lenses.length && must.length === 0) break                 // all returned, none must-fix
  if (round === CAP) break
  await repair(round, verdicts)                                                       // one builder, all open problems
  await rerender()                                                                    // named shots, films, real-app screenshots
}
return { history, open: history.at(-1).flatMap(v => v.problems) }                     // returned, not hidden
```

- **Break only when every judge returned.** A judge that timed out is not a pass.
- **Caps**: hero gate up to four rounds (budget three); polish three; a later finish pass two. Do not raise a cap to make a score pass; report the trajectory instead.
- **One repair builder per round**, given every open problem from every judge, so fixes do not collide. Its brief: "Fix every blocker and visible problem at the root, then polish items that are cheap and safe. Keep what the judges call good. If a finding is wrong, say why with evidence instead of changing code. Re-render the named shots you touched and list them."
- **Judges get the history.** Each says whether earlier problems are really fixed, and looks for new damage near each fix.
- **Each repair creates new artefacts.** In the worked example, a landing animation added in one repair caused a one-frame jump of every creature in one journey direction, found by the motion judge a round later; a placement change broke a test. Budget for it.
- **A finding that keeps coming back** (round after round, under different names) has a structural cause in conflict with the visual fix. Stop patching symptoms; look for the constraint. In the worked example a shadow smear, a blank page after rotation and crowding returned until the old stage was snapshotted to one texture and cross-faded, instead of keeping two full stages drawn (which broke the overdraw limit).

## 4. Score trajectories (worked example, scores out of 10)

| Gate | Round 1 | Round 2 | Round 3 |
|---|---|---|---|
| Hero gate | 4.5 fail | 7.5 fail | 8.5 pass |
| After integration | art 8 fail, child 8 pass, engineer 7 fail | | |
| Polish | art 8.8, child 8.5, motion 7, engineer 7.5 (all fail) | child 9 pass, art 8.5, motion 8, engineer 8.5 pass | art 8.4, motion 7, child 8.5 pass, engineer 8 |
| Finish | art 8, motion 8.4, engineer 9 pass | | |

What to take from it:
- Scores stall around 8-9 for art and 7-8.5 for motion. Not every judge will pass; the cap and the returned list are the honest end.
- The judge that was added late (motion, "nobody has judged movement yet") was the strictest judge; it never passed (7, 8, 7, then 8.4 in the finish pass); the loop ended at the round cap and its remaining visible problems were returned. Add the motion judge from the first polish round.
- A score can drop after a repair; that is the new-artefact effect, not a bad judge.

## 5. Findings become checks

After each round, every confirmed finding (fixed or open) becomes a numbered acceptance check in the design doc (`game-design-doc` owns the format):
- a number on a named shot ("C-n: mean colour of the result within 6 % of the palette on frame 5 of `mix_strip`"),
- a test ("a creature asked onto the stage twice before its body grew does not trap"),
- or a named shot with its visible contents listed ("`book` at phone landscape: both pages filled, no creature cut by the cover").

Group new checks under a heading for where they came from ("added after the child review"). Fixed findings without a check came back in the worked example.

## 6. The final report of a review

- Rounds run, cap, score per judge per round.
- Pass or not, per judge.
- Every open problem with severity, evidence and suggested fix.
- New numbered checks added.
- What no judge checked (for example: nothing ran on a real device; no person has listened to the sound; no child has played it).
