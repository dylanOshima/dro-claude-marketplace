# Accessibility — WCAG AA contrast

Every theme this skill ships must pass WCAG AA. The demo themes in
`vendor/lan-ui/.storybook/themes.css` are all "tuned for AA" — hold generated themes to
the same bar.

## The rule

- **Normal text:** contrast ratio ≥ **4.5:1** against its background.
- **Large text** (≥ 24px, or ≥ 18.66px bold): ≥ **3:1**.

`lib/tokens.mjs` exports `contrastRatio(fg, bg)` and `passesAA(ratio, large?)`. Compute the
three pairs that break most often and show them in the studio panel (`panel.html`).

## Pairs the studio checks

| Pair | Foreground | Background |
|---|---|---|
| Text on background | `--lan-text` | `--lan-bg` |
| Muted on background | `--lan-text-muted` | `--lan-bg` |
| On-accent on accent | `--lan-on-accent` | `--lan-accent` |

`--lan-on-accent` is auto-derived (`deriveAccent`) to whichever of white/near-black wins
contrast against the accent, so that pair usually passes by construction.

## When a pair fails

Never ship a failing pair. Fix at the role level:

- **Text/muted on bg fails** → darken the text role (light themes) or lighten it (dark
  themes) until it clears 4.5:1. For muted, don't go so light it drops below 4.5:1 — pick
  the lightest value that still passes.
- **On-accent fails** → the accent is mid-tone; either deepen the accent so white clears
  4.5:1, or accept the derived near-black on-accent.
- Also sanity-check any **status color on its `-bg`** and **text on `--lan-surface`/
  `--lan-surface-sunken`** if the design leans on them heavily; the same 4.5:1 rule applies.

Confirm the three studio checks read green before exporting.
