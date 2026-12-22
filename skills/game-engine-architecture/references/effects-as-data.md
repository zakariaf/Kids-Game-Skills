# Effects as data: one sink for everything outward

The game world never plays a sound, buzzes a motor, speaks a line or writes a file. It emits a plain value (a sound cue, a haptic, a voice line, an event, a state snapshot) through one protocol. The app implements that protocol with real audio and haptics; tests and the review tool implement it by recording. Template: `templates/WorldDelegate.swift`.

## Why one sink

- **Tests get an oracle for free.** "The hush plays only when the crowd's hush rises from zero", "two voice lines never overlap", "arriving fires `placeChanged` exactly once even if the device turns on the way": each is an assertion on the recorded log, with no audio running.
- **Review films get an event log for free.** The review tool's sink writes `events.txt` (`  12.40  sound pop_2 gain 1.0`), so a judge can check that sound lands on the frame it should without rendering audio (`render-judge-fix-loop`).
- **Porting and swapping are cheap.** A different audio engine, a different haptics API, muted mode, or a platform without haptics is one new implementation of the protocol.
- **Layering holds.** The world module needs no audio framework, so it stays testable on macOS (`layering.md`).

## Shape of the protocol

```swift
@MainActor public protocol WorldDelegate: AnyObject {
    func play(_ cue: SoundCue)
    func setBed(_ bed: Bed, fade: Double)          // seconds
    func speak(_ line: VoiceLine)
    func haptic(_ h: Haptic)
    func announce(_ event: WorldEvent)
    func stateChanged(_ snapshot: [UInt8])         // where the bytes go is the app's business
}
```

Keep the methods few and the parameters plain values. Add a method when the app genuinely needs a new kind of signal (the worked example had continuous ones too: `setBrush(speed:)` for a brush loop's level, `setUnderwater(_:)` for a filter), not one per game event; events go through `announce`.

## The vocabulary

- **Sounds are an enum whose raw value is the file name**, with `takes` for variations and `allFiles` for the full list. One test asserts every file in `allFiles` exists in the bundle; the sound bake tool generates exactly `allFiles`. The same enum drives the game, the bake and the check, so a renamed sound cannot silently go missing.
- **Voice lines and haptics are enums too.** Keep haptics to a tiny vocabulary named by meaning (light, soft, success), not by API.
- **Cues carry gain and pan,** decided by the world (a character on the left pans left), applied by the app.
- **Timed cues are data** (`TimedCue(ms, sound, haptic, voice)`) inside each director, emitted once as time passes by a `CueTrack`. A hitch fires every cue in between, in order. Owned by `motion-and-character-life`.

## Pure gates in front of the sink

Whether a line should be spoken is a rule, so it lives in the pure module with plain unit tests, not in the audio code:

- A **voice gate**: a given colour name is spoken at most once per 20 s; forced lines (a greeting) always pass. (Worked example values.)
- A **voice queue**: one line playing, one waiting; a newer line replaces the waiting one, never the playing one.
- **Haptic suppression** in calm moments (none at bedtime in the worked example) is a cue-list rule, asserted by the director lint.

## Recording sink

`RecordingSink` (in the template) appends `(time, call)` with the harness's simulated time and offers views (`sounds`, `events`, `time(of:since:)`). Strips in the review tool anchor on recorded times: "frame 5 is 590 ms after the birth sound", not after a guessed wall-clock delay.

## Missing resources are silence

The app's implementation treats a missing sound or voice file as silence, never an error, and has a test for it. A build step may *warn* about missing files (the worked example's project had a build-phase script listing missing voice files), but the running game never stops for one.

## Out of scope

If a game sends analytics or telemetry, that is one more implementation of this sink (or a second sink) in the app; designing that layer, consent and what may be collected are out of scope here; use your own skill for it. The same goes for where `stateChanged` bytes are stored or synced.

## Checks

- [ ] The world module has no audio, haptics or UI import (`check_layers.sh`).
- [ ] Every outward call goes through the delegate; grep finds no `AVAudio`, `UIImpactFeedbackGenerator` or `FileManager` in the world.
- [ ] A test asserts every `Sound.allFiles` entry exists.
- [ ] Tests assert on the recorded log for each rule that involves sound, voice or events.
- [ ] The review tool writes `events.txt` beside each film.
