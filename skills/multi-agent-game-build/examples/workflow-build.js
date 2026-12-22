// Build phase as a Claude Code workflow script:
//   skeleton -> streams in parallel (hero track with a capped hero-gate loop, art track, independent streams)
//   -> one integrator -> review gate (art, child, engineer judges in parallel).
// Pattern taken from the worked example's build run. Stream names, files and checks are placeholders: take them
// from the stream table in your DESIGN.md (game-design-doc).

export const meta = {
  name: 'game-build',
  description: 'Build the game from DESIGN.md: compiling skeleton, owned parallel streams, hero look gate, integration, review',
  phases: [
    { title: 'Skeleton', detail: 'copy prototypes in, every contract signature as a compiling stub' },
    { title: 'Streams', detail: 'owned files per stream, in parallel' },
    { title: 'Hero gate', detail: 'hardest visual unit from the shipping pipeline beside its target still' },
    { title: 'Integrate', detail: 'one owner of the whole tree, then three reviewers' },
  ],
}

const REPO = '/path/to/your-game'
const PROTO = '/path/to/scratch/design'    // design-phase prototypes (read only)
const W = '/path/to/scratch/work'           // per-agent scratch: W/<label>/
const REF = `${REPO}/Tools/Reference`       // target stills, copied in by the skeleton
const ROLE = {
  builder: { model: 'opus', effort: 'high' },
  builderLight: { model: 'opus', effort: 'medium' },
  judge: { model: 'fable', effort: 'medium' },
}

const COMMON = `
You are one builder on <Name>, a <platform> game for <age band>. <The bar in one sentence.>
The owner is not available: never ask questions; choose sensibly and report your choice.
DECISIONS BY THE OWNER (binding): <list>. Out of scope for this run: <business/infra items>; build only the seams DESIGN.md names.
Read ${REPO}/DESIGN.md first (Part A sections that touch your work, all of Part B, the Part C checks you own). It is the
single source of truth: its numbers, file names and signatures are binding. If something cannot work, do the closest
thing that does and report the deviation.
Open the target stills in ${REF} with your own eyes before any visual work; that quality is the bar.
Prototypes: ${PROTO} (READ ONLY). Your scratch: ${W}/<your stream>/.
RULES
- Touch only the files your stream owns. Other builders edit other files in this tree right now. If someone else's
  file does not compile, wait a minute and retry, or build only your own target; never edit it; report it if it
  persists. Do not change a public signature others use unless you add a compatible overload.
- Keep the tree compiling after each save. Own build path: 'nice -n 10 swift build --scratch-path ${W}/<stream>/.build -j 3'.
- Commands about a minute; long jobs in the background; never skip a check to save time.
- Never touch simulators you did not create; never 'shutdown all', 'erase all' or kill the simulator app. Only the
  integrator uses a simulator, in a private device set, and never boots a second one while tests run.
- Never read, print or store secrets unless your task names one. No version control, no downloads, no new packages.
  Do not delete what you did not create.
- Simple, direct code. Look at every picture you make. Report honestly what you ran, what you saw, what you did not check.`

const REPORT = {
  type: 'object', additionalProperties: false,
  required: ['summary', 'checks', 'deviations', 'unfinished', 'images'],
  properties: {
    summary: { type: 'string' },
    checks: { type: 'array', items: { type: 'string' }, description: 'each check actually run and its real result' },
    deviations: { type: 'array', items: { type: 'string' } },
    unfinished: { type: 'array', items: { type: 'string' } },
    images: { type: 'array', items: { type: 'string' } },
  },
}
// Field for field the same as render-judge-fix-loop/templates/verdict.schema.json (the owner file; change it there first).
const VERDICT = {
  type: 'object', additionalProperties: false,
  required: ['judge', 'round', 'pass', 'score', 'problems', 'good', 'not_checked'],
  properties: {
    judge: { type: 'string', enum: ['art', 'child', 'motion', 'engineer', 'hero-gate', 'sound'] },
    round: { type: 'integer', minimum: 1 },
    pass: { type: 'boolean' }, score: { type: 'number', minimum: 0, maximum: 10 },
    problems: { type: 'array', items: { type: 'object', additionalProperties: false,
      required: ['severity', 'what', 'evidence', 'fix', 'file'],
      properties: { severity: { type: 'string', enum: ['blocker', 'visible', 'polish'] },
        what: { type: 'string' }, evidence: { type: 'string' }, fix: { type: 'string' }, file: { type: 'string' },
        moment: { type: 'string' }, size: { type: 'string' }, earlier: { type: 'string' } } } },
    fixed_since_last: { type: 'array', items: { type: 'string' } },
    good: { type: 'array', items: { type: 'string' } },
    not_checked: { type: 'array', items: { type: 'string' } },
    new_checks: { type: 'array', items: { type: 'string' } },
  },
}
const build = (label, phaseName, task, role = ROLE.builder) =>
  agent(`${COMMON}\n\nYOUR STREAM: ${label}\n${task}`, { label, phase: phaseName, schema: REPORT, ...role })

