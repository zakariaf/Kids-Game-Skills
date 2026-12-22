# AI listener protocol: checking sound when nobody can listen

An agent cannot hear 50 effects and four music loops. A model with audio input can describe and score
them, but it is a screening tool, not a verdict: it confuses neighbouring clips, scores drift between
asks, and it misses some faults entirely. Use it inside this protocol, and say plainly in every report
that no person has listened.

## Setup

- A model with audio input, called from a script. The key is read from an environment variable inside
  the script only; never printed, logged, or written to a file.
- A hard request budget, counted in a state file across runs (the worked example used at most 90
  requests for effects and loops, and a separate cap of 150 for the voice pipeline). The script stops at
  the cap.
- Send nothing except the synthesised files and neutral questions. No file names, no purposes in the
  blind pass, no project details.
- `scripts/listen_batch.py` prepares everything: neutral numbers, shuffled order, planted controls, phone
  copies, batches that keep variants of one sound apart, and a local key that is never sent.

## The protocol

1. **Measure first.** `listen_batch.py measure <folder>`: peak, loudest 400 ms, click score, 2-6 kHz
   share, phone loss. Fix what measurement already shows before spending requests.
2. **Blind pass.** Neutral numbers, 3-6 short effects per request (smaller batches for important sounds).
   Per clip: a plain description, pleasantness 0-10 for a small child, problems heard (click, crackle,
   hiss, distortion, harsh, shrill, scary, ghostly, too loud, cut off).
3. **Planted controls.** Each run includes deliberately damaged copies: clipped, noisy, and with
   one-sample clicks. If the listener misses the clipped or noisy control, do not trust that run.
4. **Informed pass.** Now tell it the purpose ("a soft pop when a creature is born") and ask whether it
   fits, and one concrete change.
5. **Two independent asks for important sounds** (the ones heard most often, the first ones heard, the
   loops). Different batches, different neighbours.
6. **Cross-check every complaint by measurement before believing it.** A "click" must show in the click
   score or a spectrogram; "harsh" must show as 2-6 kHz energy; "too quiet on a phone" as phone loss;
   "a seam" as a seam-test failure, or not at all when the seam is spliced into the middle of the clip.
7. **Rework only confirmed weak sounds** in their recipe; rebake; listen again.
8. **Pair tests decide.** Old against new, both orders (A/B and B/A in separate requests); report "pairs
   won by the new version". Keep the better version, which is sometimes the old one.
9. **Report honestly**, including what was not fixed and where scores moved the wrong way.

## What the worked example learned about trust

- The listener caught the clipped and the noisy control but **missed planted clicks**. Clicks are
  therefore judged by measurement only.
- In batches of 3-6 it sometimes mixed up neighbours ("heard a paper sound as a triangle chime"). Blind
  scores are rough; small batches for important files.
- Pair tests were more trustworthy than absolute scores. Some reworked sounds scored worse blind but won
  their pairs (a book opening 5 -> 3, a landing 5 -> 4); the report said so plainly.
- One rework lost every pair (a thud with a clearly pitched new body, heard as a hard wooden knock). The
  original was kept and made 2 dB louder.
- Re-ask rather than trust one sample: one run heard "Hello" as slightly rising; the final blind check
  scored it 10.
- Outcome: 25 files reworked, 25 effects and 4 loops unchanged; loops scored 9/10, 8/9, 9/10, 7/9 in two
  independent blind asks, with no join heard when the seam was spliced into the middle.

## Prompts

Blind (per batch; `BLIND` in `listen_batch.py`):

    You hear {n} separate short sounds from a game for small children, numbered in order. They are
    unrelated. For each, return a JSON object: "n", "description", "pleasant" (0-10 for a small child),
    "problems" (click, crackle, hiss, distortion, harsh, shrill, scary, ghostly, too loud, cut off, or ""),
    "notes". Return a JSON list, one object per sound, in order.

Informed: `Sound {i} is meant to be: {purpose}. Does it fit that purpose for a small child? "fits" 0-10,
"why", "change".`

Pair: `You hear two versions, A then B, of one game sound meant to be: {purpose}. Which fits better for a
small child? "better" A or B, "margin", "why".` Ask again with the order swapped.

Use temperature 0 and a JSON response format where the service offers them.

## Results table (imitate this)

| File | Blind before -> after | Pairs won by new | What changed |
|---|---|---|---|
| gather | 3 -> 8 | n/m | "ghostly howling glide" replaced by eight glassy droplets |
| whoosh_up | 4 -> 8 | n/m | metallic wind -> soft wind with eight rising notes |
| breath_big | 3 "scary" -> 7 | n/m | wider mouth resonances, quiet climbing harp |
| mix_swirl | 4 "shrill" -> 8 | n/m | whistle -> circling soft drips |
| book_bump | - | none | new body heard as a wooden knock; original kept, +2 dB |

Blind scores and changes are the worked example's; "n/m" marks where you record pairs won out of pairs asked.

## The report line

Every sound report ends with: **"No person has listened."** Then name the sounds a person should check
first on a real phone and a real tablet speaker: the most frequent sound, the first sounds of the first
minute, anything reworked against a listener complaint, and anything whose blind score fell. In the
worked example that list was the brush loop, the landing, the yawn, the book opening, the soft pop and
the gathering sound.

The sound rubric that judges use when reviewing a build is owned by `render-judge-fix-loop`; this
protocol is how the evidence for it is gathered.
