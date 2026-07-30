---
name: gen-design-system
description: This skill should be used when the user asks to "generate a design system", "create a design system for my app", "personalize LAN-UI", "brand my LAN-UI app", or invokes /gen-design-system. Interviews the user, previews a live LAN-UI design system on real components (web + mobile), then scaffolds the current project.
---

# gen-design-system

Take the user from a short interview to a unique, personalized **LAN-UI design system** —
previewed live on the real components (web + mobile) — then scaffold the current project
folder with it (LAN-UI wired in as a dependency).

A LAN design system is a block of `--lan-*` token overrides plus a set of personality-fit
components (built on the LAN foundations) and a logo. This skill produces all three, keeps
the user in a live loop, and materializes the result into their project.

`${CLAUDE_PLUGIN_ROOT}` is this plugin's dir. The vendored rendering engine is at
`${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui`. The target project is the user's current directory.

## Checklist

Create a todo per phase and complete them in order:

1. Bootstrap the studio
2. Interview (≤5 adaptive rounds)
3. Propose 2–3 starter directions
4. Studio: refine tokens + compose components & logo (+ log gaps)
5. Capture the final theme
6. Scaffold the project
7. Export proofs + wrap up

## Phase 1 — Bootstrap

Run:
```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs
```
Parse the JSON it prints: `{ origin, storybookPid, studioUrl }`. Save `origin` and
`studioUrl` — the port is chosen dynamically (it will not reuse a foreign Storybook). If it
exits non-zero on `npm ci`, surface the error and stop. Tell the user to open `studioUrl` in
their browser; they'll watch the design system evolve there.

## Phase 2 — Interview (≤5 adaptive rounds)

Ask **one focused question at a time**. Start minimal; only ask another round when an answer
opens a real gap. **Stop as soon as you have enough — never pad to 5.** Cover:
- Product & audience (one line each).
- Platform emphasis (web / mobile / both).
- Personality — a few adjectives (e.g. "warm, editorial" or "sharp, modern, technical").
- Hard brand inputs — brand color(s), required fonts, and whether they have a logo or need one.
- Key surfaces/components the project needs (e.g. marketing landing, pricing, dashboard, article).

## Phase 3 — Propose 2–3 starter directions

Translate the interview into 2–3 complete starter directions. Each is a **control-state
object** whose keys are `CONTROLS` ids from `${CLAUDE_PLUGIN_ROOT}/lib/tokens.mjs`
(`base`, `accent`, `fontSans`, `fontDisplay`, `fontMono`, `roundness`, `buttonPill`,
`density`, `success`, `warning`, `danger`, `info`), plus a one-line rationale and a logo
concept. Use `references/token-map.md` and keep every direction WCAG-AA (`references/aa-contrast.md`).

Write them so the studio can offer them:
```json
[
  { "name": "Warm editorial", "controls": { "base": "light", "accent": "#9c3f6a", "fontDisplay": "Display serif", "roundness": 14, "density": "comfortable" } },
  { "name": "Sharp modern",   "controls": { "base": "dark",  "accent": "#7aa2ff", "roundness": 6, "density": "compact" } }
]
```
to `${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public/starters.json`. They appear in the
studio's **Starter** dropdown. Describe each direction to the user in one line.

## Phase 4 — Studio: refine + compose

The user refines tokens live (controls inject `--lan-*` into the real components on web +
mobile). In parallel, **you** build the personality-fit layer, following
`references/component-composition.md` and `references/logo-guidance.md`:

- Author the logo SVG variants and personality-fit components (`BrandHero`, etc.) into
  `${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated/` — components import `@dylan/lan-ui`.
- Rewrite `studio/generated/gds-project.stories.tsx` to compose them into the project page
  (keep `title: "Examples/GDS Project"` so the studio's **Project** page shows them). Put the
  logo in the `LANPage` `nav` slot.
- Storybook hot-reloads; the studio updates. Iterate with the user.
- Whenever a foundation genuinely can't express the design, log a gap to the project's
  `lan-ui-gaps.md` per `references/gap-spec-template.md` (don't hack around the contract).

## Phase 5 — Capture the final theme

When the user is happy, get the final `--lan-*` block:
- If `${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated/theme.css` exists (written by the
  studio's Save), use it.
- Otherwise ask the user to click **Copy theme CSS** and paste it; write it to
  `studio/generated/theme.css`.

This file is the `:root { --lan-* }` block that becomes the project's theme.

## Phase 6 — Scaffold the project

```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.mjs \
  --target "$PWD" \
  --theme  "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated/theme.css" \
  --generated "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated"
```
It detects the target: empty → scaffolds a minimal Vite + React 19 + TS app; existing
framework (Next/Vite) → integrates without touching existing config. It wires LAN-UI in as a
vendored tarball, writes `src/styles/theme.css` (imported after `@dylan/lan-ui/styles.css`),
and copies the generated components, logo, and docs. Also copy `design-system.md` and
`lan-ui-gaps.md` into `studio/generated/` before this step so scaffold picks them up.

## Phase 7 — Export proofs + wrap up

```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/export-proofs.mjs --target "$PWD" --origin "<origin>"
```
Renders the project page at desktop + mobile with the final theme injected, into
`docs/design-system/preview/`.

Then tell the user:
- What landed (theme, components, logo, `design-system.md`, `lan-ui-gaps.md`, preview proofs).
- Next steps: `npm install && npm run dev`.
- That `lan-ui-gaps.md` is a PR-ready contribution list for the LAN-UI library.
