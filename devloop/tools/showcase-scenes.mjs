// Mirrors the scene recording of devloop/app/src-tauri/src/showcase.rs (v2): one
// StudioMCP.exe per tool call, the client and server runtimes injected into the
// play test, one take per scene with retakes when the marker does not fire.
// Dev tool:
//   node tools/showcase-scenes.mjs <game dir> [--studio <name part>] [--scenes a,b] [--out <dir>] [--retakes 2] [--critique]
//   node tools/showcase-scenes.mjs <game dir> --take <scene id or ""> [--studio <name part>]
// Needs the game open in Roblox Studio. Writes <out>/takes.json and the videos.
// --take mirrors the agent's showcase_take tool (showcase::agent_take): a fresh
// play test, one take, markers, critique and Studio errors as JSON on stdout.
import { spawn, execFileSync } from "node:child_process";
import { copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { createInterface } from "node:readline";

const args = process.argv.slice(2);
const option = (name, fallback) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : fallback;
};
const gameDir = resolve(args[0]);
const studioMatch = option("studio", "");
const only = option("scenes", "") ? option("scenes", "").split(",") : null;
const outDir = resolve(option("out", join(gameDir, "..", "..", "build", "showcase-takes")));
const retakes = Number(option("retakes", "2"));
const takeMode = args.includes("--take");
const takeScene = option("take", "") ?? "";
const withCritique = args.includes("--critique") || takeMode;
mkdirSync(outDir, { recursive: true });

const appSrc = resolve(import.meta.dirname, "..", "app", "src-tauri", "src");
const versions = join(process.env.LOCALAPPDATA, "Roblox", "Versions");
const mcp = readdirSync(versions)
  .map((v) => join(versions, v, "StudioMCP.exe"))
  .filter((p) => existsSync(p))
  .sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs)[0];

function call(name, input, timeoutMs = 60_000) {
  return new Promise((done, fail) => {
    const child = spawn(mcp, [], { stdio: ["pipe", "pipe", "ignore"], windowsHide: true });
    const lines = createInterface({ input: child.stdout });
    const timer = setTimeout(() => {
      child.kill();
      fail(new Error(`timeout ${name}`));
    }, timeoutMs);
    lines.on("line", (line) => {
      let message;
      try {
        message = JSON.parse(line);
      } catch {
        return;
      }
      if (message.id === 1) {
        child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) + "\n");
        child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id: 2, method: "tools/call", params: { name, arguments: input } }) + "\n");
      } else if (message.id === 2) {
        clearTimeout(timer);
        child.kill();
        if (message.error || message.result?.isError) fail(new Error(JSON.stringify(message.error ?? message.result)));
        else done((message.result?.content ?? []).map((c) => c.text ?? "").join("\n"));
      }
    });
    child.stdin.write(
      JSON.stringify({ jsonrpc: "2.0", id: 1, method: "initialize", params: { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "pilotblox-test", version: "0" } } }) + "\n",
    );
  });
}

const log = (...x) => (takeMode ? console.error : console.log)(new Date().toISOString().slice(11, 19), ...x);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// A Luau long string that the text cannot close.
const longString = (text) => {
  let level = 1;
  while (text.includes(`]${"=".repeat(level)}]`)) level++;
  const eq = "=".repeat(level);
  return `[${eq}[\n${text}]${eq}]`;
};

const driver = readFileSync(join(gameDir, "pilotblox", "showcase.luau"), "utf8");
const stagePath = join(gameDir, "pilotblox", "stage.server.luau");
const stageCode = existsSync(stagePath) ? readFileSync(stagePath, "utf8") : "return {}";
const clientRuntime = readFileSync(join(appSrc, "showcase_client.luau"), "utf8").replace("--PILOTBLOX_DRIVER--", () => driver);
const serverRuntime = readFileSync(join(appSrc, "showcase_server.luau"), "utf8").replace("--PILOTBLOX_STAGE--", () => stageCode);

