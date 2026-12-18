# Brandy Double-Diamond Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restructure the Brandy brand-design workflow into a double-diamond (diverge/converge) flow with a co-create loop and mix-and-match convergence, upgrade the browser template to host it, and branch finishing on existing-codebase vs greenfield.

**Architecture:** Six agents keep their identities but are re-cast onto four phases across two diamonds (Discover/Define → Develop/Deliver), each closing with a sign-off gate. `skills/bootstrap/SKILL.md` orchestrates and documents one reusable co-create loop the divergent phases share. The browser template (`frame-template.html` + `helper.js`) gains a phase stepper, an N-up `.gallery`, and `data-group`-scoped selection so one screen can capture a composite (palette from B + type from A). The integrator branches finishing three ways.

**Tech Stack:** Markdown agent/skill prompts, static HTML/CSS template, vanilla-JS browser helper (IIFE over WebSocket), Node.js preview server. No build step, no package manager, no test framework in-repo.

## Global Constraints

- No new agents; keep all six existing agents.
- No changes to the `generate` skill, token/icon export scripts, or the WebSocket protocol in `server.cjs`.
- Legacy single-container `.options`/`.cards` selection (no `data-group`) MUST keep working unchanged.
- Divergence is co-create with **no fixed count / no capped rounds**.
- Convergence is pick-a-primary **plus mix-and-match** grafting.
- Finishing is **ask-per-run** when an existing stack is detected; greenfield writes `brand/` as today.
- Content fragments the agents write are inserted at `<!-- CONTENT -->`; agents cannot edit header markup — phase state travels via a hidden `data-phase-marker` element in the fragment.
- Verification uses only `node` + built-in `assert` and shell (`grep`/`node -e`); introduce no dependencies.
- Commit after each task. Co-Authored-By / Claude-Session trailers as configured for this session.

---

### Task 1: Group-scoped selection + composite summary in helper.js

Adds `data-group` selection and a pure, testable composite-summary function while preserving legacy behavior.

**Files:**
- Modify: `brand-design/scripts/helper.js`
- Test: `brand-design/scripts/helper.test.cjs` (create)

**Interfaces:**
- Produces: a pure function `computeSelectionSummary(groups)` where `groups` is an
  array of `{ group: string|null, label: string }` (one entry per currently-selected
  element). Returns:
  - `''` when `groups` is empty
  - for grouped selections: `"Palette: B · Type: A"` — one `"<Group>: <label>"` segment
    per distinct group, joined by `" · "`, groups in first-seen order, group name
    Title-Cased from the `data-group` value, label taken verbatim
  - for ungrouped selections (all `group === null`): legacy strings —
    one entry → `"<label> selected"`; N>1 → `"<N> selected"`
- Produces: `window.brandy.computeSelectionSummary` exposed for the test harness.
- Produces: group-aware `toggleSelect(el)` — if `el` (or its selectable ancestor) has
  `data-group`, single-select **within that group only** (clear other `.selected` in the
  same group across the screen), leaving other groups untouched; otherwise fall back to
  the existing container-scoped behavior.

- [ ] **Step 1: Write the failing test**

Create `brand-design/scripts/helper.test.cjs`:

```js
const assert = require('assert');
const fs = require('fs');
const path = require('path');

// Load helper.js in a minimal sandbox that stubs the browser globals it touches
// at load time, then capture window.brandy.
function loadHelper() {
  const code = fs.readFileSync(path.join(__dirname, 'helper.js'), 'utf-8');
  const window = {};
  const documentStub = { addEventListener() {}, getElementById() { return null; } };
  const WebSocketStub = function () { this.readyState = 0; this.send = () => {}; };
  WebSocketStub.OPEN = 1;
  const fn = new Function('window', 'document', 'WebSocket', 'setTimeout', code);
  fn(window, documentStub, WebSocketStub, () => {});
  return window.brandy;
}

const brandy = loadHelper();
const summary = brandy.computeSelectionSummary;

// empty
assert.strictEqual(summary([]), '');

// ungrouped legacy: single
assert.strictEqual(summary([{ group: null, label: 'Bold & Modern' }]), 'Bold & Modern selected');

// ungrouped legacy: multi
assert.strictEqual(
  summary([{ group: null, label: 'A' }, { group: null, label: 'B' }]),
  '2 selected'
);

// grouped composite, first-seen order, Title-Cased group names
assert.strictEqual(
  summary([{ group: 'palette', label: 'B' }, { group: 'type', label: 'A' }]),
  'Palette: B · Type: A'
);

// later pick in same group replaces the segment's label (caller passes latest only,
// but if two of same group arrive, last wins for that group)
assert.strictEqual(
  summary([{ group: 'palette', label: 'B' }, { group: 'palette', label: 'C' }]),
  'Palette: C'
);

console.log('helper.test.cjs: all assertions passed');
```

