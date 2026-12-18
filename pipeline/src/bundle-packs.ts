// Writes the content packs bundled in the iOS app, and the backend's verified live definitions.
//   pnpm bundle-packs           rebuild ios/LearnApp/Resources/ContentPacks and the backend live.json from content/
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
  const current = existsSync(LIVE_JSON) ? await readFile(LIVE_JSON, "utf8") : undefined;
  if (current !== live.text) stale.push(path.relative(REPO_ROOT, LIVE_JSON));

  if (values.check) {
    if (stale.length > 0) {
      console.error(`Out of date: ${stale.join(", ")}. Run pnpm bundle-packs.`);
      process.exitCode = 1;
    } else {
      console.log("Bundled packs and live definitions are up to date.");
    }
  } else {
    if (current !== live.text) await writeFile(LIVE_JSON, live.text);
    console.log(stale.length > 0 ? `Wrote ${stale.join(", ")}` : "Nothing changed.");
  }
} catch (e) {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
}
