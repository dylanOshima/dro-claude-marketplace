// Studio smoke test. Uses the vendored lan-ui's playwright. Requires a running Storybook
// serving the studio same-origin (start it with scripts/bootstrap.mjs first).
// Usage: GDS_ORIGIN=http://localhost:6006 node gen-design-system/test/studio.smoke.mjs
import { createRequire } from "node:module";
import assert from "node:assert/strict";

// Use the vendored lan-ui's playwright (CommonJS) without adding it as a plugin dep.
const require = createRequire(import.meta.url);
const { chromium } = require("../vendor/lan-ui/node_modules/playwright");

const origin = process.env.GDS_ORIGIN || "http://localhost:6006";
const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: 1200, height: 800 } });
  await page.goto(`${origin}/studio.html`, { waitUntil: "load" });

  // both preview iframes point at a real story
  await page.waitForFunction(() => {
    const fs = [document.getElementById("fd"), document.getElementById("fm")];
    return fs.every((f) => f && f.src.includes("/iframe.html"));
  }, { timeout: 20000 });
  const storyFrames = page.frames().filter((f) => f.url().includes("/iframe.html"));
  assert.ok(storyFrames.length >= 2, `expected 2 story iframes, got ${storyFrames.length}`);

  // changing the accent control injects --lan-accent into the story's :root (live)
  await page.locator("#controls input[type=color]").first().evaluate((el) => {
    el.value = "#ff0000";
    el.dispatchEvent(new Event("input", { bubbles: true }));
  });
  const target = storyFrames[0];
  await target.waitForFunction(
    () => getComputedStyle(document.documentElement).getPropertyValue("--lan-accent").trim().toLowerCase() === "#ff0000",
    { timeout: 10000 },
  );

  console.log("studio smoke: PASS");
} finally {
  await browser.close();
}
