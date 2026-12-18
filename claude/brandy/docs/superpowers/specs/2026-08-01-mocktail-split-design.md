# Brandy / Mocktail Split: Unmerge the LAN-UI Engine into a Mockup Plugin

**Date:** 2026-08-01
**Status:** Approved design, pending implementation plan
**Reverses (in part):** `brand-design/docs/superpowers/specs/2026-07-31-brandy-lanui-merge-design.md`

## Problem

The 2026-07-31 merge folded the gen-design-system LAN-UI engine into brandy, making
brandy's Diamond 2 run on the LAN-UI Storybook studio. That conflated two different
purposes:

- **Brand development** — deciding the brand, the design system, and the personality of an
  app: design thinking that diverges on ideas and converges to a single identity.
- **Product design** — taking that brand and actually developing mockups: the sitemap, the
  interactions of each component, and per-page drill-down until each page is perfect.

The merge made brandy heavyweight (git submodule + Storybook `npm ci` for anyone who only
wants branding) and left no home for the mockup workflow as its own discipline.

## Goal

Split back into two plugins with one clean interface between them:

- **brandy** (`brand-design/`) reverts to its lightweight single-surface flow (WebSocket
  HTML preview) and owns brand → design-system.
- **mocktail** (`mocktail/`, new) absorbs the LAN-UI engine and owns brand →
  sitemap → real-component mockups → interaction specs → per-page polish → optional
  project scaffold.
- The contract between them is brandy's portable `brand/` export directory. Either plugin
  runs standalone.

## Decisions (locked)

- **Two plugins** (Option A): `mocktail/` is a new top-level local plugin in this
  marketplace; the entire LAN-UI engine moves there. No shared code between the plugins.
- **Brandy Develop = directions + light specimens:** creative-director explores visual
  directions; the designer step is *reframed* (not restored verbatim) to produce 1–2 light
  HTML specimens that pressure-test the chosen direction before tokenizing — explicitly
  not product mockups.
- **Mocktail surface = LAN-UI studio:** mockups are real LAN-UI components in the
  Storybook studio, themed from the brand tokens; the skill can end by scaffolding the
  actual project.
- **Handoff = brandy export, with fallback:** mocktail's canonical input is the `brand/`
  export (tokens, brand-guide.md, design-system.md, logo). If absent, it offers
  `/brandy:bootstrap` or falls back to a short essentials interview — it never hard-fails.
- **Mocktail flow = sitemap → pages → polish**, mirroring brandy's co-create loop and
  gates so the two skills feel like one family.
- **Naming:** plugin `mocktail` (keeping the drink-pun theme with brandy); entry skill
  `/mocktail:bootstrap` (symmetric with `/brandy:bootstrap`); two new agents,
  `mocktail-information-architect` and `mocktail-interaction-designer`.
- **Contracts NOT to rename** (vendored-engine internals): `@dylan/lan-ui`, `--lan-*`
  tokens, `title: "Examples/GDS Project"`, `gds-project.stories.tsx`.

## Design

### 1. Structural changes (repo + marketplace)

Create `mocktail/` with `.claude-plugin/plugin.json` (name: `mocktail`). Move the engine
out of `brand-design/`; scripts resolve paths script-relative (`import.meta.url`), so the
relative layout must be preserved and no path rewrites are needed inside the engine.

| From (`brand-design/`) | To (`mocktail/`) |
|---|---|
| `vendor/lan-ui` (submodule) | `vendor/lan-ui` |
| `lib/{tokens,detect,pack-lan-ui}.mjs` | `lib/` |
| `scripts/{bootstrap,scaffold,export-proofs}.mjs` | `scripts/` |
| `assets/{studio.html,seed/gds-project.stories.tsx}` | `assets/` |
| `test/{detect,tokens,scaffold,studio.smoke}.test.mjs` | `test/` |
| `skills/bootstrap/references/{token-map,aa-contrast,component-composition,logo-guidance,gap-spec-template}.md` | `skills/bootstrap/references/` |

- **Submodule move:** `git mv brand-design/vendor/lan-ui mocktail/vendor/lan-ui`; rewrite
  the `.gitmodules` stanza — including renaming the stale section
  `submodule."gen-design-system/vendor/lan-ui"` to `submodule."mocktail/vendor/lan-ui"` —
  then `git submodule sync` and verify `git submodule status` resolves at the new path.
- **Cosmetic renames:** user-facing "brandy" strings inside the engine (e.g. the studio
  panel heading written by `bootstrap.mjs`) become "mocktail". Internal contracts listed
  above are untouched.
