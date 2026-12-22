# Critic brief (design phase)

Parallel, read-only, judging model at medium effort. One agent per lens; at least child, art and engineer. Add motion or sound when the game leans on them.

```text
<COMMON preamble>

Read <repo>/DESIGN.md. <LENS> Do not edit it or any project file; scratch only in <scratch>/critic-<lens>/.
Verify every suspicion before you report it: by reading the prototype sources, or by running a small probe (a test,
a timing, a render). Report only confirmed problems.
Return a ranked list of confirmed problems, each with: what is wrong, the evidence (section, file:line, probe result),
and the smallest fix that solves it. Do not propose new features; if something is missing, name the smallest addition.
```

## Lenses

**Child.**
```text
You know how <age band> children really use a tablet: <for 3-5: whole hands, frantic tapping, very short strokes,
drawing over everything, holding a corner of the screen, leaving through the home gesture, repeating one thing forty
times; for 6-9: skipping instructions, testing limits, wanting to finish and show someone>. Walk through the design as
that child, and as a tired parent. Find where it confuses, bores, over-stimulates, teaches something false, loses
the child's work, or can get stuck.
```

**Art.**
```text
You judge game awards. Open the winning look's frames and read the art bible and motion timelines. Find where the
result would still look like programmer art, where places would feel like recolours, where UI feels stock or flat,
where motion lacks weight, where a target frame depends on code that will not ship, and what single additions would
most raise the quality without adding noise.
```

**Engineer.**
```text
You must build it. Check the design against the prototype sources in <scratch>/looks: contradictions, missing
contract pieces, wrong signatures, features the engine or platform cannot do or that behave differently from the
offscreen renderer, frame-cost and memory risks (count layers, measure decode times), checks that cannot be measured.
Run the prototypes' tests and small timing probes to confirm.
```

## Why these rules

- **Read-only:** a critic that edits becomes a second author with no owner.
- **Verify:** in the worked example the engineer critic ran the engine's tests and timed image decode, which turned "the scenery may be slow" into "34 blended layers, at most 9 sheets"; unverified criticism would have been ignored or, worse, obeyed.
- **Smallest fix:** keeps the reviser from importing a redesign.
- **No new features:** critics love adding; the reviser should not have to fight scope growth on every line.
