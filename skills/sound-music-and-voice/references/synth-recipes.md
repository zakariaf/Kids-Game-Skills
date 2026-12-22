# Synth building blocks, recipes and the bake tool

Every sound in the worked example was synthesised by a small build-time tool: pure DSP in Swift, no
samples, no downloads, writing files the app bundles. Making sound as code means a sound can be
reviewed as a diff, rebuilt identically, reworked alone, and checked by a gate. This is a craft choice
that suits agents; recorded or licensed sounds can sit beside it as long as they pass the same gate.

## The bake tool

- A command-line tool separate from the app (its own package target), run from the build: `bake <out folder>`.
- One function per sound ("recipe"), each with its own seed. A new sound changes no other file's bytes.
- A shared `finish` stage every effect goes through: a small room, an air roll-off above the palette's
  spectral ceiling, a rumble cut at 45 Hz, the dry sound closed with a raised cosine, a fade to true
  silence, and the level set by loudness with a peak ceiling.
- Jobs render in parallel (`DispatchQueue.concurrentPerform`); each writes its own file; report lines and
  faults are collected under a lock.
- One report line per file: duration, peak dBFS, loudest 400 ms and gated whole in LUFS, and for loops
  the seam numbers. Then `RESULT: PASS (n files)` or the faults and `RESULT: FAIL (n problems)`, exit 1.
- Gate: non-finite or silent (peak under -60 dBFS), peak over -6 dBFS, a loop with a seam. Add your
  palette's own checks (pitch set and attack floor already fail inside the recipe through preconditions).

See `examples/Recipes.swift` (`Palette`, `finish`, `level`, `Bake.run`) and `examples/Synth.swift`.

## Building blocks (`examples/Synth.swift`)

| Block | What it does | Why it is built that way |
|---|---|---|
| `hz("C4")` | note name to frequency (sharps and flats too) | recipes read like music and the palette check can parse them |
| `glide(a, b, t)` | geometric interpolation | a pitch glide that sounds even to the ear |
| `rise`, `pluck`, `swell` | raised cosine; soft attack plus decay to -26 dB in `decay` s; up then down | no corners, so no clicks; `pluck` holds the attack precondition |
| `Dice(seed)` | SplitMix64 | identical bytes every bake; diffs mean a recipe changed |
| `Osc` | phase-keeping sine with optional harmonics | pitch may change every sample without a click; harmonics above the ceiling are skipped |
| `Wander` | smooth random 0...1 at a rate | flutter of paper, bristles, gusts |
| `Mode` | self-decaying sine by complex rotation, 4 multiplies a sample | hundreds of partials for bells, pianos, vibes cost little |
| `Filter` | state-variable filter, low/band/high at once, cutoff moves per sample, band normalised to peak 1 | one filter for formants, bubbles, felt and wind |
| `Reverb` | 16 crossed delay lines (Hadamard mix), damped highs, slow drift, 4 allpass diffusers, stereo | `period` makes the drift fit a loop a whole number of times |
| `loudness` | BS.1770 whole and loudest 400 ms | see `loudness-and-levels.md` |
| `seam` | self-calibrating loop seam test | see `loops-and-seams.md` |
| `write` | mono 16-bit PCM or stereo Apple Lossless `.caf`, dither on loops only | effects must end in true silence; loop tails fade instead of buzzing |

## Recipes that generalise

Numbers are from the worked example. Pitches come from its palette; change them to yours.

- **Drop / falling paint**: sine glide 900 -> 300 Hz over 250 ms, then a soft knock: a low sine falling
  150 -> 70 Hz under a noise body around 350 Hz (the part a phone plays), a wet low-passed splat
  (1500 -> 420 Hz), a small bead rising 330 -> 620 Hz. Code: `Recipes.drop`.
