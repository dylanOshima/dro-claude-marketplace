---
name: bootstrap
description: This skill should be used when the user asks to "create a brand", "bootstrap a brand", "define a design system", "build a visual identity", "start brand design", "brandy bootstrap", or invokes /brandy:bootstrap. Orchestrates the full brand creation workflow — from understanding to strategy to visual identity to design system export.
---

# Brandy Bootstrap

Create a complete brand identity and design system through an interactive workflow built
on the **double-diamond** design-thinking model: deliberately *diverge* to explore, then
*converge* to decide — twice. The first diamond shapes the **brand**; the second shapes
the **design**.

## Overview

```
   Diamond 1 · BRAND              Diamond 2 · DESIGN
  ◇ Discover → Define ◇   →      ◇ Develop → Deliver ◇
   (clarifier) (strategist)      (creative-dir,      (architect,
                                  designer)           integrator)
```

Six specialized agents run across four phases. Each **diamond closes with an explicit
user sign-off gate** — do not cross into the next diamond until the user confirms. A
browser-based visual companion hosts the divergent comparisons and convergent
mix-and-match selection.

## Checklist

Complete these phases in order. Each diamond closes with an explicit user sign-off gate.

1. **Detect context** — existing codebase vs greenfield (carry the result to finishing)
2. **Start preview server** — launch the visual companion
3. **Diamond 1 · Discover (diverge)** — run clarifier to explore the problem & brand space widely
4. **Diamond 1 · Define (converge)** — run strategist; co-create candidate identities → one approved strategy → **gate**
5. **Diamond 2 · Develop (diverge/converge)** — run creative-director (visual directions) then designer (mockups) via the co-create loop
6. **Diamond 2 · Deliver (converge)** — run architect (systematize tokens) then integrator (finish) → **gate**
7. **Stop preview server** — clean up

## Co-Create Divergence Loop

Every divergent moment — Discover exploration, visual directions, and mockup treatments —
uses this same loop. **There is no fixed option count and no capped number of rounds.**

1. **Seed** — generate 2–3 *meaningfully distinct* options and show them side-by-side in
   the browser (use `.gallery`).
2. **Riff** — the user reacts ("more like B", "bolder", "combine A + C"). Generate variants
   and expand promising threads on demand. Keep going as long as the user wants to explore.
3. **Signal** — continue until the user signals they are ready to converge.
4. **Converge** — the user picks a primary option and may **mix-and-match** — graft
   elements from other options (palette from one, typography from another). Synthesize the
   selections into one artifact. Use `data-group` chips so grafting is a single click per
   dimension.
5. **Gate** — present the synthesized result and confirm before the phase closes.

## Process

### Step 1: Detect Context

Check if the user provided a path to an existing codebase or project directory.

If a codebase exists, run the analysis script:
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/analyze-codebase.sh <project-dir>
```

This detects: CSS variables, Tailwind config, design token files, UI frameworks (MUI,
Chakra, etc.), component directories, brand assets (logos, icons, fonts), and iOS xcassets.

**Record whether this is an existing-codebase run or a greenfield run** — the Deliver
phase (Step 6) uses it to choose how to finish. Pass the analysis results to the clarifier
as context. If no codebase exists, proceed with a blank slate (greenfield).

### Step 2: Start Preview Server

Launch the visual companion:
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/start-server.sh --project-dir <project-dir>
```

Save `screen_dir` and `state_dir` from the JSON response. Tell the user to open the URL in
their browser.

**Server management:**
- Before each write, verify `$STATE_DIR/server-info` exists. If missing, restart.
- Use semantic filenames: `discover.html`, `directions.html`, `mockups.html`
- Never reuse filenames — use versioning like `directions-v2.html` as the co-create loop adds rounds
- After writing HTML, tell the user what's on screen and remind them of the URL
- Read `$STATE_DIR/events` after each user response to capture browser interactions
- Begin every fragment with a phase marker (see Visual Companion Reference) so the header stepper stays in sync

### Step 3: Diamond 1 · Discover (diverge)

