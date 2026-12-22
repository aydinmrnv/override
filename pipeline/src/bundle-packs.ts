// Writes the content packs bundled in the iOS app, the backend's verified live definitions, and the plan tags.
//   pnpm bundle-packs           rebuild ios/LearnApp/Resources/ContentPacks, the backend live.json and the app's live-content.json from content/
//   pnpm bundle-packs --check   exit 1 if either is out of date (for CI)
import { existsSync } from "node:fs";
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { buildLiveFile } from "./live-bundle.ts";
import { bundleContent } from "./pack.ts";
import { buildPlanFiles } from "./plans.ts";

const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
export const BUNDLED_PACKS_DIR = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "ContentPacks");
export const LIVE_JSON = path.join(REPO_ROOT, "backend", "supabase", "functions", "_shared", "content", "live.json");
/** The app's byte-for-byte copy, so it can play published live steps offline (LiveStepTests checks they match). */
export const APP_LIVE_JSON = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "live-content.json");
const LIVE_TARGETS = [LIVE_JSON, APP_LIVE_JSON];

/** Lesson tags and plan templates: the app's copy of content/plans.json, and the backend's catalog with titles. */
export const APP_PLANS_JSON = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "plans.json");
export const PLAN_CATALOG_JSON = path.join(REPO_ROOT, "backend", "supabase", "functions", "_shared", "content", "plan-catalog.json");

const { values } = parseArgs({ options: { check: { type: "boolean", default: false } }, strict: true });

try {
  const { result, stale } = await bundleContent(path.join(REPO_ROOT, "content"), BUNDLED_PACKS_DIR, {
    check: values.check,
  });
  for (const entry of result.manifest.packs) {
    console.log(`${entry.unitId}  v${entry.version}  ${entry.itemCount} item(s)  ${entry.checksum.slice(0, 12)}`);
  }

  const live = await buildLiveFile(REPO_ROOT);
  for (const r of live.reports) {
    const reasons = r.results.filter((x) => x.status === "fail").map((x) => `${x.id}: ${x.message}`);
    console.log(`live ${r.kind} ${r.id}: ${r.passed ? "published" : `held (${reasons.join("; ")})`}`);
  }
  const plans = await buildPlanFiles(path.join(REPO_ROOT, "content"));
  const outputs = new Map<string, string>([
    ...LIVE_TARGETS.map((target) => [target, live.text] as const),
    [APP_PLANS_JSON, plans.app],
    [PLAN_CATALOG_JSON, plans.backend],
  ]);
  const staleFiles: string[] = [];
  for (const [target, text] of outputs) {
    const current = existsSync(target) ? await readFile(target, "utf8") : undefined;
    if (current !== text) staleFiles.push(target);
  }
  stale.push(...staleFiles.map((target) => path.relative(REPO_ROOT, target)));

  if (values.check) {
    if (stale.length > 0) {
      console.error(`Out of date: ${stale.join(", ")}. Run pnpm bundle-packs.`);
      process.exitCode = 1;
    } else {
      console.log("Bundled packs, live definitions, and plan tags are up to date.");
    }
  } else {
    for (const target of staleFiles) await writeFile(target, outputs.get(target)!);
    console.log(stale.length > 0 ? `Wrote ${stale.join(", ")}` : "Nothing changed.");
  }
} catch (e) {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
}
