import { test } from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, readdirSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { assertNoHardcodedName, build, PAGES, readBrand, render, tokenValues } from "./build.mjs";

test("reads brand words from Brand.swift", () => {
  const brand = readBrand('public static let appName = "Name"\npublic static let currencyName = "Coins"');
  assert.deepEqual(brand, { appName: "Name", currencyName: "Coins" });
});

test("unset facts render a visible marker and are reported", () => {
  const { values, unset } = tokenValues({ appName: "Name" }, { contactEmail: null, minimumAge: 13 });
  assert.deepEqual(unset, ["contactEmail"]);
  assert.match(values.contactEmail, /not set/);
  assert.match(values.contactEmailLink, /not set/);
  assert.equal(values.minimumAge, "13");
});

test("contact email becomes a mailto link and values are escaped", () => {
  const { values } = tokenValues({ appName: "A<B" }, { contactEmail: "help@example.com" });
  assert.equal(values.appName, "A&lt;B");
  assert.equal(values.contactEmailLink, '<a href="mailto:help@example.com">help@example.com</a>');
});

test("unknown tokens fail the build", () => {
  assert.throws(() => render("{{nope}}", {}, "x.html"), /unknown token/);
});

test("a hardcoded product name fails the build", () => {
  assert.throws(() => assertNoHardcodedName("<p>Welcome to Name</p>", "Name", "x.html"), /hardcoded/);
  assert.doesNotThrow(() => assertNoHardcodedName("<p>Welcome to {{appName}}</p>", "Name", "x.html"));
});

test("builds every page with no leftover tokens", () => {
  const outDir = mkdtempSync(path.join(tmpdir(), "web-"));
  const { pages } = build({ outDir });
  assert.equal(pages, Object.keys(PAGES).length);
  for (const slug of readdirSync(outDir).filter((f) => !["styles.css", "founding-counter.js"].includes(f))) {
    const html = readFileSync(path.join(outDir, slug, "index.html"), "utf8");
    assert.doesNotMatch(html, /\{\{/, `${slug} has a leftover token`);
    assert.match(html, new RegExp(readBrand().appName));
  }
});

test("strict build fails while site facts are unset", () => {
  const outDir = mkdtempSync(path.join(tmpdir(), "web-"));
  assert.throws(() => build({ strict: true, outDir }), /Unset site facts/);
});
