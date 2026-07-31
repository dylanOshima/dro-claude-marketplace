import { execFileSync } from "node:child_process";
import { readdirSync, mkdirSync, renameSync, existsSync } from "node:fs";
import path from "node:path";

// `npm pack` the vendored lan-ui into destVendorDir and return the dependency spec.
// Returns { tarball: 'vendor/<file>.tgz', depSpec: 'file:vendor/<file>.tgz' }.
export function packLanUi(lanDir, destVendorDir) {
  mkdirSync(destVendorDir, { recursive: true });
  const before = new Set(existsSync(lanDir) ? readdirSync(lanDir).filter((f) => f.endsWith(".tgz")) : []);
  execFileSync("npm", ["pack"], { cwd: lanDir, stdio: "pipe" });
  const tgz = readdirSync(lanDir).find((f) => f.endsWith(".tgz") && !before.has(f));
  if (!tgz) throw new Error("npm pack produced no tarball");
  renameSync(path.join(lanDir, tgz), path.join(destVendorDir, tgz));
  return { tarball: `vendor/${tgz}`, depSpec: `file:vendor/${tgz}` };
}
