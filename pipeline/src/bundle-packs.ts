// Writes the content packs bundled in the iOS app.
//   pnpm bundle-packs           rebuild ios/LearnApp/Resources/ContentPacks from content/
//   pnpm bundle-packs --check   exit 1 if the bundled packs are out of date (for CI)
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { bundleContent } from "./pack.ts";

const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
export const BUNDLED_PACKS_DIR = path.join(REPO_ROOT, "ios", "LearnApp", "Resources", "ContentPacks");

const { values } = parseArgs({ options: { check: { type: "boolean", default: false } }, strict: true });

try {
  const { result, stale } = await bundleContent(path.join(REPO_ROOT, "content"), BUNDLED_PACKS_DIR, {
    check: values.check,
  });
  for (const entry of result.manifest.packs) {
    console.log(`${entry.unitId}  v${entry.version}  ${entry.itemCount} item(s)  ${entry.checksum.slice(0, 12)}`);
  }
  if (values.check) {
    if (stale.length > 0) {
      console.error(`Out of date: ${stale.join(", ")}. Run pnpm bundle-packs.`);
      process.exitCode = 1;
    } else {
      console.log("Bundled packs are up to date.");
    }
  } else {
    console.log(stale.length > 0 ? `Wrote ${stale.join(", ")}` : "Nothing changed.");
  }
} catch (e) {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
}
