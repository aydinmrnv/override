#!/usr/bin/env node
// CI copy checks. No dependencies, Node 22+.
//
//   node .github/scripts/check-copy.mjs em-dash <dir-or-file>...
//     Fails if any user-facing text file contains an em dash (U+2014).
//     CLAUDE.md hard rule 4: use commas, colons, periods, or parentheses.
//
//   node .github/scripts/check-copy.mjs links <site-root>
//     Fails if a relative href/src in an .html file points at a file that does not exist.
//     External links (http, https, mailto, tel, data) are not fetched.
//
// Paths that do not exist are skipped with a notice, so the job stays green before web/ exists.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import path from "node:path";

const EM_DASH = String.fromCodePoint(0x2014);
const TEXT_EXTENSIONS = new Set([".html", ".htm", ".md", ".txt", ".json", ".xcstrings", ".strings", ".xml", ".svg"]);
const SKIP_DIRS = new Set(["node_modules", ".git", "dist", ".cache", "DerivedData"]);

function walk(target, out = []) {
  if (statSync(target).isFile()) {
    out.push(target);
    return out;
  }
  for (const entry of readdirSync(target, { withFileTypes: true })) {
    if (entry.isDirectory() && SKIP_DIRS.has(entry.name)) continue;
    walk(path.join(target, entry.name), out);
  }
  return out;
}

function existing(targets) {
  return targets.filter((t) => {
    if (existsSync(t)) return true;
    console.log(`Skipping ${t} (not found)`);
    return false;
  });
}

function checkEmDashes(targets) {
  const problems = [];
  for (const root of existing(targets)) {
    for (const file of walk(root)) {
      if (!TEXT_EXTENSIONS.has(path.extname(file).toLowerCase())) continue;
      readFileSync(file, "utf8")
        .split("\n")
        .forEach((line, i) => {
          if (line.includes(EM_DASH)) problems.push(`${file}:${i + 1}: em dash in copy`);
        });
    }
  }
  return problems;
}

const LINK_PATTERN = /\s(?:href|src)\s*=\s*["']([^"']+)["']/gi;
const EXTERNAL = /^(?:[a-z][a-z0-9+.-]*:|\/\/|#)/i;

function resolves(root, fromFile, link) {
  let clean = link.split(/[?#]/)[0];
  try {
    clean = decodeURI(clean);
  } catch {
    // Keep the raw path if it is not valid percent-encoding.
  }
  if (clean === "") return true;
  const base = clean.startsWith("/") ? path.join(root, clean) : path.resolve(path.dirname(fromFile), clean);
  const candidates = clean.endsWith("/")
    ? [path.join(base, "index.html")]
    : [base, `${base}.html`, path.join(base, "index.html")];
  return candidates.some((c) => existsSync(c) && statSync(c).isFile());
}

function checkLinks(targets) {
  const problems = [];
  for (const root of existing(targets)) {
    const siteRoot = statSync(root).isFile() ? path.dirname(root) : root;
    for (const file of walk(root)) {
      if (!/\.html?$/i.test(file)) continue;
      for (const match of readFileSync(file, "utf8").matchAll(LINK_PATTERN)) {
        const link = match[1].trim();
        if (EXTERNAL.test(link)) continue;
        if (!resolves(siteRoot, file, link)) problems.push(`${file}: broken link "${link}"`);
      }
    }
  }
  return problems;
}

const [mode, ...targets] = process.argv.slice(2);
const checks = { "em-dash": checkEmDashes, links: checkLinks };
if (!checks[mode] || targets.length === 0) {
  console.error("Usage: check-copy.mjs <em-dash|links> <path>...");
  process.exit(2);
}
const problems = checks[mode](targets);
for (const p of problems) console.error(p);
console.log(`${mode}: ${problems.length} problem(s)`);
process.exit(problems.length === 0 ? 0 : 1);
