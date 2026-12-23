#!/usr/bin/env node
// CI contrast check for the color tokens. No dependencies, Node 22+.
//
//   node .github/scripts/check-contrast.mjs [path/to/Colors.xcassets]
//
// Reads every colorset (light and dark values) and fails if a pair below is under its
// WCAG 2.x minimum: 4.5:1 for text, 3:1 for meaningful graphics (CLAUDE.md hard rule 7,
// docs/11-design.md). Pairs are checked in light and in dark mode.
import { readFileSync, readdirSync } from "node:fs";
import path from "node:path";

const root = process.argv[2] ?? "ios/LearnKit/DesignSystem/Resources/Colors.xcassets";

const TEXT = 4.5;
const GRAPHIC = 3;
const SURFACES = ["background", "surface", "surfaceElevated", "codeBackground", "choice"];

// [foreground tokens, background tokens, minimum ratio, modes (both unless given)]
const RULES = [
  [["textPrimary", "textSecondary", "textTertiary", "accent", "success", "error", "warning"], SURFACES, TEXT],
  // Filled buttons: primary and destructive.
  [["textOnAccent"], ["accent", "error"], TEXT],
  // Disabled buttons (ButtonStyles.swift).
  [["textTertiary"], ["surfaceElevated"], TEXT],
  [["codeKeyword", "codeString", "codeNumber", "codeComment", "codeFunction", "codePunctuation"], ["codeBackground"], TEXT],
  // The blue header of Learn: white text on it, and its color as text on the white button.
  [["textOnHero"], ["hero"], TEXT],
  [["heroMark"], ["hero"], GRAPHIC],
  // Pictures on the dark stage. They use the dark values of the text tokens in both modes
  // (`onStage()`), and the stage tokens are the same in both.
  [["textPrimary", "textSecondary", "textTertiary", "accent", "success", "error"], ["stage", "stagePanel"], TEXT, ["dark"]],
  [["stage"], ["stageMark"], TEXT],
  [["stageMark"], ["stage", "stagePanel"], GRAPHIC],
  [["celebration"], ["background", "surface", "surfaceElevated"], GRAPHIC],
];

function channel(value) {
  const v = String(value).trim();
  if (v.startsWith("0x")) return parseInt(v, 16) / 255;
  const n = Number(v);
  return n > 1 ? n / 255 : n;
}

function loadTokens(dir) {
  const tokens = {};
  for (const entry of readdirSync(dir)) {
    if (!entry.endsWith(".colorset")) continue;
    const json = JSON.parse(readFileSync(path.join(dir, entry, "Contents.json"), "utf8"));
    const modes = {};
    for (const c of json.colors) {
      const dark = (c.appearances ?? []).some((a) => a.appearance === "luminosity" && a.value === "dark");
      const comp = c.color.components;
      modes[dark ? "dark" : "light"] = [comp.red, comp.green, comp.blue].map(channel);
    }
    modes.dark ??= modes.light;
    tokens[entry.replace(".colorset", "")] = modes;
  }
  return tokens;
}

function luminance([r, g, b]) {
  const lin = (c) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
}

function ratio(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

const tokens = loadTokens(root);
let failures = 0;
let checks = 0;
for (const [fgs, bgs, min, modes = ["light", "dark"]] of RULES) {
  for (const fg of fgs) {
    for (const bg of bgs) {
      for (const mode of modes) {
        if (!tokens[fg] || !tokens[bg]) {
          console.error(`Missing token: ${!tokens[fg] ? fg : bg}`);
          failures++;
          continue;
        }
        checks++;
        const r = ratio(tokens[fg][mode], tokens[bg][mode]);
        if (r < min) {
          console.error(`FAIL ${mode}: ${fg} on ${bg} is ${r.toFixed(2)}:1 (needs ${min}:1)`);
          failures++;
        }
      }
    }
  }
}
if (failures > 0) {
  console.error(`${failures} contrast failure(s).`);
  process.exit(1);
}
console.log(`Contrast OK: ${checks} pairs in light and dark.`);