- [ ] **Step 2: Run test to verify it fails**

Run: `node brand-design/scripts/helper.test.cjs`
Expected: FAIL — `TypeError: brandy.computeSelectionSummary is not a function` (or `window.brandy` undefined), because the function does not exist yet.

- [ ] **Step 3: Implement in helper.js**

Add the pure function and expose it, then make `toggleSelect` group-aware. In `helper.js`:

1. Add near the top of the IIFE (after `let eventQueue = [];`):

```js
  function titleCase(s) {
    return String(s || '').replace(/(^|[-_\s])(\w)/g, (_, sep, c) => (sep ? ' ' : '') + c.toUpperCase()).trim();
  }

  function computeSelectionSummary(groups) {
    if (!groups || groups.length === 0) return '';
    const grouped = groups.filter(g => g.group != null);
    if (grouped.length === 0) {
      return groups.length === 1 ? groups[0].label + ' selected' : groups.length + ' selected';
    }
    const order = [];
    const byGroup = new Map();
    for (const g of grouped) {
      if (!byGroup.has(g.group)) order.push(g.group);
      byGroup.set(g.group, g.label); // last wins
    }
    return order.map(k => titleCase(k) + ': ' + byGroup.get(k)).join(' · ');
  }
```

2. Replace `window.toggleSelect` with a group-aware version:

```js
  window.toggleSelect = function(el) {
    const group = el.dataset ? el.dataset.group : null;
    if (group) {
      // single-select within this group across the whole screen
      document.querySelectorAll('[data-group="' + group + '"]').forEach(o => o.classList.remove('selected'));
      el.classList.add('selected');
    } else {
      const container = el.closest('.options') || el.closest('.cards') || el.closest('.gallery');
      const multi = container && container.dataset.multiselect !== undefined;
      if (container && !multi) {
        container.querySelectorAll('.option, .card, .gallery-item').forEach(o => o.classList.remove('selected'));
      }
      if (multi) el.classList.toggle('selected'); else el.classList.add('selected');
    }
    window.selectedChoice = el.dataset.choice;
  };
```

3. In the click handler, replace the indicator-update block so it collects all selected
   elements screen-wide and uses the pure function:

```js
    setTimeout(() => {
      const indicator = document.getElementById('indicator-text');
      if (!indicator) return;
      const selectedEls = Array.from(document.querySelectorAll('.selected'));
      const groups = selectedEls.map(s => ({
        group: s.dataset.group != null ? s.dataset.group : null,
        label: (s.querySelector('h3, .content h3, .card-body h3')?.textContent
                || s.dataset.label || s.dataset.choice || s.textContent || '').trim()
      }));
      const summary = computeSelectionSummary(groups);
      if (!summary) {
        indicator.textContent = 'Click an option above, then return to the terminal';
      } else {
        indicator.innerHTML = '<span class="selected-text">' + summary + '</span> — return to terminal to continue';
      }
    }, 0);
```

4. Add `computeSelectionSummary` to the exposed `window.brandy` object:

```js
  window.brandy = {
    send: sendEvent,
    choice: (value, metadata = {}) => sendEvent({ type: 'choice', value, ...metadata }),
    computeSelectionSummary
  };
```

- [ ] **Step 4: Run test to verify it passes**

Run: `node brand-design/scripts/helper.test.cjs`
Expected: `helper.test.cjs: all assertions passed`

- [ ] **Step 5: Sanity-check legacy path is intact**

Run: `grep -n "data-multiselect" brand-design/scripts/helper.js`
Expected: still referenced (legacy multi-select path preserved).

- [ ] **Step 6: Commit**

```bash
git add brand-design/scripts/helper.js brand-design/scripts/helper.test.cjs
git commit -m "feat(brandy): group-scoped selection + composite summary in helper.js"
```

