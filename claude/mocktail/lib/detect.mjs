import { readdirSync, existsSync } from "node:fs";
import path from "node:path";

// Classify a target project directory so scaffold can integrate vs. create.
// Returns { kind, srcDir, entryCss? } where kind ∈ 'empty'|'vite'|'next'|'unknown'.
export function detectTarget(dir) {
  const entries = existsSync(dir) ? readdirSync(dir).filter((e) => !e.startsWith(".")) : [];
  if (entries.length === 0) {
    return { kind: "empty", srcDir: path.join(dir, "src"), entryCss: path.join(dir, "src", "index.css") };
  }
  const has = (f) => existsSync(path.join(dir, f));
  if (has("next.config.js") || has("next.config.ts") || has("next.config.mjs")) {
    return { kind: "next", srcDir: path.join(dir, "app"), entryCss: path.join(dir, "app", "globals.css") };
  }
  if (has("vite.config.js") || has("vite.config.ts")) {
    return { kind: "vite", srcDir: path.join(dir, "src"), entryCss: path.join(dir, "src", "index.css") };
  }
  return { kind: "unknown", srcDir: path.join(dir, "src") };
}
