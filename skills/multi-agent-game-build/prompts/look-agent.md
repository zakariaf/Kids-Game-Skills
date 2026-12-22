# Explore-phase briefs: look agent, engine, motion, feel, platform facts

All explorers run in parallel, each after the COMMON preamble (`common-preamble.md`), each in its own folder. The full look brief, with the shot list and critique list, is owned by `art-direction` (its look-agent brief template); the version below is the condensed form a workflow script sends. Fill the look directions from `art-direction`'s style catalogue and axis grid; never reuse a shipped look from the styles-used registry, and state the difference from any explored look you come close to.

## 1. Look agent (one per direction, 3 to 5)

```text
YOUR FOLDER: <scratch>/looks/<key>
STYLES TO AVOID: <avoid list from the styles-used registry, with their signature elements>
TASK: be the art director for one look and prove it with real frames.
Look: <two sentences naming medium/material, light, shape language, palette strategy, camera>.
How the subject stands out: <e.g. the player's creation is the only saturated, glossy thing; or the only thick, full-value line>.
Write drawing and shader code that would run in <engine>, rendered offscreen on this machine (an offscreen renderer in a
small command-line tool) at real device pixel sizes, so no simulator is needed. Render the SAME shots every look renders:
<1 main place, tablet landscape 2360x1640, with subjects made from the standard inputs>; <2 second place, tablet landscape>;
<3 hardest place, phone portrait 1206x2622>; <4 main place, phone portrait>; <5 close-up of one subject: face, limbs,
material>; <6 the learning moment>; <7 the chooser or menu>. Standard inputs: <generated list, same seeds everywhere>.
OPEN every PNG and criticise it harshly (first-glance beauty, depth, light logic, focal point, charm for <age band>,
programmer-art feel, repetition, banding, clarity of <learning goal>), then improve over at least <3; 4 for a showpiece>
rounds. Do not stop at "good for code-made art"; compare it with the best illustrated games you know.
State the running cost honestly (large blended layers, texture reads, whether the scenery can move).
Return the final PNG paths, the source files worth reusing, and honest weaknesses.
```
Schema: the look result in `templates/report.schema.json` (`name, pitch, images, palette, techniques, files, weaknesses`). The `weaknesses` field is required so the director sees honest cons.

## 2. Engine prototype (the core verb, one agent)

```text
YOUR FOLDER: <scratch>/looks/engine
TASK: solve the hard technical part: <core verb, e.g. "any scribble becomes a living creature" / "any stack of blocks
settles believably" / "any hummed rhythm becomes a melody">, as a package with pure, tested logic plus a small
offscreen demo. Handle the nasty input classes: <list: tiny taps, very long input, self-crossing, input leaving the
screen, several fingers, cancelled touches, resting palms>. Generate at least 200 inputs across these classes and
assert properties for each (<e.g. face lies on the body, nothing is NaN, result fits every supported screen size>).
Measure time and cost per item. Render a contact sheet of about 24 random results, OPEN it, and fix the ugly ones.
Return: algorithm, constants, public API, test results, timings, known weak cases, source paths, contact sheet path.
```
Why: generated adversarial input plus property assertions plus a contact sheet looked at by eye beat hand-picked examples. In the worked example this prototype became the shipping core package almost unchanged.

## 3. Motion and UI prototype (one agent)

```text
YOUR FOLDER: <scratch>/looks/motion
TASK: be the game-UI and motion designer. Design the interface as physical toys, no stock controls. For each key moment
(<the emotional peak, the learning moment, opening with no text, transitions between places, ending, menus, the
grown-ups' entrance>) give the choreography as a timeline: milliseconds, easing or spring values, sound and haptic
cue; and the layout rules for phone and tablet in both orientations, with safe areas. Prototype <the peak moment and
one transition> in <engine> code rendered offscreen as frame strips; OPEN the strips, judge arcs, timing and
anticipation, and improve. Include a calm (Reduce Motion) variant for every big moment.
Return the timelines, layout rules, reusable source paths and strip image paths.
```
Method details: `motion-and-character-life`.

## 4. Feel prototype (challenge games only)

```text
YOUR FOLDER: <scratch>/looks/feel
TASK: find the game feel with grey boxes. Simulate <the core rule> as pure deterministic functions on a fixed timestep
and seed. Write headless bots at three skill levels (novice, average, expert) with delayed and noisy reactions; run
them over many seeds; measure run length, unfair failures (no reachable path) and the difficulty curve; prove every
generated <level/obstacle sequence> passable. Tune until the novice survives meaningfully and the expert does not
live forever. Return the exact constants, the generator's rules, bot results and the recommended rules.
```

## 5. Platform facts (new engine or platform only)

```text
YOUR FOLDER: <scratch>/looks/platform
TASK: find out what <engine/renderer> on <devices> really does for this game: offscreen or windowed capture, shader
language limits, blend modes, texture limits, audio latency, touch handling with several fingers. Mark every fact
TESTED (you ran a probe; give its path and result) or UNTESTED (from docs or memory). Return the list.
```

## Notes

- Send all look briefs before reading any result, so no look copies another.
- The slowest explorer holds the director back (in the worked example one look took 1 h 45 min while the rest took 40 to 56 minutes). Fix the round count; do not write "until perfect".
- Copy anything worth keeping out of scratch at the start of the build.