- **Brandy keeps** its original preview stack: `scripts/{server.cjs,start-server.sh,stop-server.sh,frame-template.html,helper.js,helper.test.cjs,analyze-codebase.sh,generate-tokens.sh,export-icons.sh,fixtures/}`, its six agents, and `skills/{bootstrap,generate}`.
- **Marketplace/README:** add a `mocktail` entry to `.claude-plugin/marketplace.json`;
  update brandy's entry to drop LAN-UI-prototyping language; update the root `README.md`
  table; write `mocktail/README.md` (engine requirements: Node, submodule init, Storybook
  deps); trim `brand-design/README.md` back to the brand workflow.

### 2. Brandy revert (single surface, trimmed designer)

`brand-design/skills/bootstrap/SKILL.md` returns to one preview surface — the WebSocket
HTML companion — across all four phases. The double-diamond structure, co-create loop,
mix-and-match chips, and diamond gates are unchanged.

- **Develop (diverge/converge):**
  - `brandy-creative-director` explores visual directions as HTML galleries in the
    preview (pre-merge behavior): seed 2–3 directions, riff without cap, converge via
    mix-and-match chips.
  - `brandy-designer` is reframed: produce **1–2 light specimens** (e.g. a landing hero
    plus one content/form surface) as HTML in the preview, purely to pressure-test the
    chosen direction on realistic surfaces before tokenizing. State explicitly in the
    agent + SKILL text that product mockups, sitemaps, and interaction design belong to
    `/mocktail`.
- **Deliver (converge):**
  - `brandy-design-system-architect` systematizes into brandy's portable tokens
    (`tokens.json` → CSS/SCSS/Tailwind via `generate-tokens.sh`); all `--lan-*` mapping
    language is removed.
  - `brandy-design-system-integrator` keeps the finishing branch (existing codebase →
    ask patch vs generate+guide; greenfield → standalone `brand/`) and **loses** the
    opt-in LAN-UI scaffold + proofs step and the studio teardown. It closes with a
    handoff pointer: "Want real-component mockups, a sitemap, and interaction design?
    Run `/mocktail:bootstrap`."
- **SKILL.md cleanup:** remove the "LAN-UI Engine" section, the two-surface model text,
  the studio bootstrap in Step 5, and the Storybook teardown in Step 7.
- **AA contrast:** brandy keeps WCAG-AA as stated guidance for the creative-director
  (no programmatic gate); the programmatic check (`lib/tokens.mjs`
  `contrastRatio`/`passesAA`) now lives in mocktail.
- `clarifier`, `brand-strategist`, and `/brandy:generate` are unchanged.

### 3. Mocktail plugin

One entry skill — `mocktail/skills/bootstrap/SKILL.md`, invoked as `/mocktail:bootstrap`
(triggers: "create mockups", "design the pages", "make a sitemap", "design interactions",
"drill into a page", "turn my brand into screens") — orchestrating two new agents.

Flow (checklist; each numbered phase is a todo):

1. **Load brand context.** Look for a `brand/` export in the project (tokens,
   `brand-guide.md`, `design-system.md`, logo assets). If missing, offer to run
   `/brandy:bootstrap` first, or fall back to a short essentials interview (product &
   audience, personality adjectives, colors/fonts, key surfaces). Never hard-fail.
2. **Boot the studio.** `node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs` →
   `{origin, storybookPid, studioUrl}`; keep `storybookPid` for teardown; tell the user to
   open `studioUrl`. Translate brand tokens to the `--lan-*` block in
   `studio-public/theme.css` via `references/token-map.md`; every shipped pair passes
   WCAG-AA via `lib/tokens.mjs` (`references/aa-contrast.md`). Narrate in
   `studio-public/panel.html`.
3. **Structure (diverge/converge → gate).** `mocktail-information-architect` runs the
   co-create loop on the **sitemap and key user flows**: seed 2–3 meaningfully distinct
   structures, riff on demand, converge to one. Rendered as an HTML map/flow diagram in
   the studio panel. **Gate:** the user signs off on the sitemap before any page work.
4. **Pages.** `mocktail-interaction-designer` develops each page in priority order:
   compose LAN-UI components into `vendor/lan-ui/studio/generated/` and the per-page
   stories (`gds-project.stories.tsx` keeps `title: "Examples/GDS Project"`), and define
   **interaction states** per component — hover, focus, loading, empty, error, disabled —
   in a written interaction spec. Foundation gaps go to the project's `lan-ui-gaps.md`
   per `references/gap-spec-template.md`; composition per
   `references/component-composition.md`, logo per `references/logo-guidance.md`.
