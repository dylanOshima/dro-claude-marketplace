// Render the project page at desktop + mobile with the final theme injected, and copy the
// PNGs into <target>/docs/design-system/preview/. Reuses the same --lan-* injection the
// studio uses (each viewport is a real browser viewport, so vw/clamp render correctly).
// Usage: export-proofs.mjs --target <dir> --origin http://localhost:6007 [--story <id>] [--theme <css>]
import { createRequire } from "node:module";
import { execFileSync } from "node:child_process";
import { readFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { cssToTheme } from "../lib/tokens.mjs";

const require = createRequire(import.meta.url);
const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const LAN = path.join(ROOT, "vendor", "lan-ui");

const args = Object.fromEntries(
  process.argv.slice(2).reduce((a, x, i, arr) => (x.startsWith("--") ? [...a, [x.slice(2), arr[i + 1]]] : a), []),
);
const target = path.resolve(args.target);
const origin = args.origin || "http://localhost:6006";
const story = args.story || "examples-gds-project--page";
const themePath = args.theme || path.join(LAN, "studio", "generated", "theme.css");
const theme = cssToTheme(readFileSync(themePath, "utf8"));

function loadChromium() {
  try {
    return require(path.join(LAN, "node_modules", "playwright")).chromium;
  } catch (e) {
    throw new Error(`playwright not found in the vendored lan-ui: ${e.message}`);
  }
}

async function shoot(chromium) {
  const dest = path.join(target, "docs", "design-system", "preview");
  mkdirSync(dest, { recursive: true });
  const views = [
    { name: "desktop-1280", width: 1280, height: 900 },
    { name: "mobile-390", width: 390, height: 860 },
  ];
  const browser = await chromium.launch();
  const written = [];
  try {
    for (const v of views) {
      const page = await browser.newPage({ viewport: { width: v.width, height: v.height }, deviceScaleFactor: 2 });
      await page.goto(`${origin}/iframe.html?id=${encodeURIComponent(story)}&viewMode=story`, { waitUntil: "load" });
      await page.evaluate((t) => {
        for (const [k, val] of Object.entries(t)) document.documentElement.style.setProperty(k, val);
      }, theme);
      await page.waitForTimeout(600);
      const out = path.join(dest, `${story}__${v.name}.png`);
      await page.screenshot({ path: out, fullPage: true });
      written.push(out);
      await page.close();
    }
  } finally {
    await browser.close();
  }
  return { proofs: dest, files: written };
}

let chromium;
try {
  chromium = loadChromium();
  console.log(JSON.stringify(await shoot(chromium)));
} catch (e) {
  // one-time browser install, then retry; non-fatal if it still fails
  try {
    execFileSync("npx", ["playwright", "install", "chromium"], { cwd: LAN, stdio: "ignore" });
    console.log(JSON.stringify(await shoot(loadChromium())));
  } catch {
    console.error(`Could not produce preview proofs: ${e.message}`);
    process.exit(1);
  }
}
