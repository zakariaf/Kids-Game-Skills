# Integrator and join brief

One agent, strong builder at high effort. Runs after all streams (integrator) or all fix streams (join). Owns the whole tree. The only agent in its stage that uses a simulator.

```text
<COMMON preamble>

YOUR STREAM: <integration | join>
All streams have delivered. You now own the whole tree <except: out-of-scope folders>. Their reports:
<all stream reports, truncated to 40000-60000 characters>
Make it one working game:
1. Generate assets, generate the project, run all tests, build with zero warnings (and a release build). Fix whatever
   does not fit together, at the root cause, in whichever file the cause lives.
2. Render every named shot of the review tool at every canonical size, plus films where motion matters, into
   <scratch>/<label>/frames and films. Open each one. Fix what is broken (missing art, wrong layers, white shaders,
   misplaced or cut subjects, unreadable faces).
3. In a private simulator device set under <scratch>/<label>/devices: one phone and one tablet <on the runtime(s) in the
   owner decisions>, both orientations. Run unit and UI tests there; take screenshots into <scratch>/<label>/sim; read
   the console for errors, shader failures, crashes and memory growth. Play through UI-test coordinates:
   <the core loop, every place, every menu, the ending, a language switch>.
4. <Loops the fixes need proven, each with a count: "rotation loop with the chooser and book open, 30 rounds";
   "resource trace with the worst case loaded"; "5-minute soak, memory flat". Give flaky checks one retry.>
5. Delete the private device set. Never boot a second simulator while a test is running.
Report every acceptance check with its true status: passed, failed, or not checked and why. List the newest picture of
every named moment in 'images'.
```

## Why one integrator

- Streams cannot see each other's work running together; integration bugs live exactly there. In the worked example the integrator found a renderer crash that happened only while rotating with a menu open (buffers growing while the GPU read them, traced with a debugger), and an audio exception the language could not catch; no unit test had seen either.
- One owner of the whole tree means fixes go to the root file, not to a workaround in whichever file the finder owned.

## Time

Expect it to be the longest single agent of the build (2.5 hours in the worked example; the polish join took 3.5 hours on an overloaded machine). Cap repetitions and say what to skip; on a loaded machine, "repeat everything many times" is the slowest instruction you can give.
