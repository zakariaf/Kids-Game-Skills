---
name: render-judge-fix-loop
description: "Reviews a game by rendering it: offscreen named shots at device sizes, contact-sheet strips, films with event logs, numeric checks, judge rubrics for art, child, motion, engineering and sound, severities, round caps. Use when reviewing looks, motion or feel. Not for a build (multi-agent-game-build)."
license: MIT
---

# Render, judge, fix

Tests prove what someone thought to write down; pictures show what is actually there. Render the real game offscreen on your own clock, at the sizes of real devices, as named shots, strips and films with numbers beside them; let read-only judges open every image and verify every claim; fix at the root, re-render, and stop at a round cap with the leftovers written down.

**Scope boundary.** This skill owns the review harness (a tool that renders the real scene offscreen, named shots, strips, films with event logs, isolated-layer measurement, `checks.txt` and `timing.txt`), the judging method, the verdict schema and severities, the six rubrics (art, child, motion, engineer, hero gate, sound), round caps and the rule that each finding becomes a numbered check. What the rules being judged say lives elsewhere: the look and its measurable rules in `art-direction`, child rules and the calm policy in `child-game-concept`, motion craft and lints in `motion-and-character-life`, the listener protocol and loudness targets in `sound-music-and-voice`, frame budgets and simulated-time tests in `game-engine-architecture`, shader probes and overdraw in `shaders-and-rendering`, the acceptance-check list format in `game-design-doc`. Orchestrating builders, streams and judges as a workflow is `multi-agent-game-build`. Store screenshots, store or platform-policy review, purchase flows, sign-in screens and analytics are out of scope here; use your own skill for it. Variety: judges measure a game against its own art bible and its own target stills, never against another game's look. The Scribble Friends material below is a worked example; a judge who asks your game to look more like it is wrong.

## Rules that must hold

1. **Render the real scene, not a mock.** The review tool is a separate, never-shipped program that links the game's own modules, builds the real scene with real art and drives it through the same renderer and settings the app uses (for SpriteKit: `SKRenderer`, `ignoresSiblingOrder` as in the app, the scene's background as the clear colour).
   Why: a mock drifts from the game in a week, and a judge then approves pictures nobody will ever see. Mismatched renderer settings alone change z-order.

2. **The tool owns the clock.** Every frame is `update(atTime: t)` with `t` advanced by exactly 1/60 s per step; background work (decoding, body growth) gets real time through a short run-loop pump per step (`pace`). Waiting for an event has a time limit and prints "waited N s for X, it did not come".
   Why: the same command gives the same frames, so a fix can be compared with the frame it fixed; a missing event becomes a visible failure, not a hang.

3. **Every scene shot at every canonical device size.** Pick the real pixel sizes, scales and safe areas of the devices you support (for a tablet and phone game: tablet landscape and portrait, phone portrait and landscape, plus the smallest phone if layout is tight) and render each scene shot at all of them.
   Why: in the worked example most bugs appeared on the short phone landscape screen and after rotation; a review at one size passes a broken game.

4. **Every picture has a name and is cheap to ask for.** `tool <shot ...|checks|all|sequence:<film>> <out> [--size s] [--fps n] [--art folder]`. Shot names match the design doc, so "does frame 5 of `birth_strip` show X" is a yes/no question. A fixer re-runs only the named shot.
   Why: a judge cannot ask for "a picture of the bit after the pop"; names make findings checkable and repairs cheap to verify.

5. **Strips are anchored on recorded events, not on guesses.** Do the input, find `t0` from the event log (the cue the moment emits), then shoot at the design doc's beat times after `t0`. Save a cropped strip and a `_whole` strip, each frame labelled with its time and beat.
   Why: start times move with decoding and load; a strip sampled from a wall-clock guess shows the wrong beats and starts arguments about timing that does not exist.

6. **Measure what can be measured, on isolated layers.** Render only the nodes under test on a transparent background (`shoot(only:)`) and take mean colour, saturation, WCAG contrast, centroid or edge distance from those pixels. Each numbered check writes one line to `checks.txt` (`pass|FAIL  C-<n> <size>  <what was measured> (limit ...)`); the checked constants are typed again in the tool, never read from the code under test.
   Why: "colour within 6 %" and "contrast at least 2.0" survive a tired judge; a check that reads its own constants passes whatever they are.

7. **Timing numbers carry loud warnings, and failure has an exit code.** `timing.txt` holds GPU ms, overdraw and decode time per shot and size, with a banner that desktop numbers are a lower bound only, and tags such as `NO ART, numbers mean nothing` and `OVER <limit>`. Any failed shot or check makes the tool exit non-zero (2 in the worked example).
   Why: an unread warning in a log is no warning; a zero exit code on a failed check lets a workflow carry on as if it passed.

8. **Motion is judged from films and dense strips, never from stills.** Films are scripted play rendered to MP4 (and per-frame PNGs) with every touching finger drawn as a ring, plus an `events.txt` of every sound, voice, haptic and scene event with its film time. Judges extract consecutive frames and measure.
   Why: pops, slides and dead starts live between stills; the event log lets sound timing be judged without rendering audio.

