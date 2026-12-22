# Placement solver: everybody visible, nobody hidden

Whenever the player can put many things into a shared space (characters they draw, stickers, animals, blocks), the game has to decide where each one stands so that no face is hidden, no character stands behind the UI, and nobody is cut by the screen edge, on every screen shape and after every rotation. Do it with a pure solver, not with physics or ad hoc nudges. Example: `examples/Seating.swift`.

## Inputs

- A `PlayArea`: screen, safe area, keep-out boxes (tool rows, corner toys), points per cm. Optionally a ground band (front and back edge of the floor at each x) where things stand rather than float.
- Per guest, in points at full size relative to its own origin: `body` (what is painted), `full` (reach with limbs at rest), `face` (must never be covered), and a `wish` (where it was made or where it stands now). Flags: `stays` (pinned this time, mid-act) and `isNew` (just arrived).

## The method

1. **Candidate spots per guest:** a grid of 22 columns across the usable width by a few rows, plus rows that just clear each keep-out box, plus the wish itself. Reject spots outside the safe area, off the ground band, or touching a keep-out box.
2. **Pair trouble** (1 is the most that is still all right): the larger of (share of one body under the other / `sliver`) and (share of one face inside the other's reach / `brush`). Worked example: `sliver` 6%, `brush` 12%. Bounding boxes are bigger than what is painted, so a small share is invisible.
3. **Pair cost:** above trouble 1, a large constant plus trouble (never acceptable). Below it: a little for trouble, more for reach overlap, a bonus for free air up to a comfort distance (22% of the short side), and an extra cost for standing directly above another (it reads as standing on its head).
4. **Guest cost at a spot:** distance from its wish (staying put is cheap; newcomers move more freely) plus the pair costs with everybody else, plus a penalty for crossing a neighbour's path on the way. Prune: stop summing once the cost exceeds the best so far.
5. **Settle by best response:** in a fixed order (newcomers first, then by index), each guest takes its cheapest spot given the others; repeat until nobody moves, at most 6 rounds. The fixed order makes the result deterministic.
6. **Two starting layouts** per scale: everybody at their wishes, and everybody side by side in a line. Take the first plan whose worst pair trouble is at most 1.
7. **Shrink steps, not overlap:** if nothing fits at full size, try again at `[1, 0.92, 0.84, 0.76, 0.68, 0.6]`. Things get smaller one step at a time, and only when they must.
8. **Never fail:** if nothing fits even at the smallest step, return the least bad plan with `fits == false`. If a guest has no free spot at all (a tiny window), use `PlayArea.home(near:reach:)`: the nearest on-screen spot clear of keep-outs, so it is at least visible.

## When it runs

At the discrete moments that change who is where: a new guest, one leaving, an arrival in a new scene, a rotation or window resize. Not every frame. The scene then walks each guest to its seat (motion is `motion-and-character-life`'s; the walker does not know about seats, the solver does not know about walking).

Idle wandering uses `stroll`: up to 12 random candidates from the guest's free spots between 12% and 75% of the short side away, each needing a free path (6 samples along the way). Randomness comes from a `SeededRandom` passed `inout`, so a test with a fixed seed sees the same stroll.

## Cost

With up to 8 guests, about 150 candidates each, 2 starts, up to 6 rounds and up to 6 scales, the worst case is a few hundred thousand box comparisons; with pruning and early exit it ran without a visible hitch in the worked example. If your counts are larger, run it off the main thread on a copy and apply the plan next frame.

## The test

Pure model plus real scene (the worked example ran this in the world tests with real scenery and imitated drawings):

- For 1...N guests (N = the crowd limit) x every scene x several screen shapes including the tightest (phone on its side, small phone with no insets):
  - all made in the same spot "the way a small child does it",
  - then after a scene change,
  - then after a rotation.
- Assert after settling: at most 3% of anybody's painted area under another; no face under a neighbour's paint or limbs; no face behind a keep-out box; nobody cut by the screen edge; every guest within a small gap of the others (20 pt) so the crowd reads as a group.
- Failure messages list every fault with ids, positions and seats.

## Variations

- Floating or swimming scenes: no ground band; candidates cover the whole safe area.
- Depth: scale with distance from the front of the ground band (1 at the front, 0.85 at the back in the worked example).
- A crowd limit from area, not from a device: `clamp(width * height / 65000, 4, 8)` in the worked example. When the limit is reached, the least recently touched guest leaves somewhere kind (into a book, home); never a deletion the child sees as loss. The policy is `child-game-concept`'s.

## Anti-patterns

- Physics separation (push apart every frame): jittery, never settles on small screens, and faces still end up behind UI.
- Overlap allowed "for now" and fixed by z-order: the child cannot find their creation.
- Device-specific seat tables.
- Solver reading node positions from the scene: give it values, take back values.
