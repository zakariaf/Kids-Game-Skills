# Contributing

Thanks for helping. These skills exist so that anyone can ask an agent for a children's game and get
something beautiful, original and kind to a child. Contributions that make games better crafted, or
more different from each other, are the most welcome.

## What belongs here

- **Craft and method** for making the game itself: concept, child and age-band design, art
  direction, code-made art, shaders and rendering, motion, sound and voice, engine, performance,
  and the multi-agent process (design doc, prototypes, render-judge-fix loops).
- **Your finished game in the registries.** Your own registries outside the skill folder already
  keep it for your next game. To share it with everyone, add its concept to
  `skills/child-game-concept/references/games-made.md` and its look to
  `skills/art-direction/references/styles-used.md`, so the next game steers clear of both.
- **New worked examples in a different style.** A second or third worked example in a look unlike
  cut paper is worth more than another detail about the first one.

## What stays out

- **Business and infrastructure:** payments, subscriptions, ads, accounts and login, online play,
  saving and syncing data, analytics, privacy and legal texts, store release. They are not
  forbidden; they belong in your own skills. Where one touches play, write one neutral line:
  "Out of scope here; use your own skill for it." Never wording that mandates or forbids a business
  choice.
- **A fixed look.** Skills teach method. Example code uses neutral names (`Critter`, `Stage`, `Prop`)
  and rotates across styles; anything taken from Scribble Friends is labelled as a worked example.
- **Personal details.** No email addresses, phone numbers, account or key identifiers, absolute
  paths from your machine, or details about real children.

## Skill format

```yaml
---
name: skill-name            # equals the folder name; lowercase letters, digits and hyphens
description: "Verb-first, third person, up to about 300 characters. Use when <trigger>. Not for <thing> (other-skill)."
license: MIT
---
```

Body, in this order: a title and one paragraph; a **Scope boundary** paragraph naming the sibling
skills that own adjacent topics; `## Rules that must hold` (numbered, each with a "Why:"); `## Workflow`;
`## Definition of done`; `## Anti-patterns`; `## Files in this skill` (every file listed);
`## Related skills`. Keep `SKILL.md` under about 300 lines and put depth in `references/`.

- Skills are self-contained: no links outside their own folder, no `../`, no absolute paths. Other
  skills are named for hand-off, never depended on.
- A rule lives in one skill. Others point to it by name.
- Say what is proven by a built game and what is guidance.

## Before opening a pull request

```bash
scripts/validate.sh                        # must end with RESULT: PASS (includes the privacy and skill-shape checks)
claude plugin validate . --strict          # plugin + marketplace manifests
```

- [ ] `skills.json` and `.claude-plugin/marketplace.json` list every skill folder.
- [ ] Every relative link and image resolves.
- [ ] Images are JPEG, at most 1 MB each.
- [ ] No business-or-infrastructure rule slipped in, and no single look is presented as the default.