---

### Task 2: Phase stepper, gallery, and chip CSS in frame-template.html

Adds the double-diamond header stepper, the `.gallery` grid, selectable-chip styles, and the marker-reading wiring.

**Files:**
- Modify: `brand-design/scripts/frame-template.html`
- Modify: `brand-design/scripts/helper.js` (marker reader — extends Task 1)

**Interfaces:**
- Consumes: nothing from Task 1 beyond the same file.
- Produces: header markup with `id="phase-stepper"` containing four steps with
  `data-step="discover|define|develop|deliver"`; a `data-mode` display slot.
- Produces: `helper.js` reads a `[data-phase-marker]` element in the content on load and
  sets `.active` on the matching stepper step and writes the mode label; absent marker →
  neutral (no active step).
- Produces: CSS classes `.gallery`, `.gallery-item`, `.chip`, `.chip-row`, `.chip.selected`.

- [ ] **Step 1: Add the stepper markup to the header**

Replace the `.header` block's contents in `frame-template.html` so it contains the title
plus a stepper:

```html
  <div class="header">
    <h1>Brandy</h1>
    <nav id="phase-stepper" class="stepper" aria-label="Design phase">
      <span class="step" data-step="discover">Discover</span>
      <span class="step" data-step="define">Define</span>
      <span class="step" data-step="develop">Develop</span>
      <span class="step" data-step="deliver">Deliver</span>
      <span id="phase-mode" class="phase-mode"></span>
    </nav>
    <div class="status">Connected</div>
  </div>
```

- [ ] **Step 2: Add CSS for stepper, gallery, and chips**

Add to the `<style>` block (near the existing component styles):

```css
    /* ===== PHASE STEPPER ===== */
    .stepper { display: flex; align-items: center; gap: 0.5rem; font-size: 0.7rem; }
    .stepper .step { color: var(--text-tertiary); text-transform: uppercase; letter-spacing: 0.05em; }
    .stepper .step + .step::before { content: '→'; margin-right: 0.5rem; color: var(--text-tertiary); }
    .stepper .step.active { color: var(--accent); font-weight: 600; }
    .stepper .phase-mode { margin-left: 0.5rem; padding: 0.1rem 0.5rem; border-radius: 999px;
      background: var(--bg-tertiary); color: var(--text-secondary); font-size: 0.65rem;
      text-transform: uppercase; letter-spacing: 0.05em; }
    .stepper .phase-mode:empty { display: none; }

    /* ===== GALLERY (N-up divergent comparison) ===== */
    .gallery { display: grid; grid-template-columns: repeat(auto-fill, minmax(240px, 1fr)); gap: 1rem; margin: 1rem 0; }
    .gallery-item { background: var(--bg-secondary); border: 2px solid var(--border);
      border-radius: 12px; padding: 1rem; cursor: pointer; transition: all 0.15s ease; }
    .gallery-item:hover { border-color: var(--accent); }
    .gallery-item.selected { border-color: var(--selected-border); background: var(--selected-bg); }
    .gallery-item h3 { font-size: 0.95rem; margin-bottom: 0.5rem; }

    /* ===== SELECTABLE CHIPS (mix-and-match) ===== */
    .chip-row { display: flex; flex-wrap: wrap; gap: 0.5rem; margin: 0.5rem 0; }
    .chip { border: 2px solid var(--border); border-radius: 999px; padding: 0.3rem 0.75rem;
      font-size: 0.8rem; cursor: pointer; background: var(--bg-secondary); transition: all 0.15s ease; }
    .chip:hover { border-color: var(--accent); }
    .chip.selected { border-color: var(--selected-border); background: var(--selected-bg); color: var(--accent); font-weight: 600; }
```

- [ ] **Step 3: Add marker-reading wiring to helper.js**

Append, inside the IIFE just before `connect();`, a function that runs on load:

```js
  function applyPhaseMarker() {
    const marker = document.querySelector('[data-phase-marker]');
    const stepper = document.getElementById('phase-stepper');
    if (!stepper) return;
    stepper.querySelectorAll('.step').forEach(s => s.classList.remove('active'));
    const modeEl = document.getElementById('phase-mode');
    if (modeEl) modeEl.textContent = '';
    if (!marker) return;
    const phase = marker.dataset.phase;
    const mode = marker.dataset.mode;
    if (phase) {
      const step = stepper.querySelector('.step[data-step="' + phase + '"]');
      if (step) step.classList.add('active');
    }
    if (mode && modeEl) modeEl.textContent = mode;
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', applyPhaseMarker);
  } else {
    applyPhaseMarker();
  }
```

