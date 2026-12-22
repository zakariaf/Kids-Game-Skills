# Scope boundary

These skills teach how to make the game itself: concept and child design, art direction, art made in code, rendering, motion, sound and voice, the engine, performance, and the multi-agent build process. Business and infrastructure are a different job with their own skills. These skills neither cover nor forbid them.

## The exact line

> Out of scope here; use your own skill for it.

Use it word for word wherever a business or infrastructure topic comes up: in the design doc, in a stream brief, in a judge's report, in an answer to the owner. Then carry on with the part that is in scope.

## What is out of scope

| Topic | Examples |
|---|---|
| Money | Prices, in-app purchases, subscriptions, receipts, restoring purchases |
| Ads | Ad networks, ad placement, ad-free tiers |
| Identity | Accounts, login, sign-in screens, family sharing, profiles stored on a server |
| Network play | Online play, multiplayer over a network, leaderboards, friend lists |
| Data | Saving and syncing progress, local or cloud; backups; migrations |
| Measurement | Analytics, telemetry, crash reporting services, A/B tests |
| Legal | Privacy policy, terms, consent flows, data-protection and kids'-category compliance texts |
| Release | App Store or Play submission, store pages, store screenshots, review notes, pricing tiers |

## Where they touch play: mark the seam

Some of these meet the child's experience. The child-facing part stays in scope; the mechanism behind it does not. Mark each seam in `DESIGN.md` so builders know where to stop and the owner knows where their own work plugs in.

| Seam | In scope here (design it) | Out of scope (mark it) |
|---|---|---|
| A parental gate before a purchase or an outside link | The gate's look and feel as part of the world, a challenge clear to a parent and dull to a child (`child-game-concept`) | The purchase, the link target, what the gate protects |
| A grown-ups' area | Its placement, how a parent finds it, that a child does not find it interesting | Account, subscription or data settings that live inside it |
| A sign-in or profile screen | How it fits the art bible, touch targets, what the child sees while waiting | Identity, servers, credentials |
| Saved progress or a gallery of the child's creations | The promise to the child (a creation is never lost while the game runs), caps and kind retirement, a pure core that can be serialised (`game-engine-architecture`) | Where and how it is stored or synced |
| Events for measurement | The effects sink that already carries sound, haptics and voice events (`game-engine-architecture`) | Sending any of it anywhere |
| Store screenshots | The review tool renders named shots at device sizes (`render-judge-fix-loop`) | Choosing, captioning and uploading store images |
| Third-party generated assets or voices | Making and checking them (`sound-music-and-voice`, `code-made-art`) | The provider's terms for your audience and use: an owner decision, surfaced before bulk generation |

### How to write a seam in `DESIGN.md`

Add a short section, for example under Part A's open points:

```markdown
### Out-of-scope seams
| Seam | Where it touches play | What this design provides | Status |
|---|---|---|---|
| Purchase behind the grown-ups' area | Grown-ups' area, second card | Gate scene and a `onGatePassed` hook | Out of scope here; use your own skill for it. |
| Saving creations between launches | Gallery | `Gallery.encode()` / `decode(_:)` in the pure core, tested against damaged data | Out of scope here; use your own skill for it. |
```

Builders implement the left two columns and the hook; nobody builds the right-hand mechanism inside this pipeline.

## Wording to use and wording to avoid

Use neutral, descriptive wording:
- "Out of scope here; use your own skill for it."
- "This game chose to be free and offline; that was its choice." (for a worked example)
- "Where a purchase sits behind the grown-ups' area, the gate is designed here; the purchase is out of scope here; use your own skill for it."

Avoid any sentence that tells the reader what business model a kids' game must or must not have: no instruction to keep a game offline, free, ad-free or account-free, and no instruction to add any of those either. Such choices belong to the owner and to their own skills. The child-design rules in `child-game-concept` (no reading needed at ages 3-5, every touch answered, no fail state) are about play, not business, and stay.

## The worked example's choice, stated as a choice

Scribble Friends (worked example) was free, offline, with no purchases, ads or accounts, because its owner wanted it that way from the start; an earlier plan that used a paid art service was dropped for the same reason, which is why all its art and sound are made in code. That was that game's constraint. A new game may make the opposite choices, and every craft skill here still applies.