Dispatch the `brandy-clarifier` agent with:
- The user's initial input
- Any codebase analysis results
- Mode: `bootstrap`

Discover is a **divergent** phase: the clarifier explores the problem and brand space
widely — the user and their job-to-be-done, the emotional territory, competitors and
adjacent brands, and what the brand could stand for — rather than only extracting facts.
It produces a rich problem framing (including explored territory and open tensions) to
hand to Define. Screens carry `data-phase="discover" data-mode="diverge"`.

### Step 4: Diamond 1 · Define (converge)

Dispatch the `brandy-strategist` agent with the Discover framing.

Define is **convergent** and runs the **Co-Create Divergence Loop**: seed 2–3 distinct
candidate identities/positionings, riff and expand on demand, then converge (pick +
mix-and-match) into one brand strategy covering positioning, personality, archetype, tone,
messaging pillars, and story. Screens carry `data-phase="define"`.

**Gate (end of Diamond 1):** Present the synthesized brand strategy and ask:
"Does this brand identity feel right to lock in before we move to visual design?"
Do not proceed to Diamond 2 until the user confirms.

### Step 5: Diamond 2 · Develop (diverge/converge)

**Two-surface model:** Diamond 1 (Discover/Define) runs on brandy's WebSocket HTML preview
(brand strategy, identity galleries, mix-and-match chips). **Diamond 2 (Develop) runs on the
LAN-UI Storybook studio** — prototypes are *real LAN-UI components* styled by the brand.

**Bootstrap the studio** at the start of Develop:
```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs
```
Parse the JSON `{ origin, storybookPid, studioUrl }`; tell the user to open `studioUrl`; keep
`storybookPid` for teardown. Let `PUB=${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public`. You
drive the studio by writing files (there are no user controls): `$PUB/theme.css` (the
`:root { --lan-* }` block, live-injected into every previewed screen), `$PUB/panel.html` (the
studio's left column — yours to narrate), and `vendor/lan-ui/studio/generated/*` (components,
logo, and `gds-project.stories.tsx`, hot-reloaded).

**Visual directions — `brandy-creative-director`.** Runs the Co-Create Divergence Loop to
explore visual identity on real components: seed distinct directions as `--lan-*` blocks
(write the recommended one to `$PUB/theme.css`, lay them out in `$PUB/panel.html`),
riff/expand with no cap, then converge via **mix-and-match** expressed as `theme.css` edits.
Every shipped token pair passes WCAG-AA via `lib/tokens.mjs` (`references/aa-contrast.md`,
`references/token-map.md`).

**Mockups — `brandy-designer`.** Composes personality-fit LAN-UI components + logo into
`studio/generated/` and rewrites `gds-project.stories.tsx` (keep `title: "Examples/GDS
Project"`; logo in the `LANPage` `nav`), again via the Co-Create Loop. Storybook hot-reloads;
suggest the user switch layouts (Web + Mobile / screens). Logs foundation gaps to
`lan-ui-gaps.md` (`references/gap-spec-template.md`, `references/component-composition.md`,
`references/logo-guidance.md`).

### Step 6: Diamond 2 · Deliver (converge)

**Systematize — `brandy-architect`.** Converts the converged design into a scalable token
and component system. Show token previews in the browser (color grid, spacing scale, type
scale). Screens carry `data-phase="deliver"`.

**Finish — `brandy-integrator`.** Produces the final deliverables, branching on the
context detected in Step 1:

- **Existing codebase (ask per-run):** the integrator asks the user which finish they want —
  **(A) patch the codebase directly** (merge tokens into the detected Tailwind/theme/CSS-var
  files, map tokens to existing component names where possible, write `MIGRATION.md`), or
  **(B) generate output + a migration guide** (`brand/` in formats matching the stack, plus
  `INTEGRATION.md`, without touching existing files).
- **Greenfield:** write the `brand/` directory as the standalone source of truth.