- **Knock / landing on something soft**: the `Knock` part: low sine with 3 harmonics, plus band-passed
  noise centred on a 300-900 Hz body (Q about 1.1), plus a faint tone at 0.8x the body. Mostly noise: a
  clear pitch in the body reads as wood.
- **Bubble / plop**: sine gliding up (300 -> 700 Hz in 60 ms, or 520 -> 1050 Hz in 75 ms) plus a resonant
  band-pass (Q about 9) on noise at the same frequency; the pitch rises while the sound dies, like a
  bubble closing. Water reads as water when a smaller bubble always follows. Code: `Recipes.bubble`.
- **Squish**: noise through two band-passes that open and close like a mouth (380-720 and 900-1500 Hz),
  a 35 Hz amplitude wobble, five tiny bubbles, a faint low sine underneath. Code: `Recipes.squish`.
- **Paper**: band-passed noise swell with sparse crinkles (random grains at 60-90 a second, 7 ms decay);
  a page turn is "lifted, carried, laid down" in about 260-360 ms, darker and softer than first tries.
- **Toy giggle** (not a human sample): 4-6 short "ha/he" notes at 7 a second, a soft triangle-ish voice
  with 15 % breath through two formant band-passes (800 and 1400 Hz) alternating more and less open;
  each note scoops up into pitch then relaxes; the last is longer. Each take is a different tune inside
  the palette. Starting pitches were lowered by up to a fifth after a listener called them shrill.
  Code: `Recipes.giggle`.
- **Breath, sigh, yawn**: noise through a moving formant pair (mouth oo -> aah), with a small "voice"
  (13 overtones through the same formants) underneath. A bare sine voice reads as a ghost.
- **Bell / bloom**: two sines a hair apart (0.9994x and 1.0006x) plus a 2.76x inharmonic partial, decay
  1.2 s; chord notes 24 ms apart so it opens like a flower. Code: `Recipes.bell`.
- **Glass**: sine plus a quiet 5th harmonic, 0.8 s decay, a detuned twin at 1.0014x.
- **Music-box tooth**: sine, a slightly detuned twin (1.0008x), an octave, a short high tick at 6.27x
  (capped at 5.2 kHz); high teeth are smaller and quieter.
- **Felt piano**: 8 harmonics with slight stretch, two strings a hair apart (a quick first fall at 0.35x
  the decay, a long second one), hammer noise low-passed at 330 Hz. Code: `Recipes.feltPiano`.
- **Vibraphone**: `Mode` at f, a twin at 1.0006x, a quiet 3.98x ping; tremolo from the fan (about 4.25 Hz).
- **Soft wind with rising notes**: band-passed noise gliding 420 -> 1100 Hz, gusts from `Wander`, and
  eight soft plucked notes climbing the palette. Replaced a metallic wind a listener heard as scary.
- **Gather / many things joining**: eight small glassy drips up the scale, closer and closer
  (start times `0.4 * pow(k/8, 0.8)`). Replaced a pure sine glide heard as "ghostly howling".
- **Birds** (in loops): sine chirps 3-4.4 kHz with small vibrato, three song shapes, placed far apart and
  never on the beat.

## Character voices without words

Creatures that giggle, sigh and yawn are the most delicate sounds: too pure and they are ghosts, too
human and they are uncanny. What worked: a pitched source with a rich overtone series, breath noise
mixed in, two formants that move like a mouth, pitch scoops, and note structure from the palette. Tie
their length to the animation (a 1.5 s yawn for a 1.8 s yawning pose); motion timing is owned by
`motion-and-character-life`, which emits the cue at the right moment.

## Rework loop for one sound

1. A complaint arrives (listener, measurement, or a person). Measure it first (`ai-listener-protocol.md`).
2. Change only that recipe. Keep the old file.
3. Rebake only that sound (or all; it is deterministic). The gate must still pass.
4. Pair-test old against new in both orders. Keep the better one, even when that is the old one.
5. Record it: file, score before -> after, pairs won, what changed.
