// Materialize the design system into the target project. Empty dir → minimal Vite+React19+TS
// app; existing framework → integrate without touching config. Wires lan-ui as a vendored tarball.
import { writeFileSync, mkdirSync, cpSync, existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { detectTarget } from "../lib/detect.mjs";
import { packLanUi } from "../lib/pack-lan-ui.mjs";

const VITE_MAIN = `import "@dylan/lan-ui/styles.css";
import "./styles/theme.css";
import React from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
createRoot(document.getElementById("root")).render(<App />);
`;
const VITE_APP = `import { LANPage, LANText } from "@dylan/lan-ui";
export function App() {
  return (<LANPage><LANText as="h1" variant="display" weight="bold">Your design system</LANText></LANPage>);
}
`;
const VITE_INDEX_HTML = `<!doctype html><html><head><meta charset="utf-8"/><title>App</title></head>
<body><div id="root"></div><script type="module" src="/src/main.tsx"></script></body></html>
`;
const VITE_CONFIG = `import react from "@vitejs/plugin-react";
export default { plugins: [react()] };
`;
const TSCONFIG = JSON.stringify({
  compilerOptions: {
    target: "ES2022", lib: ["ES2022", "DOM", "DOM.Iterable"], module: "ESNext",
    moduleResolution: "bundler", jsx: "react-jsx", strict: true, skipLibCheck: true,
    esModuleInterop: true, resolveJsonModule: true, noEmit: true,
  },
  include: ["src"],
}, null, 2) + "\n";

function upsertPkg(target, depSpec, kind) {
  const p = path.join(target, "package.json");
  const pkg = existsSync(p)
    ? JSON.parse(readFileSync(p, "utf8"))
    : { name: path.basename(target), private: true, type: "module", version: "0.0.0" };
  pkg.dependencies ??= {};
  pkg.dependencies["@dylan/lan-ui"] = depSpec;
  if (kind === "empty") {
    pkg.dependencies.react ??= "^19";
    pkg.dependencies["react-dom"] ??= "^19";
    pkg.devDependencies = {
      ...(pkg.devDependencies || {}),
      vite: "^6", "@vitejs/plugin-react": "^6", typescript: "^5",
      "@types/react": "^19", "@types/react-dom": "^19",
    };
    pkg.scripts = { ...(pkg.scripts || {}), dev: "vite", build: "vite build" };
  }
  writeFileSync(p, JSON.stringify(pkg, null, 2) + "\n");
}

function ensureThemeImport(entryCss, importLine) {
  const existing = existsSync(entryCss) ? readFileSync(entryCss, "utf8") : "";
  if (existing.includes("@dylan/lan-ui/styles.css")) return;
  mkdirSync(path.dirname(entryCss), { recursive: true });
  writeFileSync(entryCss, `${importLine}\n${existing}`);
}

export function scaffoldInto({ target, themeCss, generatedDir, lanDir }) {
  const det = detectTarget(target);
  const { depSpec } = packLanUi(lanDir, path.join(target, "vendor"));
  upsertPkg(target, depSpec, det.kind);

  // theme.css always lives under <srcDir>/styles, imported after the library styles.
  const stylesDir = path.join(det.srcDir, "styles");
  mkdirSync(stylesDir, { recursive: true });
  writeFileSync(path.join(stylesDir, "theme.css"), themeCss);

  if (det.kind === "empty") {
    mkdirSync(det.srcDir, { recursive: true });
    writeFileSync(path.join(target, "index.html"), VITE_INDEX_HTML);
    writeFileSync(path.join(target, "vite.config.ts"), VITE_CONFIG);
    writeFileSync(path.join(target, "tsconfig.json"), TSCONFIG);
    writeFileSync(path.join(det.srcDir, "main.tsx"), VITE_MAIN);
    writeFileSync(path.join(det.srcDir, "App.tsx"), VITE_APP);
  } else {
    // integrate: prepend the two imports into the framework's entry stylesheet, keep config.
    ensureThemeImport(
      det.entryCss || path.join(det.srcDir, "index.css"),
      `@import "@dylan/lan-ui/styles.css";\n@import "./styles/theme.css";`,
    );
  }

  // components + logo
  const compSrc = path.join(generatedDir, "components");
  if (existsSync(compSrc)) cpSync(compSrc, path.join(det.srcDir, "components"), { recursive: true });
  const logoSrc = path.join(generatedDir, "logo");
  if (existsSync(logoSrc)) cpSync(logoSrc, path.join(det.srcDir, "assets", "logo"), { recursive: true });

  // docs
  for (const doc of ["design-system.md", "lan-ui-gaps.md"]) {
    const s = path.join(generatedDir, doc);
    if (existsSync(s)) {
      mkdirSync(path.join(target, "docs"), { recursive: true });
      cpSync(s, path.join(target, "docs", doc));
    }
  }
  return det.kind;
}

// CLI
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = Object.fromEntries(
    process.argv.slice(2).reduce((a, x, i, arr) => (x.startsWith("--") ? [...a, [x.slice(2), arr[i + 1]]] : a), []),
  );
  const kind = scaffoldInto({
    target: path.resolve(args.target),
    themeCss: readFileSync(args.theme, "utf8"),
    generatedDir: path.resolve(args.generated),
    lanDir: path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "vendor", "lan-ui"),
  });
  console.log(JSON.stringify({ scaffolded: kind, target: path.resolve(args.target) }));
}
