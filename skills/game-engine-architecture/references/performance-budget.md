# Performance budget

Write the budget down as a table before measuring anything, with an honest status line, a slack row, caps in units the code can compute, quality tiers chosen once, and the order of sacrifices agreed in advance. A child's game that drops frames reads as broken; one that runs hot drains a parent's battery during a car ride. Shader-level costs (overdraw, ops per shader, texture decode) are measured as described in `shaders-and-rendering`; this file owns the frame-level budget they fit into.

## 1. Name a target device and a floor

The weakest device you support, its memory, and the frame rate. Worked example: an entry-level tablet with an A13 chip and 3 GB, 60 fps.

## 2. Split the frame

A table per processor, every row a system, plus slack. Worked example (60 fps, target tablet):

| CPU main thread | ms | GPU | ms |
|---|---|---|---|
| Touch handling and painting | 1.0 | Scenery | 3.5 |
| Animators and walkers | 0.5 | Characters | 2.5 |
| Engine update and actions | 2.5 | Wet paint | 0.5 |
| Slack | 2.0 | Tools and toys | 0.5 |
| | | Particles | 0.5 |
| | | Slack | 1.5 |
| **Total** | **6.0** | **Total** | **9.0** |

6.0 + 9.0 = 15 ms of the 16.7 ms frame at 60 fps; the rest is system and compositor headroom.

Why split: a single "16 ms" target hides which stream is over. Each builder owns a row; slack is not a row anybody owns.

## 3. Caps in computable units

Every cap is a number the scene computes itself, so tests and the review tool read the same value:

- **Overdraw** in screens (sum of drawn quad areas / screen area): at most 3.5 at rest, 6 at any moment of a fade, journey or turn in the worked example. Renderers shade the whole quad, so empty pixels count; a layer counts twice while cross-fading.
- **Draw calls** (120), **nodes** (400), **particles** (60 at the top tier).
- **Texture memory** follows from overdraw when art is decoded at screen pixels times render scale: 110 MB per scene on the largest tablet, 220 MB during a transition (two scenes), app peak 400 MB. A memory model computed from the asset manifest (width x height x 4 per sheet) lets a test check the cap before decoding anything.
- **Loading:** first frame under 1.5 s; a tap that starts a transition to camera movement under 1.2 s; something alive on screen while waiting.
- **Off-main work:** character generation budgeted at 35 ms off the main thread on the target tablet (a budget, not measured on a device); a generator change may cost at most +4 ms against the Mac baseline, enforced by a test over 312 generated inputs.
- **Size:** art about 70 MB, audio about 30 MB, app under 130 MB (worked example).

A test samples overdraw every frame through overlays, transitions and a turn, and reports where the peak happened ("peak 6.4 at turn during journey").

## 4. Quality tiers, chosen once at launch

```swift
public static func detect(memoryBytes: UInt64, nativeScale: CGFloat, isPad: Bool) -> Quality {
    switch Double(memoryBytes) / 1_073_741_824 {
    case 5.5...:    Quality(tier: .high, renderScale: nativeScale,           maxCritters: 6, extras: true,  particles: 60)
    case 3.5..<5.5: Quality(tier: .mid,  renderScale: min(nativeScale, 2),   maxCritters: 6, extras: true,  particles: 40)
    default:        Quality(tier: .low,  renderScale: min(nativeScale, isPad ? 1.5 : 2), maxCritters: 5, extras: false, particles: 30)
    }
}
```

- Pure function of reported values, so tests construct any tier (`detect(memoryBytes: 8 << 30, ...)`).
- Thresholds sit below marketed sizes: devices report a little less memory than they are sold with.
- Chosen once and passed into the scene's config. Never switched mid-play: a visible quality change in front of a child is worse than a steady lower tier.

## 5. Agree the cut order before you need it

If the target misses 60 fps, cut in this order (worked example): drop the near plane's shadow; bake sleeping characters to one texture each; merge plane shadows into the scenery sheets; lower the character count to 4. Deciding in advance stops a late panic from cutting the thing the game is about.

## 6. Verify the load-bearing assumptions on a device early

List the two or three things the design leans on that only hardware can confirm (worked example: a lower `contentScaleFactor` is honoured; warp geometry works on a sub-rectangle of a texture) and check them in the first week, not at the end.

## 7. Be honest about where numbers come from

- **Mac numbers are a lower bound only.** A Mac GPU and CPU are much faster than the target tablet, and a loaded Mac is noisy. The review tool stamps its `timing.txt` with "A lower bound only; never quote these as tablet performance", and flags lines with loud tags (`OVER 3.5`, `NO ART, numbers mean nothing`).
- **Device-only checks are stated as such** in the acceptance list and the status line, not faked. Worked example: at least 58 fps average and no frame over 33 ms with 5 characters and 5-finger painting for 60 s; peak memory under 400 MB over three transitions; longest frame under 25 ms in the first minute; cold launch to first frame under 1.5 s. Status: "None of this is measured on a device yet."
- Measure on device with Instruments (Time Profiler, Metal System Trace, Allocations) and write the results back into the table with the device and date.

## Anti-patterns

- "We'll optimise later" with no table: every stream assumes the slack is theirs.
- A budget in ms only, with no computable caps: nothing to test until a device is in hand.
- Quoting Mac frame times as device performance.
- Tiers keyed on device model names; a new device falls into no tier.
- Adaptive quality that changes resolution mid-scene.
- Copying the worked example's numbers for a game with a different look and load: write your own table from your own scenes.
