# Token map

A LAN design system **is** a block of `--lan-*` overrides in `:root`. The contract lives
in `vendor/lan-ui/src/styles.css`. Override tokens in `:root`; per-component tokens
restyle the whole fleet at once. Never invent tokens — only set ones defined below.

## Studio controls → tokens

The studio exposes the identity-defining levers. Each control (see `lib/tokens.mjs`
`CONTROLS`) writes one or more tokens:

| Control | Tokens it sets |
|---|---|
| Base (light/dark) | full neutral layer: `--lan-bg`, `--lan-surface`, `--lan-surface-raised`, `--lan-surface-sunken`, `--lan-text`, `--lan-text-muted`, `--lan-text-subtle`, `--lan-border`, `--lan-border-strong`, `--lan-nav-bg` (from `BASE_PRESETS`) |
| Accent | `--lan-accent`, and derived `--lan-accent-hover`, `--lan-on-accent` (auto-contrast), `--lan-focus` |
| Body / Display / Mono font | `--lan-font-sans` / `--lan-font-display` / `--lan-font-mono` (from `FONT_STACKS`) |
| Roundness | `--lan-radius-sm/md/lg` (proportional) |
| Pill buttons | `--lan-button-radius` → `--lan-radius-pill` |
| Density | `--lan-card-pad`, `--lan-page-gutter` |
| Success/Warning/Danger/Info | `--lan-success` / `--lan-warning` / `--lan-danger` / `--lan-info` |

Anything not exposed as a control is reachable through the studio's **raw `--lan-*`**
textarea, or by writing it straight into the exported `theme.css`.

## The full contract (reference)

**Color roles:** `--lan-bg`, `--lan-surface`, `--lan-surface-raised`, `--lan-surface-sunken`,
`--lan-overlay`, `--lan-text`, `--lan-text-muted`, `--lan-text-subtle`, `--lan-border`,
`--lan-border-strong`, `--lan-accent`, `--lan-accent-hover`, `--lan-on-accent`,
`--lan-success(-bg)`, `--lan-warning(-bg)`, `--lan-danger(-bg)`, `--lan-info(-bg)`, `--lan-focus`.

**Type:** ramp `--lan-text-xs … --lan-text-display`; `--lan-leading-*`; `--lan-weight-*`;
semantic roles `--lan-role-{display,h1,h2,h3,body,small,label}-{size,leading,weight}`;
fonts `--lan-font-sans|display|mono`.

**Space/shape/motion:** `--lan-space-0…9`, `--lan-pad-*`, `--lan-gap-*`, `--lan-page-gutter`,
`--lan-page-max`; `--lan-radius-sm|md|lg|pill`; `--lan-shadow-sm|md|overlay`;
`--lan-duration-*`, `--lan-ease-*`; `--lan-touch-target`; `--lan-z-*`.

**Per-component render tokens** (override to restyle a component fleet-wide, no library edit):
`--lan-page-bg`, `--lan-nav-bg`; `--lan-button-{radius,pad-x,pad-y,font,weight}`;
`--lan-card-{bg,pad,radius,border,shadow}`; `--lan-badge-radius`; `--lan-code-{bg,radius}`;
`--lan-menu-{bg,radius,item-hover}`; `--lan-modal-{bg,radius,backdrop}`;
`--lan-input-{bg,border,radius,focus}`; `--lan-field-gap`; `--lan-listbox-bg`,
`--lan-option-active`, `--lan-option-selected`; `--lan-list-*`; `--lan-tooltip-{bg,fg,radius}`;
`--lan-syntax-*` (LANCode highlighting — retune per code background).

**Rule of thumb:** define brand + neutrals + type + shape once at the role level; only reach
for per-component tokens when a component needs to diverge from the fleet (e.g. pill buttons
but standard cards).