// ---- Skeleton ------------------------------------------------------------------------------------------------
phase('Skeleton')
const skeleton = await build('skeleton', 'Skeleton', `
Create the whole tree of DESIGN Part B so that everything compiles before anyone fills it in.
0. Copy the reusable prototype sources (reuse table in Part A) into place and make them compile; copy the target
   stills into ${REF}. After this, nothing depends on scratch folders.
1. Package manifests, project spec, Makefile, app configuration, asset catalogue with placeholders. Signing and
   secrets come from the environment, never written into a file.
2. Every public and internal signature of the shared vocabulary and per-file sections: exact, with a minimal stub
   body (no crash on launch paths), marked TODO(<owning stream>).
Verify: package build and copied tests, tool build, project generation, a generic simulator build.
List every signature where you had to decide something: all other builders depend on them.`)
if (!skeleton) throw new Error('skeleton failed: fix it before starting streams')
const SK = `\n\nThe skeleton is in place. Its author reported:\n${JSON.stringify(skeleton).slice(0, 9000)}`
const s = (label, task, role) => build(label, 'Streams', task + SK, role)

// ---- Streams -------------------------------------------------------------------------------------------------
phase('Streams')
const HERO = `the 'close' shot (<hero subject, same input and framing as ${REF}/close.png>) rendered through the SHIPPING
pipeline (<core package> + <look package> + the offscreen review tool at 2360x1640)`

const heroTrack = async () => {
  const [engine, look] = await parallel([
    () => s('engine', `Stream 1: <core package> and its tests. Do <the change the look stream needs> FIRST and quickly,
then write the file ${W}/engine/READY_FLOW. Own checks <n, n, n>.`),
    () => s('hero-look', `Stream 2: <look package>: <shaders and nodes for the hero>. Start with <parts that do not need
stream 1>; ${W}/engine/READY_FLOW appears when its data is real. Check the one unproven risk first: <risk>. Write your
own small offscreen renderer in ${W}/hero-look; render the close shot and its variants (<other colours, places,
smallest and largest input>), open them, iterate at least five times until <pass condition in words>. Finals in
${W}/hero-look/out/.`),
  ])
  const history = []
  for (let round = 1; round <= 4; round++) {
    const verdict = await agent(`${COMMON}\n\nYOU ARE THE ART DIRECTOR for the hero gate. Do NOT edit project files;
scratch only in ${W}/hero-judge-${round}/. Render or find fresh frames of ${HERO}; rebuild the look builder's renderer in
${W}/hero-look from current sources so you judge the present state. Put the new close-up beside ${REF}/close.png and look
at both at full size and at crops of <details>. Also look at the variants. Pass only if a stranger would say the new
one is as good as or better than the target. Severity: blocker, visible, polish (pass = no blocker, no visible).
Read <skills>/render-judge-fix-loop/references/rubrics/hero-gate.md and judging-method.md first. Set judge =
'hero-gate' and round = ${round}; score from the anchors in verdict-and-severity.md (9+ = level with the target and no visible problem). For
each earlier problem: fixed_since_last with evidence, or repeat it with earlier = its quoted 'what' text.
Round ${round} of 4. Earlier verdicts: ${JSON.stringify(history).slice(0, 12000)}`,
      { label: `hero-judge-${round}`, phase: 'Hero gate', schema: VERDICT, ...ROLE.judge })
    if (!verdict) break
    history.push(verdict)
    log(`Hero round ${round}: ${verdict.score}/10, ${verdict.pass ? 'pass' : 'needs work'}`)
    if (verdict.pass || round === 4) break
    await build(`hero-fix-${round}`, 'Hero gate', `Fix the hero-gate findings. You now own <look package> and <the
hero's data in the core package>. Renderer: ${W}/hero-look. Findings, ranked: ${JSON.stringify(verdict.problems)}.
Keep what is good: ${JSON.stringify(verdict.good)}. Render again and compare with ${REF}/close.png with your own eyes,
several iterations. Keep the engine tests passing.`)
  }
  return { engine, look, history }
}

