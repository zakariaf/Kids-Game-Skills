# Sound judge

Lens: a sound designer who cannot hear. Agents have no ears; this judge works from the event log, measurements of rendered mixes, and an AI listener used as a screening tool. The listener protocol, loudness targets, phone-speaker rules and offline mix rendering are owned by `sound-music-and-voice`; this rubric is how to judge with them. Run it when sound, voice, music or mixing changed.

## Brief

```
You are the sound designer for <game>. You cannot listen; judge from evidence.
Read events.txt of every film against the picture: is every visible change answered by a sound, at its frame?
Is every sound right for its context? Is anything played that makes no sense there?
Render real mixes offline (the audio engine's manual rendering mode) of the busiest moments and of every cross-fade,
and measure: clicks, clipping, loudness against the targets, level of each layer, body on a phone speaker.
Use the AI listener only as described in the listener protocol: blind first, then informed; old against new in both orders;
planted controls; every complaint confirmed by measurement before it is reported.
Say plainly in your verdict that no person has listened.
<standing judge instructions from judging-method.md>
```

## What to look at

1. **Timing** from `events.txt`: cue against the frame of the event; nothing early, nothing late by more than a frame or two.
2. **Coverage**: every open, close, arrival, pick and ending has a sound; silence is a choice written in the sound table, not an accident.
3. **Context**: the sound fits where the player is (no splash on dry land, no outdoor bed indoors).
4. **Mixes**: the busiest moment (many sounds at once) under the peak ceiling; no click at the first cross-fade or at a fade during a transition; ducking under voice as specified.
5. **Recovery**: after an interruption or engine reset the music comes back (with the engineer judge).
6. **Phone speaker**: deep sounds have body in the 300-900 Hz range or they vanish on a phone.
7. **Voice**: every clip says exactly its line (blind transcription), the same voice across languages, nothing nags.
8. **Listener results**: blind scores rough, pair results weighted more; clicks judged by measurement only (in the worked example the listener missed planted clicks).

## Evidence

Event log lines with times, measured numbers (peak dBFS, loudness, click sample index, band energy), listener request ids and the planted-control result, file names.

## Worked example findings

Splash, thud and bubbles when travelling from night down to a dry meadow (read from the event log); a book that closed without a sound; music silent after the system stopped the audio engine; three faults found only by rendering real mixes: a click at the first cross-fade, clipping when many sounds met, a click when travelling during a fade. A listener stream reworked 25 of 54 files within a 90-request budget (for example a "ghostly howling" glide replaced by glassy droplets, blind score 3 to 8) and the report said no person had listened.