9. **Compare with the real app as well.** At each review gate, also take screenshots of the running app on a phone and a tablet size in both orientations, and lay them beside the tool's shots of the same moments.
   Why: in the worked example the tool drew a grown-ups' card with a different rim than the app; only a side-by-side caught it. The tool can differ from the game.

10. **Judges are read-only, open every image and verify before reporting.** A judge never edits project files, works in its own scratch folder, opens every image it cites, compares with the target side by side at full size and at crops, re-checks each claim (in code, pixels or a fresh render) and lists what it did not check.
    Why: an unverified finding sends a repair builder to break working code; a judge that edits blurs who changed what.

11. **Severity decides what must be fixed.** `blocker` = crash, hang, a stuck child, a child's creation lost, a broken picture at a named moment; `visible` = a parent or a designer would notice; `polish` = only an expert would. A round passes when there is no blocker and no visible problem (`references/verdict-and-severity.md`).
    Why: without severities the loop never ends; with them, polish is "cheap and safe, or leave it".

12. **Round caps; leftovers are returned, not hidden.** Hero gate: up to four rounds, budget three. Polish: three rounds; a finish pass: two. Between rounds one repair builder gets all open problems and the history of earlier verdicts; the loop logs each judge's score per round.
    Why: every repair in the worked example created a new class of artefact that a later judge found; an uncapped loop chases its own tail, and a capped one that hides what is left lies.

13. **Each finding becomes a numbered acceptance check.** A test, a number on a named shot, or a named shot with its visible contents listed, added to the design doc's check list (format owned by `game-design-doc`).
    Why: a finding fixed without a check comes back two repairs later; the worked example's list grew whole sections ("small hands", "look and shaders") from judge findings.

## Workflow