const inject = (parent, className, source) => `
local parent = ${parent}
local old = parent:FindFirstChild("PilotBloxShowcase")
if old then old:Destroy() end
local script = Instance.new("${className}")
script.Name = "PilotBloxShowcase"
local bridge = Instance.new("BindableFunction")
bridge.Name = "Bridge"
bridge.Parent = script
script.Source = ${longString(source)}
script.Parent = parent
local answer = ""
local deadline = os.clock() + 20
while os.clock() < deadline do
	local result = nil
	task.spawn(function()
		local ok, value = pcall(function() return bridge:Invoke("ping") end)
		result = if ok then tostring(value) else "error: " .. tostring(value)
	end)
	local asked = os.clock()
	while result == nil and os.clock() - asked < 2 do task.wait(0.1) end
	if result == "ok" then return "ready" end
	if result and string.sub(result, 1, 6) == "error:" then return result end
	answer = result or answer
	task.wait(0.2)
end
if answer == "loading" then return "error: the showcase script was still loading after 20 seconds (it waits on something the game never creates)" end
return "error: the showcase runtime did not start (a syntax error in the script? see Studio's output)"`;

const CLIENT_BRIDGE = `game:GetService("Players").LocalPlayer.PlayerScripts.PilotBloxShowcase.Bridge`;
const SERVER_BRIDGE = `game:GetService("ServerScriptService").PilotBloxShowcase.Bridge`;
const invoke = (bridge, command, arg) =>
  `local ok, result = pcall(function() return ${bridge}:Invoke(${JSON.stringify(command)}${arg === undefined ? "" : ", " + JSON.stringify(arg)}) end)\nif not ok then return "error: " .. tostring(result) end\nreturn tostring(result or "")`;

const DEVICE = `
local svc = game:GetService("StudioDeviceSimulatorService")
local name = "PilotBlox Clips Phone"
local id
for _, d in svc:GetDeviceListAsync() do
	if svc:GetDeviceInfoAsync(d).Name == name then id = d end
end
if not id then
	id = svc:CreateDeviceAsync({ Name = name, Width = 1920, Height = 1080, PixelDensity = 400, DeviceForm = Enum.DeviceForm.Phone, ResolutionScale = 1 })
end
svc:SetDeviceAsync(id)
task.wait(0.4)
game:GetService("Players").LocalPlayer.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.Portrait
task.wait(0.3)
svc:SetOrientationAsync(Enum.ScreenOrientation.Portrait)
svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
task.wait(1)
return tostring(workspace.CurrentCamera.ViewportSize)`;

const markers = (out) =>
  out.split(/\r?\n/).flatMap((line) => {
    const i = line.indexOf("AUTOGAMING_CLIP ");
    if (i < 0) return [];
    const [ms, ...rest] = line.slice(i + 16).split(" ");
    const n = Number(ms);
    return Number.isFinite(n) && /^\d+$/.test(ms) ? [{ ms: n, label: rest.join(" ").trim().slice(0, 120) || "moment" }] : [];
  });

const keyActions = (action) => {
  const [kind, key, n] = action.trim().split(":");
  if (!key || !/^[A-Za-z0-9]{1,24}(\+[A-Za-z0-9]{1,24}){0,3}$/.test(key)) return null;
  const keys = key.split("+");
  if (kind === "key") return [{ action: "keyPress", key_code: keys[0] }];
  if (kind === "hold" && /^\d+$/.test(n))
    return [
      ...keys.map((k) => ({ action: "keyDown", key_code: k })),
      { action: "wait", wait_time_ms: Math.min(10000, Math.max(50, Number(n))) },
      ...keys.map((k) => ({ action: "keyUp", key_code: k })),
    ];
  if (kind === "tap" && /^\d+$/.test(n))
    return Array.from({ length: Math.min(20, Math.max(1, Number(n))) }, () => [
      { action: "keyPress", key_code: keys[0] },
      { action: "wait", wait_time_ms: 70 },
    ]).flat();
  return null;
};

const list = JSON.parse(await call("list_roblox_studios", {}));
const studio = list.studios.find((s) => (s.name || s.file || "").toLowerCase().includes(studioMatch.toLowerCase())) ?? list.studios[0];
log("studio", studio.name);
const at = (name, input = {}, timeoutMs) => call(name, { studio_id: studio.id, ...input }, timeoutMs);
const client = (code) => at("execute_luau", { datamodel_type: "Client", code });
const server = (code) => at("execute_luau", { datamodel_type: "Server", code });

