import type { Meta, StoryObj } from "@storybook/react";
import { LANPage, LANHeader, LANText, LANButton, LANCard, LANBadge, LANGrid, LANRow, LANColumn } from "@dylan/lan-ui";

// Seed project-preview page for the gen-design-system studio.
// bootstrap.mjs deploys this into vendor/lan-ui/studio/generated/; the skill later overwrites it
// with generated, personality-fit components composed for the user's project.
function GDSProject() {
  return (
    <LANPage
      nav={
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
          <LANText as="span" variant="h3" weight="bold">Your Brand</LANText>
          <LANRow gap="sm" align="center">
            <LANButton size="sm" variant="ghost">Sign in</LANButton>
            <LANButton size="sm">Get started</LANButton>
          </LANRow>
        </div>
      }
    >
      <LANColumn gap="xl">
        <LANColumn gap="md" align="start">
          <LANRow gap="sm">
            <LANBadge tone="accent">new</LANBadge>
            <LANBadge tone="success">live preview</LANBadge>
          </LANRow>
          <LANText as="h1" variant="display" weight="bold">A design system, live.</LANText>
          <LANText as="p" variant="h3" tone="muted">
            Edit tokens in the studio — these real LAN components react instantly, on web and mobile.
          </LANText>
          <LANRow gap="sm" wrap>
            <LANButton variant="primary">Primary action</LANButton>
            <LANButton variant="secondary">Secondary</LANButton>
          </LANRow>
        </LANColumn>

        <LANColumn gap="md">
          <LANHeader level={2} title="Composed on foundations" subtitle="Built from LAN primitives, themed by --lan-*" />
          <LANGrid columns={3} min="15rem" gap="md">
            {["Tokens", "Components", "Logo"].map((t) => (
              <LANCard key={t} interactive>
                <LANColumn gap="xs">
                  <LANText as="h3" variant="h3">{t}</LANText>
                  <LANText tone="muted">Personality-fit and portable into your project.</LANText>
                </LANColumn>
              </LANCard>
            ))}
          </LANGrid>
        </LANColumn>
      </LANColumn>
    </LANPage>
  );
}

const meta: Meta = { title: "Examples/GDS Project", parameters: { layout: "fullscreen" } };
export default meta;
type Story = StoryObj;
export const Page: Story = { name: "GDS Project", render: () => <GDSProject /> };
