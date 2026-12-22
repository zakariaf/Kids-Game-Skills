# Loudness and levels

Peak level says how close a sound is to clipping; it says almost nothing about how loud it is heard. Set
levels by loudness (ITU-R BS.1770), keep a peak ceiling as a safety limit, and measure the mix, not just
the files.

## Measuring (BS.1770)

`loudness(samples, channels)` in `examples/Synth.swift`, and `loudest_400ms` in `scripts/listen_batch.py`:

- K-weighting: a high shelf (head effect) then a high-pass (RLB), as two biquads. The coefficients in
  the examples are for 48 kHz; recompute them for other rates.
- Mean square in 100 ms hops, combined into 400 ms blocks (75 % overlap).
- Gates: absolute -70 LUFS, then relative 10 LU below the mean of the blocks that passed.
- LUFS = -0.691 + 10 log10(power).
- A mono file is counted as played on both speakers (power x2), so mono effects and stereo loops compare.
- Returns `whole` (gated integrated) and `loudest` (the loudest 400 ms block).

## Which number for which sound

| Sound | Measure | Worked example target | Why |
|---|---|---|---|
| Short effect (< 1 s) | loudest 400 ms | per sound, from -17.5 (a celebration) to -31 LUFS (a faint hush), "as heard next to a loop at -20" | a short sound is shorter than the integrating window; the integrated value of a 200 ms pop is meaningless |
| Music loop | gated whole | -20 LUFS | it plays for minutes; integrated loudness is what the ear averages |
| Voice line | whole, of the sound alone after trimming | -18 LUFS | voice must sit on top of everything |
| The quietest repeated sound (a brush loop under every stroke) | loudest 400 ms | -26 LUFS | it repeats constantly; it must never tire the ear |

`level(x, loud:)` takes the lower of "gain to reach the loudness target" and "gain to reach the peak
ceiling" (effects -6 dBFS, baked to -6.5). A sound that hits the peak ceiling before its loudness target is
too peaky: soften its attack or its transient rather than accept it quieter than planned.

Write the per-sound targets in the design doc's sound table next to each recipe. Relative loudness is a
design decision (what should stand out, what should sit back), not an accident of synthesis.

## Short clips and standard meters

Standard meters (ffmpeg's `ebur128`, most loudness tools) integrate over at least 400 ms, with gating that
assumes longer programme material. For a 0.4 s voice clip, repeat the sound to about 6 s before measuring
integrated loudness. `voice_pipeline.py` does this (`loudness()`).

## Through the encoder

A limiter and a lossy encoder (AAC) both move the level. Measure the encoded file, correct the gain, and
encode again; the worked example iterated up to three times until within 0.3 LU of the target.

## Peaks and true peak

- Effects: sample peak under -6 dBFS (the gate fails above -6; recipes aim at -6.5).
- Loops: a soft knee (linear to -9.5 dBFS, tanh above, never reaching -6.5), applied after levelling,
  then levelled again.
- Voice: true peak under -2 dBFS, from a limiter run at 192 kHz oversampling (ffmpeg `alimiter`, limit 0.67,
  attack 3 ms, release 60 ms), measured after encoding.
- The mix: many sounds meeting still add up. In the worked example six giggles, three births, a bloom
  and a word reached +1.5 dBFS (-0.4 at default volumes) before a peak limiter was added as the last node
  of the graph. Test it: twelve sounds at once never exceed full scale (`testManySoundsAtOnceDoNotClip`).

## Dither and silence

- Loops: half a bit of triangular dither when writing 16-bit, so quiet reverb tails fade instead of
  buzzing.
- Effects: no dither. They must end in true digital silence (a raised-cosine fade to zero), so a
  silent moment between sounds is silent.

## File formats (worked example; choose yours)

| Kind | Format | Loading |
|---|---|---|
| Effects | mono 48 kHz 16-bit linear PCM in `.caf` | loaded whole into memory at start |
| Music loops | stereo 48 kHz Apple Lossless in `.caf` | streamed from disk, scheduled two passes ahead |
| Voice | mono 48 kHz AAC 96 kbit/s `.m4a`, metadata stripped, faststart | loaded per language when the language is chosen |

The app converts every loaded clip to one graph format (48 kHz mono float) once, so the graph never
mixes formats.

## Measure the mix, not only the files

Files that pass alone can fail together. Two numbers the worked example found only by measuring mixes:

- Voice lead: with music and effects both ducked 6 dB, the voice's loudness lead over effects fell to
  0.4-2 dB in busy moments. Ducking effects a further 3 dB (9 dB total) fixed it. Measured leads after
  (loudest 400 ms, default volumes): 12-26 dB in most scenes, 8-9 dB in the busiest crowd moment, 17-26 dB
  over music alone. See `mixing.md`.
- Clipping when many sounds meet (above).

Without a measurement like this, "the voice is audible" is a guess.