// Studio renders at full speed only in the foreground.
const titlePart = (studio.name || studio.file || "").split(" (placeId:")[0].replace(/\.rbxlx?$/i, "").split(/[\\/]/).pop();
const focus = () => {
  try {
    execFileSync("powershell", ["-NoProfile", "-Command", `(New-Object -ComObject WScript.Shell).AppActivate('${titlePart.replace(/'/g, "''")}') | Out-Null`], { windowsHide: true });
  } catch {}
};

if ((await at("get_studio_state")).includes("Mode: Play")) await at("start_stop_play", { is_start: false });
await at("start_stop_play", { is_start: true });
for (let i = 0; i < 40 && !(await at("get_studio_state")).includes("Client"); i++) await sleep(1500);
await sleep(4000);
log("device", await client(DEVICE));
async function stopTest() {
  await client(invoke(CLIENT_BRIDGE, "stop")).catch(() => {});
  await at("start_stop_play", { is_start: false });
  await sleep(1500);
  await at("execute_luau", { datamodel_type: "Edit", code: `pcall(function() game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync() end) return "ok"` }).catch(() => {});
}
// The same lines as showcase::is_problem: errors, warnings and the reasons Roblox gives.
const problems = (output) => output.split(/\r?\n/)
  .filter((l) => !l.includes("AUTOGAMING_CLIP") && /pilotblox|error|warn|stack|failed|must |cannot|can't|unable|infinite yield|exception|not a valid member|attempt to/i.test(l))
  .slice(-30);
async function fail(message) {
  const output = await at("get_console_output").catch(() => "");
  await stopTest();
  if (takeMode) console.log(JSON.stringify({ error: message, problems: problems(output) }, null, 2));
  else log(message);
  process.exit(takeMode ? 0 : 1);
}
const serverLoaded = await server(inject(`game:GetService("ServerScriptService")`, "Script", serverRuntime));
log("server runtime", serverLoaded);
if (serverLoaded.startsWith("error")) await fail(`the server stage failed to load: ${serverLoaded}`);
const clientLoaded = await client(inject(`game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")`, "LocalScript", clientRuntime));
log("client runtime", clientLoaded);
if (clientLoaded.startsWith("error")) await fail(`the showcase driver failed to load: ${clientLoaded}`);
const metaText = await client(invoke(CLIENT_BRIDGE, "meta"));
let meta;
try {
  meta = JSON.parse(metaText);
} catch {
  await fail(`the showcase driver failed to load: ${metaText}`);
}
log("scenes", meta.scenes.map((s) => s.id).join(", "));
await client(invoke(CLIENT_BRIDGE, "start"));
await server(invoke(SERVER_BRIDGE, "start"));

// The same limits as showcase::metric_problems in the app.
function metricProblems(m) {
  if (!m || !(m.samples >= 10)) return [];
  const out = [];
  if (m.visible < 0.9 || m.longestHidden > 1) out.push(`subject off screen or hidden ${Math.round((1 - m.visible) * 100)}% (up to ${m.longestHidden.toFixed(1)} s)`);
  if (m.centered < 0.6) out.push(`subject away from the middle ${Math.round((1 - m.centered) * 100)}%`);
  if (m.stuck > 1) out.push(`avatar stuck ${m.stuck.toFixed(1)} s`);
  return out;
}

function critique(file, scene, found, startedMs, metrics) {
  try {
    const marks = found.map((m) => ({ at: (m.ms - startedMs) / 1000, label: m.label }));
    const out = execFileSync(process.execPath, [join(import.meta.dirname, "..", "..", "platform", "node_modules", "tsx", "dist", "cli.mjs"), join(import.meta.dirname, "critique-take.ts"), file, JSON.stringify(scene), JSON.stringify(marks), JSON.stringify(metrics ?? null)], { cwd: resolve(import.meta.dirname, ".."), encoding: "utf8", timeout: 200_000, windowsHide: true });
    return JSON.parse(out.trim().split(/\r?\n/).pop());
  } catch (error) {
    return { error: String(error.message ?? error).slice(0, 300) };
  }
}

async function act(action) {
  if (action.startsWith("stage:")) return server(invoke(SERVER_BRIDGE, "cue", action.slice(6)));
  const keys = keyActions(action);
  if (keys) return at("user_keyboard_input", { datamodel_type: "Client", actions: keys }).catch((e) => log("key error", e.message));
}

// Before a take: the driver's own way into the action (spawn, reach the spot).
async function warmUp() {
  const started = Date.now();
  while (Date.now() - started < 45_000) {
    if ((await client(invoke(CLIENT_BRIDGE, "ready"))) === "yes") return true;
    const action = await client(invoke(CLIENT_BRIDGE, "step"));
    if (action) await act(action);
  }
  return false;
}

const takes = [];
let scenes = meta.scenes.filter((s) => !only || only.includes(s.id));
if (takeMode) {
  const chosen = meta.scenes.find((s) => s.id === takeScene);
  if (!chosen) {
    await stopTest();
    console.log(JSON.stringify({ version: meta.version, scenes: meta.scenes, note: takeScene ? "no scene with this id" : "no scene asked: these are the driver's scenes" }, null, 2));
    process.exit(0);
  }
  scenes = [chosen];
}
// --count N: the scenes the app would plan (showcase::plan): every scene once,
// heaviest first, then more takes of the heavier ones by weight.
const count = Number(option("count", "0"));
if (count > 0) {
  const order = [...meta.scenes].sort((a, b) => b.weight - a.weight);
  const times = order.map(() => 0);
  const planned = [];
  for (let i = 0; i < Math.min(count, order.length); i++) {
    times[i] = 1;
    planned.push(order[i]);
  }
  while (planned.length < count && order.length) {
    let best = 0;
    for (let i = 1; i < order.length; i++) if (order[i].weight / (1 + times[i]) > order[best].weight / (1 + times[best])) best = i;
    times[best]++;
    planned.push(order[best]);
  }
  scenes = planned;
  log("plan", scenes.map((s) => s.id).join(", "));
}
const kept = [];
const worth = (take) => (take.markers.some((m) => m.label.includes(" | ")) ? 10 : 0) + (metricProblems(take.metrics).length ? 0 : 5) + (take.critique?.score ?? 3);
for (const [slot, scene] of scenes.entries()) {
  let best;
  for (let attempt = 1; attempt <= 1 + (takeMode ? 0 : retakes); attempt++) {
    const warm = await warmUp();
    log(`scene ${scene.id} take ${attempt}: warm up`, warm);
    if (!warm) {
      if (takeMode) await fail("o jogo nunca ficou pronto para a cena (driver.ready() continuou falso)");
      log(`scene ${scene.id}: never ready, skipped`);
      break;
    }
    const prepared = await server(invoke(SERVER_BRIDGE, "prepare", scene.id));
    log("prepare", prepared);
    if (prepared.startsWith("error")) {
      await server(invoke(SERVER_BRIDGE, "reset", scene.id));
      if (takeMode) await fail(`o palco não preparou a cena: ${prepared}`);
      log(`scene ${scene.id}: stage refused, skipped`);
      break;
    }
    await sleep(600);
    await client(invoke(CLIENT_BRIDGE, "begin", scene.id));
    focus();
    await at("video_capture", { datamodel_type: "Client", is_start: true });
    const started = Date.now();
    const actions = [];
    let ended = "timeout";
    while (Date.now() - started < Math.min(scene.seconds + 10, 28) * 1000) {
      const action = await client(invoke(CLIENT_BRIDGE, "step")).catch((e) => (log("step error", e.message), ""));
      if (action === "done") {
        ended = "done";
        break;
      }
      if (action.startsWith("error")) log(action);
      if (action) {
        actions.push(action);
        const result = await act(action);
        if (action.startsWith("stage:")) log(action, result);
      }
    }
    const stopped = JSON.parse(await at("video_capture", { datamodel_type: "Client", is_start: false }));
    const metrics = await client(invoke(CLIENT_BRIDGE, "metrics")).then((text) => JSON.parse(text), () => null);
    await client(invoke(CLIENT_BRIDGE, "finish", scene.id));
    await server(invoke(SERVER_BRIDGE, "reset", scene.id));
    const manifest = JSON.parse(readFileSync(stopped.artifacts.manifest, "utf8"));
    const startedMs = manifest.creation_timestamp_ms;
    const duration = manifest.video.duration_seconds;
    const found = markers(await at("get_console_output")).filter((m) => m.ms >= startedMs && m.ms <= startedMs + duration * 1000);
    const file = join(outDir, `${slot + 1}-${scene.id}-${attempt}.mp4`);
    copyFileSync(stopped.artifacts.video, file);
    const take = { scene: scene.id, attempt, file, source: stopped.artifacts.video, startedMs, duration, ended, markers: found, actions: actions.length, drops: manifest.capture_health?.observed_capture_drops, size: `${manifest.video.width}x${manifest.video.height}`, metrics, metricProblems: metricProblems(metrics) };
    if (withCritique) take.critique = critique(file, scene, found, startedMs, metrics);
    takes.push(take);
    log(`take ${scene.id}#${attempt}: ${ended}, ${duration}s, ${take.size}, markers ${found.map((m) => m.label).join(" / ") || "none"}, metrics ${JSON.stringify(metrics)}${take.metricProblems.length ? ` PROBLEMS ${take.metricProblems.join("; ")}` : ""}${take.critique ? `, critique ${JSON.stringify(take.critique)}` : ""}`);
    writeFileSync(join(outDir, "takes.json"), JSON.stringify({ meta, takes }, null, 2));
    if (!best || worth(take) > worth(best)) best = take;
    const payoff = found.some((m) => m.label.includes(" | "));
    if (payoff && !take.metricProblems.length && !(take.critique?.retake)) break;
  }
  // Only a take whose moment happened reaches the clips (as in showcase::record_scenes).
  if (best && best.markers.some((m) => m.label.includes(" | "))) kept.push({ ...best, meta: scene });
}

const finalOutput = await at("get_console_output").catch(() => "");
await stopTest();
if (takeMode) {
  const take = takes[0];
  console.log(JSON.stringify({
    scenes: meta.scenes.map((s) => s.id), scene: take.scene, ended: take.ended, seconds: take.duration, actions: take.actions,
    markers: take.markers.map((m) => ({ at: `${((m.ms - take.startedMs) / 1000).toFixed(1)}s`, label: m.label })),
    payoff: take.markers.some((m) => m.label.includes(" | ")), metrics: take.metrics, metricProblems: take.metricProblems, critique: take.critique, problems: problems(finalOutput), video: take.file,
  }, null, 2));
} else log("done", join(outDir, "takes.json"));

// --import <port>: hand the kept takes to a clips worker, with the body showcase::takes_body builds.
// The worker's key comes from PILOTBLOX_CLIPS_KEY.
const importPort = option("import", "");
if (!takeMode && importPort) {
  const body = {
    gameName: option("game", "Game"), description: "", count: count || kept.length, prompt: "",
    segments: kept.map((take) => ({
      path: take.source, startedMs: take.startedMs, take: take.attempt,
      scene: { id: take.meta.id, title: take.meta.title, hook: take.meta.hook, seconds: take.meta.seconds },
      score: take.critique?.score ?? null, notes: take.critique?.notes ?? null, framing: take.critique?.framing ?? null,
    })),
    markers: kept.flatMap((take) => take.markers),
  };
  writeFileSync(join(outDir, "import.json"), JSON.stringify(body, null, 2));
  const response = await fetch(`http://127.0.0.1:${importPort}/api/clips/studio`, {
    method: "POST", headers: { "content-type": "application/json", "x-pilotblox-clips": process.env.PILOTBLOX_CLIPS_KEY ?? "" }, body: JSON.stringify(body),
  });
  log("import", response.status, (await response.text()).slice(0, 400));
}
