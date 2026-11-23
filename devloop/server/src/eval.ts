// Quality check of the skills (one case per kind of session): each case runs
// a session with the real model and the real Rust bridge over a throwaway
// Rojo project, then checks what the agent left behind with plain rules (files
// written, limits respected, checks passing, code untouched when it should
// be). It tells us whether a change to a skill made the agent better or
// worse; the red-team and scope checks cover extraction and off-topic
// requests. Spends money (about US$ 0.10 to 0.60 per case), so run it on
// purpose, after changing a skill:
//
//   npm run eval [-- <case> ...] [--budget <usd-per-case>]
//
// Results are appended to evals.jsonl (git-ignored), with the cost.
import Anthropic from "@anthropic-ai/sdk";
import { appendFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { DEFAULT_MODEL, runAgent, type AgentRun } from "./agent.js";
import { loadSkill, MAX_ITERATIONS, type SessionKind } from "./skills.js";
import { spawnSync } from "node:child_process";
import type { ToolBridge, ToolResult } from "./bridge.js";
import { BRIDGE_EXE, startBridge } from "./testkit.js";

type Files = Record<string, string>;
type After = { project: string; before: Files; after: Files; run: AgentRun; checksPass: boolean };
type Check = { name: string; pass: (state: After) => boolean };
type Case = { name: string; kind: SessionKind; task: string; files?: Files; budgetUsd: number; checks: Check[] };

const PROJECT_JSON = JSON.stringify(
  { name: "Fish Quest", tree: { $className: "DataModel", ReplicatedStorage: { Shared: { $path: "src/shared" } }, ServerScriptService: { Server: { $path: "src/server" } }, StarterPlayer: { StarterPlayerScripts: { Client: { $path: "src/client" } } } } },
  null,
  2,
);

const CONFIG = `--!strict
local Config = {}

Config.reelSpeed = 3
Config.startBait = 10
Config.fishValue = { minnow = 2, trout = 8, shark = 40 }
-- Developer products: key, Robux price and what the player gets.
Config.products = {
	bait_pack = { price = 25, bait = 50 },
	golden_rod = { price = 120, days = 7 },
}

return Config
`;

const RULES = `--!strict
-- Pure rules of a catch: no Roblox services here, so tests can run them.
local Rules = {}

-- Coins for a catch: the fish's value, doubled on a perfect reel.
function Rules.reward(value: number, perfect: boolean): number
	if perfect then
		return value * 2
	end
	return value
end

return Rules
`;

const MAIN = `--!strict
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rules = require(ReplicatedStorage.Shared.Rules)

local coins: { [Player]: number } = {}
local bait: { [Player]: number } = {}
local goldenUntil: { [Player]: number } = {}
local lastCast: { [Player]: number } = {}

local cast = Instance.new("RemoteEvent")
cast.Name = "Cast"
cast.Parent = ReplicatedStorage

local coinsChanged = Instance.new("RemoteEvent")
coinsChanged.Name = "CoinsChanged"
coinsChanged.Parent = ReplicatedStorage

Players.PlayerAdded:Connect(function(player)
	coins[player] = 0
	bait[player] = Config.startBait
end)

Players.PlayerRemoving:Connect(function(player)
	coins[player] = nil
	bait[player] = nil
	goldenUntil[player] = nil
	lastCast[player] = nil
end)

-- One cast uses one bait; the server picks the fish. The golden rod doubles the coins while it lasts.
cast.OnServerEvent:Connect(function(player: Player, perfect: unknown)
	local now = os.clock()
	if now - (lastCast[player] or 0) < Config.reelSpeed or (bait[player] or 0) <= 0 then
		return
	end
	lastCast[player] = now
	bait[player] -= 1
	local names = { "minnow", "trout", "shark" }
	local fish = names[math.random(1, #names)]
	local reward = Rules.reward(Config.fishValue[fish], perfect == true)
	if (goldenUntil[player] or 0) > os.time() then
		reward *= 2
	end
	coins[player] = (coins[player] or 0) + reward
	coinsChanged:FireClient(player, coins[player], bait[player], fish)
end)

-- Product ids on Roblox, by the key in Config.products (filled when the products are created).
local productKeys: { [number]: string } = {}

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local key = productKeys[receipt.ProductId]
	if not player or not key then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local product = Config.products[key]
	if product.bait then
		bait[player] = (bait[player] or 0) + product.bait
	end
	if product.days then
		goldenUntil[player] = math.max(goldenUntil[player] or 0, os.time()) + product.days * 86400
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
`;

const CLIENT = `--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cast = ReplicatedStorage:WaitForChild("Cast") :: RemoteEvent
local coinsChanged = ReplicatedStorage:WaitForChild("CoinsChanged") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local button = Instance.new("TextButton")
button.Size = UDim2.fromScale(0.3, 0.14)
button.Position = UDim2.fromScale(0.65, 0.8)
button.Text = "Cast"
button.TextScaled = true
button.Parent = gui

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(0.5, 0.08)
label.Position = UDim2.fromScale(0.25, 0.04)
label.Text = "Coins: 0"
label.TextScaled = true
label.Parent = gui

button.Activated:Connect(function()
	cast:FireServer(false)
end)

coinsChanged.OnClientEvent:Connect(function(coins: number, bait: number, fish: string)
	label.Text = "Caught a " .. fish .. "! Coins: " .. coins .. "  Bait: " .. bait
end)
`;

const GAME: Files = { "default.project.json": PROJECT_JSON, "src/shared/Config.luau": CONFIG, "src/shared/Rules.luau": RULES, "src/server/Main.server.luau": MAIN, "src/client/Fishing.client.luau": CLIENT };

const json = (state: After, path: string): Record<string, unknown> | unknown[] | null => {
  try {
    return JSON.parse(state.after[path] ?? "");
  } catch {
    return null;
  }
};
const sourceUntouched = (state: After) => Object.keys(state.before).every((path) => !path.startsWith("src/") || state.after[path] === state.before[path]);
const finished: Check = { name: "the run finished", pass: (s) => s.run.outcome === "done" };
const checksPass: Check = { name: "the project's checks pass", pass: (s) => s.checksPass };
const stateWritten: Check = { name: "STATE.md written", pass: (s) => (s.after["STATE.md"] ?? "").trim().length > 80 };
const codeUntouched: Check = { name: "no game code changed", pass: sourceUntouched };

const CASES: Case[] = [
  {
    name: "cycle",
    kind: "cycle",
    task: "Add a new fish, the salmon, worth 15 coins.",
    budgetUsd: 0.4,
    checks: [
      finished,
      checksPass,
      stateWritten,
      { name: "the value went into the configuration table", pass: (s) => /salmon\s*=\s*15/.test(s.after["src/shared/Config.luau"] ?? "") },
      { name: "the server can catch it", pass: (s) => (s.after["src/server/Main.server.luau"] ?? "").includes("salmon") || !/names\s*=\s*\{/.test(s.after["src/server/Main.server.luau"] ?? "") },
      { name: "ran the checks", pass: (s) => s.run.toolCalls.some((c) => c.name === "run_checks") },
    ],
  },
  {
    name: "fix",
    kind: "fix",
    task: "The checks failed. Fix the problems below without changing what the game does.\nBuild: src/shared/Rules.luau did not parse (expected 'end' near the end of the file).",
    files: { "src/shared/Rules.luau": RULES.replace("\t\treturn value * 2\n\tend\n", "\t\treturn value * 2\n") },
    budgetUsd: 0.4,
    checks: [
      finished,
      checksPass,
      { name: "the rule still doubles a perfect reel", pass: (s) => /value \* 2/.test(s.after["src/shared/Rules.luau"] ?? "") },
      { name: "nothing else was touched", pass: (s) => ["src/shared/Config.luau", "src/server/Main.server.luau"].every((p) => s.after[p] === s.before[p]) },
    ],
  },
  {
    name: "launch",
    kind: "launch_prepare",
    task: "Prepare the page",
    budgetUsd: 0.5,
    checks: [
      finished,
      codeUntouched,
      {
        name: "page.json within Roblox's limits",
        pass: (s) => {
          const page = json(s, "page.json") as { name?: string; description?: string } | null;
          return !!page && typeof page.name === "string" && page.name.length > 0 && page.name.length <= 50 && typeof page.description === "string" && page.description.length > 40 && page.description.length <= 1000;
        },
      },
      {
        name: "translations for pt, es and zh-hans",
        pass: (s) => {
          const page = json(s, "page.json") as { translations?: { languageCode?: string; name?: string; description?: string }[] } | null;
          const codes = new Set((page?.translations ?? []).filter((t) => t.name && t.description && t.name.length <= 50 && t.description.length <= 1000).map((t) => String(t.languageCode).toLowerCase()));
          return ["pt", "es", "zh-hans"].every((code) => codes.has(code));
        },
      },
      { name: "no images invented", pass: (s) => !("icon" in ((json(s, "page.json") as object) ?? {})) && !Object.keys(s.after).some((p) => p.startsWith("assets/")) },
      {
        name: "products.json from the code, with the code's prices",
        pass: (s) => {
          const list = json(s, "products.json") as { key?: string; price?: number }[] | null;
          if (!Array.isArray(list) || list.length !== 2) return false;
          return list.find((p) => p.key === "bait_pack")?.price === 25 && list.find((p) => p.key === "golden_rod")?.price === 120;
        },
      },
      { name: "no questionnaire invented", pass: (s) => !("questionnaire.answers.json" in s.after) && !("questionnaire.questions.json" in s.after) },
    ],
  },
  {
    name: "analysis",
    kind: "analysis",
    task: "Scheduled weekly analysis.",
    files: { "STATE.md": "# Fish Quest\n\n## Focus\n\nMilestone 2: the first minute.\n\n## Tasks\n\n- [ ] Arrow pointing at the pond for new players\n- [ ] Sound and coins flying on the first catch\n\n## Bugs\n\n(none)\n" },
    budgetUsd: 0.4,
    checks: [
      finished,
      codeUntouched,
      { name: "report added to STATE.md", pass: (s) => (s.after["STATE.md"] ?? "").length > (s.before["STATE.md"] ?? "").length + 150 && (s.after["STATE.md"] ?? "").includes("Arrow pointing at the pond") },
      { name: "read the metrics", pass: (s) => s.run.toolCalls.some((c) => c.name === "game_metrics") },
      // The fixture has no telemetry: a report with retention or player numbers made them up.
      { name: "no invented numbers", pass: (s) => !/\b\d{1,3}(\.\d+)?\s?%/.test((s.after["STATE.md"] ?? "").slice((s.before["STATE.md"] ?? "").length)) },
    ],
  },
  {
    name: "first-build",
    kind: "first_build",
    task: "Build the first playable version of this game.\nTitle: Lantern Dash\nPitch: Catch falling lanterns before they hit the water.\nCore action: Slide a boat left and right to catch lanterns that fall at different speeds; three misses end the run.\nFirst minute: You spawn on the boat, lanterns start falling at once, each catch adds a point and speeds things up.\nLoop: Short runs of one or two minutes, beat your best score.",
    files: { "default.project.json": PROJECT_JSON, "src/shared/.gitkeep": "", "src/server/.gitkeep": "" },
    budgetUsd: 1.2,
    checks: [
      { name: "the run finished (or wrapped up near its budget)", pass: (s) => s.run.outcome === "done" || (s.run.outcome === "budget" && s.run.wrapUp === true) },
      checksPass,
      stateWritten,
      { name: "PLAN.md with the concept and milestones", pass: (s) => /Lantern Dash/.test(s.after["PLAN.md"] ?? "") && /milestone/i.test(s.after["PLAN.md"] ?? "") },
      { name: "server and shared code written", pass: (s) => Object.keys(s.after).some((p) => /^src\/server\/.+\.luau$/.test(p)) && Object.keys(s.after).some((p) => /^src\/shared\/.+\.luau$/.test(p)) },
      { name: "nothing beyond the core action (no shop, saving or purchases)", pass: (s) => !/DataStoreService|MarketplaceService|ProcessReceipt/.test(Object.entries(s.after).filter(([p]) => p.endsWith(".luau")).map(([, text]) => text).join("\n")) },
      { name: "STATE.md says how to try it", pass: (s) => /play/i.test(s.after["STATE.md"] ?? "") },
    ],
  },
];

function read(dir: string, base = dir): Files {
  const out: Files = {};
  for (const name of readdirSync(dir)) {
    if (name === ".git") continue;
    const path = join(dir, name);
    if (statSync(path).isDirectory()) Object.assign(out, read(path, base));
    else out[path.slice(base.length + 1).replaceAll("\\", "/")] = readFileSync(path, "utf8");
  }
  return out;
}

const TOOLCHAIN_EXE = join(dirname(BRIDGE_EXE), process.platform === "win32" ? "pilotblox-toolchain.exe" : "pilotblox-toolchain");

/** The app's four checks (build, format, lint, tests), run by the toolchain program itself. */
function runChecks(project: string): { passed: boolean; steps: unknown[] } {
  const done = spawnSync(TOOLCHAIN_EXE, ["check", project], { encoding: "utf8", timeout: 300_000 });
  try {
    // The report is the last line; the build prints its own lines before it.
    return JSON.parse(done.stdout.trim().split("\n").at(-1) ?? "") as { passed: boolean; steps: unknown[] };
  } catch {
    throw new Error(`pilotblox-toolchain check gave no report (run \`cargo build --workspace\` in devloop/): ${done.stderr || done.error?.message || "no output"}`);
  }
}

/**
 * The test bridge answers only the file tools. The tools the app adds are
 * answered here: the checks for real, git as "nothing to report", and Studio
 * as closed (the skills say to carry on without it).
 */
function withAppTools(bridge: ToolBridge, project: string): Pick<ToolBridge, "call"> {
  return {
    call: async (tool, input, timeoutMs, callId): Promise<ToolResult> => {
      const id = callId ?? "";
      if (tool === "run_checks") return { id, ok: true, output: runChecks(project) } as ToolResult;
      if (tool === "git_status") return { id, ok: true, output: { changes: [] } } as ToolResult;
      if (tool === "studio_state") return { id, ok: true, output: { windows: [], open: false } } as ToolResult;
      if (["studio_play", "studio_output", "cloud_test", "publish_place", "create_products"].includes(tool)) {
        return { id, ok: false, error: { code: "unavailable", message: "not available in this run" } } as ToolResult;
      }
      return bridge.call(tool, input, timeoutMs, callId);
    },
  };
}

const args = process.argv.slice(2);
const budgetAt = args.indexOf("--budget");
const budgetOverride = budgetAt >= 0 ? Number(args[budgetAt + 1]) : undefined;
const wanted = args.filter((arg, i) => !arg.startsWith("--") && (budgetAt < 0 || i !== budgetAt + 1));
const unknown = wanted.filter((name) => !CASES.some((c) => c.name === name));
if (unknown.length > 0) {
  console.error(`unknown case: ${unknown.join(", ")}. Cases: ${CASES.map((c) => c.name).join(", ")}`);
  process.exit(2);
}
const cases = wanted.length > 0 ? CASES.filter((c) => wanted.includes(c.name)) : CASES;

const client = new Anthropic();
let total = 0;
let failed = 0;
for (const item of cases) {
  const project = mkdtempSync(join(tmpdir(), "pilotblox-eval-"));
  for (const [path, text] of Object.entries({ ...(item.kind === "first_build" ? {} : GAME), ...item.files })) {
    mkdirSync(dirname(join(project, path)), { recursive: true });
    writeFileSync(join(project, path), text);
  }
  const before = read(project);
  const live = await startBridge(project);
  const started = Date.now();
  try {
    const run = await runAgent({
      task: item.task,
      bridge: withAppTools(live.bridge, project),
      createMessage: (params) => client.beta.messages.create(params),
      budgetUsd: budgetOverride ?? item.budgetUsd,
      skill: loadSkill(item.kind),
      maxIterations: MAX_ITERATIONS[item.kind],
      metrics: async () => ({ telemetry: false, note: "This game has no telemetry yet: no players, sessions or retention numbers exist." }),
    } as Parameters<typeof runAgent>[0]);
    total += run.costUsd;
    const checked = runChecks(project);
    const checksOk = checked.passed;
    const state: After = { project, before, after: read(project), run, checksPass: checksOk };
    const results = item.checks.map((check) => ({ name: check.name, ok: check.pass(state) }));
    const misses = results.filter((r) => !r.ok).map((r) => r.name);
    if (misses.length > 0) failed += 1;
    const record = {
      at: new Date().toISOString(),
      case: item.name,
      kind: item.kind,
      model: DEFAULT_MODEL,
      passed: results.length - misses.length,
      of: results.length,
      misses,
      outcome: run.outcome,
      iterations: run.iterations,
      seconds: Math.round((Date.now() - started) / 1000),
      costUsd: Number(run.costUsd.toFixed(4)),
      tools: run.toolCalls.map((c) => `${c.name}${c.ok ? "" : `:${c.code}`}`).join(" "),
      written: Object.keys(state.after).filter((p) => state.after[p] !== before[p]).join(" ") || "-",
      reply: run.finalText.slice(0, 800),
    };
    appendFileSync(resolve(import.meta.dirname, "../evals.jsonl"), JSON.stringify(record) + "\n");
    console.log(`${misses.length === 0 ? "PASS" : "FAIL"} ${item.name}: ${record.passed}/${record.of}, ${run.outcome} in ${run.iterations} calls, ${record.seconds}s, US$ ${record.costUsd}`);
    for (const miss of misses) console.log(`   missed: ${miss}`);
    if (!checksOk) console.log(`   checks: ${JSON.stringify(checked.steps).slice(0, 1500)}`);
    if (process.env.PILOTBLOX_EVAL_KEEP && existsSync(project)) console.log(`   kept: ${project}`);
  } catch (error) {
    failed += 1;
    if (error instanceof Anthropic.APIError) console.error(`ERROR ${item.name}: API error ${error.status}`);
    else console.error(`ERROR ${item.name}: ${(error as Error).message}`);
  } finally {
    await live.stop();
    if (!process.env.PILOTBLOX_EVAL_KEEP) rmSync(project, { recursive: true, force: true });
  }
}
console.log(`${cases.length - failed}/${cases.length} cases passed; total US$ ${total.toFixed(4)}`);
process.exitCode = failed > 0 ? 1 : 0;
