// Design phase as a Claude Code workflow script:
//   explore (looks + engine + motion, parallel) -> creative director -> critics (parallel, read-only) -> reviser.
// Pattern taken from the worked example's design run; every product detail here is a placeholder.
// Fill PRODUCT, DECISIONS and LOOKS before running. LOOKS come from the art-direction skill (style catalogue,
// axis grid, styles-used registry): at least three, each differing from the others and from the registry on
// at least three of the five style axes. The three below are placeholders only.

export const meta = {
  name: 'game-design',
  description: 'Render several distinct looks plus the core engine and motion study, choose by looking, write and harden DESIGN.md',
  phases: [
    { title: 'Explore', detail: 'rendered looks, engine prototype, motion prototype' },
    { title: 'Direct', detail: 'open every frame, score, graft, write DESIGN.md' },
    { title: 'Critique', detail: 'child, art and engineer critics, then one reviser' },
  ],
}

// ---- paths and roles (edit) -------------------------------------------------------------------------------
const REPO = '/path/to/your-game'          // the project; DESIGN.md is written here
const S = '/path/to/scratch/design'        // scratch; copy what wins into REPO at the start of the build
const ROLE = {
  builder: { model: 'opus', effort: 'high' },   // strongest coding model
  judge: { model: 'fable', effort: 'medium' },  // judging model
}

// ---- the COMMON preamble (see prompts/common-preamble.md) ------------------------------------------------
const COMMON = `
PRODUCT. <Name>, a <platform> game for <age band> (<engine>). <What the player does; core verb; learning goal; places.>
THE BAR. <The owner's words.> Rich but calm: beauty from light, material and motion, never from noise or clutter.
CHILD RULES. <From child-game-concept: input kinds, minimum target size, no fail state, no reading, sound ceiling.>
DECISIONS BY THE OWNER (binding):
- <e.g. all art made in code; no image-generation service>
- <e.g. supported devices and orientations>
- Out of scope for this run: <business/infra items>; leave only the seams DESIGN.md names.
The owner is not available: never ask questions; choose sensibly and report your choice.
RULES OF WORK. Work only in the folder you are given (create it). Never touch simulators you did not create. Never
read, print or use secrets. Keep each command to about a minute, run independent checks at the same time, and never
skip a check to save time. State running costs honestly. Report honestly what ran and what did not.`

// ---- schemas (see templates/report.schema.json) -----------------------------------------------------------
const LOOK = {
  type: 'object', additionalProperties: false,
  required: ['name', 'pitch', 'images', 'palette', 'techniques', 'files', 'weaknesses'],
  properties: {
    name: { type: 'string' }, pitch: { type: 'string' },
    images: { type: 'array', items: { type: 'string' }, description: 'absolute PNG paths, one per shot' },
    palette: { type: 'array', items: { type: 'string' } },
    techniques: { type: 'string' },
    files: { type: 'array', items: { type: 'string' } },
    weaknesses: { type: 'string' },
  },
}

// ---- look directions: PLACEHOLDERS, replace with your own art-direction picks -------------------------------
const AVOID = `<paste the styles-used registry's avoid list with signature elements>`
const LOOKS = [
  ['felt', 'Felt and stitch: soft wool felt shapes with blanket-stitch edges and fibre fuzz, flat diffuse window light, rounded chunky shapes, a muted base with saturated thread accents, flat frontal camera.'],
  ['lino', 'Three-ink linocut: carved gouge marks, hard registration offsets, high-contrast noon light, angular shapes, a limited three-colour palette, side-on stage camera.'],
  ['neon', 'Light-lines at night: glowing strokes on deep blue, bloom and soft trails, light emitted by the subjects themselves, thin continuous lines, dark ground with luminous accents, slow drifting camera.'],
]
const SHOTS = `(1) <main place>, tablet landscape 2360x1640, with subjects made from the standard inputs; (2) <second place>,
tablet landscape; (3) <hardest place>, phone portrait 1206x2622; (4) <main place>, phone portrait; (5) close-up of one
subject: face, limbs, material; (6) <the learning moment>; (7) <chooser or menu>. Standard inputs: <generated list,
same seeds in every shot>.`

