#!/usr/bin/env node
// Builds the static website into web/dist. No dependencies, Node 22+.
//
//   node build.mjs            build, warn about unset site facts
//   node build.mjs --strict   build, fail if any site fact is unset (use before going live)
//
// Brand words come from ios/LearnKit/Brand/Brand.swift, the one place the product name lives
// (docs/02-brand.md). Site facts (contact email, legal entity...) come from site.config.json.
// Pages in src/pages use {{token}} placeholders. The build fails on an unknown token, and on a
// page that hardcodes the product name instead of using {{appName}} (CLAUDE.md hard rule 3).
import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync, copyFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const BRAND_FILE = path.join(here, "..", "ios", "LearnKit", "Brand", "Brand.swift");

export const PAGES = {
  privacy: "Privacy policy",
  terms: "Terms of use",
  support: "Support",
  "delete-account": "Delete your account",
};

const FACT_LABELS = {
  contactEmail: "contact email",
  legalEntity: "legal entity name",
  governingLaw: "governing law",
  effectiveDate: "effective date",
};

function escapeHtml(value) {
  return String(value)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

/** Reads `public static let name = "value"` lines from Brand.swift. */
export function readBrand(source = readFileSync(BRAND_FILE, "utf8")) {
  const brand = {};
  for (const match of source.matchAll(/static\s+let\s+(\w+)\s*=\s*"((?:[^"\\]|\\.)*)"/g)) {
    brand[match[1]] = match[2];
  }
  if (!brand.appName) throw new Error(`No Brand.appName found in ${BRAND_FILE}`);
  return brand;
}

export function readConfig() {
  const config = JSON.parse(readFileSync(path.join(here, "site.config.json"), "utf8"));
  delete config.$comment;
  return config;
}

function unsetMarker(key) {
  return `<mark class="unset">[${escapeHtml(FACT_LABELS[key] ?? key)}: not set]</mark>`;
}

/** Token values, already HTML-escaped. Returns { values, unset }. */
export function tokenValues(brand, config) {
  const values = {};
  const unset = [];
  for (const [key, value] of Object.entries(brand)) values[key] = escapeHtml(value);
  for (const [key, value] of Object.entries(config)) {
    if (value === null || value === "") {
      unset.push(key);
      values[key] = unsetMarker(key);
    } else {
      values[key] = escapeHtml(value);
    }
  }
  values.contactEmailLink = config.contactEmail
    ? `<a href="mailto:${escapeHtml(config.contactEmail)}">${escapeHtml(config.contactEmail)}</a>`
    : unsetMarker("contactEmail");
  values.year = String(new Date().getUTCFullYear());
  return { values, unset };
}

export function render(template, values, where) {
  return template.replace(/\{\{\s*(\w+)\s*\}\}/g, (_, key) => {
    if (!(key in values)) throw new Error(`${where}: unknown token {{${key}}}`);
    return values[key];
  });
}

/** Fails if a source file spells out the product name instead of using {{appName}}. */
export function assertNoHardcodedName(text, appName, where) {
  const pattern = new RegExp(`\\b${appName.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\b`);
  const line = text.split("\n").findIndex((l) => pattern.test(l));
  if (line !== -1) {
    throw new Error(`${where}:${line + 1}: hardcoded product name "${appName}", use {{appName}}`);
  }
}

export function build({ strict = false, outDir = path.join(here, "dist") } = {}) {
  const brand = readBrand();
  const config = readConfig();
  const { values, unset } = tokenValues(brand, config);

  if (unset.length > 0) {
    const message = `Unset site facts in site.config.json: ${unset.join(", ")}`;
    if (strict) throw new Error(message);
    console.warn(`warning: ${message} (pages show a "not set" marker)`);
  }

  const layoutPath = path.join(here, "src", "layout.html");
  const layout = readFileSync(layoutPath, "utf8");
  assertNoHardcodedName(layout, brand.appName, layoutPath);

  rmSync(outDir, { recursive: true, force: true });
  mkdirSync(outDir, { recursive: true });
  copyFileSync(path.join(here, "src", "styles.css"), path.join(outDir, "styles.css"));
  copyFileSync(path.join(here, "src", "founding-counter.js"), path.join(outDir, "founding-counter.js"));

  const pageFiles = readdirSync(path.join(here, "src", "pages")).filter((f) => f.endsWith(".html"));
  for (const file of pageFiles) {
    const slug = path.basename(file, ".html");
    const title = PAGES[slug];
    if (!title) throw new Error(`src/pages/${file}: add a title for "${slug}" to PAGES in build.mjs`);
    const pagePath = path.join(here, "src", "pages", file);
    const body = readFileSync(pagePath, "utf8");
    assertNoHardcodedName(body, brand.appName, pagePath);

    const nav = Object.entries(PAGES)
      .map(([s, t]) => `<a href="/${s}/"${s === slug ? ' aria-current="page"' : ""}>${escapeHtml(t)}</a>`)
      .join("\n        ");
    const pageValues = { ...values, title: escapeHtml(title), nav };
    const content = render(body, pageValues, pagePath);
    const html = render(layout, { ...pageValues, content }, layoutPath);

    mkdirSync(path.join(outDir, slug), { recursive: true });
    writeFileSync(path.join(outDir, slug, "index.html"), html);
  }
  return { pages: pageFiles.length, unset };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const { pages } = build({ strict: process.argv.includes("--strict") });
    console.log(`Built ${pages} pages into web/dist`);
  } catch (error) {
    console.error(`error: ${error.message}`);
    process.exit(1);
  }
}
