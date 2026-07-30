// Bring up the studio: ensure the vendored lan-ui submodule + deps, deploy the studio
// same-origin into lan-ui's Storybook static dir, and start (or reuse) OUR Storybook.
// Prints JSON { origin, storybookPid, studioUrl } on success.
import { spawn, execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";
import http from "node:http";

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url))); // gen-design-system/
const LAN = path.join(ROOT, "vendor", "lan-ui");
const BASE_PORT = Number(process.env.GDS_PORT || 6006);

function run(cmd, args, cwd) { execFileSync(cmd, args, { cwd, stdio: "inherit" }); }
function get(url, ok) {
  return new Promise((res) => {
    const req = http.get(url, (r) => { r.destroy(); res(ok(r.statusCode)); });
    req.on("error", () => res(false));
    req.setTimeout(800, () => { req.destroy(); res(false); });
  });
}
const listening = (origin) => get(`${origin}/index.json`, (c) => c < 500);
// Ours only if it serves the studio we deployed to staticDirs — distinguishes our Storybook
// from any foreign Storybook (e.g. the user's own lan-ui) that happens to hold the port.
const ours = (origin) => get(`${origin}/studio.html`, (c) => c === 200);

// 1. submodule present (init from the git superproject root so cwd doesn't matter)
if (!existsSync(path.join(LAN, "package.json"))) {
  const top = execFileSync("git", ["-C", ROOT, "rev-parse", "--show-toplevel"]).toString().trim();
  run("git", ["-C", top, "submodule", "update", "--init", "--recursive", path.relative(top, LAN)], top);
}
// 2. deps
if (!existsSync(path.join(LAN, "node_modules"))) run("npm", ["ci"], LAN);

// 3. deploy the studio same-origin (studio.html imports ./tokens.mjs)
const pub = path.join(LAN, "studio-public");
mkdirSync(pub, { recursive: true });
cpSync(path.join(ROOT, "assets", "studio.html"), path.join(pub, "studio.html"));
cpSync(path.join(ROOT, "lib", "tokens.mjs"), path.join(pub, "tokens.mjs"));

// 4. seed the project-preview story if the skill hasn't generated one yet
const gen = path.join(LAN, "studio", "generated");
mkdirSync(gen, { recursive: true });
const projectStory = path.join(gen, "gds-project.stories.tsx");
if (!existsSync(projectStory)) cpSync(path.join(ROOT, "assets", "seed", "gds-project.stories.tsx"), projectStory);

// 5. find our running Storybook, or a free port to start one on — never reuse/kill a foreign server
let origin = null, pid = null;
for (let port = BASE_PORT; port < BASE_PORT + 12; port++) {
  const o = `http://localhost:${port}`;
  if (await listening(o)) {
    if (await ours(o)) { origin = o; break; }   // our Storybook already up
    continue;                                    // occupied by something else (e.g. user's lan-ui)
  }
  // nothing on this port — start Storybook here
  const child = spawn("npm", ["run", "storybook", "--", "--ci", "--quiet", "-p", String(port)], { cwd: LAN, detached: true, stdio: "ignore" });
  child.unref();
  pid = child.pid;
  const start = Date.now();
  while (Date.now() - start < 120_000) {
    if (await ours(o)) { origin = o; break; }
    await new Promise((r) => setTimeout(r, 1000));
  }
  break;
}

if (!origin) {
  console.error(`Could not start Storybook in port range ${BASE_PORT}-${BASE_PORT + 11}.`);
  process.exit(1);
}
console.log(JSON.stringify({ origin, storybookPid: pid, studioUrl: `${origin}/studio.html` }));
