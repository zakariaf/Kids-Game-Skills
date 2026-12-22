# Accessibility policy

Write it at concept time, as part of the design, so every timeline gets its calm variant and every target its label from the start. Owned here as policy; the calm animations themselves are built with `motion-and-character-life`.

## 1. Reduce Motion: a calm variant for every big moment

Make a table with one row per big moment. The calm version tells the same story through light, colour and the face instead of travel, squash and shake.

Worked example (Scribble Friends; one worked example, not a template):

| Moment | Calm replacement |
|---|---|
| Opening | 700 ms fade from the still page |
| Touching a control | 3 % squash, one ripple |
| Birth of a creature | 2.6 s: same story through light, colour and face; no hop, squash, tremble or droplets |
| Mix (the lesson) | 900 ms colour cross-fade, face only; the two ingredient dots lie across each other without moving, the badge fades in around them and they fade into its centre |
| Journey to another place | 1 s dissolve |
| Ambient motion | halved or off |
| Tilt parallax | off |

The lesson must survive the calm variant: the cause and the effect are still both shown.

Check: in the calm variant's strip, the centre of a moving character moves less than a small distance (worked example: under 4 pt across the whole birth strip).

## 2. Colour is never the only signal

- Every colour that carries meaning is also spoken (the voice names it) or shown by shape, pattern or position.
- Measure contrast where it matters: a character against each background of each place and time (worked example: contrast ratio at least 2.0 for a purple character against each night background, by body or rim).
- Test the palette under common colour-vision deficiency simulations and look at the result (recommended; not done in the worked example).

## 3. Screen reader

- The play area is one element that allows direct interaction, so the core verb still works with the screen reader on.
- Every child target has a short label in the chosen language ("Red paint", "Places", "Friends book", "Orange friend"), and activating it does the tap action (a creature dances, a pot selects its colour).
- Announcements at the lesson moments and arrivals ("Red and yellow make orange", "Under the sea", "Good night").
- Labels carry their language, so they are read correctly on a device set to another language.
- The same accessibility items can double as the test locators for UI tests: one surface, two uses.

## 4. Grown-ups' screens

- Ordinary platform controls with labels and values, text that scales to the largest accessibility sizes, readable contrast.
- Plain words: what each setting does in one line.

## 5. Sound and haptics

- Nothing depends on sound alone: every sound has a visible cause.
- Respect the device's silent switch and volume; say in the grown-ups' area how sound behaves.
- Haptics are a light extra, never the only feedback, and off during calm scenes such as bedtime.

## 6. Physical access

- The minimum hit area and slow-press tap rules in `ages-3-5.md` already help children with motor difficulties; keep them in every band.
- No gesture is required that needs two hands or a precise timing window for ages 3-5.
