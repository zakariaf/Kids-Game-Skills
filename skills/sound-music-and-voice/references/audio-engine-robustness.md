# Audio engine robustness (AVAudioEngine first, lessons for any engine)

Real devices interrupt audio all the time: phone calls, headphones pulled out, route changes, the app
going to the background, the media server resetting. An audio layer that is correct in the simulator can
crash or go silent on a device. These are the failure classes the worked example hit, the fixes, and the
tests that prove them. Code: `examples/AudioDirector.swift`, `examples/SafePlay.h/.m`,
`examples/AudioDirectorTests.swift`.

## One owner

One class owns the audio hardware (the session, the engine, every player). Nothing else imports the audio
framework. The game core sends sound, voice, haptic and music requests as data through the one outward
sink (owned by `game-engine-architecture`); tests record that sink instead of playing.

## Failure classes and fixes

### 1. An exception your language cannot catch

`AVAudioPlayerNode.play()` raises an Objective-C exception when the engine is not really running (the
hardware stalled: a call, headphones pulled out). Swift cannot catch an Objective-C exception, so it ends
the game. It crashed the worked example once in testing.

Fix: a ten-line Objective-C shim (`SafePlay`) that wraps `play` in `@try/@catch` and returns NO, exposed
through the bridging header. `SafePlay.h/.m` live in the app target beside the director (for example
`App/Audio/`), and the app target sets `SWIFT_OBJC_BRIDGING_HEADER: App/Audio/SafePlay.h` (the
engine template `project.yml` already does). Without it the app fails with "cannot find SafePlay in
scope". Every play goes through it. On NO: `stalled()` stops the engine and schedules
a restart in 1 s.

Test: `XCTAssertFalse(SafePlay(AVAudioPlayerNode()))`. A player with no engine raises the same exception.

General lesson: any platform call that can throw something your language cannot catch needs a shim and a
test that provokes it.

SDK note: from the 27 SDKs, Apple marks `play()` and `connect(_:to:format:)` deprecated in favour of
throwing variants (`playAudio()`, `connectNode(_:to:format:)`). The worked example used the shim. Whether
the new calls also cover the stall case is not verified here; until a device test proves it, keep the shim
(or the new throwing call plus the same provoking test).

### 2. Acting on the wrong notification

- `AVAudioEngineConfigurationChange` (on the engine): restart.
- `AVAudioSession.interruptionNotification`: act only when the type is `.ended`. At the beginning the
  system has already stopped the engine; doing work there fights the system.
- `AVAudioSession.mediaServicesWereResetNotification`: restart at least. Apple advises rebuilding the audio
  objects after a media-services reset; the worked example restarted the same engine and did not test a
  rebuild. Decide and test yours.

### 3. Restart storms and lost retries

`restart()`: stop every player and loop, clear speaking and waiting state, set the wanted loop's fade to
0.6 s, `start()`, wake the glide ticker. If the engine still is not running, one last retry 3 s later.

- Only one retry can be pending: a stored `Task` handle, cancelled when replaced.
- Any play request while the engine is not running schedules the same single retry (`wanted()`).
- `start()` re-requests a loop that was asked for while the engine was down.

Test with a fault-injecting engine: `BusyEngine: AVAudioEngine` whose `start()` throws for N refusals,
like hardware a phone call holds (`testAStartThatFailsIsTriedOnceMore`).

### 4. Silent after returning from the background

The system may stop the engine while the app is away without a word, and afterwards players only seem to
play. On resume: if the app was suspended, or the engine is not running, do a full `restart()`. Side
effect accepted: the music starts again from its beginning with a 0.6 s fade.

Write the failing test first: `testMusicComesBackAfterTheEngineWasStoppedInTheBackground` failed on the
old code (level 0.0 instead of 0.25) and passes on the fix, with and without the notification.

### 5. A click when a player that never played starts

Setting a mixer volume to 0 at the moment of start lets the old value through for a moment: a burst at
-25 to -29 dB above 9 kHz at the first cross-fade. Fix: players are silent from creation and after every
stop (`init() { node.volume = 0 }`). After the fix the worst loop-to-loop change peaked at -58 dB there.
Test: `testANewLoopStartsFromSilence`, rendered at real-time pace with only the director's own ticker,
because the click happened between two ticks.

### 6. Cut-off fades

Changing place while two loops were still fading cut one off with a click: a third loop player.

### 7. Clipping when many sounds meet

Six giggles, three births, a bloom and a word reached +1.5 dBFS: a peak limiter as the last node.
Test: twelve sounds at once never exceed full scale.

### 8. Missing files

A missing or unreadable file is silence, never an error, never a crash: load into an optional, skip on
nil. Test: play, speak and set a loop with missing names and assert silence, then play a real one.

### 9. Haptics engine reset

The haptics engine needs a reset handler that restarts it (`haptics.md`). Compiled, not run on a device in
the worked example: say so.

## Loading

- Effects and the current language's voice clips are read off the main actor in a detached task,
  converted once to the graph's format (48 kHz mono float) with `AVAudioConverter`, written once and then
  only read (wrapped in an `@unchecked Sendable` box).
- Loops are streamed with `scheduleSegment`, two passes ahead (`loops-and-seams.md`).

## Testing the graph without a device

Run the real graph in manual rendering mode:

    engine.enableManualRenderingMode(.offline, format: stereo48k, maximumFrameCount: 512)

- Write tiny sine files into a temp folder, one distinct frequency per file, at 0.25 of full scale.
- Render 512-frame blocks with `renderOffline`, calling the director's `step(dt)` with the rendered time,
  and yield briefly between blocks so completion callbacks reach the main actor.
- Measure the level of one frequency with a single-bin DFT (`level(x, hertz)`). "Voice present", "music
  ducked 6 dB", "loop B replaced loop A" become numeric assertions.
- Inject faults with an engine subclass (`BusyEngine`).

The worked example's list (all in `examples/AudioDirectorTests.swift`, generalised): loop runs without a
gap; loops cross-fade; music comes back after a background stop; a failed start is tried once more;
missing files are silence; a player that cannot play does not end the game; many effects never run out of
players; one line at a time, takes alternate, only the newest waits; the voice ducks music by 6 dB and
effects by 9 dB; many sounds do not clip; a new loop starts from silence; the gesture loop follows and
stops; a slider at zero is silent.

These ran as a macOS harness too, because the director has no iOS-only code outside `#if os(iOS)`. That
keeps audio tests runnable when no simulator is free.

## Other engines

The classes transfer: an uncatchable platform error needs a shim; act on "interruption ended", not
"began"; one pending retry; full restart on resume; new voices silent until faded in; a limiter last;
missing file is silence; render the real mix offline in tests. Web Audio, for example, starts suspended
until a user gesture and can be suspended by the browser; the same "resume, then restart what was wanted"
logic applies. Check your engine's documentation for its equivalents.
