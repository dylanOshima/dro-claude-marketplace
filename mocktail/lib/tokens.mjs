// Contract source of truth: vendor/lan-ui/src/styles.css
// This model is the single source of truth for the studio controls, the export, and the tests.

export const DEFAULT_THEME = {
  "--lan-bg": "#ffffff", "--lan-surface": "#ffffff", "--lan-surface-sunken": "#f4f4f5",
  "--lan-text": "#18181b", "--lan-text-muted": "#52525b", "--lan-border": "#e4e4e7",
  "--lan-accent": "#2a5adb", "--lan-accent-hover": "#2148c2", "--lan-on-accent": "#ffffff",
  "--lan-focus": "#2a5adb",
  "--lan-success": "#15803d", "--lan-warning": "#b45309", "--lan-danger": "#b91c1c", "--lan-info": "#1d4ed8",
  "--lan-font-sans": 'system-ui, -apple-system, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
  "--lan-font-display": "var(--lan-font-sans)",
  "--lan-font-mono": "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace",
  "--lan-radius-sm": "6px", "--lan-radius-md": "10px", "--lan-radius-lg": "16px",
  "--lan-button-radius": "var(--lan-radius-md)", "--lan-badge-radius": "var(--lan-radius-sm)",
  "--lan-card-pad": "var(--lan-space-5)", "--lan-page-gutter": "clamp(1rem, 4vw, 2.5rem)",
};

// Full neutral foundations, applied as one layer by the `base` control. Values match
// src/styles.css (light) and .storybook/themes.css dark — both WCAG-AA tuned.
export const BASE_PRESETS = {
  light: {
    "--lan-bg": "#ffffff", "--lan-surface": "#ffffff", "--lan-surface-raised": "#ffffff", "--lan-surface-sunken": "#f4f4f5",
    "--lan-text": "#18181b", "--lan-text-muted": "#52525b", "--lan-text-subtle": "#71717a",
    "--lan-border": "#e4e4e7", "--lan-border-strong": "#d4d4d8", "--lan-nav-bg": "#ffffff",
  },
  dark: {
    "--lan-bg": "#0b0b0f", "--lan-surface": "#17171c", "--lan-surface-raised": "#1e1e24", "--lan-surface-sunken": "#121216",
    "--lan-text": "#f4f4f5", "--lan-text-muted": "#b4b4bd", "--lan-text-subtle": "#9a9aa4",
    "--lan-border": "#2a2a31", "--lan-border-strong": "#3a3a42", "--lan-nav-bg": "#101014",
  },
};

export const FONT_STACKS = {
  "System sans": 'system-ui, -apple-system, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
  "Humanist serif": '"Iowan Old Style", "Palatino Linotype", Palatino, Georgia, serif',
  "Geometric sans": 'ui-sans-serif, system-ui, "Segoe UI", Roboto, Helvetica, Arial, sans-serif',
  "Monospace": 'ui-monospace, "SFMono-Regular", Menlo, Consolas, monospace',
  "Display serif": 'Baskerville, "Playfair Display", Georgia, serif',
};

const roundness = (v) => ({
  "--lan-radius-sm": `${Math.round(v * 0.4)}px`,
  "--lan-radius-md": `${v}px`,
  "--lan-radius-lg": `${Math.round(v * 1.6)}px`,
});
const density = (v) => ({ // 'compact' | 'cozy' | 'comfortable'
  "--lan-card-pad": { compact: "var(--lan-space-3)", cozy: "var(--lan-space-5)", comfortable: "var(--lan-space-6)" }[v],
  "--lan-page-gutter": { compact: "clamp(.75rem,3vw,1.5rem)", cozy: "clamp(1rem,4vw,2.5rem)", comfortable: "clamp(1.25rem,5vw,3.5rem)" }[v],
});

