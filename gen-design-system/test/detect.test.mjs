import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { detectTarget } from "../lib/detect.mjs";

const tmp = () => mkdtempSync(path.join(tmpdir(), "gds-"));

test("empty dir → empty", () => {
  assert.equal(detectTarget(tmp()).kind, "empty");
});

test("vite.config present → vite", () => {
  const d = tmp();
  writeFileSync(path.join(d, "package.json"), "{}");
  writeFileSync(path.join(d, "vite.config.ts"), "");
  assert.equal(detectTarget(d).kind, "vite");
});

test("next.config present → next", () => {
  const d = tmp();
  writeFileSync(path.join(d, "package.json"), "{}");
  writeFileSync(path.join(d, "next.config.js"), "");
  assert.equal(detectTarget(d).kind, "next");
});

test("non-empty unknown → unknown", () => {
  const d = tmp();
  writeFileSync(path.join(d, "random.txt"), "hi");
  assert.equal(detectTarget(d).kind, "unknown");
});
