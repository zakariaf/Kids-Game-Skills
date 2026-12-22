// Polish phase as a Claude Code workflow script:
//   fix streams with separate ownership (parallel) -> one join agent -> up to 3 rounds of
//   [art, child, motion, engineer judges in parallel -> one repair builder], with scores logged per round.
// Pattern taken from the worked example's polish run. Fill FIXES from your review-gate findings, grouped by the
// files they touch so that no two streams own the same file (or the same named part of a shared file).

export const meta = {
  name: 'game-polish',
  description: 'Fix every review finding in owned streams, join, then judge and repair in capped rounds',
  phases: [
    { title: 'Fix', detail: 'parallel fix streams with separate file ownership' },
    { title: 'Join', detail: 'one integrator: tests, frames, films, private simulators, loops, soak' },
    { title: 'Judge', detail: 'art, child, motion, engineer; up to three rounds' },
    { title: 'Repair', detail: 'one builder fixes what the judges still find' },
  ],
}

const REPO = '/path/to/your-game'
const W = '/path/to/scratch/work'
const REF = `${REPO}/Tools/Reference`
const REVIEW = '/path/to/previous-run-output.json'   // the build run's result (large: agents extract with jq)
const MAX_ROUNDS = 3
const ROLE = {
  builder: { model: 'opus', effort: 'high' },
  builderLight: { model: 'opus', effort: 'medium' },
  judge: { model: 'fable', effort: 'medium' },
}

const COMMON = `
You work on <Name>, a <platform> game for <age band>. <The bar.> The owner is not available: never ask; choose sensibly
and report the choice.
DECISIONS BY THE OWNER (binding): <list, including which simulator runtime(s) to use>. Out of scope: <business/infra items>.
${REPO}/DESIGN.md is the source of truth; read the sections that touch your work. Where a task below asks for
something different from the document, the task wins; then correct the sentence in DESIGN.md so document and game agree.
The full review reports are in ${REVIEW} (JSON). Read the entries that concern you; extract them with jq or a small
script, the file is large. Target stills: ${REF}. Last renders: ${W}/integration (READ ONLY).
RULES
- Several builders edit this tree at the same time. Touch only the files, or the named parts of a shared file, that
  your task gives you; make small edits; re-read a shared file right before editing; keep the tree compiling after
  each save. If someone else's file does not compile, wait a minute and retry.
- Own build path: 'nice -n 10 swift build --scratch-path ${W}/<stream>/.build -j 3'. Your output in ${W}/<stream>/.
- Commands about a minute; long jobs in the background; never skip a check to save time.
- Never touch simulators you did not create; never 'shutdown all', 'erase all' or kill the simulator app. Only the join
  and repair agents use simulators, in a private device set deleted afterwards. Never boot a second simulator while a
  test is running (it aborts the app's audio). At most two heavy builds at once.
- Never read, print or store secrets unless your task names one. No version control, no downloads, no new packages.
  Do not delete what you did not create.
- Fix root causes. Simple code. Look at your result (render, open the PNG) before you call it fixed, and prove every
  fix with a test or a picture. Report honestly what you did not check.`

