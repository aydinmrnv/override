// Writes the content packs bundled in the iOS app, and the backend's verified live definitions.
//   pnpm bundle-packs           rebuild ios/LearnApp/Resources/ContentPacks, the backend live.json and the app's live-content.json from content/
//   pnpm bundle-packs --check   exit 1 if either is out of date (for CI)
import { existsSync } from "node:fs";
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { buildLiveFile } from "./live-bundle.ts";
import { bundleContent } from "./pack.ts";

const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
export const BUNDLED_PACKS_DIR = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "ContentPacks");
export const LIVE_JSON = path.join(REPO_ROOT, "backend", "supabase", "functions", "_shared", "content", "live.json");
/** The app's byte-for-byte copy, so it can play published live steps offline (LiveStepTests checks they match). */
export const APP_LIVE_JSON = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "live-content.json");
const LIVE_TARGETS = [LIVE_JSON, APP_LIVE_JSON];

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
  const staleLive: string[] = [];
  for (const target of LIVE_TARGETS) {
    const current = existsSync(target) ? await readFile(target, "utf8") : undefined;
    if (current !== live.text) staleLive.push(target);
  }
  stale.push(...staleLive.map((target) => path.relative(REPO_ROOT, target)));

  if (values.check) {
    if (stale.length > 0) {
      console.error(`Out of date: ${stale.join(", ")}. Run pnpm bundle-packs.`);
      process.exitCode = 1;
    } else {
      console.log("Bundled packs and live definitions are up to date.");
    }
  } else {
    for (const target of staleLive) await writeFile(target, live.text);
    console.log(stale.length > 0 ? `Wrote ${stale.join(", ")}` : "Nothing changed.");
  }
} catch (e) {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
}
