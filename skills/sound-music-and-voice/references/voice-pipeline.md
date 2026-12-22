# Voice pipeline (provider-neutral)

Spoken lines are produced like any other asset: by a script, in batches, with a budget, checked by
measurement and by a blind listener, and delivered as files the game looks up by name. The pattern works
for any text-to-speech service, a local open-licence voice model, or a human recording session (skip the
synthesis step, keep the rest). `scripts/voice_pipeline.py` is the template.

What is said, and when, is not decided here. Voice policy per age band (for example, for ages 3-5 in the
worked example: the voice names things at the moment they are shown and never instructs, praises, asks or
nags) is owned by `child-game-concept`. This skill produces the lines that policy calls for.

## Before bulk generation: terms and the owner's decision

Read the provider's terms for your audience and your use before generating in bulk. Some services
restrict use in products directed at, or likely to be used by, minors; some restrict how generated output
may be distributed. If a clause may touch your game:

1. Surface it to the owner as a decision, quoting the clause, with alternatives. The worked example's
   alternatives were: a local open-licence voice model (no such clause, both languages needed), a human
   recording, or no voice (which would lose the spoken colour names the game teaches with).
2. Record the owner's decision and its date in the design doc.
3. Keep assets swappable by file name (`Voice/<lang>/<clip>.m4a`), so a different source can replace every
   clip without touching code.

Do not decide it silently either way. Licensing and business terms beyond this prompt to check are out of
scope here; use your own skill for them.

## Commands (`voice_pipeline.py`)

| Command | Does | Costs requests |
|---|---|---|
| `audition` | the same few lines, in every language, in each candidate voice | yes |
| `record [clip ...]` | one new raw take per clip (earlier takes kept as `.N.old`), then `process` | yes |
| `process [clip ...]` | post-process again from the raw take, no new take | no |
| `check [clip ...]` | blind transcription of the finished files | yes (batched) |
| `report` | markdown table and `RESULT: PASS/FAIL` | no |

Everything lives in a work folder: raw takes, `state.json` (per-clip results and the request counter),
`report.md`. Runs resume: a clip that failed is re-run by name. A thread pool of 4; one failure prints
`FAILED <clip> <error>` and never kills the batch. The key comes from an environment variable named on the
command line, read inside the provider adapter only. The cap (150 in the worked example) stops the script.

## Choosing the voice: audition on the hardest words

- Three candidate voices x three lines x every language. Choose lines that are hardest to get right: the
  most confusable word, a word with sounds specific to one language (umlauts), a long calm sentence.
- Judge blind: send the takes to the listener for transcription and a quality score, without saying
  which voice is which.
- Pick one voice for all languages. In the worked example the chosen voice was first in English and a
  close second in German; it was still chosen for consistency, because the German winner turned "Freunde"
  (friends) into "Freundin" (one female friend) and was weaker in English. Judge on the words that matter, not on
  timbre alone.

## Prompt design

- The text is spoken verbatim. Style goes in a separate instruction or annotation the service offers, so
  it is never read aloud. Pick the language through the service's language setting.
- Style = a speaker line written in the target language ("Warm, unhurried adult speaking natural English
  close to a small child, with a smile. Clear and calm, not sing-song.") + a mood per clip kind.
- Moods that worked: "happy and calm, a quiet delight; falling melody, not a question" (short words with
  "!" often come out rising); "softly amazed, slower and lower, the vowel held a little longer";
  "full voice, no whisper, no audible breath"; for a goodnight line "very soft, slow and sleepy, but
  voiced, not whispered"; only the one line meant to whisper gets "a gentle whisper".
- Two takes per frequently heard word, with two different moods (`_a`, `_b`); the game alternates them so
  the same word never repeats identically.
- Wordless sounds (giggles) can be generated as text ("Hee hee hee.") with a style like "voiced and round,
  close and quiet; no words, no snort, no loud breath". They are exempt from the exact-words rule. The
  worked example kept recorded giggles only as a full set (all six or none), with synthesised giggles as
  the fallback.

## Post-processing chain (`process()`)

1. Decode to 48 kHz mono float (ffmpeg).
2. Trim by a loudness gate, not a silence threshold: 5 ms RMS steps louder than 34 dB below the loudest
   step. Drop a lone leading tick followed by more than 130 ms of nothing (mouth noise); allow a longer gap
   at the end (a final b or t comes late). Optional "first phrase only" for giggles.
3. Keep 10 ms before and 40 ms after, with short linear fades (soft consonants stay whole).
4. Gain to -18 LUFS measured on the sound alone (repeat to 6 s for the meter).
5. Limiter at 192 kHz oversampling (`alimiter` limit 0.67, attack 3 ms, release 60 ms) for true peak under
   -2 dBFS; 50 ms of head silence (`adelay`); pad the tail; AAC 96 kbit/s mono 48 kHz; strip metadata;
   faststart.
6. Decode the encoded file, measure again, correct the gain, and repeat up to 3 times until within 0.3 LU.
   The limiter and the encoder move the level.
7. Store seconds, head ms, tail ms, LUFS, peak dB and the count of raw samples at full scale.

Result in the worked example: about 60 ms head and 150 ms tail after encoding, -18.0 LUFS.

## QA: blind transcription

- Send finished files (24 kHz mono WAV) to a model with audio input, several unrelated clips per request,
  temperature 0, strict JSON: `transcript` (verbatim, in the language spoken, "do not guess what was
  intended"), `language`, `native_accent` (true only if a native speaker would say it so), `accent_note`,
  `extra_sounds`, `cut_off`, `robotic`, `mood`, `quality` 1-10 "as a line spoken to a small child in a
  finished app".
- Build batches by striding through the clip list, so both takes of one word never share a request (they
  would give each other away).
- Pass rule: transcript words equal the intended words after normalising (lower case, punctuation
  stripped, apostrophes unified, language-specific letters kept); not cut off; not robotic; native accent;
  no extra sounds. Anything else is flagged `(!)` and re-recorded.
- Document known false positives rather than hide them (giggles flagged for laughter; a goodnight line
  heard as a soft whisper with breath, accepted as suitable).
- Re-ask rather than trust one sample. Listener noise is real: one run heard "Hello" as slightly rising
  and the final blind check scored it 10; one run called a German colour word breathy.
- The report ends with "No person has listened to the clips." and names which a person should check first.

## Several languages

- The same line set in every language, written once per language in the lines file, keys identical.
- The speaker instruction is written in the target language.
- The game picks the language folder at runtime and loads that language's clips when it is chosen; a
  missing file is silence, never an error.

## At runtime (see `mixing.md` and `examples/AudioDirector.swift`)

One line plays, at most one waits, a newer line replaces the waiting one; a counter (not a Bool) stops an
old line's end callback from ending the new one; takes alternate; music and effects duck under the voice
when the voice volume is above zero. A rule like "a colour word at most once per 20 s" is a pure gate in
the game core, unit-tested there, not inside the audio code.
