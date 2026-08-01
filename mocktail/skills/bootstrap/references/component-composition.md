# Component composition — build on the foundations

The output is a set of **personality-fit components**, not a fork of LAN-UI. Compose new
components from the LAN foundations and let `--lan-*` carry the identity.

## Doctrine

- **Compose, don't reinvent.** Build `BrandHero`, `FeatureGrid`, `PricingCard`, `CTASection`,
  etc. out of `LANPage`, `LANHeader`, `LANText`, `LANButton`, `LANCard`, `LANGrid`,
  `LANRow`/`LANColumn`, `LANBadge`, `LANImage`, `LANForm` + fields, …
- **Import the package, not the source.** Always `import { … } from "@dylan/lan-ui"` so the
  component is portable into the scaffolded target. (Storybook resolves that to local source
  via the alias in `.storybook/main.ts`.)
- **No hard-coded style.** Color, radius, spacing, and type come from `--lan-*` (via the LAN
  components' own props/tokens). If you catch yourself writing a hex or px for anything
  brand-bearing, route it through a token instead.
- **Props for structure, tokens for skin.** Use LAN component props (`variant`, `tone`,
  `level`, `gap`, `columns`, …) for layout/semantics; the theme handles appearance.

## Real API quick reference (from `src/index.ts`)

- `LANText` — `as` (`h1`|`p`|`span`|…), `variant` (`display`|`h1`|`h2`|`h3`|`body`|`small`|
  `label`), `weight` (`bold`|`semibold`|…), `tone` (`muted`|`subtle`|`accent`).
- `LANHeader` — section header: `level`, `title`, `subtitle`. (Nav/brand goes in `LANPage`'s
  `nav` prop, not here.)
- `LANPage` — `nav` (ReactNode) + children. `LANButton` — `variant`, `size`. `LANCard` —
  `interactive`. `LANGrid` — `columns`, `min`, `gap`. `LANRow`/`LANColumn` — `gap`, `align`,
  `wrap`. `LANBadge` — `tone`.

## Worked example — a personality-fit hero

```tsx
import { LANColumn, LANRow, LANText, LANButton, LANBadge } from "@dylan/lan-ui";

export function BrandHero({ eyebrow, title, subtitle, primary, secondary }: {
  eyebrow?: string; title: string; subtitle: string; primary: string; secondary?: string;
}) {
  return (
    <LANColumn gap="md" align="start">
      {eyebrow && <LANBadge tone="accent">{eyebrow}</LANBadge>}
      <LANText as="h1" variant="display" weight="bold">{title}</LANText>
      <LANText as="p" variant="h3" tone="muted">{subtitle}</LANText>
      <LANRow gap="sm" wrap>
        <LANButton variant="primary">{primary}</LANButton>
        {secondary && <LANButton variant="secondary">{secondary}</LANButton>}
      </LANRow>
    </LANColumn>
  );
}
```

Nothing here is styled directly — the accent, type, radius, and spacing all follow the
theme, so `BrandHero` looks different (but coherent) under every design system.

## When a foundation can't do it → log a gap

If the design genuinely needs something the foundations can't express — a variant that
doesn't exist, a prop that isn't there, a missing primitive, a token the contract lacks —
**stop**. Do not hack around it with off-token markup. Record it per
`gap-spec-template.md` in the project's `lan-ui-gaps.md`, and use the closest foundation in
the meantime. Those gaps are the contribution list back to LAN-UI.
