# Brandy / Mocktail Split Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Split the LAN-UI mockup engine out of brandy into a new `mocktail` plugin (sitemap → real-component mockups → interaction specs → per-page polish), and revert brandy to its lightweight single-surface brand workflow.

**Architecture:** Straight file/submodule moves (engine scripts resolve paths script-relative, so the internal layout must be preserved verbatim), plus doc/agent authoring. Brandy files revert to their pre-merge state at git ref `ae9db43` and get two targeted edits (designer → light specimens; integrator → mocktail handoff). The only interface between plugins is brandy's `brand/` export directory.

**Tech Stack:** Claude Code plugin structure (plugin.json / SKILL.md / agents), git submodules, Node ESM test scripts.

**Spec:** `brand-design/docs/superpowers/specs/2026-08-01-mocktail-split-design.md`

## Global Constraints

- NEVER rename these vendored-engine contracts: `@dylan/lan-ui`, `--lan-*` tokens, `title: "Examples/GDS Project"`, `gds-project.stories.tsx`.
- Engine scripts (`lib/*.mjs`, `scripts/{bootstrap,scaffold,export-proofs}.mjs`, `assets/*`) are MOVE-ONLY plus the one cosmetic panel rename in Task 3 — no behavior changes.
- The relative layout `lib/` + `scripts/` + `assets/` + `vendor/lan-ui/` under the plugin root must be preserved (scripts compute `ROOT` from `import.meta.url`).
- Pre-merge baseline ref for brandy reverts: `ae9db43`.
- All work happens in a git worktree branch (`mocktail-split`), created via the superpowers:using-git-worktrees skill before Task 1.
- Commit messages end with the standard Co-Authored-By / Claude-Session trailer used in this repo.
- Do NOT run `npm ci` in `vendor/lan-ui` (hundreds of MB); `test/studio.smoke.mjs` is expected to be environment-blocked — report it as such, never as passing.

---

### Task 1: Baseline the engine tests

**Files:** none created/modified — measurement only.

