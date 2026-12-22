# Shared-machine rules

A multi-agent build usually runs on one computer that is also the owner's computer, sometimes with other projects open. These rules protect the owner's work, keep agents from breaking each other's tests, and keep a heavily loaded machine moving. Paste the short version into the COMMON preamble (`prompts/common-preamble.md`); this file explains why.

## Simulators and devices

1. **Never touch simulators you did not create.** The owner's devices (often one is booted for other work) are not yours: never boot, shut down, erase or install on them. Never run `simctl shutdown all`, `simctl erase all`, or kill the simulator app.
   Why: these commands act on every device of every project on the machine.
2. **Use a private device set.** An agent that needs a simulator creates its own set under its scratch folder and deletes it when it finishes:
   ```sh
   SET=<scratch>/<agent>/devices
   mkdir -p "$SET"
   xcrun simctl --set "$SET" create "Phone" <device-type-id> <runtime-id>
   xcrun simctl --set "$SET" boot <udid>
   # ... install, launch, test with the same --set ...
   xcrun simctl --set "$SET" delete all   # only this private set
   ```
   For test runs through the build tool, point it at the same device by its id.
3. **One heavy simulator user at a time.** Only the integrator, the join agent or the repair builder runs simulators; streams and judges do not (judges may read the screenshots those agents saved, or run the offscreen review tool).
   Why: simulators are the heaviest thing on the machine; two at once made everything else crawl in the worked run.
4. **Never boot a second simulator while a test is running.** In the worked run a night-time "crash" was the simulator's audio timing out while a second simulator was starting; it looked like a game bug and cost a debugging round.
5. **Test on the OS versions the owner chose, and say so in the preamble.** In the worked run, a comparison between two OS versions found a real bug that showed only on the newer one (a book of saved creations showing empty pictures); later the owner limited testing to the newest runtime only. Whatever the choice, it goes into the owner-decisions block before the stage starts.

## CPU, builds and time

6. **Prefix heavy commands with `nice -n 10` and limit parallel jobs** (`-j 3` for package builds). Do not start more than two heavy builds at once across the whole run.
7. **Own build and derived-data paths per agent** (see `ownership-and-shared-trees.md`).
8. **Keep each command to about a minute; run long jobs in the background and check back; run independent checks at the same time.** Never skip a check to save time; if a check is too slow, split it.
9. **Cap repetitions and give flaky checks a retry budget.** A join told to repeat every loop many times on an overloaded machine took three and a half hours in the worked run. Say how many rotations, how many launches, how long the soak, and what to skip.
10. **Run slow test suites serially when they starve each other.** In the worked run, parallel package tests were unreliable because heavy scene tests starved each other; serial runs took about 4.6 minutes and were stable.

## Files, scratch and secrets

11. **Scratch goes in your own folder** (`<scratch>/<agent>/`), never in the repo and never in another agent's folder.
12. **Copy prototypes out of scratch first.** Temporary folders can be cleared by a reboot or routine cleanup. Step 0 of the build copies every reusable prototype file and the target stills into the repo (the design document's reuse table says which).
13. **Do not delete what you did not create.**
14. **No version-control commands from parallel builders.** One agent (or the owner) commits, after the integrator. Parallel commits race.
15. **No downloads, no new third-party packages, no installs** unless the prompt names them. The design document decided the dependencies.
16. **Secrets stay in the environment.** An agent that needs a key (for a voice or listening service) reads it inside a script from an environment variable, never prints, logs or writes it, and sends only what the task names to the host the task names. All others never read keys at all. Whether a generated-asset provider's terms fit your audience and use is an owner decision; record it in the owner-decisions block.

## Short version for the preamble

```
SHARED MACHINE
- Never touch simulators you did not create; never 'shutdown all', 'erase all' or kill the simulator app.
- Only <integrator/join/repair> use a simulator, in a private device set under your scratch folder, deleted when you finish.
- Never boot a second simulator while a test is running (it aborts the app's audio).
- Prefix heavy commands with 'nice -n 10'; own build path '<scratch>/<you>/.build', '-j 3'; at most two heavy builds at once.
- Commands about a minute; long jobs in the background; never skip a check to save time.
- Scratch only in <scratch>/<you>/. No version control, no downloads, no installs. Do not delete what you did not create.
- Never read, print or store secrets unless your task names one; then read it from the environment inside a script only.
```
