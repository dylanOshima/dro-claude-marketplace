// Studio smoke test. Uses the vendored lan-ui's playwright. Requires a running Storybook
// serving the studio same-origin (start it with scripts/bootstrap.mjs first).
// Usage: GDS_ORIGIN=http://localhost:6007 node gen-design-system/test/studio.smoke.mjs
import { createRequire } from "node:module";
import assert from "node:assert/strict";
import { writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";

const require = createRequire(import.meta.url);
const { chromium } = require("../vendor/lan-ui/node_modules/playwright");
const HERE = path.dirname(fileURLToPath(import.meta.url));
const PUB = path.resolve(HERE, "..", "vendor", "lan-ui", "studio-public");
const origin = process.env.GDS_ORIGIN || "http://localhost:6006";

// Drive the design the way Claude does: write theme.css (no controls in the studio).
writeFileSync(path.join(PUB, "theme.css"), ":root { --lan-accent: #ff0000; }\n");

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: 1400, height: 900 } });
  await page.goto(`${origin}/studio.html`, { waitUntil: "load" });

  // a preview iframe loads a real story
  await page.waitForFunction(() => {
    const f = document.querySelector("#stage iframe");
    return f && f.src.includes("/iframe.html");
  }, { timeout: 20000 });
  const storyFrames = page.frames().filter((f) => f.url().includes("/iframe.html"));
  assert.ok(storyFrames.length >= 1, `expected a preview iframe, got ${storyFrames.length}`);

  // theme.css is polled and injected into the story's :root (file-driven, live)
  await storyFrames[0].waitForFunction(
    () => getComputedStyle(document.documentElement).getPropertyValue("--lan-accent").trim().toLowerCase() === "#ff0000",
    { timeout: 10000 },
  );

  // the layout selector changes how many screens are shown
  await page.selectOption("#layout", "web-screens");
  await page.waitForFunction(() => document.querySelectorAll("#stage .frame").length === 3, { timeout: 10000 });

  console.log("studio smoke: PASS");
} finally {
  await browser.close();
}