The `brand/` export is the **primary, canonical deliverable**. After it, the integrator
offers an **opt-in** step to also wire LAN-UI into the project (the library the Develop
prototypes used): `scripts/scaffold.mjs` (theme + generated components/logo) then
`scripts/export-proofs.mjs` (web + mobile preview PNGs). If declined, the `brand/` export
stands alone.

Determine the output directory — default is `brand/` at the project root, or a
user-specified path. Show a final summary in the browser.

**Gate (end of Diamond 2):** Confirm the finish approach and output location with the user
before writing files.

### Step 7: Clean Up

Stop the preview server:
```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/stop-server.sh <session-dir>
```

If the LAN-UI studio was started in Develop, stop its Storybook process too (the
`storybookPid` returned by `bootstrap.mjs`): `kill <storybookPid>`.

Present the user with a summary of all files created and next steps.

## LAN-UI Engine

Diamond 2 runs on the vendored LAN-UI engine under this plugin:
- `scripts/bootstrap.mjs` — starts the studio → `{ origin, storybookPid, studioUrl }`
- `scripts/scaffold.mjs` — wires LAN-UI into the target project (opt-in finish)
- `scripts/export-proofs.mjs` — renders web + mobile preview PNGs
- `lib/tokens.mjs` — token/theme helpers + `contrastRatio`/`passesAA` (WCAG-AA gate)
- `vendor/lan-ui/` — the LAN-UI library (git submodule; `git submodule update --init`)
- `skills/bootstrap/references/` — `token-map.md`, `aa-contrast.md`,
  `component-composition.md`, `logo-guidance.md`, `gap-spec-template.md`

## Visual Companion Reference

(Diamond 1 only — Diamond 2 uses the LAN-UI studio described in Step 5.)

The preview server watches `screen_dir` for HTML files and serves the newest one. Write
content fragments (no `<!DOCTYPE>` or `<html>` wrapper) — the server wraps them in the
frame template automatically.

**Phase marker (required at the top of every fragment).** The header stepper lives outside
the fragment, so declare the phase with a hidden marker element and `helper.js` reflects it:
```html
<div data-phase-marker data-phase="develop" data-mode="diverge" hidden></div>
```
- `data-phase`: `discover` | `define` | `develop` | `deliver`
- `data-mode`: `diverge` | `converge` (omit for a neutral state)

**Available CSS classes:** `.options`, `.option`, `.cards`, `.card`, `.gallery`,
`.gallery-item`, `.chip`, `.chip-row`, `.mockup`, `.split`, `.pros-cons`, `.swatches`,
`.swatch`, `.type-specimen`, `.logo-preview`, `.token-grid`, `.token-item`, `.placeholder`,
`.mock-nav`, `.mock-button`, `.mock-input`

**Mix-and-match (`data-group`).** For convergence, make individual elements selectable and
tag each with a `data-group` (e.g. `palette`, `type`, `accent`, `logo`). Selection is
single-choice *within each group*, and groups coexist on one screen, so the user can pick
"palette B + type A". Each element needs `onclick="toggleSelect(this)"`, a `data-choice`,
and a `data-label`. The indicator bar shows the composite ("Palette: B · Type: A").
Legacy whole-option `.options`/`.cards` selection (no `data-group`) still works unchanged.

**User interactions** are recorded to `$STATE_DIR/events` as JSON lines. Read this file
after each user response.

**Waiting screen:** When returning to terminal-only questions, push a waiting screen:
```html
<div style="display:flex;align-items:center;justify-content:center;min-height:60vh">
  <p class="subtitle">Continuing in terminal...</p>
</div>
```

## Key Principles

- **Diverge before you converge** — explore widely, then decide deliberately, in both diamonds
- **Co-create, don't dictate** — seed options, riff with the user, no fixed count
- **Mix-and-match convergence** — the best result often grafts across options
- **Gates matter** — close each diamond with explicit user sign-off
- **Show, don't tell** — use the browser for anything visual
- **Opinionated defaults** — make strong recommendations, let the user override
- **Production-ready output** — deliverables should be directly usable by developers
