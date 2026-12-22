# Stream table and gates (Part B, B5)

Copy into `DESIGN.md` under B5. Replace angle-bracket placeholders. Every file or folder in B1 must appear in exactly one "Files owned" cell. Stream names here are a common starting split; merge or split them to fit your game.

| Stream | Files owned | Needs from others | Starts |
|---|---|---|---|
| 1 Core | `<pure core folder>`, its tests | nothing | at once |
| 2 Hero look | `<shader or art files for the hero unit>` | `<data layout from stream 1, by section>` | at once; waits for `<marker file>` before `<part>` |
| 3 Motion | `<timelines, layout, rules folder>`, its tests | shared vocabulary (B2) | at once |
| 4 Art bake | `<art tool folder>` | manifest fields (B4), palette (A3) | at once |
| 5 Sound bake | `<sound tool folder>` | sound and bed case names (B2, A6) | at once |
| 6 Scenery | `<stage, art store, quality, scenery shader, opening, ending files>` | manifest, motion signatures | at once |
| 7 Play | `<scene, props, characters, lesson effect, overlays>` | signatures in B3 | logic at once; look tuning after the hero gate |
| 8 Shell | `<app target folder>`, `<grown-up screens>`, `<project file>` | scene and sink signatures | at once |
| 9 Proof | `<review tool folder>`, acceptance run | scene public API, shot list (B4) | at once; close-up shot first |

Ownership rules (paste into B0 if not there):
- Touch only the files your stream owns; never edit another stream's file; report a persistent break in it.
- Do not change a public signature others use unless you add a compatible overload.
- The tree compiles after each save. Re-read a file before editing it.

Ordering:
- `<stream>` does `<change>` first and writes `<marker file>` when done; `<stream>` starts with `<independent part>` and waits for the marker.
- Two tracks run side by side: the hero track (streams 1, 2, the close-up shot, the hero gate loop) and everything else.
- `<large stream>` runs a core agent first, then `<n>` sub-streams in parallel: `<sub-stream: files>`.

## Hero gate

**Gate G1, `<hero unit>`.** Streams `<1, 2>` and the `<close-up shot name>` of stream 9 go first. The shot from the shipping pipeline is laid beside `<target still>` at full size and at crops of `<edges, crossings, face, limbs, material>`. It passes when:
- `<criterion a judge can see, e.g. "edges follow the stroke direction">`
- `<criterion, e.g. "a later stroke visibly lies over an earlier one with no seam">`
- `<criterion, e.g. "reads as the bible's material, not plastic">`
- a stranger would say the new frame is as good as the target or better.

Stream 7 may write logic but does not tune looks until G1 passes. Budget three judged rounds. If it fails twice, the fix is `<more resolution / a better method>`, not a different look.

## Unseen-moments gate

**Gate G2, the unseen moments.** Before sign-off, someone looks at frames of `<every strip and shot with no target still: transitions, opening, ending, lesson moment, overlays, grown-up screens>` next to the target stills and says each belongs to the same world. Findings become checks in Part C under "added after the art review".

## Integration

One integrator owns the whole tree after the streams: assets, tests, a build with zero warnings, every review shot rendered and looked at, the app run on both device classes in both orientations, and a status for every Part C check (passed, failed, not checked and why).
