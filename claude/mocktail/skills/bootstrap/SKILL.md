---
name: bootstrap
description: This skill should be used when the user asks to "create mockups", "design the pages", "make a sitemap", "design interactions", "drill into a page", "turn my brand into screens", "design the app from my brand", or invokes /mocktail:bootstrap. Takes a brand (ideally a brandy brand/ export) and develops the product design — sitemap, real-component mockups on the LAN-UI studio, interaction states, and per-page polish — with an optional project scaffold at the end.
---

# Mocktail Bootstrap

Turn a decided brand into a product design: the **sitemap**, per-page mockups on **real
LAN-UI components**, the **interaction states** of every component, and a drill-down loop
to make each page perfect.

Where **brandy** decides what the brand *is* (identity, personality, design system),
mocktail decides what the product *looks and behaves like*, page by page. Brandy's
portable `brand/` export is mocktail's canonical input.

**You drive the studio; there are no user controls.** You shape the design by writing
files; the studio is a live viewer that reflects them:
- `$PUB/theme.css` — the `:root { --lan-* }` block. Injected into **every** previewed
  screen (web + mobile), live-polled, so edits appear within ~1.5s.
- `$PUB/panel.html` — the studio's entire **left column is yours**: sitemap, current page,
  interaction-state checklist, AA results, what's next.
- `$GEN/…` — generated pages/components/logo and the project-preview story
  (Storybook hot-reloads them).

Where `PUB = ${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public` and
`GEN = ${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated`. The studio's top toolbar
lets the user pick a **layout**: Web + Mobile, Web · single, Web · screens,
Mobile · single, Mobile · screens.

## Checklist

Create a todo per phase and complete them in order:

1. Load brand context
2. Boot the studio
3. Structure — sitemap + user flows (diverge/converge → **gate**)
4. Pages — mockups + interaction states
5. Drill-down polish
6. Finish — `design/` deliverable, opt-in scaffold + proofs, teardown

## Co-Create Divergence Loop

Divergent moments (candidate sitemaps, page treatments) use the same loop as brandy —
**no fixed option count, no capped rounds**:

1. **Seed** — 2–3 *meaningfully distinct* options, shown in the studio.
2. **Riff** — the user reacts ("more like B", "flatter nav", "combine A + C"); expand
   promising threads on demand.
3. **Signal** — continue until the user is ready to converge.
4. **Converge** — pick + graft elements across options; synthesize one artifact.
5. **Gate** — confirm before the phase closes.

## Step 1: Load brand context

Look for a brand export in the project (default `brand/` at the project root):
`brand-guide.md`, `design-system.md`, `tokens/tokens.json`, `assets/logo-*.svg`.

- **Found:** read all of it. The brand is *decided* — mocktail applies it, it does not
  reopen identity questions.
- **Missing:** offer to run `/brandy:bootstrap` first (the recommended path). If the user
  declines, fall back to a short essentials interview — one question at a time, at most
  four rounds: product & audience; personality adjectives; colors/fonts (or "pick for
  me"); the key pages/surfaces. Never hard-fail for lack of a `brand/` directory.

Also ask (if not obvious) what the product *does* — you need its jobs-to-be-done for the
sitemap, not just its look.

## Step 2: Boot the studio

```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs
```

Parse the JSON `{ origin, storybookPid, studioUrl }`; keep `storybookPid` for teardown;
tell the user to open `studioUrl`. If it exits non-zero, surface the error and stop.

Translate the brand tokens into the `--lan-*` block and write `$PUB/theme.css` (mapping:
`references/token-map.md`). **AA gate:** every foreground/background pair must pass
WCAG-AA — verify with `contrastRatio`/`passesAA` from `${CLAUDE_PLUGIN_ROOT}/lib/tokens.mjs`
(`references/aa-contrast.md`); never ship a failing pair. Show the brand summary + AA
readout in `$PUB/panel.html`.

## Step 3: Structure (diverge/converge → gate)

Dispatch the `mocktail-information-architect` agent with the brand context and product
description. It runs the Co-Create Loop on the **sitemap and key user flows**: 2–3
candidate structures rendered as HTML maps in `$PUB/panel.html`, riffed, then converged
into one `sitemap.md` (page inventory with per-page purpose, navigation model, key user
flows, and a page priority order).

**Gate:** present the converged sitemap and ask: "Is this the structure to build on?"
Do not start page work until the user confirms.

## Step 4: Pages

Dispatch the `mocktail-interaction-designer` agent per page, in the sitemap's priority
order. For each page it:
- composes real LAN-UI components (importing `@dylan/lan-ui`) into `$GEN/` and the
  project-preview story `$GEN/gds-project.stories.tsx` (**keep the contract:**
  `title: "Examples/GDS Project"`; logo in the `LANPage` `nav`);
- defines the **interaction states** of every component on the page — hover, focus,
  loading, empty, error, disabled — and records them in the page's interaction spec;
- logs any foundation the library can't express to the project's `lan-ui-gaps.md`
  (`references/gap-spec-template.md`) instead of hacking around the `--lan-*` contract;
- follows `references/component-composition.md` and `references/logo-guidance.md`.

Storybook hot-reloads. Keep `$PUB/panel.html` current: which page is on screen, its
state checklist, what's next.

## Step 5: Drill-down polish

Open-ended loop: the user picks any page; iterate on it until they call it perfect —
layout, spacing, copy, states, motion notes. Suggest switching studio layouts
(Web + Mobile / screens / single) to check every form factor. No fixed round count.
Re-dispatch `mocktail-interaction-designer` for heavy revisions.

## Step 6: Finish

Write the deliverable (default `design/` at the project root, or a user-specified path):

```
design/
├── sitemap.md              # page inventory, nav model, user flows, priority order
├── pages/
│   └── <page>.md           # one per page: purpose, layout, components used,
│                           #   interaction states, copy notes, open questions
└── README.md               # how design/ relates to brand/ and the studio artifacts
```

Then offer the **opt-in** scaffold (ask; if declined, `design/` + the studio artifacts
stand alone):

```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.mjs \
  --target "$PWD" \
  --theme  "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public/theme.css" \
  --generated "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated"
node ${CLAUDE_PLUGIN_ROOT}/scripts/export-proofs.mjs --target "$PWD" --origin "<origin>"
```

Empty dir → minimal Vite + React app; existing Vite/Next → integrated without touching
config. Proofs land in `docs/design-system/preview/`.

**Teardown:** stop the Storybook process: `kill <storybookPid>`.

Close with a summary: what landed, next steps (`npm install && npm run dev` if
scaffolded), and that `lan-ui-gaps.md` is a PR-ready contribution list for LAN-UI.