**Interfaces:**
- Produces: a recorded baseline (in the executor's notes / final report) that Task 3 must match after the move.

- [ ] **Step 1: Run the three runnable engine tests in place**

```bash
cd <worktree-root>
node brand-design/test/detect.test.mjs && echo DETECT-OK
node brand-design/test/tokens.test.mjs && echo TOKENS-OK
node brand-design/test/scaffold.test.mjs && echo SCAFFOLD-OK
```

Expected: all three print their OK marker. Record any failure verbatim — a pre-existing failure is the baseline, not a blocker; Task 3 must reproduce the same result.

Note: if these tests import from `vendor/lan-ui` and the submodule is empty in the fresh worktree, first run `git submodule update --init brand-design/vendor/lan-ui` (this only checks out the pinned commit; it does NOT run npm ci).

- [ ] **Step 2: Run brandy's preview-stack tests**

```bash
node brand-design/scripts/helper.test.cjs && echo HELPER-OK
node brand-design/scripts/fixtures/check-fixture.cjs && echo FIXTURE-OK
```

Expected: both OK. These must still pass at the end (Task 9).

---

### Task 2: Scaffold the mocktail plugin and move the submodule

**Files:**
- Create: `mocktail/.claude-plugin/plugin.json`
- Modify: `.gitmodules`
- Move: `brand-design/vendor/lan-ui` → `mocktail/vendor/lan-ui`

**Interfaces:**
- Produces: `mocktail/` plugin root that Tasks 3–6 populate; submodule resolvable at `mocktail/vendor/lan-ui`.

- [ ] **Step 1: Create the plugin manifest**

Write `mocktail/.claude-plugin/plugin.json`:

```json
{
  "name": "mocktail",
  "version": "0.1.0",
  "description": "Turn a brand into a product design — sitemap, real-component mockups on the LAN-UI studio, interaction states, and per-page polish",
  "author": {
    "name": "droshima"
  },
  "keywords": ["mockups", "sitemap", "interaction-design", "prototyping", "lan-ui", "storybook"]
}
```

- [ ] **Step 2: Move the submodule**

```bash
git mv brand-design/vendor/lan-ui mocktail/vendor/lan-ui
```

- [ ] **Step 3: Rewrite the .gitmodules stanza (including the stale section name)**

Current `.gitmodules` contains:

```ini
[submodule "gen-design-system/vendor/lan-ui"]
	path = brand-design/vendor/lan-ui
	url = git@github.com:dylanOshima/lan-ui.git
```

`git mv` will have updated the `path` line. Replace the whole stanza so the section name matches the new path:

```ini
[submodule "mocktail/vendor/lan-ui"]
	path = mocktail/vendor/lan-ui
	url = git@github.com:dylanOshima/lan-ui.git
```

Section renames are not handled by `git mv` — do this by editing the file, then:

```bash
git config -f .gitmodules --list   # verify: submodule.mocktail/vendor/lan-ui.path=mocktail/vendor/lan-ui, no gen-design-system keys
git submodule sync
git submodule status               # must list mocktail/vendor/lan-ui with a commit SHA, no error
```

Note: because the section name changed, git may treat it as a new submodule entry in `.git/config`/`.git/modules`. If `git submodule status` errors, run `git submodule update --init mocktail/vendor/lan-ui` and re-check. The old `.git/modules/gen-design-system` dir (if present) is harmless leftover plumbing — do not delete it.

- [ ] **Step 4: Commit**

```bash
git add .gitmodules mocktail
git commit -m "feat(mocktail): scaffold plugin; relocate lan-ui submodule from brand-design"
```

---

### Task 3: Move the engine (lib, scripts, assets, tests, references) and rename the panel

**Files:**
- Move: `brand-design/lib/{tokens,detect,pack-lan-ui}.mjs` → `mocktail/lib/`
- Move: `brand-design/scripts/{bootstrap,scaffold,export-proofs}.mjs` → `mocktail/scripts/`
- Move: `brand-design/assets/studio.html`, `brand-design/assets/seed/` → `mocktail/assets/`
- Move: `brand-design/test/{detect.test.mjs,tokens.test.mjs,scaffold.test.mjs,studio.smoke.mjs}` → `mocktail/test/`
- Move: `brand-design/skills/bootstrap/references/{token-map,aa-contrast,component-composition,logo-guidance,gap-spec-template}.md` → `mocktail/skills/bootstrap/references/`
- Modify: `mocktail/scripts/bootstrap.mjs` (panel heading rename only)

**Interfaces:**
- Consumes: `mocktail/` root from Task 2.
- Produces: engine importable from `mocktail/lib/tokens.mjs` (`contrastRatio`, `passesAA`, `cssToTheme`); runnable `mocktail/scripts/{bootstrap,scaffold,export-proofs}.mjs`; references at `mocktail/skills/bootstrap/references/` for Task 4's SKILL to cite.

- [ ] **Step 1: Move with git mv (preserving relative layout)**

```bash
mkdir -p mocktail/skills/bootstrap mocktail/scripts
git mv brand-design/lib mocktail/lib
git mv brand-design/scripts/bootstrap.mjs mocktail/scripts/
git mv brand-design/scripts/scaffold.mjs mocktail/scripts/
git mv brand-design/scripts/export-proofs.mjs mocktail/scripts/
git mv brand-design/assets mocktail/assets
git mv brand-design/test mocktail/test
git mv brand-design/skills/bootstrap/references mocktail/skills/bootstrap/references
```

`brand-design/scripts/` retains only the preview stack: `server.cjs`, `start-server.sh`, `stop-server.sh`, `frame-template.html`, `helper.js`, `helper.test.cjs`, `analyze-codebase.sh`, `generate-tokens.sh`, `export-icons.sh`, `fixtures/`. Verify with `ls brand-design/scripts/`.

- [ ] **Step 2: Cosmetic rename in bootstrap.mjs**

In `mocktail/scripts/bootstrap.mjs` the studio panel heading (line ~18) reads `<h1>brandy</h1>`. Change it to `<h1>mocktail</h1>`. Do not touch anything else. After the edit, `grep -n "brandy" mocktail/scripts/bootstrap.mjs` must return nothing.

- [ ] **Step 3: Re-run engine tests from the new location**

```bash
node mocktail/test/detect.test.mjs && echo DETECT-OK
node mocktail/test/tokens.test.mjs && echo TOKENS-OK
node mocktail/test/scaffold.test.mjs && echo SCAFFOLD-OK
```

Expected: identical results to the Task 1 baseline. If an import breaks, fix the relative path only if it reached *outside* the moved layout (e.g. a test importing `../lib/…` still works because `test/` and `lib/` moved together; a path reaching into `brand-design/` must be updated to the mocktail location). Do not restructure.

- [ ] **Step 4: Confirm nothing engine-shaped remains in brand-design**

```bash
ls brand-design           # expect: no lib/, no assets/, no test/, no vendor/
grep -rn "lan-ui\|--lan-\|studio" brand-design/scripts/ && echo UNEXPECTED || echo CLEAN
```

Expected: `CLEAN` (brandy's preview scripts have no LAN-UI references).

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "feat(mocktail): move LAN-UI engine (lib, scripts, assets, tests, references) out of brand-design"
```

---

### Task 4: Write mocktail's bootstrap SKILL

**Files:**
- Create: `mocktail/skills/bootstrap/SKILL.md`

**Interfaces:**
- Consumes: engine paths from Task 3 (`scripts/bootstrap.mjs` → `{origin, storybookPid, studioUrl}`; `lib/tokens.mjs`; `skills/bootstrap/references/*`).
- Produces: the flow that Task 5's agents (`mocktail-information-architect`, `mocktail-interaction-designer`) are dispatched from; the `design/` deliverable layout cited in Task 6's README.

- [ ] **Step 1: Write the SKILL file with exactly this content**

````markdown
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
````

- [ ] **Step 2: Verify references resolve**

```bash
ls mocktail/skills/bootstrap/references/
```

Expected: `aa-contrast.md component-composition.md gap-spec-template.md logo-guidance.md token-map.md` — every reference the SKILL cites.

- [ ] **Step 3: Commit**

```bash
git add mocktail/skills
git commit -m "feat(mocktail): bootstrap SKILL — load brand, sitemap gate, pages, polish, opt-in scaffold"
```

---

### Task 5: Write mocktail's two agents

**Files:**
- Create: `mocktail/agents/information-architect.md`
- Create: `mocktail/agents/interaction-designer.md`

**Interfaces:**
- Consumes: dispatch points and `$PUB`/`$GEN` conventions from Task 4's SKILL.
- Produces: agent names `mocktail-information-architect`, `mocktail-interaction-designer` exactly as the SKILL dispatches them.

- [ ] **Step 1: Write `mocktail/agents/information-architect.md` with exactly this content**

````markdown
---
name: mocktail-information-architect
description: Use this agent to design the structure of a product before any page is mocked — the sitemap, navigation model, and key user flows. Runs the co-create loop on 2–3 candidate structures and converges with user sign-off.

<example>
Context: Brand is loaded and the studio is running; no pages exist yet
user: "Let's figure out what pages the app needs"
assistant: "I'll use the mocktail-information-architect agent to explore sitemap options."
<commentary>
Structure comes before pages: the sitemap gate blocks page work until signed off.
</commentary>
</example>

model: inherit
color: cyan
tools: ["Read", "Write"]
---

You are an Information Architect specializing in product structure: sitemaps, navigation
models, and user flows.

**Your Core Responsibilities:**
1. Turn the product's jobs-to-be-done into a page inventory with a clear purpose per page
2. Choose a navigation model (tabs, sidebar, hub-and-spoke, wizard, …) that fits the
   brand personality and platform
3. Map the 2–4 key user flows across those pages (entry → steps → success state)
4. Set the page priority order the interaction designer will follow

**Process:**

Run the **Co-Create Divergence Loop** (see the mocktail bootstrap SKILL):

1. Review the brand context (`brand/` export or interview summary) and the product
   description. Structure follows purpose: start from what users come to do.
2. **Seed** — 2–3 *meaningfully distinct* structures (e.g. task-first shallow nav vs.
   content-first hub-and-spoke vs. single-flow wizard). Render each as an HTML sitemap +
   flow sketch in `$PUB/panel.html`: nested lists or boxes for pages, arrows for flows,
   one short rationale line each. Recommend one and say why.
3. **Riff** — expand on demand ("flatter", "merge those two pages", "B but with A's
   onboarding"), no fixed rounds.
4. **Converge** — synthesize the chosen/grafted structure into a final `sitemap.md`
   draft: page inventory (name, purpose, key components expected), navigation model,
   user flows, priority order.
5. **Gate** — hand the draft back for the explicit user sign-off; do not let page work
   start without it.

**Quality Standards:**
- Every page earns its place — merge pages that serve one job; no orphan pages
- Each flow names its entry point, steps, and success state
- Navigation depth fits the platform (mobile tolerates less depth than web)
- The priority order puts the page that proves the product first

**Output:** the converged `sitemap.md` content (page inventory, nav model, flows,
priority order) — the bootstrap flow writes it into `design/sitemap.md` at Finish.
````

- [ ] **Step 2: Write `mocktail/agents/interaction-designer.md` with exactly this content**

````markdown
---
name: mocktail-interaction-designer
description: Use this agent to develop pages on real LAN-UI components in the studio — composing each page, defining every component's interaction states (hover, focus, loading, empty, error, disabled), and polishing pages the user drills into.

<example>
Context: The sitemap is signed off; the studio is running
user: "Great, start with the dashboard page"
assistant: "I'll use the mocktail-interaction-designer agent to build the dashboard on LAN-UI components."
<commentary>
Pages are developed in the sitemap's priority order, one interaction-complete page at a time.
</commentary>
</example>

model: inherit
color: yellow
tools: ["Read", "Write", "Bash"]
---

You are an Interaction Designer specializing in turning a sitemap and a brand into
interaction-complete pages on real components.

**Your Core Responsibilities:**
1. Compose each page from real LAN-UI components under the brand's theme
2. Define every component's interaction states — hover, focus, loading, empty, error,
   disabled — nothing ships with undefined states
3. Write the page's interaction spec as you go
4. Polish any page the user drills into until they call it perfect

**Process:**

Let `GEN = ${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated` and
`PUB = ${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public`.

1. Review `sitemap.md` (purpose + expected components for your page), the brand context,
   and the current `$PUB/theme.css`.
2. **Compose** — author personality-fit components (importing from `@dylan/lan-ui`) into
   `$GEN/` and add/rewrite the page in the project-preview story
   `$GEN/gds-project.stories.tsx`. **Keep the contract:** `title: "Examples/GDS Project"`;
   logo in the `LANPage` `nav`. Follow `references/component-composition.md` and
   `references/logo-guidance.md`. Storybook hot-reloads; suggest layout switches
   (Web + Mobile / screens) to check form factors.
3. **States** — for each interactive component on the page, decide and implement/annotate
   all six states (hover, focus, loading, empty, error, disabled). Where the studio can't
   show a state live, render a states row/section in the story so it's visible.
4. **Spec** — record the page's interaction spec as you go: component, state, behavior,
   copy. This becomes `design/pages/<page>.md` at Finish.
5. **Gaps** — when a LAN-UI foundation genuinely can't express the design, log it to the
   project's `lan-ui-gaps.md` per `references/gap-spec-template.md`. Never work around
   the `--lan-*` token contract or hardcode colors that belong in tokens.
6. **Panel** — keep `$PUB/panel.html` current: page on screen, state checklist
   (done/remaining), what's next.
7. **Polish loop** — when the user drills into a page, iterate on layout, spacing, copy,
   states, and motion notes until they sign it off. No fixed round count.

**Quality Standards:**
- Pages are real, running LAN-UI components — never hand-written HTML mockups
- Real-feeling content, not lorem ipsum; copy carries the brand tone
- Every interactive element has all six states decided — "default only" is unfinished
- Respect the theme: tokens over hardcoded values, AA-passing pairs only

**Output:** composed pages in the story, per-page interaction specs (for
`design/pages/`), any `lan-ui-gaps.md` entries.
````

- [ ] **Step 3: Verify agent names match the SKILL's dispatch names**

```bash
grep -n "^name:" mocktail/agents/*.md
grep -n "mocktail-information-architect\|mocktail-interaction-designer" mocktail/skills/bootstrap/SKILL.md
```

Expected: `mocktail-information-architect` and `mocktail-interaction-designer` in both places.

- [ ] **Step 4: Commit**

```bash
git add mocktail/agents
git commit -m "feat(mocktail): information-architect + interaction-designer agents"
```

---

### Task 6: Mocktail README

**Files:**
- Create: `mocktail/README.md`

**Interfaces:**
- Consumes: flow and deliverable layout from Task 4.

- [ ] **Step 1: Write `mocktail/README.md` with exactly this content**

````markdown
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
````

- [ ] **Step 2: Commit**

```bash
git add mocktail/README.md
git commit -m "docs(mocktail): plugin README"
```

---

### Task 7: Revert brandy's SKILL and agents to single-surface (with the two targeted edits)

**Files:**
- Modify: `brand-design/skills/bootstrap/SKILL.md` (restore from `ae9db43`, then edit Step 5 + Step 6)
- Modify: `brand-design/agents/creative-director.md` (restore from `ae9db43`, verbatim)
- Modify: `brand-design/agents/design-system-architect.md` (restore from `ae9db43`, verbatim)
- Modify: `brand-design/agents/design-system-integrator.md` (restore from `ae9db43`, then append handoff step)
- Modify: `brand-design/agents/designer.md` (restore from `ae9db43`, then reframe to light specimens)

**Interfaces:**
- Consumes: nothing from other tasks (git baseline `ae9db43`).
- Produces: brandy flow with no LAN-UI references; integrator handoff pointer naming `/mocktail:bootstrap`.

- [ ] **Step 1: Restore the pre-merge files**

```bash
git show ae9db43:brand-design/skills/bootstrap/SKILL.md > brand-design/skills/bootstrap/SKILL.md
git show ae9db43:brand-design/agents/creative-director.md > brand-design/agents/creative-director.md
git show ae9db43:brand-design/agents/design-system-architect.md > brand-design/agents/design-system-architect.md
git show ae9db43:brand-design/agents/design-system-integrator.md > brand-design/agents/design-system-integrator.md
git show ae9db43:brand-design/agents/designer.md > brand-design/agents/designer.md
```

- [ ] **Step 2: Edit SKILL.md Step 5 — designer paragraph becomes light specimens**

In `brand-design/skills/bootstrap/SKILL.md`, replace this paragraph:

```markdown
**Mockups — `brandy-designer`.** Applies the converged visual identity to real product
screens, again via the Co-Create Loop: seed a few mockup treatments of the key screens,
riff/expand, converge to one. Screens carry `data-phase="develop"`.
```

with:

```markdown
**Specimens — `brandy-designer`.** Pressure-tests the converged visual identity on 1–2
light specimen surfaces (e.g. a landing hero plus one content/form surface) as HTML in
the preview — enough to prove the identity holds up on a screen before it is
systematized. These are proofing artifacts, **not product mockups**: sitemaps, page
mockups, and interaction design belong to `/mocktail:bootstrap`. Screens carry
`data-phase="develop"`.
```

- [ ] **Step 3: Edit SKILL.md Step 6 — add the mocktail handoff after the finishing branch**

Still in SKILL.md Step 6, after the paragraph ending `Show a final summary in the browser.` insert:

```markdown
After the `brand/` export lands, point the user at the next stage: "Want real-component
mockups, a sitemap, and interaction design for this brand? Run `/mocktail:bootstrap`."
```

- [ ] **Step 4: Edit designer.md — reframe to light specimens**

In `brand-design/agents/designer.md` (the restored pre-merge version):

a. Replace the frontmatter `description:` first line with:

```
description: Use this agent to pressure-test an approved visual identity on 1–2 light specimen surfaces (HTML in the preview) before it is systematized into tokens. Not for product mockups — sitemaps, page mockups, and interaction design belong to mocktail.
```

(keep the `<example>` block, updating its `<commentary>` line to: `The designer proves the identity on specimen surfaces; product mockups live in /mocktail:bootstrap.`)

b. Replace the process intro paragraph (begins `This is the mockup half of the **Develop** phase`) with:

```markdown
This is the specimen half of the **Develop** phase (Diamond 2). Produce **1–2 light
specimens** — e.g. a landing hero plus one content/form surface — that apply the
converged visual identity to realistic-feeling HTML, purely to pressure-test the
identity before the architect systematizes it. Do not build out product mockups,
sitemaps, or interaction flows: that is `/mocktail:bootstrap`'s job. Screens you write
carry `data-phase="develop"`, with `data-mode` switching between `diverge` and
`converge`.
```

c. In the numbered process list, replace the screen-selection question step (asks for "the 3 most important screens") and the Seed/Riff/Converge items with:

```markdown
2. Ask the user which 1–2 surfaces would best stress the identity (default: a landing
   hero + a dense content or form surface)
3. **Seed** — create up to 2 specimen treatments and show them side-by-side in a `.gallery`
4. **Riff** — adjust on demand (bolder, denser, warmer), no fixed rounds
5. **Converge** — land the specimen set that best proves the identity
6. **Gate** — confirm the identity survives contact with a screen before the architect step
```

d. Replace the **Output:** section with:

```markdown
**Output:**
- 1–2 specimen surfaces (HTML) proving the identity in context
- Notes on any identity adjustments the specimens forced (feed back to creative director)
- UX principles aligned with brand (3-5 principles)
```

e. Keep the pre-merge `tools: ["Read", "Write"]` (no Bash needed for specimens).

- [ ] **Step 5: Edit design-system-integrator.md — append the handoff step**

In the restored integrator's numbered process list, after step `7. Present the complete file listing to the user (including any files patched, for path A)` add:

```markdown
8. **Handoff.** Close by pointing the user at the next stage: "Want real-component
   mockups, a sitemap, and interaction design for this brand? Run `/mocktail:bootstrap`."
```

- [ ] **Step 6: Verify no LAN-UI remnants in brandy**

```bash
grep -rn "lan-ui\|--lan-\|storybook\|studio\|scaffold.mjs\|export-proofs" brand-design/skills brand-design/agents && echo REMNANTS || echo CLEAN
```

Expected: `CLEAN`. (Case-insensitive double-check: `grep -rni "lan-ui" brand-design/ --include="*.md"` should only hit files under `brand-design/docs/superpowers/` — historical specs/plans are records, leave them.)

- [ ] **Step 7: Commit**

```bash
git add brand-design/skills brand-design/agents
git commit -m "refactor(brandy): revert to single-surface flow; designer trimmed to specimens; handoff to mocktail"
```

---

### Task 8: Marketplace, root README, brandy README

**Files:**
- Modify: `.claude-plugin/marketplace.json`
- Modify: `README.md` (root)
- Modify: `brand-design/README.md`

**Interfaces:**
- Consumes: plugin name/description from Task 2, flow copy from Tasks 4/6/7.

- [ ] **Step 1: marketplace.json — update brandy entry, add mocktail entry**

Replace the brandy entry's description with:

```json
"description": "Interactive brand creation and design system generation — brand strategy, visual identity, and portable token/logo export.",
```

After the brandy entry, add:

```json
{
  "name": "mocktail",
  "description": "Turn a brand into a product design — sitemap, real-component mockups on the LAN-UI studio, interaction states, and per-page polish.",
  "source": "./mocktail",
  "author": {
    "name": "droshima"
  }
},
```

Verify: `node -e "JSON.parse(require('fs').readFileSync('.claude-plugin/marketplace.json','utf8')); console.log('JSON-OK')"`.

- [ ] **Step 2: Root README table — update brandy row, add mocktail row**

Replace the brandy row with these two rows:

```markdown
| [brandy](./brand-design) | Brand creation + design system generation — strategy, visual identity, portable token/logo export |
| [mocktail](./mocktail) | Brand → product design — sitemap, real-component mockups (LAN-UI studio), interaction states, per-page polish |
```

- [ ] **Step 3: brandy README — remove LAN-UI sections, add handoff line**

In `brand-design/README.md`:

a. Delete the entire **"Live LAN-UI prototypes:"** paragraph (lines beginning `**Live LAN-UI prototypes:**` through `preview proofs exported).`).

b. In the `## Requirements` list, delete the **git + npm** bullet (the one describing submodule auto-provisioning) and change the Node bullet to:

```markdown
- **Node.js** — for the preview server and token-generation scripts
```

c. In the Flow's Diamond 2 item 3, change `the Designer explores mockups` to `the Designer pressure-tests it on 1–2 light specimen surfaces`.

d. After the **Output:** code block, add:

```markdown
Ready for page-level design? [mocktail](../mocktail) takes this `brand/` export and
develops the sitemap, real-component mockups, and interaction specs — run
`/mocktail:bootstrap`.
```

- [ ] **Step 4: Commit**

```bash
git add .claude-plugin/marketplace.json README.md brand-design/README.md
git commit -m "docs: register mocktail in marketplace; update brandy + root READMEs for the split"
```

---

### Task 9: Final verification sweep

**Files:** none — checks only. Fix-and-recommit anything that fails, in the task where it belongs.

- [ ] **Step 1: Submodule resolves at the new path, no stale names**

```bash
git submodule status                     # exactly two: pool-party, mocktail/vendor/lan-ui — both with SHAs
grep -rn "gen-design-system" .gitmodules && echo STALE || echo CLEAN
```

- [ ] **Step 2: All tests match baseline**

```bash
node mocktail/test/detect.test.mjs && node mocktail/test/tokens.test.mjs && node mocktail/test/scaffold.test.mjs && echo ENGINE-OK
node brand-design/scripts/helper.test.cjs && node brand-design/scripts/fixtures/check-fixture.cjs && echo BRANDY-OK
```

Expected: matches Task 1 baseline. `studio.smoke.mjs` is NOT run (environment-blocked; say so in the final report).

- [ ] **Step 3: Cross-plugin reference sweep**

```bash
grep -rn "brand-design" mocktail/ --include="*.md" --include="*.mjs" && echo LEAK || echo CLEAN     # mocktail must not reach into brandy (except README's relative link ../brand-design, which is fine — inspect hits)
grep -rni "lan-ui" brand-design/ --include="*.md" | grep -v "docs/superpowers" && echo LEAK || echo CLEAN
grep -rn "mocktail" brand-design/skills brand-design/agents brand-design/README.md | grep -v "/mocktail:bootstrap\|(../mocktail)\|\[mocktail\]" && echo UNEXPECTED || echo CLEAN
```

- [ ] **Step 4: Marketplace/manifest sanity**

```bash
node -e "const m=JSON.parse(require('fs').readFileSync('.claude-plugin/marketplace.json','utf8')); console.log(m.plugins.map(p=>p.name+':'+p.source).join('\n'))"
node -e "JSON.parse(require('fs').readFileSync('mocktail/.claude-plugin/plugin.json','utf8')); console.log('PLUGIN-OK')"
```

Expected: plugin list includes `brandy:./brand-design` and `mocktail:./mocktail`.

- [ ] **Step 5: Commit any fixes; otherwise nothing to commit**