- [ ] **Step 4: Verify template still parses and classes exist**

Run:
```bash
node -e "const h=require('fs').readFileSync('brand-design/scripts/frame-template.html','utf8'); for (const c of ['phase-stepper','gallery','gallery-item','chip','chip-row','phase-mode']) if(!h.includes(c)) throw new Error('missing '+c); if(!h.includes('<!-- CONTENT -->')) throw new Error('lost content placeholder'); console.log('frame-template.html OK');"
```
Expected: `frame-template.html OK`

- [ ] **Step 5: Re-run helper test (unaffected)**

Run: `node brand-design/scripts/helper.test.cjs`
Expected: `helper.test.cjs: all assertions passed`

- [ ] **Step 6: Commit**

```bash
git add brand-design/scripts/frame-template.html brand-design/scripts/helper.js
git commit -m "feat(brandy): phase stepper, gallery, and chip styles in template"
```

---

### Task 3: End-to-end fixture check of grouped selection

A throwaway integration fixture proving a real screen wraps + carries groups. Fixture is
committed under a `fixtures/` dir so the check is repeatable.

**Files:**
- Create: `brand-design/scripts/fixtures/mix-and-match.html`
- Create: `brand-design/scripts/fixtures/check-fixture.cjs`

**Interfaces:**
- Consumes: `frame-template.html` wrapping behavior (mirrors `server.cjs` `wrapInFrame` +
  `helperInjection`), Task 1/2 classes and markers.

- [ ] **Step 1: Write the fixture content fragment**

Create `brand-design/scripts/fixtures/mix-and-match.html`:

```html
<div data-phase-marker data-phase="develop" data-mode="diverge" hidden></div>
<h2>Pick a palette and a type pairing</h2>
<p class="subtitle">Mix and match across directions.</p>
<div class="section">
  <div class="label">Palette</div>
  <div class="chip-row">
    <span class="chip" data-group="palette" data-choice="palette-a" data-label="A" onclick="toggleSelect(this)">A · Warm</span>
    <span class="chip" data-group="palette" data-choice="palette-b" data-label="B" onclick="toggleSelect(this)">B · Cool</span>
  </div>
</div>
<div class="section">
  <div class="label">Type</div>
  <div class="chip-row">
    <span class="chip" data-group="type" data-choice="type-a" data-label="A" onclick="toggleSelect(this)">A · Serif</span>
    <span class="chip" data-group="type" data-choice="type-b" data-label="B" onclick="toggleSelect(this)">B · Grotesk</span>
  </div>
</div>
```

- [ ] **Step 2: Write the check that wrapping + summary work together**

Create `brand-design/scripts/fixtures/check-fixture.cjs`:

```js
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const dir = path.join(__dirname, '..');
const frame = fs.readFileSync(path.join(dir, 'frame-template.html'), 'utf-8');
const fragment = fs.readFileSync(path.join(__dirname, 'mix-and-match.html'), 'utf-8');

// mirror server.cjs wrapInFrame
const wrapped = frame.replace('<!-- CONTENT -->', fragment);
assert.ok(wrapped.includes('data-phase-marker'), 'marker present after wrap');
assert.ok(wrapped.includes('id="phase-stepper"'), 'stepper present');
assert.ok(wrapped.includes('data-group="palette"'), 'palette group present');
assert.ok(wrapped.includes('data-group="type"'), 'type group present');

// exercise the pure summary with the fixture's intended composite pick (palette B + type A)
const code = fs.readFileSync(path.join(dir, 'helper.js'), 'utf-8');
const window = {};
const fn = new Function('window', 'document', 'WebSocket', 'setTimeout', code);
fn(window, { addEventListener() {}, getElementById() { return null; }, querySelector() { return null; } },
   function(){ this.send=()=>{}; }, () => {});
assert.strictEqual(
  window.brandy.computeSelectionSummary([{ group: 'palette', label: 'B' }, { group: 'type', label: 'A' }]),
  'Palette: B · Type: A'
);
console.log('check-fixture.cjs: OK');
```

