# Brandy

Interactive brand creation and design system generation for web and mobile apps.

## What it does

Brandy guides you through creating a complete brand identity and design system through a collaborative, visual workflow. It uses a browser-based preview to show mockups, color palettes, typography specimens, and design directions — letting you click to select preferences and iterate in real time.

## Commands

### `/brandy:bootstrap`

Creates a brand and design system from scratch or by analyzing an existing codebase,
following the **double-diamond** design process — diverge to explore, then converge to
decide, once for the brand and once for the design.

**Flow:**

*Diamond 1 — Brand*
1. **Discover** *(diverge)* — the Clarifier explores your problem and brand space widely
2. **Define** *(converge)* — the Brand Strategist co-creates candidate identities and, with
   your sign-off, converges on one positioning/personality/tone

*Diamond 2 — Design*
3. **Develop** *(diverge → converge)* — the Creative Director explores visual directions and
   the Designer pressure-tests it on 1–2 light specimen surfaces; you converge by
   **mix-and-match** (e.g. one direction's palette with another's typography)
4. **Deliver** *(converge)* — the Design System Architect systematizes tokens/components and
   the System Integrator finishes

Throughout, options are shown side-by-side in the browser and you riff with no fixed count
until you're ready to converge. Each diamond closes with an explicit sign-off gate.

**Finishing** — how deliverables land depends on your project:
- **Existing codebase** *(you choose per-run)*: **(A)** patch your codebase directly (merge
  tokens into Tailwind/theme/CSS-var files + a `MIGRATION.md`), or **(B)** generate
  standalone output plus an `INTEGRATION.md` guide without touching your files.
- **Greenfield**: writes a standalone `brand/` directory as the source of truth.

**Output:**
```
brand/
├── brand-guide.md
├── design-system.md
├── tokens/
│   ├── tokens.json
│   ├── tokens.css
│   ├── _tokens.scss
│   └── tailwind.tokens.js
├── assets/
│   ├── logo-primary.svg
│   ├── logo-mark.svg
│   └── logo-wordmark.svg
└── README.md
```

Ready for page-level design? [mocktail](../mocktail) takes this `brand/` export and
develops the sitemap, real-component mockups, and interaction specs — run
`/mocktail:bootstrap`.

### `/brandy:generate`

Generates specific assets from an existing brandy brand output.

**Supported assets:**
- App icons (iOS xcassets, Android mipmap, web favicons)
- Logo variants (SVG + PNG exports)
- Color palette swatches with accessibility report
- Design tokens (JSON, CSS, SCSS, Tailwind)
- Typography specimen pages
- Text content (taglines, microcopy, tone examples)

## Requirements

- **Node.js** — for the preview server and token-generation scripts
- **librsvg** (`brew install librsvg`) or **Inkscape** — for SVG-to-PNG icon export
- **jq** — for JSON processing in export scripts

## Installation

```bash
claude plugin install skills-marketplace@brandy
```

Or test locally:
```bash
claude --plugin-dir /path/to/brand-design
```