phase('Explore')
const [looks, engine, motion] = await Promise.all([
  parallel(LOOKS.map(([key, brief]) => () => agent(`${COMMON}
YOUR FOLDER: ${S}/looks/${key}
STYLES TO AVOID: ${AVOID}
TASK: be the art director for one look and prove it with real frames. Look: ${brief}
Write drawing and shader code that would run in <engine>, rendered offscreen on this machine in a small command-line
tool, so no simulator is needed. Render at real device sizes: ${SHOTS}
OPEN every PNG and criticise it harshly (first-glance beauty, depth, light logic, focal point, charm, programmer-art
feel, repetition, banding, clarity of <learning goal>), then improve over at least four rounds. Do not stop at "good
for code-made art"; compare it with the best illustrated games. Return final PNG paths, reusable sources and honest
weaknesses.`, { label: `look:${key}`, phase: 'Explore', schema: LOOK, ...ROLE.builder }))),
  agent(`${COMMON}
YOUR FOLDER: ${S}/engine
TASK: solve the hard technical part: <core verb as a transformation>. A package with pure, tested logic plus a small
offscreen demo. Handle <nasty input classes>. At least 200 generated inputs across these classes with property
assertions (<properties>). Measure cost per item. Render a contact sheet of about 24 random results, OPEN it, fix the
ugly ones. Return algorithm, constants, public API, test results, timings, weak cases, source and contact sheet paths.`,
    { label: 'engine', phase: 'Explore', ...ROLE.builder }),
  agent(`${COMMON}
YOUR FOLDER: ${S}/motion
TASK: be the game-UI and motion designer. For each key moment (<list>) give a timeline in ms with easing or spring
values and sound and haptic cues, and layout rules for phone and tablet in both orientations. Prototype <the peak
moment and one transition> rendered offscreen as frame strips; OPEN the strips and improve. Include calm (Reduce
Motion) variants. Return timelines, layout rules, source paths and strip paths.`,
    { label: 'motion', phase: 'Explore', ...ROLE.builder }),
])
const good = looks.filter(Boolean)
log(`${good.length}/${LOOKS.length} looks rendered`)
if (good.length < 3) throw new Error('fewer than three looks: re-run the missing ones before directing')

phase('Direct')
const design = await agent(`${COMMON}
You are the creative director. OPEN AND LOOK AT every image below, the engine's contact sheet and the motion strips
before deciding. Score each look 0-10 on first-glance beauty, charm for <age band>, clarity of <learning goal>,
treatment of arbitrary player input, how well it carries every place, and running cost; cite a frame for every score.
Pick one winner; graft features (not styles) from the others in a graft table. Write an honest-status paragraph.
LOOKS: ${JSON.stringify(good).slice(0, 20000)}
ENGINE REPORT: ${String(engine).slice(0, 8000)}
MOTION REPORT: ${String(motion).slice(0, 8000)}
Then write ${REPO}/DESIGN.md (the only file you may write): Part A design (decision, scores, graft table, honest status,
first minutes, age-band constants, art bible, outcome tables, places, menus, endings, voice and sound lists,
performance budget; mark business/infra seams "Out of scope here; use your own skill for it."), Part B file contract
(rules, tree, shared vocabulary, per-file responsibility and signatures, who may call whom, stream table with owned
files and needs, gates with the hero gate first), Part C numbered acceptance checks.
Return the winner and why, the scores, and a summary of the file contract.`,
  { label: 'creative-director', phase: 'Direct', ...ROLE.judge })

phase('Critique')
const LENSES = [
  ['child', 'You know how <age band> children really use a tablet. Walk through the design as that child and as a tired parent. Find where it confuses, bores, over-stimulates, teaches something false, loses work or gets stuck.'],
  ['art', 'You judge game awards. Open the winning frames, read the art bible and timelines. Find programmer-art risks, places that feel like recolours, stock UI, weightless motion, and target frames made by code that will not ship.'],
  ['engineer', `You must build it. Check the design against the sources in ${S}: contradictions, missing contract pieces, wrong signatures, things the engine cannot do, cost risks, unmeasurable checks. Verify by reading or running a small probe.`],
]
const crits = await parallel(LENSES.map(([key, lens]) => () => agent(`${COMMON}
Read ${REPO}/DESIGN.md. ${lens} Do not edit it or any project file; scratch only in ${S}/critic-${key}.
Report only confirmed problems, verified by reading or a small probe. Return a ranked list, each with evidence and
the smallest fix. Do not propose new features.`, { label: `critic:${key}`, phase: 'Critique', ...ROLE.judge })))

const final = await agent(`${COMMON}
Read ${REPO}/DESIGN.md and the critiques below. Apply the fixes that are right; reject the ones that are wrong,
unverified or add scope, with a reason each. Keep the file contract consistent afterwards. Edit only DESIGN.md.
${LENSES.map(([key], i) => `${key.toUpperCase()} CRITIC: ${String(crits[i]).slice(0, 12000)}`).join('\n')}
Return what you changed, what you rejected and why, and the remaining risks.`,
  { label: 'revise', phase: 'Critique', ...ROLE.builder })

return { looks: good, engine, motion, design, crits, final }
