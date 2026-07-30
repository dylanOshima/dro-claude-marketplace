# Gap spec template

When a foundation can't express the design, record it in the project's `lan-ui-gaps.md`.
This file is a scoped, PR-ready contribution list for the LAN-UI library — it is **not**
auto-merged; the user opens the PR. One `## Gap` block per shortfall.

```markdown
# lan-ui gaps — <project name>

Contributions LAN-UI would need to fully support this design system.

## Gap: <short title>
- **Design needs:** <what the design requires, concretely>
- **Closest foundation:** <LANComponent / token> — <why it falls short>
- **Proposed contribution:** <new component | new prop | new variant | new --lan-* token>
- **Sketch:**
  ```tsx
  // API or token sketch the contribution would add, e.g.
  <LANStat label="MRR" value="$12k" trend="up" />
  // or: --lan-card-hover-shadow: var(--lan-shadow-md);
  ```
- **Workaround used now:** <how the design ships in the meantime with existing foundations>
- **Priority:** blocks-design | nice-to-have
```

Guidance:
- Prefer proposing a **token or prop** over a whole new component when that closes the gap —
  it's a smaller, more mergeable contribution and keeps the fleet consistent.
- Keep each gap specific and testable. "Cards need more polish" is not a gap; "cards need a
  hover-elevation token (`--lan-card-hover-shadow`) — none exists" is.
- If there are no gaps, still create `lan-ui-gaps.md` with a single line: "No gaps — the
  design is fully expressible on the current foundations."
