# How a judge works

A judge is a reviewer with one lens (art, child, motion, engineer, hero gate, sound), the newest artefacts, the earlier verdicts, and no write access to the project. It returns one verdict (`verdict-and-severity.md`, `templates/verdict.schema.json`). This page is the method every judge follows; the rubrics add what each lens looks for.

## 1. Standing instructions (give these to every judge)

```
You are a reviewer. Do not edit project files. Work only in your own scratch folder: <scratch>/judge-<lens>-<round>.
Open every image you cite. Look at every moment at every device size in the newest frames, films and real-app screenshots.
Compare with the target stills side by side at full size and at crops of the hard parts.
Judge motion from extracted frames, not from one viewing of a film.
Verify each claim before you report it: in the code, in the pixels, or with a fresh render of the named shot. Do not invent work.
Severity: blocker = crash, hang, a stuck child, a child's creation lost, a broken picture at a named moment;
visible = a parent or a designer would notice it; polish = only an expert would.
pass = true only if there is no blocker and no visible problem.
score = 0-10 from the anchor table in verdict-and-severity.md section 1 (9-10 polish only, 8-8.9 one or two visible, 6-7.9 several visible or one in the core moment, 4-5.9 a blocker or the core moment does not read, below 4 broken).
For each problem give: severity, what, evidence (file names of images, frame numbers, measured numbers, file:line), the fix, the file.
List what is good (so repairs keep it) and what you did not check, with why.
Earlier verdicts are attached: say for each earlier problem whether it is really fixed (list it in fixed_since_last, or repeat it with earlier = its quoted what text).
```

Adapt `<scratch>`; keep the rest. The phrase "do not invent work" matters: a judge asked for problems will otherwise find some.

## 2. Inputs a judge gets

- The newest render folder: shots at every size, strips, films with `events.txt`, `checks.txt`, `timing.txt`.
- Real-app screenshots of the same moments on a phone and a tablet size in both orientations (taken by the integrator; judges do not run simulators themselves in a shared-machine build).
- The target stills and the art bible (art and hero-gate judges), the child rules and first-minutes script (child judge), the beat tables (motion judge), the sound tables and listener report (sound judge), the diff since the last review (engineer judge).
- The earlier verdicts of the same lens, and the repair builder's report of what it changed and what it refused with evidence.
- The list in `what-tests-miss.md`.

## 3. Opening every image

- Open each PNG at full size. A judge that reads file names and `checks.txt` but does not look has not judged.
- Then crop. Hard parts hide in small areas: edges and rims, crossings where one stroke lies on another, faces (eye size as a share of body height), hands and feet, shadows under contact points, the seams between baked layers, text at the largest size. Crop the same rectangle from the target and the shot and put them side by side at 1:1.
- Look at the shortest screen (phone landscape) and the rotation strips first: in the worked example most problems lived there.
- Read `timing.txt` for tags (`OVER`, `NO ... ART`) and `checks.txt` for `FAIL` lines before forming an opinion of the pictures.

Tools: `scripts/contact_sheet.swift` to lay any set of PNGs side by side with labels; `sips -c <h> <w> --cropOffset <y> <x> in.png --out crop.png` for a quick crop on macOS; `scripts/measure_image.swift` for a number from a region.

## 4. Judging motion

- Extract consecutive frames, at least 30 fps, more where something is quick: `scripts/film_strip.sh film.mp4 out.png --from 2.0 --to 2.6 --every 0.0333`. Ask for a denser film (`--fps 60`) or a dense strip when 30 fps hides the problem.
- Look at the contact sheet for jumps between neighbours, then measure: position and scale of the moving part per frame, from the isolated layer's centroid or from the code's closed-form track. Convert to points per frame at 60 fps.
- Read `events.txt` alongside: does the sound land on the frame where the thing happens? Is there an event for every visible change (a book that closes in silence)? Are there events that make no sense in the context (a splash where there is no water)?
- Suggest exact numbers in fixes ("first big move within 0.2 s of the tap", "ease out over 180 ms, not a 4-frame snap").

## 5. Verifying before reporting

Each claim is checked one more way before it goes in the verdict:
- A visual claim: seen at a crop in two sizes, or in two frames, not one.
- A colour or contrast claim: measured (`measure_image.swift`, or the isolated-layer check).
- A motion claim: measured per frame, not "it felt fast".
- A code claim: the line read, the call path followed; ideally a small test or fuzz run in the judge's own scratch folder that shows it. The engineer judge in the worked example re-ran its own fuzz harness on books of 0, 1, 9 and 40 creations each round.
- A claim that could not be verified goes under `not_checked` or is marked unverified, never into `problems` as fact.

## 6. Comparing with the real app

Lay the tool's shot and the app screenshot of the same moment side by side. Differences are findings either way: a bug in the game, or a bug in the tool that would mislead every later round. In the worked example the tool drew a grown-ups' card with a cream rim while the app used a coloured board.

UI-test screenshots can be taken too early (the element exists before the view has drawn); if a screenshot looks unfinished, check its timing before reporting the game.

## 7. What a good verdict reads like

- Ranked: most severe first.
- Each problem one moment, one cause, one fix, with evidence a repair builder can open.
- Specific: "eyes are about 12 % of body height in play and 22 % in the target still (crop `close_detail`); scale the face with body size, not screen size" beats "faces feel small".
- `good[]` says what to keep. Repairs in the worked example repeatedly broke something that worked; naming it protects it.
- `not_checked[]` is honest: "did not look at German text", "did not run the rotation loop".
