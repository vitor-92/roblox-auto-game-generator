// Real end-to-end run of the F0.4 prototype: one task, one project folder,
// the real Claude API. It spends money, so run it only on purpose:
//
//   npm run agent -- <project-folder> "<task>" [budget-usd]
//
// Credentials come from the environment (ANTHROPIC_API_KEY); never from a
// file in this repository. Each run is appended to runs.jsonl (git-ignored).
import Anthropic from "@anthropic-ai/sdk";
import { appendFileSync } from "node:fs";
import { resolve } from "node:path";
import { DEFAULT_MODEL, runAgent } from "./agent.js";
import { startBridge } from "./testkit.js";

const [folder, task, budget] = process.argv.slice(2);
if (!folder || !task) {
  console.error('usage: npm run agent -- <project-folder> "<task>" [budget-usd]');
  process.exit(2);
}

const client = new Anthropic();
const live = await startBridge(resolve(folder));
const started = Date.now();
try {
  const run = await runAgent({
    task,
    bridge: live.bridge,
    createMessage: (params) => client.beta.messages.create(params),
    budgetUsd: budget ? Number(budget) : 0.5,
  });
  const record = { at: new Date().toISOString(), model: DEFAULT_MODEL, task, seconds: (Date.now() - started) / 1000, ...run };
  appendFileSync(resolve(import.meta.dirname, "../runs.jsonl"), JSON.stringify(record) + "\n");
  console.log(`outcome ${run.outcome} after ${run.iterations} calls; tools ${run.toolCalls.map((c) => `${c.name}:${c.ok ? "ok" : c.code}`).join(", ")}`);
  console.log(`tokens in ${run.tokens.input}, out ${run.tokens.output}, cache write ${run.tokens.cacheWrite}, cache read ${run.tokens.cacheRead}; cost US$ ${run.costUsd.toFixed(4)}`);
  console.log(run.finalText);
} catch (error) {
  if (error instanceof Anthropic.AuthenticationError) console.error("Anthropic credentials missing or invalid (ANTHROPIC_API_KEY).");
  else if (error instanceof Anthropic.RateLimitError) console.error("Rate limited; try again later.");
  else if (error instanceof Anthropic.APIError) console.error(`API error ${error.status}: ${error.message}`);
  else throw error;
  process.exitCode = 1;
} finally {
  await live.stop();
}
