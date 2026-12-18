// pnpm content generate --unit u06 [--type spot-the-hallucination] --count 40 [--dry-run | --fixtures f.json]
import { existsSync } from "node:fs";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { parseArgs } from "node:util";
import { LinkChecker } from "../checks/links.ts";
import { newBatchId, usedIds, writeBatch } from "../drafts.ts";
import { exerciseIndex } from "../live-bundle.ts";
import { AnthropicProvider, FixtureProvider, type FixtureOutputs } from "../runs/providers.ts";
import { estimateGeneration, generateSpotHallucination, loadGenerationModel } from "./run.ts";
import { GenerationSpecSchema } from "./spotHallucination.ts";

export async function generateCommand(args: string[], repoRoot: string): Promise<number> {
  const { values } = parseArgs({
    args,
    options: {
      unit: { type: "string" },
      type: { type: "string", default: "spot-the-hallucination" },
      count: { type: "string", default: "40" },
      "dry-run": { type: "boolean", default: false },
      fixtures: { type: "string" },
    },
    strict: true,
  });
  if (!values.unit) {
    console.error("Usage: pnpm content generate --unit <u06> [--type spot-the-hallucination] [--count 40] [--dry-run | --fixtures <file>]");
    return 2;
  }
  if (values.type !== "spot-the-hallucination") {
    console.error(`Only --type spot-the-hallucination is generated so far (got ${values.type}).`);
    return 2;
  }
  const count = Number(values.count);
  if (!Number.isInteger(count) || count < 1 || count > 200) {
    console.error("--count must be a whole number from 1 to 200");
    return 2;
  }
  const contentDir = path.join(repoRoot, "content");
  const specFile = path.join(contentDir, "generation", "specs", `${values.unit}.json`);
  if (!existsSync(specFile)) {
    console.error(`No generation spec for ${values.unit}: add ${path.relative(repoRoot, specFile)} (see pipeline/README.md, Generation)`);
    return 2;
  }
  const spec = GenerationSpecSchema.parse(JSON.parse(await readFile(specFile, "utf8")));
  const model = loadGenerationModel();
  const est = estimateGeneration(spec, count, model);
  console.log(`${count} Spot the Hallucination draft(s) for ${spec.unitId} on ${model.id}: ${est.requests} request(s) via ${est.batch ? "Batch API" : "sync API"}, estimated $${est.costUSD.toFixed(4)}`);
  if (values["dry-run"]) {
    console.log("Dry run: nothing sent, nothing written.");
    return 0;
  }

  let provider;
  if (values.fixtures) {
    // A fixtures file is an array of drafts in the model's reply shape; draft i answers request i.
    const drafts = JSON.parse(await readFile(path.resolve(process.env.INIT_CWD ?? process.cwd(), values.fixtures), "utf8")) as unknown[];
    const outputs: FixtureOutputs = Object.fromEntries(Array.from({ length: count }, (_, i) => [`g${i}`, { draft: [JSON.stringify(drafts[i % drafts.length])] }]));
    provider = new FixtureProvider(outputs);
  } else {
    const key = process.env.ANTHROPIC_API_KEY;
    if (!key) {
      console.error("Missing ANTHROPIC_API_KEY. Set it in your shell (never commit it), or use --dry-run.");
      return 1;
    }
    provider = new AnthropicProvider({ apiKey: key });
  }
  const pipelineDir = path.join(repoRoot, "pipeline");
  const batch = await generateSpotHallucination(spec, count, {
    provider,
    model,
    fixture: values.fixtures !== undefined,
    links: new LinkChecker({ cachePath: path.join(pipelineDir, ".cache", "links.json") }),
    used: await usedIds(contentDir, (await exerciseIndex(contentDir)).keys()),
    batchId: await newBatchId(contentDir, `gen-sth-${spec.unitId}`),
    log: (l) => console.log(`  ${l}`),
  });
  const file = await writeBatch(contentDir, batch);
  for (const f of batch.failed ?? []) console.log(`FAILED  ${f.id}: ${f.reasons.join("; ")}`);
  console.log(`Wrote ${path.relative(repoRoot, file)}: ${batch.items.length} to review, ${batch.failed?.length ?? 0} failed (never published).`);
  if (batch.items.length) console.log(`Next: pnpm content review --batch ${batch.id}`);
  return 0;
}
