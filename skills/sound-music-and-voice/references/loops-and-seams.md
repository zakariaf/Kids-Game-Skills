# Loops and seams

A loop that clicks or hiccups once a minute is the sound bug players notice most, and it is the one an
agent cannot hear. Make loops close by construction, prove it with a test that calibrates itself, and
prove it again at the player.

## Two kinds of loop

| Kind | Example | Length | Technique |
|---|---|---|---|
| Effect loop | brush on paper, engine hum, rain | 1-4 s | render twice, keep the second pass; whole-cycle modulators |
| Music loop | the music under a place | 48-72 s | ring buffer for notes and tails; filters and reverbs run twice round |

## Effect loop: render twice, keep the second pass

Filters and smoothers have state. Rendered once, the state at the end of the loop is warm and at the
start it is cold: that difference is the seam. Render the same input twice and keep only the second pass;
the filters "are already moving when the kept pass begins", so the end flows into the start.

Every modulator must complete a whole number of cycles in the loop length: over 2 s, use 0.5 Hz and
1.5 Hz, not 0.7 Hz. Pre-generate the noise for one loop length and reuse it on both passes.

The worked example's brush loop: pink noise (three-pole filter on white) through a band-pass gliding
620-860 Hz with a slow two-sine wobble (0.5 and 1.5 Hz), two more low-pass stages (nothing sharp above
2 kHz), and a "bristle" amplitude wobble from nine sines at whole-cycle rates. It plays under every
stroke, so it is the quietest and softest sound in the game (-26 LUFS loudest 400 ms).

## Music loop: the ring

`examples/Ring.swift`:

1. Every note is mixed in at `(start + i) % n`. A note near the end rings on into the start; a pad that
   starts 0.7 s before bar 1 wraps too.
2. Every stateful process (filter, reverb) runs twice round the ring and keeps the second pass
   (`ring.run`). Tails wrap.
3. The reverb's slow drift has `period` = the loop length, so its modulation closes as well.
4. Each instrument family gets its own ring and its own hall (different size and tone), mixed by ratio.
5. Finish: 38 Hz high-pass, 7 kHz low-pass, level to -20 LUFS through a soft knee (linear to -9.5 dBFS,
   tanh above, never reaching -6.5), measured and applied twice because the knee moves the level.

The design doc of the worked example first said "render one extra bar and cross-fade it into the
start"; the shipped code replaced that with the ring, which needs no cross-fade and has no audible join.
Prefer the ring. Use the extra-bar cross-fade only when you cannot render the whole loop yourself (for
example, a recorded loop), and then run the seam test on the result.

## The seam test

`seam(samples, channels)` in `examples/Synth.swift`, per channel:

    jump  = x[0] - x[n-1]                                     // value step across the seam
    bend  = max(|jump - (x[n-1] - x[n-2])|, |(x[1] - x[0]) - jump|)   // slope change across the seam
    limit = 99.9th percentile of |x[i] - x[i-1]| over the file
    fail when max(|jump|, bend) > limit

It is self-calibrating: the threshold is the file's own roughness, so the same test works for a sparse
bell loop and a noise loop. Planted control: a 1 s sine at 441.3 Hz (not a whole number of cycles)
gives jump 0.29 against a limit of 0.017; at 441 Hz it gives 0.0173 against 0.0173 and passes. Run
your own planted control once when you change the test.

The bake gate runs it on every loop and prints `seam <jump>, bend <bend> of <limit>`.

## Prove it again at the player

A perfect file can still gap if the player runs out of scheduled audio.

- Schedule two passes ahead. Stream the loop file from disk (`AVAudioFile`), schedule the whole file
  twice up front, and on each "data consumed" callback schedule one more. A `run` counter, incremented on
  every start and stop, makes callbacks of an earlier loop schedule nothing. (`LoopPlayer` in
  `examples/AudioDirector.swift`.)
- Test it: render more than two passes through the real graph in manual rendering mode and check the
  level in every window (`testLoopRunsWithoutAGap` in `examples/AudioDirectorTests.swift`).

## Listen for it, the honest way

Ask a listener about the seam with the seam in the middle of the clip: rotate the loop by half its
length and play 20-30 s around the join. Asking about the start and end of a file asks about something
nobody hears in the game. In the worked example two independent blind asks heard no join in any loop.

## Music-loop craft

- Length versus fatigue: a loop under every action should be long (the worked example used 64 s for the
  main place). Short loops need more variation or the child notices the repetition.
- Structure: a chord plan per bar (an index array such as `[0,1,2,3,0,4,2,3,...]`), an arpeggio per chord,
  every other bar takes a breath, a quiet middle section, a melody in four phrases (tune, answer, quiet
  middle, the way home).
- Humanise: start offsets of a few to about 20 ms, velocity variation, notes released as the next speaks.
- Sparse events (birds, bubbles, star pings) are placed far apart and never on the beat.
- Pads: three voices a few cents apart per note, different ones left and right, so the chord breathes.
  "Air": noise through very narrow band-passes (Q about 70) at chord pitches.
- Stereo: pitch-dependent pan for tuned instruments, constant-power.
- Tempo ties: a bedtime loop's pad swell can match the characters' breathing period; a dance phrase's
  tempo can be the animation's tempo. The shared number is a named constant; motion owns the animation
  side (`motion-and-character-life`).
- Every loop note goes through the palette check; only the deep root is allowed outside the set.
