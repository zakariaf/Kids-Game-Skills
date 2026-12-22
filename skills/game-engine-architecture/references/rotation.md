# Rotation and resizing

In the worked example rotation was where most bugs lived: a bare page while art decoded, art for the wrong shape stretched, two scenes visible at once, a journey arriving twice, a pick replayed, scenery that never loaded after many turns, and a crash only when an overlay was open during a turn. Write the behaviour down as a spec before coding it, and guard it with a random-turn test.

## Write a rotation spec (in the design doc)

Answer each line for your game:

1. **What happens to fingers.** iOS rotates whether or not a finger is down. Treat a turn as lifting every finger (`resize` begins with `touchesCancelled()`); a half-made stroke ends exactly as a lift would.
2. **One entry point.** `resize(to:safe:)` is the only layout path, shared with split view and window resizing. It recomputes the layout (pure, `layout-from-physical-size.md`), rebuilds input geometry keeping the current tool, re-lays out every layer, and hands the new `PlayArea` to the cast.
3. **Open overlays** (menus, a book, a chooser) are rebuilt at rest: no entrance animation, no sound, no repeated pick.
4. **Characters** keep relative positions; anyone who would now stand behind UI is moved in the same frame; then everyone walks to new seats from the placement solver. One in mid-air bends off its path to the new seat instead of landing on the old spot.
5. **Art made for one shape is never laid out in another.** If scenery is baked per screen shape (wide, tall), pick the shape from the size (`StageKind.pick(for: size)`) and load that set.
6. **What the child sees while new art loads.** The worked example captured one flat picture of the old stage just before the size changed, softened it with a small blur, held it under a light veil until the new sheets were decoded, then cross-faded in 0.32 s. Rule: "a turn never shows a bare page". The snapshot function is injected, so the review tool and tests supply their own.
7. **Spare shape.** After the scene has stood complete for 1.5 s, decode the other shape ahead if both fit the memory cap; after a turn, keep the shape just left as the spare; drop the spare when the scene changes. Then a second turn needs no waiting at all.
8. **A turn during a transition** (a journey between scenes): the held picture shows the way as it stood, characters travel on over it, and the arrival still happens exactly once.
9. **Memory after turns:** only the current shape and at most one spare in memory; never a third set.

## Tests

All in the simulated-time harness (`simulated-time-testing.md`), with tiny generated art (8 x 8 px sheets in a temporary folder with a real manifest) so loading is real but fast:

- **Quick turns end where they should** (the regression net): 60 consecutive resizes from a seeded generator (`SplitMix(seed: 3)` in the worked example): every third a random window size (375-1365 x 640-1020 pt), otherwise alternating wide and tall; between turns 0-20 frames of simulated play. After every turn and every frame assert invariants:
  - the right shape is picked for the size;
  - an old-shape stage may only show as a cover under a veil below 1, behind the current one;
  - the stage is complete whenever no transition is running;
  - at most one stage visible (three during a transition).
  Finally resize to wide, wait (real-time ceiling) for the veil to clear, and assert exactly one stage and only one shape's art in memory.
- **A turn on the way still arrives once:** calm and normal x a turn at 10%, 50% and 90% of the journey: exactly one arrival event, final state consistent.
- **A turn is one veil and one swap:** with no real time allowed (`yields: false`), the veil stays up over nothing for 60 frames; then exactly one new stage appears.
- **A turn holds a picture and the spare makes it quick:** snapshot asked for once, cover shown at full alpha while loading, gone after; a second turn completes in the same frame.
- **A turn does not repeat the pick, does not restart the opening, keeps overlays at rest, keeps everybody in view.**
- **Turning while choosing:** loading for the current scene must not unload the scene just chosen, or the door opens onto nothing.
- **Placement and budget tests include turns:** the placement matrix ends with a rotation per scene per screen; the overdraw and warm-up tests include a resize mid-flight.
- **One device-level UI test** visits every scene in both orientations on a simulator, resetting orientation in tear-down.

## Integration loops

Unit-level turns did not find everything. On a simulator the worked example found a crash only with an overlay open during rotation (vertex buffers growing while the GPU read them) and, later, scenery that never loaded after many tablet rotations (decode jobs starving the shared thread pool). Both were proved fixed by scripted loops: a loop that crashed within 12 rotations then survived 30 rounds and 180 rotations; the decode fix survived 60 launches with 360 rotations. Keep such a loop as a manual integration gate (`crash-classes.md`).

## Anti-patterns

- Stretching or letterboxing art made for the other shape "for a moment".
- Re-running entrance animations and sounds on every layout pass.
- A rotation path separate from the window-resize path.
- Rotation handled in the view controller by hiding the scene; the child sees a blank screen, and the scene's state is never tested.
- Testing one rotation; the bugs were in the tenth, at random sizes, mid-transition.
