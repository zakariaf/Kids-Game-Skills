# Harness limits

What an orchestration harness (Claude Code workflow scripts, or sub-agents launched by a lead session) does not let you do, and how to design around it. These are the limits the worked run actually hit.

## 1. Running agents cannot be messaged

Once an agent starts, nothing new reaches it. Not from the owner, not from the lead, not from another agent. It works from its prompt to its report.

Consequences and design rules:
- **Every constraint goes into the prompt up front**: owner decisions, machine rules, scope, what to skip, time caps. A constraint not in the prompt does not exist for that agent.
- **A decision made after a stage started applies only to the next stage.** In the worked run the owner decided "test only on the newest OS version" while the integrator was already running with a two-version plan. The choices were: cancel and lose about three hours, or let it finish (15 more minutes). It was allowed to finish; the decision went into the next stage's preamble.
- **Keep stages short enough that a late decision costs little.** Do not chain a three-hour agent at the end of a long script. Split long jobs: a join, then judges; a repair per round, not one repair for all rounds.
- **Ask the owner between phases, not inside them.** Each phase is a separate run; read the results, update the owner-decisions block, start the next phase.
- **"Never ask; choose sensibly and report your choice".** An agent that stops to ask in an unattended run simply ends with a question. Tell it to choose, and to report the choice so the owner can overturn it next stage.

## 2. Agents cannot talk to each other

Parallel agents share only the file system. Coordination is through:
- the design document and the skeleton (types they all compile against);
- the stream table (who owns what);
- ready-marker files (`ownership-and-shared-trees.md`);
- the reports the script passes forward to the next stage.

## 3. Results pass forward as text, so truncate them

The script passes a stage's results into the next prompt as `JSON.stringify(result).slice(0, N)`. Sizes that worked: 4000 characters for one sibling's report, 9000 for the skeleton report given to every stream, 12000 to 14000 for "newest state" given to judges, 40000 to 60000 for all stream reports given to one integrator or all open problems given to one repair builder. Without truncation, a long report fills the next agent's context before it reads a file.

For results too big to paste (a full round of review verdicts), write them to a file or point at the harness's saved output and tell the agent to extract the parts it needs with `jq` or a small script.

## 4. Structured output needs a schema

Pass a JSON schema with every `agent()` call (`templates/report.schema.json`). The script can then branch on fields (`verdict.pass`, `p.severity`), filter, count and log. A free-text report can only be pasted.

## 5. A parallel stage is as slow as its slowest agent

`parallel([...])` returns when all branches end. In the worked run the slowest fix stream took 2 h 30 min while the others finished in 25 to 70 minutes; judges could not start until it was done. Mitigations:
- give each stream a scope that fits about an hour;
- split a stream that carries a hard root-cause problem from its easy items;
- use async tracks (`const heroTrack = async () => {...}`) so dependent chains run side by side instead of in sequence;
- tell agents what not to do (no extra variants, no extra rounds beyond N).

## 6. Failed agents return nothing

An agent that errors returns `null` (or rejects). Filter results (`.filter(Boolean)`), log how many came back (`log(\`${good.length}/3 looks rendered\`)`), and stop the script where a missing result makes the rest pointless (`if (!skeleton) throw new Error('skeleton failed')`). The judge loop counts how many judges returned before it declares a pass.

## 7. Agents cannot hear, and see only what they open

- An agent sees an image only when it opens the file (the Read tool on a PNG). Prompts say "open every image" and pass paths, not descriptions.
- An agent cannot hear. Sound is judged by measurement and, optionally, an audio-capable model as a blind listener (`sound-music-and-voice`). Reports say plainly that no person has listened.
- Motion is judged from frame strips and films cut into frames (`render-judge-fix-loop`).

## 8. Agents may not see the real device

The offscreen renderer on the build machine is not the app on a device. In the worked run the review tool drew the parents' card with a cream rim while the real app used a coloured board, and UI-test screenshots were sometimes taken before the view was on screen. Judges look at both the offscreen shots and real-app screenshots, and the honest status says what never ran on a device.

## 9. Logs are the owner's window

`log()` one line per meaningful event: how many explorers returned, each hero round's score, each judge round's scores and pass flags, and "N rounds used: remaining problems are returned, not hidden". An owner who slept through the run reads the log first.
