# Mocktail

Turn a brand into a product design — sitemap, real-component mockups, interaction
states, and per-page polish.

## What it does

Mocktail picks up where [brandy](../brand-design) leaves off. Brandy decides what the
brand *is* (identity, personality, design system); mocktail decides what the product
*looks and behaves like* — page by page, on **real LAN-UI components** in a live
Storybook studio.

## Commands

### `/mocktail:bootstrap`

**Flow:**
1. **Load brand** — reads a brandy `brand/` export (tokens, brand guide, logo). No
   export? It offers `/brandy:bootstrap`, or falls back to a short essentials interview.
2. **Boot the studio** — live Storybook (web + mobile) themed by the brand via `--lan-*`
   tokens, WCAG-AA gated.
3. **Structure** — co-create the sitemap and key user flows (2–3 candidate structures,
   riff, converge). Signed off before any page work.
4. **Pages** — each page composed from real LAN-UI components, with every component's
   interaction states defined: hover, focus, loading, empty, error, disabled.
5. **Drill-down polish** — pick any page and iterate until it's perfect.
6. **Finish** — writes the `design/` deliverable and, opt-in, scaffolds the real project
   with LAN-UI wired in plus web + mobile preview proofs.

**Output:**
```
design/
├── sitemap.md              # page inventory, nav model, user flows, priority order
├── pages/
│   └── <page>.md           # per-page: purpose, layout, components, interaction states
└── README.md
```

Plus, if you opt into the scaffold: LAN-UI wired into your project (theme + generated
components) and preview PNGs under `docs/design-system/preview/`.

## Requirements

- **Node.js**, **git**, **npm** — the studio auto-provisions the vendored **lan-ui**
  submodule on first use (`scripts/bootstrap.mjs` runs `git submodule update --init
  --recursive` and `npm ci` in `vendor/lan-ui` if missing). The machine needs git access
  to the `lan-ui` repo; the first run downloads hundreds of MB and is slow, cached
  afterward.

## Installation

```bash
claude plugin install skills-marketplace@mocktail
```

Or test locally:
```bash
claude --plugin-dir /path/to/mocktail
```
