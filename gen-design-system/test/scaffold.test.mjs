import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, writeFileSync, mkdirSync, existsSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { scaffoldInto } from "../scripts/scaffold.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const LAN = path.resolve(HERE, "..", "vendor", "lan-ui");
const themeCss = ":root {\n  --lan-accent: #ff0000;\n}\n";

function generated() {
  const d = mkdtempSync(path.join(tmpdir(), "gen-"));
  mkdirSync(path.join(d, "components"));
  mkdirSync(path.join(d, "logo"));
  writeFileSync(path.join(d, "components", "BrandHero.tsx"), "export const BrandHero = () => null;\n");
  writeFileSync(path.join(d, "logo", "logo-full.svg"), "<svg/>");
  return d;
}

test("empty target → Vite app wired with dep + theme + components", () => {
  const target = mkdtempSync(path.join(tmpdir(), "tgt-"));
  scaffoldInto({ target, themeCss, generatedDir: generated(), lanDir: LAN });
  const pkg = JSON.parse(readFileSync(path.join(target, "package.json"), "utf8"));
  assert.match(pkg.dependencies["@dylan/lan-ui"], /^file:vendor\/.*\.tgz$/);
  assert.ok(existsSync(path.join(target, "src", "styles", "theme.css")));
  assert.ok(existsSync(path.join(target, "src", "components", "BrandHero.tsx")));
  assert.ok(existsSync(path.join(target, "src", "assets", "logo", "logo-full.svg")));
  assert.match(readFileSync(path.join(target, "src", "styles", "theme.css"), "utf8"), /--lan-accent: #ff0000/);
});

test("existing vite target → integrates without clobbering config", () => {
  const target = mkdtempSync(path.join(tmpdir(), "tgt-"));
  writeFileSync(path.join(target, "vite.config.ts"), "export default {}\n// keep me");
  writeFileSync(path.join(target, "package.json"), JSON.stringify({ name: "x", dependencies: {} }));
  mkdirSync(path.join(target, "src"));
  writeFileSync(path.join(target, "src", "index.css"), "/* existing */\n");
  scaffoldInto({ target, themeCss, generatedDir: generated(), lanDir: LAN });
  assert.match(readFileSync(path.join(target, "vite.config.ts"), "utf8"), /keep me/);
  assert.match(readFileSync(path.join(target, "src", "index.css"), "utf8"), /@dylan\/lan-ui\/styles\.css/);
});
