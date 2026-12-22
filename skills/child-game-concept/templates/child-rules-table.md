# Child rules, as constants

Copy into the design document (Part A, see `game-design-doc`). One row per rule. Every number has a constant name the code uses, and a status. Where a number appears here, the code uses that number; tests assert against the same names.

Status: `proven` = built and judged in a shipped game (the ages 3-5 values come from the Scribble Friends worked example); `guidance` = not yet proven by a built game; `changed` = differs from the default, with the reason in the Why column.

**Every game**

| Rule | Constant | Ages 3-5 default | Ages 6-9 starting point | This game | Status | Why |
|---|---|---|---|---|---|---|
| Gestures with meaning | `gestures` | tap, drag | tap, drag, plus named extras taught in the world | | | |
| Minimum hit area (physical) | `minTargetCm` | 2.0 cm each way on the tightest screen | 1.5 cm frequent controls, 2.0 cm hurried ones | | | |
| Minimum hit area (points, tightest screen) | `minTarget` | 131 pt | derived | | | |
| Points per cm | `pointsPerCm(device)` | lookup by native short side (about 64 phones and small tablets, 52 large tablets) | same | | | |
| Fingers acting at once | `maxFingers` | 5, over all tools; more ignored | 5 | | | |
| Cancelled touch | `cancelIsLift` | true | true | | | |
| Palm radius (no control) | `palmControlRadius` | 45 pt | same | | | |
| Rest: still distance | `restStillCm` | 0.8 cm | same | | | |
| Rest: time | `restAfter` | 1.5 s (3 s on a top control) | same | | | |
| Rest: edge band | `restEdgeCm` | 1.2 cm | same | | | |
| Tap slop | `tapSlopCm` | 0.8 cm | same | | | |
| Slow tap on controls | `slowTap` | 3 s | 3 s | | | |
| Lift answers within | `answerWithin` | 50 ms | 50 ms | | | |
| Overlay haste | `overlayIgnore` | 500 ms | 500 ms | | | |
| Failure | `hasFailState` | false; no score, timer, lives, lock, text | light goals; soft instant retry; creations never lost | | | |
| Text in the child's world | `childText` | none (at most one small label by the grown-ups' entrance, in the world's material) | short words, always with voice | | | |
| Voice repeat gap | `voiceRepeatGap` | 20 s | 20 s | | | |
| Voice queue | `voiceQueue` | one plays, at most one waits | same | | | |
| Loudest sound | `maxAboveBed` | bed + 10 dB | bed + 10 dB | | | |
| Unasked sounds | `unaskedSounds` | only opening, ending, the return from an ending | same, plus level start | | | |
| Idle demonstration | `idleAfter`, `idleEvery` | 8 s, 20 s, silent | per game | | | |
| Session limit (optional, set by a grown-up) | `sessionDefault`, `activeWindow`, `idleReset` | 15 min (5/10/15/off), touch in last 30 s, reset after 30 min | 10-20 min, natural break points | | | |
| Answer during an ending | `endingAnswerEvery` | one small answer per 4 s at most | same | | | |
| Orientation | `orientations` | both; rotation = every finger lifts | both | | | |
| Calm variants | `calmVariants` | one per big moment | same | | | |

**When the verb makes marks or spawns things** (drawing, painting, planting, placing many pieces). Skip these rows if it does not. "Tool radius" is the radius of whatever the finger draws or places with.

| Rule | Constant | Ages 3-5 default | Ages 6-9 starting point | This game | Status | Why |
|---|---|---|---|---|---|---|
| Palm radius (no mark) | `palmRadius` | 48 pt, until it travels 2 tool radii (worked example: brush radius) | same | | | |
| Rest: mark fades | `restFade` | 0.3 s | same | | | |
| Grouping window | `groupWindow` | 0.9 s, within one tool radius (worked example: brush radius) | per verb | | | |
| Results apart / at once | `resultGap`, `maxConcurrent` | 0.4 s, 2 (worked example: births) | per verb | | | |

## Code sketch

Engine-agnostic idea, shown in Swift. Keep the table in one pure module that layout, input and tests all import; no UI framework in it.

```swift
/// Child rules. Values mirror the rules table in DESIGN.md, row for row.
enum ChildRules {
    static let maxFingers = 5
    static let minTargetCm: Double = 2.0
    static let tapSlopCm: Double = 0.8
    static let restStillCm: Double = 0.8
    static let restAfter: Double = 1.5          // seconds
    static let restEdgeCm: Double = 1.2
    static let palmControlRadius: Double = 45   // points
    static let slowTap: Double = 3.0            // seconds
    static let answerWithin: Double = 0.050     // seconds
    static let overlayIgnore: Double = 0.500    // seconds
    static let voiceRepeatGap: Double = 20      // seconds
    static let endingAnswerEvery: Double = 4.0  // seconds

    // only when the verb makes marks or spawns things
    static let palmRadius: Double = 48          // points
    static let groupWindow: Double = 0.9        // seconds

    /// Physical rules become points per device, never device names.
    static func minTarget(pointsPerCm: Double) -> Double { minTargetCm * pointsPerCm }
}
```

Tests that read the same names:
- Layout: every child hit area is at least `minTarget(pointsPerCm:)` both ways on every supported screen size in both orientations, none overlap, all inside the safe area.
- Input: a pure finger state machine tested for palm, rest, sixth finger, cancel, slow tap (see `references/ages-3-5.md`).
- Timing: a simulated-time play test asserts the first visible answer to a lift within `answerWithin`, and that overlays ignore touches earlier than `overlayIgnore`.
