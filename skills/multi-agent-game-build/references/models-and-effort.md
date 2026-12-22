# Models and effort by role

Assign models by the job's role, not by habit. Model names change; roles do not. The mapping below is guidance; if the person running the build has their own model policy, theirs wins.

## Roles

| Role | Jobs | Model class | Effort |
|---|---|---|---|
| Builder | look agents, engine and motion prototypes, skeleton, streams, integrator, join, repair, hero fixes, reviser | your strongest coding model | high; medium for narrow, well-specified streams (motion timelines, voice, review tool, audio plumbing) |
| Judge | creative director, critics, hero-gate judge, review and polish judges | a model good at careful judging and reading images | medium |
| Summariser | reading logs, extracting failures from test output, listing files, condensing a report for the next prompt | a cheap fast model | medium |

Why the split:
- Builders spend long sessions writing and running code and iterating on renders; effort pays off directly.
- Judges must look closely and be right, but mostly read and compare. A different model from the builder also gives a second pair of eyes that does not share the builder's blind spots.
- Summaries are mechanical and cheap to check; a strong model there is waste.

## Escalate on failure, not up front

Run at the default level; when an outcome is checked automatically (tests, a gate, a judge) and fails, re-run only the failing piece one level up: effort first, then the next model up at a lower effort. Do not start every agent at maximum effort "to be safe": it is slower, costlier, and on a shared machine the extra time is the scarce resource.

Never use the cheap model for triage, routing, merge decisions, or text someone else will read.

## The worked run's mapping (an example)

| Stage | Model role | Effort |
|---|---|---|
| Look agents, engine prototype, motion prototype | builder | high |
| Creative director | judge | medium |
| Critics (child, art, engineer) | judge | medium |
| Reviser | builder | high |
| Skeleton, most streams, integrator, join, repair, hero fixes | builder | high |
| Motion stream, voice stream, review-tool stream, audio fix stream | builder | medium |
| Hero-gate judge, review judges, polish judges | judge | medium |

In code, keep the mapping in one place at the top of the script so it can be changed once:

```js
const ROLE = {
  builder: { model: 'opus', effort: 'high' },     // your strongest coding model
  builderLight: { model: 'opus', effort: 'medium' },
  judge: { model: 'fable', effort: 'medium' },     // your judging model
  summary: { model: 'haiku', effort: 'medium' },   // your cheap model
}
agent(prompt, { label, phase, schema, ...ROLE.judge })
```

The names in that snippet are what the worked run used; substitute your own.