- [ ] **Step 3: Run the check**

Run: `node brand-design/scripts/fixtures/check-fixture.cjs`
Expected: `check-fixture.cjs: OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/scripts/fixtures/
git commit -m "test(brandy): fixture proving grouped mix-and-match selection wraps and summarizes"
```

---

### Task 4: Reframe SKILL.md into four phases + co-create loop

Rewrites the orchestration to the double-diamond, documents the shared co-create loop, wires phase markers, and threads context-detection into finishing.

**Files:**
- Modify: `brand-design/skills/bootstrap/SKILL.md`

- [ ] **Step 1: Rewrite the Overview + Checklist**

Replace the `## Overview` and `## Checklist` sections so the workflow is described as two
diamonds / four phases with gates. New checklist:

```markdown
## Checklist

Complete these phases in order. Each diamond closes with an explicit user sign-off gate.

1. **Detect context** — existing codebase vs greenfield (carry result to finishing)
2. **Start preview server** — launch the visual companion
3. **Diamond 1 · Discover (diverge)** — run clarifier to explore the problem & brand space widely
4. **Diamond 1 · Define (converge)** — run strategist; co-create candidate identities → one approved strategy → **gate**
5. **Diamond 2 · Develop (diverge/converge)** — run creative-director (visual directions) then designer (mockups) via the co-create loop
6. **Diamond 2 · Deliver (converge)** — run architect (systematize tokens) then integrator (finish) → **gate**
7. **Stop preview server** — clean up
```

- [ ] **Step 2: Add the shared co-create loop section**

Insert a new `## Co-Create Divergence Loop` section (before `## Process`) documenting the
five steps verbatim from the spec (Seed → Riff → Signal → Converge → Gate), and stating
that Discover exploration, visual directions, and mockups all use it, with no fixed option
count and no capped rounds.

- [ ] **Step 3: Rewrite the Process steps to the four phases**

Replace steps 4–8 of the old Process with phase-oriented subsections (Discover, Define,
Develop, Deliver). Each references the co-create loop where divergent. Add explicit gate
prompts at the end of Define and Deliver, e.g.:

```markdown
**Gate (end of Diamond 1):** Present the synthesized brand strategy and ask:
"Does this brand identity feel right to lock in before we move to visual design?"
Do not proceed to Diamond 2 until the user confirms.
```

- [ ] **Step 4: Wire phase markers into browser writes**

In the Visual Companion Reference section, document that every content fragment must begin
with a hidden marker so the header stepper reflects state:

```markdown
Begin each screen fragment with a phase marker so the header stepper updates:
`<div data-phase-marker data-phase="develop" data-mode="diverge" hidden></div>`
- `data-phase`: `discover` | `define` | `develop` | `deliver`
- `data-mode`: `diverge` | `converge` (omit for neutral)
```

Also add `.gallery`, `.gallery-item`, `.chip`, `.chip-row` to the "Available CSS classes"
list, and document `data-group` for mix-and-match (single-select within each group).

- [ ] **Step 5: Add finishing branch to the Deliver step**

In the Deliver subsection, document the three-way finish (patch / generate+guide /
greenfield) and that the integrator asks per-run when a stack was detected in step 1.
Point to Task 8's integrator behavior.

- [ ] **Step 6: Verify structure**

Run:
```bash
node -e "const s=require('fs').readFileSync('brand-design/skills/bootstrap/SKILL.md','utf8'); for(const t of ['Co-Create Divergence Loop','Discover','Define','Develop','Deliver','data-phase-marker','data-group','Gate']) if(!s.includes(t)) throw new Error('missing '+t); console.log('SKILL.md OK');"
```
Expected: `SKILL.md OK`

- [ ] **Step 7: Commit**

```bash
git add brand-design/skills/bootstrap/SKILL.md
git commit -m "feat(brandy): reframe bootstrap orchestration into double-diamond with co-create loop"
```

---

### Task 5: Rewrite Diamond-1 agents (clarifier, strategist)

**Files:**
- Modify: `brand-design/agents/clarifier.md`
- Modify: `brand-design/agents/brand-strategist.md`

- [ ] **Step 1: Rewrite clarifier as Discover (diverge)**

