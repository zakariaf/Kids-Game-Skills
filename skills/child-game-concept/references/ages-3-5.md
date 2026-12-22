# Ages 3-5: rules proven by a built game

Status: **proven** in one built game (Scribble Friends, iPad and iPhone, touch only). Every number below was in its design document, read by its code through named constants, and guarded by tests or by judges looking at rendered frames and films. Nothing here has been run with a large group of children; treat the numbers as a strong starting point, not as research results.

Use these as the defaults of the child rules table (`templates/child-rules-table.md`). Change a number only with a written reason beside it.

## 1. The constants

| Rule | Value | Why |
|---|---|---|
| Input vocabulary | Tap and drag only. No long press, double tap, swipe menus, pinch, tilt or shake with meaning. Tilt may move light or depth a little and nothing else | These are the gestures a three-year-old already does on purpose. Anything else is found by accident or never |
| Minimum hit area | At least 2 cm each way on the tightest screen supported. In the worked example: 131 pt, which is 20.1 mm on the smallest phone (a 5.4-inch phone at about 65.1 pt/cm, the densest screen in its matrix). Drawn size may be smaller; hit area never is | Small fingers are imprecise and press with the pad, not the tip. A target sized in points alone shrinks on dense small screens |
| Physical size | Compute points per cm per device (iOS reports no physical size; tell devices apart by native short side in pixels: about 64 pt/cm on phones and small tablets, 52 on large tablets) | Every physical rule (target, tool size, tap slop) must mean the same centimetres on every screen |
| Fingers | Up to 5 act at once, counted over all tools together; more are ignored. A cancelled touch counts as a lift | Children use several fingers and two children share one tablet; an unbounded count lets a whole hand flood the game |
| Palm | A touch with a contact radius over 48 pt makes nothing (no mark, no placed piece) until it travels two tool radii (worked example: brush radius); a touch wider than 45 pt never activates a control | A palm on the glass is not an intent |
| Resting finger | A touch that moves less than 0.8 cm for 1.5 s while another finger is down, or within 1.2 cm of the screen edge, becomes a rest: anything it started drawing fades in 300 ms, it frees its finger slot, it holds nothing back and does nothing on lift (on a top control only after 3 s, so a slow press still works). A lone still finger in the middle of the screen is not a rest | Children hold the device with a thumb on the glass. Without this rule, a resting thumb blocked births and the session end in the worked example's design until a critic caught it |
| Tap | Path under 0.8 cm. On controls and in overlays: starts and ends inside the same hit area within 3 s, however much it smears; a palm never counts | Small hands press and hold, and smear while doing it |
| Answer time | The lift always answers within 50 ms (a gleam, a squash, a sound) | Anything slower reads as "nothing happened", and the child taps again |
| Never blocks touch | New touches are accepted during every animation, transition and overlay entrance | A child does not wait for an animation to finish |
| Overlay haste | An overlay answers only to touches that began at least 500 ms after it opened | Otherwise a double tap opens and closes it, or falls through to what is behind |
| Grouping window (when the verb makes marks or spawns things) | Marks of the same kind made within a short window and near each other join into one result (worked example: 0.9 s and one tool radius, there a brush radius; results start at least 0.4 s apart, at most two at once) | Dabs, dots and second strokes should build one thing, not a crowd; frantic tapping should not flood the screen |
| Failure | None. No fail state, score, timer, lives, lock or anything to read | A child who fails or cannot read leaves. The game rewards doing, not doing right |
| Text | None in the child's world. At most one small label by the grown-ups' entrance, in the world's material, is the only exception | Pre-readers |
| Voice | Names things at the moment they are shown. Never instructs, praises, asks or reminds; nothing is ever said because the child did nothing. A name already spoken in the last 20 s is not repeated on a plain tap; a lesson result is always spoken. Voice never overlaps: one plays, at most one waits | See `teaching-without-words.md` |
| Sound ceiling | Nothing louder than the music bed plus 10 dB. Apart from the bed, no sound starts without a touch except in the opening, the ending scene and the return from it | Loud surprises frighten; unasked sounds annoy the adults in the room |
| Idle demonstration | After 8 s with no touch, a character shows the verb in the world, silently, at most every 20 s | A hint that is play, not a prompt |
| Orientation | Both orientations. A rotation counts as every finger lifting; nothing the child made is lost and the scene never shows a bare page | Children turn the device constantly; rotation was the source of many bugs found only by judges |
| System edges | Defer system gestures on all edges; hide status bar and home indicator. Some tablet multi-finger system gestures cannot be turned off by an app: tell parents about the platform's single-app mode (Guided Access on iOS) in the grown-ups' area | Edge swipes eject a child from the game |
| Session end | Optional, set by a grown-up. If used: counts active play (a touch in the last 30 s), default 15 min (5 / 10 / 15 / off), resets after 30 min idle, ends in a designed scene, never a cut | See `first-minutes-script.md`, section on endings |
| Accessibility | Calm variant of every big moment; colour never the only signal; screen-reader labels on every child target | See `accessibility.md` |

## 2. Touch edge classes to test

All of these were tested as pure logic (a finger state machine as a plain struct with began, moved, ended and tick; no UI framework needed):

- Palm over the radius limit waits until it travels two tool radii.
- Resting hand at the edge and beside another finger becomes a rest and frees its slot; a lone still finger mid-screen does not.
- A sixth finger is ignored even if it starts on another control.
- Cancelled touches end exactly like lifts.
- Coalesced touch samples are forwarded with their contact radius.
- Slow presses on controls (up to 3 s) still count as taps.
- A touch that starts on a control and leaves it acts only after leaving (in the worked example, starting on a paint pot picks the colour; paint appears only once the finger leaves the pot).
- Each touch keeps the tool it started with, so two children can use two tools at once.
- Taps during the first second after arriving somewhere, during transitions and while an ending waits all get an answer.

Layout test: for every supported screen size in both orientations (the worked example used 9 phones and 5 tablets), every child hit area is at least the minimum both ways, none overlap, all sit inside the safe area, and the grown-ups' entrance overlaps no child target. Draw the hit areas on a rendered frame (a layout overlay shot) and look at it.

## 3. The grown-ups' area

Pattern: **the way out is clear to a parent and dull to a child.**

- A small, quiet entrance (worked example: a dull engraved keyhole, deliberately smaller than child targets, in a top safe corner, away from every child target) that a child has no reason to tap twice.
- A gate a pre-reader cannot pass by chance and that does not become a toy (worked example: three random digits written as words, nine keys, 1 in 729 by random tapping, three misses lock the entrance for 30 s). Build its keys from the world's material, not stock system controls.
- It fades while the gate or the area is open so nothing half covers it.
- Behind it: settings that belong to grown-ups (sound levels, language, session length, a way back from the ending scene if there is one), and plain help such as single-app mode.
- Make it part of the world's material, not a system screen dropped on top.

What the gate guards beyond play settings (purchases, external links, accounts, data and privacy texts) is out of scope here; use your own skill for it. Where your design puts one of these behind the gate, mark the seam in the design document with that line.

## 4. What the judges found that tests missed (ages 3-5)

From the worked example's child and engineering judges, all with green unit tests at the time:
- Taps on controls in the first second after arriving in a new place did nothing.
- A lesson result covered by a character's shadow; a result colour lost against a background of the same colour.
- Two lesson effects from one scribble overlapping each other and the controls.
- The grown-ups' entrance half hidden behind a card corner on one phone orientation.
- With the device's silent switch on, the game was mute and nothing explained it (flagged as a design choice; say it in the grown-ups' area).

Turn each such finding into a numbered acceptance check (see `game-design-doc`).
