# Without workflow scripts

The process is the gates, not the harness. You can run it three ways; all keep the same artefacts and gates.

| Way | When | Parallelism | Cost of a mistake |
|---|---|---|---|
| Workflow scripts (`examples/*.js`) | a large game, an unattended run | full | an unattended stage runs to its end |
| Sub-agents from one lead session | medium game, the lead wants to look between steps | a handful at a time | lead can stop after any agent |
| One session, phase by phase | small game, no agent tool, or a first try | none | lowest; slowest |

## A. Sub-agents from a lead session

The lead session plays the script. It launches agents with the agent tool (in Claude Code, the Agent tool, with a model and effort per role), several in one message when they are independent, and waits for their results.

- Paste the same COMMON preamble into every sub-agent prompt; sub-agents do not see the lead's conversation.
- Ask for the report schema in the prompt ("Return JSON with fields summary, checks, deviations, unfinished, images") and check the fields yourself.
- The lead keeps the role of director only if it opens every image itself; otherwise launch a director agent.
- The lead does not edit files while streams run (it would be an extra unsynchronised builder).
- Between stages, the lead reads results, updates DESIGN.md's honest status and the owner-decisions block, and can ask the owner. This is the main advantage over an unattended script.
- Keep at most as many builders in flight as the machine can take; on a laptop that is often three or four, with one heavy simulator user.

## B. One session, phase by phase

Everything runs in one session. You play each role in turn, with the same briefs, and a file records where you are.

### PROGRESS.md

Create it at the repo root and update it at the end of every step. It is what lets a fresh session (or you after a context reset) carry on.

```markdown
# PROGRESS

## Owner decisions (binding)
- <decision> (date)

## Current step
Build 2.2, stream 3 of 7: motion (owns ToyMotion/*)

## Steps
| Step | Artefact | Gate | Result |
|---|---|---|---|
| Design 1.1 look A | looks/a/out/*.png | 3 critique rounds | done, weaknesses noted |
| Design 1.1 look B | looks/b/out/*.png | 3 critique rounds | done |
| Design 1.1 look C | looks/c/out/*.png | 3 critique rounds | done |
| Design 1.2 director | DESIGN.md | every image opened, scores cite frames | done: look B 51/60 |
| Design 1.3 critics | notes/critique-*.md | each finding verified | done |
| Design 1.4 reviser | DESIGN.md | each finding applied or rejected | done |
| Build 2.1 skeleton | tree | build + tests green | done |
| Build 2.2 stream engine | Core/* | own checks | done |
| Build 2.3 hero gate | shots/close.png | judge pass | round 2: 7/10 fail |
...

## Open problems (severity, from, what, file)
## Not checked yet
```

### How to play the roles alone

- **Separate the hats in time.** Finish a look before starting the next; finish all looks before directing. Write the director's scores before re-reading the look agents' own pitches.
- **Critique as a different reader.** Use the critic brief with one lens at a time, read-only: write findings to `notes/critique-<lens>.md` first, then switch to the reviser hat and apply or reject each.
- **Streams in sequence, in dependency order**, still each with its own file list. Build and test after each stream; commit after each stream if the owner allows version control.
- **Gates are not optional because nobody is watching.** The hero gate and the judge rounds still run with the same caps and the same verdict schema; write each verdict into PROGRESS.md.
- **Keep the context small.** Read only the sections of DESIGN.md a step needs; summarise long outputs into PROGRESS.md and drop them.
- **Use a fresh session for judging when you can.** A judge that just wrote the code sees what it meant, not what is on screen.

### What you lose

No parallel looks (slower design), no independent judges (more bias), more context pressure. What you keep: the order of the gates, the document, the ownership discipline, the caps and the honest status. Those are what made the worked example work.
