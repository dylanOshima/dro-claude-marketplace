# Brandy × gen-design-system Merge: LAN-UI Prototyping in the Double-Diamond Flow

**Date:** 2026-07-31
**Status:** Approved design, pending implementation plan
**Builds on:** `2026-07-31-brandy-double-diamond-design.md` (the double-diamond flow this merge extends)

## Problem

Two plugins overlap. **brandy** (`brand-design/`) owns the brand workflow — the
double-diamond flow, brand strategy, a WebSocket HTML preview, and portable token/logo
export. **gen-design-system** owns a tested Node engine that drives a live **LAN-UI
Storybook studio** (real components, web + mobile) via `--lan-*` token overrides, scaffolds
the target project with LAN-UI wired in, and exports proofs. Today brandy's Develop-phase
prototypes are hand-written HTML mockups, not real components.

## Goal

Make **brandy the single plugin and the flow**, but have Diamond-2 prototypes run on
**real LAN-UI components** styled by the brand — by absorbing gen-design-system's engine
into brandy. Keep brandy's portable `brand/` export as the canonical deliverable; make the
LAN-UI project scaffold an opt-in final step.

## Decisions (locked)

- **Architecture:** absorb gen-design-system's engine into `brand-design/`; retire
  gen-design-system as a separate marketplace plugin. Brandy is the only plugin.
- **Preview surfaces (two, by diamond):** Diamond 1 (Discover/Define) uses brandy's
  WebSocket HTML preview; Diamond 2 (Develop) uses the LAN-UI Storybook studio.
- **Finishing:** brandy's `brand/` export (tokens, guide, logo) stays the primary
  deliverable and keeps the patch/generate/greenfield branch from the prior spec. The
  LAN-UI project scaffold + proof export is an **opt-in** step the user can decline.
- **Mix-and-match:** Diamond-1 brand-identity convergence keeps the chip UI. Diamond-2
  visual mix-and-match is expressed as live `theme.css` edits in the studio (chat-driven).
- **gen-design-system plugin is deleted** (no deprecated alias). Its SKILL content is
  absorbed into brandy's flow and agents.

## Design

### 1. Structural consolidation

Move gen-design-system's engine under `brand-design/`. Scripts resolve paths via
`import.meta.url` (script-relative: `ROOT = dirname(dirname(script))`), so **no path
rewrites are needed** as long as the relative layout is preserved — only the submodule
relocation and cosmetic string renames.

| From | To |
|---|---|
| `gen-design-system/lib/{detect,tokens,pack-lan-ui}.mjs` | `brand-design/lib/` |
| `gen-design-system/scripts/{bootstrap,scaffold,export-proofs}.mjs` | `brand-design/scripts/` |
| `gen-design-system/assets/{studio.html,seed/…}` | `brand-design/assets/` |
| `gen-design-system/test/*.mjs` | `brand-design/test/` |
| `gen-design-system/skills/gen-design-system/references/*` | `brand-design/skills/bootstrap/references/` |
| `gen-design-system/vendor/lan-ui` (submodule) | `brand-design/vendor/lan-ui` |
| `gen-design-system/README.md` | folded into `brand-design/README.md`, then deleted |

- **Submodule move:** `git mv gen-design-system/vendor/lan-ui brand-design/vendor/lan-ui`,
  rewrite the `.gitmodules` stanza `path` from `gen-design-system/vendor/lan-ui` to
  `brand-design/vendor/lan-ui`, and `git submodule sync` so `.git/config`/`.git/modules`
  track the new path. Verify `git submodule status` resolves afterward.
- **Cosmetic renames:** replace user-facing `gen-design-system` strings (e.g. the studio
  panel `<h1>gen-design-system</h1>` in `bootstrap.mjs`, README/plugin copy) with `brandy`.
  Do **not** rename internal identifiers that the vendored lan-ui depends on (e.g. the
  `@dylan/lan-ui` package name, `title: "Examples/GDS Project"`, `gds-project.stories.tsx`,
  `--lan-*` tokens) — those are contracts with the vendored engine.
- **Retire the plugin:** delete `gen-design-system/` and remove its `plugins[]` entry from
  `.claude-plugin/marketplace.json`. Update brandy's marketplace description to mention
  LAN-UI prototyping.

### 2. Flow — two surfaces by diamond

The double-diamond (Discover → Define → Develop → Deliver, gates closing each diamond) is
unchanged from the prior spec. What changes is the Develop and Deliver surfaces.

**Diamond 1 · Discover / Define — unchanged.** brandy's WebSocket preview + co-create loop
+ chip mix-and-match, producing an approved brand strategy and visual-identity intent
(palette/type/personality signals) to carry into Develop.

**Diamond 2 · Develop — LAN-UI studio.**
- **Bootstrap the studio** at the start of Develop:
  `node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs` → `{ origin, storybookPid, studioUrl }`.
  Tell the user to open `studioUrl`. `PUB=${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public`.
- **creative-director (visual directions):** run the co-create loop, but options are
  rendered on **real LAN-UI components**. Seed 2–3 directions as `--lan-*` blocks; write the
  recommended one to `$PUB/theme.css` (live-injected into every previewed screen) and lay
  the set out in `$PUB/panel.html`. Riff/expand with no cap. Converge by editing `theme.css`
  to the synthesized choice (mix-and-match = "B's palette + A's fonts" → theme.css edits).
  Every shipped token pair must pass WCAG-AA via `lib/tokens.mjs` `contrastRatio`/`passesAA`
  (`references/aa-contrast.md`, `references/token-map.md`).
