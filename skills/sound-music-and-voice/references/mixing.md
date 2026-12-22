# Mixing

The mix is designed like the sounds: a few buses, measured ducking, curves that match the ear, and fades
that never dip or click. Numbers below are from the worked example; measure your own.

## Buses

    voice player            -> voice mixer -----------------------------\
    effect players (12) + gesture loop -> effects mixer -> low-pass EQ ---> all -> peak limiter -> output
    loop players (3)        -> music mixer  -> low-pass EQ ------------/

- Three buses, one volume slider each (voice, effects, music).
- A one-band low-pass EQ on effects and music for a "muffled" moment (under water, behind a door); the
  voice stays clear.
- A peak limiter as the last node, because many sounds meeting add up past full scale.

## Voice on top: ducking, measured

While a line is spoken: music drops 6 dB (gain 0.5), effects drop 9 dB (0.5^1.5), gliding down in
0.15 s and back up in 0.5 s. Duck only when the voice volume is above zero.

Why 9 dB for effects: the first version ducked both by 6 dB. A mix measurement (loudest 400 ms at the
loudest point of each scene) showed the voice's lead over effects fell to 0.4-2 dB in busy moments.
Effects compete with speech more than soft music does. After the change, measured leads were:

| Scene | Voice lead over the rest |
|---|---|
| a calm transition | 17-25 dB |
| bedtime | 18-26 dB |
| a colour being named while mixing | 13-20 dB |
| a busy scene | 12-14 dB |
| the busiest crowd moment | 8-9 dB |
| over music alone | 17-26 dB |

Test the ducking as numbers (`testVoiceDucksTheMusicBy6dB`: a 0.25 loop reads 0.125 while a line plays and
0.25 after; `testVoiceDucksTheEffectsBy9dB`: ratio 0.354).

## Voice queue

One line plays, at most one waits, a newer line replaces the waiting one. A counter id for the line now
speaking (not a Bool) stops the end callback of an old line from ending the new one. Takes alternate.

## Volume curves

Sliders map by the square: `gain = v * v`. The ear hears roughly logarithmically, so a linear slider puts
almost all the change at the top; with the square, half-way sounds about half as loud.

## Fades and glides

- Loop cross-fades are equal-power: `volume = sin(gain * pi/2)`, gain gliding linearly 0 -> 1. A linear
  volume cross-fade dips in the middle.
- Continuous parameters (ducking, the low-pass cutoff, the gesture loop level) run through a `Glide`:
  linear over N seconds, or an exponential soft follow with a time constant.
- The low-pass cutoff glides in the log domain (20 kHz <-> 1.1 kHz over 0.25 s), so the sweep sounds even.
  Measured: the same giggle lost 18.5 dB above 3 kHz while muffled and came back after, with no click in
  the spectrogram.
- A 16 ms ticker drives the glides and runs only while something is on its way; `step(dt)` returns false
  when everything has arrived, and the ticker stops. Tests call `step` directly with rendered time.
- Loop changes: 1.2 s cross-fades on a journey; 0.6 s fade-in after a restart.
- Three loop players: two cross-fade, the third for a player who moves on before the fade is over (the
  second player was still fading, and cutting it off clicked).

## A loop that follows a gesture

A short loop (a brush on paper) whose level follows finger speed:
`level = 0.55 * pow(min(1, speed / 1400), 0.6)` with speed in points per second, a fast attack (0.05 s)
and a slower release (0.09 s); the player stops once the level has arrived at zero. The exponent below 1
makes slow strokes audible; the cap keeps fast scribbles from getting loud.

## Effect players

- 12 effect players, round-robin: take a free one, else the one that has played longest. A test plays 40
  effects in quick succession and checks the next one is still heard.
- A cue is data: `Cue(name, gain, pan)`; gain clamped to 0...1, pan to -1...1; an unknown name is silence.
- Per-sound loudness is baked into the files; per-cue gain is for variation and distance, not for fixing
  a sound that was baked at the wrong level.

## What to measure before calling the mix done

- The voice lead per scene, as a table like the one above.
- The peak of the busiest moment (many sounds at once) at default volumes, after the limiter.
- Cross-fades between every pair of loops, rendered through the real graph, checked for clicks (energy
  above 9 kHz at the start of the fade).
- Each slider at zero gives silence on its bus.
