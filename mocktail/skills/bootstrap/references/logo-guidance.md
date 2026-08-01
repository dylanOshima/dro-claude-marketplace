# Logo guidance

A personalized design system usually needs a mark. Generate an **inline SVG** logo that
lives in the design system (previewed in the project page's nav, shipped to the project's
`src/assets/logo/`).

## Rules

- **Themeable.** Color the mark with `fill="var(--lan-accent)"` or `currentColor` (which
  inherits `--lan-text`), never a hard-coded hex. Then it recolors live as tokens change in
  the studio, and matches the design system in the scaffolded app.
- **Self-contained.** One small file. A `viewBox` (e.g. `0 0 120 32` for a lockup, `0 0 32 32`
  for a mark). No external fonts, no raster, no `<image>`.
- **No web fonts in the SVG.** If the wordmark needs type, either use a generic system stack
  in a `<text>` element (acceptable for preview) or convert the letters to `<path>` outlines
  for a stable lockup.
- **Three variants:**
  - `logo-full.svg` — mark + wordmark lockup (nav / hero).
  - `logo-mark.svg` — just the symbol (favicons, tight spaces), square viewBox.
  - `logo-mono.svg` — single-color version using `currentColor` (footers, watermarks, print).
- **Geometry over cleverness.** Simple, legible shapes that read at 20px. Tie the form to
  the personality captured in the interview (e.g. a sharp geometric mark for a "modern/tech"
  brand, a softer rounded mark for "warm/editorial").

## Preview + delivery

- During the studio phase, drop `logo-full.svg` into the generated project story's nav (the
  `LANPage` `nav` slot) so it previews live and recolors with the accent.
- On scaffold, the three variants are copied to the target's `src/assets/logo/` and
  referenced from `design-system.md`.
