# GPU budget: overdraw, shader cost, texture memory, decoding

The rendering share of the frame. The overall frame budget (CPU and GPU split, quality tiers, cut order, device-only checks) is owned by game-engine-architecture; this file gives the rendering numbers that feed it and the way to measure them.

Honesty first: numbers measured on a Mac are a lower bound only. Write them down as such and never quote them as device performance. The worked example stamped its timing file with exactly that sentence.

## 1. Overdraw in screens

**Definition.** Sum of the on-screen quad areas of all scenery sprites (including their shadow sprites and soft twins while visible) divided by the screen area. Unit: screens.

**Why quad area and not visible pixels.** SpriteKit shades every pixel of the quad, transparent ones too (`spritekit-gotchas.md` item 7). A ring of hills around an empty sky costs its whole rectangle. Counting only visible pixels hides exactly the waste you need to see.

**Who computes it.** The scene itself, as a property (`overdraw`), so the tests, the review tool and a debug overlay read the same number. `examples/OverdrawMeter.swift` has the function. Count a rotated quad with its own area, not its bounding frame's, and only the part that lies on screen.

**Budgets (the worked example's, as guidance).** At most 3.5 screens of scenery at rest; at most 6 at any moment of a fade, transition or device turn. A sheet counts twice while it cross-fades to its soft twin, which is why focus changes fade plane by plane (back to front, about 60 ms apart) so only one or two planes are doubled at once. Characters, particles and overlays are budgeted separately in milliseconds.

**Test.** Sample overdraw every frame through the busiest moments (every overlay, every transition, a device turn), keep the peak and the label of where it happened, and fail above the cap. A test that samples only at rest misses the transition spike.

**What brings it down**, most effective first:

1. Crop every sheet to its ink box at bake time (alpha above a small threshold, padded for blur, snapped to an 8 px grid so half- and quarter-size copies keep whole even sizes).
2. Cut ring-shaped or L-shaped sheets into edge strips.
3. Merge sheets that never move against each other into one per plane (their mutual shadows bake in).
4. Cross-fade soft twins plane by plane, not all at once.
5. Opaque far layers drawn first with no blending where the engine allows it.

## 2. Shader cost

Budget per shader kind, by how much of the screen it covers. The worked example's figures:

| Shader | Covers | Budget |
|---|---|---|
| Scenery sheet (tint, moving beam, vignette, optional caustics) | the screen several times over | 1 texture read, about 25-30 operations, no loops |
| Character body (ramp material, brush detail, wet front) | a minority of the screen | 2 reads, 100-150 operations, no loops, no dependent reads |
| Eyes, mouths, limbs (analytic) | small quads | 0-1 reads |

Rules of thumb:

- A shader that covers the screen pays its cost times the overdraw. Keep it cheap and return early on empty pixels.
- Fine detail is faded by on-screen size (`ramp-shading.md`), which also saves the cost of computing invisible octaves when a branch can skip them.
- Measure GPU time per frame in the offscreen review tool (`gpuEndTime - gpuStartTime` of the command buffer) and write it next to each shot. A Mac number is a lower bound; still, a jump between two builds is a real regression.

## 3. Texture memory from decode size

**A texture costs width x height x 4 bytes once decoded**, whatever its file weighs. A 300 KB HEIC can be 30 MB on the GPU.

- **Decode at the pixels it will be drawn with**: on-screen points times the render scale, not the art's source resolution. ImageIO's thumbnail decode does this in one step (`kCGImageSourceCreateThumbnailFromImageAlways`, `kCGImageSourceThumbnailMaxPixelSize`, `kCGImageSourceShouldCacheImmediately`). Never ask for more pixels than the file has: ImageIO logs an error; clamp to the file's own size.
- Then memory follows the overdraw cap: 3.5 screens of scenery at screen resolution is a fixed number of bytes per place.
- **Plan before decoding**: compute bytes from the bake manifest (`w * h * 4` for each sheet and shadow at the decode scale) so a test can check a place's memory cap without loading any art (`OverdrawMeter.plannedBytes`).
- **Lifetimes**: give every loaded set an explicit preload and unload. The worked example kept at most two places in full (the one shown and the one being travelled to) and quarter-size soft twins of every place for good (about 15 MB in all), which stand in while full sheets load.
- Opaque far sheets can be baked at half resolution and decoded without alpha.
- The worked example's figures (estimates, from its design doc, for its biggest tablet): about 110 MB per place in full, 220 MB during a journey between two places, app peak budget 400 MB. Yours will differ; the method carries.

## 4. Decoding without hangs

Decode off the main thread, a few at a time, **on your own queue**, never on the language's shared task pool.

Why: ImageIO's HEIC decoder blocks its thread and waits for threads of its own. In the worked example, overlapping decodes on Swift's shared concurrency pool (a few quick device turns, each starting a load) took every thread, and no picture ever came again: a permanent hang, not a slowdown.

```swift
/// One queue for all decodes; ImageIO needs threads of its own, so never use the shared pool for this.
private nonisolated let decoder: OperationQueue = {
    let q = OperationQueue()
    q.maxConcurrentOperationCount = 3
    q.qualityOfService = .userInitiated
    return q
}()

private nonisolated func decode(_ jobs: [Job]) async -> [String: CGImage] {
    await withTaskGroup(of: (String, CGImage?).self) { group in
        for j in jobs {
            group.addTask { [decoder] in
                (j.name, await withCheckedContinuation { c in decoder.addOperation { c.resume(returning: Self.image(j)) } })
            }
        }
        return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
    }
}
```

Around it:

- A second request for the same set awaits the same task (keep a dictionary of in-flight loads), so quick repeated taps do not start duplicate decodes.
- Upload decoded textures with `SKTexture.preload` before showing them.
- The camera or transition waits for "ready" with something alive on screen (a breathing prop, a gently swinging sign), never a blank frame.
- A missing file is a clear pixel, never a crash.
- One full-size HEIC sheet took about 196 ms to decode on the worked example's Mac. Budget loads in hundreds of milliseconds and hide them behind motion.

## 5. Draw calls and nodes

SpriteKit batches sprites that share a texture atlas, shader and blend mode. Per-sprite attributes keep the shader shared, so a crowd of differently coloured characters stays in few batches. The worked example's caps: 120 draw calls, 400 nodes, 60 particles. Count them in the review tool and in a test; do not guess.

## What to hand to game-engine-architecture

A short table for the design doc's performance section: overdraw cap at rest and in transitions, per-shader budget, texture memory per place and at peak, load time target, draw call and node caps, and which of them are Mac-measured lower bounds versus device-verified.
