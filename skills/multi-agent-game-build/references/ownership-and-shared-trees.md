# Ownership and shared trees

Several builders write into one source tree at the same moment, with no locks and no way to talk. These rules are what made that work in the worked example (nine build streams, then six fix streams, in one tree, with one recorded slip).

## The rules

1. **One owner per file per stage.** The stream table in the design document (`game-design-doc`, file contract) names, for every file, the stream that owns it during the build. Fix streams in polish get a fresh table written from the findings. A file nobody owns is a bug in the table, not a free-for-all.
2. **Shared files are split into named parts.** When two streams must edit one file, the prompt names the parts: "`GameScene.swift`: all except `warmUp()` and the size-change handling, which belong to stream `stage`". Prefer splitting the file in the skeleton (extensions in separate files) when the split is known early; named parts are the fallback for fix streams.
3. **Re-read a shared file right before editing it, and make small edits.** Another builder may have saved it a minute ago. A large rewrite from a stale read silently deletes their work.
4. **The tree compiles after each save.** Write a new function with its call site in one save, or add the function first and the call next. Never leave a half-written file while you think.
5. **Never edit another stream's file.** If it does not compile: wait a minute and retry, or build only your own target; if it persists, report it. Do not "just fix the typo".
6. **Public signatures are frozen at the skeleton.** Changing one that others call is forbidden unless you add a compatible overload; report the addition. New internal helpers inside your own files are fine.
7. **Own build output.** Each stream uses its own build scratch path (`swift build --scratch-path <scratch>/<stream>/.build -j 3`, own derived-data path for Xcode builds). Two builders sharing one build folder corrupt each other's incremental state.
8. **Own scratch.** Renders, logs and temporary harnesses go under `<scratch>/<stream>/`. Judges use `<scratch>/judge-<lens>-<round>/`.
9. **After the streams, one integrator owns everything.** It is the only agent allowed to change any file to make the parts fit, and it fixes at the root (the file where the cause is), not at the symptom.

## Dependencies between streams

- **What a stream needs** is written in the stream table ("needs: flow layout from stream 1", "needs: manifest fields"). The skeleton supplies the types; the content arrives later.
- **Fallbacks while waiting.** A stream that needs assets another stream is still making uses a stand-in (`ArtStore.blank()`, a prototype PNG, a plain backdrop) and finishes against the real thing when it appears.
- **Ready markers.** For one early result, the producing stream does that change first and writes an empty file, e.g. `<scratch>/engine/READY_FLOW`. The consumer starts with independent work and polls for the marker. Simple, visible, and needs no messaging.
- **"FIRST, quickly, because another stream waits".** In a fix stream, put the small change another stream depends on (a new flag, a property) at the top of the task with that sentence.
- **Core before fan-out.** When several streams extend one tool (art bakes per place), run the core agent first, then the extenders in parallel, and tell the core agent: "structure the code so that the others can be written in parallel right after you, without editing your files".

## When document and task disagree

During polish the task text is newer than the document. Rule given to every fix stream: "Where a task asks for something different from the document, the task wins; then correct the sentence in the design document so that document and game agree." A document that drifts from the game misleads every later agent.

## Slips and how the integrator handles them

In the worked example one stream edited one line outside its part (a getter another stream owned) and reported it. Because it reported it, the join agent reconciled it in minutes. Make "list every line you touched outside your files, and why" part of the report schema (`deviations`).

## Anti-patterns

- "Be careful with shared files" instead of naming the parts.
- Two streams owning one test file; tests belong to the stream that owns the code under test.
- A stream that changes a public signature "because it was wrong" without an overload; every other stream breaks at once.
- A shared build folder for all streams.
- Fixing someone else's compile error in place; the owner then overwrites your fix from its stale copy.