export const CONTROLS = [
  // `base` applies a full neutral layer (BASE_PRESETS); it has no per-var map and is special-cased.
  { id: "base", label: "Base", type: "select", group: "Palette", vars: [], default: "light", options: ["light", "dark"] },
  { id: "accent", label: "Accent", type: "color", group: "Palette", vars: ["--lan-accent"], default: "#2a5adb",
    map: (v) => ({ "--lan-accent": v, ...deriveAccent(v) }) },
  { id: "fontSans", label: "Body font", type: "font", group: "Type", vars: ["--lan-font-sans"], default: "System sans",
    map: (v) => ({ "--lan-font-sans": FONT_STACKS[v] }) },
  { id: "fontDisplay", label: "Display font", type: "font", group: "Type", vars: ["--lan-font-display"], default: "System sans",
    map: (v) => ({ "--lan-font-display": FONT_STACKS[v] }) },
  { id: "fontMono", label: "Mono font", type: "font", group: "Type", vars: ["--lan-font-mono"], default: "Monospace",
    map: (v) => ({ "--lan-font-mono": FONT_STACKS[v] }) },
  { id: "roundness", label: "Roundness", type: "range", group: "Shape", vars: ["--lan-radius-sm", "--lan-radius-md", "--lan-radius-lg"],
    min: 0, max: 24, step: 1, default: 10, map: roundness },
  { id: "buttonPill", label: "Pill buttons", type: "toggle", group: "Shape", vars: ["--lan-button-radius"], default: false,
    map: (on) => ({ "--lan-button-radius": on ? "var(--lan-radius-pill)" : "var(--lan-radius-md)" }) },
  { id: "density", label: "Density", type: "select", group: "Shape", vars: ["--lan-card-pad", "--lan-page-gutter"],
    options: ["compact", "cozy", "comfortable"], default: "cozy", map: density },
  { id: "success", label: "Success", type: "color", group: "Status", vars: ["--lan-success"], default: "#15803d" },
  { id: "warning", label: "Warning", type: "color", group: "Status", vars: ["--lan-warning"], default: "#b45309" },
  { id: "danger", label: "Danger", type: "color", group: "Status", vars: ["--lan-danger"], default: "#b91c1c" },
  { id: "info", label: "Info", type: "color", group: "Status", vars: ["--lan-info"], default: "#1d4ed8" },
];

// Derive the full --lan-* theme map from a control-state object. Shared by the studio
// (live preview) and the export path so both produce byte-identical themes.
export function buildTheme(state) {
  const theme = {};
  for (const c of CONTROLS) {
    const v = state[c.id] ?? c.default;
    if (c.id === "base") { Object.assign(theme, BASE_PRESETS[v] || {}); continue; }
    if (c.map) Object.assign(theme, c.map(v));
    else if (c.vars.length === 1) theme[c.vars[0]] = v;
  }
  return theme;
}

export function defaultState() {
  return Object.fromEntries(CONTROLS.map((c) => [c.id, c.default]));
}

export function themeToCss(theme, selector = ":root") {
  const body = Object.entries(theme).map(([k, v]) => `  ${k}: ${v};`).join("\n");
  return `${selector} {\n${body}\n}\n`;
}

export function cssToTheme(css) {
  const out = {};
  for (const m of css.matchAll(/(--lan-[a-z0-9-]+)\s*:\s*([^;]+);/gi)) out[m[1]] = m[2].trim();
  return out;
}

function hexToRgb(hex) {
  const h = hex.replace("#", "");
  const n = h.length === 3 ? h.split("").map((c) => c + c).join("") : h;
  return [0, 2, 4].map((i) => parseInt(n.slice(i, i + 2), 16));
}
function relLum([r, g, b]) {
  const f = (c) => { c /= 255; return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4; };
  const [R, G, B] = [f(r), f(g), f(b)];
  return 0.2126 * R + 0.7152 * G + 0.0722 * B;
}
export function contrastRatio(fg, bg) {
  const [l1, l2] = [relLum(hexToRgb(fg)), relLum(hexToRgb(bg))].sort((a, b) => b - a);
  return (l1 + 0.05) / (l2 + 0.05);
}
export function passesAA(ratio, large = false) { return ratio >= (large ? 3 : 4.5); }

export function deriveAccent(hex) {
  const onWhite = contrastRatio("#ffffff", hex);
  const on = onWhite >= 4.5 ? "#ffffff" : "#111111";
  const [r, g, b] = hexToRgb(hex);
  const hover = "#" + [r, g, b].map((c) => Math.max(0, Math.round(c * 0.85)).toString(16).padStart(2, "0")).join("");
  return { "--lan-accent-hover": hover, "--lan-on-accent": on, "--lan-focus": hex };
}