const artTrack = async () => {
  const core = await s('art-core', `Stream 4a: <bake tool core + the first place>. Structure the code so that the
other places and the toys can be written by others in parallel right after you, without editing your files. Bake
<first place> for every screen shape plus a flattened composite PNG per shape in ${W}/art-core/out; it must match or
beat ${REF}/<first place stills>. Iterate by looking.`)
  const rest = await parallel([
    () => s('art-places', `Stream 4b: <other places> on top of the art core. Core report: ${JSON.stringify(core).slice(0, 4000)}.
Bake every screen shape plus composites in ${W}/art-places/out; match or beat ${REF}/<their stills>. Iterate by looking.`),
    () => s('art-toys', `Stream 4c: <toys, menus, icon> on top of the art core. Core report: ${JSON.stringify(core).slice(0, 4000)}.
Contact sheet of everything in ${W}/art-toys/out; iterate by looking.`),
  ])
  return { core, rest }
}

const results = await parallel([
  heroTrack,
  artTrack,
  () => s('motion', 'Stream 3: <motion package and tests>. Own checks <n>.', ROLE.builderLight),
  () => s('sound', 'Stream 5: <sound bake tool>. Every file named in the sound list, measured (peaks, loudness, loop seams, spectrograms looked at). Own checks <n>.'),
  () => s('scenery', 'Stream 6: <stage, sheets, opening, ending>. Use stand-ins until the art fills in; render <named strips> and look. Own checks <n>.'),
  () => s('play', 'Stream 7a: <scene, touch routing, rules, outcomes>. Drive the scene through its public input API in tests. Own checks <n>.'),
  () => s('menus', 'Stream 7b: <chooser, collection, top toys>. Render at all four sizes and look. Own checks <n>.'),
  () => s('app-shell', 'Stream 8: <app target: audio engine, haptics, settings, platform glue, UI tests, debug-only launch arguments compiled out of release>. Own checks <n>.'),
  () => s('review-tool', 'Stream 9: <offscreen review tool: every named shot, timing and measurement files, sequence mode to films>. Start with the close shot: the hero gate needs it.', ROLE.builderLight),
])

// ---- Integrate -----------------------------------------------------------------------------------------------
phase('Integrate')
const integration = await build('integration', 'Integrate', `
All streams have delivered. You now own the whole tree. Their reports: ${JSON.stringify(results).slice(0, 60000)}
1. Generate assets and project, run all tests, build with zero warnings; fix what does not fit, at the root.
2. Render every named shot and look at each; fix what is broken.
3. Private simulator device set under ${W}/integration/devices: one phone and one tablet, both orientations; unit and
   UI tests there; screenshots into ${W}/integration/sim; console errors, shader failures, crashes, memory growth; play
   through UI-test coordinates. Never boot a second simulator while a test runs.
4. Delete the private device set.
Frames into ${W}/integration/frames. Report every Part C check: passed, failed, or not checked and why.`)

const reviewers = [
  ['art', `Judge the whole game as an art director. Look at every image in ${W}/integration/frames and ${W}/integration/sim next to ${REF}. For each moment (<list>) say whether it belongs to the same world and what falls short.`],
  ['child', 'Judge as an expert in play for <age band> and as the child: read the touch code paths and play tests, study the frames and a rendered play film. What confuses, frustrates, bores, frightens or gets a child stuck? Is the lesson clear?'],
  ['engineer', 'Review the code as a principal engineer: crashes, lost data, concurrency, main-thread stalls, memory, audio interruptions, background and foreground, rotation and window resizing, accessibility, debug code in release. Verify each claim; report only real problems with file:line.'],
]
const gate = await parallel(reviewers.map(([k, t]) => () => agent(`${COMMON}\n\nYOU ARE A REVIEWER. Do NOT edit project
files; scratch only in ${W}/review-${k}/. ${t}
Severity: blocker = crash, stuck player, lost work, broken picture at a named moment; visible = a parent or designer
would notice; polish = only an expert would. pass = no blocker and no visible problem. Verify each claim first.
Read <skills>/render-judge-fix-loop/references/judging-method.md and references/rubrics/${k}.md first. Set judge =
'${k}' and round = 1; score from the anchors in verdict-and-severity.md; propose numbered checks in new_checks.
The integrator reported: ${JSON.stringify(integration).slice(0, 12000)}`,
  { label: `review-${k}`, phase: 'Integrate', schema: VERDICT, ...ROLE.judge })))
log(`Review: ${reviewers.map(([k], i) => `${k} ${gate[i] ? `${gate[i].score} ${gate[i].pass ? 'pass' : 'fail'}` : 'no result'}`).join(', ')}`)

return { skeleton, results, integration, review: Object.fromEntries(reviewers.map(([k], i) => [k, gate[i]])) }
