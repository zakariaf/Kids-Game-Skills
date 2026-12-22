# Warm-up, shader pools and the tests that prove them

Three problems, one discipline: **every shader instance the game will ever draw with exists before the first moving frame, has drawn once on a still page, and has room for the busiest frame.** Then tests prove it.

## Problem 1: first-use compile hitches

SpriteKit compiles an `SKShader` the first time a sprite draws with it. In the worked example a first-ever compile blocked for 200-415 ms on a Mac; later compiles of the same shader took about 1 ms. A child taps, a new character appears with a new shader, and the whole game freezes for a third of a second.

**Fix.** On the first page, add one tiny sprite per shader instance (2 x 2 points, alpha 0.01: a node at alpha 0 is not drawn and warms nothing), keep the page still for a few frames (3 in the worked example), then remove the probes. The opening waits for this; show something calm and static meanwhile. First-install compile can take longer (the worked example budgeted up to 3 s on device); the still page absorbs it.

## Problem 2: the vertex-buffer growth crash

From the worked example's code comment, condensed: SpriteKit keeps every shader attribute in a buffer with a place for each vertex of the frame. When a frame has more vertices than ever before, the buffer doubles. If the GPU is still reading the buffer at that moment, SpriteKit writes past its end. The result is a crash on the busiest frame of play (a big crowd, an overlay, a device turn), the hardest kind to reproduce.

**Fix.** On the first frame nothing is being read. Draw, in the same frame as the shader probes, one mesh with more vertices than any later frame will have. That makes all the room up front.

- The mesh: a 2 x 2 sprite with an `SKWarpGeometryGrid` of 40 x 40 and `subdivisionLevels = 1`. The destination positions are the source positions times 0.9, because SpriteKit skips a grid that moves nothing.
- What counts (measured on macOS by watching the buffers): a plain sprite takes one place; a warped sprite one place per grid cell, whatever its subdivision, though a single warp needs all its subdivided cells at once.
- The worked example's numbers: 40 x 40 at subdivision 1 = 1,600 places counted by cells, or 6,400 counted fine (each cell split into 4); the fullest frame seen took about 770 by cells and about 2,820 fine (counting subdivided cells and parts that do not show). The room cost about 16 MB on the Mac.
- **Rule: room at least twice the fullest frame**, both ways of counting: `most.cells * 2 <= grid * grid` and `most.fine * 2 <= (grid * grid) << (2 * subdivision)` (`WarmUp.room` gives both). 770 x 2 <= 1,600 and 2,820 x 2 <= 6,400 in the worked example.

The room belongs to each shader instance. That is why the warm-up list must hold these very instances, not copies, and why a shader created later has none.

## Problem 3: instances made during play

Uniforms live on the `SKShader` object (`spritekit-gotchas.md` item 8). The tempting fix for "this stage needs different uniforms" is `SKShader(source:)` on the spot. That instance compiles mid-play (problem 1) and has no vertex room (problem 2).

**Fix: a fixed pool, made once, warmed with everything else.** See `examples/ShaderPool.swift`.

- Size it from the worst moment, then double: the worked example's transition shows the old stage, the new one and one passed on the way, plus two seams. Pool: 6 stage instances and 2 seam instances, "twice the stages, because one that has just left may live until the end of the frame".
- Lend by handing out a `Loan` object; the slot is free again when the borrower drops it (tracked by a weak reference, so there is no "return" call to forget).
- When the pool runs dry, `assertionFailure` in debug (the test suite catches it) and fall back to a new instance in release (it works, just without the guarantees).
- A borrower finds the uniforms as the last one left them: every borrower sets every uniform it reads. In the worked example a stage set all its uniforms; a seam (which reads only the stage size) set only that.
- Everything that differs per sprite goes in attributes, so most shaders never need a pool at all: one instance for every character's body, one for every eye, one for every mouth.

## The still first page

```swift
override func update(_ t: TimeInterval) {
    if warm.holdFrame() { return }      // nothing moves until every shader is ready
    ...
}
```

`examples/WarmUp.swift` has the full helper: it adds the mesh and probes, counts still frames, removes them, and exposes `isWarm` for the opening to wait on. The scene keeps one list, `allShaders`, of every instance: character shaders, scenery pool, seam pool, any one-off shader (an opening effect, a transition wipe). The warm-up and the tests read that same list.

## The tests

All three live in `examples/ShaderProbeTests.swift`.

### 1. Every shader compiles (with a negative control)

Render a 64 x 64 striped sprite offscreen (`SKRenderer` into a Metal texture) once without a shader ("bare") and once per shader. A shader is **dead** when its render is all 255 or identical to bare.

The negative control comes first: render `SKShader(source: "void main() { this does not compile }")` and expect it to be judged dead. If it is not, the probe has stopped working (a renderer change, a wrong pixel format, a background that is white) and every other check would pass vacuously.

Set real attribute values on each probe sprite. Unset attributes read as zero, and a black ramp on a black background can look dead (or, worse, a broken shader that draws black can look alive).

### 2. A facing pixel shows base

Render the ramp shader on a flat normal map under two different light directions and compare the centre's mean colour with the ramp's base colour, typed again in the test (a check must not read the numbers it checks). Tolerance about 3 % per channel. This pins front-facing normalisation, the signed-byte zero and the premultiplied-alpha handling in one go. While this skill was written the example shader passed to the byte.

### 3. Room for the fullest frame, and nothing cold in play

Needs the game's simulated-time harness (game-engine-architecture):

- **Fullest frame.** On every screen shape, play the moments that put the most vertices on screen: the biggest crowd all animating, every overlay open, a page turn, a transition, a device turn in the middle of one. Count places every frame (`WarmUp.places(in:)`: cells as SpriteKit counts today, and fine cells as it might if subdivision counted). Expect `most.cells * 2 <= WarmUp.room.cells` and `most.fine * 2 <= WarmUp.room.fine`, and print where the peak happened.
- **Nothing cold.** Walk the node tree every 0.1 s through the opening, every transition (with a device turn) and every overlay. Any sprite whose shader is not in `allShaders` fails the test, listing the shader's attribute names so you can find it.

## Device-only checks

The buffer counts and compile times above were watched on a Mac. They bound the problem; they do not prove a device. Before release, on the slowest supported device: cold launch to the first moving frame within your budget, no hitch during the first minute of play, and a run through the fullest moments without a crash. State these as device-only checks in the design doc rather than claiming them from the Mac.
