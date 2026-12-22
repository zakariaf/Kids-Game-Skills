# Directors and cues

A **director** is the choreography of one scene event, written as pure functions of time. Header comment worth copying into your own module:

> Every choreography is a pure function of time in milliseconds. The scene advances `ms`; tests and strips sample it. Nothing here blocks touch: any director can be dropped or restarted at any moment. `calm: true` gives the Reduce Motion version. Characters' own poses belong to the animator.

## Shape of a director

One enum (no cases, used as a namespace) per event. It exposes:

| Member | Meaning |
|---|---|
| `total`, `calmTotal` | Length in ms, normal and calm |
| `cues`, `calmCues` | Sorted `[TimedCue]`: sound, haptic, voice at ms |
| one function per track | `f(ms) -> Double` in 0...1 (or a stated range), or `f(ms) -> SomePose` for a small struct of related values |
| input moments | Extra parameters: `away`, `index`, `from`/`to`, `calm` |

```swift
public enum ArrivalDirector {
    public static let total = 1800.0, calmTotal = 900.0
    public static let cues: [TimedCue] = [...]
    public static func height(_ ms: Double) -> Double { ... }     // 0 on the ground
    public static func squash(_ ms: Double, calm: Bool = false) -> Double { ... }
    public static func light(_ ms: Double, calm: Bool = false) -> Double { ... }
}
```

See `examples/Director.swift` for a complete one.

Good tracks to split out: camera depth or position, light blend, focus (soft twins), world hush (dim and quiet), scale of a prop, a body's rig change (`dress`: old limbs fold, new ones grow), per-member stagger (`leapDelay(index)`).

### What a director does not do

- It does not write a character's pose. It hands the character's animator inputs (velocity, `isAsleep`, `calm`, `attention`, an act to play) and, at most, one named post-modification in the body's funnel (a ride offset during a journey). See `one-owner-per-body.md`.
- It does not read a clock, `Date`, a frame counter, or a global "reduce motion" flag. `calm` is a parameter.
- It does not block input. Touches keep working during every director; a director can be dropped mid-way and its world restored.

## Input moments are parameters

When a curve depends on something the child did, pass the moment in:

```swift
/// The finger lands at 0; `away` is when it leaves the rim (`.infinity` while it is still inside).
static func pose(_ ms: Double, away: Double, calm: Bool = false) -> PressPose {
    // The press always finishes, however quickly the finger leaves;
    // the way back starts from wherever the prop is then.
    let back = max(away, 90)
    let down = track(min(ms, back), [Key(0, 0), Key(90, 1, .outQuad), Key(220, 0.86, .inOut)])
    let press = down * (1 - springFrom(ms, at: back, response: 0.40, damping: 0.36))
    ...
}
```

Why it matters: the lint table can then sample the same track for `away` in `[20, 60, 150, 260, 6000]` ms, which covers a flick, a tap, a press, and a hold, each one proven not to jump. The `max(away, 90)` line is the "press always finishes" rule: a 20 ms tap still gets the full squash.

Other input moments: the index of a member in a crowd, where a journey starts and ends, when a slow resource finished loading (the gather holds until the body is ready, then the pop comes later), the moment a string snapped (passed by the hand, not the clock).

## Cues are data

```swift
public struct TimedCue: Equatable, Sendable {
    public var ms: Double
    public var sound: SoundCue?
    public var haptic: Haptic?
    public var voice: VoiceLine?
}
```

- Sounds, haptics and voice lines are enums (`SoundCue`, `Haptic`, `VoiceLine`); file names derive from the case so a test can assert every file exists (owned by `sound-music-and-voice`).
- `index: 0` on a sound can mean "the caller picks the take" (each character's own giggle), resolved by the scene.
- A voice line whose timing depends on another track can be a separate constant (`voiceAt = 1420`) so the scene speaks it with the right words; it is still checked to be inside `total`.
- The calm version has its own cue list. Cues follow the calm face, not the normal motion: no landing thud where nothing lands.
- Cues can depend on input moments too (`cues(from:to:)`): water sounds only on the way into the water place. The worked example's judge caught a splash, thud and bubbles playing on a journey that ended on dry ground; read the event log for this.

### CueTrack: emit once as time passes

```swift
struct CueTrack {
    private let cues: [TimedCue]
    private var next = 0
    init(_ cues: [TimedCue]) { self.cues = cues.sorted { $0.ms < $1.ms } }
    mutating func due(_ ms: Double) -> ArraySlice<TimedCue> {
        let from = next
        while next < cues.count, cues[next].ms <= ms { next += 1 }
        return cues[from..<next]
    }
}
```

Each running event owns its own `ms` counter and its own `CueTrack`. Each frame: `ms += dt * 1000`, then send everything in `track.due(ms)` to the effects sink (one delegate, owned by `game-engine-architecture`). A 100 ms hitch fires every cue in between, in order. Never compare `ms == 560`.

Shared levels: when several instances of an event overlap (two births at once), a cue that marks a world state (the hush going up) plays only when that state rises from zero. Keep that state as one shared level in the scene, not one per instance.

## Restart, drop and overlap

- **Restart**: set the event's `ms` back to 0 and make a new `CueTrack`. Decide per event whether a second request restarts it, extends it, or is queued.
- **Drop**: remove the event state; the world's tracks return to rest through their own end keys, or the scene snaps them only if the values already equal rest (assert this in a test).
- **Overlap limits**: cap how many of an expensive event can run at once (the worked example allowed at most 2 concurrent births, at least 0.4 s apart) and queue the rest.
- **Serialise lessons**: if an event teaches something, the next one of its kind waits until the first is fully seen (rule owned by `child-game-concept`).

## Two clocks, one length

The world's timeline for an event and the body's act for the same event run on separate counters. Assert they agree:

```swift
#expect(abs(Double(CritterAnimator.length(of: .arrive)) * 1000 - ArrivalDirector.total) < 0.01)
```

In the worked example this test was written before the engine change and failed until the body's act lengths matched the new birth and mix timelines; from then on it kept the two owners of one clock together. Without it, the world can finish an event while the body is still mid-act, or the reverse.
