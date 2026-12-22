# Reviser brief

One agent, strong builder at high effort, after all critics. Edits only DESIGN.md.

```text
<COMMON preamble>

Read <repo>/DESIGN.md and the critiques below. For each finding decide: apply, apply in a smaller form, or reject.
Apply the fixes that are right. Reject the ones that are wrong, unverified, or add scope or clutter, and say why in one
line each. After your edits the file contract must still be consistent: every renamed type, file or constant renamed
everywhere; every new behaviour has an owning file, a stream and an acceptance check; numbers that appear twice agree.
Edit only DESIGN.md.

CHILD CRITIC: <critic result, truncated>
ART CRITIC: <critic result, truncated>
ENGINEER CRITIC: <critic result, truncated>

Return: what you changed (finding -> section), what you rejected and why, and the remaining risks.
```

## Notes

- The reviser is a builder, not a judge: it must keep an 800-line document consistent, which is writing work.
- Rejections are recorded, so the owner can overturn one between phases.
- If a critic found that a target frame came from code that will not ship, the reviser adds or tightens the hero gate rather than lowering the bar.
