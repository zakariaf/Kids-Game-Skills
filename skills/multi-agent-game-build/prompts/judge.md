# Judge brief (hero gate, review gate, polish rounds)

Parallel, read-only, judging model at medium effort, one agent per lens per round. Severities, rubrics and how to look are owned by `render-judge-fix-loop`; this file is the wrapper a script sends.

## Wrapper

```text
<COMMON preamble>

YOU ARE A REVIEWER, round <n>. Do NOT edit project files; scratch only in <scratch>/judge-<lens>-<n>/.
<LENS TEXT>
Severity: blocker = crash, stuck player, lost work, or a broken picture at a named moment; visible = a parent or a
designer would notice it; polish = only an expert would. pass = true only if there is no blocker and no visible problem.
Verify each claim before you report it (render it, measure it, or read the code path); do not invent work.
Read first: render-judge-fix-loop/references/judging-method.md and references/rubrics/<lens>.md; score from the
anchors in verdict-and-severity.md. Set judge = <lens> and round = <n>.
For each problem give: severity, what, evidence (picture path, frame number, file:line, measurement), fix (exact
numbers where you can), file.
For every earlier problem: list it in fixed_since_last with evidence, or repeat it with earlier = its quoted what
text. Propose a numbered check per confirmed finding in new_checks.
Earlier verdicts (so you can check what was really fixed): <history, truncated>
Newest state: <join or repair report, truncated to ~14000 characters>
```
Schema: `render-judge-fix-loop/templates/verdict.schema.json` (owner).

## Lens texts (short forms; full rubrics in `render-judge-fix-loop`)

**Hero gate.** "Render or find fresh frames of <hero shot> through the shipping pipeline. Put it beside <target still> and look at both at full size and at crops of <the details that matter: crossings, grooves, limbs, face, edge>. Also look at <variants: other colours, other places, smallest and largest inputs>. Pass only if a stranger would say the new one is as good as or better than the target."

**Art.** "Look at every moment at all canonical sizes in the newest frames, films and real-app screenshots, next to the target stills. Was each earlier art problem really fixed? Look for new damage. Zoom in: seams, haloes, cut-offs, misaligned shadows, overlapping subjects, empty areas, unreadable faces. Does every moment belong to the same world?"

**Child.** "You are an expert in play for <age band>, and you are the child. Render your own films (review tool sequence mode, own scratch path), including the shortest screen, follow the event log, read the touch code paths. Were the earlier child problems fixed? Does any touch still do nothing? Is it delightful in the first minute, the tenth and tomorrow? Is the lesson clear without words?"

**Motion.** "Extract consecutive frames (30 fps or more; render denser films where needed) for <list of moments>. Inspect them as contact sheets and measure per-frame position and scale of the moving parts. Find jumps, pops, sudden cuts, sliding feet, linear robotic moves, missing anticipation or follow-through, two things fighting for attention, timing too fast for a small child to follow. Suggest exact numbers."

**Engineer.** "Review everything changed since the last review: are the fixes correct at the root? Hunt for new crashes, main-thread stalls, leaks, lost data, concurrency errors, broken accessibility, debug code in release builds. Re-run your own fuzz harness (<path from the last round>) on the new code with <edge sizes, e.g. collections of 0, 1, 9 and 40 items>. Report only real problems with file:line."

**Sound** (when used). Measurement first (peaks, clicks, loop seams, loudness, spectrum), then an audio-capable listener if available; say plainly that no person has listened (`sound-music-and-voice`).

## Notes

- Judges see only what they open: pass paths to frames, films and screenshots, not descriptions.
- Judges look at real-app screenshots as well as offscreen renders; the two can differ.
- Give judges the history of earlier verdicts so they check fixes, not rediscover the same list.
- A judge that finds nothing wrong at visible level passes, even with a long polish list. That is how the loop ends.
- Business or platform-policy review (store rules, purchase flows, privacy texts) is out of scope here; use your own skill for it.
