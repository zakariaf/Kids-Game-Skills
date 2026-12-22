---
name: sound-music-and-voice
description: "Makes game sound in code and checks it without ears: sound palette, synth recipes, seamless loops, loudness gates, blind AI listener, voice lines, haptics, mixing, a robust audio engine. Use when adding or fixing sound, music, voice or haptics. Not for animation (motion-and-character-life)."
license: MIT
---

# Sound, music and voice

An agent cannot hear, so every sound is made by code, held to numbers a gate can check, screened by a
blind AI listener inside a strict protocol, and reported honestly as "no person has listened". Pick the
game's own sound palette first; everything else enforces it.

**Scope boundary.** This skill owns the sound palette, synthesis recipes and the bake tool, loops and
seam tests, loudness and levels, phone-speaker and timbre checks, the AI listener protocol, the voice
production pipeline, the haptics vocabulary, mixing, and the robustness and tests of the audio engine.
What the voice says and when (voice policy per age band) is owned by `child-game-concept`; when a cue
fires in an animation is `motion-and-character-life`; the outward sink that carries cues out of the game
core is `game-engine-architecture`; the sound rubric judges use in a review is `render-judge-fix-loop`.
Business and infrastructure are out of scope here; use your own skill for them: payments, subscriptions,
ads, accounts and login, online play, cloud saves, analytics, store release, and licensing beyond the one
prompt in rule 12 to read a provider's terms. Scribble Friends bundled every sound as a file and was free
and offline; that was that game's choice, not a rule. Variety: the pentatonic music-box palette below is
the labelled worked example of Scribble Friends, not a template; each new game picks its own palette.

## Rules that must hold

1. **Choose a sound palette per game before the first sound, and enforce it in code.** Pitch set,
   instrument family, shortest attack, endings, spectral ceiling, peak ceiling, loudness targets, tempo
   range, what is never used. Notes go through `palette.pitch(...)`; a note outside the set fails the bake.
   Pick one that fits this game and differs from games already made (`references/sound-palettes.md`).
   Why: with free play every effect overlaps the music; a shared pitch set makes every overlap sound
   intended, and a check in code is the only rule that survives many agents and many rebakes.
2. **Every sound is a seeded recipe in a build-time bake tool, finished by one shared stage.** One
   function per sound with its own seed; a shared `finish` (room, air roll-off, rumble cut, close, fade,
   level). Why: deterministic bytes make sound reviewable as a diff, one sound can be reworked without
   touching the others, and the shared stage applies the palette's rules to all of them.
3. **The bake fails the build.** Gate: non-finite or silent (peak under -60 dBFS), effect peak over
   -6 dBFS, any loop with a seam. One report line per file, then `RESULT: PASS|FAIL`, exit 1 on any fault.
   Why: a rule that only warns is ignored by the next agent; a red build is not.
4. **Envelope rules live inside the helpers.** The attack floor is a precondition in `pluck` (4 ms in the
   worked example); every effect ends in a raised-cosine fade to true silence; effects are not dithered,
   loops get half a bit of triangular dither. Why: a sudden onset startles a small child, a cut-off clicks,
   and a rule in a helper cannot be forgotten.
5. **Level by loudness, with a peak ceiling as a safety limit.** BS.1770 in code. Short effects are set by
   their loudest 400 ms, loops by gated integrated loudness (-20 LUFS), voice at -18 LUFS; take the lower
   of "gain to target" and "gain to ceiling". Per-sound targets live in the design doc's sound table.
   Why: peak level says nothing about how loud a sound is heard, and a short sound is shorter than the
   integrating window (`references/loudness-and-levels.md`).
6. **Loops close by construction.** Effect loops: render twice and keep the second pass; modulators
   complete whole cycles. Music loops: a ring buffer where notes wrap and every filter and reverb runs
   twice round; reverb drift period = loop length. Prefer this to cross-fading an extra bar.
   Why: filter state is the seam; a loop that closes by itself has no join to hear (`references/loops-and-seams.md`).
