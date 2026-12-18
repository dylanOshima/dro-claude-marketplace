import { test } from "node:test";
import assert from "node:assert/strict";
import { CONTROLS, BASE_PRESETS, buildTheme, defaultState, themeToCss, cssToTheme, deriveAccent, contrastRatio, passesAA } from "../lib/tokens.mjs";

test("every control maps only to real --lan-* vars", () => {
  for (const c of CONTROLS) for (const v of c.vars) assert.ok(v.startsWith("--lan-"), `${c.id}:${v}`);
});

test("base presets set core neutral roles for light and dark", () => {
  for (const k of ["light", "dark"]) {
    assert.ok(BASE_PRESETS[k]["--lan-bg"], `${k} bg`);
    assert.ok(BASE_PRESETS[k]["--lan-text"], `${k} text`);
  }
});

test("buildTheme applies dark base without an accent/bg control clobbering it", () => {
  const theme = buildTheme({ ...defaultState(), base: "dark", accent: "#ff0000" });
  assert.equal(theme["--lan-bg"], "#0b0b0f");        // dark base survives
  assert.equal(theme["--lan-text"], "#f4f4f5");
  assert.equal(theme["--lan-accent"], "#ff0000");    // accent applied on top
  assert.ok(theme["--lan-on-accent"], "derived on-accent present");
});

test("themeToCss/cssToTheme round-trips", () => {
  const theme = { "--lan-accent": "#2a5adb", "--lan-radius-md": "10px" };
  const css = themeToCss(theme);
  assert.match(css, /:root\s*\{/);
  assert.deepEqual(cssToTheme(css), theme);
});

test("deriveAccent yields white on a dark accent and passes AA", () => {
  const d = deriveAccent("#2a5adb");
  assert.equal(d["--lan-on-accent"], "#ffffff");
  assert.ok(passesAA(contrastRatio("#ffffff", "#2a5adb")));
});

test("contrastRatio is ~21 for black on white", () => {
  assert.ok(Math.abs(contrastRatio("#000000", "#ffffff") - 21) < 0.1);
});