const FIX_REPORT = {
  type: 'object', additionalProperties: false,
  required: ['summary', 'fixed', 'not_fixed', 'checks', 'images'],
  properties: {
    summary: { type: 'string' },
    fixed: { type: 'array', items: { type: 'string' }, description: 'finding, what changed, evidence' },
    not_fixed: { type: 'array', items: { type: 'string' } },
    checks: { type: 'array', items: { type: 'string' } },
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
  agent(`${COMMON}\n\nYOUR STREAM: ${label}\n${task}`, { label, phase: phaseName, schema: FIX_REPORT, ...role })

// ---- Fix: one stream per group of findings, separate ownership ------------------------------------------------
const FIXES = [
  ['play', `Files: <scene/cast files>, <layout files>, their tests; in <SharedScene file> everything except warm-up and
size-change handling (stream 'stage' owns those).
1. <MOST IMPORTANT FINDING>: <what is wrong, where it shows, the result wanted>. Add a test that <proof>.
2. <next finding>.`],
  ['stage', `Files: <stage/scenery files>; in <SharedScene file> only warm-up and size-change handling; their tests.
1. <finding with picture path>. Render the transition as a strip and look.`],
  ['character', `Files: <character package>, its tests.
1. FIRST, quickly, because stream 'collection' waits: add <small flag or property>.
2. <finding>.`],
  ['collection', `Files: <collection/menu files>, their tests. ('character' adds <flag>; if it is not there yet, do the
rest first and this part last.)
1. <finding>.`],
  ['audio', `Files: <audio engine files> and their tests.
1. <finding>. Add a test with an offline engine that fails before and passes after.`],
]

phase('Fix')
const fixes = await parallel(FIXES.map(([label, task]) => () =>
  build(label, 'Fix', task, label === 'audio' ? ROLE.builderLight : ROLE.builder)))
log(`Fix streams: ${fixes.filter(Boolean).length}/${FIXES.length} returned`)

// ---- Join ------------------------------------------------------------------------------------------------------
phase('Join')
let state = await build('join', 'Join', `All fix streams have delivered. You now own the whole tree. Reports:
${JSON.stringify(fixes).slice(0, 45000)}
1. Run all tests; build and a release build with zero warnings. Resolve anything that does not fit, at the root.
2. Render the full set of named shots at all canonical sizes to ${W}/join/frames, and films of <moments> at
   <sizes> into ${W}/join/films. Look at all of it and fix what is wrong.
3. Private simulator set under ${W}/join/devices: one phone and one tablet on <runtime>. Unit and UI tests; the same
   screenshots into ${W}/join/sim; a rotation loop with menus open (30 rounds; one retry for a flaky step); console
   and crash reports.
4. <Resource trace with the worst case loaded.> 5. A 5-minute soak on the tablet: memory flat, no error.
6. Delete the private set. Report the true state of every Part C check that changed.`)

// ---- Judge and repair rounds -----------------------------------------------------------------------------------
const LENSES = [
  ['art', 'ART DIRECTOR. Look at every moment at all four sizes in the newest frames, films and simulator screenshots next to the target stills. Was each earlier art problem really fixed? Look for new damage. Zoom in on seams, haloes, cut-offs, misaligned shadows, overlapping subjects, empty areas, unreadable faces.'],
  ['child', 'EXPERT IN PLAY FOR <age band>, and the child. Render your own films (review tool sequence mode, own scratch) including the shortest screen, follow the event log, read the touch code paths. Were earlier child problems fixed? Does any touch still do nothing? Is it delightful in the first minute, the tenth and tomorrow?'],
  ['motion', 'ANIMATION DIRECTOR. Extract consecutive frames (30 fps or more) for <moments>. Inspect them as contact sheets and measure per-frame position and scale. Find jumps, pops, cuts, sliding feet, linear robotic moves, missing anticipation or follow-through, two things fighting for attention, timing too fast for a small child. Suggest exact numbers.'],
  ['engineer', `PRINCIPAL ENGINEER. Review everything changed since the last review: are the fixes correct at the root? Hunt for new crashes, main-thread stalls, leaks, lost data, concurrency errors, broken accessibility, debug code in release. Re-run your fuzz harness (${W}/review-engineer/fuzz) with <edge sizes>.`],
]
const judges = (round, st) => parallel(LENSES.map(([k, t]) => () => agent(`${COMMON}\n\nYOU ARE A REVIEWER, round ${round}.
Do NOT edit project files; scratch in ${W}/judge-${k}-${round}/. ${t}
Severity: blocker = crash, stuck player, lost work, broken picture at a named moment; visible = a parent or designer
would notice it; polish = only an expert would. pass = true only if there is no blocker and no visible problem.
Verify each claim before you report it; do not invent work.
Read first: <skills>/render-judge-fix-loop/references/judging-method.md and references/rubrics/${k}.md (your rubric),
and verdict-and-severity.md for the score anchors. Set judge = '${k}' and round = ${round} in your verdict.
For every earlier problem of your lens say whether it is really fixed: list it in fixed_since_last with evidence, or
repeat it with earlier = its quoted 'what' text. Propose a numbered check for each confirmed finding in new_checks.
Earlier verdicts of your lens: ${round === 1
  ? `the review gate's ${k} verdict, if there was one, in ${REVIEW} (extract it with jq)`
  : JSON.stringify(rounds.flatMap(r => r.filter(j => j.k === k).map(j => j.v))).slice(0, 12000)}
Newest state: ${JSON.stringify(st).slice(0, 14000)}`,
  { label: `judge-${k}-${round}`, phase: 'Judge', schema: VERDICT, ...ROLE.judge }).then(v => ({ k, v }))))

const rounds = []
for (let round = 1; round <= MAX_ROUNDS; round++) {
  const js = (await judges(round, state)).filter(j => j && j.v)
  rounds.push(js)
  const open = js.flatMap(j => j.v.problems.map(p => ({ from: j.k, ...p })))
  const must = open.filter(p => p.severity !== 'polish')
  log(`Round ${round}: ${js.map(j => `${j.k} ${j.v.pass ? 'pass' : 'fail'} ${j.v.score}`).join(', ')}; ${must.length} to fix, ${open.length - must.length} polish`)
  if (js.length === LENSES.length && !must.length) break
  if (round === MAX_ROUNDS) { log(`${MAX_ROUNDS} rounds used: remaining problems are returned, not hidden`); break }
  state = await build(`repair-${round}`, 'Repair', `You own the whole tree. The judges found:
${JSON.stringify(open).slice(0, 40000)}
Keep what is good: ${JSON.stringify(js.map(j => ({ from: j.k, good: j.v.good }))).slice(0, 4000)}
Fix every blocker and visible problem at the root, then the polish items that are cheap and safe. If a finding is
wrong, say why with evidence instead of changing code. Then run all tests and builds, re-render every affected shot
and film at all four sizes into ${W}/repair-${round}/frames and films, run unit and UI tests in a private simulator set
on one phone and one tablet, screenshots into ${W}/repair-${round}/sim, look at them, delete the set. In 'images' list
the newest picture of every named moment.`)
}

const last = rounds[rounds.length - 1] || []
const remaining = last.flatMap(j => j.v.problems.map(p => ({ from: j.k, ...p })))
return { fixes, state, rounds, remaining }
