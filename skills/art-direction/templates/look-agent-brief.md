# Look-agent brief (template)

One brief per look. Fill the angle-bracket fields; keep everything else identical across looks so the frames can be compared. Works for a sub-agent, a workflow agent, or yourself working through the looks one at a time.

---

```text
PRODUCT
<One paragraph: game name, age band, platform(s), core verb, learning goal, places and times of day.>

CHILD RULES THAT AFFECT THE LOOK
<From child-game-concept: minimum target size in cm, no text in the child's world (if so), what the player makes or touches, the hardest real input.>

STYLES TO AVOID
<Paste the avoid list from the styles-used registry, with signature elements.>
Your look must differ from each entry on at least 3 of: medium/material, light, shape language, palette strategy, space/camera.

YOUR DIRECTION
Name: <short name>
Brief: <two sentences naming medium, light, shape language, palette strategy, camera.>
How the subject stands out: <saturation, value, glow, outline, scale or motion; and which subject: the player's creation / the teaching colours / ...> (change it if your frames prove a better choice, and say why).

TASK
Be the art director for this one look and prove it with real rendered frames.
Write drawing and shader code that would run in the target engine, rendered offscreen at real device pixel sizes
(no simulator needed: an offscreen renderer in a small command-line tool; for engines whose headless mode renders
nothing, use a windowed capture). Keep it cheap enough for a mid-range device and state the cost honestly
(texture reads per sprite, full-screen effects, number of large blended layers, whether scenery can move).

SHOTS (same for every look)
1. main_tablet     <main place>, tablet landscape, e.g. 2360 x 1640, with <n> subjects made from the standard inputs
2. place2_tablet   <second place>, tablet landscape
3. hardest_phone   <hardest place, usually night or dark>, phone portrait, e.g. 1206 x 2622
4. main_phone      <main place>, phone portrait
5. close           close-up of one subject: face, limbs, material
6. lesson          the learning moment (<e.g. red + yellow = orange>)
7. menu            <chooser / menu / collection screen>
Standard inputs: <generated, e.g. a loop, a zigzag, a wobbly circle, a single line, a dot; or 40 overlapping objects>.
Use the same inputs and the same seeds in every shot.

ROUNDS
Open every PNG you render and criticise it harshly: first-glance beauty, depth, light logic, focal point, charm
for the age band, programmer-art feel, repetition, banding, clarity of <the learning goal> (e.g. red must read
clearly as red in every place, including the dark one), and how the worst input looks. Then improve.
Do at least <3, or 4 for a showpiece> rounds. Do not stop at "good for code-made art"; compare with the best
illustrated games you know. Keep the frames of each round.

RULES OF WORK
- Work only in <your folder>. Copy nothing outside it.
- No questions: choose sensibly and report your choices.
- Colours as 3-stop ramps (shadow, base, light), never multiply. No pure black unless your direction demands it.

RETURN (structured)
name, pitch, images (final PNG paths, one per shot, plus the best round-1 frame for comparison),
palette (hex list with roles), techniques (how the look is drawn and lit, including cost),
files (source files worth reusing), weaknesses (mandatory: what still fails, in which shot, and why).
```

---

## Output schema

```json
{
  "type": "object",
  "additionalProperties": false,
  "required": ["name", "pitch", "images", "palette", "techniques", "files", "weaknesses"],
  "properties": {
    "name": { "type": "string" },
    "pitch": { "type": "string" },
    "images": { "type": "array", "items": { "type": "string" }, "description": "final PNG paths, one per shot" },
    "palette": { "type": "array", "items": { "type": "string" }, "description": "hex with role, e.g. '#1E3B2E shadow ink'" },
    "techniques": { "type": "string" },
    "files": { "type": "array", "items": { "type": "string" } },
    "weaknesses": { "type": "string", "minLength": 1 }
  }
}
```

## Notes for whoever sends the briefs

- Fill "YOUR DIRECTION" only after the axis grid in `references/style-axes.md` shows every pair of directions at distance 3 or more.
- Send all briefs before reading any results, so no look copies another.
- Real device sizes matter: a look that works at tablet size can fail on a phone portrait, and in the worked example the most problems showed up on phone landscape (the shortest screen) and after rotation.
- Scratch folders can be cleared by a reboot; whatever wins is copied into the repository first.
