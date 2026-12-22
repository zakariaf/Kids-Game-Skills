# <Game name>: design and file contract

<One paragraph: working title, platform and engine, age band, what the child does in one sentence.>

This document is the single source of truth. Part A is the design. Part B is the file contract. Part C is the acceptance checks. Where a number appears here, the code uses that number. When a task and this document disagree, the document sentence is fixed so they agree.

Honest status: <what has run and where; which numbers are budgets, not measurements; which target pictures came from tools that do not ship; which moments have no target picture yet; whether any child has played a prototype.>

Prototype sources reused by this build live in `<repo folder>`; scratch folders are not kept.

## Owner decisions

| Decision | Choice | Decided by, when |
|---|---|---|
| Age band | <3-5 or 6-9> | <owner, date> |
| Platform and engine | <devices, engine, language> | <owner, date> |
| Concept | <name: learning goal, core verb, world> | <owner, date> |
| Look | <name of the chosen look> | <owner, date> |
| Third-party providers | <none, or provider and that its terms were shown to the owner> | <owner, date> |
| Business choices | <this game's own choices, stated as choices; the mechanisms are out of scope here> | <owner, date> |

## Games made

<Copied from the games-made registry in child-game-concept (the seed plus the owner's own registry). One line per entry, then: how this concept differs in core verb, and in learning goal or world.>

## Styles avoided

<Copied from the styles-used registry in art-direction (the seed plus the owner's own registry). Then: how the chosen look differs on at least three of the five style axes from every shipped entry, and the stated difference from any explored entry it comes close to.>

---

# Part A. Design

## A0. Decision

**Winner: <look name>.** <Principle in one sentence.>

| Look | First glance | Charm for the age band | Clarity of the learning goal | <axis 4: robustness to the worst real input, renamed> | <axis 5: holds in the hardest scene, renamed> | Running cost | Total /60 |
|---|---|---|---|---|---|---|---|
| <look 1> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <sum> |
| <look 2> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <sum> |
| <look 3> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <0-10> | <sum> |

Why it wins, from the frames:

- <observation visible in a named frame>
- <observation visible in a named frame>

Graft table:

| From | What | Why |
|---|---|---|
| <losing look or prototype> | <feature> | <reason> |

## A1. First minutes

t counts from <the moment the clock starts>.

| t | What the child sees | Sound, haptic |
|---|---|---|
| 0.0 | <first frame; what hides shader compile and first decode> | <none> |
| <t> | <hook beat> | <sound, haptic> |
| <t> | <the single in-world hint> | <none> |
| <t> | <idle demonstration: after how long, how often, silent> | <none> |
| <t> | <first touch and its answer> | <sound, haptic, voice> |
| <t> | <first lesson moment> | <sound, voice> |

Returning launches: <shorter opening>. Any touch skips the opening.

## A2. Child rules as constants

| Rule | Value | Constant | Status |
|---|---|---|---|
| Input | <gestures that have meaning> | `<ChildRules.input>` | <proven / guidance> |
| Target size | <cm, and pt on the tightest screen> | `<ChildRules.minTarget>` | <proven / guidance> |
| Fingers | <count> | `<ChildRules.maxFingers>` | <proven / guidance> |
| Response | <ms from lift to answer> | `<ChildRules.answerMs>` | <proven / guidance> |
| Failure | <none, or light goals with soft retry> | <n/a> | <proven / guidance> |
| Loudness | <ceiling relative to the bed> | `<Mix.ceilingDb>` | <proven / guidance> |
| Ending | <designed scene, length> | `<Session.limit>` | <proven / guidance> |

## A3. Art bible

<Paste the full bible from art-direction's template: principle, ramps, palette per place and time, light rig, planes and z, materials reuse/fix, faces, numbered fixes from review.>

## A4. Interaction: outcome tables and beats

### A4.1 <touch target> outcomes, in priority order

| Priority | Outcome | Condition (numbers) | What the child sees and hears |
|---|---|---|---|
| 1 | <outcome> | <threshold> | <result> |
| <n> | Nothing lost | <the fallback> | <result> |

### A4.2 <big moment> (<total> ms, never blocks touch)

| ms | Beat | Motion (springs as response, damping) | Sound, haptic |
|---|---|---|---|
| <0-160> | <beat> | <motion> | <sound> |

Calm variant: <what replaces it under Reduce Motion, length>.

### A4.3 Sizes and counts

<Size range, how many at once, placement rule, where overflow goes.>

## A5. Places and scenes

One column per place, scene or level (a one-scene game has one column). Rows the game does not have (no characters, no idle acts) say `not used`.

| | <Place, scene or level 1> | <... n> |
|---|---|---|
| Scenery | <layers back to front> | <layers> |
| Characters | <how they adapt, or not used> | <how> |
| Ground | <stand, float, shadow> | <> |
| Light | <key, fill, bounce> | <> |
| Alive without touch | <motion with periods in s> | <> |
| Reacts | <what answers play> | <> |
| Sound bed | <bed name> | <> |
| Idle or dance | <acts, or not used> | <> |

### Transitions

<Beat table per transition, what is loaded when, what each touch target does during it.>

## A6. Sound and voice

| Clip file | Line | When |
|---|---|---|
| `<voice_file>` | <words> | <moment> |

| Sound file | Recipe | When |
|---|---|---|
| `<sound_file>` | <how it is made> | <moment> |

| Bed | Length | Tempo | Instruments | Seam rule |
|---|---|---|---|---|
| `<bed_name>` | <s> | <bpm> | <palette> | <test> |

Voice rules: <what it names, what it never says, repetition limit, never overlapping>. Mixing: <ducking dB, fades ms>.

## A7. Performance budget

Target device: <device, memory, resolution, fps>. Floor: <lowest supported>. Status: <budget or measured, and where>.

| Budget | Target |
|---|---|
| Frame, CPU main thread | <ms, split by part, with slack> |
| Frame, GPU | <ms, split by part, with slack> |
| Overdraw | <screens at rest, screens at worst moment> |
| Draw calls, nodes, particles | <counts> |
| Texture memory | <MB per place, peak> |
| Loading | <strategy, target time> |
| Launch | <first frame, shader warm-up> |

Tiers: <how chosen, what each changes>. Cut order if missed: <1, 2, 3>. Verify early on a device: <assumptions the design leans on>.

## Out-of-scope seams

| Seam | Where it touches play | What this design provides | Status |
|---|---|---|---|
| <seam, or write None below the table> | <place in the game> | <scene, hook or pure function> | Out of scope here; use your own skill for it. |

## Open points

- <owner question that does not block the build>

---

# Part B. File contract

## B0. Rules for everyone

- Toolchain and language mode: <...>
- Layering, strictly downward: `<Shell> -> <Play> -> <Kit> -> <Core>`
- Forbidden imports: <which layers import no UI, audio, haptics or sensor frameworks, and why>
- Rules that need a test live in a package, never in the app shell.
- One owner per platform API: touches `<file>`, motion sensors `<file>`, audio `<folder>`, file system `<folder>`.
- The scene talks upward only through `<WorldSink>`.
- Units: <points, origin, y direction>.
- Art and sound come from: <build-time tools>.
- Shared files: touch only your stream's files; never edit another's; no signature change without a compatible overload; compile after each save.

## B1. Tree

```text
<game>/
  DESIGN.md
  <file>                          <one line of purpose>
  <folder>/
    <file>                        <one line of purpose>
```

## B2. Shared vocabulary (defined once, used by all)

```swift
// <file that owns these>
<enums and structs that cross stream boundaries>
```

## B3. Modules

### <Module> (<pure, tested | scene, main actor>)

| File | Responsibility | Public surface | May call |
|---|---|---|---|
| `<file>` | <one sentence> | `<real signatures>` | <modules or none> |

Touch routing, in order: <1, 2, 3>. Mode changes only through `<enter(_:)>`. Update order: <...>.

## B4. Tools

| Tool | Command | Output | Contract |
|---|---|---|---|
| `<ArtBake>` | `<command>` | <files> | <sizes, manifest fields, deterministic> |
| `<Review>` | `<command>` | <PNG per shot, timing file> | <sizes; every shot named in Part C> |

## B5. Streams and gates

<Paste templates/stream-table.md and fill it: stream table, ordering, hero gate, unseen-moments gate.>

---

# Part C. Acceptance checks

Each is a number, a test, or something visible in a named shot. "Device" means the target device in A7.

**Build and rules**

1. <command> passes; <test count or names>.
2. <grep check of the layering in B0>.

**Layout and touch**

3. `<LayoutTests>`: <screen sizes, orientations, minimum hit area, no overlap, inside safe area>.

**<The core verb>**

4. `<shot>` shot at <size>: <listed visible contents>.

**Motion**

5. `<DirectorTests>`: <continuity scan thresholds>; `<strip>` (<n> frames at the times in A4) shows, in order: <events>.

**Performance (on the device; not provable from the desktop)**

6. <fps, hitch, memory, launch numbers on the target device>.

**Look**

7. Hero and unseen-moments gates (B5) are signed off by eye with the frames attached.
