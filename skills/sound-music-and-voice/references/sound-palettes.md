# Sound palettes

A sound palette is the small set of constraints every sound of one game obeys. It is chosen once, before
the first recipe, written into the design doc's sound section, and enforced in code so no sound can
drift out of it. What transfers from game to game is the method ("pick constraints up front and enforce
them"), not any one palette. A new game picks a palette that fits its own mood, look and age band, and
should not reuse the palette of a game already made: check the Sound palette column of the merged games-made
registry (`child-game-concept`) and differ from every Built entry in pitch set or instrument family.

## What a palette fixes

| Field | Example values | Enforced by |
|---|---|---|
| Pitch set | C major pentatonic; D dorian; a whole-step-free hexatonic; "unpitched, tempo grid only" | `Palette.pitch(_:)` precondition on every note name |
| Deep-root exception | one extra pitch class allowed only below 180 Hz | same precondition |
| Instrument family | felt piano, music box, glass, soft pad; or kalimba, marimba, woodblock; or pulse wave, low-passed | recipes only use those building blocks |
| Shortest attack | 4 ms (soft); 2 ms (snappy, ages 6-9, guidance) | `pluck` precondition |
| Endings | raised-cosine fade to true silence | the shared `finish` stage |
| Spectral ceiling | nothing above 6 kHz in effects; loops low-passed at 7 kHz | `Osc` harmonic cut-off, `finish` air filters |
| Peak ceiling | effects -6 dBFS (baked to -6.5); voice true peak under -2 dBFS | bake gate; voice script |
| Loudness | effects by loudest 400 ms, per sound, "as heard next to a loop at -20 LUFS"; loops -20 LUFS integrated; voice -18 LUFS | `level()`; `Ring.finished()`; voice script |
| Tempo range | 44-60 bpm loops for calm play; 90-120 bpm for lively scenes | design doc table; loops tied to motion where it matters |
| Never used | bare sine glides for "magic", narrow metallic wind, shrill whistles, sudden loud attacks | the listener protocol and timbre rules flag them |

Why a pitch set matters most: if every effect and every loop note comes from one set, any effect may land
at any moment of any loop without rubbing. With a toddler tapping freely, effects overlap the music all the
time; a shared set is the only cheap way to make every overlap sound intended.

## Enforcing it

- Put the palette in one struct (`examples/Recipes.swift`, `Palette`) and route every note through
  `palette.pitch("E5")`. A note outside the set is a precondition failure during the bake, so the build fails.
- Put the attack floor inside the envelope helper (`pluck`), not in a review checklist.
- Put the spectral ceiling inside the oscillator (harmonics above it are skipped) and the `finish` stage.
- Put peak and seam checks in the bake gate (`Bake.run`) with a non-zero exit code.
- Write the palette into the design doc's sound section as a table like the one above, with the reason
  for each choice. Reviewers and the listener protocol judge against it.

## Example palettes for different moods

Only the first was built and shipped. The others are guidance: starting points to adapt, each with what
to watch for. Pick one, change it, or invent a new one; then record the choice.

### 1. Pentatonic music box (worked example: Scribble Friends; already used)

- Mood: warm, unhurried, bedtime-friendly; a creative toy for ages around 3.
- Pitch set: C major pentatonic (C D E G A); F allowed only as a deep root below 180 Hz.
- Instruments: felt piano (8 harmonics, two strings a hair apart, hammer noise low-passed at 330 Hz),
  music-box teeth, glass and bell (sine plus a 2.76x inharmonic partial), soft pads (three voices a few
  cents apart per note), synthesised birds and bubbles, formant "voices" for the creatures.
- Rules: attack >= 4 ms, raised-cosine endings, effects peak -6 dBFS, loops -20 LUFS, nothing harsh above
  6 kHz, loops at 44-60 bpm, 48-72 s long.
- Why it worked: everything overlaps without rubbing; nothing startles; the giggles and sighs read as
  toys, not people. It is now used: a new game should sound different.

### 2. Wooden playground (guidance)

- Mood: bright, bouncy, daytime; building or sorting toys; ages 3-9.
- Pitch set: G major hexatonic without the 7th (G A B C D E), or major pentatonic on another key.
- Instruments: marimba and kalimba (sine plus 4th harmonic at -12 dB, short decay), woodblocks and
  shakers from band-passed noise bursts, a plucked bass. No sustained pads; short room reverb only.
- Rules: attacks 4-6 ms on tuned bars, faster on percussion only if the listener does not call it sharp;
  tempo 96-112 bpm; effects quantised to an eighth-note grid when music is playing (sounds land on the beat).
- Watch: woodblocks and shakers put energy in 2-6 kHz; keep repeated ones quiet and low-passed.

### 3. Soft chiptune (guidance)

- Mood: playful retro for a pixel-art look; ages 6-9.
- Pitch set: major or mixolydian scale; arpeggiated chords instead of pads.
- Instruments: pulse waves at 25-50 % width, triangle bass, noise-channel percussion; every voice through a
  low-pass at 3-5 kHz and a 4-8 ms attack, so it is "chip" in shape but never shrill.
- Rules: no square wave unfiltered; no more than three voices at once; loop length a whole number of bars.
- Watch: raw pulse waves are harsh on small speakers and to small ears; measure the 2-6 kHz share.

### 4. Garden folk (guidance)

- Mood: outdoors, growing things, seasons; calm but alive; ages 3-9.
- Pitch set: D dorian (D E F G A B C) or a minor pentatonic for evening scenes.
- Instruments: breathy flute (sine plus noise through a moving band-pass), plucked strings, frame drum
  from low-passed noise and a pitched thump with a 300-900 Hz body, insects and birds off the beat.
- Rules: modal melodies with long notes; no drum on the downbeat of every bar (it nags).
- Watch: breathy sounds can read as wind or ghosts; anchor them with a clear pitch.

### 5. Night and water glass (guidance)

- Mood: quiet wonder, underwater or starry; ages 3-9.
- Pitch set: Lydian (the raised 4th sounds open, not dark), or major pentatonic with added 9th.
- Instruments: glass and vibraphone (`Mode` partials, slow tremolo), airy pads low-passed at 700-1200 Hz,
  bubbles (rising sine plus resonant band-pass on noise, always a smaller second bubble).
- Rules: long decays, sparse notes, a muffled bus (low-pass sweep) for "under" moments.
- Watch: whole-tone or chromatic glides read as eerie; pure sine glides read as ghostly.

### 6. Gentle mystery (guidance, ages 6-9 only)

- Mood: hide-and-seek, curious, a little spooky in a friendly way.
- Pitch set: natural minor or harmonic minor with a major ending.
- Instruments: pizzicato strings (short plucks), a reedy bassoon-like voice (saw through formants),
  celesta, soft footsteps with a 300-900 Hz body.
- Rules: every tense phrase resolves to a major chord within a few seconds; no sudden loud hits.
- Watch: for ages 3-5 keep away from this palette; even mild suspense can frighten.

### 7. Rhythm first (guidance)

- For games where the core verb is rhythm (tapping in time, conducting).
- Pitch set matters less than a strict tempo grid: all effects are scheduled to the next grid slot
  (16th or 8th note) while music runs, and the music's tempo is a named constant shared with motion.
- Watch: a tap that sounds late feels broken. Answer the touch at once with a non-pitched tick and put
  the musical note on the grid, or quantise only within 40-60 ms.

## Recording the choice

- In the design doc: the palette table, its reasons, and the loudness targets per sound in the sound table.
- When the game ships, fill its Sound palette column (pitch set, instrument family) in the owner's games-made
  registry kept by `child-game-concept`, so the next game can choose a different one: a new game differs from
  every Built entry in pitch set or instrument family.
