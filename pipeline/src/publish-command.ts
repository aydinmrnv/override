// pnpm content publish [--unit u03 ...] [--dry-run]
import { readFile } from "node:fs/promises";
import path from "node:path";
import { parseArgs } from "node:util";
import { LinkChecker } from "./checks/links.ts";
import { bundleContent, readManifest } from "./pack.ts";
import { publish } from "./publish.ts";
import { fileRecordStore } from "./records.ts";
import { loadPinnedModels } from "./runs/models.ts";
import { ensureSandboxReady, runJavaScript } from "./sandbox.ts";
import { verifyPath } from "./verify.ts";

export async function publishCommand(args: string[], ctx: { repoRoot: string; pipelineDir: string; pipelineVersion: string }): Promise<number> {
  const { values } = parseArgs({ args, options: { unit: { type: "string", multiple: true }, "dry-run": { type: "boolean", default: false } }, strict: true });
  const packsDir = path.join(ctx.repoRoot, "ios", "LearnApp", "Resources", "ContentPacks");
  const contentDir = path.join(ctx.repoRoot, "content");

  const { stale } = await bundleContent(contentDir, packsDir, { check: true });
  if (stale.length) {
    console.error(`Bundled packs are out of date (${stale.join(", ")}). Run pnpm bundle-packs, commit, then publish.`);
    return 1;
  }
  const manifest = await readManifest(packsDir);
  if (!manifest) {
    console.error("No bundled manifest. Run pnpm bundle-packs.");
    return 1;
  }

  // Every item must pass verification right now (links, recorded runs on the current pinned models, code runs).
  console.log("Verifying every exercise before publishing...");
  let sandbox: Promise<void> | undefined;
  const reports = await verifyPath(path.join(contentDir, "exercises"), {
    run: async (code) => {
      sandbox ??= ensureSandboxReady();
      await sandbox;
      return runJavaScript(code);
    },
    links: new LinkChecker({ cachePath: path.join(ctx.pipelineDir, ".cache", "links.json") }),
    records: fileRecordStore(path.join(contentDir, "records"), ctx.repoRoot),
    pinnedModels: loadPinnedModels().map((m) => m.id),
    pipelineVersion: ctx.pipelineVersion,
  });
  const units = values.unit ?? [];
  const failing = reports.filter((r) => !r.passed && (!units.length || units.some((u) => r.id.includes(`_${u}_`))));
  if (failing.length) {
    for (const r of failing.slice(0, 20)) console.error(`FAIL  ${r.id}: ${r.results.filter((x) => x.status === "fail").map((x) => `${x.id}: ${x.message}`).join("; ")}`);
    console.error(`${failing.length} item(s) fail verification. Fix or remove them before publishing.`);
    return 1;
  }

  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !key) {
    console.error("Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY. Set them in your shell (never commit them).");
    return 1;
  }
  await publish(manifest, (file) => readFile(path.join(packsDir, file), "utf8"), { url, serviceRoleKey: key }, {
    units,
    dryRun: values["dry-run"],
    log: (l) => console.log(l),
  });
  return 0;
}
