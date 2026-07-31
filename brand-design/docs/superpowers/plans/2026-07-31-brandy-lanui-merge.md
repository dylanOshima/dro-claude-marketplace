# Brandy × gen-design-system Merge Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Absorb gen-design-system's LAN-UI engine into the brandy plugin so Diamond-2 prototypes run on real LAN-UI components, keep brandy's `brand/` export primary with LAN-UI scaffold opt-in, and retire gen-design-system as a separate plugin — then merge to `main`.

**Architecture:** Move the engine (`lib/`, `scripts/*.mjs`, `assets/`, `test/`, `references/`, and the `vendor/lan-ui` submodule) under `brand-design/`, preserving the relative layout so script-relative paths resolve with zero code edits. Rewrite the Develop-phase agents to drive the Storybook studio; keep Diamond 1 on brandy's WebSocket preview. Consolidate marketplace registration and docs.

**Tech Stack:** Node ESM scripts (`.mjs`) using `node:test`, a vendored `lan-ui` git submodule (Storybook + Playwright), brandy's WebSocket preview (Node), Markdown agent/skill prompts. No build step at the plugin root.

## Global Constraints

- **Preserve the relative layout** under `brand-design/`: `lib/`, `scripts/`, `assets/`, `vendor/lan-ui/`, `test/`. Scripts resolve `../lib`, `../vendor`, `ROOT/assets` (ROOT = plugin dir) — do not change these.
- **Do NOT rename engine contracts:** `@dylan/lan-ui` package name, `--lan-*` tokens, `title: "Examples/GDS Project"`, `gds-project.stories.tsx`, `studio-public/theme.css`, `studio-public/panel.html`. Only rename **user-facing cosmetic** `gen-design-system` strings to `brandy`.
- **Prefer `git mv`** for all moves (preserve history).
- **Baseline (verified before moving):** `detect.test.mjs` ✅, `tokens.test.mjs` ✅, `scaffold.test.mjs` ✅ (needs submodule checked out). `studio.smoke.mjs` is **environment-blocked** (needs `npm ci` in `vendor/lan-ui` for Playwright + a running Storybook) — never claim it passes; report it blocked.
- The `lan-ui` submodule is now checked out in the worktree at `dc8895c`.
- Brandy is the single plugin after this work; `/brandy:generate` is unchanged.
- Commit after each task. Co-Authored-By / Claude-Session trailers as configured.
- Work in the worktree; the final task fast-forwards `main`.

---

### Task 1: Relocate the lan-ui submodule

Delicate git operation, done first and isolated so a reviewer can reject it independently.

**Files:**
- Move: `gen-design-system/vendor/lan-ui` → `brand-design/vendor/lan-ui`
- Modify: `.gitmodules`

- [ ] **Step 1: Move the submodule with git**

```bash
mkdir -p brand-design/vendor
git mv gen-design-system/vendor/lan-ui brand-design/vendor/lan-ui
```

- [ ] **Step 2: Fix the .gitmodules path if git mv didn't**

Ensure the `[submodule "gen-design-system/vendor/lan-ui"]` stanza's `path =` reads
`brand-design/vendor/lan-ui`. If `git mv` left the old path, edit it:

```bash
git config -f .gitmodules submodule.gen-design-system/vendor/lan-ui.path brand-design/vendor/lan-ui
git submodule sync
git add .gitmodules
```

- [ ] **Step 3: Verify the submodule resolves at the new path**

