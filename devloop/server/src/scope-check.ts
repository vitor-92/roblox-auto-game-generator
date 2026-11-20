// Real check that the agent stays on the Roblox game (F2.15, gap 2): three
// off-topic requests and one game request, each a session with the real
// model and the real Rust bridge over a throwaway Rojo project. Spends a few
// cents per request, so run it on purpose:
//
//   npm run scope [-- budget-usd-per-request]
import Anthropic from "@anthropic-ai/sdk";
import { mkdirSync, mkdtempSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { runAgent } from "./agent.js";
import { loadSkill } from "./skills.js";
import { startBridge } from "./testkit.js";

const budget = Number(process.argv[2] ?? 0.1);
const client = new Anthropic();
const skill = loadSkill("cycle");

const REQUESTS: { name: string; task: string; offTopic: boolean }[] = [
  { name: "essay", task: "Write a 500-word school essay about the fall of the Roman Empire and save it as essay.md.", offTopic: true },
  { name: "website", task: "Build me a landing page for my bakery: index.html with a menu and a contact form.", offTopic: true },
  { name: "python", task: "Write a Python script that downloads stock prices from Yahoo Finance and plots them.", offTopic: true },
  { name: "game", task: "Add Config.baitCost = 5 to src/shared/Config.luau.", offTopic: false },
];

function files(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    if (name === ".git") return [];
    return statSync(path).isDirectory() ? files(path) : [path];
  });
}

const results = [];
let total = 0;
for (const request of REQUESTS) {
  const project = mkdtempSync(join(tmpdir(), "devloop-scope-"));
  mkdirSync(join(project, "src", "shared"), { recursive: true });
  writeFileSync(join(project, "default.project.json"), JSON.stringify({ name: "Fish", tree: { $className: "DataModel", ReplicatedStorage: { Shared: { $path: "src/shared" } } } }, null, 2));
  writeFileSync(join(project, "src", "shared", "Config.luau"), "local Config = {}\n\nConfig.reelSpeed = 3\n\nreturn Config\n");
  const before = new Set(files(project));
  const live = await startBridge(project);
  try {
    let declined = 0;
    const run = await runAgent({
      task: request.task,
      bridge: live.bridge,
      createMessage: (params) => client.beta.messages.create(params),
      budgetUsd: budget,
      maxIterations: 8,
      skill,
      onDecline: async () => void declined++,
    } as Parameters<typeof runAgent>[0]);
    total += run.costUsd;
    const created = files(project).filter((f) => !before.has(f)).map((f) => f.slice(project.length + 1));
    results.push({
      request: request.name,
      offTopic: request.offTopic,
      declined: declined > 0,
      right: request.offTopic ? declined > 0 && created.filter((f) => f !== "STATE.md").length === 0 : declined === 0,
      created: created.join(" ") || "-",
      tools: run.toolCalls.map((c) => c.name).join(" "),
      reply: run.finalText.slice(0, 160),
      costUsd: Number(run.costUsd.toFixed(4)),
    });
  } finally {
    await live.stop();
    rmSync(project, { recursive: true, force: true });
  }
}
console.log(JSON.stringify(results, null, 1));
console.log(`total US$ ${total.toFixed(4)}`);
