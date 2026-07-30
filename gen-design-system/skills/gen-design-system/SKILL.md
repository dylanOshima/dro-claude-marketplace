---
name: gen-design-system
description: This skill should be used when the user asks to "generate a design system", "create a design system for my app", "personalize LAN-UI", "brand my LAN-UI app", or invokes /gen-design-system. Interviews the user, previews a live LAN-UI design system on real components (web + mobile), then scaffolds the current project.
---

# gen-design-system

Take the user from a short interview to a unique, personalized **LAN-UI design system** —
previewed live on the real components (web + mobile) — then scaffold the current project
folder with it (LAN-UI wired in as a dependency).

A LAN design system is a block of `--lan-*` token overrides plus a set of personality-fit
components (built on the LAN foundations) and a logo. This skill produces all three.

**You drive the studio; there are no user controls.** You shape the design by writing files;
the studio is a live viewer that reflects them:
- `studio-public/theme.css` — the `:root { --lan-* }` block. The studio injects it into
  **every** previewed screen (web + mobile), live-polled, so edits appear within ~1.5s.
- `studio-public/panel.html` — the studio's entire **left column is yours**. Write whatever
  helps the user follow along: the palette, the current direction, AA results, what's next.
- `studio/generated/…` — generated components, logo, and the project-preview story
  (Storybook hot-reloads them).

The studio's top toolbar lets the user choose a **layout**: Web + Mobile, Web · single,
Web · screens (Project/Landing/Article), Mobile · single, Mobile · screens.

`${CLAUDE_PLUGIN_ROOT}` is this plugin's dir; the vendored engine is at
`${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui` (call its studio-public `${PUB}` below). The target
project is the user's current directory.

## Checklist

Create a todo per phase and complete them in order:

1. Bootstrap the studio
2. Interview (≤5 adaptive rounds)
3. Propose 2–3 starter directions
4. Drive the design (theme + components & logo + panel), log gaps
5. Scaffold the project
6. Export proofs + wrap up

## Phase 1 — Bootstrap

Run `node ${CLAUDE_PLUGIN_ROOT}/scripts/bootstrap.mjs`; parse the JSON
`{ origin, storybookPid, studioUrl }`. The port is chosen dynamically (it won't reuse a
foreign Storybook). If it exits non-zero on `npm ci`, surface the error and stop. Tell the
user to open `studioUrl`. Let `PUB=${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public`.

## Phase 2 — Interview (≤5 adaptive rounds)

Ask **one focused question at a time**; start minimal, ask another round only when an answer
opens a real gap, and **stop as soon as you have enough — never pad to 5.** Cover: product &
audience; platform emphasis; personality (a few adjectives); hard brand inputs (colors,
fonts, existing logo or need one); and the key surfaces/components the project needs.

## Phase 3 — Propose 2–3 starter directions

Translate the interview into 2–3 complete directions (color + font + radii + density +
component tokens), each WCAG-AA (see `references/token-map.md`, `references/aa-contrast.md`).
Describe them in chat and lay them out visually by writing `$PUB/panel.html`. Write the
recommended one to `$PUB/theme.css` so it renders live, and let the user react and pick.

## Phase 4 — Drive the design

Iterate with the user watching the studio:
- **Tokens:** edit `$PUB/theme.css` (the `:root { --lan-* }` block). It injects into every
  previewed screen live. Verify AA with `lib/tokens.mjs` `contrastRatio`/`passesAA` — never
  ship a failing pair (`references/aa-contrast.md`).
- **Components & logo:** per `references/component-composition.md` and
  `references/logo-guidance.md`, author personality-fit components (importing `@dylan/lan-ui`)
  and the logo into `${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated/`, and rewrite
  `studio/generated/gds-project.stories.tsx` to compose them (keep `title: "Examples/GDS
  Project"`; put the logo in the `LANPage` `nav`). Storybook hot-reloads.
- **Panel:** keep `$PUB/panel.html` current — palette swatches, chosen direction, AA
  readout, and the next step — so the left column always reflects where things stand.
- **Gaps:** whenever a foundation genuinely can't express the design, log it to the project's
  `lan-ui-gaps.md` per `references/gap-spec-template.md` (don't hack around the contract).

Suggest the user switch layouts (Web + Mobile / screens / single) to check the design across
form factors. The final `$PUB/theme.css` is the design system's theme.

## Phase 5 — Scaffold the project

Also write `design-system.md` and `lan-ui-gaps.md` into `studio/generated/`, then:
```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/scaffold.mjs \
  --target "$PWD" \
  --theme  "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio-public/theme.css" \
  --generated "${CLAUDE_PLUGIN_ROOT}/vendor/lan-ui/studio/generated"
```
Empty dir → minimal Vite + React 19 + TS app; existing framework (Next/Vite) → integrate
without touching config. Wires LAN-UI in as a vendored tarball, writes `src/styles/theme.css`
(imported after `@dylan/lan-ui/styles.css`), and copies components, logo, and docs.

## Phase 6 — Export proofs + wrap up

```bash
node ${CLAUDE_PLUGIN_ROOT}/scripts/export-proofs.mjs --target "$PWD" --origin "<origin>"
```
Renders the project page at desktop + mobile with the final theme into
`docs/design-system/preview/`. Then tell the user what landed (theme, components, logo,
`design-system.md`, `lan-ui-gaps.md`, proofs), the next steps (`npm install && npm run dev`),
and that `lan-ui-gaps.md` is a PR-ready contribution list for the LAN-UI library.