- **designer (mockups):** author personality-fit components (importing `@dylan/lan-ui`) and
  the logo into `vendor/lan-ui/studio/generated/`, and rewrite
  `studio/generated/gds-project.stories.tsx` to compose them (keep `title: "Examples/GDS
  Project"`; logo in the `LANPage` `nav`). Storybook hot-reloads. Keep `$PUB/panel.html`
  current. Log foundation gaps to the project's `lan-ui-gaps.md`
  (`references/gap-spec-template.md`, `references/component-composition.md`,
  `references/logo-guidance.md`).
- Screens/markers: Develop still logically carries `data-phase="develop"`, but the live
  surface is the studio; the brandy phase-stepper applies only to Diamond-1 HTML screens.

**Diamond 2 · Deliver — brandy export primary, scaffold optional.**
- **architect (systematize):** the final `$PUB/theme.css` `--lan-*` block is the design
  system's theme. Map it to brandy's portable tokens (`tokens.json` → CSS/SCSS/Tailwind via
  `generate-tokens.sh`) using `references/token-map.md`, plus component specs.
- **integrator (finish):** PRIMARY — write the `brand/` export (brand-guide.md,
  design-system.md, tokens/, logo assets) and apply the finishing branch from the prior spec
  (existing codebase → ask patch vs generate+guide; greenfield → standalone `brand/`).
  OPTIONAL (ask, opt-in) — wire LAN-UI into the project and export proofs:
  ```bash
  node ${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.mjs --target "$PWD" \
    --theme "$PUB/theme.css" --generated "…/studio/generated"
  node ${CLAUDE_PLUGIN_ROOT}/scripts/export-proofs.mjs --target "$PWD" --origin "<origin>"
  ```
  If declined, the `brand/` export is the sole output. Also write `design-system.md` and
  `lan-ui-gaps.md` into `studio/generated/` before scaffolding (scaffold copies them).
- **Studio teardown:** stop the Storybook process (`storybookPid`) at cleanup, alongside the
  existing WebSocket preview stop.

### 3. Agent changes

- **creative-director.md** — Develop via the studio: theme.css/panel.html direction
  exploration on real components; AA gate; mix-and-match as theme.css edits. Absorb
  gen-design-system Phase 3 (propose directions) + token-map/aa-contrast guidance.
- **designer.md** — compose LAN-UI components + logo into studio stories; gap logging.
  Absorb gen-design-system Phase 4 (drive design) + component-composition/logo-guidance.
- **design-system-architect.md** — add `--lan-*` ↔ brandy-token mapping (Deliver).
- **design-system-integrator.md** — keep primary `brand/` export + prior finishing branch;
  add the optional scaffold + proofs step (with opt-in prompt) and studio teardown.
- **clarifier.md, brand-strategist.md** — unchanged (Diamond 1).

### 4. SKILL + docs

- **skills/bootstrap/SKILL.md** — document the two-surface model; add studio bootstrap at
  Develop and the optional scaffold/proofs at Deliver; reference `references/` and
  `lib/tokens.mjs`; add studio teardown to cleanup.
- **Delete** `skills/gen-design-system/SKILL.md` (content absorbed); the `/brandy:bootstrap`
  entry is the single door. The `/brandy:generate` skill is unchanged.
- **brand-design/README.md** — describe LAN-UI prototyping + optional scaffold; note Node +
  the vendored lan-ui requirement.
- **Root README.md + marketplace.json** — remove gen-design-system; update brandy entry.

### 5. Tests / verification

- Move `gen-design-system/test/*.mjs` → `brand-design/test/`; fix relative imports so they
  resolve `../lib/*` and `../scripts/*` from the new location.
- Keep brandy's `scripts/helper.test.cjs` and `scripts/fixtures/check-fixture.cjs`.
- Establish a **baseline** before moving: run the gen-design-system tests in place; record
  which pass. `studio.smoke.mjs` may require the vendored lan-ui's npm deps (Storybook) —
  if it can't run in this environment, say so explicitly rather than claiming a pass.
- After the move, re-run the same suite from the new location; results must match baseline.

## Files touched (summary)

- Move: `lib/`, `scripts/*.mjs`, `assets/`, `test/`, `references/`, `vendor/lan-ui` into `brand-design/`
- Edit: `brand-design/skills/bootstrap/SKILL.md`; `agents/{creative-director,designer,design-system-architect,design-system-integrator}.md`; `brand-design/README.md`; `scripts/bootstrap.mjs` (panel rename)
- Repo: `.gitmodules`, `.claude-plugin/marketplace.json`, root `README.md`
- Delete: `gen-design-system/` (dir + SKILL + plugin.json)

## Out of scope

- No change to the LAN-UI library itself (vendored submodule stays pinned as-is).
- No change to Diamond-1 agents (clarifier, strategist) or the `/brandy:generate` skill.
- No change to the `--lan-*` token contract, `@dylan/lan-ui` package name, or story titles.
- No new brand-strategy features beyond what the prior double-diamond spec defined.

## Success criteria

- One plugin (`brandy`) in marketplace.json; `gen-design-system` gone; root README updated.
- `git submodule status` resolves `brand-design/vendor/lan-ui` after the move.
- Diamond 2 Develop drives the LAN-UI studio (theme.css + real components), not
  frame-template mockups.
- Deliver produces the `brand/` export (with the patch/generate/greenfield branch intact)
  and offers an opt-in LAN-UI scaffold + proofs.
- Migrated tests pass from `brand-design/test/` (or are explicitly reported as
  environment-blocked), and brandy's helper/fixture checks still pass.
- Studio Storybook process is torn down at cleanup.