In `clarifier.md`, reframe the bootstrap-mode Process so the goal is to **explore the
problem and brand space widely** — user & their job-to-be-done, emotional territory,
competitors/adjacent brands, what the brand could stand for — not only extract facts.
Keep codebase detection. Remove the hard "max 3 rounds" cap language in favor of
"explore until the space is well understood, then hand a rich problem framing to Define."
Keep the structured output but add an "explored territory / open tensions" section.

- [ ] **Step 2: Rewrite strategist as Define (converge)**

In `brand-strategist.md`, rewrite the Process to use the co-create loop: seed 2–3 distinct
**candidate identities/positionings**, riff and expand on demand, then converge (pick +
mix-and-match) into one approved strategy. Add the Diamond-1 gate language: present the
synthesized strategy and get explicit lock-in before visual work.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const c=require('fs').readFileSync('brand-design/agents/clarifier.md','utf8'),s=require('fs').readFileSync('brand-design/agents/brand-strategist.md','utf8'); if(!/Discover|explore/i.test(c)) throw new Error('clarifier not reframed'); if(!/co-create|candidate|converge/i.test(s)) throw new Error('strategist not reframed'); console.log('diamond-1 agents OK');"
```
Expected: `diamond-1 agents OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/agents/clarifier.md brand-design/agents/brand-strategist.md
git commit -m "feat(brandy): recast clarifier/strategist as Discover/Define phases"
```

---

### Task 6: Rewrite Diamond-2 develop agents (creative-director, designer)

**Files:**
- Modify: `brand-design/agents/creative-director.md`
- Modify: `brand-design/agents/designer.md`

- [ ] **Step 1: Rewrite creative-director for co-create + mix-and-match**

Replace the "Develop 2-3 creative directions" one-shot with the co-create loop: seed
distinct visual directions, riff/expand with no cap, then converge via **mix-and-match**
(user grafts palette/type/logo across directions into one synthesized identity). Document
writing screens with the phase marker (`data-phase="develop"`), the `.gallery` for
comparison, and `data-group` chips (`palette`, `type`, `accent`, `logo`) for grafting.

- [ ] **Step 2: Rewrite designer for co-create mockups**

In `designer.md`, reframe so mockups are produced via the co-create loop: seed a few
mockup treatments of the key screens, riff/expand, converge to one. Reference the phase
marker (`data-phase="develop" data-mode="diverge"` then `converge`) and `.gallery`.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const cd=require('fs').readFileSync('brand-design/agents/creative-director.md','utf8'),d=require('fs').readFileSync('brand-design/agents/designer.md','utf8'); if(!/data-group|mix-and-match/i.test(cd)) throw new Error('creative-director missing mix-and-match'); if(!/co-create|gallery/i.test(d)) throw new Error('designer not reframed'); console.log('diamond-2 develop agents OK');"
```
Expected: `diamond-2 develop agents OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/agents/creative-director.md brand-design/agents/designer.md
git commit -m "feat(brandy): recast creative-director/designer as Develop co-create phase"
```

---

### Task 7: Reframe architect as Deliver-systematize

**Files:**
- Modify: `brand-design/agents/design-system-architect.md`

- [ ] **Step 1: Add Deliver-phase framing**

In `design-system-architect.md`, add a short framing line that this agent opens the
**Deliver** phase (converge) — systematizing the synthesized identity into tokens and
components before the integrator finishes. Note screens should carry
`data-phase="deliver"`. No behavioral change to token/component output.

- [ ] **Step 2: Verify**

Run: `grep -iq "deliver" brand-design/agents/design-system-architect.md && echo "architect OK"`
Expected: `architect OK`

- [ ] **Step 3: Commit**

```bash
git add brand-design/agents/design-system-architect.md
git commit -m "feat(brandy): frame architect as Deliver-systematize phase"
```

---

### Task 8: Finishing branch in the integrator

**Files:**
- Modify: `brand-design/agents/design-system-integrator.md`

**Interfaces:**
- Consumes: context-detection result from SKILL.md step 1 (existing stack vs greenfield),
  and `analyze-codebase.sh` output.

- [ ] **Step 1: Rewrite the Process with the three-way finish**

