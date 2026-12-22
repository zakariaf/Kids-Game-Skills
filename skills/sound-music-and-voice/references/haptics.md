# Haptics: a vocabulary of three

Haptics are part of the sound design: a touch felt in the hand at the moment a sound plays. Keep the
vocabulary tiny, put the intensities in the same timelines as the sounds, and let a missing tap be silence.

## The vocabulary (worked example)

| Name | Core Haptics event | Sharpness | Use |
|---|---|---|---|
| `tick(intensity)` | transient | 0.5 | small, light answers: a pick-up, a snap, a step |
| `thud(intensity)` | transient | 0.1 | soft weight: a landing, something set down |
| `swell(from, to, ms)` | continuous, intensity 1, sharpness 0.2, with an intensity curve from `from` to `to` over `ms` | 0.2 | something growing or gathering |

Three are enough for a child to learn "light", "heavy" and "growing"; more become noise. Another game may
pick a different three (for example a rhythm game might want `beat`, `accent`, `roll`); keep it small and
named in the design doc.

## Rules

- Haptics are data. A cue in a timeline carries an optional haptic next to its sound
  (`TimedCue(ms, sound, haptic, voice)`), and the game core emits it through the one outward sink owned
  by `game-engine-architecture`. Intensities are the numbers in the timeline tables, not in the player.
- One owner of the haptics hardware, like audio: a small `Haptics` class in the app layer.
- Device support is checked once (`CHHapticEngine.capabilitiesForHardware().supportsHaptics`); where it is
  missing, every call is a no-op (the worked example treated haptics as phone only).
- A failure is silence: `do { ... } catch {}`. A missed tap costs nothing; an error shown or thrown costs the moment.
- `playsHapticsOnly = true`; `isAutoShutdownEnabled = true` (it starts again with the next touch); call
  `start()` before each pattern (it does nothing while running).
- A `resetHandler` restarts the engine after an audio-server reset. It runs on its own thread: hop to the
  owner's actor.
- Quiet moments have none: the worked example played no haptics at bedtime, and the calm (Reduce Motion)
  variants of big moments are a good place to soften or drop them too.
- A settings switch can turn them off (`enabled`).

## Test

The core's cue lists are tested like sounds: a test reads the timeline's cues and checks each haptic is
one of the vocabulary with an intensity in 0...1, and that calm variants and quiet modes emit none where
the design says none. The hardware side can only be checked on a device. Say so: in the worked example
the haptics reset handler was compiled but not run on a device, and the report said that.

## Sketch

    enum Haptic: Sendable { case tick(Double), thud(Double), swell(from: Double, to: Double, ms: Double) }

    @MainActor final class Haptics {
        var enabled = true
        private var engine: CHHapticEngine?
        init() {
            guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
            engine = try? CHHapticEngine()
            engine?.playsHapticsOnly = true
            engine?.isAutoShutdownEnabled = true
            engine?.resetHandler = { @Sendable [weak self] in Task { @MainActor in try? self?.engine?.start() } }
        }
        func play(_ h: Haptic) {
            guard enabled, let engine else { return }
            // build CHHapticEvent(s) (+ a CHHapticParameterCurve for .swell), then:
            // try engine.start(); try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        }
    }

On other platforms map the same three names to whatever the platform offers (a short and a long
vibration, or nothing); the vocabulary stays the game's, not the platform's.