1. **Build the review tool once, early** (`references/review-harness.md`). Start from `examples/Studio.swift` (offscreen renderer with exact time, GPU ms, isolated layers), `examples/Session.swift` (the real scene on the tool's clock, driven through the public input API, with an event log), `examples/Film.swift` (MP4 through `ffmpeg`, drawn fingers, `events.txt`) and `examples/Measure.swift` (pixel measures, `checks.txt`, `timing.txt`). It is a review-tool stream of its own in a multi-agent build.
2. **Name the shots from the design doc** (`references/shots-and-strips.md`): a hero close-up beside its target still, the opening at named ms, each place or scene, a strip per big moment and its calm twin, a rotation strip (cold and warm), a layout overlay with hit areas, a crowd of imitated inputs, the icon. Anchor every strip on an event.
3. **Write the numeric checks** the art bible and child rules make measurable (the bible's focus hierarchy, contrast in the hardest place, colour fidelity, calm centre stillness, overdraw), each with a number and a limit.
4. **Run the hero gate** before other streams tune looks (`references/rubrics/hero-gate.md`): shipping-pipeline close-up beside the target still, full size and crops; loop judge, repair, judge.
5. **At each review gate, render everything and take real-app screenshots.** `tool all <out>` plus every film. Make contact sheets with `scripts/contact_sheet.swift`; pull frames from films at chosen times with `scripts/film_strip.sh`; spot-measure any region with `scripts/measure_image.swift`.
6. **Brief the judges** (`references/judging-method.md`, `references/rubrics/*.md`): art, child, motion, engineer in parallel; sound when audio changed. Each returns a verdict matching `templates/verdict.schema.json`. Read `references/what-tests-miss.md` first so the obvious-but-untested classes are looked for.
7. **Repair between rounds**: one builder fixes every blocker and visible problem at the root, then cheap and safe polish; a wrong finding is answered with evidence, not code. Re-render the named shots; hand judges the newest artefacts and the earlier verdicts.
8. **Stop at the cap.** Log the score trajectory; return every open problem with severity; turn each finding into a numbered check (`references/verdict-and-severity.md`).

## Definition of done

- [ ] The review tool links the real game modules, uses the app's renderer settings and art path, and owns the clock.
- [ ] Every scene shot renders at every canonical device size; a layout overlay shows every hit area and the safe area.
- [ ] Every strip is anchored on a logged event and labelled with times and beats; calm (Reduce Motion) strips exist for big moments.
- [ ] Films exist for each scripted sequence with drawn fingers and `events.txt`.
- [ ] `checks.txt` has a line per numbered check with the measured value and its limit; `timing.txt` has the lower-bound banner and loud tags; the tool exits non-zero on any failure.
- [ ] Real-app screenshots of the same moments were compared with the tool's shots.
- [ ] Each judge opened every image it cites, verified each claim and listed what it did not check; verdicts validate against `templates/verdict.schema.json`.
- [ ] The round passed (no blocker, no visible) or the cap was reached and every open problem is returned with severity.
- [ ] Every finding of the round is now a numbered acceptance check in the design doc.

## Anti-patterns

- A review renderer that builds its own simplified scene "because the real one needs the app".
- Shots taken in real time, or strips sampled at fixed seconds after the input instead of after the logged event.
- Reviewing only the tablet landscape size; never rendering after a rotation.
- One huge `all` render that a judge skims; images cited in a verdict that the judge never opened.
- Judging motion from a still, or from an MP4 watched once instead of frames extracted and measured.
- A numeric check that reads the constant it checks, or prints a number with no limit beside it.
- Quoting desktop GPU ms as device performance.
- Trusting the tool alone; never comparing with screenshots of the running app.
- Judges who edit code, "fix while reviewing", or report what a comment says instead of what the pixels show.
- A repair builder that only fixes the top problem, or that changes code to satisfy a finding it can show is wrong.
- Raising the round cap until the score passes; dropping open polish and visible items from the final report.
- Fixing a finding without adding a numbered check, so it returns two repairs later.
- An art judge scoring against the worked example's look instead of the game's own art bible.

## Worked example: Scribble Friends (one example, not a template)

A painting toy for about age 3. Its review tool, `Frames`, rendered the real scene offscreen at four sizes (tablet 2360x1640 and 1640x2360 at 2x; phone 1206x2622 and 2622x1206 at 3x), with 26 named shots, a 12-frame birth strip at the design doc's beat times after the logged "hush" cue, films for five scripted sequences, and four numeric checks (friend saturation at least 0.25 above scenery, night contrast at least 2.0, mixed colour within 6 %, tub paint within 8 % between day and night). Hero gate: 4.5, 7.5, 8.5 (pass). After integration three judges (art 8 fail, child 8 pass, engineer 7 fail); polish rounds added a motion judge, which was the strictest judge; it never passed (7, 8, 7, then 8.4 in the finish pass); the loop ended at the round cap and its remaining visible problems were returned. Judges caught a shadow smeared over the colour lesson, blank pages after rotation, sliding feet and a 6.34-screen overdraw spike, all green in unit tests at the time. The game's look and numbers are its own.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `SKILL.md` | Rules, workflow, done, anti-patterns | Always first |
| `references/review-harness.md` | Tool architecture: package, CLI, offscreen renderer, clock and pump, sessions, turns, PNG writing, exit codes, other engines | Building or extending the review tool |
| `references/shots-and-strips.md` | Shot catalogue by kind, naming, event-anchored strips, crops, isolated layers, layout overlay, films, `checks.txt` and `timing.txt` formats | Choosing what to render |
| `references/judging-method.md` | How a judge works: inputs, opening every image, side by side and crops, frame extraction, measuring, verifying, real-app comparison | Briefing or acting as a judge |
| `references/verdict-and-severity.md` | Verdict fields, severities, pass rule, round loop, caps, repair brief, score trajectories, findings to checks | Running a round |
| `references/what-tests-miss.md` | Checklist of what judges caught that tests did not | Before every judging round |
| `references/rubrics/art.md` | Art judge rubric | Judging the look |
| `references/rubrics/child.md` | Child judge rubric | Judging play for the age band |
| `references/rubrics/motion.md` | Motion judge rubric | Judging movement and timing |
| `references/rubrics/engineer.md` | Engineer judge rubric | Judging code, crashes, stalls, fixes |
| `references/rubrics/hero-gate.md` | Hero gate rubric and loop | Before streams tune looks |
| `references/rubrics/sound.md` | Sound judge rubric | When sound, voice or mixing changed |
| `templates/verdict.schema.json` | JSON Schema for a judge's verdict | Every judge, every round |
| `examples/Studio.swift` | Offscreen SpriteKit renderer with exact time, GPU ms, isolated-layer shots, contact sheets | Starting the tool |
| `examples/Session.swift` | Real scene on the tool's clock, device sizes, input API, event log, waits, turns | Driving play in shots and films |
| `examples/Film.swift` | Scripted play to MP4 and PNG frames with drawn fingers and `events.txt` | Rendering films |
| `examples/Measure.swift` | Mean colour, saturation, WCAG contrast, centroid, edge distance; `checks.txt` and `timing.txt` ledgers | Writing numeric checks |
| `scripts/contact_sheet.swift` | Labelled grid of PNGs into one image | Making a strip from any frames |
| `scripts/film_strip.sh` | Frames at given times (or evenly spaced) from a film into a labelled strip | Judging motion in a film |
| `scripts/measure_image.swift` | Mean colour, saturation and contrast of a region, with limits | Spot-checking a claim in pixels |

## Related skills

- `multi-agent-game-build`: runs this loop as workflow stages (review-tool stream, hero gate, judge rounds, repair builder) and holds the judge and repair prompts.
- `art-direction`: the art bible and target stills the art judge compares against; the measurable look rules.
- `motion-and-character-life`: motion lints and the motion review checklist the motion judge applies.
- `sound-music-and-voice`: the listener protocol, loudness targets and offline mix rendering the sound judge relies on.
- `game-engine-architecture`: the public input API and effects sink the tool drives and records; simulated-time tests; frame budgets.
- `shaders-and-rendering`: shader probes, warm-up and overdraw measurement that the timing file reports.
- `game-design-doc`: where shots, strips and numeric checks are listed as numbered acceptance checks.
- `child-game-concept`: the age-band rules the child judge checks.