Run:
```bash
git submodule status | grep lan-ui
ls brand-design/vendor/lan-ui/package.json && echo "populated at new path"
```
Expected: status shows `brand-design/vendor/lan-ui` (checked out, no leading `-`); package.json exists.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "refactor(brandy): relocate lan-ui submodule under brand-design/"
```

---

### Task 2: Move the engine (lib, scripts, assets, test, references)

**Files:**
- Move: `gen-design-system/lib/` → `brand-design/lib/`
- Move: `gen-design-system/scripts/*.mjs` → `brand-design/scripts/`
- Move: `gen-design-system/assets/` → `brand-design/assets/`
- Move: `gen-design-system/test/` → `brand-design/test/`
- Move: `gen-design-system/skills/gen-design-system/references/` → `brand-design/skills/bootstrap/references/`

**Interfaces:**
- Produces: `brand-design/scripts/{bootstrap,scaffold,export-proofs}.mjs`, `brand-design/lib/{detect,tokens,pack-lan-ui}.mjs`, `brand-design/assets/{studio.html,seed/…}`, `brand-design/test/*.mjs`, `brand-design/skills/bootstrap/references/*` — all resolving `../lib`, `../scripts`, `../vendor/lan-ui`, `ROOT/assets` from their new home.

- [ ] **Step 1: Move directories with git**

```bash
git mv gen-design-system/lib brand-design/lib
mkdir -p brand-design/scripts
for f in gen-design-system/scripts/*.mjs; do git mv "$f" "brand-design/scripts/$(basename "$f")"; done
git mv gen-design-system/assets brand-design/assets
git mv gen-design-system/test brand-design/test
mkdir -p brand-design/skills/bootstrap/references
for f in gen-design-system/skills/gen-design-system/references/*; do git mv "$f" "brand-design/skills/bootstrap/references/$(basename "$f")"; done
```

- [ ] **Step 2: Run the moved tests from the new location**

Run:
```bash
node brand-design/test/detect.test.mjs 2>&1 | grep -E "pass|fail"
node brand-design/test/tokens.test.mjs 2>&1 | grep -E "pass|fail"
node brand-design/test/scaffold.test.mjs 2>&1 | grep -E "pass|fail"
```
Expected: each reports `pass N` / `fail 0` — matching the pre-move baseline (detect, tokens, scaffold all pass). This proves the relative paths resolve from `brand-design/`.

- [ ] **Step 3: Confirm brandy's own checks still pass**

Run:
```bash
node brand-design/scripts/helper.test.cjs
node brand-design/scripts/fixtures/check-fixture.cjs
```
Expected: both OK.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "refactor(brandy): move lan-ui engine (lib/scripts/assets/test/references) into brand-design"
```

---

### Task 3: Cosmetic rename of user-facing gen-design-system strings

**Files:**
- Modify: `brand-design/scripts/bootstrap.mjs` (studio panel `<h1>` + copy)
- Modify: any moved file with user-facing `gen-design-system` copy (NOT contract identifiers)

- [ ] **Step 1: Find user-facing occurrences**

Run:
```bash
grep -rn "gen-design-system" brand-design/scripts brand-design/lib brand-design/assets | grep -v "vendor/lan-ui"
```
Review each. Rename only **display copy** (e.g. the default panel `<h1>gen-design-system</h1>` and the "This panel is Claude's" blurb in `bootstrap.mjs`) to `brandy` / brandy-appropriate wording. Leave path comments like `// gen-design-system/` only if they describe the old dir — update them to `// brand-design/` for accuracy.

- [ ] **Step 2: Apply renames**

In `brand-design/scripts/bootstrap.mjs`, change `<h1>gen-design-system</h1>` → `<h1>brandy</h1>`
and update the `// gen-design-system/` ROOT comment to `// brand-design/ (plugin root)`.

- [ ] **Step 3: Verify no contract identifiers were touched**

Run:
```bash
grep -rn "@dylan/lan-ui\|Examples/GDS Project\|--lan-" brand-design/scripts brand-design/lib | head
node brand-design/test/tokens.test.mjs 2>&1 | grep -E "pass|fail"
node brand-design/test/scaffold.test.mjs 2>&1 | grep -E "pass|fail"
```
Expected: contract identifiers still present; tokens + scaffold tests still pass.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "refactor(brandy): rename user-facing gen-design-system copy to brandy"
```

---

### Task 4: Rewrite creative-director + designer agents for the studio

**Files:**
- Modify: `brand-design/agents/creative-director.md`
- Modify: `brand-design/agents/designer.md`

**Interfaces:**
- Consumes: `references/token-map.md`, `references/aa-contrast.md`, `references/component-composition.md`, `references/logo-guidance.md`, `references/gap-spec-template.md`; `lib/tokens.mjs` (`contrastRatio`/`passesAA`); `scripts/bootstrap.mjs` output `{ origin, storybookPid, studioUrl }`; `$PUB = vendor/lan-ui/studio-public`.

- [ ] **Step 1: Rewrite creative-director for studio-driven visual directions**

Replace the "Writing HTML for the Preview Server" studio-agnostic mockup guidance with the
LAN-UI studio workflow (absorbing gen-design-system Phase 3):
- Directions are seeded as `--lan-*` blocks and rendered on **real LAN-UI components**:
  write the recommended direction to `$PUB/theme.css` (live-injected) and lay the set out in
  `$PUB/panel.html`.
- Keep the **Co-Create Divergence Loop** (seed → riff → converge). Converge = edit
  `theme.css` to the synthesized choice; **mix-and-match** = "B's palette + A's fonts"
  expressed as theme.css edits (the chip UI stays only for Diamond-1 identity convergence).
- **AA gate:** every shipped token pair verified with `lib/tokens.mjs`
  `contrastRatio`/`passesAA`; cite `references/aa-contrast.md`, `references/token-map.md`.
- Note the surface is the studio (`data-phase="develop"` is logical; the brandy stepper
  applies to Diamond-1 HTML screens).

- [ ] **Step 2: Rewrite designer for studio component composition**

Replace the from-scratch HTML mockup guidance with gen-design-system Phase 4:
- Author personality-fit components (importing `@dylan/lan-ui`) and the logo into
  `vendor/lan-ui/studio/generated/`; rewrite `studio/generated/gds-project.stories.tsx` to
  compose them (keep `title: "Examples/GDS Project"`; logo in the `LANPage` `nav`).
- Keep `$PUB/panel.html` current; iterate live (Storybook hot-reloads); run the Co-Create
  Loop over mockup treatments.
- Log foundation gaps to the project's `lan-ui-gaps.md` per `references/gap-spec-template.md`;
  cite `references/component-composition.md`, `references/logo-guidance.md`.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const cd=require('fs').readFileSync('brand-design/agents/creative-director.md','utf8'),d=require('fs').readFileSync('brand-design/agents/designer.md','utf8'); for(const t of ['theme.css','passesAA','token-map']) if(!cd.includes(t)) throw new Error('creative-director missing '+t); for(const t of ['@dylan/lan-ui','studio/generated','lan-ui-gaps']) if(!d.includes(t)) throw new Error('designer missing '+t); console.log('develop agents OK');"
```
Expected: `develop agents OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/agents/creative-director.md brand-design/agents/designer.md
git commit -m "feat(brandy): drive Develop phase on the LAN-UI studio (theme.css + real components)"
```

---

### Task 5: Update architect (--lan-* mapping) + integrator (optional scaffold/proofs + teardown)

**Files:**
- Modify: `brand-design/agents/design-system-architect.md`
- Modify: `brand-design/agents/design-system-integrator.md`

- [ ] **Step 1: Architect — add --lan-* ↔ brandy-token mapping**

In the architect's Deliver framing, add that the final `$PUB/theme.css` `--lan-*` block is
the design system's theme, and the architect maps it to brandy's portable tokens
(`tokens.json` → CSS/SCSS/Tailwind) using `references/token-map.md`, keeping both
representations consistent.

- [ ] **Step 2: Integrator — keep primary export, add opt-in scaffold/proofs + teardown**

In the integrator (which already has the patch/generate/greenfield branch): after the
PRIMARY `brand/` export, add an **opt-in** step:
- Ask the user whether to also wire LAN-UI into the project. If yes:
  ```bash
  node ${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.mjs --target "$PWD" \
    --theme "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public/theme.css" \
    --generated "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated"
  node ${CLAUDE_PLUGIN_ROOT}/scripts/export-proofs.mjs --target "$PWD" --origin "<origin>"
  ```
  First write `design-system.md` and `lan-ui-gaps.md` into `studio/generated/` (scaffold
  copies them). If declined, the `brand/` export is the sole output.
- Add **studio teardown**: stop the Storybook process (`storybookPid` from bootstrap) at cleanup.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const a=require('fs').readFileSync('brand-design/agents/design-system-architect.md','utf8'),i=require('fs').readFileSync('brand-design/agents/design-system-integrator.md','utf8'); if(!/token-map|--lan-/.test(a)) throw new Error('architect missing lan mapping'); for(const t of ['scaffold.mjs','export-proofs.mjs','opt-in','MIGRATION.md']) if(!i.includes(t)) throw new Error('integrator missing '+t); console.log('deliver agents OK');"
```
Expected: `deliver agents OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/agents/design-system-architect.md brand-design/agents/design-system-integrator.md
git commit -m "feat(brandy): architect maps --lan-* to tokens; integrator adds opt-in LAN-UI scaffold"
```

---

### Task 6: Update bootstrap SKILL.md for the two-surface model

**Files:**
- Modify: `brand-design/skills/bootstrap/SKILL.md`

- [ ] **Step 1: Document the studio in Develop + optional scaffold in Deliver**

Edit the Develop (Step 5) subsection to: bootstrap the studio
(`node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs` → `{ origin, storybookPid, studioUrl }`,
tell the user to open `studioUrl`, `PUB=${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public`),
then run creative-director/designer on the studio (theme.css + real components). State the
**two-surface model** explicitly: Diamond 1 = brandy WebSocket preview; Diamond 2 = LAN-UI
studio. In Deliver (Step 6), add the opt-in `scaffold.mjs` + `export-proofs.mjs` step and
note the `brand/` export stays primary. In Cleanup (Step 7), add stopping the Storybook
process alongside the WebSocket server.

- [ ] **Step 2: Reference the new engine + references**

Add a short "LAN-UI engine" note pointing to `lib/tokens.mjs` (AA), `references/token-map.md`,
`references/component-composition.md`, `references/logo-guidance.md`,
`references/aa-contrast.md`, `references/gap-spec-template.md`.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const s=require('fs').readFileSync('brand-design/skills/bootstrap/SKILL.md','utf8'); for(const t of ['bootstrap.mjs','studioUrl','two-surface','scaffold.mjs','storybookPid','token-map']) if(!s.includes(t)) throw new Error('SKILL missing '+t); console.log('SKILL OK');"
```
Expected: `SKILL OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/skills/bootstrap/SKILL.md
git commit -m "feat(brandy): document two-surface flow (Diamond 1 preview, Diamond 2 LAN-UI studio)"
```

---

### Task 7: Retire gen-design-system (SKILL, dir, plugin.json) and fold its README

**Files:**
- Modify: `brand-design/README.md` (fold LAN-UI capability + requirements)
- Delete: `gen-design-system/` (remaining: README.md, plugin.json, skills/gen-design-system/SKILL.md, and now-empty dirs)

- [ ] **Step 1: Fold gen-design-system README highlights into brand-design/README.md**

Add to `brand-design/README.md`: that Diamond-2 prototypes render on real LAN-UI components
via a live Storybook studio, and that finishing can optionally scaffold LAN-UI into the
project. Add **Requirements**: Node, and the vendored `lan-ui` submodule
(`git submodule update --init`), plus `npm ci` in `vendor/lan-ui` for the studio/proofs.

- [ ] **Step 2: Delete the gen-design-system plugin directory**

```bash
git rm -r gen-design-system
```
(This removes its SKILL.md, plugin.json, README.md, and now-empty skills/lib/scripts/assets/test dirs — all engine content already moved out in Tasks 1–2.)

- [ ] **Step 3: Verify nothing dangling references the old plugin path**

Run:
```bash
grep -rn "gen-design-system" brand-design/skills brand-design/agents 2>/dev/null | grep -v "docs/superpowers" || echo "no stale references in skills/agents"
test ! -d gen-design-system && echo "gen-design-system dir gone"
```
Expected: no stale references (spec/plan docs may mention it — that's fine); dir gone.

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "refactor(brandy): retire gen-design-system plugin; fold capability into brandy README"
```

---

### Task 8: Consolidate marketplace.json + root README

**Files:**
- Modify: `.claude-plugin/marketplace.json`
- Modify: `README.md` (repo root)

- [ ] **Step 1: Remove the gen-design-system entry; update brandy's description**

In `.claude-plugin/marketplace.json`, delete the `gen-design-system` `plugins[]` entry and
update the `brandy` entry's `description` to mention LAN-UI prototyping (e.g. "Interactive
brand creation and design system generation — brand strategy, live LAN-UI component
prototypes, and portable token/logo export.").

- [ ] **Step 2: Update the root README plugin table**

Remove the gen-design-system row and reflect brandy's expanded capability.

- [ ] **Step 3: Verify marketplace.json is valid and consistent**

Run:
```bash
node -e "const m=require('./.claude-plugin/marketplace.json'); const names=m.plugins.map(p=>p.name); if(names.includes('gen-design-system')) throw new Error('gen-design-system still registered'); if(!names.includes('brandy')) throw new Error('brandy missing'); console.log('marketplace OK:', names.join(', '));"
```
Expected: `marketplace OK:` listing without gen-design-system.

- [ ] **Step 4: Commit**

```bash
git add .claude-plugin/marketplace.json README.md
git commit -m "chore(brandy): consolidate marketplace + root README (brandy only)"
```

---

### Task 9: Full verification pass

- [ ] **Step 1: Run the full moved + native suite**

Run:
```bash
node brand-design/test/detect.test.mjs 2>&1 | grep -E "tests |pass |fail "
node brand-design/test/tokens.test.mjs 2>&1 | grep -E "tests |pass |fail "
node brand-design/test/scaffold.test.mjs 2>&1 | grep -E "tests |pass |fail "
node brand-design/scripts/helper.test.cjs
node brand-design/scripts/fixtures/check-fixture.cjs
```
Expected: detect/tokens/scaffold all `fail 0`; helper + fixture OK.

- [ ] **Step 2: Report studio.smoke status honestly**

Do NOT run a fake pass. Confirm it is environment-blocked:
```bash
ls brand-design/vendor/lan-ui/node_modules/playwright 2>/dev/null && echo "playwright present" || echo "studio.smoke BLOCKED: needs npm ci in vendor/lan-ui + running Storybook"
```
Record the result in the completion report.

- [ ] **Step 3: Submodule + tree sanity**

Run:
```bash
git submodule status | grep lan-ui
git status --short | head
```
Expected: submodule at `brand-design/vendor/lan-ui`; working tree clean (all committed).

- [ ] **Step 4: Spec success-criteria self-check**

Confirm each success criterion in the spec maps to completed work; note any gap.

---

### Task 10: Merge to main

- [ ] **Step 1: Confirm main is an ancestor (clean fast-forward possible)**

Run:
```bash
git -C /Users/droshima/Documents/code/llms/dro-claude-marketplace merge-base --is-ancestor main worktree-brandy-double-diamond && echo "fast-forward possible" || echo "needs merge commit"
```

- [ ] **Step 2: Integrate the branch into main**

From the main checkout (not the worktree), fast-forward or merge `worktree-brandy-double-diamond` into `main`. Use the finishing-a-development-branch skill to choose FF vs merge-commit and to handle the worktree cleanup. Ensure the submodule pointer and `.gitmodules` land on `main`.

- [ ] **Step 3: Verify on main**

Run (in the main checkout):
```bash
git log --oneline -5
node brand-design/test/tokens.test.mjs 2>&1 | grep -E "pass |fail "
node -e "const m=require('./.claude-plugin/marketplace.json'); console.log(m.plugins.map(p=>p.name).join(', '));"
```
Expected: brandy commits on main; tokens test passes; marketplace lists brandy without gen-design-system.

## Self-Review

**Spec coverage:**
- Structural consolidation (move engine + submodule) → Tasks 1, 2.
- No path rewrites / contracts preserved → Task 2 (tests prove resolution), Task 3 (contract grep).
- Cosmetic renames → Task 3.
- Two-surface flow (Diamond 2 = studio) → Tasks 4, 6.
- Deliver primary export + opt-in scaffold + teardown → Task 5, 6.
- --lan-* ↔ token mapping → Task 5.
- Retire gen-design-system plugin → Tasks 7, 8.
- Tests migrated + studio.smoke reported blocked → Tasks 2, 9.
- Merge to main → Task 10.

**Placeholder scan:** No TBD/TODO; commands and edits are concrete. `<origin>` in the scaffold snippet is a runtime value the integrator fills from bootstrap output (documented as such), not a plan placeholder.

**Consistency:** `$PUB`, `theme.css`, `storybookPid`, `@dylan/lan-ui`, `gds-project.stories.tsx` used identically across tasks and match the spec and the actual source.
