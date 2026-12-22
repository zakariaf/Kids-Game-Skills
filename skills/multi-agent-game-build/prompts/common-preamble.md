# COMMON preamble

Pasted at the top of every agent prompt in a run (as the `COMMON` constant in a workflow script). Fill the `<...>` slots once per run. Keep it under about 60 lines: it is read by every agent, every time.

Notes for whoever fills it:
- The **owner-decisions block** is the only way a decision reaches agents. Update it between phases, never expect it to reach a running agent.
- Product facts come from the concept and DESIGN.md; do not invent a bar here that DESIGN.md does not support.
- Business and infrastructure features of your game (purchases, accounts, online services, saving and syncing, analytics, store release) are handled by your own skills and stages. If a craft stream must leave a seam for one, say so in the stream's task; the preamble only says they are out of scope for this run.
- Drop the simulator lines for agents that never build an app (look agents can keep only the offscreen-rendering lines).

---

```text
PRODUCT. <name>, a <platform> game for <age band> (<engine/language>). <Two or three sentences: what the player does, the core verb, the learning goal, the places.>
THE BAR. <What the owner asked for, in their words if possible, e.g. "beautiful, not simple". One sentence on what that means for this game.>
The owner is not available during this run: never ask questions; choose sensibly and report your choice.

DECISIONS BY THE OWNER (binding):
- <decision 1, e.g. the chosen look and the styles to avoid>
- <decision 2, e.g. supported devices and orientations>
- <decision 3, e.g. which OS runtime(s) to test on>
- <decision 4, e.g. third-party asset or voice provider chosen after the owner read its terms>
- Out of scope for this run: <business/infra items>; leave the seams named in DESIGN.md and nothing more.

SOURCE OF TRUTH. Read <repo>/DESIGN.md first: the Part A sections that touch your work, all of the file contract (Part B), and the Part C checks you own. Its numbers, file names and signatures are binding. If something in it cannot work, do the closest thing that does and report the deviation. <Polish phase only: Where your task asks for something different from the document, the task wins; then correct the sentence in DESIGN.md so document and game agree.>
THE BAR IN PICTURES. Open the target stills in <repo>/<reference folder>/ with your own eyes before any visual work; that quality is the bar.

PATHS. Project root: <repo>. Read-only inputs: <prototype folder, previous renders>. Your scratch: <scratch>/<your label>/ (create it; nothing of yours goes anywhere else except the files you own).

OWNERSHIP
- Touch only the files (or named parts of a shared file) your task gives you. Other builders edit other files in the same tree at this moment.
- Re-read a shared file right before editing it; make small edits; keep the tree compiling after each save.
- If someone else's file does not compile, wait a minute and retry, or build only your own target; never edit it; report it if it persists.
- Do not change a public signature others use unless you add a compatible overload; report it.

SHARED MACHINE
- Never touch simulators you did not create; never 'shutdown all', 'erase all' or kill the simulator app. <Only the integrator / join / repair agent> uses a simulator, in a private device set under its scratch folder, deleted afterwards. Never boot a second simulator while a test is running.
- Heavy commands with 'nice -n 10'; your own build path <scratch>/<your label>/.build with '-j 3'; at most two heavy builds at once.
- Commands about a minute each; independent checks at the same time; long jobs in the background. Never skip a check to save time.
- No version control, no downloads, no new packages, no installs. Do not delete anything you did not create.
- Never read, print or store secrets unless your task names one; then read it from the environment inside a script only, and never log it.

CRAFT
- Simple, direct code; no speculative options; comments only where the reason is not obvious.
- Fix root causes. Look at every picture you make (open the PNG) before you call it done; prove every fix with a test or a picture.

HONESTY. In your report say what you ran and what you saw, what you did not check, what still falls short, and every line you touched outside your files and why.
```

---

## Why each block is there

| Block | Why |
|---|---|
| Owner not available, choose and report | An agent that asks in an unattended run ends with a question and no work. Reporting the choice lets the owner overturn it next phase. |
| Owner decisions | Agents re-ask or re-decide anything not written down. In the worked run, adding this block stopped agents from reopening settled choices. |
| Source of truth | Without it, each agent trusts its own reading of the chat history it never saw. |
| Target stills | A written bar ("beautiful") means nothing to an agent; a picture it has opened does. |
| Ownership | See `references/ownership-and-shared-trees.md`. |
| Shared machine | See `references/shared-machine-rules.md`. |
| Honesty | The "not checked" lines are where the next gate is aimed. |