5. **Drill-down polish.** Open-ended loop: the user picks any page, iterate until it's
   perfect; suggest switching studio layouts (Web + Mobile / screens / single) to check
   form factors. No fixed round count.
6. **Finish.** Write the `design/` deliverable (default `design/` at project root):
   `sitemap.md`, per-page specs, interaction specs. Then offer the **opt-in** scaffold:
   `scripts/scaffold.mjs` (LAN-UI wired in, theme + generated components copied) and
   `scripts/export-proofs.mjs` (web + mobile PNGs). Tear down Storybook
   (`kill <storybookPid>`).

**Agents:**
- `mocktail/agents/information-architect.md` — sitemap + user-flow exploration and
  convergence; thinks in jobs-to-be-done, page inventories, navigation models.
- `mocktail/agents/interaction-designer.md` — per-page composition on LAN-UI, interaction
  states, polish loop; absorbs the old gen-design-system "drive the design" guidance
  (component composition, gap logging) recast per-page.

### 4. Handoff contract

Brandy's `brand/` export directory is the sole interface — mocktail reads it and never
reaches into brandy's internals or vice versa. Brandy's integrator ends by suggesting
`/mocktail`; mocktail begins by looking for brandy's output. Either plugin runs standalone
(brandy needs no mocktail; mocktail falls back to its interview).

### 5. Tests / verification

- **Baseline first:** run `node brand-design/test/{detect,tokens,scaffold}.test.mjs` in
  place and record results before moving anything.
- Move the four engine tests to `mocktail/test/`; fix relative imports if any resolve
  outside the preserved layout; re-run — results must match baseline. `studio.smoke.mjs`
  requires `npm ci` in `vendor/lan-ui` + a running Storybook; if it can't run, report it
  as environment-blocked explicitly rather than claiming a pass.
- Brandy's `scripts/helper.test.cjs` and `scripts/fixtures/check-fixture.cjs` still pass.
- `git submodule status` resolves `mocktail/vendor/lan-ui`; `.gitmodules` has no
  `gen-design-system` remnants.
- `.claude-plugin/marketplace.json` parses and lists both plugins; root `README.md` table
  matches.
- Post-implementation: update the auto-memory note `brandy-plugin-architecture.md` (it
  describes the merged layout) and save a vault note for the split.

## Files touched (summary)

- **Create:** `mocktail/.claude-plugin/plugin.json`, `mocktail/skills/bootstrap/SKILL.md`,
  `mocktail/agents/{information-architect,interaction-designer}.md`, `mocktail/README.md`
- **Move:** engine (`lib/`, 3 scripts, `assets/`, 4 tests, 5 references, `vendor/lan-ui`)
  from `brand-design/` to `mocktail/`
- **Edit:** `brand-design/skills/bootstrap/SKILL.md`;
  `brand-design/agents/{creative-director,designer,design-system-architect,design-system-integrator}.md`;
  `brand-design/README.md`; `mocktail/scripts/bootstrap.mjs` (panel rename);
  `.gitmodules`; `.claude-plugin/marketplace.json`; root `README.md`

## Out of scope

- No change to the LAN-UI library itself (submodule stays pinned as-is).
- No change to Diamond-1 agents (`clarifier`, `brand-strategist`) or `/brandy:generate`.
- No change to the `--lan-*` token contract, `@dylan/lan-ui` package name, story titles,
  or the engine scripts' behavior (move + cosmetic rename only).
- No new mockup capabilities beyond the flow above (no multi-brand support, no design
  handoff to external tools).

## Success criteria

- Two plugins in `marketplace.json` (`brandy`, `mocktail`); root README lists both.
- `git submodule status` resolves `mocktail/vendor/lan-ui`; no `gen-design-system`
  remnants in `.gitmodules`.
- Brandy's bootstrap flow runs entirely on the WebSocket HTML preview; its designer step
  produces light specimens only; Deliver has no scaffold/proofs and points to mocktail.
- `/mocktail:bootstrap` loads a `brand/` export (or falls back gracefully), gates on a
  signed-off sitemap, produces per-page mockups with interaction specs, supports the
  drill-down loop, and offers the opt-in scaffold + proofs.
- Engine tests pass from `mocktail/test/` (or are explicitly environment-blocked);
  brandy's helper/fixture checks pass.