7. **Prove the seam three ways.** The self-calibrating seam test in the bake (value and slope across the
   join under the file's own 99.9th percentile step); at the player, schedule two passes ahead and test
   several passes through the real graph; for the listener, splice the seam into the middle of the clip.
   Why: a perfect file can still gap at the player, and a listener asked about a file's ends hears nothing
   the game plays.
8. **Design for the phone speaker.** Every thud, landing and knock gets a body between 300 and 900 Hz,
   mostly band-passed noise; check each sound high-passed at 400 Hz and record the loss in dB.
   Why: a small speaker plays little below 250-400 Hz; a 70 Hz thud is silent there. Measured losses fell
   from 13.8 to 6.9 dB and 10.3 to 2.6 dB in the worked example (`references/phone-speakers-and-timbre.md`).
9. **Child-safe timbre.** No pure sine glides or narrow metallic noise for "magic"; add noise, formants, a
   small voice and note structure; keep 2-6 kHz low on anything that repeats; the sound under the most
   frequent gesture is the softest in the game. Why: these were exactly the sounds a listener called
   ghostly, scary or shrill, and their fixes moved blind scores from 3-4 to 7-8 (guidance from one game
   for ages around 3; keep checking for older bands).
10. **The AI listener is a screening tool, used inside the protocol.** Measure first; blind pass with
    neutral numbers and 3-6 clips per request; planted controls (clipped, noisy, clicks); informed pass;
    two independent asks for important sounds; every complaint confirmed by measurement before rework;
    old-vs-new pair tests in both orders decide; a hard request budget; every report says "No person has
    listened." Why: the listener missed planted clicks, confused neighbours in a batch and drifted between
    asks; pairs and measurement were what held (`references/ai-listener-protocol.md`).
11. **Voice lines come from a provider-neutral, resumable pipeline.** Audition voices blind on the hardest
    words; one voice across languages; text verbatim with style separate; a mood per clip kind; two takes
    for frequent words; trim by a loudness gate; -18 LUFS iterated through the limiter and encoder to
    within 0.3 LU; blind-transcription QA with exact words; state file, key from the environment only,
    request cap. Why: each step answers a fault seen in the worked example: a voice that turned "Freunde"
    into "Freundin", short "!" words coming out as questions, level drift through the encoder
    (`references/voice-pipeline.md`).
12. **Read a generated-asset provider's terms for your audience before bulk generation.** If a clause
    may touch the game, surface it to the owner as a decision with alternatives (another source, a local
    open-licence model, a human recording, no voice), record the decision, and keep assets swappable by
    file name. Why: deciding silently either way takes a decision that belongs to the owner, and file-name
    lookup makes any later change a file swap.
13. **Voice policy is not set here.** Which lines exist, when they play, and what is never said come from
    `child-game-concept`; this skill produces and plays them. Why: one owner per rule keeps the voice
    from drifting into nagging or praise across agents.
14. **Haptics: a vocabulary of three, as data.** `tick`, `thud`, `swell` (or your game's own three), with
    intensities in the same timeline tables as the sounds; unsupported devices and errors are silence;
    none in quiet moments (`references/haptics.md`). Why: a child learns three feelings; more is noise.
15. **Mix by measurement.** Voice on top: duck music 6 dB and effects 9 dB under a line, and measure the
    voice lead per scene; square slider curves; equal-power cross-fades; a glide ticker that sleeps when
    idle; a peak limiter last (`references/mixing.md`). Why: equal 6 dB ducking left the voice only
    0.4-2 dB above effects in busy moments, and many sounds together reached +1.5 dBFS; both were found
    only by measuring mixes.
16. **The audio engine survives the real world.** One owner of the hardware; an Objective-C shim around
    any call that can raise an exception; act on interruption `ended` only; restart on configuration
    change and media reset; a single pending retry; full restart on resume; players silent by default;
    a missing file is silence (`references/audio-engine-robustness.md`). Why: each was a crash, a silent
    game or a click in the worked example.
17. **Test the real graph offline.** Manual rendering mode, tiny sine files at distinct frequencies,
    levels read at one frequency, a fault-injecting engine subclass; write the failing test before the
    fix (`examples/AudioDirectorTests.swift`). Why: "the music comes back after a call" becomes a number
    a build can check, without a device or a free simulator.

## Workflow

1. **Read the brief.** From the design doc: the age band, the voice policy (`child-game-concept`), the
   first-minutes script with its sound and haptic columns, the places and their moods, and games already
   made (their palettes are off the table).
2. **Choose the palette.** Use `references/sound-palettes.md`; adapt one of the mood palettes or invent
   one. Write the palette table, its reasons and per-sound loudness targets into the design doc's sound
   section. If the owner can be asked, show two candidates with a one-line reason each.
3. **Set up the bake tool.** A separate command-line target that writes into the app's audio folder.
   Start from `examples/Synth.swift` and `examples/Recipes.swift`; put your palette in `Palette`.
   Wire `Bake.run` so a fault fails the build.
4. **Write recipes** from the design doc's sound table (`references/synth-recipes.md`). Give every thud a
   300-900 Hz body. Rebake; the gate must pass.
5. **Write the loops** with `examples/Ring.swift` (`references/loops-and-seams.md`): long loops for places
   heard under everything, tempo tied to motion where the design says so. The seam test must pass.
6. **Measure.** `python3 ${CLAUDE_SKILL_DIR}/scripts/listen_batch.py measure <audio folder>`: peaks,
   loudest 400 ms, click score, 2-6 kHz share, phone loss. Render spectrogram images and look at them.
7. **Listen with the protocol.** `listen_batch.py prepare <folder> --work <dir>`, fill in its `Provider`
   for your listener model (key from the environment), `ask`, then `score`. Confirm complaints by
   measurement, rework only confirmed weak sounds, then `pairs <old> <new>` in both orders and keep the
   better version (`references/ai-listener-protocol.md`).
8. **Make the voice lines.** Check the provider's terms for your audience first (rule 12). Write the lines
   file from the voice table in the design doc, fill in `Provider` in
   `${CLAUDE_SKILL_DIR}/scripts/voice_pipeline.py`, then `audition`, choose one voice, `record`, `check`,
   `report`. Re-record every `(!)` row (`references/voice-pipeline.md`).
9. **Build the audio director** from `examples/AudioDirector.swift` and `SafePlay.h/.m`: buses, limiter
   last, loops streamed two passes ahead, voice queue and ducking, square sliders, equal-power fades,
   the restart logic. Put `SafePlay.h/.m` in the app target beside the director (`App/Audio/`) and set
   `SWIFT_OBJC_BRIDGING_HEADER: App/Audio/SafePlay.h` on the app target. Choose the session category
   deliberately and write the reason down.
10. **Add haptics** with the vocabulary of three (`references/haptics.md`).
11. **Test the graph offline** with `examples/AudioDirectorTests.swift`, adapted to your names; add a test
    for every audio bug you fix, written so it fails on the old code first.
12. **Measure the mix** (`references/mixing.md`): voice lead per scene, the busiest moment's peak,
    every loop-to-loop cross-fade for clicks. Fix, re-measure, record the numbers in the design doc.
13. **Report.** A table per sound (blind before -> after, pairs won, what changed), what was not fixed,
    the voice report, measured mix numbers, and "No person has listened", with the sounds a person
    should check first on a real phone and tablet.

## Definition of done

- [ ] The palette is written in the design doc with reasons, differs from the palettes of games already
      made, and is enforced in code (pitch check, attack floor, spectral ceiling, peak ceiling).
- [ ] The bake tool is deterministic, runs from the build, and prints `RESULT: PASS` with every file
      under -6 dBFS peak and every loop without a seam.
- [ ] Every effect ends in true silence; no attack is under the palette's floor.
- [ ] Per-sound loudness targets are in the sound table and the files meet them (loudest 400 ms for
      effects, integrated for loops, -18 LUFS for voice within 0.3 LU).
- [ ] Every thud, landing and knock has a 300-900 Hz body; phone loss at 400 Hz is measured for every
      effect and none is flagged without a written reason.
- [ ] `listen_batch.py measure` shows no click, peak or phone flag left unexplained.
- [ ] The listener protocol ran: planted controls caught (clipped, noisy), complaints confirmed by
      measurement, reworks decided by pair tests in both orders, the request budget respected.
- [ ] Voice: provider terms checked and any clause surfaced to the owner with the decision recorded;
      one voice across languages chosen by blind audition; `voice_pipeline.py report` prints
      `RESULT: PASS`, or every `(!)` row is explained.
- [ ] Assets are looked up by file name; a missing file is silence, tested.
- [ ] Mix measured: voice lead per scene recorded; the busiest moment stays under full scale with the
      limiter last; cross-fades between every pair of loops are click-free.
- [ ] Offline graph tests pass: loop without a gap, cross-fade, recovery after background stop, single
      retry with a refusing engine, SafePlay, missing files, ducking numbers, no clipping, silent start.
- [ ] Haptics use the vocabulary of three with intensities in the timelines, and none in quiet moments.
- [ ] The report says "No person has listened" and lists the sounds a person should check first.

## Anti-patterns

- Choosing sounds one by one without a palette, so effects rub against the music.
- Reusing the worked example's pentatonic music box because it worked once.
- Levelling short effects by peak or by integrated loudness; meeting a loudness target by raising a peaky
  sound into the ceiling.
- A 70 Hz sine as the only weight of an impact; a clearly pitched "body" that reads as wood.
- Pure sine glides for magic, narrow metallic wind, shrill high giggles, bright noise in a loop that plays
  under every gesture.
- Cross-fading the ends of a loop by ear; a seam test with a fixed threshold; scheduling a loop one pass
  ahead.
- Trusting one blind score; asking the listener about clicks; batches where two takes of one sound sit
  together; reworking a sound on an unconfirmed complaint; keeping the new version because it is new.
- Reports that imply someone listened.
- Style instructions in the spoken text; a different voice per language; trimming voice with a silence
  threshold; measuring loudness before the encoder.
- Bulk-generating voices before reading the provider's terms, or deciding a doubtful clause silently.
- Voice lines that nag, praise or instruct because the audio code decided to (voice policy lives in
  `child-game-concept`).
- Calling `play()` on a player without the shim; restarting on interruption `began`; several retries in
  flight; trusting the engine is running after the app returns.
- Setting a new player's volume to 0 at the moment of start; a linear volume cross-fade; a ticker that
  never sleeps.
- Error dialogs or crashes for a missing sound file.

## Files in this skill

| File | What it is | Read/run when |
|---|---|---|
| `references/sound-palettes.md` | What a palette fixes, how to enforce it, seven mood palettes (one worked example, six guidance) | Workflow step 2 |
| `references/synth-recipes.md` | Bake tool structure, building blocks, recipes with numbers, rework loop | Steps 3-4 |
| `references/loops-and-seams.md` | Render twice, ring buffer, seam test, two passes ahead, music-loop craft | Step 5 |
| `references/loudness-and-levels.md` | BS.1770 in code, which number for which sound, peaks, dither, formats, mix measurement | Steps 3-6, 12 |
| `references/phone-speakers-and-timbre.md` | 300-900 Hz body, 400 Hz check, child-safe timbre, spectrograms, session choice | Steps 4, 6 |
| `references/ai-listener-protocol.md` | The listener protocol, trust limits, prompts, results table, report line | Step 7 |
| `references/voice-pipeline.md` | Terms and owner decision, audition, prompts, processing chain, transcription QA, languages | Step 8 |
| `references/haptics.md` | The vocabulary of three, rules, test, sketch | Step 10 |
| `references/mixing.md` | Buses, measured ducking, voice queue, curves, glides, gesture loop, players | Steps 9, 12 |
| `references/audio-engine-robustness.md` | Failure classes with fixes and tests, loading, offline graph tests, other engines | Steps 9, 11 |
| `examples/Synth.swift` | DSP blocks: envelopes, seeded RNG, oscillator, modes, filter, reverb, loudness, seam, file writer | Step 3 |
| `examples/Recipes.swift` | `Palette` with pitch check, `finish`, `level`, `Knock`, neutral recipes, `Bake.run` gate | Steps 3-4 |
| `examples/Ring.swift` | Ring buffer for seamless music loops, soft knee, a small example loop | Step 5 |
| `examples/AudioDirector.swift` | One owner of AVAudioEngine: buses, limiter, loops, voice queue, ducking, restart logic | Step 9 |
| `examples/SafePlay.h`, `examples/SafePlay.m` | Objective-C shim that turns a play exception into NO | Step 9 |
| `examples/AudioDirectorTests.swift` | Offline manual-rendering tests with a fault-injecting engine | Step 11 |
| `scripts/voice_pipeline.py` | Voice template: audition, record, process, check, report; provider stub, env key, cap, state | Step 8 |
| `scripts/listen_batch.py` | Measure, blind batches with planted controls, pairs both orders, ask, score | Steps 6-7 |

The Swift examples were compiled and run while writing this skill: the bake gate passes on the sample
recipes and loop, a planted non-closing loop fails the seam test, and the director tests pass against a
real `AVAudioEngine` on macOS. The scripts need Python 3 and ffmpeg and print `RESULT: PASS|FAIL`.

## Related skills

- `child-game-concept`: voice policy per age band, the first-minutes script with sound and haptic columns,
  the games-made registry where a shipped game's palette is noted.
- `motion-and-character-life`: when cues fire, tempo locks between music and motion, calm variants.
- `game-engine-architecture`: effects as data through one sink, one owner per platform API, simulated-time tests.
- `render-judge-fix-loop`: the sound judge's rubric and event logs from films, which name the cues to listen for.
- `game-design-doc`: where the palette, sound table, voice table and measured mix numbers are written.
