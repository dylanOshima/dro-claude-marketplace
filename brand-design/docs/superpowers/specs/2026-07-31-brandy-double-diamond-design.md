# Brandy: Double-Diamond Divergent/Convergent Redesign

**Date:** 2026-07-31
**Status:** Approved design, pending implementation plan

## Problem

The first pass of the Brandy brand-design workflow is **too linear**. Each of the six
agents runs once in sequence and moves on, which leaves little room for ideation. The
creative phases jump to a small fixed set of options and converge immediately. Finishing
always writes a standalone `brand/` directory, even when the user is applying a design
system to a site that already exists.

## Goal

Restructure the workflow around the **double-diamond** design-thinking model
(https://designthinking.ideo.com/process): deliberately *diverge* to explore, then
*converge* to decide, twice — once for the brand and once for the design. Update the
browser template so it can host divergent comparison and mix-and-match convergence.
Make finishing branch on whether a codebase already exists.

## Decisions (locked)

- **Divergence style:** co-create, no fixed count. Seed a few options, riff with the
  user, expand promising threads on demand until they are ready to converge.
- **Convergence:** pick a primary option **plus mix-and-match** — graft elements from
  other options (e.g. palette from B, typography from A) into one synthesized artifact.
- **Finishing:** ask per-run. Detect the existing stack, then ask whether to patch the
  codebase directly or generate output + a migration guide. Greenfield writes `brand/`
  as today.
- **Agent roster:** keep all six agents; re-cast their roles onto the diamonds. No new
  agents.

## Design

### 1. Workflow — two diamonds, four phases

The nine linear SKILL.md steps are reframed into four phases across two diamonds. Each
diamond closes with an explicit user sign-off **gate**.

| Diamond | Phase | Agent(s) | Mode |
|---|---|---|---|
| **1 — Brand** | Discover | clarifier | diverge — explore the problem & brand space widely |
| | Define | strategist | converge — co-create candidate identities → one approved strategy → **gate** |
| **2 — Design** | Develop | creative-director → designer | diverge/converge — visual directions, then mockup treatments |
| | Deliver | architect → integrator | converge — systematize tokens → finish into codebase → **gate** |

Context detection (existing codebase vs greenfield) stays as the pre-step before
Diamond 1, and its result is carried through to the Deliver phase to drive finishing.

### 2. Shared co-create divergence loop

Document one reusable loop in SKILL.md that every divergent phase references (Discover
exploration, visual directions, mockups). Replaces the current per-agent "propose 2–3"
instruction.

1. **Seed** — generate 2–3 *meaningfully distinct* options, shown side-by-side in the browser.
2. **Riff** — user reacts ("more like B", "bolder", "combine A+C"); generate variants /
   expand threads on demand, with no cap on count or rounds.
3. **Signal** — continue until the user signals they are ready to converge.
4. **Converge** — user picks a primary option and optionally grafts elements from others;
   synthesize into one artifact.
5. **Gate** — confirm the synthesized result before the phase closes.

Each divergent agent's `process` section is rewritten to invoke this loop rather than
describing its own one-shot option set.

### 3. Template + helper.js changes (enabling work)

The current template only supports single/multi selection **within one**
`.options`/`.cards` container per screen, which cannot express mix-and-match. Changes:

- **Phase stepper (header).** Replace the static "Brandy / Connected" header with a
  double-diamond progress indicator showing the four phases (Discover · Define · Develop ·
  Deliver) and the current diverge/converge state. Because the agent only writes the
  content **fragment** (inserted at `<!-- CONTENT -->`, inside the main area) and cannot
  touch the header markup, the fragment declares the phase via a hidden marker element the
  agent includes, e.g. `<div data-phase-marker data-phase="develop" data-mode="diverge"
  hidden></div>`. `helper.js` reads that marker on load and updates the header stepper.
  When no marker is present, the stepper stays in a neutral default state.
- **`.gallery`.** A new N-up divergent comparison grid, distinct from `.cards` (which is
  for whole-option picking). Designed to grow as riffing rounds append options.
- **Mix-and-match via `data-group`.** Extend `helper.js` so selection is scoped **per
  group**: elements carry `data-group="palette"`, `data-group="type"`, etc.; single-select
  within each group; multiple groups coexist on one screen. Each pick emits a `choice`
  event (so it is written to `$STATE_DIR/events`), and the indicator bar shows the
  **composite** selection ("Palette: B · Type: A · Accent: C").
- **Selectable sub-element chips.** CSS to make a swatch row / type specimen individually
  selectable inside an option card, so grafting is a visible click that participates in a
  `data-group`.

**Backward compatibility:** existing single-container `.options`/`.cards` selection (no
`data-group`) must keep working unchanged, so screens that don't use groups behave as before.

### 4. Finishing branch (ask-per-run)

Rewrite the integrator's finish step:

1. Reuse `analyze-codebase.sh` output (Tailwind config, CSS vars, token files, frameworks).
2. **If an existing stack is detected**, ask the user:
   - **A) Patch the codebase directly** — merge tokens into `tailwind.config` / theme /
     CSS-var files, map tokens to existing component names where detectable, and write a
     `MIGRATION.md` (old → new mapping). `brand/` remains the source of truth.
   - **B) Generate output + guide** — write standalone `brand/` output in formats matching
     the detected stack, plus an `INTEGRATION.md` step-by-step guide. Never touches
     existing files.
3. **If greenfield**, write the `brand/` directory as today.

The integrator agent gains the branch logic and the two new doc artifacts
(`MIGRATION.md`, `INTEGRATION.md`) depending on the chosen path.

## Files touched

- `skills/bootstrap/SKILL.md` — reframe orchestration into four phases; add the shared
  co-create loop; wire phase/mode into browser writes; add finishing branch to the flow.
- `agents/clarifier.md` — Discover phase: widen exploration (problem + brand space), not
  just fact extraction.
- `agents/brand-strategist.md` — Define phase: co-create candidate identities → converge.
- `agents/creative-director.md` — Develop phase: co-create loop for visual directions;
  mix-and-match convergence.
- `agents/designer.md` — Develop phase: co-create loop for mockup treatments.
- `agents/design-system-architect.md` — Deliver phase framing (systematize).
- `agents/design-system-integrator.md` — Deliver phase: finishing branch (ask-per-run,
  patch vs generate-and-guide vs greenfield).
- `scripts/frame-template.html` — phase stepper, `.gallery`, chip CSS, composite indicator markup.
- `scripts/helper.js` — group-scoped selection + composite indicator; preserve legacy behavior.
- `README.md` — update the flow description to the double-diamond model and finishing modes.

## Out of scope

- No new agents.
- No changes to `generate` skill, token/icon export scripts, or the WebSocket protocol.
- No visual redesign of the mockup CSS beyond what the new components require.

## Success criteria

- SKILL.md drives two diverge→converge diamonds with explicit gates.
- A divergent phase can add options across multiple rounds without a fixed cap.
- A single browser screen can capture a mix-and-match composite selection
  (e.g. palette from one option, typography from another) into `$STATE_DIR/events`.
- Finishing detects an existing stack and offers patch vs generate-and-guide; greenfield
  still produces `brand/`.
- Legacy single-container selection screens continue to work unchanged.
