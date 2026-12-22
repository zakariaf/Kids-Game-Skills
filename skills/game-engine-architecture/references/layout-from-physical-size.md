# Layout from physical size

A small child's finger is the same size on every screen. So targets are specified in centimetres, layout is computed from (size, safe area, points per cm), and a test proves the result on every screen shape the game can be shown on. Example code: `examples/Layout.swift`, `examples/LayoutTests.swift`.

## The function

```swift
public init(size: CGSize, safe: Insets, pointsPerCm: Double)   // returns every frame the scene needs
```

- **Pure.** No device names, no `UIScreen`, no idiom checks, no global state. Rotation, split view, Stage Manager windows and the review tool's canonical sizes all go through the same call.
- **Returns every frame:** tool rows, corner toys, overlay frames, the open-book or menu spreads, and a `PlayArea` (screen, safe area, keep-out boxes, points per cm) that the placement solver and spawn rules use.
- **Touch frames and drawn frames are separate.** On a phone on its side the worked example drew its tools about 30% smaller and stood them on the screen edge, while the touch frames stayed full size. A test asserts every drawn frame lies inside its touch frame.
- **Size classes come from size only:** `isLarge` (short side >= 700 pt), `isPortrait`, `isLow` (a phone on its side: height is precious). Anything else is a smell.
- **Safe-area side insets are made symmetric** (`side = max(left, right)`) so centred things stay centred when the camera housing is on one side.
- **A floor for corner margins** (`max(safe.top, 8)`): a hidden status bar can leave a zero inset; the layout must still keep targets off the glass edge.

## Points per centimetre

iOS reports no physical screen size. The worked example used a lookup:

| Screen | pt per inch | pt per cm |
|---|---|---|
| Phones | about 153-165 | about 60-65 |
| Small tablet (identified by native pixel short side 1488 or 1536) | 163 | 64 |
| Other tablets | 132 | 52 |

`DeviceScale.pointsPerCm(isPad:nativeShortSide:)` is the only place this table lives, with its own test. Brush widths, "living size" of characters, how far a resting palm may drift and similar physical rules all derive from `pointsPerCm`, never from a device name. On Android use `DisplayMetrics.xdpi/ydpi`; on the web there is no reliable physical size, so assume the smallest plausible pt/cm and say so in the design doc.

## The physical floor

The minimum target is an age-band rule and is owned by `child-game-concept` (the worked example, for about age 3, used 2 cm). This skill turns it into points: take the floor in cm times the pt/cm of the densest screen in your matrix, round up, and use that one point value everywhere (`minTarget = 131` in the worked example: the densest screen was a 5.4-inch phone, 375 pt across 1080 px at 476 ppi, about 65.1 pt/cm; 2 cm x 65.1 = 130.1, rounded up to 131). The densest screen can be denser than the coarse lookup above, so compute it from the real screen's points and ppi. A fixed point value means a target never shrinks on a denser screen.

Small deliberate exceptions (a grown-ups' corner at 44 pt, out of a child's way) are listed by name in the test with their own floor. What such a corner guards (settings, a purchase, a sign-in) is out of scope here; use your own skill for it; layout only gives it a frame.

## The device matrix test

Three tests, all pure, all milliseconds:

1. **Named screens, both orientations.** The worked example used 9 phone sizes and 5 tablet sizes, each portrait and landscape: 28 screens. Phones in landscape move the top inset to both sides; tablets keep a small top and bottom inset. For each: every child-facing target is at least the floor both ways, lies inside the safe area (tool rows on a phone on its side may reach the bottom edge), and overlaps no other target. Repeat with the top inset removed (status bar hidden).
2. **Every window a tablet allows.** Sweep widths and heights from the smallest window (375 x 640 pt in the worked example) to full screen in 7 pt steps: about 20,000 layouts, still under a second in release. Report the count and the first five failures.
3. **Structure.** Tools centred; order preserved; a row steps up only where it is too wide; class flags agree with the size.

Each failure message names the frame and the screen ("book: slot 3 leaves the pages on phone 6.1 turned 844x390"), so it reads as a bug report.

Then render a `layout_overlay` shot in the review tool at the canonical sizes with every hit area and keep-out box drawn, and look at it (`render-judge-fix-loop`). The test proves the numbers; the overlay catches "technically valid but ugly".

## Canonical review sizes

Pick four and use them for every shot: tablet wide, tablet tall, phone tall, phone wide (with side insets). The worked example used 2360 x 1640 @2x, its turned twin, 1206 x 2622 @3x (safe top 62, bottom 34) and its turned twin with 62 pt side insets. Every shot renders at all four unless narrowed.

## Anti-patterns

- `if UIDevice.current.userInterfaceIdiom == .pad` inside layout code.
- Targets sized as a fraction of the screen only (`width * 0.1`): too small on a phone, needlessly huge on a tablet. Use a fraction with a physical floor.
- Testing layout on "the simulator I had open". The matrix is the test.
- One frame used for both drawing and touching, then shrinking the drawing on small screens and losing the target with it.
- Hard-coded coordinates in UI tests or review scripts. Find targets through the layout or accessibility frames, so scripts work at every size.