Replace the integrator Process so it:
1. Reads the context-detection result.
2. **If an existing stack was detected**, asks the user per-run:
   - **A) Patch the codebase directly** — merge tokens into detected `tailwind.config` /
     theme / CSS-var files, map tokens to existing component names where detectable, write
     `MIGRATION.md` (old → new mapping); `brand/` stays the source of truth.
   - **B) Generate output + guide** — write standalone `brand/` in formats matching the
     detected stack plus `INTEGRATION.md` (step-by-step wiring); never touches existing files.
3. **If greenfield**, write the `brand/` directory as today.

Document both new artifacts (`MIGRATION.md`, `INTEGRATION.md`) and add `Bash`/`Edit`
expectations for path A (it edits existing files). Ensure the agent's `tools` frontmatter
includes `Edit` (add it; it currently lists `Read, Write, Bash, Glob`).

- [ ] **Step 2: Update the output-structure docs**

Add the conditional artifacts to the documented output (MIGRATION.md for path A,
INTEGRATION.md for path B) alongside the existing `brand/` tree for greenfield.

- [ ] **Step 3: Verify**

Run:
```bash
node -e "const i=require('fs').readFileSync('brand-design/agents/design-system-integrator.md','utf8'); for(const t of ['MIGRATION.md','INTEGRATION.md','Patch','greenfield','Edit']) if(!i.includes(t)) throw new Error('missing '+t); console.log('integrator OK');"
```
Expected: `integrator OK`

- [ ] **Step 4: Commit**

```bash
git add brand-design/agents/design-system-integrator.md
git commit -m "feat(brandy): three-way finishing branch (patch / generate+guide / greenfield)"
```

---

### Task 9: Update README to the double-diamond flow

**Files:**
- Modify: `brand-design/README.md`

- [ ] **Step 1: Rewrite the flow description**

Update the `/brandy:bootstrap` **Flow** list to the double-diamond (Discover/Define →
Develop/Deliver) with the co-create + mix-and-match description, and add a **Finishing**
subsection covering the three modes (patch existing / generate+guide / greenfield).

- [ ] **Step 2: Verify**

Run:
```bash
node -e "const r=require('fs').readFileSync('brand-design/README.md','utf8'); for(const t of ['Discover','Develop','mix-and-match','greenfield']) if(!r.includes(t)) throw new Error('missing '+t); console.log('README OK');"
```
Expected: `README OK`

- [ ] **Step 3: Commit**

```bash
git add brand-design/README.md
git commit -m "docs(brandy): describe double-diamond flow and finishing modes"
```

---

### Task 10: Full-suite verification pass

- [ ] **Step 1: Run all automated checks**

Run:
```bash
node brand-design/scripts/helper.test.cjs && \
node brand-design/scripts/fixtures/check-fixture.cjs && \
node -e "const h=require('fs').readFileSync('brand-design/scripts/frame-template.html','utf8'); if(!h.includes('<!-- CONTENT -->')) throw new Error('content placeholder lost'); console.log('template placeholder intact')"
```
Expected: all three succeed.

- [ ] **Step 2: Confirm marketplace registration unchanged / correct**

Run: `grep -n "brandy" .claude-plugin/marketplace.json`
Expected: brandy entry present (no registration change needed — this is an in-place edit).

- [ ] **Step 3: Final self-review against the spec**

Manually confirm each spec success criterion maps to a task (documented in this plan's
Self-Review). Fix any gap inline.

## Self-Review

**Spec coverage:**
- Double-diamond workflow with gates → Task 4 (SKILL.md), Tasks 5–8 (agents).
- Co-create loop (no cap) → Task 4 (documented once), Tasks 5–6 (referenced by agents).
- Mix-and-match convergence → Task 1 (helper), Task 2 (chips/gallery), Task 6 (creative-director), Task 3 (fixture proof).
- Phase stepper via hidden marker → Task 2 (stepper + reader), Task 4 (agents write markers).
- `.gallery` → Task 2.
- Ask-per-run finishing (patch / generate+guide / greenfield) → Task 8, wired in Task 4, documented in Task 9.
- Legacy selection preserved → Task 1 (Step 5 grep + test asserts ungrouped strings).
- Out-of-scope respected: no `generate` skill / export scripts / WS protocol edits; no new agents.

**Placeholder scan:** No TBD/TODO; all code steps carry real content.

**Type consistency:** `computeSelectionSummary(groups)` signature is identical across Tasks 1 and 3; `toggleSelect(el)` and `data-group` usage consistent across Tasks 1, 2, 3, 6.
