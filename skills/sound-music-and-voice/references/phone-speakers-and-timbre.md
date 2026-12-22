# Phone speakers and child-safe timbre

Most children hear a game through a phone or tablet speaker, held close, often at high volume. Small
speakers drop the low end, and small ears are sensitive to harsh highs and to sounds that read as
eerie. Design for that listener; check it by measurement.

## What a small speaker plays

A phone speaker reproduces little below roughly 250-400 Hz. A thud built from a 70 Hz sine is silent on
it: the impact you designed simply is not there.

Rule: give every thud, landing and knock a body between 300 and 900 Hz. Mostly band-passed noise there
(a clear pitch in that range reads as a wooden knock); keep the low sine underneath for headphones and
tablets with bigger speakers. The `Knock` part in `examples/Recipes.swift` does this.

## The 400 Hz check

Simulate the small speaker: high-pass the file at 400 Hz (two second-order stages) and compare its
loudest 400 ms with the original. The difference in dB is the "phone loss".

    ffmpeg -i drop.caf -af "highpass=f=400,highpass=f=400" drop_phone.wav
    python3 ${CLAUDE_SKILL_DIR}/scripts/listen_batch.py measure <folder>     # prints "Loss at 400 Hz HP dB" per file

What the worked example measured (loss in dB, before -> after adding a 300-900 Hz body):

| Sound | Before | After |
|---|---|---|
| landing (two soft feet) | 13.8 | 6.9 |
| squish | 10.3 | 2.6 |
| soft pop | 8.1 | 3.0 |
| falling drop | 4.3 | 1.5 |

A loss above about 8 dB is a sound that will mostly vanish on a phone (the script flags it; tune the
threshold per palette). Also send the high-passed copies to the AI listener (`prepare` makes them) and ask
whether the sound still reads as what it is meant to be.

One caution from the same run: a reworked thud with a clearly pitched new body was heard as a hard wooden
knock and lost every pair test. The original was kept and only made 2 dB louder. Body yes, but as noise.

## Child-safe timbre (guidance from one built game for ages around 3)

What a listener flagged as scary or ghostly, and what fixed it:

| Heard as | Cause | Fix that worked |
|---|---|---|
| ghostly howling | a pure sine glide for a "magic" gathering | eight small glassy drips running up the palette (blind score 3 -> 8) |
| metallic, scary wind | narrow band-passed noise, high resonance | soft wide wind plus eight rising notes (4 -> 8) |
| scary big breath | a narrow formant inhale | wider mouth resonances and a quiet climbing harp (3 -> 7) |
| shrill | a whistle-like swirl | circling soft drips (4 -> 8) |
| shrill giggles | starting pitches too high | starting pitches lowered by up to a fifth |
| harsh brush | energy at 2-6 kHz in a loop under every stroke | 2-6 kHz energy down 18 dB |

The pattern: sounds a young child may find eerie are pure sines that glide, narrow metallic noise, and
unresolved, unpitched swells. Add noise and formants (a "voice"), a small pitched element, and note
structure from the palette. Harshness is energy between 2 and 6 kHz; anything that repeats should have
little of it, and the sound under the most frequent gesture should be the softest sound in the game.

More rules that held:

- No attack faster than the palette's floor (4 ms in the worked example); a sudden onset startles.
- Every effect ends in a fade to true silence; nothing cuts off.
- Creature voices are toys, not people: formant voices on a pitched source, not processed human samples.
- Nothing harsh above 6 kHz in effects; loops low-passed at 7 kHz.
- For ages 6-9 a palette may be brighter and faster (guidance, not yet proven by a built game here); keep
  the measurement and the listener check.

## Look at the spectrum

Render spectrogram images and look at them like any other review image:

    ffmpeg -i sound.caf -lavfi showspectrumpic=s=1200x500:legend=1 sound_spectrum.png

Look for vertical lines (clicks), bright bands at 2-6 kHz (harshness), and empty space below 300 Hz on
sounds meant to have weight. A click at the first cross-fade in the worked example showed as energy above
9 kHz at -25 to -29 dB; after the fix the worst bed-to-bed change peaked at -58 dB there.

## Silent switch and session (a per-game choice)

On iOS the audio session category decides whether the silent switch mutes the game and whether other
audio keeps playing. The worked example chose `.ambient`: it obeys the silent switch and lets the family's
own music play on. A child judge then flagged that with the switch on, the game is silent and nothing
explains why. Choose the category deliberately, write the reason in the design doc, and decide whether
anything visual should show when sound is muted.
